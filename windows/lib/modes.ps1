# modes.ps1: each mode's settings and folder, and the modes: Invoke-Mode runs
# one (its folder, its cfgs, each item through Invoke-UpdateItem in items.ps1),
# Invoke-Modes runs several in turn. The hooks where the modes differ are
# functions named TYPE_HOOK in modules\apworlds.ps1 and modules\isos.ps1.
# Loaded by update-tools.ps1.

# Set by the menu (menu.ps1): the single items chosen per mode (ModeItems, a
# list of names; a mode not in it runs all its items), the lists the check
# fills (AvailableList: TYPE<tab>NAME<tab>VERSION per update found;
# SummaryLines: TITLE<tab>LINE), and a heading for every mode with HeadingNote
# after the title. Shown is the version an update would bring.
$script:ModeItems = @{}
$script:AvailableList = $null
$script:SummaryLines = $null
$script:AlwaysHeadings = $false
$script:HeadingNote = ''
$script:Shown = ''

# Each mode's settings: its title, cfg extension, key in the settings file, and
# the hints for a missing folder.
function Get-ModeSettings([string]$Type) {
    switch ($Type) {
        'apw' { @{ Title = 'Archipelago worlds'; Ext = 'apworld'; DirKey = 'apw_dir'
                   NotFoundHint = 'Is the games drive mounted?'; RootHint = 'Point to the folder with -Root DIR.' } }
        'iso' { @{ Title = 'ISOs'; Ext = 'iso'; DirKey = 'iso_dir'
                   NotFoundHint = 'Is the Ventoy drive mounted?'; RootHint = 'Point to it with -Root DIR.' } }
    }
}

