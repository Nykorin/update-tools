# shellcheck shell=bash disable=SC2154,SC2034
# lib.sh: what every test file uses: a fresh sandbox per test (its own HOME,
# settings file and item folders), running update-tools, assertions, and the
# fixtures (fake AppImages, worlds, ISOs, GitHub and GitLab answers for the
# curl stub). Sourced by run-tests, never run on its own.
# SC2154: TEST_TMP, SRV_DIR and SRV_URL come from run-tests. SC2034: it sets
# globals (APP, WEB_URL …) for the test files.

TESTS_DIR="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
REPO_DIR="${TESTS_DIR%/*}"
UT="$REPO_DIR/update-tools"

# ---------------------------------------------------------------------------
# Sandbox
# ---------------------------------------------------------------------------
# A fresh world for one test: T (its folder), HOME, the settings file with
# all three folders set, the item folders with their db/, a file:// source
# folder (SRC), a folder on the local web server (WEB, served at WEB_URL), and
# the curl stub's fixtures (STUB). Nothing is read from the real HOME.
sandbox() {
    T=$(mktemp -d "$TEST_TMP/t.XXXXXX")
    export HOME="$T/home"
    unset XDG_CONFIG_HOME XDG_CACHE_HOME GITHUB_TOKEN DEBUG NO_COLOR
    APP="$HOME/AppImages" APW="$T/apw" ISO="$T/iso" SRC="$T/src"
    APP_DB="$APP/.update-tools/db" APW_DB="$APW/.update-tools/db" ISO_DB="$ISO/.update-tools/db"
    APPS="$HOME/.local/share/applications"
    mkdir -p "$HOME/.config/update-tools" "$APP_DB" "$APW_DB" "$ISO_DB" "$SRC"
    SETTINGS="$HOME/.config/update-tools/update-tools.cfg"
    settings "app_dir=~/AppImages" "apw_dir=$APW" "iso_dir=$ISO"
    # the icon folder the desktop looks in, so runs don't warn about it
    mkdir -p "$APP/.update-tools/icons"
    ln -s "$APP/.update-tools/icons" "$HOME/.icons"
    WEB="$SRV_DIR/${T##*/}" WEB_URL="$SRV_URL/${T##*/}"
    mkdir -p "$WEB"
    export STUB="$T/stub"
    mkdir -p "$STUB"
    : > "$STUB/index.tsv" ; : > "$STUB/requests.log"
    export PATH="$TESTS_DIR/bin:$ORIG_PATH"
}

# Writes the settings file, one key=value per argument.
settings() { printf '%s\n' "$@" > "$SETTINGS"; }

