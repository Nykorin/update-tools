# dirlist.ps1: the dirlist manager (globs in a URL, resolved against the
# server's folder listings). Loaded by update-tools.ps1.

# GNU sort -V order for two strings: digit runs compare as numbers, the rest
# as text. Returns <0, 0 or >0.
function Compare-Version([string]$A, [string]$B) {
    $pa = [regex]::Matches($A, '\d+|\D+'); $pb = [regex]::Matches($B, '\d+|\D+')
    for ($i = 0; $i -lt [Math]::Min($pa.Count, $pb.Count); $i++) {
        $x = $pa[$i].Value; $y = $pb[$i].Value
        $dx = $x -match '^\d'; $dy = $y -match '^\d'
        if ($dx -and $dy) {
            $c = ([decimal]$x).CompareTo([decimal]$y)
        } else {
            $c = [string]::CompareOrdinal($x, $y)
        }
        if ($c -ne 0) { return $c }
    }
    $pa.Count - $pb.Count
}

# Names in a server's folder listing, folders with a trailing "/". Copes with
# plain index pages and SourceForge (absolute links ending in "/download").
# Rc 1: the folder isn't there (404, 410, so the next candidate may be tried);
# Rc 2: no answer (timeout, connection error, other HTTP errors).
function Get-DirListing([string]$Url) {
    $r = Invoke-Http $Url
    if ($r.Code -ge 200 -and $r.Code -lt 300) {
        $names = [Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
        foreach ($m in [regex]::Matches($r.Body, 'href="([^"]+)"')) {
            $h = $m.Groups[1].Value -replace '[?#].*$', '' -replace '/download$', ''
            $dir = $h.EndsWith('/')
            $h = $h.TrimEnd('/')
            $name = $h.Substring($h.LastIndexOf('/') + 1)
            if ($name -and $name -ne '.' -and $name -ne '..') { [void]$names.Add($(if ($dir) { "$name/" } else { $name })) }
        }
        return @{ Rc = 0; Names = @($names) }
    }
    if ($r.Code -in 404, 410) { return @{ Rc = 1 } }
    @{ Rc = 2 }
}

# The entries matching glob $Glob, newest first, judged by the numbers in the
# part the wildcards matched: EndeavourOS_Titan-Nova-2026.08.15 must beat
# Ganymede-Neo-2026.01.12, and the fixed "amd64" in a name must not count.
# Entries without any number there come last; URL escapes don't count.
function Sort-Newest([string]$Glob, [string[]]$Entries) {
    $first = $Glob.IndexOfAny([char[]]'[*?')
    $head = if ($first -ge 0) { $first } else { $Glob.Length }
    $tail = $Glob.Length - $Glob.LastIndexOf('*') - 1
    if ($Glob.LastIndexOf('*') -lt 0) { $tail = 0 }
    $items = [Collections.Generic.List[object]]::new()
    foreach ($e in $Entries) {
        if (-not ($e -clike $Glob)) { continue }
        $k = if ($e.Length -ge $head + $tail) { $e.Substring($head, $e.Length - $head - $tail) } else { '' }
        $k = ($k -replace '%[0-9A-Fa-f]{2}', ' ' -replace '[^0-9]+', '.').Trim('.')
        $items.Add([pscustomobject]@{ Has = [int]($k -ne ''); Key = $k; Entry = $e })
    }
    # few entries, so a plain insertion sort with the three-key comparison
    $sorted = [Collections.Generic.List[object]]::new()
    foreach ($it in $items) {
        $at = $sorted.Count
        for ($i = 0; $i -lt $sorted.Count; $i++) {
            $o = $sorted[$i]
            $c = $it.Has - $o.Has
            if ($c -eq 0) { $c = Compare-Version $it.Key $o.Key }
            if ($c -eq 0) { $c = Compare-Version $it.Entry $o.Entry }
            if ($c -gt 0) { $at = $i; break }
        }
        $sorted.Insert($at, $it)
    }
    @($sorted | ForEach-Object { $_.Entry })
}

# $Prefix = URL so far (ending in "/"), $Segs = the remaining path segments. A
# glob in a folder falls back to the next-newest match (up to 3) when the rest
# finds nothing. @{ Rc 0 and Url; Rc 1 nothing matches; Rc 2 and Url = the
# folder that gave no answer (no fallback: an older folder would offer a
# downgrade) }.
function Resolve-Segments([string]$Prefix, [string[]]$Segs) {
    $seg = $Segs[0]
    $rest = if ($Segs.Count -gt 1) { $Segs[1..($Segs.Count - 1)] } else { @() }
    if ($rest.Count) { $seg += '/' }
    if ($seg.IndexOfAny([char[]]'*[') -lt 0) {
        if ($rest.Count) { return Resolve-Segments "$Prefix$seg" $rest }
        return @{ Rc = 0; Url = "$Prefix$seg" }
    }
    $listing = Get-DirListing $Prefix
    if ($listing.Rc -eq 2) { return @{ Rc = 2; Url = $Prefix } }
    if ($listing.Rc -ne 0) { return @{ Rc = 1 } }
    $cands = @(Sort-Newest $seg $listing.Names | Select-Object -First 3)
    foreach ($cand in $cands) {
        if (-not $rest.Count) { return @{ Rc = 0; Url = "$Prefix$cand" } }
        $r = Resolve-Segments "$Prefix$cand" $rest
        if ($r.Rc -ne 1) { return $r }
    }
    @{ Rc = 1 }
}

function Resolve-GlobUrl([string]$Url) {
    $scheme = $Url.Substring(0, $Url.IndexOf('://'))
    $parts = $Url.Substring($scheme.Length + 3).Split('/')
    $rest = if ($parts.Count -gt 1) { $parts[1..($parts.Count - 1)] } else { @() }
    Resolve-Segments "${scheme}://$($parts[0])/" $rest
}

# The dirlist lookup, for Resolve-LatestAsset: the newest matching file, never older than the
# installed one.
function dirlist_Resolve($it) {
    if (-not (Test-RequiredKeys $it 'dirlist manager' 'url')) { return 1 }
    $g = Resolve-GlobUrl $it.url
    $file = $it.url.Substring($it.url.LastIndexOf('/') + 1)
    if ($g.Rc -eq 2) { Say "⚠ $($script:Label): could not list $($g.Url), skipping"; return 1 }
    if ($g.Rc) { Say "⚠ $($script:Label): nothing on the server matches $file, skipping"; return 1 }
    $it.asset_url = $g.Url
    $it.asset_name = $g.Url.Substring($g.Url.LastIndexOf('/') + 1)
    # never offer an older build than the installed one (a mirror still
    # syncing, say), ranked by the URL's glob
    if ($it.installed_file -and $it.asset_name -ne $it.installed_file) {
        $newest = @(Sort-Newest $file @($it.asset_name, $it.installed_file))
        if ($newest.Count -and $newest[0] -eq $it.installed_file) {
            Say "⚠ $($script:Label): the server's newest is $($it.asset_name), older than the installed $($it.installed_file), skipping"
            return 1
        }
    }
    $it.asset_url += [string]$it.download_suffix
    $it.latest_tag = $it.asset_name
    0
}
