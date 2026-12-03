# shellcheck shell=bash disable=SC2154
# test-menu.sh: the fzf menu, driven on a pseudo-terminal: the first step, a
# check-all that offers what it found, and -c. Sourced by run-tests.

# Two AppImages to update, for the menu.
menu_items() {
    fake_appimage "$SRC/AppA.AppImage" appa
    fake_appimage "$SRC/AppB.AppImage" appb
    cfg "$APP_DB/appa.json" "{\"manager\": \"static\", \"url\": \"file://$SRC/AppA.AppImage\"}"
    cfg "$APP_DB/appb.json" "{\"manager\": \"static\", \"url\": \"file://$SRC/AppB.AppImage\"}"
}

test_menu_first_step() {
    need python3
    need fzf
    settings "app_dir=~/AppImages" "apw_dir=$APW" "iso_dir=$T/nosuch"
    menu_items
    ut_pty '[["Esc: quit", "\u001b"]]'
    assert_rc 0
    assert_out "What to update"
    assert_out "AppImages"
    assert_out "2 items"
    assert_out "Not available:"
    assert_out "ISOs: "
    refute_glob "$APP" "*.AppImage"
}

test_menu_check_then_download() {
    need python3
    need fzf
    menu_items
    # step 1: mark AppImages; step 2: "check all"; then download what's marked
    ut_pty '[["Esc: quit", "\t\r"], ["Esc: back", "\r"], ["Esc: none", "\r"]]'
    assert_rc 0
    assert_out "▶ AppImages: checking for updates"
    assert_file "$APP/AppA.AppImage"
    assert_file "$APP/AppB.AppImage"
    local logs=("$HOME"/.cache/update-tools/session-*.log)
    assert_file_has "${logs[0]}" "chosen for download:"
}

test_menu_check_only() {
    need python3
    need fzf
    menu_items
    ut_pty '[["Esc: quit", "\t\r"], ["Esc: back", "\r"]]' -c
    assert_rc 0
    assert_out "appa ⬆ update available"
    assert_out "⬆ 2 updates available: appa, appb"
    refute_glob "$APP" "*.AppImage"
}

test_menu_single_item() {
    need python3
    need fzf
    menu_items
    # step 2: move down past "check all", mark appb only
    ut_pty '[["Esc: quit", "\t\r"], ["Esc: back", "\u001b[B\u001b[B\t\r"]]'
    assert_rc 0
    assert_file "$APP/AppB.AppImage"
    refute_file "$APP/AppA.AppImage"
}
