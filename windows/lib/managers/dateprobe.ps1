# dateprobe.ps1: the dateprobe manager (a {date} in the URL, tried from today
# back, for servers without a listing). Loaded by update-tools.ps1.

# The dateprobe lookup, for Resolve-LatestAsset: the newest date the server has a file (or
# checksum file) for.
function dateprobe_Resolve($it) {
    if (-not (Test-RequiredKeys $it 'dateprobe manager' 'url')) { return 1 }
    # no listing (Nobara's bucket): try dates from today back, stopping at
    # the installed one; each try is one HEAD request, on the checksum
    # file when the cfg names one
    $days = if ($it.probe_days -match '^\d+$') { [int]$it.probe_days } else { 90 }
    $curDate = if ($it.installed_file -match '\d{4}-\d{2}-\d{2}') { $Matches[0] } else { '' }
    for ($d = 0; $d -le $days; $d++) {
        $day = (Get-Date).AddDays(-$d).ToString('yyyy-MM-dd')
        if ($curDate -and [string]::CompareOrdinal($day, $curDate) -lt 0) { break }
        $cand = $it.url.Replace('{date}', $day)
        $probe = $cand
        if ($it.checksum) {
            $probe = $it.checksum.Replace('{iso}', $cand.Substring($cand.LastIndexOf('/') + 1))
            if ($probe -notmatch '://') { $probe = $cand.Substring(0, $cand.LastIndexOf('/') + 1) + $probe }
        }
        $r = Invoke-Http $probe -Method HEAD
        if ($r.Code -ge 200 -and $r.Code -lt 400) { $it.asset_url = $cand; break }
    }
    if (-not $it.asset_url -and $curDate) {
        # nothing newer: what's installed is the latest
        $it.latest_tag = $it.installed_file; $it.asset_name = $it.installed_file; $it.remote_unchanged = $true
        Debug-Line "no build newer than $curDate on the server"
        return 0
    }
    if (-not $it.asset_url) {
        Say "⚠ $($script:Label): no $($it.url.Substring($it.url.LastIndexOf('/') + 1)) found in the last $days days, skipping"
        return 1
    }
    $it.asset_name = $it.asset_url.Substring($it.asset_url.LastIndexOf('/') + 1)
    $it.latest_tag = $it.asset_name
    0
}
