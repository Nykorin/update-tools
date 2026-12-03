# Changelog

All notable changes to the update-tools scripts. Dates are local time.

Contributors: user (design & direction), Claude (original scripts), Grok (modularization & later refactoring)

Each bullet starts with the file it touches. "both updaters" means `update-appimages.sh` and `update-apworlds.sh`.

## [2026-12-03]

### Added
- **CONTRIBUTING.md:** How to contribute: issues and one change per PR, running and writing tests (and never against real folders), the code style, the output API, the safety rules a change must keep (`-c` writes nothing, atomic installs, curl timeouts and `-f`, the token only to api.github.com, verified ISOs), cfg keys, the changelog format, the wiki, and the Windows port *(Claude, directed by user)*
- **tests/:** A test suite, `tests/run-tests` (85 tests, about 20 s): the command line and help, folders, plain and terminal output, the session log and the skip; AppImage installs and updates, `-c`, `install_name`, desktop entries and icons, archives and `remove`; worlds (bundles, zip checks, renamed files, a shared repo); ISOs (checksums, mismatches, the `folder` key, renamed files); every manager; `make` (static, GitHub, Forgejo, ISO, `-o`, the guided version); and the menu. Each test has its own sandbox (HOME, settings and folders), so real files are never touched, and `ut` refuses to run outside one. Nothing goes to the internet: a stand-in `curl` (`tests/bin/curl`) answers GitHub and GitLab from fixtures, and a local web server stands in for the rest. Prompts, colours and fzf run on a pseudo-terminal (`tests/pty.py`). Tests run in parallel (`-j`), can be picked by name, and skip what needs a missing fzf or shellcheck. Checked by planting 16 bugs, one at a time: each made a test fail *(Claude, directed by user)*
- **lib/managers.sh, lib/net.sh:** A `forgejo` manager for projects on Forgejo or Gitea servers (Codeberg, or self-hosted like ES-DE's `git.es-de.org`, since ES-DE left gitlab.com): `repo_url` is the project's address, with `repo_filename` or `repo_regex`, and `allow_prereleases` as for `github`. The release list (50 newest, fetched once per project per run) has GitHub's format, so the same asset choice applies; the tag decides whether it's up to date. github's `allow_prereleases` check moves into `prerelease_flag`, shared by both *(Claude, directed by user)*
- **lib/make.sh:** `update-tools make -o`/`--overwrite` replaces an existing cfg, for an item whose source moved. The new cfg comes from the link; it keeps the old one's `install_name`, `icon_name`, `apworld_filename`, `checksum_save`, an ISO's `folder` and its `checksum` while that still lists the new file, and the state's `installed_file`, `current_version`, `iso_hash` and `checksum_file`, so the installed release isn't downloaded again. The old manager's ETag, digest, size and date, and `last_checked`, are dropped. The old cfg is printed (and so kept in the session log), and the new one is written through a temp file. The guided version asks `Replace it? [y/N]` for a name that's taken. Not in the Windows port *(Claude, directed by user)*
- **lib/make.sh:** `make` recognizes a Forgejo or Gitea project, or a release file's link under one, by asking the host's API about OWNER/REPO, and writes a `forgejo` cfg; other links stay static downloads *(Claude, directed by user)*

### Changed
- **lib/main.sh, lib/modes.sh, lib/items.sh, lib/log.sh, lib/progress.sh:** `main.sh` keeps only the command (`update_tools`). The modes (`item_settings`, `mode_dir`, `load_module`, `run_mode`, `run_modes`) move to `modes.sh`; a mode's items (`run_items`, `process_item` with the hooks' defaults, `report_up_to_date`, the summary) to `items.sh`; the session log's `start_log` and `run_log` to `log.sh` *(Claude, directed by user)*
- **lib/cli.sh, lib/help.sh:** The help (`usage`, the topics, `paint_text`) moves to `help.sh`; `cli.sh` keeps the flags and `ask_yes` *(Claude, directed by user)*
- **lib/make.sh, lib/make-tui.sh, lib/managers/github.sh, lib/managers/gitlab.sh, lib/managers/forgejo.sh, lib/managers/static.sh:** The guided make (`make_tui_*`) moves to `make-tui.sh`. make's link readers move into their managers as `github_from_link`, `gitlab_from_link`, `forgejo_from_link` and `static_from_link` (were `from_github` and so on), and `is_forgejo` is `forgejo_is_project` *(Claude, directed by user)*
- **lib/modules/, lib/appimages.sh, lib/apworlds.sh, lib/isos.sh, lib/load.sh:** The mode modules move to `lib/modules/`, and the AppImages module is three files: `appimages.sh` (prepare_dir and the hooks), `appimages-desktop.sh` (desktop entries, icons, the desktop database) and `appimages-remove.sh` (`update-tools remove`). No change in behaviour: every function is the same as before (moved, or renamed as above), and check runs, installs, removals, the prompts and the menu print the same as before *(Claude, directed by user)*
- **lib/managers/common-manager.sh, lib/managers/gitlab.sh, lib/managers/forgejo.sh, lib/managers/dirlist.sh:** `http_get` does the GET with its status code that gitlab, forgejo and dirlist each wrote out *(Claude, directed by user)*
- **lib/managers/github.sh, lib/managers/forgejo.sh:** `pick_release_asset` holds the stable-first, pre-release-on-`auto` choice both managers repeated *(Claude, directed by user)*
- **lib/appimages.sh:** `icon_tests` builds the icon file tests (four extensions, any case) that `icon_exists`, `remove_icons` and `remove_items` each wrote out *(Claude, directed by user)*
- **lib/cli.sh, lib/appimages.sh, lib/make.sh:** `ask_yes` asks the `[y/N]` and `[Y/n]` questions (remove's, and make's replace and write) *(Claude, directed by user)*
- **lib/main.sh, lib/make.sh, lib/menu.sh:** `mode_dir` finds a mode's folder (`-r`, else the settings file's) and whether it's set and there, for `run_mode`, `make`, the menu and guided make, each with its own messages; `mode_dir_reason` gives the menu's and guided make's "not available" line. Those two now show a folder from the settings file without a trailing `/`, as `run_mode` already did *(Claude, directed by user)*
- **lib/make.sh:** `make` starts with `start_run`, like the modes, instead of its own copy of it; uses `tilde` for paths in its messages; and no longer checks for jq twice *(Claude, directed by user)*
- **lib/managers/, lib/managers.sh, lib/net.sh, lib/load.sh:** Each manager has its own file in `lib/managers/` (`github.sh`, `gitlab.sh`, `forgejo.sh`, `static.sh`, `dirlist.sh`, `dateprobe.sh`, `jsonfeed.sh`) with its lookup as `NAME_resolve`, its own requests and helpers (the GitHub, GitLab and Forgejo requests, the token and the rate tracking leave `net.sh`, which keeps the curl timeouts), and `NAME_up_to_date` for github and static. `common-manager.sh` holds what they share: `resolve_latest_asset`, which now calls the cfg's manager by name, `is_up_to_date`, `shown_version` and the asset patterns. `managers.sh` is gone. No change in behaviour: check runs with the old and new code on copies of every AppImage and ISO cfg and 20 worlds, plus a forgejo, a jsonfeed and a GitHub 304, print the same lines *(Claude, directed by user)*
- **windows/lib/managers/, windows/lib/managers.ps1, windows/lib/net.ps1, windows/lib/make.ps1:** As in the bash version, each manager has its own file in `windows\lib\managers\` (`github`, `gitlab`, `static`, `dirlist`, `dateprobe`), with its requests, its lookup as `NAME_Resolve`, `NAME_UpToDate` for github and static, and make's link reader as `NAME_FromLink` (was `From-Github` and so on). `common-manager.ps1` holds what they share: HTTP (`Invoke-Http`, `Save-Download`, from `net.ps1`), `Resolve-LatestAsset` and `Test-UpToDate`, which now call the cfg's manager by name, and the asset patterns. `managers.ps1` and `net.ps1` are gone *(Claude, directed by user)*
- **windows/lib/main.ps1, windows/lib/modes.ps1, windows/lib/items.ps1, windows/lib/menu.ps1:** `main.ps1` splits into `modes.ps1` (the mode settings, `Invoke-Mode`, `Invoke-Modes`) and `items.ps1` (`Invoke-UpdateItem`, the summary). `Get-ModeDir` finds a mode's folder for `Invoke-Mode`, make and the menu (replacing the menu's `Get-MenuDir`), each with its own messages *(Claude, directed by user)*
- **windows/lib/log.ps1, windows/lib/output.ps1, windows/lib/help.ps1, windows/update-tools.ps1:** The session log (`Start-Log`, `Write-Log`) and `Debug-Line` move to `log.ps1`; the help moves from `update-tools.ps1` to `help.ps1` *(Claude, directed by user)*
- **windows/lib/modules/:** `apworlds.ps1` and `isos.ps1` move to `windows\lib\modules\`. No change in behaviour: every other function is the same, and 26 scenarios (help, folder errors, world and ISO installs and checks, every manager including real GitHub, GitLab, dirlist and dateprobe lookups, and make) print the same with the old and new code, as does the menu's first screen *(Claude, directed by user)*

### Removed
- **lib/net.sh, lib/managers/common-manager.sh, lib/load.sh:** `net.sh`, which held only the curl timeouts after the managers' split; `CURL_META` and `CURL_DL` are now in `common-manager.sh`, unchanged *(Claude, directed by user)*

### Fixed
- **tests/test-cli.sh:** `test_help` checked `-h make` for "update-tools make", which the overview prints too, so it passed even when `-h make` showed the overview; it now checks for text only make's help has *(Claude)*
- **tests/test-isos.sh:** `test_iso_needs_a_checksum` checks the exact `⚠ NAME: an ISO cfg needs checksum, skipping`, not any line with "checksum" in it *(Claude)*
- **tests/test-managers.sh:** A comment in `test_github_prereleases` spoke of a draft that isn't there *(Claude)*
- **tests/bin/curl, tests/test-managers.sh:** The curl stub read stdin for every GitHub or GitLab request, to swallow the token; without a token that was the test's own terminal, so a pty test with a GitHub cfg would hang until its 30 s timeout. It reads stdin only when the token is passed there (`-H @-`); `test_github_on_a_terminal` covers it *(Claude)*

## [2026-11-24]

### Added
- **lib/make.sh:** `update-tools make` without a link, on a terminal with fzf, asks for each part: the kind (unless `-m` gives it), the link, and for GitHub stable or pre-releases; then where the flag form guesses or stops, it asks instead: which file when a release has several, the cfg's name (pre-filled, asked again while taken), and for ISOs the checksum file when none of the usual names is found (each answer is tried) and the folder (one already on the drive, or a new one). It shows the cfg and asks before writing it; Esc or an empty answer writes nothing. With a link, or without a terminal or fzf, `make` works as before. Not yet in the Windows port *(Claude, directed by user)*
- **lib/appimages.sh, lib/cli.sh, lib/main.sh, README.md:** `update-tools -u` without a name (nothing after it, or another option) opens a list of the installed AppImages in fzf, with each one's file and size; Tab marks several, Enter uninstalls them, Esc quits. It needs a terminal and fzf; without them it says so and exits 1 *(Claude, directed by user)*
- **lib/appimages.sh, lib/cli.sh, lib/main.sh, README.md:** `update-tools -u NAME` (`--uninstall`, repeatable, implies `-m app`) uninstalls an AppImage by its cfg name: the AppImage, its desktop entry, its icon in `.update-tools/icons/` (kept when another desktop entry names the same icon), `db/NAME.desktop`, and the cfg, removed last so an interrupted uninstall can be run again. On a terminal it lists the files and asks first; `-c` only lists them. A name without a cfg is reported and the run exits 1 *(Claude, directed by user)*
- **lib/appimages.sh, lib/main.sh, lib/run.sh, README.md:** After a run that wrote or removed a desktop entry, `update-desktop-database ~/.local/share/applications` refreshes the desktop database once, through a new `mode_finish` hook (also called from the EXIT trap after a Ctrl+C). Without the command (desktop-file-utils) the run warns and goes on *(Claude, directed by user)*
- **windows/lib/menu.ps1, windows/lib/main.ps1, windows/update-tools.ps1, windows/README.md:** The bash version's menu, ported: without `-m`, on a console with fzf (`winget install fzf`), `update-tools.ps1` picks the kinds, then for each either checks all its items (and offers the updates found for download, all marked) or updates single marked items; Esc goes back, `-c` ends after the check, and the session log records the choice. Without fzf it behaves as before (`-m` needed). The mode loop is now `Invoke-Modes`, shared by both. `-h menu` describes it. Tested on Linux (PowerShell 7, fzf 0.75) against the bash menu with the same keys: check all and download, single items, `-c`, Esc back and quit, Esc on the download list, and worlds and ISOs together gave identical session logs; untested on Windows *(Claude, directed by user)*

### Changed
- **README.md:** Down to the introduction, the AI notice, a quick start (requirements, install, the folders, a first item and run) and links to the wiki, which now holds the rest: Installation (with the settings and the GitHub token), Usage, Adding items, Cfg reference, Removing AppImages, Safety, Windows and Development (222 lines, now 62) *(Claude, directed by user)*
- **README.md, .github/ISSUE_TEMPLATE/bug_report.yml, .github/ISSUE_TEMPLATE/feature_request.yml:** The README links the port on the `windows` branch, and the issue forms name the branch *(Claude, directed by user)*
- **lib/cli.sh, lib/main.sh, lib/appimages.sh, README.md:** Removing AppImages is a command like `make`, `update-tools remove [NAME...]`, instead of the `-u`/`--uninstall` option: the names follow it (several at once), and without one it opens the list of installed AppImages. `-c`, `-r` and `-d` work before or after `remove`, and `update-tools remove -h` (also `-h remove`, the help topic that was `uninstall`) shows its help. What it removes and its messages are unchanged. A word that isn't a command and isn't after `remove` is now `unknown argument` *(Claude, directed by user)*
- **lib/cli.sh, README.md:** `-h` prints a short overview (26 lines, was 46): the usage lines, every option on a line or two, and a list of topics. `-h TOPIC` (or `--help=TOPIC`) prints one part: `modes` (each mode and its folder), `menu`, `settings` (the settings file and its values), `uninstall`, `make` (as `update-tools make -h`), or `all`. A wrong topic names the valid ones (exit 2). A mistyped option prints the overview *(Claude, directed by user)*
- **update-tools, lib/make.sh, lib/main.sh, lib/load.sh, lib/cli.sh, README.md:** `make-update-cfg` is now `update-tools make`: the same options, checks, messages and cfgs (compared on GitHub, GitLab, static and ISO links, and an existing cfg). `-m`, `-r` and `-d` may also come before `make` (`update-tools -m apw make LINK`). Inside `make`, `-u` is still the link. `update-tools -h` names it, and `update-tools make -h` shows its options. It writes a session log like any other run *(Claude, directed by user)*
- **.github/ISSUE_TEMPLATE/bug_report.yml, .github/ISSUE_TEMPLATE/feature_request.yml:** The part is called "Writing a cfg (update-tools make)" *(Claude, directed by user)*
- **lib/appimages.sh:** `-u` with several AppImages lists all their files and asks once (`Uninstall 2 AppImages (bar, baz)? [y/N]`) instead of once per app *(Claude, directed by user)*
- **windows/update-tools.ps1, windows/lib/make.ps1, windows/lib/output.ps1, windows/README.md:** As in the bash version, `make-update-cfg.ps1` is now `update-tools.ps1 make`, with the same options; `-m` may come before or after `make`. Its output, exit codes and cfgs are the same as before (compared on GitHub, GitLab, static and ISO links, an existing cfg, and usage errors). A `make` run writes a session log; `make -h` and usage errors don't. `-Check` and `-Force` are refused with `make`, and its own options (`-Url`, `-Latest`, `-Prerelease`) without it *(Claude, directed by user)*
- **windows/update-tools.ps1, windows/README.md:** As in the bash version, `-h` prints a short overview (17 lines, was 24) with a list of topics, and `-h TOPIC` one part: `modes`, `settings`, `make` or `all`; a wrong topic names the valid ones (exit 2). A word that isn't `make` is an unknown command *(Claude, directed by user)*

### Removed
- **windows/:** The PowerShell port moves to its own branch, `windows`, where it's kept and updated; `main` is the Linux version *(Claude, directed by user)*
- **lib/cli.sh:** The `-u`/`--uninstall` option (added the same day); `update-tools remove` replaces it. `update-tools make -u LINK` is unchanged *(Claude, directed by user)*
- **make-update-cfg:** The separate command; `update-tools make` replaces it. The Windows port keeps `make-update-cfg.ps1` *(Claude, directed by user)*
- **windows/make-update-cfg.ps1:** Replaced by `update-tools.ps1 make` *(Claude, directed by user)*

### Fixed
- **lib/make.sh:** `make` for an ISO wrote every checksum file name it tried and didn't find into the session log (`could not fetch checksum file …`, up to 17 lines); those lookups are expected to miss and are no longer logged *(Claude)*
- **lib/make.sh, lib/main.sh:** `update-tools make -h` and a `make` usage error wrote a session log; like `update-tools -h`, they leave none now *(Claude)*

## [2026-11-11]

### Added
- **.github/ISSUE_TEMPLATE/feature_request.yml:** A feature request form: the part, what it should do, why (with an example item), and what's done now instead; new requests get the `enhancement` label *(Claude, directed by user)*
- **.github/ISSUE_TEMPLATE/config.yml:** Blank issues are turned off, so every issue starts from the bug report or feature request form *(Claude, directed by user)*
- **.github/ISSUE_TEMPLATE/bug_report.yml:** A bug report form for the repo's issues: the part affected (each mode, the menu, make-update-cfg, the Windows port), what happened and what was expected, the command, the commit (the project has no release numbers), the system and bash or PowerShell version, the item's cfg, and the session log or `-d` output, with a reminder to remove tokens and private paths. New reports get the `bug` label *(Claude, directed by user)*
- **all modes, lib/main.sh, lib/progress.sh, lib/menu.sh, windows/lib/output.ps1, windows/update-tools.ps1, README.md, windows/README.md:** Every run writes a session log, `~/.cache/update-tools/session-DATE_TIME.log` (or under `$XDG_CACHE_HOME`; on Windows in `%LOCALAPPDATA%\update-tools\`): the arguments and the date, then every permanent line in plain text (results, warnings, `▶` headings, summaries, the GitHub rate-limit line, a mode's error), and with the menu what was chosen for download. The newest 10 are kept. `-h` and a mistyped option leave none; a folder that can't be written gives one warning and the run goes on. Both versions write the same lines *(Claude, directed by user)*
- **update-tools, lib/menu.sh, lib/main.sh, lib/load.sh, README.md:** Without `-m`, on a terminal with `fzf`, `update-tools` opens a menu. Step 1 picks the kinds (those whose folder is missing or not set are named above the list, with the reason). Step 2, for each kind, either checks all its items (the first line, the default) or runs single marked items directly. After the check, which downloads and writes nothing, a list of the updates found, all marked: Enter downloads what's still marked, Esc nothing; with `-c` the run ends after the check. Esc in step 2 goes back to step 1. Each pass runs under its own heading (`▶ ISOs: checking for updates`, `▶ ISOs: updating`) with the usual summary. `run_mode` takes the menu's choice of items (`MODE_ITEMS`), and a check writes each update it finds to the menu's list (`AVAILABLE_FILE`) *(Claude, directed by user)*

### Changed
- **README.md:** The make-update-cfg section says that dirlist, dateprobe and jsonfeed cfgs are written by hand, and what happens when no pattern tells the chosen file apart *(Claude, directed by user)*
- **lib/menu.sh:** The menu's check goes to the session log instead of `check.log`, and the download list names that log *(Claude, directed by user)*
- **all modes, lib/main.sh, windows/lib/main.ps1:** After a GitHub rate limit, the item that hit it counts as not checked, with the ones after it, instead of under "skipped or failed"; the summary line says why: `⚠ 6 not checked (GitHub rate limit)` (was `⚠ 1 skipped or failed: aa_gh` and `⚠ 5 not checked`) *(Claude, directed by user)*
- **README.md, windows/README.md:** The README's introduction describes the one command with its menu and `-m` (it still described one command per kind); the Windows README says the menu isn't ported, so `-m` is always needed there *(Claude, directed by user)*
- **lib/menu.sh, lib/main.sh, lib/progress.sh, README.md:** After the menu's check, the screen is cleared and the download list opens with each kind's summary in its header (`Archipelago worlds: ✓ 2 up to date · ⬆ 2 updates available: beta, delta`; a kind that couldn't run says `⚠ couldn't run`) and the path of the check's log, `~/.cache/update-tools/check.log` (or under `$XDG_CACHE_HOME`, overwritten by the next check). The log holds the check's permanent lines in plain text: results, warnings, summaries, headings and a mode's error. After the downloads, only the download pass is on screen; with nothing to download, or Esc on the list, the summary is printed (`nothing downloaded` or `✓ nothing to update`). With `-c` nothing is cleared *(Claude, directed by user)*
- **update-tools, lib/cli.sh, lib/main.sh, make-update-cfg, README.md:** `-m MODE` picks what to update again (`app`, `apw`, `iso`, or `all` for all three without the menu); without a terminal, or without `fzf`, `update-tools` runs all three as before. `-r DIR` works only with `-m app`, `apw` or `iso`. One help text again, with the menu, the modes and `-m`. `make-update-cfg`'s closing hint names `update-tools -m apw -c` *(Claude, directed by user)*

