# shellcheck shell=bash disable=SC2154,SC2034
# make.sh: update-tools make, which writes a new item's cfg from a link, for
# update-tools to install on its next run (it was the make-update-cfg command
# until 2026-11-24). Loaded by load.sh. It reads (SC2154) and sets (SC2034)
# variables that the shared libraries and the ISO module own.

# clean_name's patterns need extglob when the function is read, not only when
# it runs
shopt -s extglob

# the command as its messages name it
MAKE_CMD="${0##*/} make"

# The help of update-tools make (make -h, or make without arguments).
make_usage() {
    cat <<EOF
Usage: $MAKE_CMD -m TYPE [OPTIONS] LINK [NAME]
       $MAKE_CMD -m TYPE -u LINK [OPTIONS] [NAME]
       $MAKE_CMD [-m TYPE]          (guided, on a terminal with fzf)
Write a cfg for a new AppImage, Archipelago world or ISO, read from LINK. The
next update-tools run installs it. Without LINK, on a terminal with fzf, it
asks for each part instead (the kind too, unless -m gives it), lets you pick a
release's file and an ISO's folder, and shows the cfg before writing it.

LINK: a GitHub, GitLab or Forgejo/Gitea project (Codeberg and self-hosted
      ones), or one of its release assets (to choose between several); any
      other URL is a fixed download (static).
NAME: the cfg's name (default: from the repo or the file name).

Options:
  -m, --mode TYPE   app (appimages), apw (apworlds) or iso (isos); required
                    with LINK
  -u, --url LINK    the link, instead of as the first argument
  -l, --latest      the latest stable release (the default; GitHub, Forgejo)
  -p, --prerelease  the newest release, pre-releases included (GitHub,
                    Forgejo)
  -o, --overwrite   replace NAME's cfg if there is one (a new link for it),
                    keeping its own keys (install_name, icon_name, folder …)
                    and what is installed
  -r, --root DIR    the item folder (default: the mode's, as in update-tools)
  -d, --debug       explain each decision (or DEBUG=1)
  -h, --help        show this help
EOF
}

make_die() { echo "$MAKE_CMD: $*" >&2; exit 1; }
# a usage error: the message, then the help
make_bad() { echo "$MAKE_CMD: $*" >&2; make_usage >&2; exit 2; }

# A cfg name from a file or repo name: no extension, arch or version, lowercase,
# and _ for anything but letters, digits, - and _.
clean_name() {
    local n="$1"
    n="${n%.@(AppImage|appimage|apworld|iso|zip|tar.*)}"
    n="${n//@([-_.])@(x86[-_]64|amd64|x64)/}"
    n="${n%%[-_]?(v)[0-9]*}"
    n="${n,,}"
    printf '%s' "${n//[^a-z0-9_-]/_}"
}

# Asset names a TYPE can install: the type's own file first, else an archive
# holding one.
asset_patterns() {
    case "$ITEM_TYPE" in
        app) printf '%s\n' '\.appimage$' '\.(zip|tar\.[a-z0-9]+)$' ;;
        apw) printf '%s\n' '\.apworld$' '\.zip$' ;;
        iso) printf '%s\n' '\.iso$' ;;
    esac
}

