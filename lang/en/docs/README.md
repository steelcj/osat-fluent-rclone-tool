# osat-fluent-rclone-tool

Version: 0.1.5
Status: Draft
Style Guide: style-guide--technical-documentation-for-technologists-v0.2.0
Pattern: osat-fluent--archetype-5--self-contained-binary-v0-1-1

## Documentation index

- [Repository README](../../../README.md)
- [Changelog](../../../CHANGELOG.md)
- [Roadmap](../../../ROADMAP.md)

### Guides

- [commit-and-versioning-workflow-v0-2-2](guides/commit-and-versioning-workflow-v0-2-2.md)
- [commit-and-versioning-workflow-v0-3-0](guides/devops/commit-and-versioning-workflow-v0-3-0.md)
- [file-fairy-usage-v0-1-1](guides/file-fairy/file-fairy-usage-v0-1-1.md)
- [osat-fluent-rclone-tool-commit-and-versioning-workflow](guides/osat-fluent-rclone-tool-commit-and-versioning-workflow.md)
- [rclone-home-directory-backup-v0.1.1](guides/rclone/rclone-home-directory-backup-v0.1.1.md)
- [rclone-home-directory-backup-v0.1.2](guides/rclone/rclone-home-directory-backup-v0.1.2.md)
- [cut-and-publish-a-release](guides/releases/cut-and-publish-a-release.md)
- [uc-repo-versioning-instructions](guides/releases/uc-repo-versioning-instructions.md)
- [syncing-systems-files-by-date-of-modification-using-rclone](guides/syncing-systems-files-by-date-of-modification-using-rclone.md)
- [using-Includes-an-excludes-with-rclone-v0-1-0](guides/using-Includes-an-excludes-with-rclone-v0-1-0.md)
- [using-Includes-an-excludes-with-rclone-v0-1-3](guides/using-Includes-an-excludes-with-rclone-v0-1-3.md)

### Automa

- [collaboration--energy-conservation-in-ai-collaborations-v0-2-0](automa/ai-collaboration/defaults/collaboration--energy-conservation-in-ai-collaborations-v0-2-0.md)
- [license-block--agpl-3-0-or-later](automa/licenses/license-block--agpl-3-0-or-later.md)
- [license-block--code-and-code-docs--gpl-3-0-or-later](automa/licenses/license-block--code-and-code-docs--gpl-3-0-or-later.md)
- [license-block--content-cc-by-4-0](automa/licenses/license-block--content-cc-by-4-0.md)
- [markdown--apa-7-citations-using-citation-anchor-pairs-v0-1-0](automa/markdown/defaults/markdown--apa-7-citations-using-citation-anchor-pairs-v0-1-0.md)
- [markdown--license-statement-templates-v0-3-1](automa/markdown/defaults/markdown--license-statement-templates-v0-3-1.md)
- [markdown--no-hard-line-wraps-v0-1-0](automa/markdown/defaults/markdown--no-hard-line-wraps-v0-1-0.md)
- [markdown--no-heading-numbers-v0-4-1](automa/markdown/defaults/markdown--no-heading-numbers-v0-4-1.md)
- [markdown--no-horizontal-rules-v0-3-1](automa/markdown/defaults/markdown--no-horizontal-rules-v0-3-1.md)
- [markdown--use-commas-not-em-dashes-v0-3-1](automa/markdown/defaults/markdown--use-commas-not-em-dashes-v0-3-1.md)

### Frequently asked questions

- [OSAT Fluent FAQ](osat-fluent-faq-v0-3-1.md)

## Description

