<#
update-tools.ps1: checks and updates Archipelago worlds and the ISOs on a
Ventoy drive, on Windows. The PowerShell port of the bash update-tools: the
same cfg files and keys, the same managers and rules. update-tools.ps1 make
writes a new item's cfg (lib\make.ps1). Run without arguments for the help.
Works in Windows PowerShell 5.1 and PowerShell 7.
#>
# Unnamed arguments fill the parameters in this order: the command (make, or a
# help topic after -h), then make's LINK and NAME. No [Parameter()]
# attributes, which would make it an advanced script and claim -Debug for
# PowerShell's own use.
param(
    [string]$Command,
    [string]$Link,
    [string]$Name,
    [Alias('m')][string]$Mode,
    [Alias('c')][switch]$Check,
    [Alias('f')][switch]$Force,
    [Alias('r')][string]$Root,
    [Alias('u')][string]$Url,
    [Alias('l')][switch]$Latest,
    [Alias('p')][switch]$Prerelease,
    [Alias('d')][switch]$Debug,
    [Alias('h')][switch]$Help
)
Set-StrictMode -Version 1
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)

# The libraries; the managers' common part before the managers, and the mode
# modules (hooks named TYPE_HOOK) from lib\modules.
foreach ($lib in 'output', 'log', 'cfg', 'help', 'files',
                 'managers\common-manager', 'managers\github', 'managers\gitlab', 'managers\static',
                 'managers\dirlist', 'managers\dateprobe', 'modules\apworlds', 'modules\isos',
                 'modes', 'items', 'make', 'menu') {
    . (Join-Path (Join-Path $PSScriptRoot 'lib') "$lib.ps1")
}

# The arguments as given, for the log's first line (make's LINK and NAME
# included).
function Get-GivenArguments($Bound) {
    @(foreach ($k in $Bound.Keys) {
        if ($k -eq 'Command') { continue }
        $v = $Bound[$k]
        if ($k -in 'Link', 'Name') { $v }
        elseif ($v -is [switch]) { "-$k" }
        else { "-$k $v" }
    }) -join ' '
}

if ($Help) {
    if ($Command) { Show-Topic $Command } else { Show-Usage }
    exit 0
}
if ($Command -eq 'make') {
    foreach ($k in 'Check', 'Force') {
        if ($PSBoundParameters.ContainsKey($k)) {
            Write-Err "update-tools.ps1 make: -$k is for updates, not make"
            Show-MakeUsage -ToError
            exit 2
        }
    }
    Invoke-Make $Link $Name $Mode $Url ([bool]$Latest) ([bool]$Prerelease) $Root ([bool]$Debug) (Get-GivenArguments $PSBoundParameters)
    exit 0
}
if ($Command) {
    Write-Err "update-tools.ps1: unknown command '$Command' (make, or -h TOPIC)"
    Show-Usage -ToError
    exit 2
}
if ($Url -or $Latest -or $Prerelease) {
    Write-Err 'update-tools.ps1: -Url, -Latest and -Prerelease are for make (update-tools.ps1 make -h)'
    Show-Usage -ToError
    exit 2
}
# without -m: the menu on a console with fzf; otherwise -m is needed, and with
# no arguments at all the help is shown
$menu = $false
$modes = @()
if (-not $Mode) {
    if ($Root) {
        Write-Err 'update-tools.ps1: -Root needs -m apw or iso (each mode has its own folder)'
        exit 2
    }
    if (-not (Test-MenuAvailable)) {
        if (-not ($Check -or $Force -or $Debug)) { Show-Usage; exit 0 }
        Write-Err 'update-tools.ps1: -Mode is required (or install fzf for the menu)'
        Show-Usage -ToError
        exit 2
    }
    $menu = $true
} else {
    $modes = switch ($Mode) {
        { $_ -in 'apw', 'apworlds' } { @('apw') }
        { $_ -in 'iso', 'isos' } { @('iso') }
        'all' { @('apw', 'iso') }
        default { Write-Err "update-tools.ps1: unknown mode '$Mode' (apw, iso or all)"; Show-Usage -ToError; exit 2 }
    }
}
if ($Mode -eq 'all' -and $Root) {
    Write-Err 'update-tools.ps1: -Root can''t be used with -m all (each mode has its own folder)'
    exit 2
}

[void](Get-Settings)   # the skip applies with -Root too
$script:CheckOnly = [bool]$Check
$script:ForceAll = [bool]$Force
$script:DebugOn = [bool]$Debug -or ($env:DEBUG -and $env:DEBUG -ne '0')
# one time for the whole run: what last_checked saves, and what it's compared with
$script:Now = Get-Date
$script:CheckedAt = $script:Now.ToString("yyyy-MM-dd'T'HH:mm")
# the arguments as given, for the log's first line
Start-Log (Get-GivenArguments $PSBoundParameters)

if ($menu) { $ok = Invoke-Menu } else { $ok = Invoke-Modes $modes $Root ($Mode -eq 'all') }
if ($ok) { exit 0 }
exit 1
