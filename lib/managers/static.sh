# shellcheck shell=bash disable=SC2154,SC2034
# static.sh: the static manager (a fixed URL, compared by size, date, ETag and
# name). static_head serves ISOs and make too. Loaded by load.sh.
# SC2154: cfg keys and per-item variables are assigned outside this file.
# SC2034: the results (latest_tag, asset_url …) are read outside it.

# The static manager's lookup: one HEAD request that follows redirects. Sets
# asset_url (where it landed), asset_name, remote_length, remote_modified,
# remote_etag, and latest_tag: static-SIZE-ETAG-NAME, leaving out what the
# server didn't send (Beeper and LM Studio put the version in the name, Mudlet
# only in the size). Returns 1 to skip the item.
static_head() {
    local url="$1" curl_out headers part
    # curl -f: a 404 or a timeout leaves nothing to compare, so skip the item
    if ! curl_out=$(curl -fsIL "${CURL_META[@]}" -w '\n%{url_effective}' "$url"); then
        say "⚠ ${PROGRESS_LABEL:-}: could not reach $url, skipping"
        return 1
    fi
    asset_url="${curl_out##*$'\n'}"
    headers="${curl_out%$'\n'*}"

    remote_length=$(awk 'tolower($0) ~ /content-length/{v=$2} END{gsub(/\r/,"",v); print v}' <<<"$headers")
    remote_modified=$(awk 'tolower($0) ~ /last-modified/{sub(/^[^:]*:[ ]*/,""); v=$0} END{gsub(/\r/,"",v); print v}' <<<"$headers")
    # some servers send no size on HEAD; their ETag still tells a new file apart
    remote_etag=$(awk 'tolower($1) == "etag:" {sub(/^[^:]*:[ ]*/,""); v=$0} END{gsub(/\r/,"",v); print v}' <<<"$headers")
    remote_etag="${remote_etag#W/}"

    [[ -z "$asset_url" ]] && asset_url="$url"
    # redirects can land on signed URLs with a long query string
    asset_name="${asset_url%%\?*}"; asset_name="${asset_name##*/}"
    latest_tag="static"
    for part in "$remote_length" "${remote_etag//\"/}" "$asset_name"; do
        [[ -n "$part" ]] && latest_tag+="-$part"
    done
    return 0
}

# Sets the resolve_latest_asset results from one HEAD request.
static_resolve() {
    require_keys "static manager" url || return 1
    static_head "$url" || return 1
}

# Up to date when everything both the server and the cfg have agrees.
static_up_to_date() {
    debug "size ${remote_length:-?} vs saved ${content_length:-none}, modified ${remote_modified:-?} vs saved ${last_modified:-none}, ETag ${remote_etag:-none} vs saved ${etag:-none}"
    if [[ -z "$remote_length$remote_modified$remote_etag" ]]; then
        say "⚠ ${PROGRESS_LABEL:-}: the server gives no size, date or ETag, so it can't tell whether it changed; downloading again"
        return 1
    fi
    # compare only what the server sent and the cfg has saved; with
    # nothing to compare (a new cfg), it isn't up to date
    local known=0 changed=0
    # the version ends in the file's name (static-SIZE-ETAG-NAME): a URL
    # that now lands on another file isn't up to date, even at the same
    # size and date. A version saved before names were in it
    # (static-SIZE or the ETag) can't tell, so the other checks decide.
    local unnamed="static-${remote_length:-${remote_etag//\"/}}"
    if [[ -n "${current_version:-}" && "$current_version" != "$unnamed" &&
          "$current_version" != *"-$asset_name" ]]; then
        debug "file name changed: now $asset_name, saved version $current_version"
        return 1
    fi
    [[ -n "$remote_length" && -n "${content_length:-}" ]] && { known=1; [[ "$remote_length" == "$content_length" ]] || changed=1; }
    [[ -n "$remote_modified" && -n "${last_modified:-}" ]] && { known=1; [[ "$remote_modified" == "$last_modified" ]] || changed=1; }
    [[ -n "$remote_etag" && -n "${etag:-}" ]] && { known=1; [[ "$remote_etag" == "$etag" ]] || changed=1; }
    (( known && ! changed ))
}
