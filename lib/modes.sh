# shellcheck shell=bash disable=SC2154
# modes.sh: the modes. run_modes runs each mode in its own subshell
# (run_mode), which loads that mode's module (lib/modules/: prepare_dir and the
# hooks) and walks its cfgs with the one process_item (items.sh). A subshell per
# mode keeps one mode's variables, traps and failures out of the next one when
# update-tools runs all three. Loaded by load.sh.
# SC2154: cfg keys and per-item variables are assigned outside this file.

# Each mode's settings, by ITEM_TYPE: ITEM_CMD (the command for it), ITEM_TITLE (its
# heading when update-tools runs all three),
# ITEM_EXT (its files' extension), ITEM_MODE (for installed files;
# empty leaves the mode alone), DEFAULT_DIR (from the settings file; empty when it
# isn't set there) and DIR_KEY (its key in that file), and for the
# folder-not-found error NOT_FOUND_HINT (may be empty) and ROOT_HINT (the -r
# advice, left out under update-tools, which refuses -r).
# shellcheck disable=SC2034  # used by the modules and the shared libraries
item_settings() {
    load_settings
    case "$ITEM_TYPE" in
        app)
            ITEM_CMD="update-tools -m app"
            ITEM_TITLE="AppImages"
            ITEM_EXT="appimage"
            ITEM_MODE="755"
            DIR_KEY="app_dir"
            DEFAULT_DIR="${app_dir:-$HOME/AppImages}"
            NOT_FOUND_HINT=""
            ROOT_HINT="Point to the AppImages folder with -r DIR."
            ;;

        apw)
            ITEM_CMD="update-tools -m apw"
            ITEM_TITLE="Archipelago worlds"
            ITEM_EXT="apworld"
            ITEM_MODE="644"
            DIR_KEY="apw_dir"
            DEFAULT_DIR="${apw_dir:-}"
            NOT_FOUND_HINT="Is the games drive mounted?"
            ROOT_HINT="Point to the folder with -r DIR."
            ;;

        iso)
            ITEM_CMD="update-tools -m iso"
            ITEM_TITLE="ISOs"
            ITEM_EXT="iso"
            # exFAT has no modes
            ITEM_MODE=""
            DIR_KEY="iso_dir"
            DEFAULT_DIR="${iso_dir:-}"
            NOT_FOUND_HINT="Is the Ventoy drive mounted?"
            ROOT_HINT="Point to it with -r DIR."
            ;;

        *)
            echo "ERROR: unknown updater type '$ITEM_TYPE'" >&2
            exit 1
            ;;
    esac
}

# Sets dir to the mode's folder (after item_settings): -r's, else the settings
# file's, without a trailing /. Returns 1 when none is set and 2 when it isn't
# there; each caller says so in its own words.
mode_dir() {
    dir="${ROOT_ARG:-$DEFAULT_DIR}"
    dir="${dir%/}"
    [[ -n "$dir" ]] || return 1
    [[ -d "$dir" ]] || return 2
}

# Why the mode's folder can't be used, as a line for a list of what isn't
# available (the menu's and guided make's first step); nothing when it can.
mode_dir_reason() {
    local dir
    mode_dir
    case $? in
        1) printf '\n  %s: no %s in %s' "$ITEM_TITLE" "$DIR_KEY" "$(tilde "$SETTINGS_FILE")" ;;
        2) printf '\n  %s: %s not found.%s' "$ITEM_TITLE" "$(tilde "$dir")" "${NOT_FOUND_HINT:+ $NOT_FOUND_HINT}" ;;
    esac
}

# The mode's own code. One source line per module so shellcheck can follow it.
load_module() {
    case "$ITEM_TYPE" in
        app)
            # shellcheck source=lib/modules/appimages.sh
            source "$LIB_DIR/modules/appimages.sh" || return 1
            # shellcheck source=lib/modules/appimages-desktop.sh
            source "$LIB_DIR/modules/appimages-desktop.sh" || return 1
            # shellcheck source=lib/modules/appimages-remove.sh
            source "$LIB_DIR/modules/appimages-remove.sh" ;;
        apw)
            # shellcheck source=lib/modules/apworlds.sh
            source "$LIB_DIR/modules/apworlds.sh" ;;
        iso)
            # shellcheck source=lib/modules/isos.sh
            source "$LIB_DIR/modules/isos.sh" ;;
    esac
}

