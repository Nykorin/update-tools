# shellcheck shell=bash disable=SC2154
# test-appimages.sh: the AppImages mode: installs and updates, the cfg's state,
# -c, install_name, desktop entries and icons, archives, and remove. The
# AppImages are fakes (lib.sh's fake_appimage) served as file:// URLs.
# Sourced by run-tests.

# Static cfg $1 for file $2 in SRC, with extra JSON keys $3 (", ..." form).
app_cfg() {
    cfg "$APP_DB/$1.json" "{\"manager\": \"static\", \"url\": \"file://$SRC/$2\"${3:-}}"
}
test_app_install() {
    fake_appimage "$SRC/AppA-1.0-x86_64.AppImage" appa png
    app_cfg appa AppA-1.0-x86_64.AppImage
    ut -m app
    assert_rc 0
    assert_out "appa ✓ updated to static-"
    assert_out "✓ 1 installed"
    # under its upstream name, executable
    assert_file "$APP/AppA-1.0-x86_64.AppImage"
    assert_mode "$APP/AppA-1.0-x86_64.AppImage" 755
    # the desktop entry names its icon, and is read-only
    local entry="$HOME/.local/share/applications/appa.desktop"
    assert_file "$entry"
    assert_mode "$entry" 444
    assert_file_has "$entry" "Icon=appa"
    assert_file_has "$entry" "$APP/AppA-1.0-x86_64.AppImage"
    assert_content "$APP/.update-tools/icons/appa.png" "icon-appa"
    # the state the scripts keep
    assert_json "$APP_DB/appa.json" .state.installed_file "AppA-1.0-x86_64.AppImage"
    assert_json "$APP_DB/appa.json" '.state.current_version | startswith("static-")' true
    assert_json "$APP_DB/appa.json" '.state.content_length | type' number
    assert_json "$APP_DB/appa.json" '.state.last_checked | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$")' true
    # nothing left behind
    refute_glob "$APP/.update-tools/tmp" "*"
}

test_app_update() {
    settings "app_dir=~/AppImages" "skip_checked=off"
    fake_appimage "$SRC/AppA.AppImage" appa png "1.0"
    app_cfg appa AppA.AppImage
    ut -m app
    ut -m app
    assert_out "appa ✓ up to date"
    fake_appimage "$SRC/AppA.AppImage" appa png "2.0, a longer one"
    ut -m app
    assert_out "appa ✓ updated to"
    assert_out "✓ 1 updated"
    assert_file_has "$APP/AppA.AppImage" "2.0, a longer one"
}

test_app_check_changes_nothing() {
    fake_appimage "$SRC/AppA.AppImage" appa png
    app_cfg appa AppA.AppImage
    local before; before=$(<"$APP_DB/appa.json")
    ut -m app -c
    assert_rc 0
    assert_out "appa ⬆ update available: static-"
    assert_out "⬆ 1 update available: appa"
    refute_file "$APP/AppA.AppImage"
    refute_file "$APPS/appa.desktop"
    [[ "$(<"$APP_DB/appa.json")" == "$before" ]] || fail "-c changed the cfg"
}

test_app_missing_download_installs_nothing() {
    app_cfg gone Gone.AppImage
    ut -m app
    assert_out "⚠ 1 skipped or failed: gone"
    refute_glob "$APP" "*.AppImage"
    assert_json "$APP_DB/gone.json" .state null
}

test_app_install_name() {
    fake_appimage "$SRC/AppA-1.0-x86_64.AppImage" appa
    app_cfg appa AppA-1.0-x86_64.AppImage ', "install_name": "{name}"'
    ut -m app
    assert_file "$APP/appa.AppImage"
    refute_file "$APP/AppA-1.0-x86_64.AppImage"
    assert_json "$APP_DB/appa.json" .state.installed_file "appa.AppImage"
    assert_file_has "$APPS/appa.desktop" "$APP/appa.AppImage"
}

test_app_install_name_renames_installed() {
    fake_appimage "$SRC/AppA-1.0.AppImage" appa
    app_cfg appa AppA-1.0.AppImage
    ut -m app
    assert_file "$APP/AppA-1.0.AppImage"
    jq '. + {install_name: "Renamed"}' "$APP_DB/appa.json" > "$T/x" && mv "$T/x" "$APP_DB/appa.json"
    ut -m app -f
    assert_out "✓ appa: renamed AppA-1.0.AppImage to Renamed.AppImage"
    assert_file "$APP/Renamed.AppImage"
    refute_file "$APP/AppA-1.0.AppImage"
    assert_file_has "$APPS/appa.desktop" "$APP/Renamed.AppImage"
}

