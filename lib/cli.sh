# shellcheck shell=bash disable=SC2154
# cli.sh: the flags (parse_flags, set_mode) and yes/no questions (ask_yes); the
# help is in help.sh. Loaded by load.sh.
# SC2154: cfg keys and per-item variables are assigned outside this file.

ROOT_ARG=""
# What -m asked for: app, apw or iso, all (all three, no menu), or empty
# (no -m: the menu on a terminal, all three otherwise).
RUN_TYPE=""
# update-tools remove: REMOVE=1, with the AppImages to remove (cfg names) in
# REMOVE_NAMES; none means pick them with fzf. Implies -m app.
REMOVE=0 REMOVE_NAMES=()

# Sets RUN_TYPE (-m), force, check_only, DEBUG, REMOVE_NAMES (the words after
# remove, with REMOVE set by update_tools) and ROOT_ARG (-r, only with -m app,
# apw or iso); -h prints usage (remove's help after remove), and a bad option
# prints it to stderr.
# shellcheck disable=SC2034  # force and check_only are read by the modes
parse_flags() {
    local m
    while (( $# )); do
        case "$1" in
            -m|--mode|--mode=*)
                if [[ "$1" == --mode=* ]]; then
                    m="${1#--mode=}"
                else
                    m="${2:-}"; (( $# > 1 )) && shift
                fi
                case "$m" in
                    all) RUN_TYPE=all ;;
                    "")  echo "${0##*/}: ${1%%=*} needs a mode" >&2; usage >&2; exit 2 ;;
                    app|appimages|apw|apworlds|iso|isos) set_mode "$m"; RUN_TYPE="$MODE" ;;
                    *)   echo "${0##*/}: unknown mode '$m' (app, apw, iso or all)" >&2; usage >&2; exit 2 ;;
                esac ;;
            -c|--check) check_only=true ;;
            -f|--force) force=true ;;
            -r|--root|--root=*)
                if [[ "$1" == --root=* ]]; then
                    ROOT_ARG="${1#--root=}"
                else
                    ROOT_ARG="${2:-}"; (( $# > 1 )) && shift
                fi
                # empty would quietly fall back to the mode's real folder
                if [[ -z "$ROOT_ARG" ]]; then
                    echo "${0##*/}: ${1%%=*} needs a folder" >&2; usage >&2; exit 2
                fi ;;
            -d|--debug) DEBUG=1 ;;
            -h|--help|--help=*)
                if [[ "$1" == --help=* ]]; then
                    m="${1#--help=}"
                elif [[ -n "${2:-}" && "$2" != -* ]]; then
                    m="$2"
                elif (( REMOVE )); then
                    help_remove | paint_text; exit 0
                else
                    usage | paint_text; exit 0
                fi
                # a wrong topic's error first, outside the pipe (its exit 2)
                [[ " $HELP_TOPICS " == *" $m "* ]] || help_topic "$m"
                help_topic "$m" | paint_text; exit 0 ;;
            -*|"")      echo "${0##*/}: unknown option '$1'" >&2; usage >&2; exit 2 ;;
            *)
                # remove's NAMEs: cfg names, never paths
                if (( ! REMOVE )); then
                    echo "${0##*/}: unknown argument '$1'" >&2; usage >&2; exit 2
                fi
                if [[ "$1" == */* || "$1" == . || "$1" == .. ]]; then
                    echo "${0##*/} remove: NAME is an AppImage's cfg name (db/NAME.json), not '$1'" >&2
                    exit 2
                fi
                REMOVE_NAMES+=("${1%.json}") ;;
        esac
        shift
    done
    if (( REMOVE )); then
        case "$RUN_TYPE" in
            "")  RUN_TYPE=app ;;
            app) ;;
            *)   echo "${0##*/} remove: only AppImages can be removed (-m app)" >&2; exit 2 ;;
        esac
    fi
    case "$RUN_TYPE" in
        app|apw|iso) ;;
        *)
            if [[ -n "$ROOT_ARG" ]]; then
                echo "${0##*/}: -r needs -m app, apw or iso (each mode has its own folder)" >&2
                exit 2
            fi ;;
    esac
}

# MODE, the short name for either spelling of mode $1 (-m, here and in
# update-tools make).
# shellcheck disable=SC2034  # MODE is read by make_cfg
set_mode() {
    case "$1" in
        app|appimages) MODE=app ;;
        apw|apworlds)  MODE=apw ;;
        iso|isos)      MODE=iso ;;
        *)
            echo "${0##*/}: unknown type '$1' (app, apw or iso)" >&2; usage >&2; exit 2
            ;;
    esac
}

# Asks $1, then [y/N] (or [Y/n] when $2 is y, the answer for Enter). Returns 0
# for yes, 1 for no, 2 when nothing could be read (end of input).
ask_yes() {
    local answer default="${2:-n}" hint="[y/N]"
    [[ "$default" == y ]] && hint="[Y/n]"
    read -r -p "$1 $hint " answer || return 2
    answer="${answer,,}"
    [[ "${answer:-$default}" == y || "$answer" == yes ]]
}