### Removed
- **update-appimages, update-apworlds, update-isos:** The three per-kind commands (2026-11-06); `update-tools -m app`, `-m apw` and `-m iso` replace them *(Claude, directed by user)*

### Fixed
- **make-update-cfg, windows/make-update-cfg.ps1:** When neither the version glob nor the version regex matched only the chosen asset in its release (`tool-1.0-linux.AppImage` next to `tool-1.0b-linux.AppImage`), the ambiguous glob was written anyway, and its check before writing passed whenever today's first match happened to be the chosen file; a later release could then resolve to the other one, since the updater takes the first match. It now writes nothing, lists the other matching assets, and says to write the cfg by hand with a `repo_regex` *(Claude, directed by user)*

## [2026-11-08]

### Added
- **all modes, lib/main.sh, windows/lib/main.ps1, README.md:** Each mode ends with a summary, so a failure in a long run (128 worlds) can't hide in the scrollback: `✓ 1 updated, 1 installed, 130 up to date, 5 checked recently`, then by name `⬆ 2 updates available: beta, newone` (with `-c`), `⚠ 3 skipped or failed: badjson, broken, nomanager`, and after a GitHub rate-limit stop `⚠ 8 not checked`. `process_item` records how an item ended (`ITEM_OUTCOME`; PowerShell: `$script:Outcome`); an item that ends without one has already said why it was skipped or failed. Lines with nothing to report are left out. *(Claude, directed by user)*

