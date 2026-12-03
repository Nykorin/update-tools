# shellcheck shell=bash disable=SC2154,SC2034
# github.sh: the github manager (api.github.com releases), its requests, the
# token and the rate-limit tracking. Loaded by load.sh. forgejo.sh reuses
# pick_release_asset and prerelease_flag (Forgejo has GitHub's release format).
# SC2154: cfg keys and per-item variables are assigned outside this file.
# SC2034: the results (latest_tag, asset_url …) are read outside it.

GITHUB_HEADERS=""
GITHUB_CALLS=0
GITHUB_FREE=0
GITHUB_LIMIT=""
GITHUB_REMAINING=""
GITHUB_RESET=""
GITHUB_ETAG=""
GITHUB_LINK_NEXT=""
GITHUB_MOVED=""
GITHUB_RATE_LIMITED=0
declare -A GITHUB_CACHE=() GITHUB_ETAGS=() GITHUB_NEXT=()

# Prints the body, then the HTTP status code on its own last line.
# $2 = optional ETag to send as If-None-Match. -L follows renamed or transferred
# repos; GitHub redirects within api.github.com, so the token stays there.
github_api() {
    local -a args=(-sL "${CURL_META[@]}" -w '\n%{http_code}' -D "$GITHUB_HEADERS")
    [[ -n "${2:-}" ]] && args+=(-H "If-None-Match: $2")
    : > "$GITHUB_HEADERS"
    if [[ -n "${GITHUB_TOKEN:-}" ]]; then
        curl "${args[@]}" -H @- "$1" <<<"Authorization: Bearer $GITHUB_TOKEN"
    else
        curl "${args[@]}" "$1"
    fi
}

# Sets release_json and remote_etag for $1, fetching each URL once per run. Call
# it directly, never inside $(...), or the cache is lost with the subshell. $2 =
# the ETag this item saved last time; a 304 for it means nothing changed.
# Returns 1 to skip this item, 2 when GitHub rate limits us, 3 if unchanged.
github_releases() {
    local api_url="$1" etag="${2:-}" response code when=""
    if [[ -n "${GITHUB_CACHE[$api_url]+set}" ]]; then
        release_json="${GITHUB_CACHE[$api_url]}"
        remote_etag="${GITHUB_ETAGS[$api_url]}"
        debug "GitHub ${api_url#https://api.github.com/}: from this run's cache"
        return 0
    fi
    if (( GITHUB_RATE_LIMITED )); then
        say "⚠ ${PROGRESS_LABEL:-}: GitHub rate limit reached earlier this run, skipping"
        return 2
    fi

    response=$(github_api "$api_url" "$etag")
    read_rate_headers
    code="${response##*$'\n'}"
    release_json="${response%$'\n'*}"
    debug "GitHub ${api_url#https://api.github.com/}${etag:+ (sent ETag)} → HTTP $code, ${GITHUB_REMAINING:-?} requests left"
    [[ -n "$GITHUB_MOVED" ]] && debug "repo ${repo:-} has moved (redirected to $GITHUB_MOVED); consider updating repo= in the cfg"
    # a 304 doesn't count against the limit when the request carries a token
    if [[ "$code" == 304 && -n "${GITHUB_TOKEN:-}" ]]; then
        GITHUB_FREE=$((GITHUB_FREE + 1))
    else
        GITHUB_CALLS=$((GITHUB_CALLS + 1))
    fi

    case "$code" in
        200)
            remote_etag="$GITHUB_ETAG"
            GITHUB_CACHE[$api_url]="$release_json"
            GITHUB_ETAGS[$api_url]="$remote_etag"
            # shellcheck disable=SC2034  # read by resolve_latest_asset
            GITHUB_NEXT[$api_url]="$GITHUB_LINK_NEXT"
            return 0
            ;;
        304)
            remote_etag="$etag"
            return 3
            ;;
        429|403)
            if [[ "$code" == 429 || "${release_json,,}" == *"rate limit"* ]]; then
                GITHUB_RATE_LIMITED=1
                [[ "$GITHUB_RESET" =~ ^[0-9]+$ ]] && printf -v when ' (resets %(%H:%M)T)' "$GITHUB_RESET"
                say "✗ ${PROGRESS_LABEL:-}: GitHub rate limit reached${when}"
                return 2
            fi
            say "⚠ ${PROGRESS_LABEL:-}: GitHub request failed (HTTP 403), skipping"
            ;;
        404)
            say "⚠ ${PROGRESS_LABEL:-}: GitHub repo ${repo:-} not found (HTTP 404), skipping"
            ;;
        000)
            say "⚠ ${PROGRESS_LABEL:-}: no response from GitHub, skipping"
            ;;
        *)
            say "⚠ ${PROGRESS_LABEL:-}: GitHub request failed (HTTP ${code}), skipping"
            ;;
    esac
    return 1
}

