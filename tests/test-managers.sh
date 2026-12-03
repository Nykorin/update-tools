# shellcheck shell=bash disable=SC2154
# test-managers.sh: how each manager finds the newest version. github and
# gitlab answer from the curl stub's fixtures; forgejo, dirlist, dateprobe and
# static over HTTP use the local web server; jsonfeed and the downloads use
# file:// URLs. Sourced by run-tests.

# A GitHub AppImage cfg $1 for repo $2 with extra JSON keys $3.
gh_app_cfg() {
    cfg "$APP_DB/$1.json" "{\"manager\": \"github\", \"repo\": \"$2\", \"repo_filename\": \"Tool-*.AppImage\"${3:-}}"
}

# --- github -----------------------------------------------------------------

test_github_prereleases() {
    local releases
    releases="[$(gh_release v3.0-beta true "Tool-3.0-beta.AppImage=file:///x/b"),
               $(gh_release v2.0 false "Tool-2.0.AppImage=file:///x/s"),
               $(gh_release v1.0 false "Other.AppImage=file:///x/o")]"
    github_releases o/tool "$releases"
    # only a pre-release: auto takes it, false finds nothing
    github_releases o/only-pre "[$(gh_release v9 true "Tool-9.AppImage=file:///x/p")]"
    gh_app_cfg auto o/tool
    gh_app_cfg stable o/tool ', "allow_prereleases": "false"'
    gh_app_cfg pre o/tool ', "allow_prereleases": "true"'
    gh_app_cfg onlypre o/only-pre
    gh_app_cfg onlypre-false o/only-pre ', "allow_prereleases": "false"'
    gh_app_cfg bad o/tool ', "allow_prereleases": "maybe"'
    ut -m app -c
    assert_out "auto ⬆ update available: v2.0"
    assert_out "stable ⬆ update available: v2.0"
    assert_out "pre ⬆ update available: v3.0-beta"
    # auto takes a pre-release when there's no stable one
    assert_out "onlypre ⬆ update available: v9"
    assert_out "⚠ onlypre-false: could not resolve download URL, skipping"
    assert_out "⚠ bad: allow_prereleases must be auto, false or true (got 'maybe'), skipping"
    # one request for the repo's list, however many cfgs use it
    [[ $(stub_requests o/tool/) == 1 ]] || fail "o/tool fetched $(stub_requests o/tool/) times"
}

test_github_draft_ignored() {
    local body="$STUB/draft.json"
    jq -n '[{tag_name: "v5", draft: true, prerelease: false, assets: [{name: "Tool-5.AppImage", browser_download_url: "file:///x/5"}]},
            {tag_name: "v4", draft: false, prerelease: false, assets: [{name: "Tool-4.AppImage", browser_download_url: "file:///x/4"}]}]' > "$body"
    stub_url "https://api.github.com/repos/o/d/releases?per_page=100" 200 "$body"
    gh_app_cfg d o/d
    ut -m app -c
    assert_out "d ⬆ update available: v4"
}

test_github_etag_and_reupload() {
    settings "app_dir=~/AppImages" "skip_checked=off"
    fake_appimage "$SRC/Tool-1.0.AppImage" tool
    github_releases o/tool "[$(gh_release v1.0 false "Tool-1.0.AppImage=file://$SRC/Tool-1.0.AppImage")]" '"e1"'
    gh_app_cfg tool o/tool
    ut -m app
    assert_out "tool ✓ updated to v1.0"
    assert_json "$APP_DB/tool.json" .state.etag '"e1"'
    # nothing changed: GitHub answers 304 to the saved ETag
    ut -m app -d
    assert_out "release list unchanged since the last check (304)"
    assert_out "tool ✓ up to date (v1.0)"
    # the same tag, re-uploaded (a rolling "latest" release): a new digest
    cp "$SRC/Tool-1.0.AppImage" "$SRC/Tool-1.0b.AppImage"
    : > "$STUB/index.tsv"
    github_releases o/tool "[$(gh_release v1.0 false "Tool-1.0.AppImage=file://$SRC/Tool-1.0b.AppImage")]" '"e2"'
    ut -m app -c
    assert_out "tool ⬆ update available: v1.0"
}

