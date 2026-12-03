# static.ps1: the static manager (a fixed URL, compared by size, date, ETag and
# name). Invoke-StaticHead serves make too. Loaded by update-tools.ps1.

# The static lookup: one HEAD request that follows redirects. Sets asset_url
# (where it landed), asset_name, remote_length, remote_modified, remote_etag
# and latest_tag: static-SIZE-ETAG-NAME, leaving out what the server didn't send.
function Invoke-StaticHead($it, [string]$Url) {
    $r = Invoke-Http $Url -Method HEAD
    if ($r.Code -eq 0 -or $r.Code -ge 400) {
        Say "⚠ $($script:Label): could not reach $Url, skipping"
        return $false
    }
    $h = $r.Headers
    $it.asset_url = $r.Url
    $it.remote_length = if ($h.ContainsKey('content-length')) { $h['content-length'] } else { '' }
    $it.remote_modified = if ($h.ContainsKey('last-modified')) { $h['last-modified'] } else { '' }
    # some servers send no size on HEAD; their ETag still tells a new file apart
    $it.remote_etag = if ($h.ContainsKey('etag')) { $h['etag'] -replace '^W/', '' } else { '' }
    # redirects can land on signed URLs with a long query string
    $path = $it.asset_url -replace '\?.*$', ''
    $it.asset_name = $path.Substring($path.LastIndexOf('/') + 1)
    $tag = 'static'
    foreach ($part in @($it.remote_length, ($it.remote_etag -replace '"', ''), $it.asset_name)) {
        if ($part) { $tag += "-$part" }
    }
    $it.latest_tag = $tag
    $true
}

# The static lookup, for Resolve-LatestAsset: one HEAD request.
function static_Resolve($it) {
    if (-not (Test-RequiredKeys $it 'static manager' 'url')) { return 1 }
    if (-not (Invoke-StaticHead $it $it.url)) { return 1 }
    0
}

# The static up-to-date test, for Test-UpToDate: everything both the server and the cfg have
# agrees.
function static_UpToDate($it, [string]$Installed) {
    Debug-Line "size $($it.remote_length) vs saved $($it.content_length), modified $($it.remote_modified) vs saved $($it.last_modified), ETag $($it.remote_etag) vs saved $($it.etag)"
    if (-not ($it.remote_length + $it.remote_modified + $it.remote_etag)) {
        Say "⚠ $($script:Label): the server gives no size, date or ETag, so it can't tell whether it changed; downloading again"
        return $false
    }
    # the version ends in the file's name: a URL that now lands on
    # another file isn't up to date. A version saved before names were
    # in it can't tell, so the other checks decide.
    $unnamed = 'static-' + $(if ($it.remote_length) { $it.remote_length } else { $it.remote_etag -replace '"', '' })
    if ($it.current_version -and $it.current_version -ne $unnamed -and -not $it.current_version.EndsWith("-$($it.asset_name)")) {
        Debug-Line "file name changed: now $($it.asset_name), saved version $($it.current_version)"
        return $false
    }
    $known = $false; $changed = $false
    foreach ($pair in @(@($it.remote_length, $it.content_length), @($it.remote_modified, $it.last_modified), @($it.remote_etag, $it.etag))) {
        if ($pair[0] -and $pair[1]) { $known = $true; if ($pair[0] -ne $pair[1]) { $changed = $true } }
    }
    return $known -and -not $changed
}

# make's link reader (update-tools.ps1 make): where the link lands, with warnings for a link that
# doesn't look like a download or names one release.
function static_FromLink($it) {
    $given = $script:Link -replace '\?.*$', ''
    $given = $given.Substring($given.LastIndexOf('/') + 1)
    $script:Label = $given
    if (-not (Invoke-StaticHead $it $script:Link)) { exit 1 }
    Debug-Line "the link lands on $($it.asset_name)"
    if ($it.asset_name -notmatch ((Get-AssetPatterns) -join '|')) {
        Say "⚠ $($it.asset_name) doesn't look like a .$($script:Ext) file; check that the link is the download itself"
    }
    # a version in the link itself means it never points at a newer release
    if ($given -match '[0-9]+\.[0-9]+|[0-9]{6,}') {
        Say "⚠ $given names one release: a static cfg only sees that file change. For newer releases, use a link without the version, or `"manager`": `"dirlist`" with * in place of it"
    }
    $it.manager = 'static'; $it.url = $script:Link
    $script:DefaultName = Get-CleanName $it.asset_name
}