### Changed
- **windows/lib/main.ps1:** The per-item function is `Invoke-UpdateItem` (was `Invoke-Item`, which hid PowerShell's own `Invoke-Item` cmdlet inside the scripts) *(Claude, directed by user)*
- **lib/apworlds.sh, lib/appimages.sh, lib/isos.sh, lib/main.sh, lib/files.sh, windows/lib/isos.ps1, windows/lib/main.ps1, README.md:** Comments that still named `-m app`/`apw`/`iso`, the paths file and `folder=` now name the commands, the settings file and `"folder"`; `tar`'s `${tarz}` is quoted. No change in behaviour. A full `shellcheck -o all` and PSScriptAnalyzer pass found nothing else to fix: the remaining notes are style the code doesn't follow (`${var}` everywhere, approved PowerShell verbs) or deliberate (`Write-Host` for status text) *(Claude, directed by user)*
- **lib/appimages.sh, lib/run.sh:** Desktop entries are written to a hidden temp file in `~/.local/share/applications/`, made read-only (444) and renamed into place. Beeper and Stability Matrix write their own entry on every start, under the same name as the updater's (`Beeper.desktop`, `stabilitymatrix-app.desktop`), by opening the file for writing; a read-only file refuses that, so the entry built from `db/NAME.desktop` stays, and both apps catch the error (their source: Beeper's `registerLinuxConfig`, Stability Matrix's `LinuxDesktopIntegration.CreateDesktopFile`). Tools that write a new file and rename it, like `desktop-file-install`, still replace an entry; the next run puts it back. The EXIT trap removes the temp file after a Ctrl+C. Editing an entry in `~/.local/share/applications/` by hand now needs a `chmod` first; `db/NAME.desktop` is the place for edits *(Claude, directed by user)*

### Fixed
- **lib/run.sh:** `update-isos` didn't check for `jq` at start, though every mode reads its cfgs with it since the switch to JSON (2026-11-07); without `jq`, every ISO was skipped as "isn't a valid cfg". `require_cmds` now requires it for all three modes, so the mode stops at once with `required command not found: jq` *(Claude)*
- **windows/:** Every `.ps1` file now starts with a UTF-8 byte-order mark. Windows PowerShell 5.1 reads a script without one in the system's ANSI code page, where the `0x93` byte in `✓` (`E2 9C 93`) is a curly double quote that PowerShell accepts as a string delimiter, so the scripts would most likely not even have loaded in 5.1. PowerShell 7 reads them as before *(Claude)*

## [2026-11-07]

### Added
- **lib/appimages.sh, lib/cli.sh:** Your own desktop entry for an AppImage as a file next to its cfg, `.cfg/NAME.desktop`, used verbatim instead of the AppImage's own `.desktop` (with `{appimage}` for the installed AppImage's path, quoted on `Exec=` lines). It replaces the `desktop_file={ … }` block in the cfg, and works the same way: the icon is still extracted, the entry is rewritten whenever the file no longer matches it, and a file without a `[Desktop Entry]` line falls back to the AppImage's own entry with a warning *(Claude, directed by user)*
- **lib/appimages.sh, lib/cfg.sh:** An optional `desktop_file` key for AppImages: the app's whole desktop entry, written in the cfg between `desktop_file={` and a closing `}` line, and used verbatim instead of the entry built from the AppImage's own `.desktop` (for apps whose own entry, or the one they write themselves, lacks what's wanted, such as Beeper's `beeper://` handler). `{appimage}` stands for the installed AppImage's path, quoted on `Exec=` lines when it needs it. The icon is still extracted, saved under `icon_name`, else the block's `Icon=`. The entry is rewritten whenever the block no longer matches it, so an edited cfg applies on the next run, recently checked or not; a block without a `[Desktop Entry]` line falls back to the AppImage's own entry with a warning *(Claude, directed by user)*
- **lib/cfg.sh:** `load_cfg` reads a value over several lines as `KEY={` … `}`, keeping the lines between verbatim (comments and blank lines included). A block without its closing `}` is ignored with a warning, and the lines after it are read as usual, so the keys the scripts save aren't lost. Every existing cfg loads exactly as before *(Claude, directed by user)*
- **lib/appimages.sh, lib/cfg.sh:** An optional `install_name` key for AppImages: the app is installed under that name instead of its upstream one (`install_name=PopTracker.AppImage`; `{name}` is the cfg name, so `install_name={name}` brings back the old `NAME.AppImage` naming; `.AppImage` is added when the name lacks it). An app already installed under another name is renamed on its next run (not with `-c`), with `✓ NAME: renamed OLD to NEW`, and its desktop entry rebuilt; a file already at the new name is left alone with a warning, and a path or a name with `"`, `` ` ``, `$`, `\` or `%` skips the app. Without the key, nothing changes. Removing it keeps the current name until the app's next update *(Claude, directed by user)*

### Changed
- **all modes, lib/main.sh, lib/files.sh, lib/run.sh, lib/appimages.sh, lib/apworlds.sh, lib/isos.sh, lib/cfg.sh, lib/cli.sh, make-update-cfg, windows/, README.md:** The scripts keep everything of their own in one hidden folder in each item folder, `.update-tools/`: `db/` holds the cfgs (`NAME.json`) and AppImages' own desktop entries (`NAME.desktop`), was `.cfg/`; `icons/` the AppImages' extracted icons, was `.icons/` (`~/.icons` must now link here, and a run says so while it doesn't); `tmp/` the staged downloads and the old version during an install, was `.tmp/`. The paths are set once in `run_mode` (`ROOT_DIR`, `CFG_DIR`, `TMP_DIR`; PowerShell: `Invoke-Mode`), and the old version's place in `tmp/` is now worked out from the item root instead of from `tmp/`'s parent. ISOs need `tmp/` only during an update: it's removed once empty at the end of the run, and an empty one left behind (subfolders included) at the start. A folder still holding `.cfg/` gets a warning that it's ignored. Both versions tested with the same worlds and an ISO update: identical files and cfgs *(Claude, directed by user)*
- **windows/lib/cfg.ps1, windows/lib/main.ps1, windows/update-tools.ps1, windows/make-update-cfg.ps1:** The PowerShell port reads and writes the same `.cfg/NAME.json` cfgs (`Read-Item`, `Save-State`), with the same keys, `"state"`, `"comment"` and warnings. It writes JSON exactly as `jq --indent 2` does (key order, escapes, non-ASCII text, nested lists and objects), so a cfg saved by either version is byte-identical; through a temp file next to the cfg, like the bash version. PowerShell 7 parses with System.Text.Json, because its `ConvertFrom-Json` turns text that looks like a date (`2026-11-05T23:28:00`) into a DateTime; 5.1 uses `ConvertFrom-Json`, which doesn't. Old `*.TYPE.cfg` files are reported and no longer read. Tested with PowerShell 7.6.9 on Linux: the same worlds (static and GitHub) and ISO installed by both versions give byte-identical files and cfgs, and `make-update-cfg.ps1` writes the same cfgs as `make-update-cfg`; not run in Windows PowerShell 5.1 *(Claude, directed by user)*
- **lib/cfg.sh, lib/main.sh, lib/appimages.sh, lib/cli.sh, make-update-cfg, README.md:** Item cfgs are JSON, `.cfg/NAME.json` (was `NAME.appimage.cfg`, `NAME.apworld.cfg`, `NAME.iso.cfg`): your keys at the top level, the keys the scripts write under `"state"`, and an optional `"comment"` (`make-update-cfg` puts the link there). `load_item` reads one with a single `jq` call into the same variables as before, accepting only known keys (others, and lists or objects where text belongs, are reported and ignored); a file that isn't valid JSON skips that item with jq's reason, line and column. `save_state` writes the state with `jq` to a hidden temp file and renames it over the cfg, so a cut-off write never leaves half a cfg; `content_length` is saved as a number. Old `*.TYPE.cfg` files are no longer read, and a run says how many are left. `jq` is now needed by every mode. The settings file `update-tools.cfg` stays `key=value` *(Claude, directed by user)*

### Removed
- **lib/cfg.sh:** `update_cfg` and the multi-line `KEY={ … }` values of `load_cfg` (added earlier today for `desktop_file`); `load_cfg` reads only the settings file now *(Claude, directed by user)*

### Fixed
- **lib/appimages.sh:** A desktop entry's `Exec` line didn't quote the AppImage's path, so a path with a space was split into two arguments; it's quoted now when needed, and `&` or `|` in the path no longer break the `sed` that writes the entry *(Claude)*

## [2026-11-06]

### Added
- **lib/progress.sh, lib/main.sh, lib/cli.sh, make-update-cfg:** Colours, as in system-update, only on a terminal and not with `NO_COLOR` or `TERM=dumb` (plain and redirected output stay free of escape codes). The output: the item name bold, ✓ green, ✗ red, ⚠ yellow, ⬆ ⬇ cyan, debug lines dimmed, `▶` headings bold cyan, the progress bar's `#` green; the status line is still cut to the terminal's width first. The help (`-h`, and `make-update-cfg` without arguments): command names cyan (bold on the Usage lines), headings yellow, options green, placeholders yellow (`paint_text`) *(Claude, directed by user)*
- **update-appimages, update-apworlds, update-isos:** One command per mode, split like system-update's scripts: each updates one kind and takes `-c`, `-f`, `-r DIR`, `-d` and `-h`, with a help text of its own that lists only its folder (and `-f`'s desktop-entry rebuild only for AppImages). Without arguments they run. Each is a few lines calling `update_tools TYPE`; everything else stays shared in `lib/` *(Claude, directed by user)*