An OSAT Fluent manager for [rclone](https://rclone.org/). Installs rclone for the current user without elevation, verifies every download against the published SHA-256 checksums (including rclone's PGP-clearsigned `SHA256SUMS`), archives a verified copy locally so a version already installed once can be restored without a network request, and renders a platform-native wrapper, including full `.cmd` and `.ps1` wrappers on Windows, so the installed version runs from anywhere on PATH.

Follows the [OSAT Fluent Archetype 5 pattern](https://github.com/steelcj/osat-fluent) for self-contained binaries distributed via GitHub Releases.

## Naming

This repository is named `osat-fluent-rclone-tool`, not `osat-fluent-rclone-manager`, even though `install-rclone.py` is described below as a manager rather than an installer. These are two different naming decisions. The repository suffix, `-tool`, names what kind of thing this repository is: one packaged tool in the OSAT (OS-Agnostic Tools) collection, consistent with every other repository in the collection. `manager` describes what the script inside it does: it installs, but it also detects drift, restores from a local archive, and leaves prior versions in place for rollback, more than the word "installer" alone implies. The script's filename stays `install-rclone.py`, since running it for the first time is, in fact, an install; the broader behaviour is described in prose, here and in code comments, rather than in the filename.

This repository's own management directories are named `rclone-tool`, not `rclone`, so they never collide with rclone's own configuration directory at `~/.config/rclone/rclone.conf`. See `osat--user-space-installation-specification` section 10.7 for the full rationale; this repository is the worked example that section is built on.

## Requirements

- Python 3.8 or later (standard library only; no packages to install)
- Network access to `api.github.com` and `github.com`, on first install for a given version, or after the local archive for that version is removed

### Supported platforms

| OS | Architectures |
|---|---|
| Linux | amd64, arm64, arm-v6, arm-v7, arm, 386, mips, mipsle |
| macOS | amd64, arm64 |
| FreeBSD | amd64, arm-v6, arm-v7, arm, 386 |
| NetBSD | amd64, arm-v6, arm-v7, arm, 386 |
| OpenBSD | amd64, 386 |
| Solaris | amd64 |
| Windows | amd64, arm64, 386 |

Any unlisted `(OS, architecture)` combination fails with an explicit message directing to [ROADMAP.md](../../../ROADMAP.md).

## Install

Move into your project directory for OSAT Fluent installers:

```bash
cd ~/Documents/areas/development/
```

Clone the repository and run the manager:

```bash
git clone https://github.com/steelcj/osat-fluent-rclone-tool.git
cd osat-fluent-rclone-tool
python3 install-rclone.py
rclone version
```

On Linux and macOS, `~/.local/bin` is added to `PATH` automatically at next login on most distributions. If `rclone` is not found immediately, open a new terminal or run:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

On Windows, the manager advises the PowerShell command to add `%LOCALAPPDATA%\Programs` to the user `PATH` if it is not already there.

## Confirmation

```bash
which rclone
```

### Output example:

```bash
/home/initial/.local/bin/rclone
```

### Wrapper content example

```bash
cat `which rclone`
```

output example

```bash
#!/bin/sh
# rclone — rendered by install-rclone.py; do not edit by hand
_cfg="${XDG_CONFIG_HOME:-$HOME/.config}/rclone-tool/env"
[ -f "$_cfg" ] && . "$_cfg"
_bin="${XDG_DATA_HOME:-$HOME/.local/share}/rclone-tool/1.74.3/rclone"
exec "$_bin" "$@"

```

## Upgrade

Rerun the manager at any time. It detects the latest stable release, does nothing if that version is already active, and otherwise installs it alongside existing versions and repoints the wrapper.

```bash
python3 install-rclone.py
```

## Rollback

Installed versions are kept side by side under `~/.local/share/rclone-tool/<version>/`, with a verified copy of each also kept under `~/.local/share/rclone-tool/archive/<version>/`. To roll back, edit the version string in the wrapper file to a previously installed version:

Linux / macOS wrapper: `~/.local/bin/rclone`
Windows wrapper: `%LOCALAPPDATA%\Programs\rclone.cmd` and `rclone.ps1`

Rerun the manager to repoint the wrapper to the latest release when ready.

## Layout

### Linux and macOS

```text
~/.local/bin/rclone                                  wrapper
~/.local/share/rclone-tool/<version>/rclone          versioned binary
~/.local/share/rclone-tool/archive/<version>/rclone  local archive
~/.config/rclone-tool/env                            env file (optional, user-created)
~/.local/state/rclone-tool/                          state and logs
```

### Windows

```text
%LOCALAPPDATA%\Programs\rclone.cmd                   cmd.exe wrapper
%LOCALAPPDATA%\Programs\rclone.ps1                   PowerShell wrapper
%LOCALAPPDATA%\rclone-tool\<version>\rclone.exe      versioned binary
%LOCALAPPDATA%\rclone-tool\archive\<version>\        local archive
%APPDATA%\rclone-tool\env.ps1                        env file (optional, user-created)
```

Installed version and archive directories are excluded from git by `.gitignore`, which the manager maintains.

## See also

- [rclone documentation](https://rclone.org/docs/)
- [rclone releases](https://github.com/rclone/rclone/releases)
- [OSAT Fluent governance repository](https://github.com/steelcj/osat-fluent)
- [Archetype 5 pattern document](https://github.com/steelcj/osat-fluent/blob/main/en/docs/osat-fluent--archetype-5--self-contained-binary-v0-1-1.md)
- [User-space installation specification](https://github.com/steelcj/osat-fluent/blob/main/en/docs/osat--user-space-installation-specification-v0-3-0.md)

## License

This software, *osat-fluent-rclone-tool*, by **Christopher Steel**, with AI assistance from **Claude Sonnet 4.6 (Anthropic)**, is licensed under the [GNU General Public License v3.0 or later (GPL-3.0-or-later)](https://www.gnu.org/licenses/gpl-3.0.html).

## Changelog

| Version | Status | Notes |
|---------|--------|-------|
| 0.1.5 | Draft | en/README.md merge of old and new |
| 0.1.5 | Draft | Merged the "move into project directory" install step and a new Confirmation section (which rclone, wrapper content example) recovered from an earlier README draft |
| 0.1.4 | Draft | en/README.md verson fix test |
| 0.1.0 | Draft | Initial release, OSAT Fluent Archetype 5 convention, migrated from the older rclone-tool repository |
