# shellcheck shell=bash disable=SC2154,SC2034
# appimages-remove.sh: update-tools remove (remove_items, and pick_installed
# for the list). Part of the AppImages module, which load_module (modes.sh)
# loads for -m app, in that mode's own subshell, so the function names don't
# clash with the other modules. It reads (SC2154) and sets (SC2034) variables
# that the shared libraries own.

# remove without a NAME: the installed AppImages (cfgs whose installed_file is still
# there) in fzf, several can be marked; prints the chosen cfg names. Esc
# chooses none.
pick_installed() {
    local f name file size
    local -a lines=()
    for f in "$CFG_DIR"/*.json; do
        [[ -f "$f" ]] || continue
        name="${f##*/}"; name="${name%.json}"
        file=$(jq -r '.state.installed_file // empty' "$f" 2>/dev/null)
        [[ -n "$file" && -f "$dir/$file" ]] || continue
        size=$(du -h --apparent-size "$dir/$file" 2>/dev/null); size="${size%%$'\t'*}"
        lines+=("$(printf '%s\t%-28s %-52s %6s' "$name" "$name" "$file" "$size")")
    done
    if (( ${#lines[@]} == 0 )); then
        say "⚠ no installed AppImages in $(tilde "$dir")"
        return 0
    fi
    printf '%s\n' "${lines[@]}" |
        menu_fzf --header="Uninstall which AppImages?  (Tab: mark, Enter: go, Esc: quit)" |
        cut -f1
}

# update-tools remove: removes each app named (by its cfg name), or picked
# (pick_installed): the AppImage, its desktop entry, its icon (icons/NAME.* and
# icons/ICON.*, unless another entry names ICON too), then db/NAME.desktop and
# the cfg, last, so an interrupted removal can be run again. On a terminal it lists every app's
# files and asks once; -c only lists them. Returns 1 if any app wasn't found
# or wasn't removed in full.
remove_items() {
    local name cfg_file entry icon f failed=0 shown
    local -a files names=()
    local -A plan=()

    if (( $# == 0 )); then
        if ! menu_available; then
            say "✗ remove without a name needs a terminal and fzf; name the AppImage: update-tools remove NAME"
            return 1
        fi
        mapfile -t names < <(pick_installed)
        (( ${#names[@]} )) || return 0
        set -- "${names[@]}"
        names=()
    fi

    # what each app removes, as newline-separated paths
    for name; do
        PROGRESS_LABEL="$name"
        cfg_file="$CFG_DIR/$name.json"
        if [[ ! -f "$cfg_file" ]]; then
            say "✗ $name: no cfg ($(tilde "$cfg_file")), nothing uninstalled"
            failed=1; continue
        fi
        # an unreadable cfg can't say which AppImage is the app's
        if ! load_item "$cfg_file"; then
            failed=1; continue
        fi

        files=()
        f=$(find_installed "$dir"); [[ -n "$f" ]] && files+=("$f")
        [[ -z "${installed_file:-}" || -n "$f" ]] || say "⚠ $name: $installed_file is already gone"
        entry=$(desktop_entry_path "$name")
        # the icon the entry names, as generate_desktop_entry chose it
        icon=""
        if [[ -f "$entry" ]]; then
            files+=("$entry")
            icon=$(sed -n '/^Icon=/{s///;s/\r$//;p;q}' "$entry")
        fi
        icon="${icon:-${icon_name:-$name}}"
        [[ "$icon" == */* ]] && icon="$name"
        # an icon another entry names stays (two apps with one icon_name)
        if [[ "$icon" != "$name" ]] &&
           grep -qlx --exclude="${entry##*/}" "Icon=$icon" "$APPS_DIR"/*.desktop 2>/dev/null; then
            debug "icon $icon kept: another desktop entry names it"
            icon="$name"
        fi
        icon_tests "$name" "$icon"
        while IFS= read -r -d '' f; do files+=("$f"); done < <(
            find "$ICONS_DIR" -maxdepth 1 \( "${ICON_TESTS[@]}" \) -print0 2>/dev/null)
        f=$(desktop_sidecar "$name"); [[ -f "$f" ]] && files+=("$f")
        files+=("$cfg_file")

        [[ -v "plan[$name]" ]] || names+=("$name")
        printf -v "plan[$name]" '%s\n' "${files[@]}"
    done
    PROGRESS_LABEL=""
    (( ${#names[@]} )) || return "$failed"

    if [[ "$check_only" == true ]]; then
        for name in "${names[@]}"; do
            mapfile -t files <<<"${plan[$name]%$'\n'}"
            printf -v shown '%s, ' "${files[@]##*/}"
            say "$name: would remove ${shown%, }"
        done
        return "$failed"
    fi
    if [[ -t 0 && -t 1 ]]; then
        for name in "${names[@]}"; do
            say "$name: removes"
            while IFS= read -r f; do say "  $(tilde "$f")"; done <<<"${plan[$name]%$'\n'}"
        done
        f="${names[*]}"
        (( ${#names[@]} > 1 )) && f="${#names[@]} AppImages (${f// /, })"
        if ! ask_yes "Uninstall $f?"; then
            say "nothing uninstalled"
            return "$failed"
        fi
    fi

    for name in "${names[@]}"; do
        PROGRESS_LABEL="$name"
        cfg_file="$CFG_DIR/$name.json"
        entry=$(desktop_entry_path "$name")
        mapfile -t files <<<"${plan[$name]%$'\n'}"
        printf -v shown '%s, ' "${files[@]##*/}"
        # the cfg last: if anything fails, it's still there for another try
        for f in "${files[@]}"; do
            [[ "$f" == "$cfg_file" ]] && continue
            if ! rm -f "$f"; then
                say "✗ $name: could not remove $(tilde "$f"), kept its cfg"
                failed=1; continue 2
            fi
            [[ "$f" == "$entry" ]] && DESKTOP_DB_DIRTY=1
        done
        if ! rm -f "$cfg_file"; then
            say "✗ $name: could not remove $(tilde "$cfg_file")"
            failed=1; continue
        fi
        say "✓ $name: uninstalled (${shown%, })"
    done
    PROGRESS_LABEL=""
    return "$failed"
}
