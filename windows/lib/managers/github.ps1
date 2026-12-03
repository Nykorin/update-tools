# github.ps1: the github manager (api.github.com releases), its requests, the
# token and the request budget. Loaded by update-tools.ps1.

# The GitHub token: $env:GITHUB_TOKEN, else the first line of github_token in
# the config folder. Never printed.
$script:GithubToken = $env:GITHUB_TOKEN
if (-not $script:GithubToken) {
    $tokenFile = Join-Path (Get-ConfigDir) 'github_token'
    if (Test-Path -LiteralPath $tokenFile -PathType Leaf) {
        $script:GithubToken = ([IO.File]::ReadAllLines($tokenFile) | Select-Object -First 1).Trim()
    }
}

$script:GH = @{ Cache = @{}; Etags = @{}; Next = @{}; Calls = 0; Free = 0
                Limit = ''; Remaining = ''; Reset = ''; RateLimited = $false }

# GitHub dates as GitHub sends them; PowerShell 7 turns them into DateTime.
function Format-GithubDate($d) {
    if ($d -is [datetime]) { return $d.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'") }
    [string]$d
}

# The release list at $ApiUrl, fetched once per run. $Etag = the one this item
# saved; a 304 for it means nothing changed. Returns @{ Rc; Releases; Etag }:
# Rc 0 ok, 1 skip this item, 2 GitHub is rate limiting, 3 unchanged.
function Get-GithubReleases($it, [string]$ApiUrl, [string]$Etag = '') {
    if ($script:GH.Cache.ContainsKey($ApiUrl)) {
        Debug-Line "GitHub $($ApiUrl -replace '^https://api.github.com/', ''): from this run's cache"
        return @{ Rc = 0; Releases = $script:GH.Cache[$ApiUrl]; Etag = $script:GH.Etags[$ApiUrl] }
    }
    if ($script:GH.RateLimited) {
        Say "⚠ $($script:Label): GitHub rate limit reached earlier this run, skipping"
        return @{ Rc = 2 }
    }
    # the same Accept as curl, so both versions get the same ETag for a list
    $headers = @{ Accept = '*/*' }
    if ($Etag) { $headers['If-None-Match'] = $Etag }
    $r = Invoke-Http $ApiUrl -Headers $headers -Token
    $h = $r.Headers
    if ($h.ContainsKey('x-ratelimit-limit')) { $script:GH.Limit = $h['x-ratelimit-limit'] }
    if ($h.ContainsKey('x-ratelimit-remaining')) { $script:GH.Remaining = $h['x-ratelimit-remaining'] }
    if ($h.ContainsKey('x-ratelimit-reset')) { $script:GH.Reset = $h['x-ratelimit-reset'] }
    $sent = if ($Etag) { ' (sent ETag)' } else { '' }
    Debug-Line "GitHub $($ApiUrl -replace '^https://api.github.com/', '')$sent → HTTP $($r.Code), $(if ($script:GH.Remaining) { $script:GH.Remaining } else { '?' }) requests left"
    if ($r.Hops -gt 0) { Debug-Line "repo $($it.repo) has moved (redirected to $($r.Url)); consider updating repo= in the cfg" }
    # a 304 doesn't count against the limit when the request carries a token
    if ($r.Code -eq 304 -and $script:GithubToken) { $script:GH.Free++ } else { $script:GH.Calls++ }

    switch ($r.Code) {
        200 {
            # assigned first: Windows PowerShell 5.1 doesn't unroll a JSON array
            try { $parsed = ConvertFrom-Json $r.Body; $releases = @($parsed) } catch { $releases = @() }
            $etagNow = if ($h.ContainsKey('etag')) { $h['etag'] } else { '' }
            $next = ''
            if ($h.ContainsKey('link') -and $h['link'] -match '<([^>]*)>; rel="next"') { $next = $Matches[1] }
            $script:GH.Cache[$ApiUrl] = $releases
            $script:GH.Etags[$ApiUrl] = $etagNow
            $script:GH.Next[$ApiUrl] = $next
            return @{ Rc = 0; Releases = $releases; Etag = $etagNow }
        }
        304 { return @{ Rc = 3; Etag = $Etag } }
        { $_ -in 403, 429 } {
            if ($r.Code -eq 429 -or $r.Body -match '(?i)rate limit') {
                $script:GH.RateLimited = $true
                $when = ''
                if ($script:GH.Reset -match '^\d+$') {
                    $when = ' (resets {0:HH:mm})' -f [DateTimeOffset]::FromUnixTimeSeconds([long]$script:GH.Reset).LocalDateTime
                }
                Say "✗ $($script:Label): GitHub rate limit reached$when"
                return @{ Rc = 2 }
            }
            Say "⚠ $($script:Label): GitHub request failed (HTTP 403), skipping"
        }
        404 { Say "⚠ $($script:Label): GitHub repo $($it.repo) not found (HTTP 404), skipping" }
        0 { Say "⚠ $($script:Label): no response from GitHub, skipping" }
        default { Say "⚠ $($script:Label): GitHub request failed (HTTP $($r.Code)), skipping" }
    }
    @{ Rc = 1 }
}

# The last line of a run: the GitHub request budget, when GitHub was asked.
function Get-RateSummary {
    if ($script:GH.Calls + $script:GH.Free -eq 0) { return '' }
    if ($script:GH.Limit -notmatch '^\d+$' -or $script:GH.Remaining -notmatch '^\d+$') { return '' }
    $warn = if ([int]$script:GH.Remaining * 10 -le [int]$script:GH.Limit) { '⚠ ' } else { '' }
    $when = ''
    if ($script:GH.Reset -match '^\d+$') {
        $when = ', resets {0:HH:mm}' -f [DateTimeOffset]::FromUnixTimeSeconds([long]$script:GH.Reset).LocalDateTime
    }
    "${warn}GitHub API: $($script:GH.Remaining)/$($script:GH.Limit) requests left$when (used $($script:GH.Calls) this run)"
}

# @(tag, url, digest) for the newest suitable release with a matching asset, or
# $null. digest is GitHub's sha256, or updated:<time> for older assets.
function Select-GithubAsset($Releases, [string]$Pattern, [bool]$Pre) {
    foreach ($r in $Releases) {
        if ($r.draft) { continue }
        if ($r.prerelease -and -not $Pre) { continue }
        foreach ($a in @($r.assets)) {
            if ($a -and [regex]::IsMatch([string]$a.name, $Pattern)) {
                $digest = if ($a.digest) { [string]$a.digest } elseif ($a.updated_at) { 'updated:' + (Format-GithubDate $a.updated_at) } else { '' }
                return , @([string]$r.tag_name, [string]$a.browser_download_url, $digest)
            }
        }
    }
    $null
}

# The github lookup, for Resolve-LatestAsset: the newest suitable release with a matching
# asset, honouring allow_prereleases; a 304 means nothing changed.
function github_Resolve($it) {
    if (-not (Test-RequiredKeys $it 'github manager' 'repo')) { return 1 }
    $pat = Get-AssetPattern $it 'github'
    if (-not $pat) { return 1 }
    # the list, not /latest, to honour allow_prereleases=auto; 100 per
    # page, as repos that host several games bury older ones
    $api = "https://api.github.com/repos/$($it.repo)/releases?per_page=100"
    $r = Get-GithubReleases $it $api $it.etag
    if ($r.Rc -eq 3) {
        # 304: the list is exactly what this item saw at its last check
        $it.latest_tag = $it.current_version; $it.remote_digest = $it.asset_digest
        $it.remote_etag = $r.Etag; $it.remote_unchanged = $true
        Debug-Line 'release list unchanged since the last check (304)'
        return 0
    }
    if ($r.Rc) { return $r.Rc }
    $prerel = if ($it.allow_prereleases) { $it.allow_prereleases } else { 'auto' }
    if ($prerel -notin 'auto', 'false', 'true') {
        Say "⚠ $($script:Label): allow_prereleases must be auto, false or true (got '$prerel'), skipping"
        return 1
    }
    $all = @($r.Releases)
    $result = Select-GithubAsset $all $pat ($prerel -eq 'true')
    # older releases live on later pages; fetch them only while nothing
    # matches. The ETag stays page 1's: any new release lands there.
    $page = $api
    while (-not $result -and $script:GH.Next[$page]) {
        $page = $script:GH.Next[$page]
        Debug-Line 'no match yet, fetching the next page of releases'
        $p = Get-GithubReleases $it $page
        if ($p.Rc) { return $(if ($p.Rc -eq 3) { 1 } else { $p.Rc }) }
        $all += @($p.Releases)
        $result = Select-GithubAsset $all $pat ($prerel -eq 'true')
    }
    $it.remote_etag = $r.Etag
    # auto: a stable release on any page beats a pre-release
    if (-not $result -and $prerel -eq 'auto') { $result = Select-GithubAsset $all $pat $true }
    if ($result) {
        $it.latest_tag, $it.asset_url, $it.remote_digest = $result
        $it.asset_name = $it.asset_url.Substring($it.asset_url.LastIndexOf('/') + 1)
    }
    0
}

# The github up-to-date test, for Test-UpToDate: the tag, then the asset's digest (rolling
# releases re-upload under the same tag).
function github_UpToDate($it, [string]$Installed) {
    Debug-Line "tag $($it.latest_tag) vs installed $($it.current_version)"
    if ($it.latest_tag -ne $it.current_version) { return $false }
    # same tag, but rolling releases (latest, continuous) re-upload
    if ($it.asset_digest) {
        Debug-Line 'same tag; comparing the asset digest with the saved one'
        return $it.remote_digest -eq $it.asset_digest
    }
    if (([string]$it.remote_digest).StartsWith('sha256:')) {
        Debug-Line 'same tag, no saved digest: hashing the installed file once'
        return "sha256:$(Get-Hash sha256 $Installed)" -eq $it.remote_digest
    }
    # no sha256 to compare; adopt the upload time from now on
    return $true
}

# make's link reader (update-tools.ps1 make): the release, its asset and the pattern for it.
function github_FromLink($it) {
    $path = $script:Link.Substring($script:Link.IndexOf('github.com/') + 'github.com/'.Length)
    $owner, $project = $path.Split('/') | Select-Object -First 2
    if (-not $owner -or -not $project) { Stop-MakeError "no owner/repo in $($script:Link)" }
    $it.repo = "$owner/$($project -replace '\.git$', '')"
    $script:Label = $it.repo
    # the same URL Resolve-LatestAsset asks for, so its check comes from the cache
    $r = Get-GithubReleases $it "https://api.github.com/repos/$($it.repo)/releases?per_page=100"
    if ($r.Rc) { exit 1 }
    $script:Kind = 'github'
    Select-Asset $r.Releases ''
    $it.manager = 'github'
    $it.allow_prereleases = if ($script:Prerelease) { 'true' } else { 'false' }
    Set-AssetPattern $it $r.Releases
    $script:DefaultName = Get-CleanName ($it.repo.Split('/')[1])
}
