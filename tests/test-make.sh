# shellcheck shell=bash disable=SC2154
# test-make.sh: update-tools make, which writes a cfg from a link: static,
# GitHub (stub), Forgejo (local web server) and ISO links, -o, and the guided
# version on a terminal. Sourced by run-tests.

test_make_usage() {
    ut make
    assert_rc 0
    assert_out "Usage: update-tools make"
    ut make https://example.invalid/x.AppImage
    assert_rc 2
    assert_out "need -m TYPE"
    ut make -m nosuch https://example.invalid/x
    assert_rc 2
}

test_make_static() {
    fake_appimage "$SRC/Tool-1.2.3-x86_64.AppImage" tool
    ut make -m app "file://$SRC/Tool-1.2.3-x86_64.AppImage"
    assert_rc 0
    # a version in the link: it would never see a newer release
    assert_out "names one release: a static cfg only sees that file change"
    assert_out "✓ wrote ~/AppImages/.update-tools/db/tool.json (Tool-1.2.3-x86_64.AppImage):"
    assert_json "$APP_DB/tool.json" .comment "file://$SRC/Tool-1.2.3-x86_64.AppImage"
    assert_json "$APP_DB/tool.json" .manager static
    assert_json "$APP_DB/tool.json" .url "file://$SRC/Tool-1.2.3-x86_64.AppImage"
    # it only writes the cfg; the next run installs
    refute_glob "$APP" "*.AppImage"
    ut make -m app "file://$SRC/Tool-1.2.3-x86_64.AppImage"
    assert_rc 1
    assert_out "tool.json already exists (-o replaces it)"
}

test_make_overwrite_keeps_your_keys() {
    fake_appimage "$SRC/Old.AppImage" old
    fake_appimage "$SRC/New.AppImage" new
    cfg "$APP_DB/tool.json" "{\"manager\": \"static\", \"url\": \"file://$SRC/Old.AppImage\", \"install_name\": \"{name}\",
        \"icon_name\": \"Mine\", \"state\": {\"installed_file\": \"tool.AppImage\", \"current_version\": \"v1\",
        \"etag\": \"x\", \"content_length\": 5, \"last_checked\": \"2026-01-01T00:00\"}}"
    ut make -m app -o "file://$SRC/New.AppImage" tool
    assert_rc 0
    assert_out "✓ replaced ~/AppImages/.update-tools/db/tool.json"
    # the old cfg is printed, so the session log keeps it
    assert_out "\"url\": \"file://$SRC/Old.AppImage\""
    assert_json "$APP_DB/tool.json" .url "file://$SRC/New.AppImage"
    assert_json "$APP_DB/tool.json" .install_name "{name}"
    assert_json "$APP_DB/tool.json" .icon_name Mine
    assert_json "$APP_DB/tool.json" '.state | keys | join(",")' "current_version,installed_file"
    refute_glob "$APP_DB" ".*.tmp"
}

test_make_github() {
    local rel
    # newest first, as GitHub lists them
    rel="[$(gh_release v3.0-rc true Tool-3.0-rc-x86_64.AppImage),
          $(gh_release v2.1.0 false Tool-2.1.0-x86_64.AppImage Tool-2.1.0-aarch64.AppImage \
                Tool-2.1.0-x86_64.AppImage.zsync Tool-2.1.0-win64.zip)]"
    github_releases o/tool "$rel"
    ut make -m app https://github.com/o/tool
    assert_rc 0
    assert_out "(v2.1.0: Tool-2.1.0-x86_64.AppImage)"
    assert_json "$APP_DB/tool.json" .repo o/tool
    # the version becomes a wildcard, so later releases match
    assert_json "$APP_DB/tool.json" .repo_filename "Tool-*-x86_64.AppImage"
    assert_json "$APP_DB/tool.json" .allow_prereleases false
    ut make -m app -p https://github.com/o/tool pre
    assert_out "(v3.0-rc: Tool-3.0-rc-x86_64.AppImage)"
    assert_json "$APP_DB/pre.json" .allow_prereleases true
}