# ---------------------------------------------------------------------------
# Running update-tools
# ---------------------------------------------------------------------------
# Runs update-tools with stdin closed and no terminal: OUT holds stdout and
# stderr together, RC its exit status. Every run's output is kept in the
# test's log, which run-tests shows when the test fails.
ut() {
    # never against the real folders: only inside a sandbox
    [[ "$HOME" == "$TEST_TMP"/* ]] || fail "HOME ($HOME) isn't a test sandbox"
    OUT=$("$UT" "$@" < /dev/null 2>&1); RC=$?
    printf '$ update-tools %s  (rc %s)\n%s\n\n' "$*" "$RC" "$OUT" >&2
}

# Runs update-tools on a pseudo-terminal (tests/pty.py): $1 is the list of
# [prompt, keys] steps as JSON, the rest the arguments. OUT is the output with
# escape codes removed, RAW with them.
ut_pty() {
    local steps="$1"; shift
    [[ "$HOME" == "$TEST_TMP"/* ]] || fail "HOME ($HOME) isn't a test sandbox"
    RAW=$(python3 -I "$TESTS_DIR/pty.py" --raw "$steps" "$UT" "$@" 2>&1); RC=$?
    OUT=$(python3 -I "$TESTS_DIR/pty.py" --strip <<<"$RAW")
    printf '$ update-tools %s  (pty, rc %s)\n%s\n\n' "$*" "$RC" "$OUT" >&2
}

# ---------------------------------------------------------------------------
# Assertions: each ends the test (its own subshell) on failure, saying why.
# ---------------------------------------------------------------------------
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

assert_rc() { [[ "$RC" == "$1" ]] || fail "exit status $RC, expected $1"; }

# OUT (or $2) contains the text $1, as a fixed string.
assert_out() {
    grep -qF -- "$1" <<<"${2-$OUT}" || fail "output lacks: $1"
}
refute_out() {
    ! grep -qF -- "$1" <<<"${2-$OUT}" || fail "output has, but shouldn't: $1"
}

assert_file()   { [[ -f "$1" ]] || fail "missing file: $1"; }
refute_file()   { [[ ! -e "$1" ]] || fail "shouldn't exist: $1"; }
assert_dir()    { [[ -d "$1" ]] || fail "missing folder: $1"; }

# File $1 holds exactly the text $2.
assert_content() {
    [[ "$(<"$1")" == "$2" ]] || fail "$1 holds '$(<"$1")', expected '$2'"
}
# File $1 contains line or text $2.
assert_file_has() {
    grep -qF -- "$2" "$1" || fail "$1 lacks: $2"
}

# jq filter $2 on JSON file $1 gives $3 (raw output; "null" when missing).
assert_json() {
    local got
    got=$(jq -r "$2" "$1" 2>&1)
    [[ "$got" == "$3" ]] || fail "$1: $2 is '$got', expected '$3'"
}

# File $1 has permissions $2 (octal, like 755).
assert_mode() {
    local m; m=$(stat -c %a "$1")
    [[ "$m" == "$2" ]] || fail "$1 has mode $m, expected $2"
}

# Folder $1 has no entries whose names match glob $2.
refute_glob() {
    local f
    for f in "$1"/$2; do
        [[ -e "$f" ]] && fail "shouldn't exist: $f"
    done
    return 0
}

# Skips the test (it passes, marked skipped) without command $1.
need() {
    command -v "$1" &>/dev/null && return 0
    printf 'SKIP: %s not installed\n' "$1" >&2
    exit 77
}

# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------
# A fake AppImage at $1: a script that answers --appimage-extract with a
# squashfs-root holding a .desktop (Icon=$2) and, when $3 (an extension) is
# given, an icon file $2.$3. $4 is extra text, to make versions differ.
fake_appimage() {
    local out="$1" icon="$2" ext="${3:-}" extra="${4:-}"
    cat > "$out" <<EOF
#!/bin/bash
# fake AppImage $extra
if [[ "\${1:-}" == --appimage-extract ]]; then
    mkdir -p squashfs-root
    printf '[Desktop Entry]\nType=Application\nName=Fake\nExec=fake\nIcon=$icon\n' > squashfs-root/fake.desktop
    [[ -n "$ext" ]] && printf 'icon-$icon' > "squashfs-root/$icon.$ext"
    exit 0
fi
echo fake
EOF
    chmod +x "$out"
}

# A world at $1: a zip holding module folder $2 (default: the file's stem).
fake_world() {
    local out="$1" module="${2:-}"
    [[ -n "$module" ]] || { module="${1##*/}"; module="${module%.apworld}"; }
    python3 -I - "$out" "$module" <<'EOF'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], 'w') as z:
    z.writestr(f'{sys.argv[2]}/__init__.py', 'x = 1\n')
EOF
}

# A release zip at $1 bundling world $2 (a file made by fake_world) with a
# mod's own files.
fake_bundle() {
    python3 -I - "$1" "$2" <<'EOF'
import sys, zipfile, os
with zipfile.ZipFile(sys.argv[1], 'w') as z:
    z.writestr('Mod/plugin.dll', 'binary')
    z.write(sys.argv[2], 'Mod/' + os.path.basename(sys.argv[2]))
EOF
}

# A fake ISO at $1 with text $2, and a SHA256SUMS next to it listing it.
fake_iso() {
    printf '%s' "$2" > "$1"
    (cd "${1%/*}" && sha256sum "${1##*/}" >> SHA256SUMS)
}

# Writes cfg $1 (a path) from JSON text $2, checked by jq.
cfg() { jq . <<<"$2" > "$1" || fail "bad fixture JSON for $1"; }

# The curl stub's answer for URL $1 (api.github.com or gitlab.com): status $2,
# body from file $3, ETag $4 (a request sending it gets a 304), Link next $5.
stub_url() {
    printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "${4:-}" "${5:-}" >> "$STUB/index.tsv"
}

# A GitHub release list for repo $1 (owner/name), from JSON text $2, with ETag
# $3 (default "e1").
github_releases() {
    local body="$STUB/gh-${1//\//_}.json"
    jq . <<<"$2" > "$body" || fail "bad release JSON"
    stub_url "https://api.github.com/repos/$1/releases?per_page=100" 200 "$body" "${3:-\"e1\"}"
}

# One GitHub release as JSON: tag $1, prerelease $2 (true/false), then its
# assets, each NAME=URL, or a bare NAME for one that's never downloaded (its
# URL then ends in the name, as GitHub's do). Assets get a digest from their
# URL.
gh_release() {
    local tag="$1" pre="$2" a name url
    local -a assets=()
    shift 2
    for a; do
        name="${a%%=*}" url="${a#*=}"
        [[ "$a" == *=* ]] || url="https://github.com/o/r/releases/download/$tag/$name"
        assets+=("$(jq -nc --arg n "$name" --arg u "$url" '{name: $n, browser_download_url: $u, digest: ("sha256:" + ($u | @base64))}')")
    done
    jq -nc --arg t "$tag" --argjson p "$pre" --argjson a "[$(IFS=,; echo "${assets[*]}")]" \
        '{tag_name: $t, prerelease: $p, draft: false, assets: $a}'
}

# How many requests the curl stub got for URLs matching $1.
stub_requests() { grep -c -- "$1" "$STUB/requests.log"; }