test_app_install_name_refuses_paths() {
    fake_appimage "$SRC/AppA.AppImage" appa
    app_cfg appa AppA.AppImage ', "install_name": "../escape"'
    ut -m app
    assert_out "⚠ appa: install_name must be a file name, not '../escape', skipping"
    refute_glob "$APP" "*.AppImage"
    refute_file "$HOME/escape.AppImage"
}

test_app_sidecar_desktop_entry() {
    fake_appimage "$SRC/MyApp.AppImage" appa png
    app_cfg appa MyApp.AppImage ', "install_name": "My App"'
    printf '[Desktop Entry]\nType=Application\nName=Mine\nExec={appimage} --flag\nIcon=myicon\n' > "$APP_DB/appa.desktop"
    ut -m app
    local entry="$APPS/appa.desktop"
    assert_file_has "$entry" "Name=Mine"
    # quoted on Exec, as the path has a space
    assert_file_has "$entry" "Exec=\"$APP/My App.AppImage\" --flag"
    assert_file_has "$entry" "Icon=myicon"
    assert_file "$APP/.update-tools/icons/myicon.png"
    # an edited sidecar applies on the next run, even a skipped one
    printf '[Desktop Entry]\nType=Application\nName=Edited\nExec={appimage}\nIcon=myicon\n' > "$APP_DB/appa.desktop"
    ut -m app
    assert_out "appa ✓ already checked"
    assert_file_has "$entry" "Name=Edited"
}

test_app_sidecar_without_header() {
    fake_appimage "$SRC/AppA.AppImage" appa
    app_cfg appa AppA.AppImage
    printf 'Name=NoHeader\n' > "$APP_DB/appa.desktop"
    ut -m app
    assert_out "⚠ appa: appa.desktop has no [Desktop Entry] line, using the AppImage's own"
    assert_file_has "$APPS/appa.desktop" "Name=Fake"
}

test_app_icon_name_replaces_old_icon() {
    fake_appimage "$SRC/AppC.AppImage" appc svg
    app_cfg appc AppC.AppImage ', "icon_name": "CeeIcon"'
    printf 'old' > "$APP/.update-tools/icons/CeeIcon.xpm"
    ut -m app
    assert_file_has "$APPS/appc.desktop" "Icon=CeeIcon"
    assert_content "$APP/.update-tools/icons/CeeIcon.svg" "icon-appc"
    refute_file "$APP/.update-tools/icons/CeeIcon.xpm"
}

test_app_hand_icon_kept() {
    fake_appimage "$SRC/AppB.AppImage" appb     # no icon inside
    app_cfg appb AppB.AppImage
    printf 'by hand' > "$APP/.update-tools/icons/appb.png"
    ut -m app
    refute_out "No icon found"
    assert_content "$APP/.update-tools/icons/appb.png" "by hand"
}

test_app_missing_entry_rebuilt() {
    fake_appimage "$SRC/AppA.AppImage" appa
    app_cfg appa AppA.AppImage
    ut -m app
    rm -f "$APPS/appa.desktop"
    ut -m app
    assert_out "appa ✓ already checked"
    assert_file "$APPS/appa.desktop"
}

test_app_from_tar_archive() {
    mkdir -p "$T/pack/Tool-2.0"
    fake_appimage "$T/pack/Tool-2.0/Tool-2.0-x86_64.AppImage" tool
    tar -czf "$SRC/Tool-2.0-linux.tar.gz" -C "$T/pack" Tool-2.0
    app_cfg tool Tool-2.0-linux.tar.gz
    ut -m app
    assert_out "tool ✓ updated to"
    assert_file "$APP/Tool-2.0-x86_64.AppImage"
    assert_mode "$APP/Tool-2.0-x86_64.AppImage" 755
    refute_glob "$APP" "*.tar.gz"
}

test_app_from_zip_archive() {
    need unzip
    mkdir -p "$T/pack"
    fake_appimage "$T/pack/Zipped.AppImage" zipped
    (cd "$T/pack" && python3 -I -c 'import zipfile; z = zipfile.ZipFile("../src/Zipped-linux.zip", "w"); z.write("Zipped.AppImage"); z.close()')
    app_cfg zipped Zipped-linux.zip
    ut -m app
    assert_file "$APP/Zipped.AppImage"
}

# --- remove -----------------------------------------------------------------

