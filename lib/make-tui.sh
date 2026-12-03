# shellcheck shell=bash disable=SC2154,SC2034
# make-tui.sh: the guided update-tools make. Loaded by load.sh. It reads
# (SC2154) and sets (SC2034) make_cfg's locals and variables that the shared
# libraries own.

# --- The guided version: update-tools make with no link, on a terminal with
# fzf (menu_available). It asks for what the flags would give (the kind, the
# link, stable or pre-releases), then for what make otherwise guesses or gives
# up on: the file when a release has several, the cfg's name, an ISO's folder
# and checksum file. Then it shows the cfg and asks before writing it. These
# set make_cfg's locals (bash's dynamic scope).
MAKE_TUI=0

# One choice from fzf: lines are VALUE<tab>TEXT; prints VALUE, nothing on Esc.
make_tui_pick() {
    local header="$1"; shift
    printf '%s\n' "$@" | menu_fzf --no-multi --header="$header" | cut -f1
}

# Nothing was written: the user stopped. Not an error.
make_tui_quit() { echo "nothing written" >&2; exit 0; }

# The kind: every one whose folder is there; the rest are named in the header.
make_tui_kind() {
    local m dir unavailable=""
    local -a lines=()
    for m in app apw iso; do
        ITEM_TYPE="$m"; item_settings
        if mode_dir; then
            lines+=("$(printf '%s\t%-20s %s' "$m" "$ITEM_TITLE" "$(tilde "$dir")")")
        else
            unavailable+=$(mode_dir_reason)
        fi
    done
    (( ${#lines[@]} )) || make_die "no folder to add an item to:$unavailable"
    type_arg=$(make_tui_pick "Add an item: what kind?  (Enter: choose, Esc: quit)${unavailable:+$'\n'Not available:$unavailable}" "${lines[@]}")
    [[ -n "$type_arg" ]] || make_tui_quit
}

# The link, and for GitHub whether pre-releases count.
make_tui_link() {
    echo "A GitHub, GitLab or Forgejo project (or one of its release files), or any download link:" >&2
    read -r -e -p "Link: " link || make_tui_quit
    link="${link#"${link%%[![:space:]]*}"}"; link="${link%"${link##*[![:space:]]}"}"
    [[ -n "$link" ]] || make_tui_quit
    if [[ -z "$prerelease" && "$link" == *github.com/* ]]; then
        prerelease=$(make_tui_pick "Which releases?  (Enter: choose, Esc: quit)" \
            $'false\tthe latest stable release (the default)' \
            $'true\tthe newest release, pre-releases included')
        [[ -n "$prerelease" ]] || make_tui_quit
    fi
}

# A release with several files that could be it: pick one (choose_asset).
make_tui_asset() {
    local a
    local -a lines=()
    for a in "$@"; do lines+=("$a"$'\t'"$a"); done
    asset=$(make_tui_pick "Release $tag has several files: which one?  (Enter: choose, Esc: quit)" "${lines[@]}")
    [[ -n "$asset" ]] || make_tui_quit
}

# The cfg's name, offered for editing; a taken one may be replaced (as -o),
# else it's asked again.
make_tui_name() {
    while :; do
        read -r -e -i "$default_name" -p "Name for the cfg: " name || make_tui_quit
        [[ -n "$name" ]] || make_tui_quit
        if [[ "$name" == */* || "$name" == .* ]]; then
            echo "  a name, without / and not starting with a dot" >&2
        elif [[ -e "$CFG_DIR/$name.json" ]] && (( ! overwrite )); then
            ask_yes "  $(tilde "$CFG_DIR/$name.json") already exists. Replace it?"
            case $? in
                0) overwrite=1; return 0 ;;
                2) make_tui_quit ;;
            esac
        else
            return 0
        fi
        default_name="$name"
    done
}

# An ISO's folder: one already on the drive, or a new one (relative to the
# root, made when the ISO is first downloaded).
make_tui_folder() {
    local f
    local -a lines=($'+\t+ a new folder')
    while IFS= read -r -d '' f; do
        lines+=("$f"$'\t'"$f")
    done < <(find "$dir" -mindepth 1 -maxdepth 4 -type d \( -name '.*' -prune -o -printf '%P\0' \) 2>/dev/null | sort -z)
    folder=$(make_tui_pick "Which folder holds this ISO?  (Enter: choose, Esc: quit)"$'\n'"Folders under $(tilde "$dir")" "${lines[@]}")
    [[ -n "$folder" ]] || make_tui_quit
    [[ "$folder" == + ]] || return 0
    while :; do
        read -r -e -i "$name" -p "New folder, under $(tilde "$dir")/: " folder || make_tui_quit
        folder="${folder%/}"
        [[ -n "$folder" ]] || make_tui_quit
        # the updater's own rules for "folder"
        if [[ "$folder" == /* || "/$folder/" == */../* ]]; then
            echo "  a folder under $(tilde "$dir"), without .." >&2
        else
            return 0
        fi
    done
}

# An ISO's checksum file, when none of the usual names was found: asked for,
# and tried with the ISO lookup itself; empty leaves it to be added by hand.
make_tui_checksum() {
    local c
    while [[ -z "$checksum" ]]; do
        echo "No checksum file found next to the ISO. A name or glob next to it, or a URL ({iso} is the ISO's name):" >&2
        read -r -e -p "Checksum file (empty: add it later): " c || make_tui_quit
        [[ -n "$c" ]] || return 0
        checksum="$c"
        # a miss is reported below, not logged
        if RUN_LOG="" item_prepare_check >/dev/null 2>&1; then
            debug "checksum file: $sum_url"
        else
            echo "  $asset_name isn't listed in $c (or it couldn't be fetched)" >&2
            checksum=""
        fi
    done
}
