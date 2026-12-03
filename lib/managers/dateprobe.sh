# shellcheck shell=bash disable=SC2154,SC2034
# dateprobe.sh: the dateprobe manager (a {date} in the URL, tried from today
# back, for servers without a listing). Loaded by load.sh.
# SC2154: cfg keys and per-item variables are assigned outside this file.
# SC2034: the results (latest_tag, asset_url …) are read outside it.

# Sets the resolve_latest_asset results from the newest date found.
dateprobe_resolve() {
    require_keys "dateprobe manager" url || return 1
    # no listing (Nobara's bucket): try dates from today back, stopping
    # at the installed one; each try is one small HEAD request, on the
    # checksum file when the cfg names one
    local cand probe day day_s now cur_date=""
    [[ "${installed_file:-}" =~ [0-9]{4}-[0-9]{2}-[0-9]{2} ]] && cur_date="${BASH_REMATCH[0]}"
    printf -v now '%(%s)T' -1
    for (( day = 0; day <= ${probe_days:-90}; day++ )); do
        printf -v day_s '%(%F)T' $(( now - day * 86400 ))
        [[ -n "$cur_date" && "$day_s" < "$cur_date" ]] && break
        cand="${url//\{date\}/$day_s}"
        probe="$cand"
        if [[ -n "${checksum:-}" ]]; then
            probe="${checksum//\{iso\}/${cand##*/}}"
            [[ "$probe" == *://* ]] || probe="${cand%/*}/$probe"
        fi
        if curl -fsI "${CURL_META[@]}" -o /dev/null "$probe"; then
            asset_url="$cand"
            break
        fi
    done
    if [[ -z "$asset_url" && -n "$cur_date" ]]; then
        # nothing newer: what's installed is the latest
        latest_tag="$installed_file" asset_name="$installed_file" remote_unchanged=1
        debug "no build newer than $cur_date on the server"
        return 0
    elif [[ -z "$asset_url" ]]; then
        say "⚠ ${PROGRESS_LABEL:-}: no ${url##*/} found in the last ${probe_days:-90} days, skipping"
        return 1
    fi
    asset_name=$(url_file_name "$asset_url")
    latest_tag="$asset_name"
}