# Two installed apps, appa and appb, for the remove tests.
two_apps() {
    fake_appimage "$SRC/AppA.AppImage" appa png
    fake_appimage "$SRC/AppB.AppImage" appb svg
    app_cfg appa AppA.AppImage
    app_cfg appb AppB.AppImage
    ut -m app
    assert_out "✓ 2 installed"
}

test_remove() {
    two_apps
    ut remove appa
    assert_rc 0
    assert_out "✓ appa: uninstalled (AppA.AppImage, appa.desktop, appa.png, appa.json)"
    refute_file "$APP/AppA.AppImage"
    refute_file "$APPS/appa.desktop"
    refute_file "$APP/.update-tools/icons/appa.png"
    refute_file "$APP_DB/appa.json"
    # the other app is untouched
    assert_file "$APP/AppB.AppImage"
    assert_file "$APP_DB/appb.json"
}

test_remove_check_only_lists() {
    two_apps
    ut remove -c appa appb
    assert_rc 0
    assert_out "appa: would remove AppA.AppImage, appa.desktop, appa.png, appa.json"
    assert_out "appb: would remove AppB.AppImage, appb.desktop, appb.svg, appb.json"
    assert_file "$APP/AppA.AppImage"
    assert_file "$APP_DB/appb.json"
}

test_remove_unknown_name() {
    two_apps
    ut remove nosuch appa
    assert_rc 1
    assert_out "✗ nosuch: no cfg ("
    refute_file "$APP_DB/appa.json"
}

test_remove_keeps_shared_icon() {
    fake_appimage "$SRC/AppA.AppImage" appa
    fake_appimage "$SRC/AppB.AppImage" appb
    app_cfg appa AppA.AppImage ', "icon_name": "shared"'
    app_cfg appb AppB.AppImage ', "icon_name": "shared"'
    printf 'icon' > "$APP/.update-tools/icons/shared.png"
    ut -m app
    ut remove appa
    assert_file "$APP/.update-tools/icons/shared.png"
}

test_remove_only_for_appimages() {
    ut -m apw remove x
    assert_rc 2
}

test_remove_asks_on_a_terminal() {
    need python3
    two_apps
    ut_pty '[["[y/N]", "n\r"]]' remove appa
    assert_out "Uninstall appa? [y/N]"
    assert_out "nothing uninstalled"
    assert_file "$APP/AppA.AppImage"
    ut_pty '[["[y/N]", "y\r"]]' remove appa
    assert_out "✓ appa: uninstalled"
    refute_file "$APP/AppA.AppImage"
}

test_remove_picker() {
    need python3
    need fzf
    two_apps
    # Tab marks the first line (appa), Enter takes it, then yes
    ut_pty '[["Esc: quit", "\t\r"], ["[y/N]", "y\r"]]' remove
    assert_out "✓ appa: uninstalled"
    assert_file "$APP/AppB.AppImage"
}

# --- names from URLs ---------------------------------------------------------

test_url_file_name() {
    # shellcheck source=lib/load.sh
    source "$REPO_DIR/lib/load.sh"
    [[ "$(url_file_name 'https://h/a/My%20App.AppImage?sig=x%20y')" == "My App.AppImage" ]] || fail "space"
    [[ "$(url_file_name 'https://h/Caf%C3%A9-1.iso')" == "Café-1.iso" ]] || fail "UTF-8"
    # a slash, and what exFAT or a desktop entry can't take, stay escaped
    [[ "$(url_file_name 'https://h/a%2F..%2Fb.iso')" == "a%2F..%2Fb.iso" ]] || fail "slash decoded"
    [[ "$(url_file_name 'https://h/a%3Ab%25c%24d%60e%0A.iso')" == "a%3Ab%25c%24d%60e%0A.iso" ]] || fail "unsafe decoded"
}

test_app_name_with_an_escaped_space() {
    fake_appimage "$SRC/My App-1.0.AppImage" myapp
    cfg "$APP_DB/myapp.json" "{\"manager\": \"static\", \"url\": \"file://$SRC/My%20App-1.0.AppImage\"}"
    ut -m app
    assert_out "myapp ✓ updated to static-"
    assert_file "$APP/My App-1.0.AppImage"
    refute_glob "$APP" "*%20*"
    assert_file_has "$APPS/myapp.desktop" "\"$APP/My App-1.0.AppImage\""
    # and it's up to date afterwards, not reinstalled
    settings "app_dir=~/AppImages" "skip_checked=off"
    ut -m app
    assert_out "myapp ✓ up to date"
}
