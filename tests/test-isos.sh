# shellcheck shell=bash disable=SC2154
# test-isos.sh: the ISO mode: checksums (required, verified before anything is
# replaced), the "folder" key, and updates that change the file name.
# Sourced by run-tests.

# Static ISO cfg $1 for file $2 in SRC, in folder $3, with checksum file $4
# (default SHA256SUMS) and extra JSON keys $5.
iso_cfg() {
    cfg "$ISO_DB/$1.json" "{\"folder\": \"$3\", \"manager\": \"static\", \"url\": \"file://$SRC/$2\",
                            \"checksum\": \"${4:-SHA256SUMS}\"${5:-}}"
}

test_iso_install() {
    fake_iso "$SRC/Test-1.0.iso" "iso one"
    iso_cfg test Test-1.0.iso Linux/Test
    ut -m iso
    assert_rc 0
    assert_out "test ✓ updated to"
    assert_content "$ISO/Linux/Test/Test-1.0.iso" "iso one"
    # the upstream checksum file is saved next to it
    assert_file "$ISO/Linux/Test/SHA256SUMS"
    assert_json "$ISO_DB/test.json" .state.installed_file Test-1.0.iso
    assert_json "$ISO_DB/test.json" .state.checksum_file SHA256SUMS
    assert_json "$ISO_DB/test.json" .state.iso_hash "sha256:$(sha256sum < "$SRC/Test-1.0.iso" | cut -d' ' -f1)"
    # no download, old version or tmp folder left
    refute_glob "$ISO/Linux/Test" ".*.part"
    refute_file "$ISO/.update-tools/tmp"
}

test_iso_up_to_date_by_checksum() {
    settings "iso_dir=$ISO" "skip_checked=off"
    fake_iso "$SRC/Test.iso" "same"
    iso_cfg test Test.iso Linux/Test
    ut -m iso
    ut -m iso -d
    assert_out "test ✓ up to date"
    assert_out "  · test: installed sha256:"
}

test_iso_checksum_mismatch_keeps_the_old() {
    settings "iso_dir=$ISO" "skip_checked=off"
    fake_iso "$SRC/Test.iso" "version one"
    iso_cfg test Test.iso Linux/Test
    ut -m iso
    # a new ISO whose checksum file lists another hash
    printf 'version two, corrupted' > "$SRC/Test.iso"
    printf '%064d  Test.iso\n' 0 > "$SRC/SHA256SUMS"
    ut -m iso
    assert_out "✗ test: checksum mismatch for Test.iso, download deleted"
    assert_content "$ISO/Linux/Test/Test.iso" "version one"
    refute_glob "$ISO/Linux/Test" ".*.part"
    refute_file "$ISO/.update-tools/tmp"
}

test_iso_update_with_a_new_name() {
    settings "iso_dir=$ISO" "skip_checked=off"
    fake_iso "$SRC/Distro-1.iso" "one"
    iso_cfg distro Distro-1.iso Distro '{iso}.sha256'
    sha256sum "$SRC/Distro-1.iso" | sed "s|$SRC/||" > "$SRC/Distro-1.iso.sha256"
    ut -m iso
    assert_file "$ISO/Distro/Distro-1.iso"
    assert_file "$ISO/Distro/Distro-1.iso.sha256"
    fake_iso "$SRC/Distro-2.iso" "two"
    sha256sum "$SRC/Distro-2.iso" | sed "s|$SRC/||" > "$SRC/Distro-2.iso.sha256"
    jq --arg u "file://$SRC/Distro-2.iso" '.url = $u' "$ISO_DB/distro.json" > "$T/x" && mv "$T/x" "$ISO_DB/distro.json"
    ut -m iso
    assert_out "distro ✓ updated to"
    assert_content "$ISO/Distro/Distro-2.iso" "two"
    refute_file "$ISO/Distro/Distro-1.iso"
    refute_file "$ISO/Distro/Distro-1.iso.sha256"
    # the old ISO isn't kept aside either (tmp exists only during an update)
    refute_file "$ISO/.update-tools/tmp"
    assert_file "$ISO/Distro/Distro-2.iso.sha256"
}

test_iso_check_creates_nothing() {
    fake_iso "$SRC/Test.iso" "x"
    iso_cfg test Test.iso New/Folder
    ut -m iso -c
    assert_out "test ⬆ update available"
    refute_file "$ISO/New"
}

test_iso_folder_must_stay_inside() {
    fake_iso "$SRC/Test.iso" "x"
    iso_cfg up Test.iso ../outside
    iso_cfg abs Test.iso /tmp/x
    ut -m iso
    assert_out "⚠ up: folder must be a path inside $ISO, like Linux/Fedora/Fedora, skipping"
    assert_out "⚠ abs: folder must be a path inside $ISO"
    refute_file "$T/outside"
}

test_iso_needs_a_checksum() {
    fake_iso "$SRC/Test.iso" "x"
    cfg "$ISO_DB/nosum.json" "{\"folder\": \"T\", \"manager\": \"static\", \"url\": \"file://$SRC/Test.iso\"}"
    ut -m iso
    assert_out "⚠ nosum: an ISO cfg needs checksum, skipping"
    refute_file "$ISO/T/Test.iso"
}

test_iso_not_listed_in_checksum_file() {
    fake_iso "$SRC/Test.iso" "x"
    printf '%064d  Other.iso\n' 0 > "$SRC/SHA256SUMS"
    iso_cfg test Test.iso T
    ut -m iso
    assert_out "⚠ test: Test.iso isn't listed in SHA256SUMS, skipping"
    refute_file "$ISO/T/Test.iso"
}

test_iso_name_with_an_escaped_space() {
    fake_iso "$SRC/Distro 1.iso" "spaced"
    iso_cfg sp 'Distro%201.iso' Distro
    ut -m iso
    assert_out "sp ✓ updated to"
    # the checksum file lists the name with its space
    assert_content "$ISO/Distro/Distro 1.iso" "spaced"
    assert_json "$ISO_DB/sp.json" .state.installed_file "Distro 1.iso"
}
