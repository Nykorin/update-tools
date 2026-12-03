# gitlab.ps1: the gitlab manager (gitlab.com releases) and its requests. Loaded
# by update-tools.ps1.

$script:GitlabRateLimited = $false

# The release list of GitLab project $Project (group/name). $null skips the
# item. A 429 skips GitLab items only; other managers still work.
function Get-GitlabReleases([string]$Project) {
    if ($script:GitlabRateLimited) {
        Say "⚠ $($script:Label): GitLab rate limit reached earlier this run, skipping"
        return $null
    }
    $r = Invoke-Http ("https://gitlab.com/api/v4/projects/" + [Uri]::EscapeDataString($Project) + "/releases")
    Debug-Line "GitLab $Project → HTTP $($r.Code)"
    switch ($r.Code) {
        200 { try { $parsed = ConvertFrom-Json $r.Body; return , @($parsed) } catch { Say "⚠ $($script:Label): GitLab sent something that isn't JSON, skipping"; return $null } }
        429 { $script:GitlabRateLimited = $true; Say "✗ $($script:Label): GitLab rate limit reached, skipping" }
        404 { Say "⚠ $($script:Label): GitLab project $Project not found (HTTP 404), skipping" }
        0 { Say "⚠ $($script:Label): no response from GitLab, skipping" }
        default { Say "⚠ $($script:Label): GitLab request failed (HTTP $($r.Code)), skipping" }
    }
    $null
}

function Select-GitlabAsset($Releases, [string]$Pattern) {
    foreach ($r in $Releases) {
        foreach ($l in @($r.assets.links)) {
            if ($l -and [regex]::IsMatch([string]$l.name, $Pattern)) {
                $u = if ($l.direct_asset_url) { [string]$l.direct_asset_url } else { [string]$l.url }
                return , @([string]$r.tag_name, $u, [string]$l.name)
            }
        }
    }
    $null
}

# The gitlab lookup, for Resolve-LatestAsset: the newest release with a matching link.
function gitlab_Resolve($it) {
    if (-not (Test-RequiredKeys $it 'gitlab manager' 'repo_url')) { return 1 }
    $pat = Get-AssetPattern $it 'gitlab'
    if (-not $pat) { return 1 }
    # accept the project's web address however it was copied
    $project = $it.repo_url -replace '^.*?://gitlab\.com/', '' -replace '/$', '' -replace '\.git$', ''
    $releases = Get-GitlabReleases $project
    if ($null -eq $releases) { return 1 }
    $result = Select-GitlabAsset $releases $pat
    if ($result) {
        # the link's own name: URLs often end in /download or carry ?job=…
        $it.latest_tag, $it.asset_url, $it.asset_name = $result
        $it.asset_name = $it.asset_name.Replace('/', '_')
    }
    0
}

# make's link reader (update-tools.ps1 make): the release, its asset and the pattern for it.
function gitlab_FromLink($it) {
    $project = $script:Link.Substring($script:Link.IndexOf('gitlab.com/') + 'gitlab.com/'.Length)
    $project = ($project -replace '/-/.*$', '').TrimEnd('/') -replace '\.git$', ''
    $script:Label = $project
    $releases = Get-GitlabReleases $project
    if ($null -eq $releases) { exit 1 }
    $script:Kind = 'gitlab'
    # an asset's link ends in /download, so find its name in the list
    $wanted = ''
    foreach ($rel in $releases) {
        foreach ($l in @($rel.assets.links)) {
            if ($l -and ($l.url -eq $script:Link -or $l.direct_asset_url -eq $script:Link)) { $wanted = [string]$l.name; break }
        }
        if ($wanted) { break }
    }
    Select-Asset $releases $wanted
    $it.manager = 'gitlab'; $it.repo_url = "https://gitlab.com/$project"
    Set-AssetPattern $it $releases
    $script:DefaultName = Get-CleanName ($project.Substring($project.LastIndexOf('/') + 1))
}
