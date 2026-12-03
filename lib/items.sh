# shellcheck shell=bash disable=SC2154,SC2034
# items.sh: a mode's items: run_items walks the cfgs, process_item handles one
# (the same steps for every mode, with the module's hooks, whose defaults are
# here), and the results (report_up_to_date, the summary). Loaded by load.sh.
# SC2154: cfg keys and per-item variables are assigned outside this file.
# SC2034: it sets variables the progress display and the managers read.

# The "up to date" result, the same for every mode: the version, then the cfg
# saved (not with -c, which writes nothing). AppImages also get their desktop
# entry: rebuilt with its icon re-extracted under -f, like an update would,
# otherwise only recreated if it's missing.
report_up_to_date() {
    if [[ "$check_only" != true ]]; then
        save_update_metadata "$cfg_file"
        case "$ITEM_TYPE" in
            app)
                if [[ "$force" == true ]]; then
                    generate_desktop_entry "$name" "$installed_path"
                else
                    ensure_desktop_entry "$name" "$installed_path"
                fi
                ;;
        esac
    fi
    # the result line last, as after an update
    status_final "✓ up to date (${latest_tag:-$installed_file})"
    ITEM_OUTCOME=current
}

# Walks every cfg; a function of its own so -d can time the whole run. Each
# item's ITEM_OUTCOME (set by process_item when it ends well) is tallied for the
# summary; an item that ends without one has said why it was skipped or failed.
run_items() {
    local rc updated=0 installed=0 current=0 recent=0 unchecked=0
    local -a available=() problems=()
    for i in "${!cfg_files[@]}"; do
        commit_final
        ITEM_OUTCOME=""
        timed "" process_item "$i"; rc=$?
        if (( rc == 2 )); then
            # a GitHub rate limit: this item wasn't checked either
            unchecked=$(( ${#cfg_files[@]} - i ))
            break
        fi
        case "$ITEM_OUTCOME" in
            updated)   (( ++updated )) ;;
            installed) (( ++installed )) ;;
            current)   (( ++current )) ;;
            recent)    (( ++recent )) ;;
            available)
                available+=("$name")
                # the menu's list of updates to download
                [[ -n "${AVAILABLE_FILE:-}" ]] &&
                    printf '%s\t%s\t%s\n' "$ITEM_TYPE" "$name" "$ITEM_SHOWN" >> "$AVAILABLE_FILE"
                ;;
            *)         problems+=("$name") ;;
        esac
    done
    commit_final
    report_summary
    return 0
}

# A summary line: printed, and kept for the menu's download list (its header)
# when the menu asks for it with SUMMARY_FILE.
summary_say() {
    say "$1"
    [[ -n "${SUMMARY_FILE:-}" ]] && printf '%s\t%s\n' "$ITEM_TITLE" "$1" >> "$SUMMARY_FILE"
    return 0
}