read_rate_headers() {
    local line value next_re='<([^>]*)>; rel="next"'
    GITHUB_ETAG="" GITHUB_LINK_NEXT="" GITHUB_MOVED=""
    while IFS= read -r line; do
        line="${line%$'\r'}"
        value="${line#*:}"; value="${value# }"
        case "${line,,}" in
            x-ratelimit-limit:*)     GITHUB_LIMIT="$value" ;;
            x-ratelimit-remaining:*) GITHUB_REMAINING="$value" ;;
            x-ratelimit-reset:*)     GITHUB_RESET="$value" ;;
            etag:*)                  GITHUB_ETAG="$value" ;;
            link:*)                  [[ "$value" =~ $next_re ]] && GITHUB_LINK_NEXT="${BASH_REMATCH[1]}" ;;
            location:*)              GITHUB_MOVED="$value" ;;
        esac
    done < "$GITHUB_HEADERS"
}

# shellcheck disable=SC2034  # STATUS is drawn by progress.sh
rate_summary() {
    STATUS=""
    (( GITHUB_CALLS + GITHUB_FREE > 0 )) || return 0
    [[ "$GITHUB_LIMIT" =~ ^[0-9]+$ && "$GITHUB_REMAINING" =~ ^[0-9]+$ ]] || return 0
    local warn="" when=""
    (( GITHUB_REMAINING * 10 <= GITHUB_LIMIT )) && warn="⚠ "
    [[ "$GITHUB_RESET" =~ ^[0-9]+$ ]] && printf -v when ', resets %(%H:%M)T' "$GITHUB_RESET"
    STATUS="${warn}GitHub API: $GITHUB_REMAINING/$GITHUB_LIMIT requests left${when} (used $GITHUB_CALLS this run)"
}

# The GitHub token: $GITHUB_TOKEN, else the first line of
# ~/.config/update-tools/github_token, which should be chmod 600.
load_github_token() {
    local token_file="${XDG_CONFIG_HOME:-$HOME/.config}/update-tools/github_token"
    if [[ -z "${GITHUB_TOKEN:-}" && -f "$token_file" ]]; then
        read -r GITHUB_TOKEN < "$token_file"
        [[ "$(stat -c %a "$token_file")" =~ ^[46]00$ ]] \
            || say "⚠ $token_file is readable by other users — run: chmod 600 \"$token_file\""
    fi
}

