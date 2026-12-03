# shellcheck shell=bash disable=SC2154,SC2034
# common-manager.sh: what every manager shares: the curl timeouts (the
# downloads, ISO checksums and make use them too), resolve_latest_asset, which
# hands the item to its manager's NAME_resolve (lib/managers/NAME.sh), the
# up-to-date test (NAME_up_to_date where a manager has its own, else the
# version), and the asset patterns of the release managers. Loaded by load.sh
# before the managers.
# SC2154: cfg keys and per-item variables are assigned outside this file.
# SC2034: the results (latest_tag, asset_url …) are read outside it.

# A server that accepts the connection and then never answers would hang a run.
# Small requests get a hard limit; downloads only fail when they stall, so a
# big ISO on a slow line still finishes.
CURL_META=(--connect-timeout 20 --max-time 120)
CURL_DL=(--connect-timeout 20 --speed-limit 1024 --speed-time 60)

# $1 with its %XX escapes decoded (a space, accented letters), except those
# that would make a bad file name here, on exFAT or in a desktop entry's Exec
# line: control characters and / \ : * ? " < > | % ` $ stay escaped.
url_decode() {
    local s="$1" out="" hex ch
    while [[ "$s" =~ %([0-9A-Fa-f]{2}) ]]; do
        hex="${BASH_REMATCH[1]}"
        out+="${s%%"${BASH_REMATCH[0]}"*}"
        s="${s#*"${BASH_REMATCH[0]}"}"
        printf -v ch '%b' "\\x$hex"
        if (( 16#$hex < 32 || 16#$hex == 127 )) || [[ "$ch" == [/\\:*?\"\<\>\|%\`\$] ]]; then
            out+="%$hex"
        else
            out+="$ch"
        fi
    done
    printf '%s' "$out$s"
}

# The file name a download URL $1 ends in: no query string, escapes decoded.
url_file_name() {
    local s="${1%%\?*}"
    url_decode "${s##*/}"
}

# GETs $1, following redirects, into HTTP_BODY and HTTP_CODE (000 when the
# server never answered). Returns curl's status. Call it directly, never inside
# $(...), or the results stay in the subshell.
http_get() {
    local response rc
    response=$(curl -sL "${CURL_META[@]}" -w '\n%{http_code}' "$1"); rc=$?
    HTTP_CODE="${response##*$'\n'}"
    HTTP_BODY="${response%$'\n'*}"
    return "$rc"
}

# ---------------------------------------------------------------------------
# Asset patterns (github, gitlab, forgejo)
# ---------------------------------------------------------------------------
# A shell glob as an anchored regex: * and ? are wildcards, [...] stays a
# character class, and every other regex character matches literally.
glob_to_regex() {
    local p="$1" out="" ch i
    for (( i = 0; i < ${#p}; i++ )); do
        ch="${p:i:1}"
        case "$ch" in
            '*') out+='.*' ;;
            '?') out+='.' ;;
            '.'|"\\"|'^'|'$'|'+'|'('|')'|'{'|'}'|'|') out+="\\$ch" ;;
            *)   out+="$ch" ;;
        esac
    done
    printf '^%s$' "$out"
}

# Sets asset_pat, the anchored regex an asset's name must match: repo_regex as
# written (for what a glob can't say, like SoH-.*(\.appimage|-Linux\.zip)), or
# the repo_filename glob converted. $1 = the manager, for the messages. Returns
# 1, having said why, unless exactly one of them is set and the regex compiles.
asset_regex() {
    if [[ -n "${repo_regex:-}" && -n "${repo_filename:-}" ]]; then
        say "⚠ ${PROGRESS_LABEL:-}: set repo_filename or repo_regex, not both, skipping"
        return 1
    elif [[ -n "${repo_regex:-}" ]]; then
        asset_pat="^(?:$repo_regex)\$"
        # jq fails on a regex it can't compile, before any request is made
        if ! jq -n --arg r "$asset_pat" '"" | test($r)' >/dev/null 2>&1; then
            say "⚠ ${PROGRESS_LABEL:-}: repo_regex '$repo_regex' isn't a valid regex, skipping"
            return 1
        fi
    elif [[ -n "${repo_filename:-}" ]]; then
        asset_pat=$(glob_to_regex "$repo_filename")
    else
        say "⚠ ${PROGRESS_LABEL:-}: $1 manager needs repo_filename or repo_regex, skipping"
        return 1
    fi
    debug "asset pattern: $asset_pat"
}

# ---------------------------------------------------------------------------
# Shared asset resolution
# Sets: latest_tag  asset_url  asset_name  remote_length  remote_modified
#       remote_digest  remote_etag  remote_unchanged (github 304, dateprobe
#       with nothing newer)
# Returns 0 on success, 1 on failure, 2 if GitHub is rate limiting
# ---------------------------------------------------------------------------
resolve_latest_asset() {
    latest_tag="" asset_url="" asset_name="" remote_length="" remote_modified=""
    remote_digest="" remote_etag="" remote_unchanged=0

    # a manager is a NAME_resolve function; the name check keeps a cfg value
    # from naming any other function
    if [[ ! "${manager:-}" =~ ^[a-z]+$ ]] || ! declare -F "${manager}_resolve" >/dev/null; then
        say "⚠ ${PROGRESS_LABEL:-}: unknown or missing manager '${manager:-}', skipping"
        return 1
    fi
    "${manager}_resolve" || return
    # unchanged (github's 304, dateprobe with nothing newer): no URL needed
    (( remote_unchanged )) && return 0

    if [[ -z "$asset_url" || "$asset_url" == "null" ]]; then
        say "⚠ ${PROGRESS_LABEL:-}: could not resolve download URL, skipping"
        return 1
    fi
    debug "latest ($manager): ${latest_tag:-?}, ${asset_name:-?}${remote_digest:+, ${remote_digest:0:23}…}"
    debug "download URL: $asset_url"
    # here, not in static_resolve, so -d prints it after the URL
    [[ "$manager" == static ]] && debug "server says ${remote_length:-?} bytes, last modified ${remote_modified:-?}"
    return 0
}

# The version to show for a result: latest_tag, plus file name $1 in brackets
# unless the tag already ends in it (a static tag ends in -NAME, a dirlist tag
# is the name). Not a substring test: pokemon_emerald.apworld ends in
# emerald.apworld.
shown_version() {
    local shown="${latest_tag:-}" file="${1:-}"
    if [[ -n "$file" && "$shown" != "$file" && "$shown" != *"-$file" ]]; then
        shown="${shown:+$shown (}$file${shown:+)}"
    fi
    printf '%s\n' "$shown"
}

# Returns 0 if the item is already up to date. $1 = the installed file, hashed
# once for github cfgs saved before asset_digest, and for ISOs without an
# iso_hash for the checksum's algorithm.
is_up_to_date() {
    (( remote_unchanged )) && return 0
    # ISOs compare checksums whatever the manager; algo and want come from
    # isos.sh's item_prepare_check
    if [[ "${ITEM_TYPE:-}" == iso ]]; then
        if [[ "${iso_hash:-}" != "$algo:"* ]]; then
            status "🔍 hashing ${1##*/}"
            iso_hash="$algo:$(hash_file "$algo" "$1")"
        fi
        debug "installed ${iso_hash:0:23}… vs expected $algo ${want:0:16}…"
        [[ "$iso_hash" == "$algo:$want" ]]
        return
    fi
    if declare -F "${manager}_up_to_date" >/dev/null; then
        "${manager}_up_to_date" "$1"
        return
    fi
    debug "version ${latest_tag:-?} vs installed ${current_version:-none}"
    [[ "$latest_tag" == "${current_version:-}" ]]
}