test_github_next_page() {
    local p1="$STUB/p1.json" p2="$STUB/p2.json"
    printf '[%s]' "$(gh_release other false "Other.AppImage=file:///x/o")" > "$p1"
    printf '[%s]' "$(gh_release v0.9 false "Tool-0.9.AppImage=file:///x/t")" > "$p2"
    local page2="https://api.github.com/repos/o/big/releases?per_page=100&page=2"
    stub_url "https://api.github.com/repos/o/big/releases?per_page=100" 200 "$p1" '"e1"' "$page2"
    stub_url "$page2" 200 "$p2"
    gh_app_cfg big o/big
    ut -m app -c
    assert_out "big ⬆ update available: v0.9"
}

test_github_rate_limit_stops_the_run() {
    printf '{"message": "API rate limit exceeded for 1.2.3.4."}' > "$STUB/limit.json"
    stub_url "https://api.github.com/repos/o/a/releases?per_page=100" 403 "$STUB/limit.json"
    gh_app_cfg a o/a
    gh_app_cfg b o/b
    ut -m app -c
    assert_out "✗ a: GitHub rate limit reached"
    assert_out "⚠ 2 not checked (GitHub rate limit)"
    [[ $(stub_requests o/b) == 0 ]] || fail "asked GitHub again after its rate limit"
}

test_github_missing_repo_skips_only_it() {
    fake_appimage "$SRC/Tool-1.AppImage" tool
    github_releases o/good "[$(gh_release v1 false "Tool-1.AppImage=file://$SRC/Tool-1.AppImage")]"
    gh_app_cfg gone o/gone
    gh_app_cfg good o/good
    ut -m app
    assert_out "⚠ gone: GitHub repo o/gone not found (HTTP 404), skipping"
    assert_out "good ✓ updated to v1"
}

test_github_pattern_checks() {
    cfg "$APP_DB/both.json" '{"manager": "github", "repo": "o/x", "repo_filename": "a", "repo_regex": "b"}'
    cfg "$APP_DB/badre.json" '{"manager": "github", "repo": "o/x", "repo_regex": "Tool-(.AppImage"}'
    cfg "$APP_DB/neither.json" '{"manager": "github", "repo": "o/x"}'
    cfg "$APP_DB/norepo.json" '{"manager": "github", "repo_filename": "a"}'
    ut -m app -c
    assert_out "⚠ both: set repo_filename or repo_regex, not both, skipping"
    assert_out "⚠ badre: repo_regex 'Tool-(.AppImage' isn't a valid regex, skipping"
    assert_out "⚠ neither: github manager needs repo_filename or repo_regex, skipping"
    assert_out "norepo"
    # none of them asked GitHub
    [[ $(stub_requests api.github.com) == 0 ]] || fail "a broken cfg made a request"
}

test_github_regex_whole_name() {
    github_releases o/soh "[$(gh_release 9.0 false "SoH-Dewey-Linux.zip.sig=file:///x/sig" "SoH-Dewey-Linux.zip=file:///x/zip")]"
    cfg "$APP_DB/soh.json" '{"manager": "github", "repo": "o/soh", "repo_regex": "SoH-.*(\\.appimage|-Linux\\.zip)"}'
    ut -m app -c -d
    assert_out "  · soh: download URL: file:///x/zip"
}

# Prompts and pty tests inherit a terminal on stdin: a GitHub request must not
# wait on it (the curl stub reads stdin only when the token is passed there).
test_github_on_a_terminal() {
    need python3
    github_releases o/tool "[$(gh_release v1.0 false Tool-1.0.AppImage)]"
    gh_app_cfg tool o/tool
    ut_pty '[]' -m app -c
    assert_rc 0
    assert_out "tool ⬆ update available: v1.0"
}

# --- gitlab -----------------------------------------------------------------

test_gitlab() {
    fake_appimage "$SRC/gl.AppImage" gl
    jq -n --arg u "file://$SRC/gl.AppImage" '[{tag_name: "v7", assets: {links: [
        {name: "Tool-7-x86_64.AppImage", url: "https://gitlab.com/x/-/jobs/1/artifacts/download", direct_asset_url: $u}]}}]' > "$STUB/gl.json"
    stub_url "https://gitlab.com/api/v4/projects/grp%2Ftool/releases" 200 "$STUB/gl.json"
    cfg "$APP_DB/gl.json" '{"manager": "gitlab", "repo_url": "https://gitlab.com/grp/tool.git", "repo_filename": "Tool-*.AppImage"}'
    ut -m app
    assert_out "gl ✓ updated to v7"
    # the link's own name, not the URL's last part
    assert_file "$APP/Tool-7-x86_64.AppImage"
}

