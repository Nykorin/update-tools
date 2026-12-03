# common-manager.ps1: what every manager shares: HTTP (Invoke-Http, Save-Download),
# Resolve-LatestAsset, which hands the item to its manager's NAME_Resolve
# (managers\NAME.ps1), the up-to-date test (NAME_UpToDate where a manager has
# its own, else the version) and the asset patterns of the release managers.
# Loaded by update-tools.ps1 before the managers.

Add-Type -AssemblyName System.Net.Http

# Redirects are followed here, not by .NET, so the GitHub token only ever goes
# to api.github.com. Small requests get a hard time limit; downloads only fail
# when they stall, so a big ISO on a slow line still finishes.
function New-Client([TimeSpan]$Timeout) {
    $handler = [System.Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect = $false
    $handler.AutomaticDecompression = [System.Net.DecompressionMethods]::GZip -bor [System.Net.DecompressionMethods]::Deflate
    $client = [System.Net.Http.HttpClient]::new($handler)
    $client.Timeout = $Timeout
    $client.DefaultRequestHeaders.UserAgent.ParseAdd('update-tools')
    $client
}
$script:MetaClient = New-Client ([TimeSpan]::FromSeconds(120))
$script:DlClient = New-Client ([System.Threading.Timeout]::InfiniteTimeSpan)

# Sends one request, following up to 10 redirects. Returns @{ Code; Body;
# Headers (lower-case names); Url (where it landed) }. Code 0 means no answer
# (timeout, connection error). -Token adds the GitHub token, on api.github.com only.
function Invoke-Http {
    param([string]$Url, [string]$Method = 'GET', [hashtable]$Headers = @{}, [switch]$Token,
          [switch]$Stream)
    $current = [Uri]$Url
    # file:// (a cfg may name a local file, as with curl): read it directly
    if ($current.IsFile) {
        $local = $current.LocalPath
        if (-not (Test-Path -LiteralPath $local -PathType Leaf)) { return @{ Code = 404; Body = ''; Headers = @{}; Url = $current.AbsoluteUri; Hops = 0 } }
        $f = Get-Item -LiteralPath $local
        $body = if ($Method -eq 'HEAD' -or $Stream) { '' } else { [IO.File]::ReadAllText($local) }
        return @{ Code = 200; Body = $body; Url = $current.AbsoluteUri; Hops = 0; LocalPath = $local
                  Headers = @{ 'content-length' = [string]$f.Length; 'last-modified' = $f.LastWriteTimeUtc.ToString('r') } }
    }
    for ($hop = 0; $hop -le 10; $hop++) {
        $req = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::new($Method), $current)
        foreach ($k in $Headers.Keys) { [void]$req.Headers.TryAddWithoutValidation($k, $Headers[$k]) }
        if ($Token -and $script:GithubToken -and $current.Host -eq 'api.github.com') {
            [void]$req.Headers.TryAddWithoutValidation('Authorization', "Bearer $($script:GithubToken)")
        }
        $client = if ($Stream) { $script:DlClient } else { $script:MetaClient }
        $completion = if ($Stream) { [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead } else { [System.Net.Http.HttpCompletionOption]::ResponseContentRead }
        try {
            $resp = $client.SendAsync($req, $completion).GetAwaiter().GetResult()
        } catch {
            return @{ Code = 0; Body = ''; Headers = @{}; Url = $current.AbsoluteUri; Error = $_.Exception.Message }
        }
        $code = [int]$resp.StatusCode
        $hdr = @{}
        foreach ($h in @($resp.Headers) + @($resp.Content.Headers)) { $hdr[$h.Key.ToLower()] = ($h.Value -join ', ') }
        if ($code -in 301, 302, 303, 307, 308 -and $hdr.location) {
            $resp.Dispose()
            $current = [Uri]::new($current, $hdr.location)
            if ($code -eq 303) { $Method = 'GET' }
            continue
        }
        $result = @{ Code = $code; Headers = $hdr; Url = $current.AbsoluteUri; Hops = $hop; Response = $null; Body = '' }
        if ($Stream) {
            $result.Response = $resp
        } else {
            if ($Method -ne 'HEAD') {
                try { $result.Body = $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult() } catch { $result.Code = 0 }
            }
            $resp.Dispose()
        }
        return $result
    }
    @{ Code = 0; Body = ''; Headers = @{}; Url = $current.AbsoluteUri; Error = 'too many redirects' }
}

# Downloads $Url to $Dest. Fails on any HTTP error, so an error page is never
# installed, and when less than 60 KB arrive in a minute.
function Save-Download([string]$Url, [string]$Dest) {
    $r = Invoke-Http $Url -Stream
    if ($r.LocalPath) {
        try { Copy-Item -LiteralPath $r.LocalPath -Destination $Dest -Force; return $true }
        catch { Say "  ✗ $($script:Label): download failed ($($_.Exception.Message))"; return $false }
    }
    if ($r.Code -lt 200 -or $r.Code -ge 300) {
        if ($r.Response) { $r.Response.Dispose() }
        $why = if ($r.Code) { "HTTP $($r.Code)" } else { $r.Error }
        Say "  ✗ $($script:Label): download failed ($why)"
        return $false
    }
    $resp = $r.Response
    $total = if ($resp.Content.Headers.ContentLength) { [long]$resp.Content.Headers.ContentLength } else { 0 }
    $in = $null; $out = $null
    try {
        $in = $resp.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
        $out = [IO.File]::Create($Dest)
        $buf = New-Object byte[] 262144
        $got = 0L; $windowStart = [DateTime]::UtcNow; $windowBytes = 0L; $shown = [DateTime]::MinValue
        while ($true) {
            $task = $in.ReadAsync($buf, 0, $buf.Length)
            if (-not $task.Wait(60000)) { throw 'no data for 60 s' }
            $n = $task.Result
            if ($n -le 0) { break }
            $out.Write($buf, 0, $n)
            $got += $n; $windowBytes += $n
            $now = [DateTime]::UtcNow
            if (($now - $windowStart).TotalSeconds -ge 60) {
                if ($windowBytes -lt 61440) { throw 'slower than 1 KB/s for a minute' }
                $windowStart = $now; $windowBytes = 0
            }
            if (($now - $shown).TotalMilliseconds -ge 500) { Show-DownloadProgress $got $total; $shown = $now }
        }
        if ($total -gt 0 -and $got -ne $total) { throw "got $got of $total bytes" }
        return $true
    } catch {
        Say "  ✗ $($script:Label): download failed ($($_.Exception.Message -replace '^Exception calling .*?: ', ''))"
        return $false
    } finally {
        if ($out) { $out.Dispose() }
        if ($in) { $in.Dispose() }
        $resp.Dispose()
        Clear-DownloadProgress
    }
}

# A shell glob as an anchored regex: * and ? are wildcards, [...] stays a
# character class, and every other regex character matches literally.
function ConvertTo-GlobRegex([string]$Glob) {
    $sb = [Text.StringBuilder]::new('^')
    foreach ($ch in $Glob.ToCharArray()) {
        switch -CaseSensitive ($ch) {
            '*' { [void]$sb.Append('.*') }
            '?' { [void]$sb.Append('.') }
            { '.\^$+(){}|'.IndexOf($_) -ge 0 } { [void]$sb.Append('\' + $ch) }
            default { [void]$sb.Append($ch) }
        }
    }
    [void]$sb.Append('$')
    $sb.ToString()
}

# The anchored regex an asset's name must match: repo_regex as written, or the
# repo_filename glob converted. $null (having said why) unless exactly one of
# them is set and the regex compiles.
function Get-AssetPattern($it, [string]$Manager) {
    if ($it.repo_regex -and $it.repo_filename) {
        Say "⚠ $($script:Label): set repo_filename or repo_regex, not both, skipping"
        return $null
    }
    if ($it.repo_regex) {
        $pat = "^(?:$($it.repo_regex))`$"
        try { [void][regex]::new($pat) } catch {
            Say "⚠ $($script:Label): repo_regex '$($it.repo_regex)' isn't a valid regex, skipping"
            return $null
        }
    } elseif ($it.repo_filename) {
        $pat = ConvertTo-GlobRegex $it.repo_filename
    } else {
        Say "⚠ $($script:Label): $Manager manager needs repo_filename or repo_regex, skipping"
        return $null
    }
    Debug-Line "asset pattern: $pat"
    $pat
}

# ---------------------------------------------------------------------------
# Finds the newest version. Sets latest_tag, asset_url, asset_name, the
# remote_* values and remote_unchanged (github's 304, dateprobe with nothing
# newer). Returns 0 (ok), 1 (skip; the reason is already printed) or 2 (GitHub
# rate limit: stop the run).
# ---------------------------------------------------------------------------
function Resolve-LatestAsset($it) {
    foreach ($k in 'latest_tag', 'asset_url', 'asset_name', 'remote_length', 'remote_modified', 'remote_digest', 'remote_etag') { $it[$k] = '' }
    $it.remote_unchanged = $false

    # a manager is a NAME_Resolve function; the name check keeps a cfg value
    # from naming any other function
    $resolve = $null
    if ([string]$it.manager -match '^[a-z]+$') {
        $resolve = Get-Command "$($it.manager)_Resolve" -CommandType Function -ErrorAction SilentlyContinue
    }
    if (-not $resolve) {
        Say "⚠ $($script:Label): unknown or missing manager '$($it.manager)', skipping"
        return 1
    }
    $rc = & $resolve $it
    if ($rc) { return $rc }
    # unchanged (github's 304, dateprobe with nothing newer): no URL needed
    if ($it.remote_unchanged) { return 0 }

    if (-not $it.asset_url -or $it.asset_url -eq 'null') {
        Say "⚠ $($script:Label): could not resolve download URL, skipping"
        return 1
    }
    $dg = if ($it.remote_digest) { ", $($it.remote_digest.Substring(0, [Math]::Min(23, $it.remote_digest.Length)))…" } else { '' }
    Debug-Line "latest ($($it.manager)): $($it.latest_tag), $($it.asset_name)$dg"
    Debug-Line "download URL: $($it.asset_url)"
    if ($it.manager -eq 'static') { Debug-Line "server says $($it.remote_length) bytes, last modified $($it.remote_modified)" }
    0
}

# The version to show for a result: latest_tag, plus file name $File in
# brackets unless the tag already ends in it (a static tag ends in -NAME, a
# dirlist tag is the name).
function Get-ShownVersion($it, [string]$File) {
    $shown = [string]$it.latest_tag
    if ($File -and $shown -ne $File -and -not $shown.EndsWith("-$File")) {
        $shown = if ($shown) { "$shown ($File)" } else { $File }
    }
    $shown
}

# True if the item is already up to date. $Installed = the installed file,
# hashed once for github cfgs saved before asset_digest, and for ISOs without
# an iso_hash for the checksum's algorithm.
function Test-UpToDate($it, [string]$Installed) {
    if ($it.remote_unchanged) { return $true }
    # ISOs compare checksums whatever the manager
    if ($script:Type -eq 'iso') {
        if (-not ([string]$it.iso_hash).StartsWith("$($it.algo):")) {
            Status "🔍 hashing $(Split-Path -Leaf $Installed)"
            $it.iso_hash = "$($it.algo):$(Get-Hash $it.algo $Installed)"
        }
        Debug-Line "installed $($it.iso_hash.Substring(0, [Math]::Min(23, $it.iso_hash.Length)))… vs expected $($it.algo) $($it.want.Substring(0, 16))…"
        return $it.iso_hash -eq "$($it.algo):$($it.want)"
    }
    $upToDate = $null
    if ([string]$it.manager -match '^[a-z]+$') {
        $upToDate = Get-Command "$($it.manager)_UpToDate" -CommandType Function -ErrorAction SilentlyContinue
    }
    if ($upToDate) { return & $upToDate $it $Installed }
    Debug-Line "version $($it.latest_tag) vs installed $($it.current_version)"
    return $it.latest_tag -eq $it.current_version
}