# "TAG<tab>NAME<tab>NAME…" for the newest release with an asset matching $2:
# stable only, or any with -p (prerelease=true). $1 = the release list, $3 =
# the jq path to a release's asset names (GitHub and GitLab differ).
release_assets() {
    jq -r --arg pat "$2" --argjson pre "$prerelease" "
        if type != \"array\" then empty else
            [ .[] | select((.draft // false) | not)
              | { tag: .tag_name, pre: (.prerelease // false),
                  names: [ $3 | select(test(\$pat; \"i\")) ] }
              | select(.names | length > 0) ]
            | (if \$pre then .[0] else map(select(.pre | not))[0] end) // empty
            | [.tag] + .names | @tsv
        end" <<<"$1" 2>/dev/null
}

# Sets tag and asset from release list $1 ($2 = the jq path to asset names):
# the asset LINK names (or $wanted, set by the caller), else the only candidate.
# Several candidates without a choice end the script with the list.
choose_asset() {
    local pat found
    local -a names keep
    while read -r pat; do
        found=$(release_assets "$1" "$pat" "$2")
        [[ -n "$found" ]] && break
    done < <(asset_patterns)
    if [[ -z "$found" ]]; then
        [[ "$prerelease" == true ]] && make_die "no release has a .$ITEM_EXT asset (or an archive) to install"
        make_die "no stable release has a .$ITEM_EXT asset (or an archive) to install; -p takes pre-releases too"
    fi
    IFS=$'\t' read -ra names <<<"$found"
    tag="${names[0]}"; names=("${names[@]:1}")
    debug "release $tag has ${#names[@]} candidate(s): ${names[*]}"

    if [[ -z "${wanted:-}" ]]; then
        wanted="${link%%\?*}"; wanted="${wanted##*/}"
    fi
    for asset in "${names[@]}"; do
        [[ "$asset" == "$wanted" ]] && { debug "the link names $asset"; return 0; }
    done
    # builds for other systems or architectures can't run here
    keep=()
    for asset in "${names[@]}"; do
        [[ "${asset,,}" =~ (aarch64|arm64|armhf|armv7|(^|[-_.])(win(dows)?(32|64)?|mac(os)?|osx|darwin)([-_.]|$)) ]] || keep+=("$asset")
    done
    if (( ${#keep[@]} == 0 )); then
        printf '%s: release %s has only builds for other systems:\n' "$MAKE_CMD" "$tag" >&2
        printf '  %s\n' "${names[@]}" >&2
        exit 1
    fi
    names=("${keep[@]}")
    if (( ${#names[@]} > 1 )) && (( MAKE_TUI )); then
        make_tui_asset "${names[@]}"
        return 0
    fi
    if (( ${#names[@]} > 1 )); then
        printf '%s: release %s has several assets; pass the link of the one you want:\n' "$MAKE_CMD" "$tag" >&2
        printf '  %s\n' "${names[@]}" >&2
        exit 1
    fi
    asset="${names[0]}"
}

# A string as a regex that matches it literally.
regex_escape() {
    local s="$1" out="" ch i
    for (( i = 0; i < ${#s}; i++ )); do
        ch="${s:i:1}"
        case "$ch" in
            '.'|'^'|'$'|'*'|'+'|'?'|'('|')'|'['|']'|'{'|'}'|'|'|"\\") out+="\\$ch" ;;
            *) out+="$ch" ;;
        esac
    done
    printf '%s' "$out"
}

# Sets repo_filename to the asset's name with its version (the tag, with or
# without its v) replaced by *, so the next release still matches. When that
# glob also matches another asset of the release (Obsidian-*.AppImage takes
# Obsidian-1.14.4-arm64.AppImage too), sets repo_regex instead, with a version
# that can't hold a "-". $1 = the jq path to a release's asset names.
asset_pattern() {
    local t ver="" names re
    names=$(jq -r --arg t "$tag" ".[] | select(.tag_name == \$t) | $1" <<<"$release_json" 2>/dev/null)
    for t in "$tag" "${tag#[vV]}"; do
        if [[ "$t" =~ [0-9] && "$asset" == *"$t"* ]]; then
            ver="$t"
            break
        fi
    done
    if [[ -z "$ver" ]]; then
        repo_filename="$asset"
        return
    fi
    repo_filename="${asset//"$ver"/*}"
    (( $(grep -cE "$(glob_to_regex "$repo_filename")" <<<"$names") > 1 )) || return 0
    debug "$repo_filename also matches other assets; using a regex"
    re=$(regex_escape "$asset")
    re="${re//"$(regex_escape "$ver")"/$(regex_escape "${ver%%[0-9]*}")[0-9][0-9A-Za-z.+~]*}"
    if (( $(grep -cE "^($re)\$" <<<"$names") == 1 )); then
        repo_filename="" repo_regex="$re"
        return 0
    fi
    # neither picks only this asset, so a later release could resolve to one
    # of the others (the updater takes the first match): write nothing
    printf '%s: in release %s, no pattern matches only %s; it also matches:\n' "$MAKE_CMD" "$tag" "$asset" >&2
    grep -E "^($re)\$" <<<"$names" | grep -vxF -- "$asset" | sed 's/^/  /' >&2
    printf 'Write the cfg by hand, with a "repo_regex" that matches only the file you want.\n' >&2
    exit 1
}

# Sets checksum to the first checksum file next to the ISO that lists it, tried
# through the ISO module's own lookup. Empty when none does. The link's own name
# covers a redirect (Garuda: latest.iso.sha256); the glob, which needs a
# server listing, goes last (Fedora's Fedora-KDE-…-CHECKSUM).
find_checksum() {
    # the misses are expected: not in the session log either
    local c given="${url:-}" RUN_LOG=""
    given="${given%%\?*}"; given="${given##*/}"
    for c in '{iso}.sha256' '{iso}.sha256sum' '{iso}.sha512' '{iso}.sha512sum' \
             '{iso}-CHECKSUM' '{iso}.CHECKSUM' ${given:+"$given.sha256"} \
             SHA256SUMS SHA256SUMS.txt SHA512SUMS sha256sums.txt sha512sums.txt \
             sha256sum.txt CHECKSUM CHECKSUMS CHECKSUMS.txt '*CHECKSUM*'; do
        checksum="$c"
        if item_prepare_check >/dev/null 2>&1; then
            debug "checksum file: $sum_url"
            return 0
        fi
    done
    checksum=""
}

make_cfg() {
    local -a args=() pairs=() given_args=("$@")
    local link="" name name_arg default_name cfg owner project tag asset wanted="" other
    local ROOT_ARG="" type_arg="" prerelease="" given overwrite=0 old_json=""
    while (( $# )); do
        case "$1" in
            -m|--mode)
                [[ -n "${2:-}" ]] || make_bad "$1 needs a type"
                type_arg="$2"; shift ;;
            --mode=*)
                type_arg="${1#--mode=}"
                [[ -n "$type_arg" ]] || make_bad "--mode needs a type" ;;
            -u|--url)
                [[ -n "${2:-}" ]] || make_bad "$1 needs a link"
                link="$2"; shift ;;
            --url=*)
                link="${1#--url=}"
                [[ -n "$link" ]] || make_bad "--url needs a link" ;;
            -l|--latest|-p|--prerelease)
                given=false; [[ "$1" == -p || "$1" == --prerelease ]] && given=true
                [[ -n "$prerelease" && "$prerelease" != "$given" ]] && make_bad "-l and -p can't be used together"
                prerelease="$given" ;;
            -r|--root)
                [[ -n "${2:-}" ]] || make_bad "$1 needs a folder"
                ROOT_ARG="$2"; shift ;;
            --root=*)
                ROOT_ARG="${1#--root=}"
                [[ -n "$ROOT_ARG" ]] || make_bad "--root needs a folder" ;;
            -o|--overwrite) overwrite=1 ;;
            -d|--debug) DEBUG=1 ;;
            -h|--help)  make_usage | paint_text; exit 0 ;;
            -*)         make_bad "unknown option '$1'" ;;
            *)          args+=("$1") ;;
        esac
        shift
    done
    # no link: the guided version on a terminal with fzf (it asks for the
    # kind unless -m gave it); otherwise the help, or what's missing
    if (( ${#args[@]} == 0 )) && [[ -z "$link" ]] && menu_available; then
        MAKE_TUI=1
        [[ -n "$type_arg" ]] || make_tui_kind
        make_tui_link
    fi
    (( ${#args[@]} )) || [[ -n "$type_arg$link" ]] || { make_usage | paint_text; exit 0; }
    [[ -n "$type_arg" ]] || make_bad "need -m TYPE"
    if [[ -z "$link" ]]; then
        (( ${#args[@]} )) || make_bad "need a LINK"
        link="${args[0]}"; args=("${args[@]:1}")
    fi
    (( ${#args[@]} <= 1 )) || make_bad "too many arguments: ${args[*]}"
    name_arg="${args[0]:-}"
    # checked here, so a wrong type shows this help, not update-tools'
    case "$type_arg" in
        app|appimages|apw|apworlds|iso|isos) set_mode "$type_arg" ;;
        *) make_bad "unknown type '$type_arg' (app, apw or iso)" ;;
    esac
    prerelease="${prerelease:-false}"
    [[ "$link" == *://* ]] || link="https://$link"
    # only now, as for update-tools: -h and usage errors leave no log
    printf -v NOW '%(%s)T' -1
    start_log make "${given_args[@]}"

    ITEM_TYPE="$MODE"
    item_settings
    mode_dir
    case $? in
        1) make_die "no folder set for $ITEM_TITLE: add $DIR_KEY=DIR to $(tilde "$SETTINGS_FILE"), or use -r DIR" ;;
        2) make_die "$dir not found.${NOT_FOUND_HINT:+ $NOT_FOUND_HINT}" ;;
    esac
    CFG_DIR="$dir/.update-tools/db"
    require_cmds "$ITEM_TYPE"
    [[ "$ITEM_TYPE" == iso ]] && load_module
    start_run
    printf -v checked_at '%(%FT%H:%M)T' "$NOW"

    unset "${CFG_KEYS[@]}"
    case "$link" in
        *://github.com/*|*://www.github.com/*) github_from_link ;;
        *://gitlab.com/*)                      gitlab_from_link ;;
        *)  if forgejo_is_project; then forgejo_from_link; else static_from_link; fi ;;
    esac
    # only GitHub and Forgejo mark pre-releases
    [[ "$manager" != github && "$manager" != forgejo && "$prerelease" == true ]] && say "⚠ -p only applies to GitHub and Forgejo releases, ignored"

    if (( MAKE_TUI )); then
        make_tui_name
    else
        name="${name_arg:-$default_name}"
    fi
    [[ -n "$name" && "$name" != */* ]] || make_die "can't make a cfg name from the link; pass NAME"
    cfg="$CFG_DIR/$name.json"
    if [[ -e "$cfg" ]]; then
        (( overwrite )) || make_die "$(tilde "$cfg") already exists (-o replaces it)"
        old_json=$(jq --indent 2 'if type == "object" then . else error("not a JSON object") end' "$cfg" 2>&1) ||
            make_die "$(tilde "$cfg") can't be read (${old_json##*$'\n'}); fix or remove it first"
    fi
    PROGRESS_LABEL="$name"

    # what update-tools will find, with the cfg as written
    resolve_latest_asset || exit 1
    debug "resolves to ${latest_tag:-?}: $asset_name"
    if [[ -n "${asset:-}" && "$asset_name" != "$asset" ]]; then
        make_die "the cfg would find $asset_name, not $asset; nothing written"
    fi

    if [[ "$ITEM_TYPE" == iso ]]; then
        # a replaced cfg keeps its folder, and its checksum while that still
        # lists the new file
        folder="" checksum=""
        if [[ -n "$old_json" ]]; then
            folder=$(jq -r '.folder | strings' <<<"$old_json")
            checksum=$(jq -r '.checksum | strings' <<<"$old_json")
            if [[ -n "$checksum" ]] && ! RUN_LOG="" item_prepare_check >/dev/null 2>&1; then
                debug "the old checksum $checksum doesn't list $asset_name; looking again"
                checksum=""
            fi
        fi
        [[ -n "$checksum" ]] || find_checksum
        (( MAKE_TUI )) && make_tui_checksum
        if [[ -n "$folder" ]]; then
            debug "keeping the replaced cfg's folder: $folder"
        elif (( MAKE_TUI )); then
            make_tui_folder
        else
            folder="$name"
        fi
        [[ -n "$checksum" ]] || say "⚠ $name: no checksum file found next to the ISO; add \"checksum\" by hand (required)"
        pairs+=("folder=$folder")
    fi
    pairs+=("manager=$manager")
    case "$manager" in
        github) pairs+=("repo=$repo") ;;
        gitlab|forgejo) pairs+=("repo_url=$repo_url") ;;
        static) pairs+=("url=$url") ;;
    esac
    [[ -n "${repo_filename:-}" ]] && pairs+=("repo_filename=$repo_filename")
    [[ -n "${repo_regex:-}" ]] && pairs+=("repo_regex=$repo_regex")
    [[ -n "${allow_prereleases:-}" ]] && pairs+=("allow_prereleases=$allow_prereleases")
    [[ -n "${checksum:-}" ]] && pairs+=("checksum=$checksum")

    # several worlds may share a repo, so this is only a warning; one file at a
    # time, so a broken cfg can't hide the others
    for other in "$CFG_DIR"/*.json; do
        [[ -f "$other" && "$other" != "$cfg" ]] || continue
        if jq -e --arg repo "${repo:-}" --arg repo_url "${repo_url:-}" --arg url "${url:-}" \
              '($repo != "" and .repo == $repo) or ($repo_url != "" and .repo_url == $repo_url)
               or ($url != "" and .url == $url)' "$other" &>/dev/null; then
            say "⚠ $name: ${other##*/} already uses this ${repo:+repo}${repo_url:+repo}${url:+URL}"
        fi
    done

    # the link as the comment, then the keys in the order above
    local pair json line
    local -a kv=()
    for pair in "${pairs[@]}"; do kv+=("${pair%%=*}" "${pair#*=}"); done
    json=$(jq -n --indent 2 --arg link "$link" '($ARGS.positional) as $a
        | {comment: $link} + ([range(0; $a | length; 2) as $i | {($a[$i]): $a[$i + 1]}] | add)' \
        --args "${kv[@]}") || make_die "could not build the cfg"
    # Replacing: keep the keys that don't belong to a manager, and what is
    # installed (current_version too, so the same release isn't fetched
    # again). The old manager's ETag, digest, size and date go, and so does
    # last_checked, so the next run checks the new link at once.
    if [[ -n "$old_json" ]]; then
        json=$(jq --indent 2 --argjson old "$old_json" '. as $new
            | $new + ($old | {install_name, icon_name, apworld_filename, checksum_save}
                           | with_entries(select(.value != null)))
            | (($old.state // {}) | if type == "object" then {installed_file, current_version, iso_hash, checksum_file}
                                    | with_entries(select(.value != null)) else {} end) as $st
            | if ($st | length) > 0 then . + {state: $st} else . end' <<<"$json") ||
            make_die "could not build the cfg"
    fi
    if (( MAKE_TUI )); then
        # the question before writing, so not in the session log
        [[ -n "$old_json" ]] && printf '%s\n    %s\n' "Replacing $(tilde "$cfg"):" "${old_json//$'\n'/$'\n'    }"
        printf '%s\n    %s\n' "${old_json:+With: }$(tilde "$cfg") (${tag:+$tag: }$asset_name):" "${json//$'\n'/$'\n'    }"
        ask_yes "Write it?" y || make_tui_quit
    fi
    mkdir -p "$CFG_DIR"
    # the old cfg goes to the session log, the only copy of it kept
    if [[ -n "$old_json" ]] && (( ! MAKE_TUI )); then
        say "  $(tilde "$cfg") was:"
        while IFS= read -r line; do say "    $line"; done <<<"$old_json"
    elif [[ -n "$old_json" ]]; then
        while IFS= read -r line; do run_log "    $line"; done <<<"$old_json"
    fi
    # through a temp file, so a failed write can't leave half a cfg
    if ! { printf '%s\n' "$json" > "$CFG_DIR/.$name.json.tmp" && mv -f "$CFG_DIR/.$name.json.tmp" "$cfg"; }; then
        rm -f "$CFG_DIR/.$name.json.tmp"
        make_die "could not write $(tilde "$cfg")"
    fi
    local done_verb=wrote
    [[ -n "$old_json" ]] && done_verb=replaced
    if (( MAKE_TUI )); then
        say "✓ $done_verb $(tilde "$cfg")"
    else
        say "✓ $done_verb $(tilde "$cfg") (${tag:+$tag: }$asset_name):"
        sed 's/^/    /' "$cfg"
        [[ "$ITEM_TYPE" == iso && -z "$old_json" ]] && say "  \"folder\": \"$folder\" is a guess: set it to the ISO's folder under $(tilde "$dir")"
    fi
    say "  $ITEM_CMD -c shows the install; a run without -c does it"
}
