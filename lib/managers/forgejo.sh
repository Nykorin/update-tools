# shellcheck shell=bash disable=SC2154,SC2034
# forgejo.sh: the forgejo manager (Forgejo and Gitea servers: Codeberg,
# git.es-de.org) and its requests. Loaded by load.sh.
# SC2154: cfg keys and per-item variables are assigned outside this file.
# SC2034: the results (latest_tag, asset_url …) are read outside it.

# The API address of a Forgejo or Gitea project (Codeberg, git.es-de.org) from
# its web address however it was copied (a trailing /, .git, or a page under
# the project): https://HOST/api/v1/repos/OWNER/REPO. Returns 1 without OWNER
# and REPO.
forgejo_api_url() {
    local host path owner project
    [[ "$1" =~ ^(https?://[^/]+)/+(.*)$ ]] || return 1
    host="${BASH_REMATCH[1]}" path="${BASH_REMATCH[2]}"
    IFS=/ read -r owner project _ <<<"$path"
    project="${project%.git}"
    [[ -n "$owner" && -n "$project" ]] || return 1
    printf '%s/api/v1/repos/%s/%s' "$host" "$owner" "$project"
}

# Sets release_json for Forgejo project $1 (its web address), newest release
# first, fetching each project once per run (call it directly, never inside
# $(...)). 50 releases, the API's largest page. Returns 1 to skip this item.
declare -A FORGEJO_CACHE=()
forgejo_releases() {
    local api_url response code
    if ! api_url=$(forgejo_api_url "$1"); then
        say "⚠ ${PROGRESS_LABEL:-}: repo_url '$1' isn't a project address (https://HOST/OWNER/REPO), skipping"
        return 1
    fi
    api_url+="/releases?limit=50"
    if [[ -n "${FORGEJO_CACHE[$api_url]+set}" ]]; then
        release_json="${FORGEJO_CACHE[$api_url]}"
        debug "Forgejo $api_url: from this run's cache"
        return 0
    fi
    response=$(curl -sL "${CURL_META[@]}" -w '\n%{http_code}' "$api_url")
    code="${response##*$'\n'}"
    release_json="${response%$'\n'*}"
    debug "Forgejo $api_url → HTTP $code"
    case "$code" in
        200) FORGEJO_CACHE[$api_url]="$release_json"; return 0 ;;
        404) say "⚠ ${PROGRESS_LABEL:-}: project $1 not found (HTTP 404), skipping" ;;
        000) say "⚠ ${PROGRESS_LABEL:-}: no response from ${api_url%%/api/*}, skipping" ;;
        *)   say "⚠ ${PROGRESS_LABEL:-}: release list of $1 failed (HTTP $code), skipping" ;;
    esac
    return 1
}

# Sets the resolve_latest_asset results from the newest suitable release.
forgejo_resolve() {
    # Forgejo and Gitea (Codeberg, git.es-de.org): GitHub's release
    # format, without digests or ETags, so the tag alone decides
    require_keys "forgejo manager" repo_url || return 1
    local asset_pat release_json result pre
    asset_regex forgejo || return 1
    prerelease_flag || return 1
    forgejo_releases "$repo_url" || return 1
    result=$(pick_github_asset "$release_json" "$asset_pat" "$pre")
    if [[ -z "$result" && "${allow_prereleases:-auto}" == auto ]]; then
        result=$(pick_github_asset "$release_json" "$asset_pat" true)
    fi
    IFS=$'\t' read -r latest_tag asset_url _ <<<"$result"
    asset_name="${asset_url%%\?*}"; asset_name="${asset_name##*/}"
}