# The mode's folder ($S from Get-ModeSettings): -Root, else the settings
# file's, without a trailing / or \ (a bare "E:" gets its \ back: alone it
# means the current folder on E:). Returns @{ Dir; Rc }: Rc 0 when it's there,
# 1 when none is set, 2 when it isn't there; each caller says so in its own
# words.
function Get-ModeDir($S, [string]$Root) {
    $dir = if ($Root) { $Root } else { (Get-Settings)[$S.DirKey] }
    if (-not $dir) { return @{ Dir = ''; Rc = 1 } }
    $dir = $dir.TrimEnd('/', '\')
    if ($dir -match '^[A-Za-z]:$') { $dir += '\' }
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) { return @{ Dir = $dir; Rc = 2 } }
    @{ Dir = $dir; Rc = 0 }
}

# One mode: its folder, its cfgs, each item in turn. Returns $false when the
# mode can't run (no folder set, or the folder is missing).
function Invoke-Mode([string]$Type, [string]$Root, [bool]$All) {
    $s = Get-ModeSettings $Type
    $script:Type = $Type; $script:Ext = $s.Ext
    $rootHint = if ($All) { '' } else { " $($s.RootHint)" }
    $d = Get-ModeDir $s $Root
    if ($d.Rc -eq 1) {
        Write-Err "ERROR: no folder set for $($s.Title): add $($s.DirKey)=DIR to $(Format-Path $script:SettingsFile).$rootHint"
        return $false
    }
    if ($d.Rc -eq 2) {
        $hint = if ($s.NotFoundHint) { " $($s.NotFoundHint)" } else { '' }
        Write-Err "ERROR: $($d.Dir) not found.$hint$rootHint"
        return $false
    }
    $script:Dir = (Resolve-Path -LiteralPath $d.Dir).ProviderPath
    # the scripts' own folder in the item folder (dot-prefixed: Archipelago
    # skips it in custom_worlds): db holds the cfgs, tmp the staged downloads
    # and old versions during an install, on the items' own disk
    $script:Root = $script:Dir
    $cfgDir = Join-Path (Join-Path $script:Dir '.update-tools') 'db'
    $script:TmpDir = Join-Path (Join-Path $script:Dir '.update-tools') 'tmp'
    [void](New-Item -ItemType Directory -Force -Path $cfgDir)
    $script:Staged = ''
    [void](Invoke-Hook 'PrepareDir' $null)

    # -Filter would also match *.jsonX on Windows
    $cfgs = @(Get-ChildItem -LiteralPath $cfgDir -File | Where-Object { $_.Name -like '*.json' } | Sort-Object Name | ForEach-Object { $_.FullName })
    # the menu's choice of single items, by name (none: all of them)
    if ($script:ModeItems.ContainsKey($Type)) {
        $wanted = @($script:ModeItems[$Type])
        $cfgs = @($cfgs | Where-Object { $wanted -ccontains [IO.Path]::GetFileNameWithoutExtension($_) })
    }
    # the layout from before 2026-11-07 isn't read any more
    $oldDir = Join-Path $script:Dir '.cfg'
    if (Test-Path -LiteralPath $oldDir -PathType Container) { Say "⚠ $oldDir is ignored: cfgs are NAME.json in .update-tools/db now" }
    if ($cfgs.Count -eq 0) {
        Say "⚠ no *.json files in $cfgDir, nothing to do"
        return $true
    }
    Start-Progress $s.Title $cfgs.Count
    $total = [Diagnostics.Stopwatch]::StartNew()
    try {
        # each item's $script:Outcome (set when it ends well) is tallied for the
        # summary; one that ends without it has said why it was skipped or failed
        $tally = @{ updated = 0; installed = 0; current = 0; recent = 0; unchecked = 0
                    available = [Collections.Generic.List[string]]::new()
                    problems = [Collections.Generic.List[string]]::new() }
        for ($i = 0; $i -lt $cfgs.Count; $i++) {
            $watch = [Diagnostics.Stopwatch]::StartNew()
            $script:Outcome = ''
            $rc = Invoke-UpdateItem $cfgs[$i] $i $cfgs.Count
            if ($script:DebugOn) { Say ("  · $($script:Label): took {0:N2}s" -f $watch.Elapsed.TotalSeconds) }
            # a GitHub rate limit: this item wasn't checked either
            if ($rc -eq 2) { $tally.unchecked = $cfgs.Count - $i; break }
            switch ($script:Outcome) {
                'available' {
                    $tally.available.Add($script:Label)
                    # the menu's list of updates to download
                    if ($null -ne $script:AvailableList) { $script:AvailableList.Add("$Type`t$($script:Label)`t$($script:Shown)") }
                }
                ''          { $tally.problems.Add($script:Label) }
                default     { $tally[$script:Outcome]++ }
            }
        }
        Write-Summary $tally
    } finally {
        # Ctrl+C included: no half-downloaded file stays, and an old version
        # set aside goes back unless the new one got in
        Remove-IfThere $script:Staged
        if ($script:TmpDir) { Remove-IfThere (Join-Path $script:TmpDir 'extracted.apworld') }
        Complete-Previous
        # ISOs need tmp only during an update
        if ($Type -eq 'iso') { Remove-EmptyTree $script:TmpDir }
        $script:Done = $cfgs.Count
        if ($script:DebugOn) { Say ("  · total: took {0:N2}s" -f $total.Elapsed.TotalSeconds) }
        Stop-Progress
    }
    $true
}

# Runs each mode in turn, under a ▶ heading when there's more than one (or the
# menu asks for it), carrying on past one that can't run. $false if any
# couldn't, after a ⚠ skipped: line when there were several. $All leaves out
# the -Root hint (each mode's own folder is used).
function Invoke-Modes([string[]]$Modes, [string]$Root, [bool]$All) {
    $skipped = @()
    foreach ($m in $Modes) {
        $title = (Get-ModeSettings $m).Title
        if ($Modes.Count -gt 1 -or $script:AlwaysHeadings) {
            $note = if ($script:HeadingNote) { ": $($script:HeadingNote)" } else { '' }
            Say "▶ $title$note"
        }
        $script:TmpDir = ''
        if (-not (Invoke-Mode $m $Root $All)) {
            $skipped += $title
            if ($null -ne $script:SummaryLines) { $script:SummaryLines.Add("$title`t⚠ couldn't run") }
        }
    }
    if ($skipped.Count -eq 0) { return $true }
    if ($Modes.Count -gt 1) { Say "⚠ skipped: $($skipped -join ', ')" }
    $false
}