### Changed
- **update-tools, lib/main.sh, lib/cli.sh:** `update-tools` runs all three (what `-m all` did: a `▶` heading per mode, carrying on past one that can't run, `⚠ skipped: …` and exit 1), and without arguments it runs instead of printing the help. `-m`/`--mode` is gone; `-r` is refused with a pointer to the per-mode commands. `set_mode` is kept for `make-update-cfg -m` and no longer accepts `all` *(Claude, directed by user)*
- **make-update-cfg:** Its closing hint names the mode's command (`update-apworlds -c shows the install`) *(Claude, directed by user)*
- **README.md, windows/README.md:** The new commands (install, usage, layout), and `make-update-cfg`'s `-m`, `-u`, `-l` and `-p`, which the READMEs hadn't caught up with *(Claude, directed by user)*
- **make-update-cfg, windows/make-update-cfg.ps1:** The type is `-m`/`--mode TYPE` (`-Mode`), like update-tools, instead of the first argument; the link can be given as `-u`/`--url LINK` (`-Url`), with NAME then the only argument. New `-l`/`--latest` (`-Latest`, the default) takes the latest stable release and writes `allow_prereleases=false`, and `-p`/`--prerelease` (`-Prerelease`) takes the newest release, pre-releases included, and writes `allow_prereleases=true` (was: stable first, else a pre-release, with nothing written). Both are GitHub-only; `-p` on a GitLab or static link is ignored with a warning. A repo with only pre-releases now needs `-p`, and the error says so *(Claude, directed by user)*

---

## [2026-11-04]

### Added
- **lib/cfg.sh, lib/appimages.sh:** An optional `icon_name` key for AppImages, overriding the icon name the AppImage's own `.desktop` gives, for an icon theme that names the app differently (Beeper ships `beepertexts`, YAMIS has `Beeper`; LibreOffice ships a versioned `libreoffice26.8-startcenter`) *(Claude, directed by user)*

### Changed
- **lib/appimages.sh:** Desktop entries name their icon (`Icon=org.duckstation.DuckStation`, from `icon_name`, else the AppImage's own `.desktop`, else the cfg name) instead of pointing at a file in `~/AppImages/.icons/`, so the icon theme supplies it when it has the app, in whatever format it has (`.svg` included), and a theme switch applies at once. The extracted icon is saved in `.icons/` under that name, the fallback for icons no theme has once `~/.icons` links to `.icons/` (the icon spec's lookup of unthemed icons); a run warns while it doesn't. An icon added by hand under the cfg name is renamed to match. Existing entries change on each app's next update, or all at once with `-f` *(Claude, directed by user)*

---

## [2026-10-22]

### Added
- **.gitignore:** `CLAUDE.md` stays local: it was removed from every commit before the repo was published (the two commits that changed only it are gone), and is ignored from now on *(Claude, directed by user)*
- **LICENSE:** The MIT License, copyright Nykorin *(Claude, directed by user)*
- **windows/make-update-cfg.ps1:** The PowerShell port of `make-update-cfg`, for worlds and ISOs: the same link handling (GitHub and GitLab releases with a version-free pattern or `repo_regex`, static links with the version warning, checksum files found next to an ISO), the same check before writing, and byte-identical cfgs to the bash version for the same links; it leaves out Linux, Mac and ARM builds instead of Windows ones. `-Debug` stays usable because the script declares no `[Parameter()]` attributes *(Claude, directed by user)*
- **lib/cfg.sh, lib/main.sh, lib/cli.sh, windows/lib/cfg.ps1, windows/lib/main.ps1, windows/update-tools.ps1:** `skip_checked=on|off` and `skip_hours` in the settings file: an item checked less than `skip_hours` ago (24 by default, so 168 is weekly) is skipped with `✓ already checked N h ago (…)`, and `off` checks every item on every run. Invalid values are reported and the defaults used; `-f` still skips nothing. The help shows the setting in use *(Claude, directed by user)*
- **windows/:** A PowerShell port of the worlds and ISO modes for Windows (`windows/update-tools.ps1`, with `windows/lib/` laid out like `lib/`): the same cfg files and keys, managers (github, gitlab, static, dirlist, dateprobe), rules and messages as the bash version, with no tools beyond Windows PowerShell 5.1 or PowerShell 7. Folders and the GitHub token live in `%APPDATA%\update-tools\`; redirects are followed by hand so the token only goes to api.github.com, and `file://` URLs work as with curl. Tested with PowerShell 7.6 on Linux: the same worlds and ISOs (bundles, checksums, renamed updates, a 304, Ctrl+C mid-download, recovery after a kill) give byte-identical files and cfgs to the bash version; not yet run on Windows or in PowerShell 5.1 *(Claude, directed by user)*
- **windows/README.md:** Setup on Windows (execution policy, the paths file), usage and options, and the AI notice *(Claude, directed by user)*
- **README.md (portable-home branch):** What the experiment was, how its last version works (per-app folders, a shared home of symlinked desktop settings, wrappers that mount each app's home with fuse-overlayfs), what it needs, and the AI notice *(Claude, directed by user)*
- **README.md:** A notice near the top that the code and documentation were written mostly by AI (Claude and Grok) under the author's direction, tested only on the author's system and not reviewed by anyone else, with advice to read the scripts, start with `-c` and keep backups *(Claude, directed by user)*
- **README.md:** What the tool does, requirements, installation, usage, adding items with `make-update-cfg` or by hand (every manager and its keys, with an example cfg for each mode), the GitHub token, how installs stay safe, and the code layout *(Claude, directed by user)*
- **lib/cfg.sh, lib/main.sh, make-update-cfg:** Each mode's folder comes from `~/.config/update-tools/update-paths.cfg` (`$XDG_CONFIG_HOME` if set): `app_dir`, `apw_dir` and `iso_dir`, read like a cfg (never sourced; unknown keys are reported) by the new `load_paths`, with a leading `~` or `$HOME` expanded. AppImages fall back to `~/AppImages`; worlds and ISOs have no default, and their mode stops with `no folder set for …: add KEY=DIR to …` until the key is set or `-r` is given *(Claude, directed by user)*

### Changed
- **README.md, windows/README.md:** A License section pointing to it *(Claude, directed by user)*
- **windows/lib/output.ps1:** `$script:Quiet` silences `Say` while `make-update-cfg.ps1` tries candidate checksum files *(Claude, directed by user)*
- **windows/README.md, CLAUDE.md:** `make-update-cfg.ps1` and its one difference from the bash version *(Claude, directed by user)*
- **all modes, windows/:** The settings file is `update-tools.cfg` (was `update-paths.cfg`), read by `load_settings` (PowerShell: `Get-Settings`), with the folders and the skip settings; the user's own file was renamed and given the two new keys *(Claude, directed by user)*
- **lib/cfg.sh, windows/lib/cfg.ps1:** `last_checked` is saved with the time (`2026-10-22T14:05`, local), taken once per run; a date alone, saved before, reads as that day's midnight, so existing cfgs behave as before with the default 24 hours *(Claude, directed by user)*
- **lib/main.sh, windows/lib/main.ps1:** `✓ already checked today (…)` is now `✓ already checked N h ago (…)` (or `N min`), as a rolling window can reach back into yesterday *(Claude, directed by user)*
- **README.md, windows/README.md, CLAUDE.md:** The settings file and the two keys *(Claude, directed by user)*
- **README.md, CLAUDE.md:** Point to the Windows port; CLAUDE.md says how to keep it in step with the bash version and how to test it *(Claude, directed by user)*
- **lib/cli.sh:** The help text lists the folders the paths file sets (or `(not set)`) instead of fixed paths, and no longer names a `_ISO` folder, which came from a Ventoy theme, not Ventoy itself *(Claude, directed by user)*
- **lib/cfg.sh:** `load_cfg FILE [KEY…]` takes the keys a file may set (default: `CFG_KEYS`) *(Claude, directed by user)*
- **README.md, CLAUDE.md:** The paths file instead of the author's folders; no `_ISO` folder in the examples *(Claude, directed by user)*
- **git history:** The `portable-home` branch in the order its versions were made: the shared-home variant, the portable homes with a separate `wrapper-script.appimage.sh`, then the version that mounts the shared home with fuse-overlayfs and builds the wrapper in. Its 2026-10-04 entries here follow the same order *(Claude, directed by user)*

### Removed
- **lib/main.sh, lib/cli.sh:** The author's folders (`/mnt/games_rando/Archipelago/custom_worlds`, `/mnt/ventoy/_ISO`) as built-in defaults *(Claude, directed by user)*

---

## [2026-10-21]

### Added
- **make-update-cfg:** A new command that writes a new item's cfg from a link: `make-update-cfg TYPE LINK [NAME]` (TYPE as in `-m`: `app`, `apw` or `iso`; `-r DIR`, `-d`). A GitHub or GitLab project becomes a `github`/`gitlab` cfg: the newest release (stable first) with an installable asset (`.AppImage`, `.apworld`, `.iso`, else a `.zip`/`.tar.*`), builds for other systems and architectures left out, and the version in its name replaced by `*`; several candidates are listed, and the link of one release asset picks it. Any other link becomes a `static` cfg, with a warning when the link itself names a version. ISOs get the first checksum file next to them that lists the ISO, and `folder=NAME` to be set by hand. The cfg is checked with the same lookup update-tools uses before it's written; an existing cfg is never overwritten, and one already using the repo or URL is named *(Claude, directed by user)*
- **CLAUDE.md:** `~/.local/bin/update-tools/` now also holds a symlink to `make-update-cfg`, so it runs by name *(Claude, directed by user)*
- **git history:** The repository now goes back to the first AppImage script (on or before 2026-09-18): 65 commits before the old first commit, from versions saved in ClaudeChat and Grok, and one commit per turn of the 2026-10-12/13 Claude Code session, recovered from its file-history backups and a replay of its log that ends byte-identical to the old first commit. The 32 existing commits follow with their messages and dates (new hashes). The 2026-10-04 shared/portable-home experiments are the side branch `portable-home`; the 2026-09-27 ISO attempts are left out, and the `original-update-isos scripts/` folder is gone from every commit (it stays in `update-tools (old)`). The old repository is kept as `update-tools (old)` *(Claude, directed by user)*

### Changed
- **CLAUDE.md:** Trimmed by about 14% (37.3k to 32.0k characters). Removed what the code already shows (the per-file list of `lib/`, the dependency list, the step-by-step copy of `process_item`, `item_settings`' variable list) and rules repeated in several sections (a missing file means install, `curl -f`, same-disk staging, saving only after success, `-r` for ISOs), each now stated once. Fixed stale lines: the ISO `manager` key accepts any manager, `-f` rebuilds an up-to-date AppImage's desktop entry, "already checked today" only creates a missing entry, and "update-isos" now reads `-m iso`. "Known open items" drops the fixed static bug and the stale-docs item; the rest are renumbered 1–5 *(Claude, directed by user)*
- **CLAUDE.md:** The earlier ISO attempts are only in `update-tools (old)`, not in this repo *(Claude, directed by user)*
- **git history:** Every commit message lists its changes in this file's format: the subject, then its entries under `### Added`, `### Changed`, `### Removed` and `### Fixed`. The session's starting `update-apworlds` was corrected (two shell edits from the session's first turns had been counted as already made), which adds the commit for the 2026-10-12 world-name fix, and the old "Initial commit", empty since the ISO attempts left, is gone *(Claude, directed by user)*
- **CHANGELOG.md:** Rebuilt from the commit history: each commit's entries under its date, so this file and `git log` say the same. The entries written after the fact for 2026-09-18 to 2026-10-12 now sit with the version that first shows each change (a few moved to another day), and a single-line progress bar that no saved version has was dropped *(Claude, directed by user)*
- **CLAUDE.md:** Commit messages follow the changelog's format *(Claude, directed by user)*

### Fixed
- **lib/apworlds.sh:** A world that ships an `.apworld` inside its own module folder (diceydungeons: `diceydungeons/data/build/apworlds/generic.apworld`) was taken for a bundle; that inner file was extracted and the world skipped with `extracted file is not a valid .apworld`. A zip with a top-level `NAME/__init__.py` is now always a plain world *(Claude, directed by user)*
- **make-update-cfg:** A project whose x86-64 AppImage has no suffix and whose ARM one does (Obsidian: `Obsidian-1.14.4.AppImage`, `Obsidian-1.14.4-arm64.AppImage`) got `repo_filename=Obsidian-*.AppImage`, which takes the ARM build GitHub lists first; the script only warned and wrote it anyway. When the glob matches another asset of the release, it now writes a `repo_regex` whose version can't hold a `-`, and a cfg whose check finds a different asset than the chosen one is never written *(Claude, directed by user)*
- **lib/files.sh, lib/main.sh, lib/run.sh:** Ctrl+C (or a kill -9) right after a renamed update was moved into place put the old file back next to the new one, leaving two files for one world (`w-1.apworld` and `w-2.apworld`). The install's target is now recorded just before the `mv` (`begin_install`, also in `.tmp/target`); once it exists, the EXIT trap (`settle_previous`) and the next run's `recover_previous` delete the old version instead of restoring it. The cfg still names the old file, so the next run reinstalls the new one *(Claude, directed by user)*
- **lib/cfg.sh:** A cfg saved with Windows line endings failed, since every value kept an invisible `\r` (`manager=static` gave `unknown or missing manager 'static'`). `load_cfg` now strips a trailing `\r` from each line *(Claude, directed by user)*
- **lib/cli.sh:** `--root=` with nothing after it was accepted and quietly used the mode's real folder, while `-r ''` was refused. It now gets the same `--root needs a folder` error (exit 2) *(Claude, directed by user)*
- **lib/isos.sh:** An ISO download left by a run killed outright was cleared only if named `.*.iso.part`; one whose upstream name doesn't end in `.iso` (a github/gitlab asset, a static URL landing on `latest`) stays as `.NAME.part` and kept its space on the drive. `prepare_dir` now deletes every hidden `.*.part` under the root *(Claude, directed by user)*

---

## [2026-10-16]

### Added
- **lib/managers.sh:** `repo_filename` takes alternatives separated by `|` (github and gitlab), like `SoH-*.appimage|SoH-*-Linux.zip` for a project that has shipped both a bare AppImage and a zip. The newest release with any match wins, and within a release the first alternative that matches; a single glob works as before. Without this, a release in the other format was skipped and the item kept reporting "up to date" on the last release in the old format *(Claude, directed by user)*
- **lib/managers.sh, lib/cfg.sh:** A `repo_regex` cfg key (github and gitlab), used instead of `repo_filename` when a glob can't say it, like `SoH-.*(\.appimage|-Linux\.zip)` for a project that ships either a bare AppImage or a Linux zip. It's anchored to the whole asset name; a cfg must set exactly one of the two, and a regex that doesn't compile skips the item before any request. Within a release the first matching asset in GitHub's order wins *(Claude, directed by user)*

### Changed
- **lib/appimages.sh:** Desktop entries name their icon (`Icon=ICON`, from the AppImage's own `.desktop`) instead of pointing at a file, so the active icon theme supplies it when it has the app (DuckStation, Dusklight, ES-DE and LM Studio with the current theme), and a theme switch applies at once. The AppImage's own icons go into `~/.local/share/icons/hicolor/` as the fallback (was `~/AppImages/.icons/`), and every update reinstalls them, so a changed icon is no longer missed. Entries still pointing into `.icons/` are rebuilt on their next run *(Claude, directed by user)*
- **lib/main.sh, lib/cli.sh:** `-f` also rebuilds an up-to-date AppImage's desktop entry and re-extracts its icon, as an update does (not with `-c`); without `-f` only a missing entry is recreated. The "up to date" line now comes after that work, as "updated to" does *(Claude, directed by user)*
- **CLAUDE.md:** "Known open items" lists the bugs found in a full check on 2026-10-16 (static check ignoring the file name, two files after an interrupted rename, CRLF cfgs, `--root=`, the empty-cfg message, stale ISO `.part` files, stale docs), not fixed yet *(Claude, directed by user)*
- **lib/\*.sh:** Comments cleaned up: stale references to the old commands and "every updater" fixed (and one wrong one: `run.sh` said ISOs never contact GitHub), banners that repeated the file header removed, `-f` comments that meant curl's `-f` say so, and every comment wrapped at 80 columns. Code is unchanged *(Claude, directed by user)*

### Removed
- **lib/managers.sh:** The `|` alternatives in `repo_filename` from earlier the same day, replaced by `repo_regex` before any cfg used them *(Claude, directed by user)*
- **lib/appimages.sh:** The `~/AppImages/.icons/` folder (no longer created or written; the existing one is left alone) *(Claude, directed by user)*
- **lib/appimages.sh:** The icon-theme lookup above, reverted the same day before any real run used it: desktop entries point at `~/AppImages/.icons/NAME.*` again, extracted once per app as before *(Claude, directed by user)*
- **lib/isos.sh, lib/cli.sh:** Two pass-through functions: `fetch_checksum` is now the ISOs' `item_prepare_check` hook itself (the hook only called it), and `mode_name` is folded into `set_mode`, its one caller. Behavior is unchanged *(Claude, directed by user)*
- **lib/files.sh, lib/appimages.sh, lib/apworlds.sh:** `extract_archive` and `extract_member` are one function, `extract ARCHIVE DEST [MEMBER]` (unpack all into folder DEST, or one member to file DEST), with the format `case` once. Same commands and results for zip and the four tar formats; any other extension still returns 1 *(Claude, directed by user)*

### Fixed
- **lib/appimages.sh:** An AppImage's icon was extracted only once, so a release with a new icon kept showing the old one; it's re-extracted on every install and update, replacing the old file even when the extension changes. An AppImage without an icon keeps whatever is in `.icons/` (an icon added by hand) *(Claude, directed by user)*
- **lib/managers.sh:** A static item whose URL now lands on a different file (an edited `url=`, or a redirect to a new name) was reported up to date when the new file had the same size and date and the server sent no ETag, and the old file stayed installed. The check now also requires the saved version to end in the download's name; versions saved before names were in them are left to the other checks *(Claude)*

---

## [2026-10-14]

### Added
- **lib/update-tools:** One `main` and `run_items` for all three updaters, sourced like `common.sh`; each updater now only sets `ITEM_TYPE`, `ITEM_EXT`, `DEFAULT_DIR` and `NOT_FOUND_HINT` and defines `prepare_dir` (its other folders and leftover cleanup). Output is unchanged *(Claude, directed by user)*
- **CLAUDE.md:** The project is a git repository; diffs and undo go through git, and commits happen only on request *(Claude, directed by user)*
- **CLAUDE.md:** Every change is committed as soon as it's made and checked, without asking (pushing, amending and rewriting history still need asking) *(Claude, directed by user)*
- **update-tools:** One command for everything: `-m`/`--mode` picks `app`/`appimages`, `apw`/`apworlds`, `iso`/`isos` or `all` (all three in turn; one that can't run, like an unplugged drive, is skipped with its error, the rest still run, and the run ends with `⚠ skipped: …` and exit 1; `-r` is refused with `all`). Without arguments it prints the help; other flags without `-m` are an error. The help lists every mode's folder *(Claude, directed by user)*

### Changed
- **update-isos.sh:** ISO cfgs live in `_ISO/.cfg/` like the other two updaters' cfgs instead of next to each ISO; a new `folder` key names the ISO's folder relative to the root, and a missing folder is created on first install. The 17 cfgs on the Ventoy drive were moved to match *(Claude, directed by user)*
- **all scripts:** The GitHub headers file, the EXIT trap and the token load are one shared `start_run` in `common.sh`; the trap removes the headers file, then calls the script's own `cleanup` *(Claude, directed by user)*
- **all scripts:** Each updater's required commands are listed in one `case` in `require_cmds` (`common.sh`); `main` passes its type (`app`, `apw`, `iso`) instead of the command names *(Claude, directed by user)*
- **all scripts:** update-isos' root folder is `ISO_DIR` (was `ISO_ROOT`), and all three updaters copy their folder to `dir` first and check that it exists through `dir` *(Claude, directed by user)*
- **all scripts:** `process_item` declares its own script-specific variables (they were `main`'s locals); `APPIMAGE_DIR` and `WORLDS_DIR` are gone, as `dir` holds the folder, and update-isos keeps the root as `ISO_DIR` *(Claude, directed by user)*
- **common.sh, update-isos.sh:** First step toward one static lookup: `static_head` in `common.sh`, used by update-isos too *(Claude, directed by user)*
- **common.sh, update-isos.sh:** The ISO managers moved into `common.sh`: `dirlist` (with `list_dir`, `sort_newest` and `resolve_glob_url`) and `dateprobe` are cases in `resolve_latest_asset`, and static ISOs use the same static manager as AppImages and worlds (`static_head`). Static ISOs now download from where the URL redirected to, the URL whose name the checksum was looked up for, instead of following the redirect again; a relative checksum still sits next to the cfg's `url`. `-d` shows `latest (MANAGER)` and `download URL` for ISOs like the other two *(Claude, directed by user)*
- **common.sh, update-isos.sh:** Static items show their version as `static-SIZE-ETAG-NAME` (was `static-SIZE`, or the ETag without a size, and the file name for ISOs), leaving out what the server didn't send; ISO cfgs now save `current_version` too, and static ones `content_length`, `last_modified` and `etag` *(Claude, directed by user)*
- **all scripts:** Each updater's settings (`ITEM_EXT`, `USAGE_ABOUT`, `USAGE_ROOT`, `DEFAULT_DIR`, `NOT_FOUND_HINT`) are one `case` on `ITEM_TYPE` in `item_settings` (`lib/update-tools`); each updater now sets only `ITEM_TYPE`. `USAGE_ITEM` is replaced by `ITEM_EXT`, so the `-f` and `-d` help lines say `appimage`, `apworld` and `iso` (were `app`, `world` and `ISO`) *(Claude, directed by user)*
- **update-appimages.sh:** A GitHub rate limit stops the run (`✗ stopping, N more appimage(s) not checked`), like update-apworlds, instead of skipping that app and trying GitHub again for the rest *(Claude, directed by user)*
- **all scripts:** The `-c` report and the "updated to" line come from one helper, `shown_version` in `common.sh`: the version, plus the file name when the version doesn't already contain it (a static version ends in the name, so `static-311-fake.AppImage (fake.AppImage)` is now `static-311-fake.AppImage`; worlds show the installed name instead of the target name, which is the same file) *(Claude, directed by user)*
- **all scripts:** The shared `process_item` steps now use the same lines: the `name` strip uses `ITEM_EXT`; the cfg debug line shows manager, version, installed file and last check everywhere (update-isos prints `folder` on its own line); "already checked today" falls back to the installed file and "up to date" shows the version just looked up; the github ETag block (with its debug lines) is the same in update-appimages and update-apworlds; the rate-limit stop message names the item type (`apworld(s)`, was `world(s)`); worlds' download failure says "Failed to download update for" like the others *(Claude, directed by user)*
- **all scripts:** The move into place uses the same names in all three, `new_file` (the file being installed; was `new_appimage` in update-appimages) and `target`, and ends with the same `-d` line, `installed as NAME` (new for worlds and ISOs) *(Claude, directed by user)*
- **all scripts:** During an install the old version (and a stray file already using the new name) is renamed into the item root's `.tmp/` as `PATH.previous` (`set_aside` in `common.sh`), deleted once the new one is in place, and renamed back if the install fails or the run is interrupted (the EXIT trap); a run killed outright is repaired at the next start (`recover_previous`). The set-aside and move are now one identical block in all three updaters: `mv -f`, the same comments and failure messages, `installed as …` then `deleted the old version, …` in `-d`, and `target` set at the end of choosing the name. Old ISOs wait in `_ISO/.tmp/` as `.previous`, which Ventoy doesn't list *(Claude, directed by user)*
- **all scripts:** The installed file's mode is one setting, `ITEM_MODE` in `item_settings`: `755` for AppImages (was `chmod +x`, which kept an archive's other mode bits), `644` for worlds, none for ISOs (exFAT) *(Claude, directed by user)*
- **CLAUDE.md:** How to read Archipelago's "Failed World Loads": `No module named 'worlds.NAME'` means the file name doesn't match its module folder, an `ImportError` from Archipelago's code means the world needs a newer Archipelago *(Claude, directed by user)*
- **all scripts:** Choosing the install name is one helper, `pick_name` in `common.sh`, and each updater ends that step with the same `pick_name …` and `target="$dir/$new_name"` lines (update-isos now uses `new_name` too): the upstream name if it ends in the updater's extension, else the installed file's name, else `NAME.AppImage`/`NAME.apworld`/`NAME.iso`, with a `-d` line when it falls back. ISOs gain the check, so a static URL landing on a name like `latest` is installed as an `.iso` Ventoy lists (verification still uses the upstream name) *(Claude, directed by user)*
- **update-isos.sh:** Finding the latest version is the same block as in the other two updaters (the github ETag lines, `resolve_latest_asset`, a stop on a GitHub rate limit) instead of `resolve_iso`: ISOs may use any manager, github and gitlab included, need only `checksum` (each manager checks its own keys; was `url` and `checksum`), and use `asset_name`/`asset_url` and `remote_unchanged` directly (`iso_name`, `iso_url` and `nothing_newer` are gone). The checksum lookup is `find_checksum_url`, in the "up to date" step *(Claude, directed by user)*
- **update-isos.sh:** `iso_hash` is set right after the download verifies and `checksum_file` right after the checksum file is saved, instead of together on the line before `save_update_metadata`; that step is now the same in all three updaters *(Claude, directed by user)*
- **all scripts:** The "up to date" step is the same in all three: nothing newer on the server, or `is_up_to_date`, leads to one shared result, `report_up_to_date` in `lib/update-tools` (the version, the cfg saved unless `-c`, and an AppImage's desktop entry refreshed). ISOs are compared inside `is_up_to_date` (`common.sh`, with `hash_file` moved there), by `iso_hash` against the checksum whatever the manager; update-isos fetches that checksum just before, with `fetch_checksum` (was `find_checksum_url` plus inline code) *(Claude, directed by user)*
- **all scripts:** One `cleanup` in `common.sh` is the EXIT trap (was `rm -f …; restore_previous; cleanup` calling a `cleanup` in each updater): it removes the GitHub headers file, `curl_run`'s log, `timed`'s files and every staged download or extraction folder, and puts back an old version still set aside. The staged-file globals (`tmp_download`, `tmp_extract_dir`, `DESKTOP_TMP`) moved there too, and the `[[ -n … ]]` guards before `rm` are gone, since `rm -f` ignores an empty name *(Claude, directed by user)*
- **common.sh, all scripts:** `common.sh` is split into `lib/log.sh`, `lib/cli.sh`, `lib/net.sh`, `lib/cfg.sh`, `lib/files.sh`, `lib/managers.sh` and `lib/run.sh`, loaded with `lib/progress.sh` and `lib/update-tools` by a new `lib/load.sh`; every library is required, and a missing one stops the updater. The updaters find `lib/` through symlinks (`readlink -f`), so one can be linked on its own. Output is unchanged *(Claude, directed by user)*
- **lib/main.sh, lib/appimages.sh, lib/apworlds.sh, lib/isos.sh:** One `process_item` for every mode, in `lib/main.sh`; the modules keep only what really differs, as hooks (`item_setup`, `item_prepare_check`, `item_preflight`, `item_stage`, `item_validate`, `item_extras`) with do-nothing defaults, plus `ITEM_LOCALS` for variables their hooks share. Output is unchanged *(Claude, directed by user)*
- **lib/main.sh:** Under `-m all`, a missing folder's error no longer suggests `-r DIR`, which `-m all` refuses; single modes keep the advice (`NOT_FOUND_HINT` is now just the question, the `-r` sentence is `ROOT_HINT`) *(Claude, directed by user)*

### Removed
- **update-isos.sh:** Reading the root folder from `ISO_ROOT` in the environment, and finding `_ISO` when `-r` names the drive's mount point; `-r` now takes the `_ISO` folder itself *(user)*
- **update-appimages.sh:** Re-setting `installed_file` from `installed_path` on an up-to-date check; `installed_path` is built from `installed_file`, so it never changed anything *(Claude, directed by user)*
- **update-isos.sh:** Clearing `tmp_download` after each use, which the other two don't do; the EXIT trap's `rm -f` of a file that's already gone is harmless *(Claude, directed by user)*
- **update-appimages.sh, update-apworlds.sh, common.sh:** Archiving to `.old/`: one previous version per app in `.old/NAME/` (`stash_old`, `keep_stash`, `unstash`), and every replaced world in `.old/` (`backup_file`). The existing `.old/` folders are left alone *(Claude, directed by user)*
- **update-apworlds.sh, common.sh:** Renaming worlds after their module folder, the `install_name` override and the module-folder mismatch warning; worlds keep their upstream name like AppImages and ISOs (a name without `.apworld` keeps the installed name, or becomes `NAME.apworld` on a first install). All 124 current worlds already ship under their module name, and Archipelago reports a mismatch under "Failed World Loads" *(Claude, directed by user)*
- **common.sh, progress.sh:** The fallback stubs that let the updaters run without `progress.sh`; it's required now *(Claude, directed by user)*
- **update-appimages.sh, update-apworlds.sh, update-isos.sh:** The three separate commands, replaced by `update-tools -m app|apw|iso`; their code is now `lib/appimages.sh`, `lib/apworlds.sh` and `lib/isos.sh`, each loaded only for its mode in its own subshell, and `lib/update-tools` is now `lib/main.sh`. `~/.local/bin/update-tools/` holds just an `update-tools` link (the three command links and the `lib` link are gone) *(Claude, directed by user)*

### Fixed
- **progress.sh:** Ctrl+C during a download left `curl_run`'s output log in `/tmp`; the shared EXIT trap now removes it *(Claude)*
- **update-isos.sh:** Static ISOs asked the server for the size a second time before the free-space check; they reuse the size from the lookup *(Claude)*
- **update-isos.sh:** A failed move into place (a full or read-only drive) went unnoticed: the old ISO was deleted anyway when the names differed, the cfg named the missing new one and the run said `✓ updated`; now the old ISO is kept and the item reports `✗ … could not install …, kept the old one` *(Claude)*
- **update-apworlds.sh:** A failed move into place still saved the cfg and said `✓ updated`, with the old world left in `.old/`; now the backup is moved back and nothing is saved. All three updaters use the same failure message (update-appimages said `could not install the new AppImage`) *(Claude)*
- **common.sh:** Ctrl+C (or a killed run) in `-d` mode left `timed`'s temp files in `/tmp`; the shared EXIT trap now removes them *(Claude)*
- **common.sh:** `shown_version` treated the file name as already shown whenever the version merely contained it (`static-…-pokemon_emerald.apworld` hid `emerald.apworld`); only a version that is the name or ends in `-NAME` counts now *(Claude)*
- **update-appimages.sh, update-apworlds.sh:** An item whose manager found nothing newer than its installed file (dateprobe, now available to all three) but whose file was missing went on to download from an empty URL; it's now skipped with `⚠ … is missing and the server has nothing newer`, like ISOs *(Claude)*
- **common.sh:** A dirlist folder that failed to list (a slow or failing mirror) was treated like one with no match, so the lookup fell back to an older release and offered it as an update: Mint 22.2 for an installed 22.3, which a real run would have installed. Now a folder that gives no answer stops the item (`⚠ … could not list FOLDER, skipping`), only a 404/410 moves on to the next candidate, and dirlist never offers a file older than the installed one *(Claude)*
- **common.sh:** `sort_newest` read the `20` in a URL-encoded space as a version number, so SourceForge's `Docs%20Home/` link ranked above every release folder and used up one of the 3 tries; URL escapes are ignored now, and entries without a number rank last *(Claude)*
- **update-isos.sh:** When a checksum glob found nothing, the message showed an empty name (`no checksum file matches , skipping`) *(Claude)*

---

## [2026-10-13]

### Added
- **update-isos.sh:** New updater for the ISOs on the Ventoy drive (`/mnt/ventoy/_ISO`), sharing `common.sh` and `progress.sh`: one cfg next to each ISO, required checksum verification before anything is replaced, the old ISO deleted only once the new one verifies, staged `.part` downloads that Ventoy can't list, a free-space check, and `-n`/`--check` *(Claude, directed by user)*
- **update-isos.sh:** `dirlist` manager (newest file from the server's folder listings, including SourceForge), `static` (name taken from where the URL lands) and `dateprobe` (for Nobara's unlisted bucket) *(Claude, directed by user)*
- **common.sh:** `load_cfg` clears the ISO cfg keys between items *(Claude, directed by user)*
- **update-isos.sh:** `-r`/`--root DIR` to work on the drive wherever it's mounted; DIR can be the `_ISO` folder or the drive's mount point *(Claude, directed by user)*
- **all scripts:** `-d`/`--debug` (or `DEBUG=1`) prints a decision trace: cfg values, each request and its HTTP status, cache hits, the versions or checksums compared, and the download steps *(Claude, directed by user)*
- **all scripts:** In debug mode each item's time and the run's total are shown, measured with bash's `time` keyword *(Claude, directed by user)*
- **update-appimages.sh:** First installs: a cfg whose AppImage isn't there yet is downloaded and installed (under its upstream name) instead of being skipped with "no AppImage found" *(Claude, directed by user)*
- **update-appimages.sh, update-apworlds.sh:** `-c`/`--check`: look up and compare every item, report `⬆ update available: …`, and download or write nothing *(Claude, directed by user)*
- **all scripts:** `-h`/`--help` and a fuller usage text, and `-r`/`--root DIR` for update-appimages (`APPIMAGE_DIR`) and update-apworlds (`WORLDS_DIR`), like update-isos; all flags are parsed once by `parse_flags` in `common.sh`, and a missing item folder is now an error instead of being created *(Claude, directed by user)*

### Changed
- **CLAUDE.md:** `original-update-isos scripts/` is described as reference only *(Claude, directed by user)*
- **common.sh, progress.sh:** Moved into `lib/`; the updaters source them from there *(user)*
- **all scripts:** `common.sh` and `progress.sh` moved to `lib/`, and the project moved to `~/Libraries/Projects/ClaudeCode/update-tools`; `~/.local/bin/update-tools/` now holds symlinks to the three updaters and `lib/` *(user; symlinks by Claude, directed by user)*
- **all scripts:** Each per-item loop body is now a `process_item` function (called by `run_items`) so it can be timed; output without `-d` is unchanged *(Claude, directed by user)*
- **update-appimages.sh:** AppImages keep their upstream name and casing (e.g. `PopTracker-0.35.4-x86_64.AppImage`) instead of being renamed after the cfg; `installed_file` tracks the file, older cfgs are found by the old `NAME.appimage` name, and backups go to `.old/NAME/` (one previous version per app, kept intact if an install fails) *(Claude, directed by user)*
- **update-isos.sh:** The ISO cfg key `current_file` is now `installed_file`, the name the other two updaters use; the 17 cfgs on the Ventoy drive were renamed to match *(Claude, directed by user)*
- **all scripts:** The "is the cfg's `installed_file` still there" lookup is one shared helper, `find_installed DIR` in `common.sh`, instead of a copy in each updater *(Claude, directed by user)*
- **update-appimages.sh, update-isos.sh:** The installed file's path is `installed_path` in all three updaters (was `appimage_file` and `local_path`) *(Claude, directed by user)*
- **all scripts:** Every cfg write goes through `save_update_metadata`, which now walks the script-written keys with a `case` per key and takes each value from the item being handled (`update-isos` used to call `update_cfg` itself); a first-run `iso_hash` is now saved with that run's successful check instead of right after hashing *(Claude, directed by user)*
- **update-isos.sh:** The check-only flag is now `-c`/`--check` (was `-n`), the same as in the other two *(Claude, directed by user)*
- **all scripts:** The three `process_item` functions follow the same step order and spacing; `-d` gains matching "installed file" / "not installed yet" and "downloaded to" lines where a script lacked them *(Claude, directed by user)*
- **all scripts:** The staged download is `tmp_download` everywhere, created with the same `mktemp … "download.XXXXXX"` pattern (`.tmp/` for AppImages, which renamed `STAGE_DIR` to `TMP_DIR`, and worlds; `.download.XXXXXX.part` next to the ISO for ISOs, which renamed `PART_FILE`), and each script's EXIT trap calls a `cleanup` function; update-isos also removes `.part` files left by a killed run at start *(Claude, directed by user)*
- **all scripts:** The staged download is `tmp_download` everywhere, each script's EXIT trap calls a `cleanup` function, and staged files use fixed names: `.tmp/download-ASSET` (plus `archive/` and `desktop/` folders) for AppImages, which renamed `STAGE_DIR` to `TMP_DIR`; `.tmp/download.zip` and `extracted.apworld` for worlds; `.NAME.iso.part` next to the ISO for ISOs, which renamed `PART_FILE` and now also removes `.iso.part` files left by a killed run at start. New AppImages are mode `755` instead of `711` *(Claude, directed by user)*
- **update-appimages.sh, update-apworlds.sh:** The item-name variable is `name` in all three updaters (was `app_name` and `world_name`) *(Claude, directed by user)*
- **update-appimages.sh, update-apworlds.sh:** The item folder is `dir` in all three updaters (was `APPIMAGES_DIR` and `WORLDS_DIR`); `WORLDS_DIR` stays as the environment variable that points update-apworlds at another folder *(Claude, directed by user)*
- **all scripts:** The help text is one shared `usage` in `common.sh`; each updater fills in `USAGE_ABOUT`, `USAGE_ITEM` and `USAGE_ROOT` (the output is unchanged) *(Claude, directed by user)*

### Removed
- **update-appimages.sh:** The fallback that found an AppImage named after its cfg (`NAME.appimage`) when the cfg had no `installed_file`; every cfg now has one, and a cfg without it is a first install *(Claude, directed by user)*
- **update-apworlds.sh:** Reading `WORLDS_DIR` from the environment; use `-r DIR` *(Claude, directed by user)*

### Fixed
- **all scripts:** shellcheck is clean (`shellcheck` on each file exits 0): the updaters' `source` directives point at `common.sh` and `progress.sh`, a new `.shellcheckrc` lets shellcheck follow them, and `common.sh` documents the cfg keys it can't see *(Claude, directed by user)*
- **update-appimages.sh:** Downloads use `curl -f`; without it an HTTP error page (e.g. a 404) was saved as the AppImage, the working one was moved to `.old/`, and the run reported `✓ updated` *(Claude)*
- **common.sh:** GitHub release lists past the first 100 releases are now fetched page by page, only while no matching asset has been found, so older assets in big repos can be found *(Claude, directed by user)*
- **common.sh:** GitLab assets are named after the release link's `name` instead of the URL's last part, which was often `download` or carried a `?job=…` query string *(Claude)*
- **update-apworlds.sh:** When an `.apworld` has no single module folder, the fallback name is the extracted `.apworld`'s name for bundles (not the outer `.zip`), and `NAME.apworld` when the asset name doesn't end in `.apworld`; a world is never installed without the `.apworld` extension *(Claude)*
- **common.sh:** `load_cfg` accepts only known keys and reports others; any `key=value` used to be set as a variable, so `dir=` in an ISO cfg moved where the ISO was installed *(Claude)*
- **common.sh:** A static or jsonfeed cfg missing a required key, or a feed version without a dot, aborted the whole run (`unbound variable`); the item is now skipped with a named message *(Claude)*
- **all scripts:** Network requests had no timeouts, so a server that never answered hung the run forever; requests now time out and downloads give up after 60 s of stalling *(Claude)*
- **common.sh:** Renamed or transferred GitHub repos (HTTP 301) failed; redirects are now followed, and `-d` reports the move *(Claude)*
- **common.sh:** A static item whose HEAD request failed (404, timeout) went on to a doomed download; it's now skipped *(Claude)*
- **update-isos.sh:** A `-r` path containing a hidden folder found no cfgs and printed nothing; hidden folders are skipped only below the root *(Claude)*
- **all scripts:** A run with no cfgs now says so instead of printing nothing *(Claude)*
- **update-isos.sh:** Nobara (`dateprobe`) warned on every run once the installed build was removed from the server; nothing newer now means up to date *(Claude)*
- **update-isos.sh:** An absolute `checksum` URL only counted as absolute if it started with `http` *(Claude)*
- **update-appimages.sh:** Downloads went to RAM-backed `/tmp` and were copied across to `~/AppImages` after the old AppImage was already moved to `.old/`; they're now staged in `~/AppImages/.tmp/`, installed with a rename, and the old one is put back if that fails *(Claude)*
- **update-appimages.sh, update-apworlds.sh:** Ctrl+C left staged downloads behind (in RAM for AppImages, in `.tmp/` for worlds); they're now removed on exit, and stale ones are cleared at start *(Claude)*
- **common.sh:** A GitLab `repo_url` ending in `/` or `.git` gave a 404 *(Claude)*
- **common.sh:** `repo_filename` only treated `*` and `.` specially, so `+ ( ) { } | ^ $` acted as regex; it's now a proper glob (`*`, `?`, `[…]`) *(Claude)*
- **common.sh:** Static items on servers that send no `Content-Length` were never up to date and re-downloaded every run; their `ETag` is now compared too *(Claude)*
- **common.sh:** Debug timings could show a broken digit (`0.:0` for 1.00) because of a rounding bug in bash 5.3's `time` output; the digits are now read by value *(Claude)*

---

## [2026-10-12]

### Added
- **update-appimages.sh:** Two-line live status block redrawn in place with ANSI cursor codes (app name + status above an overall `[####....] N% (n/N)` bar); curl's own progress bar takes over the bar line during a download; first built in the monolithic script, later split out as `progress.sh` *(Claude, directed by user; moved by Grok)*
- **update-appimages.sh:** Optional GitHub token (`$GITHUB_TOKEN` or a token file), sent with `curl -H @-` so it never appears in `ps` output; first built in the monolithic script, later moved into `common.sh` *(Claude, directed by user; moved by Grok)*
- **update-appimages.sh:** GitHub request-limit tracker: reads GitHub's `x-ratelimit-*` response headers (no extra requests) and shows requests left, reset time and requests used on the final line; first built in the monolithic script, later moved into `common.sh` *(Claude, directed by user; moved by Grok)*
- **all scripts:** Modular layout: `common.sh`, `progress.sh`, `update-appimages.sh`, `update-apworlds.sh` *(Grok)*
- **common.sh:** Created as the shared library for both updaters *(Grok)*
- **common.sh:** Shared GitHub token support (`~/.config/update-tools/github_token` or `$GITHUB_TOKEN`) *(Grok)*
- **common.sh:** GitHub API rate-limit tracking and end-of-run summary *(Grok)*
- **common.sh:** `allow_prereleases=auto|false|true` for GitHub releases (prefer stable, fall back to pre-release) *(Grok; logic originated in apworlds script by Claude)*
- **common.sh:** `resolve_latest_asset` and `is_up_to_date` for all managers *(Grok)*
- **common.sh:** `save_update_metadata` helper to unify post-update config writes *(Grok)*
- **common.sh:** `extract_archive` and `extract_member` helpers (zip + tar variants) *(Grok)*
- **common.sh:** `require_cmds` dependency checker *(Grok)*
- **common.sh:** Generic `backup_file` helper *(Grok)*
- **common.sh:** Fallback stubs for progress UI so scripts work if `progress.sh` is missing *(Grok)*
- **progress.sh:** Optional live two-line progress/status block (`progress.sh`) with graceful fallback if missing *(Grok)*
- **progress.sh:** `say` / `status` / `status_final` / `commit_final` messaging *(Grok)*
- **progress.sh:** curl progress-bar takeover/handback helpers *(Grok)*
- **update-apworlds.sh:** Port of the apworlds updater into the same modular framework *(Grok)*
- **update-apworlds.sh:** `extract_member` used for single-file extraction from zip/tar bundles *(Grok)*
- **both updaters:** Daily skip via `last_checked` + `-f`/`--force` flag on both scripts *(Grok; ported from apworlds)*
- **both updaters:** `main()` entry points so scripts can be run from any working directory *(Grok)*
- **common.sh:** Each GitHub repo's release list is fetched once per run and shared by every world or app using that repo *(Claude, directed by user)*
- **update-apworlds.sh:** A GitHub rate limit (429, or 403 mentioning "rate limit") stops the run; the AppImage script skips instead *(Claude, directed by user)*
- **common.sh, both updaters:** GitHub conditional requests: each github cfg saves the release list's `etag`, and the next check sends it as `If-None-Match`; an unchanged list comes back as 304, which GitHub doesn't count against the limit when a token is used. `-f`, and worlds that still need installing, always fetch the full list *(Claude, directed by user)*

### Changed
- **update-appimages.sh:** Rewritten as a thin script sourcing `common.sh` + optional `progress.sh` *(Grok)*
- **update-appimages.sh:** GitHub asset selection searches the full releases list (no longer limited to `/latest`) *(Grok)*
- **update-apworlds.sh:** Uses shared `resolve_latest_asset`, `is_up_to_date`, `save_update_metadata`, etc. *(Grok)*
- **update-apworlds.sh:** Retains domain-specific logic: `unbundle_apworld`, `install_name`, module-folder validation *(Claude original; kept by Grok)*
- **common.sh:** Single shared token path for both scripts *(Grok, per user direction)*
- **CLAUDE.md:** Known open items updated after testing against the live servers *(Claude, directed by user)*

### Removed
- **both updaters:** Per-script GitHub token paths *(Grok)*

### Fixed
- **update-appimages.sh:** Static manager headers were rebuilt with `${curl_out[*]}`, which joined them onto one line, so `content_length` read the redirect's status code and the app re-downloaded on every run *(Claude)*
- **update-appimages.sh:** Icon-theme icons are picked by version sort (`scalable` first, else the largest size) instead of whichever `find` returned first, which could be a 16x16 *(Claude)*
- **update-appimages.sh:** A missing `.desktop` entry is now recreated even on an “already checked today” run *(Claude)*
- **update-appimages.sh:** Restored the 󰴚 desktop-entry status wording (“desktop entry built from embedded metadata”) *(Claude)*
- **update-appimages.sh, common.sh:** Warning and error lines name the app again; the ones raised in the shared `resolve_latest_asset` use the progress label, so both updaters benefit *(Claude)*
- **update-apworlds.sh:** Warning and error lines name the world *(Claude, directed by user)*
- **update-apworlds.sh:** Bundle zips were never extracted, because the staged download had no `.zip` extension *(Claude)*
- **common.sh:** Static downloads failed when the URL redirected to a signed link, because its query string ended up in the file name *(Claude)*
- **common.sh:** GitHub lookups only saw a repo's 30 newest releases, so worlds in repos hosting several games (Zelda 2) could never be found; now 100 *(Claude, directed by user)*
- **common.sh:** GitHub 404s, other HTTP errors and no-response are reported as such instead of "could not resolve download URL" *(Claude)*
- **update-apworlds.sh:** The file list for a bundle with several `.apworld` files was printed into the live status block on a terminal, overwriting part of it; it now goes through `say` *(Claude)*
- **progress.sh, both updaters:** A failed download no longer leaves a stray `NAME ⬆ updating` / `⬇ installing` line above curl's error; downloads run through the new `curl_run`, which counts the rows curl used (wrapped errors, trailing blank lines) so `curl_abandon` can delete that line *(Claude)*
- **update-appimages.sh:** `generate_desktop_entry` creates `~/.local/share/applications` when it is missing, instead of failing with a raw bash error on a fresh HOME *(Claude)*
- **common.sh:** GitLab API errors are reported (404, other HTTP errors, no response) instead of "could not resolve download URL"; a 429 skips the remaining GitLab items without further requests, while other managers carry on *(Claude)*
- **common.sh, both updaters:** Rolling GitHub releases (`latest`, `continuous`, e.g. DuckStation) never updated, because only the tag was compared; the asset's sha256 digest is now saved as `asset_digest` and compared too. Cfgs without it are checked once against the installed file's sha256 *(Claude, directed by user)*

---

## [2026-10-08]

### Added
- **update-apworlds.sh:** Adapted from the AppImage script for Archipelago `.apworld` files *(Claude, directed by user)*
- **update-apworlds.sh:** `install_name` override and module-folder validation *(Claude, directed by user)*
- **update-apworlds.sh:** `allow_prereleases=auto|false|true`, with each world matched against the newest release that contains its asset so several worlds can share one repo *(Claude, directed by user)*
- **update-apworlds.sh:** Downloads staged in a same-filesystem `.tmp/` folder and checked as valid zips before the installed world is replaced *(Claude, directed by user)*
- **update-apworlds.sh:** Per-URL JSON caching *(Claude, directed by user)*
- **make-apworld-cfgs.sh:** Helper that creates an empty `.cfg` for every installed `.apworld` *(Claude, directed by user)*
- **update-apworlds.sh:** Daily `last_checked` skip logic *(Claude, directed by user; later ported to AppImages by Grok)*
- **update-apworlds.sh:** `-f`/`--force` flag to ignore the daily `last_checked` skip *(Claude, directed by user)*
- **update-apworlds.sh:** Early exit on GitHub rate-limit responses *(Claude, directed by user)*
- **update-apworlds.sh:** Bundle-zip handling (`unbundle_apworld`) *(Claude, directed by user)*

### Changed
- **update-apworlds.sh:** Bundle member names are escaped for `unzip` in pure bash instead of `sed` *(Claude)*

### Fixed
- **update-apworlds.sh:** `update_cfg` no longer glues a new key onto a `.cfg` whose last line lacks a trailing newline *(Claude)*
- **update-apworlds.sh:** Static manager response headers were joined onto one line, so `content_length` read the redirect's status code *(Claude)*
- **update-apworlds.sh:** The release cache was lost because `fetch_json` ran inside `$(...)`; it now sets `release_json` in the current shell *(Claude)*

---

## [2026-10-07]

### Added
- **update-appimages.sh:** Safe config loader (`load_cfg`) — never executes `.cfg` files as shell code *(Claude)*

### Changed
- **update-appimages.sh:** Local metadata moved from JSON (`.appimage.json`) to plain `key=value` `.cfg` files *(Grok, per user direction)*
- **update-appimages.sh:** Configs live in `.cfg/` *(Grok, per user direction)*
- **update-appimages.sh:** Desktop entries only created when missing on “up to date” runs; always regenerated after a real update *(Grok)*
- **update-appimages.sh:** Iterative simplification: unified “up to date” handling, `ensure_desktop_entry` *(Grok / Claude, directed by user)*
- **update-appimages.sh:** The static manager's HEAD request and redirect are one `curl` call *(Grok)*

### Removed
- **update-appimages.sh:** `python3` dependency — URL-encoding done in pure bash/sed *(Grok)*
- **update-appimages.sh:** Local `jq` dependency for config files (still used for remote API responses) *(Grok)*

### Fixed
- **update-appimages.sh:** Values containing spaces (e.g. `last_modified`) properly quoted in `.cfg` files *(Grok)*
- **update-appimages.sh:** `sed` replacement escaping for `\`, `&`, and `|` *(Claude)*
- **update-appimages.sh:** Redundant subshells and pipes cleaned up (`find -print -quit`, `${var##*/}`, etc.) *(Grok)*

---

## [2026-10-06]

### Changed
- **update-appimages.sh:** Backups go to `.old/` instead of a `.bak` next to the AppImage *(Grok, per user direction)*
- **update-appimages.sh:** Icon search simplified into an ordered tier list (root level, icon-theme folder, anywhere) that stops at the first hit *(Claude, directed by user)*

### Fixed
- **update-appimages.sh:** Static manager redirect handling (resolves final URL before naming the asset) *(Grok / Claude)* — merged into a single curl call 2026-10-07

---

## [2026-10-04]

### Added
- **update-appimages.sh:** Experiment: a shared home for all apps (`.shared-home`, symlinked theming) alongside per-app portable homes; dropped the same day *(Grok, per user direction)*
- **update-appimages.sh, wrapper-script.appimage.sh:** Experiment: always-on portable homes through an `appname.appimage.sh` wrapper that sets `HOME` and the XDG folders; dropped the same day *(Grok, per user direction)*
- **update-appimages.sh:** Experiment: one shared home for all apps, mounted with fuse-overlayfs (a new dependency), with symlinked theming; dropped the same day *(Grok, per user direction)*

### Changed
- **update-appimages.sh:** Generates each app's wrapper script itself (`generate_wrapper`) *(Grok, per user direction)*

### Removed
- **wrapper-script.appimage.sh:** Built into update-appimages.sh *(Grok, per user direction)*

---

## [2026-09-29]

### Changed
- **update-appimages.sh:** Flat layout: AppImages and their JSON metadata sit in `~/AppImages/`, icons in `.icons/` *(Claude, directed by user)*

### Removed
- **update-appimages.sh:** Per-app folders and the portable-HOME wrapper; desktop entries run the AppImage directly *(user decision)*

---

## [2026-09-18]

### Added
- **update-appimages.sh:** First version: scans `~/AppImages/*/` and hands every AppImage to the external AppImageUpdate tool *(Claude, directed by user)*
- **update-appimages.sh:** Own update logic: per-app subdirectories, `NAME.appimage.json` metadata and `.bak` backups *(Claude, directed by user)*
- **update-appimages.sh:** github / gitlab / static managers *(Claude, directed by user)*
- **update-appimages.sh:** Archive downloads (tar/zip containing an AppImage) *(Claude, directed by user)*
- **update-appimages.sh:** jsonfeed manager *(Claude, directed by user)*
- **update-appimages.sh:** Desktop entry + icon extraction from AppImage contents *(Claude, directed by user)*
- **update-appimages.sh:** Per-app portable HOME: the desktop entry runs each AppImage through an `AppName.appimage.sh` wrapper *(Claude, directed by user)*

### Changed
- **update-appimages.sh:** The static manager compares the HEAD request's `Content-Length` and `Last-Modified` with the saved values instead of downloading on every run *(Claude, directed by user)*

### Removed
- **update-appimages.sh:** The AppImageUpdate dependency *(Claude, directed by user)*
