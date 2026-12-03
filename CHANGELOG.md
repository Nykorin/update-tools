# Changelog

All notable changes to the update-tools scripts, one short line each. Dates are local time. The long entries up to 2026-12-03, with every detail, are in [CHANGELOG-old.md](CHANGELOG-old.md).

Contributors: user (design & direction), Claude (original scripts), Grok (modularization & later refactoring)

Each bullet starts with the file it touches. "both updaters" means `update-appimages.sh` and `update-apworlds.sh`.

## [2026-12-03]

### Added
- **CONTRIBUTING.md:** How to contribute: tests, code style, output, safety rules, changelog, Windows port *(Claude, directed by user)*
- **tests/:** A test suite, `tests/run-tests`: 85 offline tests, each in its own sandbox *(Claude, directed by user)*
- **lib/managers.sh, lib/net.sh:** A `forgejo` manager for Forgejo and Gitea projects (Codeberg, `git.es-de.org`) *(Claude, directed by user)*
- **lib/make.sh:** `make -o`/`--overwrite` replaces a cfg, keeping your own keys and what's installed *(Claude, directed by user)*
- **lib/make.sh:** `make` recognizes Forgejo and Gitea links and writes a `forgejo` cfg *(Claude, directed by user)*

### Changed
- **CHANGELOG.md, CHANGELOG-old.md, CONTRIBUTING.md:** One short line per entry; the long entries move to `CHANGELOG-old.md` *(Claude, directed by user)*
- **lib/main.sh, lib/modes.sh, lib/items.sh, lib/log.sh, lib/progress.sh:** `main.sh` split into `modes.sh`, `items.sh` and `log.sh` *(Claude, directed by user)*
- **lib/cli.sh, lib/help.sh:** The help moves to `help.sh` *(Claude, directed by user)*
- **lib/make.sh, lib/make-tui.sh, lib/managers/:** Guided make moves to `make-tui.sh`; link readers to their managers (`NAME_from_link`) *(Claude, directed by user)*
- **lib/modules/, lib/load.sh:** Mode modules move to `lib/modules/`; the AppImages module is split in three *(Claude, directed by user)*
- **lib/managers/:** `http_get`, shared by gitlab, forgejo and dirlist *(Claude, directed by user)*
- **lib/managers/github.sh, lib/managers/forgejo.sh:** `pick_release_asset`, the shared stable-first choice *(Claude, directed by user)*
- **lib/appimages.sh:** `icon_tests`, the shared icon file tests *(Claude, directed by user)*
- **lib/cli.sh, lib/appimages.sh, lib/make.sh:** `ask_yes` asks every `[y/N]` and `[Y/n]` question *(Claude, directed by user)*
- **lib/main.sh, lib/make.sh, lib/menu.sh:** `mode_dir` finds a mode's folder for every caller *(Claude, directed by user)*
- **lib/make.sh:** `make` starts with `start_run` and shows paths with `tilde` *(Claude, directed by user)*
- **lib/managers/, lib/managers.sh, lib/net.sh, lib/load.sh:** One file per manager in `lib/managers/` *(Claude, directed by user)*
- **windows/lib/managers/, windows/lib/managers.ps1, windows/lib/net.ps1, windows/lib/make.ps1:** One file per manager in `windows\lib\managers\`, as in bash *(Claude, directed by user)*
- **windows/lib/main.ps1, windows/lib/modes.ps1, windows/lib/items.ps1, windows/lib/menu.ps1:** `main.ps1` split into `modes.ps1` and `items.ps1`; `Get-ModeDir` *(Claude, directed by user)*
- **windows/lib/log.ps1, windows/lib/output.ps1, windows/lib/help.ps1, windows/update-tools.ps1:** The session log moves to `log.ps1`, the help to `help.ps1` *(Claude, directed by user)*
- **windows/lib/modules/:** `apworlds.ps1` and `isos.ps1` move to `windows\lib\modules\` *(Claude, directed by user)*

### Removed
- **lib/net.sh:** Folded into `common-manager.sh` (only the curl timeouts were left) *(Claude, directed by user)*

### Fixed
- **tests/test-cli.sh:** `test_help` couldn't tell `-h make` from the overview *(Claude)*
- **tests/test-isos.sh:** `test_iso_needs_a_checksum` checks the exact message *(Claude)*
- **tests/test-managers.sh:** A stale comment about a draft release *(Claude)*
- **tests/bin/curl, tests/test-managers.sh:** The curl stub read the terminal when no token was sent *(Claude)*

---

## [2026-11-24]

### Added
- **lib/make.sh:** Guided `update-tools make`, without a link, on a terminal with fzf *(Claude, directed by user)*
- **lib/appimages.sh, lib/cli.sh, lib/main.sh, README.md:** `-u` without a name picks AppImages to uninstall in fzf *(Claude, directed by user)*
- **lib/appimages.sh, lib/cli.sh, lib/main.sh, README.md:** `-u NAME` uninstalls an AppImage, its entry, icon and cfg *(Claude, directed by user)*
- **lib/appimages.sh, lib/main.sh, lib/run.sh, README.md:** The desktop database is refreshed after entries change *(Claude, directed by user)*
- **windows/lib/menu.ps1, windows/lib/main.ps1, windows/update-tools.ps1, windows/README.md:** The fzf menu, ported *(Claude, directed by user)*

### Changed
- **README.md:** Down to a short page; the documentation moves to the wiki *(Claude, directed by user)*
- **README.md, .github/ISSUE_TEMPLATE/:** Point to the port on the `windows` branch *(Claude, directed by user)*
- **lib/cli.sh, lib/main.sh, lib/appimages.sh, README.md:** `update-tools remove [NAME...]` replaces `-u` *(Claude, directed by user)*
- **lib/cli.sh, README.md:** `-h` is a short overview; `-h TOPIC` prints one part *(Claude, directed by user)*
- **update-tools, lib/, README.md:** `make-update-cfg` is now `update-tools make` *(Claude, directed by user)*
- **.github/ISSUE_TEMPLATE/:** The part is called "Writing a cfg (update-tools make)" *(Claude, directed by user)*
- **lib/appimages.sh:** Uninstalling several AppImages asks once *(Claude, directed by user)*
- **windows/update-tools.ps1, windows/lib/make.ps1, windows/lib/output.ps1, windows/README.md:** `make-update-cfg.ps1` is now `update-tools.ps1 make` *(Claude, directed by user)*
- **windows/update-tools.ps1, windows/README.md:** `-h` is a short overview; `-h TOPIC` prints one part *(Claude, directed by user)*

### Removed
- **windows/:** The PowerShell port moves to the `windows` branch *(Claude, directed by user)*
- **lib/cli.sh:** The `-u`/`--uninstall` option (replaced by `remove` the same day) *(Claude, directed by user)*
- **make-update-cfg:** The separate command; `update-tools make` replaces it *(Claude, directed by user)*
- **windows/make-update-cfg.ps1:** Replaced by `update-tools.ps1 make` *(Claude, directed by user)*

### Fixed
- **lib/make.sh:** `make` for an ISO logged every checksum file it tried *(Claude)*
- **lib/make.sh, lib/main.sh:** `make -h` and `make` usage errors wrote a session log *(Claude)*

---

## [2026-11-11]

### Added
- **.github/ISSUE_TEMPLATE/feature_request.yml:** A feature request form *(Claude, directed by user)*
- **.github/ISSUE_TEMPLATE/config.yml:** Blank issues are turned off *(Claude, directed by user)*
- **.github/ISSUE_TEMPLATE/bug_report.yml:** A bug report form *(Claude, directed by user)*
- **all modes, lib/, windows/, README.md:** Every run writes a session log; the newest 10 are kept *(Claude, directed by user)*
- **update-tools, lib/menu.sh, lib/main.sh, lib/load.sh, README.md:** An fzf menu without `-m`: pick kinds, check, then download *(Claude, directed by user)*

### Changed
- **README.md:** dirlist, dateprobe and jsonfeed cfgs are written by hand *(Claude, directed by user)*
- **lib/menu.sh:** The menu's check goes to the session log, not `check.log` *(Claude, directed by user)*
- **all modes, lib/main.sh, windows/lib/main.ps1:** After a GitHub rate limit, the item that hit it counts as not checked *(Claude, directed by user)*
- **README.md, windows/README.md:** Describe the one command with its menu and `-m` *(Claude, directed by user)*
- **lib/menu.sh, lib/main.sh, lib/progress.sh, README.md:** The download list shows each kind's summary and the log's path *(Claude, directed by user)*
- **update-tools, lib/cli.sh, lib/main.sh, make-update-cfg, README.md:** `-m MODE` picks what to update again *(Claude, directed by user)*

### Removed
- **update-appimages, update-apworlds, update-isos:** The per-kind commands; `update-tools -m` replaces them *(Claude, directed by user)*

### Fixed
- **make-update-cfg, windows/make-update-cfg.ps1:** An ambiguous asset pattern was written anyway; now nothing is *(Claude, directed by user)*

---

## [2026-11-08]

### Added
- **all modes, lib/main.sh, windows/lib/main.ps1, README.md:** Each mode ends with a summary of what was updated, found or failed *(Claude, directed by user)*

### Changed
- **windows/lib/main.ps1:** `Invoke-Item` is now `Invoke-UpdateItem` (it hid PowerShell's own cmdlet) *(Claude, directed by user)*
- **lib/, windows/lib/, README.md:** Stale comments fixed; a shellcheck and PSScriptAnalyzer pass *(Claude, directed by user)*
- **lib/appimages.sh, lib/run.sh:** Desktop entries are written read-only, so apps can't overwrite them *(Claude, directed by user)*

### Fixed
- **lib/run.sh:** ISOs didn't check for `jq` at start *(Claude)*
- **windows/:** `.ps1` files start with a UTF-8 BOM, so Windows PowerShell 5.1 can read them *(Claude)*

---

## [2026-11-07]

### Added
- **lib/appimages.sh, lib/cli.sh:** Your own desktop entry as `.cfg/NAME.desktop`, next to the cfg *(Claude, directed by user)*
- **lib/appimages.sh, lib/cfg.sh:** A `desktop_file` key for your own desktop entry (replaced the same day) *(Claude, directed by user)*
- **lib/cfg.sh:** `load_cfg` reads multi-line `KEY={ … }` values (removed the same day) *(Claude, directed by user)*
- **lib/appimages.sh, lib/cfg.sh:** An `install_name` key: install an AppImage under another name *(Claude, directed by user)*

### Changed
- **all modes, lib/, make-update-cfg, windows/, README.md:** Everything of the scripts' own goes in `.update-tools/` (`db/`, `icons/`, `tmp/`) *(Claude, directed by user)*
- **windows/lib/cfg.ps1, windows/lib/main.ps1, windows/update-tools.ps1, windows/make-update-cfg.ps1:** The Windows port reads and writes the same JSON cfgs *(Claude, directed by user)*
- **lib/cfg.sh, lib/main.sh, lib/appimages.sh, lib/cli.sh, make-update-cfg, README.md:** Item cfgs are JSON (`NAME.json`), read and written with `jq` *(Claude, directed by user)*

### Removed
- **lib/cfg.sh:** `update_cfg` and multi-line values *(Claude, directed by user)*

### Fixed
- **lib/appimages.sh:** A path with a space broke a desktop entry's `Exec` line *(Claude)*

---

## [2026-11-06]

### Added
- **lib/progress.sh, lib/main.sh, lib/cli.sh, make-update-cfg:** Colours on a terminal, as in system-update *(Claude, directed by user)*
- **update-appimages, update-apworlds, update-isos:** One command per mode *(Claude, directed by user)*

### Changed
- **update-tools, lib/main.sh, lib/cli.sh:** `update-tools` runs all three; `-m` is gone *(Claude, directed by user)*
- **make-update-cfg:** Its closing hint names the mode's command *(Claude, directed by user)*
- **README.md, windows/README.md:** The new commands and `make-update-cfg`'s options *(Claude, directed by user)*
- **make-update-cfg, windows/make-update-cfg.ps1:** `-m`, `-u`, `-l` and `-p`, like update-tools *(Claude, directed by user)*

---

## [2026-11-04]

### Added
- **lib/cfg.sh, lib/appimages.sh:** An `icon_name` key, for a theme that names the app's icon differently *(Claude, directed by user)*

### Changed
- **lib/appimages.sh:** Desktop entries name their icon, so the icon theme supplies it *(Claude, directed by user)*

---

## [2026-10-22]

### Added
- **.gitignore:** `CLAUDE.md` stays local, removed from every commit *(Claude, directed by user)*
- **LICENSE:** The MIT License *(Claude, directed by user)*
- **windows/make-update-cfg.ps1:** The PowerShell port of `make-update-cfg` *(Claude, directed by user)*
- **lib/cfg.sh, lib/main.sh, lib/cli.sh, windows/:** `skip_checked` and `skip_hours` settings for skipping recent checks *(Claude, directed by user)*
- **windows/:** A PowerShell port of the worlds and ISO modes *(Claude, directed by user)*
- **windows/README.md:** Setup and usage on Windows *(Claude, directed by user)*
- **README.md (portable-home branch):** What the portable-home experiment was *(Claude, directed by user)*
- **README.md:** A notice that the code was written mostly by AI *(Claude, directed by user)*
- **README.md:** What the tool does, how to install and use it, and the cfg format *(Claude, directed by user)*
- **lib/cfg.sh, lib/main.sh, make-update-cfg:** Each mode's folder comes from a settings file *(Claude, directed by user)*

### Changed
- **README.md, windows/README.md:** A License section *(Claude, directed by user)*
- **windows/lib/output.ps1:** `$script:Quiet` silences `Say` during checksum lookups *(Claude, directed by user)*
- **windows/README.md, CLAUDE.md:** `make-update-cfg.ps1` and its one difference *(Claude, directed by user)*
- **all modes, windows/:** The settings file is `update-tools.cfg` (was `update-paths.cfg`) *(Claude, directed by user)*
- **lib/cfg.sh, windows/lib/cfg.ps1:** `last_checked` includes the time *(Claude, directed by user)*
- **lib/main.sh, windows/lib/main.ps1:** "already checked today" is now "already checked N h ago" *(Claude, directed by user)*
- **README.md, windows/README.md, CLAUDE.md:** The settings file and its keys *(Claude, directed by user)*
- **README.md, CLAUDE.md:** Point to the Windows port *(Claude, directed by user)*
- **lib/cli.sh:** The help lists the folders the settings set *(Claude, directed by user)*
- **lib/cfg.sh:** `load_cfg FILE [KEY…]` takes the keys a file may set *(Claude, directed by user)*
- **README.md, CLAUDE.md:** The settings file instead of the author's folders *(Claude, directed by user)*
- **git history:** The `portable-home` branch in the order its versions were made *(Claude, directed by user)*

### Removed
- **lib/main.sh, lib/cli.sh:** The author's folders as built-in defaults *(Claude, directed by user)*

---

## [2026-10-21]

### Added
- **make-update-cfg:** A command that writes a new item's cfg from a link *(Claude, directed by user)*
- **CLAUDE.md:** A symlink to `make-update-cfg` *(Claude, directed by user)*
- **git history:** History rebuilt back to the first AppImage script *(Claude, directed by user)*

### Changed
- **CLAUDE.md:** Trimmed by about 14%; stale lines fixed *(Claude, directed by user)*
- **CLAUDE.md:** The earlier ISO attempts are only in `update-tools (old)` *(Claude, directed by user)*
- **git history:** Every commit message lists its changes in this file's format *(Claude, directed by user)*
- **CHANGELOG.md:** Rebuilt from the commit history *(Claude, directed by user)*
- **CLAUDE.md:** Commit messages follow the changelog's format *(Claude, directed by user)*

### Fixed
- **lib/apworlds.sh:** A world with an `.apworld` inside its module folder was taken for a bundle *(Claude, directed by user)*
- **make-update-cfg:** Obsidian got a pattern that also took its ARM build *(Claude, directed by user)*
- **lib/files.sh, lib/main.sh, lib/run.sh:** Ctrl+C after a renamed update left two files for one world *(Claude, directed by user)*
- **lib/cfg.sh:** A cfg with Windows line endings failed *(Claude, directed by user)*
- **lib/cli.sh:** `--root=` with nothing after it was accepted *(Claude, directed by user)*
- **lib/isos.sh:** A killed run's `.NAME.part` download wasn't cleared *(Claude, directed by user)*

---

## [2026-10-16]

### Added
- **lib/managers.sh:** `|` alternatives in `repo_filename` (replaced the same day) *(Claude, directed by user)*
- **lib/managers.sh, lib/cfg.sh:** A `repo_regex` key, for what a glob can't say *(Claude, directed by user)*

### Changed
- **lib/appimages.sh:** Desktop entries name their icon (reverted the same day) *(Claude, directed by user)*
- **lib/main.sh, lib/cli.sh:** `-f` also rebuilds an up-to-date AppImage's desktop entry *(Claude, directed by user)*
- **CLAUDE.md:** "Known open items" lists the bugs found in a full check *(Claude, directed by user)*
- **lib/\*.sh:** Comments cleaned up and wrapped at 80 columns *(Claude, directed by user)*

### Removed
- **lib/managers.sh:** The `|` alternatives, replaced by `repo_regex` *(Claude, directed by user)*
- **lib/appimages.sh:** The `~/AppImages/.icons/` folder *(Claude, directed by user)*
- **lib/appimages.sh:** The icon-theme lookup, reverted *(Claude, directed by user)*
- **lib/isos.sh, lib/cli.sh:** Two pass-through functions *(Claude, directed by user)*
- **lib/files.sh, lib/appimages.sh, lib/apworlds.sh:** Two extract functions merged into `extract` *(Claude, directed by user)*

### Fixed
- **lib/appimages.sh:** An AppImage's icon was extracted only once *(Claude, directed by user)*
- **lib/managers.sh:** A static URL landing on another file of the same size was up to date *(Claude)*

---

## [2026-10-14]

### Added
- **lib/update-tools:** One `main` and `run_items` for all three updaters *(Claude, directed by user)*
- **CLAUDE.md:** The project is a git repository *(Claude, directed by user)*
- **CLAUDE.md:** Every change is committed as soon as it's checked *(Claude, directed by user)*
- **update-tools:** One command for everything, with `-m` *(Claude, directed by user)*

### Changed
- **update-isos.sh:** ISO cfgs live in `_ISO/.cfg/`, with a `folder` key *(Claude, directed by user)*
- **all scripts:** One shared `start_run` *(Claude, directed by user)*
- **all scripts:** Required commands in one `require_cmds` *(Claude, directed by user)*
- **all scripts:** The item folder is `dir`, the ISO root `ISO_DIR` *(Claude, directed by user)*
- **all scripts:** `process_item` declares its own variables *(Claude, directed by user)*
- **common.sh, update-isos.sh:** A shared `static_head` *(Claude, directed by user)*
- **common.sh, update-isos.sh:** The ISO managers move into `common.sh` *(Claude, directed by user)*
- **common.sh, update-isos.sh:** Static versions are `static-SIZE-ETAG-NAME` *(Claude, directed by user)*
- **all scripts:** Each updater's settings in one `item_settings` *(Claude, directed by user)*
- **update-appimages.sh:** A GitHub rate limit stops the run *(Claude, directed by user)*
- **all scripts:** One `shown_version` helper for the version shown *(Claude, directed by user)*
- **all scripts:** The shared `process_item` steps use the same lines *(Claude, directed by user)*
- **all scripts:** The same names for the move into place *(Claude, directed by user)*
- **all scripts:** The old version is set aside in `.tmp/` during an install *(Claude, directed by user)*
- **all scripts:** The installed file's mode is one setting, `ITEM_MODE` *(Claude, directed by user)*
- **CLAUDE.md:** How to read Archipelago's "Failed World Loads" *(Claude, directed by user)*
- **all scripts:** One `pick_name` helper chooses the install name *(Claude, directed by user)*
- **update-isos.sh:** ISOs find the latest version like the other two, with any manager *(Claude, directed by user)*
- **update-isos.sh:** `iso_hash` and `checksum_file` are set where they're produced *(Claude, directed by user)*
- **all scripts:** One "up to date" step for all three *(Claude, directed by user)*
- **all scripts:** One `cleanup` EXIT trap in `common.sh` *(Claude, directed by user)*
- **common.sh, all scripts:** `common.sh` split into `lib/` files, loaded by `lib/load.sh` *(Claude, directed by user)*
- **lib/main.sh, lib/appimages.sh, lib/apworlds.sh, lib/isos.sh:** One `process_item` for every mode, with hooks *(Claude, directed by user)*
- **lib/main.sh:** `-m all` no longer suggests `-r DIR` *(Claude, directed by user)*

### Removed
- **update-isos.sh:** `ISO_ROOT` from the environment *(user)*
- **update-appimages.sh:** A no-op re-set of `installed_file` *(Claude, directed by user)*
- **update-isos.sh:** Clearing `tmp_download` after each use *(Claude, directed by user)*
- **update-appimages.sh, update-apworlds.sh, common.sh:** Archiving to `.old/` *(Claude, directed by user)*
- **update-apworlds.sh, common.sh:** Renaming worlds after their module folder *(Claude, directed by user)*
- **common.sh, progress.sh:** The fallback stubs; `progress.sh` is required *(Claude, directed by user)*
- **update-appimages.sh, update-apworlds.sh, update-isos.sh:** The three commands; `update-tools -m` replaces them *(Claude, directed by user)*

### Fixed
- **progress.sh:** Ctrl+C left `curl_run`'s log in `/tmp` *(Claude)*
- **update-isos.sh:** Static ISOs asked for the size twice *(Claude)*
- **update-isos.sh:** A failed move into place deleted the old ISO *(Claude)*
- **update-apworlds.sh:** A failed move into place still saved the cfg *(Claude)*
- **common.sh:** Ctrl+C in `-d` mode left `timed`'s files in `/tmp` *(Claude)*
- **common.sh:** `shown_version` hid a name the version merely contained *(Claude)*
- **update-appimages.sh, update-apworlds.sh:** A missing file with nothing newer downloaded from an empty URL *(Claude)*
- **common.sh:** A failing mirror made dirlist offer an older release *(Claude)*
- **common.sh:** `sort_newest` read `%20` as a version number *(Claude)*
- **update-isos.sh:** An empty name in "no checksum file matches" *(Claude)*

---

## [2026-10-13]

### Added
- **update-isos.sh:** A new updater for the ISOs on a Ventoy drive *(Claude, directed by user)*
- **update-isos.sh:** `dirlist`, `static` and `dateprobe` managers *(Claude, directed by user)*
- **common.sh:** `load_cfg` clears the ISO cfg keys between items *(Claude, directed by user)*
- **update-isos.sh:** `-r`/`--root DIR` *(Claude, directed by user)*
- **all scripts:** `-d`/`--debug` decision trace *(Claude, directed by user)*
- **all scripts:** Timings in debug mode *(Claude, directed by user)*
- **update-appimages.sh:** First installs *(Claude, directed by user)*
- **update-appimages.sh, update-apworlds.sh:** `-c`/`--check` *(Claude, directed by user)*
- **all scripts:** `-h`/`--help`, `-r` everywhere, and one `parse_flags` *(Claude, directed by user)*

### Changed
- **CLAUDE.md:** `original-update-isos scripts/` is reference only *(Claude, directed by user)*
- **common.sh, progress.sh:** Moved into `lib/` *(user)*
- **all scripts:** The project and its symlinks move *(user; symlinks by Claude, directed by user)*
- **all scripts:** The per-item loop is a `process_item` function *(Claude, directed by user)*
- **update-appimages.sh:** AppImages keep their upstream name *(Claude, directed by user)*
- **update-isos.sh:** `current_file` is now `installed_file` *(Claude, directed by user)*
- **all scripts:** One shared `find_installed` *(Claude, directed by user)*
- **update-appimages.sh, update-isos.sh:** The installed file's path is `installed_path` *(Claude, directed by user)*
- **all scripts:** Every cfg write goes through `save_update_metadata` *(Claude, directed by user)*
- **update-isos.sh:** The check flag is `-c` (was `-n`) *(Claude, directed by user)*
- **all scripts:** The three `process_item` functions follow the same steps *(Claude, directed by user)*
- **all scripts:** The staged download is `tmp_download` everywhere *(Claude, directed by user)*
- **all scripts:** Staged files use fixed names; new AppImages are mode `755` *(Claude, directed by user)*
- **update-appimages.sh, update-apworlds.sh:** The item name is `name` everywhere *(Claude, directed by user)*
- **update-appimages.sh, update-apworlds.sh:** The item folder is `dir` everywhere *(Claude, directed by user)*
- **all scripts:** One shared `usage` *(Claude, directed by user)*

### Removed
- **update-appimages.sh:** The fallback to an AppImage named after its cfg *(Claude, directed by user)*
- **update-apworlds.sh:** `WORLDS_DIR` from the environment *(Claude, directed by user)*

### Fixed
- **all scripts:** shellcheck-clean *(Claude, directed by user)*
- **update-appimages.sh:** An HTTP error page could be installed as the AppImage *(Claude)*
- **common.sh:** Releases past GitHub's first 100 couldn't be found *(Claude, directed by user)*
- **common.sh:** GitLab assets took the URL's last part as their name *(Claude)*
- **update-apworlds.sh:** A world could be installed without the `.apworld` extension *(Claude)*
- **common.sh:** Any `key=value` in a cfg was set as a variable *(Claude)*
- **common.sh:** A missing cfg key aborted the whole run *(Claude)*
- **all scripts:** Network requests had no timeouts *(Claude)*
- **common.sh:** Renamed GitHub repos failed *(Claude)*
- **common.sh:** A failed HEAD request went on to a doomed download *(Claude)*
- **update-isos.sh:** A `-r` path with a hidden folder found no cfgs *(Claude)*
- **all scripts:** A run with no cfgs printed nothing *(Claude)*
- **update-isos.sh:** Nobara warned on every run once its build was gone *(Claude)*
- **update-isos.sh:** An absolute `checksum` URL had to start with `http` *(Claude)*
- **update-appimages.sh:** Downloads went through RAM-backed `/tmp` *(Claude)*
- **update-appimages.sh, update-apworlds.sh:** Ctrl+C left staged downloads behind *(Claude)*
- **common.sh:** A GitLab `repo_url` ending in `/` or `.git` gave a 404 *(Claude)*
- **common.sh:** `repo_filename` wasn't a proper glob *(Claude)*
- **common.sh:** Static items without `Content-Length` re-downloaded every run *(Claude)*
- **common.sh:** A bash 5.3 rounding bug broke debug timings *(Claude)*

---

## [2026-10-12]

### Added
- **update-appimages.sh:** A two-line live status block with a progress bar *(Claude, directed by user; moved by Grok)*
- **update-appimages.sh:** An optional GitHub token, never on a command line *(Claude, directed by user; moved by Grok)*
- **update-appimages.sh:** GitHub request-limit tracking *(Claude, directed by user; moved by Grok)*
- **all scripts:** Modular layout: `common.sh`, `progress.sh`, two updaters *(Grok)*
- **common.sh:** Created as the shared library for both updaters *(Grok)*
- **common.sh:** Shared GitHub token support *(Grok)*
- **common.sh:** GitHub API rate-limit tracking and end-of-run summary *(Grok)*
- **common.sh:** `allow_prereleases=auto|false|true` *(Grok; logic originated in apworlds script by Claude)*
- **common.sh:** `resolve_latest_asset` and `is_up_to_date` for all managers *(Grok)*
- **common.sh:** `save_update_metadata` *(Grok)*
- **common.sh:** `extract_archive` and `extract_member` *(Grok)*
- **common.sh:** `require_cmds` *(Grok)*
- **common.sh:** `backup_file` *(Grok)*
- **common.sh:** Fallback stubs for the progress UI *(Grok)*
- **progress.sh:** The live status block, optional *(Grok)*
- **progress.sh:** `say` / `status` / `status_final` / `commit_final` *(Grok)*
- **progress.sh:** curl progress-bar takeover and handback *(Grok)*
- **update-apworlds.sh:** Ported into the modular framework *(Grok)*
- **update-apworlds.sh:** `extract_member` for bundles *(Grok)*
- **both updaters:** Daily skip and `-f`/`--force` *(Grok; ported from apworlds)*
- **both updaters:** `main()` entry points *(Grok)*
- **common.sh:** Each GitHub repo's release list is fetched once per run *(Claude, directed by user)*
- **update-apworlds.sh:** A GitHub rate limit stops the run *(Claude, directed by user)*
- **common.sh, both updaters:** GitHub ETags: an unchanged release list is a free 304 *(Claude, directed by user)*

### Changed
- **update-appimages.sh:** A thin script sourcing `common.sh` and `progress.sh` *(Grok)*
- **update-appimages.sh:** GitHub assets searched in the full release list *(Grok)*
- **update-apworlds.sh:** Uses the shared helpers *(Grok)*
- **update-apworlds.sh:** Keeps its world-specific logic *(Claude original; kept by Grok)*
- **common.sh:** One shared token path *(Grok, per user direction)*
- **CLAUDE.md:** Known open items after testing against live servers *(Claude, directed by user)*

### Removed
- **both updaters:** Per-script GitHub token paths *(Grok)*

### Fixed
- **update-appimages.sh:** A static app re-downloaded on every run *(Claude)*
- **update-appimages.sh:** Icon-theme icons could pick a 16x16 *(Claude)*
- **update-appimages.sh:** A missing desktop entry is recreated on a skipped run *(Claude)*
- **update-appimages.sh:** The 󰴚 desktop-entry wording restored *(Claude)*
- **update-appimages.sh, common.sh:** Warnings name the app again *(Claude)*
- **update-apworlds.sh:** Warnings name the world *(Claude, directed by user)*
- **update-apworlds.sh:** Bundle zips were never extracted *(Claude)*
- **common.sh:** Static downloads failed on signed redirect URLs *(Claude)*
- **common.sh:** GitHub lookups saw only 30 releases; now 100 *(Claude, directed by user)*
- **common.sh:** GitHub errors are reported as such *(Claude)*
- **update-apworlds.sh:** A bundle's file list overwrote the status block *(Claude)*
- **progress.sh, both updaters:** A failed download left a stray status line *(Claude)*
- **update-appimages.sh:** A fresh HOME without `~/.local/share/applications` failed *(Claude)*
- **common.sh:** GitLab errors are reported; a 429 skips only GitLab items *(Claude)*
- **common.sh, both updaters:** Rolling GitHub releases never updated; asset digests compared *(Claude, directed by user)*

---

## [2026-10-08]

### Added
- **update-apworlds.sh:** Adapted from the AppImage script for Archipelago worlds *(Claude, directed by user)*
- **update-apworlds.sh:** `install_name` and module-folder validation *(Claude, directed by user)*
- **update-apworlds.sh:** `allow_prereleases`, and several worlds per repo *(Claude, directed by user)*
- **update-apworlds.sh:** Staged downloads, checked as zips before replacing *(Claude, directed by user)*
- **update-apworlds.sh:** Per-URL JSON caching *(Claude, directed by user)*
- **make-apworld-cfgs.sh:** Creates an empty `.cfg` for every installed world *(Claude, directed by user)*
- **update-apworlds.sh:** Daily `last_checked` skip *(Claude, directed by user; later ported to AppImages by Grok)*
- **update-apworlds.sh:** `-f`/`--force` *(Claude, directed by user)*
- **update-apworlds.sh:** Early exit on a GitHub rate limit *(Claude, directed by user)*
- **update-apworlds.sh:** Bundle zips (`unbundle_apworld`) *(Claude, directed by user)*

### Changed
- **update-apworlds.sh:** Bundle member names escaped in pure bash *(Claude)*

### Fixed
- **update-apworlds.sh:** `update_cfg` glued a key onto a last line without a newline *(Claude)*
- **update-apworlds.sh:** Static headers joined onto one line *(Claude)*
- **update-apworlds.sh:** The release cache was lost in a subshell *(Claude)*

---

## [2026-10-07]

### Added
- **update-appimages.sh:** A safe config loader that never runs `.cfg` files *(Claude)*

### Changed
- **update-appimages.sh:** Metadata in `key=value` `.cfg` files instead of JSON *(Grok, per user direction)*
- **update-appimages.sh:** Configs live in `.cfg/` *(Grok, per user direction)*
- **update-appimages.sh:** Desktop entries only created when missing on "up to date" runs *(Grok)*
- **update-appimages.sh:** Simpler "up to date" handling, `ensure_desktop_entry` *(Grok / Claude, directed by user)*
- **update-appimages.sh:** The static HEAD request and redirect are one `curl` call *(Grok)*

### Removed
- **update-appimages.sh:** The `python3` dependency *(Grok)*
- **update-appimages.sh:** `jq` for config files *(Grok)*

### Fixed
- **update-appimages.sh:** Values with spaces quoted in `.cfg` files *(Grok)*
- **update-appimages.sh:** `sed` escaping for `\`, `&` and `|` *(Claude)*
- **update-appimages.sh:** Redundant subshells and pipes removed *(Grok)*

---

## [2026-10-06]

### Changed
- **update-appimages.sh:** Backups go to `.old/` *(Grok, per user direction)*
- **update-appimages.sh:** The icon search is an ordered tier list *(Claude, directed by user)*

### Fixed
- **update-appimages.sh:** Static redirects resolved before naming the asset *(Grok / Claude)*

---

## [2026-10-04]

### Added
- **update-appimages.sh:** Experiment: a shared home for all apps; dropped the same day *(Grok, per user direction)*
- **update-appimages.sh, wrapper-script.appimage.sh:** Experiment: portable homes through a wrapper; dropped the same day *(Grok, per user direction)*
- **update-appimages.sh:** Experiment: a shared home mounted with fuse-overlayfs; dropped the same day *(Grok, per user direction)*

### Changed
- **update-appimages.sh:** Generates each app's wrapper itself *(Grok, per user direction)*

### Removed
- **wrapper-script.appimage.sh:** Built into update-appimages.sh *(Grok, per user direction)*

---

## [2026-09-29]

### Changed
- **update-appimages.sh:** Flat layout in `~/AppImages/` *(Claude, directed by user)*

### Removed
- **update-appimages.sh:** Per-app folders and the portable-HOME wrapper *(user decision)*

---

## [2026-09-18]

### Added
- **update-appimages.sh:** First version, using AppImageUpdate *(Claude, directed by user)*
- **update-appimages.sh:** Own update logic, with JSON metadata and backups *(Claude, directed by user)*
- **update-appimages.sh:** github / gitlab / static managers *(Claude, directed by user)*
- **update-appimages.sh:** Archive downloads *(Claude, directed by user)*
- **update-appimages.sh:** jsonfeed manager *(Claude, directed by user)*
- **update-appimages.sh:** Desktop entry and icon extraction *(Claude, directed by user)*
- **update-appimages.sh:** Per-app portable HOME through a wrapper *(Claude, directed by user)*

### Changed
- **update-appimages.sh:** The static manager compares `Content-Length` and `Last-Modified` *(Claude, directed by user)*

### Removed
- **update-appimages.sh:** The AppImageUpdate dependency *(Claude, directed by user)*