# Print "<tag>\t<url>\t<digest>" for the newest suitable release that has a
# matching asset. <digest> is GitHub's sha256, or "updated:<time>" for older
# assets without one. $3 = true|false → whether pre-releases are eligible.
pick_github_asset() {
    local json="$1" regex="$2" include_pre="$3"
    jq -r --arg pat "$regex" --argjson pre "$include_pre" '
        if type != "array" then empty else
            [ .[]
              | select((.draft // false) | not)
              | select($pre or ((.prerelease // false) | not))
              | . as $r
              | ([ $r.assets[] | select(.name | test($pat)) ][0]) as $a
              | select($a != null)
              | [$r.tag_name, $a.browser_download_url, ($a.digest // ($a.updated_at | if . then "updated:" + . else "" end))] ]
            | (.[0] // empty) | @tsv
        end' <<<"$json" 2>/dev/null
}

# pick_github_asset with allow_prereleases applied (pre, set by
# prerelease_flag): auto takes a pre-release only when no stable release in
# list $1 has an asset matching $2. Forgejo has the same list format.
pick_release_asset() {
    local result
    result=$(pick_github_asset "$1" "$2" "$pre")
    if [[ -z "$result" && "${allow_prereleases:-auto}" == auto ]]; then
        result=$(pick_github_asset "$1" "$2" true)
    fi
    printf '%s' "$result"
}

# Sets pre, pick_github_asset's flag, from allow_prereleases: auto starts with
# stable releases only. Returns 1, having said why, for any other value. Call
# it directly: say inside $(...) would be captured.
prerelease_flag() {
    case "${allow_prereleases:-auto}" in
        false|auto) pre=false ;;
        true)       pre=true ;;
        *)
            say "⚠ ${PROGRESS_LABEL:-}: allow_prereleases must be auto, false or true (got '${allow_prereleases}'), skipping"
            return 1
            ;;
    esac
}

# Sets the resolve_latest_asset results from the newest suitable release.
github_resolve() {
    require_keys "github manager" repo || return 1
    local asset_pat
    asset_regex github || return 1

    # Fetch the list, not /latest, to honour allow_prereleases=auto.
    # per_page=100: repos that host several games bury older ones past
    # the default 30.
    local api_url="https://api.github.com/repos/${repo}/releases?per_page=100"
    local release_json rc
    github_releases "$api_url" "${etag:-}"; rc=$?
    if (( rc == 3 )); then
        # 304: the list is exactly what this item saw at its last check
        latest_tag="${current_version:-}" remote_digest="${asset_digest:-}" remote_unchanged=1
        debug "release list unchanged since the last check (304)"
        return 0
    fi
    (( rc )) && return "$rc"

    local result pre all_json page_url="$api_url" first_etag="$remote_etag"

    prerelease_flag || return 1

    # Older releases live on later pages (100 each); fetch them only
    # while nothing matches. The ETag stays page 1's: any new release
    # lands there.
    all_json="$release_json"
    result=$(pick_github_asset "$all_json" "$asset_pat" "$pre")
    while [[ -z "$result" && -n "${GITHUB_NEXT[$page_url]:-}" ]]; do
        page_url="${GITHUB_NEXT[$page_url]}"
        debug "no match yet, fetching the next page of releases"
        github_releases "$page_url" || return
        all_json=$(jq -s 'add' <<<"$all_json$release_json")
        result=$(pick_github_asset "$all_json" "$asset_pat" "$pre")
    done
    remote_etag="$first_etag"
    # auto: a stable release on any page beats a pre-release
    [[ -n "$result" ]] || result=$(pick_release_asset "$all_json" "$asset_pat")

    IFS=$'\t' read -r latest_tag asset_url remote_digest <<<"$result"
    asset_name=$(url_file_name "$asset_url")
}

# The tag decides, then the asset's digest: rolling releases (latest,
# continuous) re-upload under the same tag. $1 = the installed file.
github_up_to_date() {
    local sum
    debug "tag ${latest_tag:-?} vs installed ${current_version:-none}"
    [[ "$latest_tag" == "${current_version:-}" ]] || return 1
    # same tag, but rolling releases (latest, continuous) re-upload
    if [[ -n "${asset_digest:-}" ]]; then
        debug "same tag; asset digest ${remote_digest:0:23}… vs saved ${asset_digest:0:23}…"
        [[ "$remote_digest" == "$asset_digest" ]]
    elif [[ "$remote_digest" == sha256:* ]]; then
        debug "same tag, no saved digest: hashing the installed file once"
        read -r sum _ < <(sha256sum "$1" 2>/dev/null)
        [[ "sha256:${sum:-}" == "$remote_digest" ]]
    else
        return 0  # no sha256 to compare; adopt the upload time from now on
    fi
}

# make's link reader (update-tools make): the release, its asset and the pattern for it.
github_from_link() {
    local api_url
    repo="${link#*github.com/}"
    IFS=/ read -r owner project _ <<<"$repo"
    [[ -n "$owner" && -n "$project" ]] || make_die "no owner/repo in $link"
    repo="$owner/${project%.git}"
    PROGRESS_LABEL="$repo"
    api_url="https://api.github.com/repos/${repo}/releases?per_page=100"
    # the same URL resolve_latest_asset asks for, so its check comes from the cache
    github_releases "$api_url" || exit 1
    choose_asset "$release_json" '.assets[].name'
    manager=github allow_prereleases="$prerelease"
    asset_pattern '.assets[].name'
    default_name=$(clean_name "${repo#*/}")
}