test_gitlab_missing_project() {
    cfg "$APP_DB/gl.json" '{"manager": "gitlab", "repo_url": "https://gitlab.com/grp/gone", "repo_filename": "x"}'
    ut -m app -c
    assert_out "⚠ gl: GitLab project grp/gone not found (HTTP 404), skipping"
}

# --- forgejo (on the local web server) -----------------------------------------

# A Forgejo project at $SRV_URL/OWNER/proj (OWNER is the sandbox's name), with
# release list JSON $1; prints the project's address.
forgejo_project() {
    local owner="${T##*/}" api="$SRV_DIR/api/v1/repos/${T##*/}/proj"
    mkdir -p "$api"
    printf '%s' "$1" > "$api/releases"
    jq -n --arg u "$SRV_URL/$owner/proj" '{html_url: $u, full_name: "x/proj"}' > "$api/index.html"
    printf '%s' "$SRV_URL/$owner/proj"
}

test_forgejo() {
    fake_appimage "$SRC/Tool_x64.AppImage" fj
    local project
    # newest first: the pre-release isn't taken while a stable release has it
    project=$(forgejo_project "[$(gh_release v4.0-rc true "Tool_x64.AppImage=file:///x/rc"),
                                $(gh_release v3.5.0 false "Tool_x64_SteamDeck.AppImage=file:///x/deck" "Tool_x64.AppImage=file://$SRC/Tool_x64.AppImage")]")
    cfg "$APP_DB/fj.json" "{\"manager\": \"forgejo\", \"repo_url\": \"$project\", \"repo_filename\": \"Tool_x64.AppImage\"}"
    ut -m app
    assert_out "fj ✓ updated to v3.5.0"
    assert_file "$APP/Tool_x64.AppImage"
}

test_forgejo_bad_address() {
    cfg "$APP_DB/fj.json" '{"manager": "forgejo", "repo_url": "https://example.invalid", "repo_filename": "x"}'
    ut -m app -c
    assert_out "⚠ fj: repo_url 'https://example.invalid' isn't a project address (https://HOST/OWNER/REPO), skipping"
}

# --- dirlist, dateprobe, static over HTTP (on the local web server) ----------

test_dirlist_newest() {
    local v
    for v in 1.9 1.10 2.0-beta; do
        mkdir -p "$WEB/tool/$v"
        fake_appimage "$WEB/tool/$v/Tool-$v-x86_64.AppImage" tool
    done
    mkdir -p "$WEB/tool/docs"
    cfg "$APP_DB/dl.json" "{\"manager\": \"dirlist\", \"url\": \"$WEB_URL/tool/1.*/Tool-*-x86_64.AppImage\"}"
    ut -m app
    # 1.10 is newer than 1.9 (numbers, not text)
    assert_out "dl ✓ updated to Tool-1.10-x86_64.AppImage"
    assert_file "$APP/Tool-1.10-x86_64.AppImage"
}

test_dirlist_never_downgrades() {
    mkdir -p "$WEB/tool/2.0"
    fake_appimage "$WEB/tool/2.0/Tool-2.0.AppImage" tool
    fake_appimage "$APP/Tool-3.0.AppImage" tool
    cfg "$APP_DB/dl.json" "{\"manager\": \"dirlist\", \"url\": \"$WEB_URL/tool/*/Tool-*.AppImage\",
                            \"state\": {\"installed_file\": \"Tool-3.0.AppImage\", \"current_version\": \"Tool-3.0.AppImage\"}}"
    ut -m app -f
    assert_out "⚠ dl: the server's newest is Tool-2.0.AppImage, older than the installed Tool-3.0.AppImage, skipping"
    assert_file "$APP/Tool-3.0.AppImage"
}