test_make_github_several_assets() {
    github_releases o/two "[$(gh_release v1 false One-1-x86_64.AppImage Two-1-x86_64.AppImage)]"
    ut make -m app https://github.com/o/two
    assert_rc 1
    assert_out "release v1 has several assets; pass the link of the one you want:"
    assert_out "  One-1-x86_64.AppImage"
    refute_file "$APP_DB/two.json"
    # the asset's own link chooses
    ut make -m app https://github.com/o/two/releases/download/v1/Two-1-x86_64.AppImage
    assert_rc 0
    assert_json "$APP_DB/two.json" .repo_filename "Two-*-x86_64.AppImage"
}

test_make_forgejo() {
    local owner="${T##*/}" api="$SRV_DIR/api/v1/repos/${T##*/}/proj"
    mkdir -p "$api"
    printf '[%s]' "$(gh_release v3.5.0 false Proj_x64.AppImage Proj_x64_SteamDeck.AppImage)" > "$api/releases"
    jq -n --arg u "$SRV_URL/$owner/proj" '{html_url: $u}' > "$api/index.html"
    ut make -m app "$SRV_URL/$owner/proj/releases/download/v3.5.0/Proj_x64.AppImage" proj
    assert_rc 0
    assert_json "$APP_DB/proj.json" .manager forgejo
    assert_json "$APP_DB/proj.json" .repo_url "$SRV_URL/$owner/proj"
    assert_json "$APP_DB/proj.json" .repo_filename Proj_x64.AppImage
}

test_make_iso_finds_the_checksum() {
    fake_iso "$SRC/Distro-1.iso" "iso"
    ut make -m iso "file://$SRC/Distro-1.iso"
    assert_rc 0
    assert_json "$ISO_DB/distro.json" .checksum SHA256SUMS
    assert_json "$ISO_DB/distro.json" .folder distro
    assert_out "\"folder\": \"distro\" is a guess"
}

test_make_guided() {
    need python3
    need fzf
    fake_appimage "$SRC/Guided.AppImage" guided
    ut_pty "[[\"Link: \", \"file://$SRC/Guided.AppImage\\r\"], [\"Name for the cfg: \", \"\\r\"], [\"[Y/n]\", \"\\r\"]]" make -m app
    assert_rc 0
    assert_out "✓ wrote ~/AppImages/.update-tools/db/guided.json"
    assert_json "$APP_DB/guided.json" .manager static
}

test_make_guided_taken_name() {
    need python3
    need fzf
    fake_appimage "$SRC/Guided.AppImage" guided
    cfg "$APP_DB/guided.json" '{"manager": "static", "url": "file:///old", "install_name": "{name}"}'
    # no to replacing, then another name, then no to writing it
    ut_pty "[[\"Link: \", \"file://$SRC/Guided.AppImage\\r\"], [\"Name for the cfg: \", \"\\r\"], [\"Replace it? [y/N]\", \"n\\r\"],
             [\"Name for the cfg: \", \"\\u0015other\\r\"], [\"[Y/n]\", \"n\\r\"]]" make -m app
    assert_out "nothing written"
    refute_file "$APP_DB/other.json"
    assert_json "$APP_DB/guided.json" .url file:///old
    # yes to replacing
    ut_pty "[[\"Link: \", \"file://$SRC/Guided.AppImage\\r\"], [\"Name for the cfg: \", \"\\r\"], [\"Replace it? [y/N]\", \"y\\r\"],
             [\"[Y/n]\", \"y\\r\"]]" make -m app
    assert_out "✓ replaced"
    assert_json "$APP_DB/guided.json" .url "file://$SRC/Guided.AppImage"
    assert_json "$APP_DB/guided.json" .install_name "{name}"
}
