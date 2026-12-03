# shellcheck shell=bash disable=SC2154,SC2034
# appimages-desktop.sh: desktop entries and their icons, and the desktop
# database (mode_finish). Part of the AppImages module, which load_module (modes.sh)
# loads for -m app, in that mode's own subshell, so the function names don't
# clash with the other modules. It reads (SC2154) and sets (SC2034) variables
# that the shared libraries own.

APPS_DIR="$HOME/.local/share/applications"
desktop_entry_path() { echo "$APPS_DIR/${1}.desktop"; }

# Set when an entry is written or removed, so mode_finish refreshes the
# desktop database once per run.
DESKTOP_DB_DIRTY=0

# The database (mimeinfo.cache) maps MIME types to entries; an entry written by
# an update may list other types than before, so any write counts. A missing
# update-desktop-database (desktop-file-utils) only warns: the entries work
# without it, only "Open with" lags.
mode_finish() {
    (( DESKTOP_DB_DIRTY )) || return 0
    DESKTOP_DB_DIRTY=0
    PROGRESS_LABEL="desktop database"
    if ! command -v update-desktop-database &>/dev/null; then
        say "⚠ update-desktop-database not found (desktop-file-utils), the desktop database wasn't refreshed"
        return 0
    fi
    if update-desktop-database -q "$APPS_DIR" 2>/dev/null; then
        debug "refreshed ($(tilde "$APPS_DIR"))"
    else
        say "⚠ update-desktop-database $(tilde "$APPS_DIR") failed"
    fi
    return 0
}

# Writes the entry if it's missing, or if db/NAME.desktop no longer matches
# it (an edited file applies on the next run).
ensure_desktop_entry() {
    local entry; entry=$(desktop_entry_path "$1")
    if [[ ! -f "$entry" ]] ||
       { [[ -f "$(desktop_sidecar "$1")" ]] && [[ "$(render_desktop_file "$1" "$2")" != "$(<"$entry")" ]]; }; then
        generate_desktop_entry "$1" "$2"
    fi
}

# Your own entry for app $1, used instead of the AppImage's.
desktop_sidecar() { echo "$CFG_DIR/$1.desktop"; }

# db/NAME.desktop for app $1 with {appimage} replaced by $2, quoted on Exec
# lines (which split on spaces).
render_desktop_file() {
    local line file="$2" exec_file="$2"
    [[ "$exec_file" =~ [^A-Za-z0-9._/+-] ]] && exec_file="\"$exec_file\""
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%$'\r'}"
        if [[ "$line" == Exec=* ]]; then
            printf '%s\n' "${line//\{appimage\}/"$exec_file"}"
        else
            printf '%s\n' "${line//\{appimage\}/"$file"}"
        fi
    done < "$(desktop_sidecar "$1")"
}

# Sets ICON_TESTS to find's tests for an icon named $1, $2, … in any of the
# extensions, any case; they go inside \( … \).
icon_tests() {
    local n e
    ICON_TESTS=()
    for n; do
        for e in png svg xpm ico; do ICON_TESTS+=(-o -iname "$n.$e"); done
    done
    ICON_TESTS=("${ICON_TESTS[@]:1}")
}

icon_exists() {
    icon_tests "$2"
    find -L "$1" -maxdepth 1 \( "${ICON_TESTS[@]}" \) -print -quit 2>/dev/null
}

# Removes the icons in $1 named $2, $3, ... (any of the extensions, any case).
remove_icons() {
    icon_tests "${@:2}"
    find "$1" -maxdepth 1 \( "${ICON_TESTS[@]}" \) -delete
}

# $1 dir, $2 maxdepth (empty = unlimited), $3 non-empty = pick by version sort
# (scalable first, else the largest size). Needed for icon-theme trees, where
# find's own order is arbitrary and could hand back a 16x16 icon.
find_icon() {
    local -a args=(-L "$1")
    [[ -n "$2" ]] && args+=(-maxdepth "$2")
    args+=(\( -iname "*.png" -o -iname "*.svg" \))
    if [[ -n "${3:-}" ]]; then
        find "${args[@]}" 2>/dev/null | sort -rV | head -n 1
    else
        find "${args[@]}" -print -quit 2>/dev/null
    fi
}

