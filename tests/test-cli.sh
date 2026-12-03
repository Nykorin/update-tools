# shellcheck shell=bash disable=SC2154
# test-cli.sh: the command line, the help, the folders, the output modes and
# the session log. Sourced by run-tests.

test_lint() {
    local f
    local -a files=("$REPO_DIR/update-tools" "$REPO_DIR"/lib/*.sh "$REPO_DIR"/lib/managers/*.sh
                    "$REPO_DIR"/lib/modules/*.sh "$TESTS_DIR/run-tests" "$TESTS_DIR/lib.sh"
                    "$TESTS_DIR"/test-*.sh "$TESTS_DIR/bin/curl")
    for f in "${files[@]}"; do
        bash -n "$f" || fail "bash -n $f"
    done
    need shellcheck
    (cd "$REPO_DIR" && shellcheck "${files[@]}") >&2 || fail "shellcheck found problems (above)"
}

test_help() {
    ut -h
    assert_rc 0
    assert_out "Usage:"
    ut -h make
    assert_rc 0
    # make's own help, not the overview (which names make too)
    assert_out "Write a cfg for a new AppImage"
    ut -h all
    assert_rc 0
    ut -h nosuchtopic
    assert_rc 2
}

test_help_plain_when_piped() {
    ut -h
    [[ "$OUT" != *$'\e'* ]] || fail "help has escape codes when piped"
}

test_bad_option() {
    ut --nosuch
    assert_rc 2
    assert_out "Usage:"
    ut stray
    assert_rc 2
    ut -r "$APW"
    assert_rc 2
}

test_folder_not_set() {
    settings "app_dir=~/AppImages"
    ut -m apw
    assert_rc 1
    assert_out "ERROR: no folder set for Archipelago worlds: add apw_dir=DIR to ~/.config/update-tools/update-tools.cfg."
}

test_folder_missing() {
    settings "iso_dir=$T/nosuch"
    ut -m iso
    assert_rc 1
    assert_out "ERROR: $T/nosuch not found. Is the Ventoy drive mounted?"
    ut -m app -r "$T/nosuch"
    assert_rc 1
    assert_out "not found."
}

test_all_goes_on_past_a_mode_that_cant_run() {
    settings "app_dir=~/AppImages" "iso_dir=$T/nosuch"
    ut -m all -c
    assert_rc 1
    assert_out "▶ AppImages"
    assert_out "▶ Archipelago worlds"
    assert_out "▶ ISOs"
    assert_out "⚠ skipped: Archipelago worlds, ISOs"
}

test_empty_folder() {
    ut -m app
    assert_rc 0
    assert_out "⚠ no *.json files in $APP_DB, nothing to do"
}

test_unknown_manager() {
    cfg "$APP_DB/x.json" '{"manager": "nosuch"}'
    cfg "$APP_DB/y.json" '{}'
    ut -m app
    assert_out "⚠ x: unknown or missing manager 'nosuch', skipping"
    assert_out "⚠ y: unknown or missing manager '', skipping"
    assert_out "⚠ 2 skipped or failed: x, y"
}

test_invalid_json_skips_only_that_item() {
    printf '{ not json' > "$APP_DB/broken.json"
    fake_appimage "$SRC/Good-1.0.AppImage" good
    cfg "$APP_DB/good.json" "{\"manager\": \"static\", \"url\": \"file://$SRC/Good-1.0.AppImage\"}"
    ut -m app
    assert_out "broken"
    assert_file "$APP/Good-1.0.AppImage"
}

test_plain_output_has_no_escape_codes() {
    fake_appimage "$SRC/A-1.0.AppImage" a png
    cfg "$APP_DB/a.json" "{\"manager\": \"static\", \"url\": \"file://$SRC/A-1.0.AppImage\"}"
    ut -m app -d
    assert_rc 0
    [[ "$OUT" != *$'\e'* ]] || fail "plain output has escape codes"
    assert_out "a ✓ updated to"
    assert_out "  · a: took"
}

test_terminal_output() {
    need python3
    fake_appimage "$SRC/A-1.0.AppImage" a png
    cfg "$APP_DB/a.json" "{\"manager\": \"static\", \"url\": \"file://$SRC/A-1.0.AppImage\"}"
    ut_pty '[]' -m app
    assert_rc 0
    assert_out "✓ updated to static-"
    assert_out "✓ 1 installed"
    [[ "$RAW" == *$'\e[32m'* ]] || fail "no colour on a terminal"
}

test_no_color() {
    need python3
    cfg "$APP_DB/x.json" '{"manager": "nosuch"}'
    NO_COLOR=1 ut_pty '[]' -m app
    assert_out "unknown or missing manager"
    [[ "$RAW" != *$'\e[33m'* ]] || fail "colour despite NO_COLOR"
}

test_session_log() {
    cfg "$APP_DB/x.json" '{"manager": "nosuch"}'
    ut -m app -c
    local logs=("$HOME"/.cache/update-tools/session-*.log)
    [[ -f "${logs[0]}" ]] || fail "no session log"
    assert_file_has "${logs[0]}" "update-tools -m app -c, "
    assert_file_has "${logs[0]}" "⚠ x: unknown or missing manager 'nosuch', skipping"
}

test_session_logs_kept() {
    local i
    mkdir -p "$HOME/.cache/update-tools"
    for i in $(seq 10 25); do
        : > "$HOME/.cache/update-tools/session-2026-01-${i}_00-00-00.log"
    done
    ut -h            # no log for the help
    ut -m app -c
    local logs=("$HOME"/.cache/update-tools/session-*.log)
    (( ${#logs[@]} == 10 )) || fail "${#logs[@]} logs kept, expected 10"
    refute_file "$HOME/.cache/update-tools/session-2026-01-10_00-00-00.log"
}

test_skip_recently_checked() {
    fake_appimage "$SRC/A-1.0.AppImage" a
    cfg "$APP_DB/a.json" "{\"manager\": \"static\", \"url\": \"file://$SRC/A-1.0.AppImage\"}"
    ut -m app
    ut -m app
    assert_out "a ✓ already checked"
    assert_out "✓ 1 checked recently"
    ut -m app -f
    assert_out "a ✓ up to date"
    settings "app_dir=~/AppImages" "skip_checked=off"
    ut -m app
    assert_out "a ✓ up to date"
}
