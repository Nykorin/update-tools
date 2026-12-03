# log.ps1: the session log (Start-Log, Write-Log) and debug lines
# (Debug-Line). Loaded by update-tools.ps1.

# The session log, one per run (Start-Log), as in the bash version: every
# permanent line goes there too.
$script:RunLog = ''
$script:LogsKept = 10

function Write-Log([string]$Text) {
    if ($script:RunLog) {
        [IO.File]::AppendAllText($script:RunLog, $Text + "`n", [Text.UTF8Encoding]::new($false))
    }
}

# Starts the session log in %LOCALAPPDATA%\update-tools (elsewhere the bash
# version's cache folder), named by the start time, with the date and the
# arguments first; only the newest LogsKept stay. Without a writable folder the
# run goes on without one.
function Start-Log([string]$Arguments) {
    $base = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA }
            elseif ($env:XDG_CACHE_HOME) { $env:XDG_CACHE_HOME }
            else { Join-Path $HOME '.cache' }
    $dir = Join-Path $base 'update-tools'
    $path = Join-Path $dir ('session-' + $script:Now.ToString('yyyy-MM-dd_HH-mm-ss') + '.log')
    try {
        [void](New-Item -ItemType Directory -Force -Path $dir -ErrorAction Stop)
        [IO.File]::WriteAllText($path, '', [Text.UTF8Encoding]::new($false))
    } catch {
        [Console]::Error.WriteLine("update-tools.ps1: can't write a session log in $(Format-Path $dir), going on without one")
        return
    }
    $script:RunLog = $path
    Write-Log ("update-tools.ps1$(if ($Arguments) { ' ' + $Arguments }), " + $script:Now.ToString('yyyy-MM-dd HH:mm:ss'))
    $logs = @(Get-ChildItem -LiteralPath $dir -File -Filter 'session-*.log' | Sort-Object Name)
    if ($logs.Count -gt $script:LogsKept) {
        $logs[0..($logs.Count - $script:LogsKept - 1)] | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force }
    }
}

# A decision-trace line, only with -Debug.
function Debug-Line([string]$Text) {
    if ($script:DebugOn) { Say "  · $($script:Label): $Text" }
}
