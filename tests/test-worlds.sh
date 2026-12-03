# shellcheck shell=bash disable=SC2154
# test-worlds.sh: the Archipelago worlds mode: plain worlds, release zips that
# bundle a world, zip checks, and a renamed upstream file. Sourced by
# run-tests.

# Static world cfg $1 for file $2 in SRC, with extra JSON keys $3.
world_cfg() {
    cfg "$APW_DB/$1.json" "{\"manager\": \"static\", \"url\": \"file://$SRC/$2\"${3:-}}"
}

test_world_install() {
    need unzip
    fake_world "$SRC/fakeworld.apworld"
    world_cfg fakeworld fakeworld.apworld
    ut -m apw
    assert_rc 0
    assert_out "fakeworld ✓ updated to"
    assert_file "$APW/fakeworld.apworld"
    assert_mode "$APW/fakeworld.apworld" 644
    assert_json "$APW_DB/fakeworld.json" .state.installed_file fakeworld.apworld
    refute_glob "$APW/.update-tools/tmp" "*"
}

test_world_from_bundle() {
    need unzip
    fake_world "$T/inner.apworld"
    fake_bundle "$SRC/Mod-1.0.zip" "$T/inner.apworld"
    world_cfg inner Mod-1.0.zip
    ut -m apw
    assert_out "inner ✓ updated to"
    assert_file "$APW/inner.apworld"
    # the mod's own files belong in the game folder, not here
    refute_file "$APW/plugin.dll"
    refute_glob "$APW" "*.zip"
}

test_world_bundle_with_several() {
    need unzip
    fake_world "$T/one.apworld"
    fake_world "$T/two.apworld"
    python3 -I - "$SRC/Both.zip" "$T/one.apworld" "$T/two.apworld" <<'EOF'
import sys, zipfile, os
with zipfile.ZipFile(sys.argv[1], 'w') as z:
    for f in sys.argv[2:]:
        z.write(f, 'Mod/' + os.path.basename(f))
EOF
    world_cfg both Both.zip
    ut -m apw
    assert_out "✗ both: release zip holds several .apworld files, set apworld_filename:"
    refute_glob "$APW" "*.apworld"
    # apworld_filename picks one
    world_cfg both Both.zip ', "apworld_filename": "two*"'
    ut -m apw
    assert_file "$APW/two.apworld"
    refute_file "$APW/one.apworld"
}

test_world_not_a_zip() {
    need unzip
    printf 'an error page' > "$SRC/broken.apworld"
    world_cfg broken broken.apworld
    ut -m apw
    assert_out "✗ broken: download is not a valid .apworld (zip)"
    refute_file "$APW/broken.apworld"
    refute_glob "$APW/.update-tools/tmp" "*"
    assert_json "$APW_DB/broken.json" .state null
}

test_world_renamed_upstream() {
    need unzip
    fake_world "$SRC/oldname.apworld" world
    world_cfg world oldname.apworld
    ut -m apw
    assert_file "$APW/oldname.apworld"
    # the upstream file now has another name: never two files for one world
    fake_world "$SRC/newname.apworld" world
    world_cfg world newname.apworld ', "state": {"installed_file": "oldname.apworld"}'
    ut -m apw
    assert_file "$APW/newname.apworld"
    refute_file "$APW/oldname.apworld"
    # the old one isn't kept aside either
    refute_glob "$APW/.update-tools/tmp" "*"
    assert_json "$APW_DB/world.json" .state.installed_file newname.apworld
}

test_world_from_github() {
    need unzip
    fake_world "$SRC/ghworld.apworld"
    github_releases o/ghworld "[$(gh_release v1.0 false "ghworld.apworld=file://$SRC/ghworld.apworld")]"
    cfg "$APW_DB/ghworld.json" '{"manager": "github", "repo": "o/ghworld", "repo_filename": "ghworld.apworld"}'
    ut -m apw
    assert_out "ghworld ✓ updated to v1.0"
    assert_file "$APW/ghworld.apworld"
    assert_json "$APW_DB/ghworld.json" .state.current_version v1.0
    assert_json "$APW_DB/ghworld.json" .state.etag '"e1"'
    assert_json "$APW_DB/ghworld.json" '.state.asset_digest | startswith("sha256:")' true
}

test_worlds_share_a_repo() {
    need unzip
    fake_world "$SRC/lilies.apworld"
    fake_world "$SRC/magnolia.apworld"
    # each world's newest release that has its file, not the repo's newest
    github_releases o/ender "[$(gh_release magnolia-2 false "magnolia.apworld=file://$SRC/magnolia.apworld"),
                              $(gh_release lilies-1 false "lilies.apworld=file://$SRC/lilies.apworld")]"
    cfg "$APW_DB/lilies.json" '{"manager": "github", "repo": "o/ender", "repo_filename": "lilies.apworld"}'
    cfg "$APW_DB/magnolia.json" '{"manager": "github", "repo": "o/ender", "repo_filename": "magnolia.apworld"}'
    ut -m apw
    assert_out "lilies ✓ updated to lilies-1"
    assert_out "magnolia ✓ updated to magnolia-2"
    # the release list is fetched once per run
    [[ $(stub_requests o/ender) == 1 ]] || fail "release list fetched $(stub_requests o/ender) times"
}