# The mode's summary, after its last item: what went well in one line, then the
# items that need a look, by name, so a long run's failures can't hide in the
# scrollback. Reads run_items' tallies.
report_summary() {
    local line word
    local -a parts=()
    (( updated ))   && parts+=("$updated updated")
    (( installed )) && parts+=("$installed installed")
    (( current ))   && parts+=("$current up to date")
    (( recent ))    && parts+=("$recent checked recently")
    if (( ${#parts[@]} )); then
        printf -v line '%s, ' "${parts[@]}"
        summary_say "✓ ${line%, }"
    fi
    if (( ${#available[@]} )); then
        printf -v line '%s, ' "${available[@]}"
        word=updates; (( ${#available[@]} == 1 )) && word=update
        summary_say "⬆ ${#available[@]} $word available: ${line%, }"
    fi
    if (( ${#problems[@]} )); then
        printf -v line '%s, ' "${problems[@]}"
        summary_say "⚠ ${#problems[@]} skipped or failed: ${line%, }"
    fi
    (( unchecked )) && summary_say "⚠ $unchecked not checked (GitHub rate limit)"
    return 0
}

# Hooks a module may define, for the steps where the modes really differ; these
# defaults do nothing (item_stage: AppImages' staging). A hook that returns 1
# has said why and skips the item. ITEM_LOCALS names the variables a module's
# hooks share, made local to each item.
ITEM_LOCALS=()
item_setup()         { :; }   # after load_item (ISOs: "folder" and checksum)
item_prepare_check() { :; }   # before is_up_to_date (ISOs: fetch the checksum)
item_preflight()     { :; }   # before downloading (ISOs: free space)
# the staged download: next to the items (same disk, not RAM-backed /tmp), so
# installing is a rename; the asset's name keeps an archive's extension
item_stage()         { tmp_download="$TMP_DIR/download-$asset_name"; }
item_validate()      { :; }   # after downloading; may set new_file and candidate
item_extras()        { :; }   # after installing (AppImages: desktop entry; ISOs: checksum file)
# once per mode, after its last item, and from the EXIT trap after a Ctrl+C
# (AppImages: refresh the desktop database)
mode_finish()        { :; }

# One cfg: check it, and update it if needed. The same steps for every mode,
# with the module's hooks where they differ. Returns 2 to stop the whole run.
process_item() {
    local i="$1"
    local rc new_file new_name candidate target CHECKED_AGO
    (( ${#ITEM_LOCALS[@]} )) && local "${ITEM_LOCALS[@]}"
    cfg_file="${cfg_files[$i]}"
    name="${cfg_file##*/}"
    name="${name%.json}"

    PROGRESS_DONE=$i
    PROGRESS_LABEL="$name"
    STATUS=""
    block_redraw

    load_item "$cfg_file" || return 0
    debug "cfg: manager=${manager:-?} version=${current_version:-none} installed_file=${installed_file:-none} last_checked=${last_checked:-never}"
    item_setup || return 0

    installed_path=$(find_installed "$dir")
    if [[ -n "$installed_path" ]]; then
        debug "installed file: ${installed_path##*/}"
    else
        debug "not installed yet: installing it"
    fi

    # skip_checked and skip_hours in the settings file: once per 24 hours by default
    if [[ "$force" == false && -n "$installed_path" ]] && checked_recently; then
        status_final "✓ already checked $CHECKED_AGO ago (${current_version:-$installed_file})"
        ITEM_OUTCOME=recent
        case "$ITEM_TYPE" in
            app) [[ "$check_only" == true ]] || ensure_desktop_entry "$name" "$installed_path" ;;
        esac
        return 0
    fi

    # a 304 has no download URL, so ask for the full list when installing; -f
    # always does (a static item's etag is the file's ETag, still needed)
    if [[ "${manager:-}" == github && ( "$force" == true || -z "$installed_path" ) ]]; then
        etag=""
        if [[ -n "$installed_path" ]]; then
            debug "full release list requested (-f)"
        else
            debug "full release list requested (not installed yet)"
        fi
    fi
    resolve_latest_asset; rc=$?
    if (( rc == 2 )); then
        # every further GitHub request would fail the same way
        say "  ✗ stopping, $(( ${#cfg_files[@]} - i - 1 )) more $ITEM_EXT(s) not checked"
        return 2
    elif (( rc )); then
        return 0
    fi

    # nothing newer on the server, but the installed file is gone
    if (( remote_unchanged )) && [[ -z "$installed_path" ]]; then
        say "⚠ $name: ${installed_file:-its file} is missing and the server has nothing newer, skipping"
        return 0
    fi
    # nothing newer (an old ISO's checksum file may be gone with it)
    if (( remote_unchanged )); then
        report_up_to_date
        return 0
    fi
    item_prepare_check || return 0
    if [[ -n "$installed_path" ]] && is_up_to_date "$installed_path"; then
        report_up_to_date
        return 0
    fi

    # -c: report it, download and write nothing
    if [[ "$check_only" == true ]]; then
        ITEM_SHOWN=$(shown_version "$asset_name")
        status_final "⬆ update available: $ITEM_SHOWN"
        ITEM_OUTCOME=available
        return 0
    fi

    item_preflight || return 0

    if [[ -n "$installed_path" ]]; then
        status "⬆ updating"
    else
        status "⬇ installing"
    fi

    item_stage

    curl_takeover
    # curl -f: an HTTP error page must never replace a working item
    if ! curl_run -fL "${CURL_DL[@]}" --progress-bar "$asset_url" -o "$tmp_download"; then
        curl_abandon
        say "  ✗ Failed to download update for $name"
        rm -f "$tmp_download"
        return 0
    fi
    curl_handback
    debug "downloaded to $tmp_download"

    new_file="" candidate=""
    if ! item_validate; then
        rm -f "$tmp_download"
        rm -rf "$tmp_extract_dir"
        return 0
    fi
    # unless the hook chose otherwise: the download, under its upstream name
    new_file="${new_file:-$tmp_download}"
    candidate="${candidate:-$asset_name}"

    pick_name "$candidate"
    target="$dir/$new_name"

    # the installed version (and a stray file already using the new name) waits
    # in tmp/ until the new one is in place
    if ! set_aside "$installed_path" "$target"; then
        say "  ✗ $name: could not move the old version aside, nothing changed"
        rm -f "$tmp_download"
        rm -rf "$tmp_extract_dir"
        return 0
    fi

    # a rename on one disk; should it still fail, put the old version back
    begin_install "$target"
    if ! mv -f "$new_file" "$target"; then
        restore_previous
        say "  ✗ $name: could not install ${target##*/}, kept the old one"
        rm -f "$tmp_download"
        rm -rf "$tmp_extract_dir"
        return 0
    fi
    [[ -n "$ITEM_MODE" ]] && chmod "$ITEM_MODE" "$target"
    rm -f "$tmp_download"
    rm -rf "$tmp_extract_dir"
    debug "installed as ${target##*/}"
    drop_previous

    item_extras

    installed_file="$new_name"
    save_update_metadata "$cfg_file"
    status_final "✓ updated to $(shown_version "$installed_file")"
    # installed_path is still the old file's, empty on a first install
    ITEM_OUTCOME="${installed_path:+updated}"
    ITEM_OUTCOME="${ITEM_OUTCOME:-installed}"
}
