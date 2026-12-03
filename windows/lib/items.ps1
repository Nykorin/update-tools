# items.ps1: a mode's items: Invoke-UpdateItem handles one cfg (the same
# steps for every mode, with the mode's hooks), and the results
# (Report-UpToDate, the summary). Loaded by update-tools.ps1.

# Runs hook $Hook of the current mode with the item; $true if there is none.
function Invoke-Hook([string]$Hook, $it) {
    $cmd = Get-Command "$($script:Type)_$Hook" -CommandType Function -ErrorAction SilentlyContinue
    if (-not $cmd) { return $true }
    $r = & $cmd $it
    $r -ne $false
}

function Report-UpToDate($it) {
    if (-not $script:CheckOnly) { Save-UpdateMetadata $it }
    $shown = if ($it.latest_tag) { $it.latest_tag } else { $it.installed_file }
    Status-Final "✓ up to date ($shown)"
    $script:Outcome = 'current'
}

# The mode's summary, after its last item: what went well in one line, then the
# items that need a look, by name, so a long run's failures can't hide in the
# scrollback. $T holds the tallies from Invoke-Mode.
# A summary line: printed, and kept for the menu's download list (its header).
function Say-Summary([string]$Text) {
    Say $Text
    if ($null -ne $script:SummaryLines) { $script:SummaryLines.Add("$((Get-ModeSettings $script:Type).Title)`t$Text") }
}

function Write-Summary($T) {
    $parts = @()
    if ($T.updated)   { $parts += "$($T.updated) updated" }
    if ($T.installed) { $parts += "$($T.installed) installed" }
    if ($T.current)   { $parts += "$($T.current) up to date" }
    if ($T.recent)    { $parts += "$($T.recent) checked recently" }
    if ($parts.Count) { Say-Summary "✓ $($parts -join ', ')" }
    if ($T.available.Count) {
        $word = if ($T.available.Count -eq 1) { 'update' } else { 'updates' }
        Say-Summary "⬆ $($T.available.Count) $word available: $($T.available -join ', ')"
    }
    if ($T.problems.Count) { Say-Summary "⚠ $($T.problems.Count) skipped or failed: $($T.problems -join ', ')" }
    if ($T.unchecked) { Say-Summary "⚠ $($T.unchecked) not checked (GitHub rate limit)" }
}

# One cfg: check it, and update it if needed. The same steps for every mode,
# with the mode's hooks where they differ. Returns 2 to stop the whole run.
function Invoke-UpdateItem([string]$CfgFile, [int]$Index, [int]$Count) {
    $name = [IO.Path]::GetFileName($CfgFile)
    $name = $name.Substring(0, $name.Length - '.json'.Length)
    $script:Label = $name
    $script:Done = $Index
    Status ''

    $it = Read-Item $CfgFile
    if ($null -eq $it) { return 0 }
    $it.name = $name; $it.cfg_file = $CfgFile; $it.dir = $script:Dir
    Debug-Line "cfg: manager=$(if ($it.manager) { $it.manager } else { '?' }) version=$(if ($it.current_version) { $it.current_version } else { 'none' }) installed_file=$(if ($it.installed_file) { $it.installed_file } else { 'none' }) last_checked=$(if ($it.last_checked) { $it.last_checked } else { 'never' })"
    if (-not (Invoke-Hook 'Setup' $it)) { return 0 }

    $it.installed_path = Find-Installed $it $it.dir
    if ($it.installed_path) { Debug-Line "installed file: $(Split-Path -Leaf $it.installed_path)" }
    else { Debug-Line 'not installed yet: installing it' }

    # skip_checked and skip_hours in the settings file: once per 24 hours by default
    if (-not $script:ForceAll -and $it.installed_path -and (Test-CheckedRecently $it)) {
        $shown = if ($it.current_version) { $it.current_version } else { $it.installed_file }
        Status-Final "✓ already checked $($it.checked_ago) ago ($shown)"
        $script:Outcome = 'recent'
        return 0
    }

    # a 304 has no download URL, so ask for the full list when installing;
    # -Force always does (a static item's etag is the file's ETag, still needed)
    if ($it.manager -eq 'github' -and ($script:ForceAll -or -not $it.installed_path)) {
        $it.etag = ''
        Debug-Line $(if ($it.installed_path) { 'full release list requested (-Force)' } else { 'full release list requested (not installed yet)' })
    }
    $rc = Resolve-LatestAsset $it
    if ($rc -eq 2) {
        # every further GitHub request would fail the same way
        Say "  ✗ stopping, $($Count - $Index - 1) more $($script:Ext)(s) not checked"
        return 2
    }
    if ($rc) { return 0 }

    # nothing newer on the server, but the installed file is gone
    if ($it.remote_unchanged -and -not $it.installed_path) {
        $what = if ($it.installed_file) { $it.installed_file } else { 'its file' }
        Say "⚠ $($name): $what is missing and the server has nothing newer, skipping"
        return 0
    }
    # nothing newer (an old ISO's checksum file may be gone with it)
    if ($it.remote_unchanged) { Report-UpToDate $it; return 0 }
    if (-not (Invoke-Hook 'PrepareCheck' $it)) { return 0 }
    if ($it.installed_path -and (Test-UpToDate $it $it.installed_path)) { Report-UpToDate $it; return 0 }

    # -Check: report it, download and write nothing
    if ($script:CheckOnly) {
        $script:Shown = Get-ShownVersion $it $it.asset_name
        Status-Final "⬆ update available: $($script:Shown)"
        $script:Outcome = 'available'
        return 0
    }

    if (-not (Invoke-Hook 'Preflight' $it)) { return 0 }
    Status $(if ($it.installed_path) { '⬆ updating' } else { '⬇ installing' })

    $it.tmp_download = ''
    [void](Invoke-Hook 'Stage' $it)
    $script:Staged = $it.tmp_download
    if (-not (Save-Download $it.asset_url $it.tmp_download)) {
        Say "  ✗ Failed to download update for $name"
        Remove-IfThere $it.tmp_download
        return 0
    }
    Debug-Line "downloaded to $($it.tmp_download)"

    if (-not (Invoke-Hook 'Validate' $it)) {
        Remove-IfThere $it.tmp_download
        $script:Staged = ''
        return 0
    }
    $script:Staged = $it.tmp_download

    $newName = Select-InstallName $it $it.asset_name
    $target = Join-Path $it.dir $newName

    # the installed version (and a stray file already using the new name)
    # waits in .tmp until the new one is in place
    if (-not (Set-Aside @($it.installed_path, $target))) {
        Say "  ✗ $($name): could not move the old version aside, nothing changed"
        Remove-IfThere $it.tmp_download
        return 0
    }

    # a rename on one disk; should it still fail, put the old version back
    Start-Install $target
    if (-not (Move-File $it.tmp_download $target)) {
        Restore-Previous
        Say "  ✗ $($name): could not install $newName, kept the old one"
        Remove-IfThere $it.tmp_download
        return 0
    }
    $script:Staged = ''
    Debug-Line "installed as $newName"
    Remove-Previous

    [void](Invoke-Hook 'Extras' $it)

    $it.installed_file = $newName
    Save-UpdateMetadata $it
    Status-Final "✓ updated to $(Get-ShownVersion $it $it.installed_file)"
    # installed_path is still the old file's, empty on a first install
    $script:Outcome = if ($it.installed_path) { 'updated' } else { 'installed' }
    0
}
