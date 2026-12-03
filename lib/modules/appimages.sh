# shellcheck shell=bash disable=SC2154,SC2034
# appimages.sh: the AppImage updater's prepare_dir and process_item
# hooks (install_name, archives, the desktop entry); appimages-desktop.sh and
# appimages-remove.sh hold the rest. Part of the AppImages module, which load_module (modes.sh)
# loads for -m app, in that mode's own subshell, so the function names don't
# clash with the other modules. It reads (SC2154) and sets (SC2034) variables
# that the shared libraries own.

ITEM_LOCALS=(install_as)

# Optional install_name: the app is installed under that name instead of its
# upstream one ({name} is the cfg name; .AppImage is added when missing). An
# app already installed under another name is renamed now, so the change
# applies without waiting for an update.
item_setup() {
    install_as=""
    [[ -z "${install_name:-}" ]] && return 0
    install_as="${install_name//\{name\}/$name}"
    # a path, or what the desktop entry's Exec line can't take plainly
    if [[ "$install_as" == */* || "$install_as" == . || "$install_as" == .. \
          || "$install_as" == *[\"\`\$\\%]* ]]; then
        say "⚠ $name: install_name must be a file name, not '$install_name', skipping"
        return 1
    fi
    [[ "${install_as,,}" == *.appimage ]] || install_as+=".AppImage"
    debug "install_name: $install_as"

    local old_path; old_path=$(find_installed "$dir")
    [[ -z "$old_path" || "$installed_file" == "$install_as" || "$check_only" == true ]] && return 0
    if [[ -e "$dir/$install_as" ]]; then
        say "⚠ $name: $install_as already exists, not renaming $installed_file"
        return 0
    fi
    if ! mv -f "$old_path" "$dir/$install_as"; then
        say "  ✗ $name: could not rename $installed_file to $install_as"
        return 0
    fi
    say "  ✓ $name: renamed $installed_file to $install_as"
    installed_file="$install_as"
    save_state "$cfg_file" "installed_file=$installed_file"
    # the entry's Exec and TryExec name the file
    generate_desktop_entry "$name" "$dir/$install_as"
    return 0
}

# Archived AppImages: extract, then install the AppImage inside (new_file, under
# its own name). A plain AppImage keeps the defaults. install_name replaces
# either name.
item_validate() {
    tmp_extract_dir=""
    case "$asset_name" in
        *.tar.gz|*.tgz|*.tar.xz|*.tar.bz2|*.tar|*.zip)
            tmp_extract_dir="$TMP_DIR/archive"
            rm -rf "$tmp_extract_dir"
            mkdir -p "$tmp_extract_dir"
            if ! extract "$tmp_download" "$tmp_extract_dir"; then
                say "  ✗ Failed to extract archive for $name"
                return 1
            fi
            new_file=$(find "$tmp_extract_dir" -iname "*.appimage" -type f -print -quit)
            debug "archive holds ${new_file:-no AppImage}"
            if [[ -z "$new_file" ]]; then
                say "  ✗ No AppImage found inside extracted archive for $name"
                return 1
            fi
            candidate="${new_file##*/}"
            ;;
    esac
    [[ -n "$install_as" ]] && candidate="$install_as"
    return 0
}

item_extras() {
    generate_desktop_entry "$name" "$target"
}

prepare_dir() {
    ICONS_DIR="$dir/.update-tools/icons"
    mkdir -p "$ICONS_DIR"
    # entries name their icon, and the desktop looks for icons no theme has in
    # ~/.icons, not here
    if [[ "$(readlink -f "$HOME/.icons")" != "$(readlink -f "$ICONS_DIR")" ]]; then
        say "⚠ ~/.icons doesn't lead to $ICONS_DIR, so icons your theme lacks won't show (ln -s '$ICONS_DIR' ~/.icons)"
    fi
    # anything left here is from an interrupted earlier run: an old version goes
    # back first, the rest is thrown away
    recover_previous
    rm -rf "$TMP_DIR"
    mkdir -p "$TMP_DIR"
}
