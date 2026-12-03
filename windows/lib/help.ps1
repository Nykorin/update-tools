# help.ps1: the help: the overview (Show-Usage) and the topics (-h TOPIC).
# Loaded by update-tools.ps1.

# The help, as in the bash version: -h prints the overview (Show-Usage), -h
# TOPIC one part of it (Show-Topic). A usage error prints the overview to the
# error stream.
$script:HelpTopics = @('modes', 'menu', 'settings', 'make', 'all')

function Show-Text([string]$Text, [switch]$ToError) {
    if ($ToError) { Write-Err $Text } else { Say $Text }
}

function Show-Usage([switch]$ToError) {
    Show-Text -ToError:$ToError @"
Usage: update-tools.ps1 [-m MODE] [OPTIONS]
       update-tools.ps1 make -m MODE [OPTIONS] LINK [NAME]
Check and update Archipelago worlds and ISOs. Without -m, on a console with
fzf, a menu picks what to update.

Options:
  -m, -Mode MODE    apw, iso or all, without the menu (-h modes)
  -c, -Check        only look for updates: download and change nothing
  -f, -Force        check every item, even ones checked within skip_hours
  -r, -Root DIR     use DIR instead of the mode's folder (not with -m all)
  -d, -Debug        explain each decision and time each item
  -h, -Help [TOPIC] show this help, or one topic

Topics (-h TOPIC):
  modes             what each mode updates, and from where
  menu              the menu, without -m
  settings          the settings file, and what it sets now
  make              writing a new item's cfg (update-tools.ps1 make -h)
  all               every topic
"@
}

# The folders and the skip from the settings file, for modes and settings.
function Get-HelpSettings {
    $settings = Get-Settings
    $h = $script:SkipSeconds / 3600
    @{
        Apw  = if ($settings.apw_dir) { Format-Path $settings.apw_dir } else { '' }
        Iso  = if ($settings.iso_dir) { Format-Path $settings.iso_dir } else { '' }
        Skip = if ($script:SkipSeconds) { "on, skip_hours=${h}: items checked in the last $h h are skipped" } else { 'off: every item is checked on every run' }
    }
}

function Show-Modes {
    $v = Get-HelpSettings
    $apw = if ($v.Apw) { $v.Apw } else { 'no folder set (-h settings)' }
    $iso = if ($v.Iso) { $v.Iso } else { 'no folder set (-h settings)' }
    Show-Text @"
Modes:
  apw, apworlds     the Archipelago custom worlds: $apw
  iso, isos         the ISOs on a Ventoy drive: $iso
                    (each cfg's "folder" names the ISO's folder, and every
                    download is checksum-verified before it replaces anything)
  all               both in turn, skipping any that can't run

Each item has a cfg (NAME.json) in its folder's .update-tools\db; one whose
item isn't there yet is installed.
"@
}

function Show-MenuHelp {
    Show-Text @"
Menu:
Without -m, on a console with fzf (winget install fzf), a menu picks what to
update:
  1. the kinds (Tab marks several, Enter takes them, Esc quits)
  2. for each kind, "check all" (the first line), or single marked items,
     which are updated directly; Esc goes back
  3. after the check, which downloads nothing, the updates found are listed,
     all marked: Enter downloads what's still marked, Esc nothing
With -c the run ends after the check. The check's output is in the session
log, whose path the list shows. Without fzf, -m is needed.
"@
}

function Show-SettingsHelp {
    $v = Get-HelpSettings
    $apw = if ($v.Apw) { $v.Apw } else { '(not set)' }
    $iso = if ($v.Iso) { $v.Iso } else { '(not set)' }
    Show-Text @"
Settings ($(Format-Path $script:SettingsFile)):
  apw_dir=          $apw
  iso_dir=          $iso
  skip_checked=     $($v.Skip)

One key=value per line. skip_checked=off checks every item on every run;
skip_hours (default 24; 168 is weekly) sets how long a check counts. -f
ignores both for one run.
"@
}

# -h TOPIC: one part of the help; every part for "all".
function Show-Topic([string]$Topic) {
    switch ($Topic) {
        'modes'    { Show-Modes }
        'menu'     { Show-MenuHelp }
        'settings' { Show-SettingsHelp }
        'make'     { Show-MakeUsage }
        'all'      { Show-Usage; foreach ($t in 'modes', 'menu', 'settings', 'make') { Say ''; Show-Topic $t } }
        default {
            Write-Err "update-tools.ps1: no help topic '$Topic' ($($script:HelpTopics -join ', '))"
            exit 2
        }
    }
}
