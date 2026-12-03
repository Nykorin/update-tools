# shellcheck shell=bash disable=SC2154,SC2034
# jsonfeed.sh: the jsonfeed manager (a JSON feed of versions and file names).
# Loaded by load.sh.
# SC2154: cfg keys and per-item variables are assigned outside this file.
# SC2034: the results (latest_tag, asset_url …) are read outside it.

# Sets the resolve_latest_asset results from the feed's newest entry.
jsonfeed_resolve() {
    require_keys "jsonfeed manager" feed_url channel arch_key download_base || return 1
    local feed_json
    if ! feed_json=$(curl -fsL "${CURL_META[@]}" "$feed_url"); then
        say "⚠ ${PROGRESS_LABEL:-}: could not fetch $feed_url, skipping"
        return 1
    fi
    latest_tag=$(jq -r --arg ch "$channel" '.[$ch][0].version' <<<"$feed_json")
    asset_name=$(jq -r --arg ch "$channel" --arg arch "$arch_key" \
        '.[$ch][0].appimage[] | select(.["build-id"] | test($arch)) | .filename' <<<"$feed_json")

    if [[ -z "$asset_name" || "$asset_name" == "null" ]]; then
        say "⚠ ${PROGRESS_LABEL:-}: could not find AppImage asset for arch $arch_key"
        return 1
    fi
    # {minor_version} is the version's first two parts (3.2 for 3.2.6)
    if [[ "$download_base" == *"{minor_version}"* && ! "$latest_tag" =~ ^([0-9]+\.[0-9]+) ]]; then
        say "⚠ ${PROGRESS_LABEL:-}: no minor version in feed version '$latest_tag', skipping"
        return 1
    fi
    asset_url="${download_base//\{minor_version\}/${BASH_REMATCH[1]:-}}"
    asset_url="${asset_url//\{filename\}/$asset_name}"
}