generate_desktop_entry() {
    local name="$1" appimage_file="$2"
    local desktop_dest; desktop_dest=$(desktop_entry_path "$name")
    mkdir -p "$ICONS_DIR" "${desktop_dest%/*}"
    local tmp_extract="$TMP_DIR/desktop"
    rm -rf "$tmp_extract"
    mkdir -p "$tmp_extract"
    DESKTOP_TMP="$tmp_extract"

    if ! (cd "$tmp_extract" && "$appimage_file" --appimage-extract &>/dev/null); then
        say "  ✗ Failed to extract AppImage contents for $name"
        rm -rf "$tmp_extract"; DESKTOP_TMP=""; return 1
    fi

    local squashfs_root="$tmp_extract/squashfs-root"
    local embedded_desktop
    embedded_desktop=$(find -L "$squashfs_root" -maxdepth 1 -iname "*.desktop" -print -quit)
    [[ -z "$embedded_desktop" ]] && \
        embedded_desktop=$(find "$squashfs_root" -maxdepth 3 -iname "*.desktop" -print -quit)

    # db/NAME.desktop replaces the AppImage's own entry, verbatim
    local own_entry="" sidecar; sidecar=$(desktop_sidecar "$name")
    if [[ -f "$sidecar" ]]; then
        if grep -q '^\[Desktop Entry\][[:space:]]*$' "$sidecar"; then
            own_entry=1
            debug "desktop entry from ${sidecar##*/}"
        else
            say "  ⚠ $name: ${sidecar##*/} has no [Desktop Entry] line, using the AppImage's own"
        fi
    fi

    # The entry names its icon instead of pointing at a file, so the icon theme
    # supplies it when it has one. ~/.icons -> icons/ is the fallback (the icon
    # spec's lookup of unthemed icons, by exact name), so the file is saved
    # under that name too.
    local icon="${icon_name:-}"
    if [[ -z "$icon" && -n "$own_entry" ]]; then
        icon=$(sed -n '/^Icon=/{s///;s/\r$//;p;q}' "$sidecar")
    elif [[ -z "$icon" && -n "$embedded_desktop" ]]; then
        icon=$(sed -n '/^Icon=/{s///p;q}' "$embedded_desktop")
    fi
    icon="${icon%.png}"; icon="${icon%.svg}"; icon="${icon%.xpm}"
    # a path instead of a name, or none at all
    [[ -z "$icon" || "$icon" == */* ]] && icon="$name"
    debug "icon name: $icon${icon_name:+ (icon_name)}"

    # Re-extracted every time, so a changed icon in a new release comes along.
    # The old file goes first (it may have another extension or name); an
    # AppImage without an icon leaves whatever is there, such as one added by
    # hand. Tiers, in priority order, as "dir:maxdepth:sorted".
    local icon_src="" tier icon_dir maxdepth sorted
    for tier in "$squashfs_root:1:" "$squashfs_root/usr/share/icons::sorted" "$squashfs_root::"; do
        IFS=: read -r icon_dir maxdepth sorted <<<"$tier"
        icon_src=$(find_icon "$icon_dir" "$maxdepth" "$sorted")
        [[ -n "$icon_src" ]] && break
    done
    local old_icon
    if [[ -n "$icon_src" ]]; then
        remove_icons "$ICONS_DIR" "$name" "$icon"
        cp -L "$icon_src" "$ICONS_DIR/$icon.${icon_src##*.}"
        status "🖼 icon extracted"
    else
        # one added by hand under the cfg name follows the entry's icon name
        old_icon=$(icon_exists "$ICONS_DIR" "$name")
        if [[ -n "$old_icon" && -z "$(icon_exists "$ICONS_DIR" "$icon")" ]]; then
            mv -f "$old_icon" "$ICONS_DIR/$icon.${old_icon##*.}"
        fi
        [[ -z "$(icon_exists "$ICONS_DIR" "$icon")" ]] && say "  ⚠ No icon found for $name"
    fi

    # Exec splits on spaces unless quoted (an install_name may have them)
    local exec_file="$appimage_file" sed_file sed_exec
    [[ "$exec_file" =~ [^A-Za-z0-9._/+-] ]] && exec_file="\"$exec_file\""
    sed_file="${appimage_file//&/\\&}"; sed_file="${sed_file//|/\\|}"
    sed_exec="${exec_file//&/\\&}"; sed_exec="${sed_exec//|/\\|}"
    # Written to a temp file and renamed into place, read-only: apps that write
    # their own entry on every start (Beeper, Stability Matrix) open the file to
    # write it, which a read-only file refuses, so the entry stays this one
    # (both apps catch the error). The temp file is hidden and ends in .tmp, so
    # no launcher reads it.
    local entry_tmp="${desktop_dest%/*}/.${desktop_dest##*/}.tmp"
    DESKTOP_ENTRY_TMP="$entry_tmp"
    if [[ -n "$own_entry" ]]; then
        render_desktop_file "$name" "$appimage_file" > "$entry_tmp"
        status "󰴚 desktop entry written from ${sidecar##*/}"
    elif [[ -n "$embedded_desktop" ]]; then
        sed -e "s|^Icon=.*|Icon=$icon|" \
            -e "s|^TryExec=.*|TryExec=$sed_file|" \
            -e "s|^Exec=.*|Exec=env DESKTOPINTEGRATION=1 $sed_exec %f|" \
            "$embedded_desktop" > "$entry_tmp"
        status "󰴚 desktop entry built from embedded metadata"
    else
        cat > "$entry_tmp" <<EOF
[Desktop Entry]
Type=Application
Name=$name
Icon=$icon
TryExec=$appimage_file
Exec=env DESKTOPINTEGRATION=1 $exec_file %f
Categories=Utility;
X-AppImage-Name=$name
EOF
        say "  ⚠ No embedded .desktop found, generated minimal entry for $name"
    fi
    if ! { chmod 444 "$entry_tmp" && mv -f "$entry_tmp" "$desktop_dest"; }; then
        say "  ✗ $name: could not write ${desktop_dest##*/}"
        rm -f "$entry_tmp"
    else
        DESKTOP_DB_DIRTY=1
    fi
    DESKTOP_ENTRY_TMP=""
    rm -rf "$tmp_extract"
    DESKTOP_TMP=""
}