# One mode, app, apw or iso. It runs in a subshell, so its exit 1 (folder or
# command missing) ends only that mode.
# shellcheck disable=SC2034  # its locals are read by the module's process_item
run_mode() {
    local rc
    ITEM_TYPE="$1"
    item_settings
    load_module || exit 1

    mode_dir; rc=$?
    # -r is advice only for a mode run on its own
    (( rc )) && [[ "$RUN_TYPE" != "$ITEM_TYPE" ]] && ROOT_HINT=""
    case $rc in
        1)  echo "ERROR: no folder set for $ITEM_TITLE: add $DIR_KEY=DIR to $(tilde "$SETTINGS_FILE").${ROOT_HINT:+ $ROOT_HINT}" >&2
            exit 1 ;;
        2)  echo "ERROR: $dir not found.${NOT_FOUND_HINT:+ $NOT_FOUND_HINT}${ROOT_HINT:+ $ROOT_HINT}" >&2
            exit 1 ;;
    esac
    # the scripts' own folder in the item folder (dot-prefixed: Archipelago
    # skips it in custom_worlds): db/ holds the cfgs, tmp/ the staged downloads
    # and old versions during an install, on the items' own disk
    ROOT_DIR="$dir"
    CFG_DIR="$dir/.update-tools/db"
    TMP_DIR="$dir/.update-tools/tmp"

    require_cmds "$ITEM_TYPE"
    mkdir -p "$CFG_DIR"
    prepare_dir

    start_run

    # remove (AppImages only, parse_flags makes sure): no updates in this run
    if (( REMOVE )); then
        remove_items "${REMOVE_NAMES[@]}"; rc=$?
        mode_finish
        return "$rc"
    fi

    shopt -s nullglob
    local cfg_files=("$CFG_DIR"/*.json) f
    # the menu's choice of single items, by name (empty: all of them)
    if [[ -n "${MODE_ITEMS[$ITEM_TYPE]:-}" ]]; then
        local -a chosen=()
        for f in "${cfg_files[@]}"; do
            f="${f##*/}"
            [[ $'\n'"${MODE_ITEMS[$ITEM_TYPE]}"$'\n' == *$'\n'"${f%.json}"$'\n'* ]] && chosen+=("$CFG_DIR/$f")
        done
        cfg_files=("${chosen[@]}")
    fi
    # the layout from before 2026-11-07 isn't read any more
    [[ -d "$dir/.cfg" ]] && say "⚠ $dir/.cfg is ignored: cfgs are NAME.json in .update-tools/db now"
    if (( ${#cfg_files[@]} == 0 )); then
        say "⚠ no *.json files in $CFG_DIR, nothing to do"
        return 0
    fi
    init_progress "${#cfg_files[@]}"

    # the per-item variables all three share; process_item declares the rest
    local i cfg_file name installed_path

    timed "total" run_items

    mode_finish
    finish_progress
}

# The menu's choice of single items per mode (newline-separated names), read by
# run_mode; a mode not in it runs all its items.
declare -A MODE_ITEMS=()
# Set by the menu: a heading for every mode, with HEADING_NOTE after the title.
ALWAYS_HEADINGS=0 HEADING_NOTE=""

# Runs each mode in its own subshell, under a ▶ heading when there's more than
# one (or the menu asks for it), carrying on past one that can't run. Returns
# 1 if any couldn't, after a ⚠ skipped: line when there were several.
run_modes() {
    local m list rc
    local -a skipped=()
    for m in "$@"; do
        ITEM_TYPE="$m"; item_settings
        if (( $# > 1 || ALWAYS_HEADINGS )); then
            printf '%s▶ %s%s%s\n' "$C_BOLD$C_CYAN" "$ITEM_TITLE" "${HEADING_NOTE:+: $HEADING_NOTE}" "$C_R"
            run_log "▶ $ITEM_TITLE${HEADING_NOTE:+: $HEADING_NOTE}"
        fi
        # a mode's error (it couldn't run) goes to the session log too
        if [[ -n "${RUN_LOG:-}" ]]; then
            ( run_mode "$m" ) 2> >(tee -a "$RUN_LOG" >&2); rc=$?
        else
            ( run_mode "$m" ); rc=$?
        fi
        if (( rc )); then
            skipped+=("$ITEM_TITLE")
            [[ -n "${SUMMARY_FILE:-}" ]] && printf '%s\t%s\n' "$ITEM_TITLE" "⚠ couldn't run" >> "$SUMMARY_FILE"
        fi
    done
    (( ${#skipped[@]} == 0 )) && return 0
    if (( $# > 1 )); then
        printf -v list '%s, ' "${skipped[@]}"
        list="⚠ skipped: ${list%, }"
        run_log "$list"
        paint list "$list"
        printf '%s\n' "$list"
    fi
    return 1
}