test_dirlist_escaped_names() {
    mkdir -p "$WEB/tool/1.0" "$WEB/tool/2.0"
    fake_appimage "$WEB/tool/1.0/My Tool-1.0.AppImage" tool
    fake_appimage "$WEB/tool/2.0/My Tool-2.0.AppImage" tool
    cfg "$APP_DB/dl.json" "{\"manager\": \"dirlist\", \"url\": \"$WEB_URL/tool/*/My%20Tool-*.AppImage\"}"
    ut -m app
    assert_out "dl ✓ updated to My Tool-2.0.AppImage"
    assert_file "$APP/My Tool-2.0.AppImage"
    # the no-downgrade check compares decoded names too
    rm -r "$WEB/tool/2.0"
    fake_appimage "$APP/My Tool-3.0.AppImage" tool
    jq '.state.installed_file = "My Tool-3.0.AppImage"' "$APP_DB/dl.json" > "$T/x" && mv "$T/x" "$APP_DB/dl.json"
    ut -m app -f
    assert_out "⚠ dl: the server's newest is My Tool-1.0.AppImage, older than the installed My Tool-3.0.AppImage, skipping"
}

test_dirlist_nothing_matches() {
    mkdir -p "$WEB/empty"
    cfg "$APP_DB/dl.json" "{\"manager\": \"dirlist\", \"url\": \"$WEB_URL/empty/*/Tool-*.AppImage\"}"
    ut -m app -c
    assert_out "⚠ dl: nothing on the server matches Tool-*.AppImage, skipping"
}

test_dateprobe() {
    local day
    day=$(date -d '3 days ago' +%F)
    mkdir -p "$WEB/nightly"
    fake_appimage "$WEB/nightly/Night-$day.AppImage" night
    cfg "$APP_DB/night.json" "{\"manager\": \"dateprobe\", \"url\": \"$WEB_URL/nightly/Night-{date}.AppImage\", \"probe_days\": \"5\"}"
    ut -m app
    assert_out "night ✓ updated to Night-$day.AppImage"
    settings "app_dir=~/AppImages" "skip_checked=off"
    ut -m app
    assert_out "night ✓ up to date"
    # the installed build gone from the server, nothing newer: still up to
    # date, without asking for its checksum or a download
    rm "$WEB/nightly/Night-$day.AppImage"
    ut -m app -d
    assert_out "no build newer than $day on the server"
    assert_out "night ✓ up to date"
}

test_dateprobe_nothing_found() {
    cfg "$APP_DB/night.json" "{\"manager\": \"dateprobe\", \"url\": \"$WEB_URL/none/Night-{date}.AppImage\", \"probe_days\": \"2\"}"
    ut -m app -c
    assert_out "⚠ night: no Night-{date}.AppImage found in the last 2 days, skipping"
}

test_static_over_http() {
    settings "app_dir=~/AppImages" "skip_checked=off"
    fake_appimage "$WEB/Tool.AppImage" tool "" "one"
    cfg "$APP_DB/st.json" "{\"manager\": \"static\", \"url\": \"$WEB_URL/Tool.AppImage\"}"
    ut -m app
    assert_out "st ✓ updated to static-"
    assert_json "$APP_DB/st.json" '.state.last_modified | length > 0' true
    ut -m app
    assert_out "st ✓ up to date"
    # a new file at the same URL: another size (and date)
    sleep 1
    fake_appimage "$WEB/Tool.AppImage" tool "" "two, a longer version"
    ut -m app
    assert_out "st ✓ updated to"
    assert_file_has "$APP/Tool.AppImage" "two, a longer version"
}

test_static_http_error_installs_nothing() {
    cfg "$APP_DB/st.json" "{\"manager\": \"static\", \"url\": \"$WEB_URL/nosuch.AppImage\"}"
    ut -m app
    assert_out "⚠ 1 skipped or failed: st"
    refute_glob "$APP" "*.AppImage"
}

# --- jsonfeed (file://) ------------------------------------------------------

test_jsonfeed() {
    fake_appimage "$SRC/Feed-3.2.6-x86_64.AppImage" feed
    jq -n '{stable: [{version: "3.2.6", appimage: [
        {"build-id": "aarch64", filename: "Feed-3.2.6-aarch64.AppImage"},
        {"build-id": "x86_64", filename: "Feed-3.2.6-x86_64.AppImage"}]}]}' > "$SRC/feed.json"
    cfg "$APP_DB/feed.json" "{\"manager\": \"jsonfeed\", \"feed_url\": \"file://$SRC/feed.json\", \"channel\": \"stable\",
                              \"arch_key\": \"x86_64\", \"download_base\": \"file://$SRC/{filename}\"}"
    ut -m app
    assert_out "feed ✓ updated to 3.2.6"
    assert_file "$APP/Feed-3.2.6-x86_64.AppImage"
}
