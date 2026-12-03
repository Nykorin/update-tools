# Contributing

Thanks for helping. update-tools is a small bash project; these are the rules it keeps to, so a change fits in and doesn't break what people rely on.

## Before you start

- **Bugs and ideas:** open an issue with the [bug report](.github/ISSUE_TEMPLATE/bug_report.yml) or [feature request](.github/ISSUE_TEMPLATE/feature_request.yml) form. For a bug, the session log (`~/.cache/update-tools/session-*.log`) or a run with `-d` helps most; remove tokens and private paths first.
- **One change per pull request.** A fix and an unrelated cleanup go in separate PRs.
- The source layout is described on the wiki's [Development](https://github.com/Nykorin/update-tools/wiki/Development) page.

## Tests

```sh
tests/run-tests                  # every test (about 20 s)
tests/run-tests 'test_make_*'    # only some, by name
```

- Run the suite before you open a PR, and add a test for new behaviour or a fixed bug: a `test_NAME` function in one of `tests/test-*.sh`, using the helpers in `tests/lib.sh` (`ut`, `assert_out`, `assert_json`, `fake_appimage` …).
- The suite needs bash, jq, curl and python3; tests that need fzf, unzip or shellcheck are skipped without them.
- Every test runs in a sandbox with its own `HOME`, and nothing goes to the internet. When you try a change by hand, do the same: use a throwaway `HOME` (`-r` alone isn't enough: desktop entries go to `~/.local/share/applications`), never your real AppImages, worlds or ISOs. `-c` (check only) is safe anywhere.
- Anything that changes what's printed needs checking three ways: on a terminal, with the output redirected (no escape codes allowed there), and with `-f`.

## Code style

- Bash 4.3+, with `set -uo pipefail`, and **shellcheck-clean** (`test_lint` runs it).
- Declare variables `local`, quote every expansion, no `eval`.
- Fewer processes where it stays readable: parameter expansion over `basename` or a simple `sed`, here-strings over `echo x |`.
- Keep it DRY: shared code in the `lib/` file it belongs to, a mode's own code in its module in `lib/modules/`, each manager in `lib/managers/`.
- Comments say *why*, not what, and stay short.
- A missing cfg key must never abort the run under `set -u`: check required keys with `require_keys`, which skips the item with a message.

## Output

- Status text goes through the progress API, never `echo` (which is only for usage errors on stderr):
  - `say`: a permanent line, for warnings and errors. It names the item (`${PROGRESS_LABEL:-}` in shared code): `⚠ NAME: could not resolve download URL, skipping`.
  - `status`: the transient line under the item's name: `⬆ updating`, `🔍 verifying NAME`.
  - `status_final`: the item's result: `✓ up to date (…)`, `✓ updated to …`.
  - `debug`: a decision-trace line, shown with `-d`. Add one wherever the code decides something.
- Never call `say` or `debug` inside `$(...)`: the line would end up in the variable.
- Never put colour codes in the strings passed to them; colours are added on a terminal only.
- Don't reword existing messages without a reason: people search their logs for them.

## Safety rules

These are what make it safe to run on real files; a PR that weakens one won't be merged.

- `-c` downloads and writes nothing: no file, folder, desktop entry, icon or cfg change (not even `last_checked`).
- No half-written file is ever visible: downloads are staged under `.update-tools/tmp/` (or a hidden `.part` file for ISOs) and moved into place; the old version is set aside only after the download is validated, and comes back if the install fails or is interrupted.
- The cfg is saved last, and only after a successful check or install.
- Every `curl` has a timeout (`CURL_META` or `CURL_DL`), and downloads use `curl -f`, so an HTTP error page is never installed.
- The GitHub token goes only to api.github.com, on stdin, never on a command line or in a log.
- ISOs are always checksum-verified before they replace anything.

## Cfg keys

- Cfgs are JSON, read only through `load_item` and written only through `save_state`.
- A new key users write goes into `ITEM_KEYS`; a key the scripts write goes into `SAVE_KEYS` (both in `lib/cfg.sh`). Document it on the wiki's [Cfg reference](https://github.com/Nykorin/update-tools/wiki/Cfg-reference).

## Changelog

Every change adds its entry to `CHANGELOG.md`, newest date first:

```markdown
## [YYYY-MM-DD]

### Added
- **lib/managers/github.sh:** what changed, in one short line *(your name)*
```

- One short line per entry; the details go in the code, the docs and the PR.
- Subsections in this order: `### Added`, `### Changed`, `### Removed`, `### Fixed`.
- Each bullet names every file it touches (`**update-tools:**` for the command itself, `**all modes:**` for a change to every mode).
- Don't reword old entries.
- Commit messages use the same shape: a subject line, then the commit's changelog bullets under the same headings.

## Documentation

The README is kept short; the documentation is the [wiki](https://github.com/Nykorin/update-tools/wiki). A wiki can't take pull requests, so if your change affects how something is used, say in the PR what the wiki should say, and it will be updated with the merge.

## The Windows port

A PowerShell port of the worlds and ISO modes lives on the [`windows`](https://github.com/Nykorin/update-tools/tree/windows/windows) branch; `main` is the Linux version. A change to shared behaviour (cfg keys, managers, messages, the worlds or ISO modes) should be made there too, or noted in the PR so it can be. Port code must:

- run in both Windows PowerShell 5.1 and PowerShell 7 (no `??`, `?:` or `&&`);
- start every `.ps1` file with a UTF-8 BOM;
- write cfgs byte-identical to the bash version's.
