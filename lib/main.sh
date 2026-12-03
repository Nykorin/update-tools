# shellcheck shell=bash disable=SC2154
# main.sh: the command, update_tools: make and remove, the flags, the session
# log, then the menu or the modes (modes.sh). Loaded by load.sh.
# SC2154: cfg keys and per-item variables are assigned outside this file.

# The command, update-tools: -m picks the mode (all for all three); without it,
# the menu on a terminal with fzf (menu.sh), else all three. Exits 1 if a mode
# couldn't run. update-tools make … writes a cfg instead (make.sh), and
# update-tools remove … removes AppImages (remove_items, in
# modules/appimages-remove.sh).
# shellcheck disable=SC2034  # force, check_only, NOW and checked_at are read by the modes
update_tools() {
    local i arg
    force=false check_only=false
    # make (update-tools make …) writes a cfg and remove (update-tools remove
    # …) removes AppImages, instead of updating. Either may follow options
    # (update-tools -m apw make LINK), which it takes too.
    for (( i = 1; i <= $#; i++ )); do
        arg="${!i}"
        case "$arg" in
            -m|--mode|-r|--root) (( i++ )) ;;
            --mode=*|--root=*|-d|--debug|-c|--check|-f|--force) ;;
            make)
                make_cfg "${@:1:i-1}" "${@:i+1}"
                exit ;;
            remove)
                REMOVE=1
                set -- "${@:1:i-1}" "${@:i+1}"
                break ;;
            *) break ;;
        esac
    done
    parse_flags "$@"
    # one time for the whole run: what last_checked saves, and what it's compared with
    printf -v NOW '%(%s)T' -1
    printf -v checked_at '%(%FT%H:%M)T' "$NOW"
    start_log "$@"

    if [[ -z "$RUN_TYPE" ]] && menu_available; then
        run_menu
        exit
    fi
    case "$RUN_TYPE" in
        app|apw|iso) run_modes "$RUN_TYPE" ;;
        *)           run_modes app apw iso ;;
    esac
    exit
}
