---
dc:title: "Session: First Verified Backup and Restore Test"
dcterms:version: "0.1.0"
dc:creator: "Christopher Steel"
dc:contributor: "Claude Opus 5.5 (Anthropic)"
dc:description: "Record of the Claude Code session that produced the per-disk backup, verify and restore scripts, completed and verified a whole-home backup of /home/initial on LENNY, test-restored a representative set, and reported what could be removed to free space for Incus."
dcterms:created: "2026-12-03"
dcterms:modified: "2026-12-03"
dc:format: "text/markdown"
dc:language: "en"
sat:language_bcp47: "en-CA"
dc:identifier: "2026-12-03--15-07-50-first-verified-backup-and-restore-test"
dcterms:rightsHolder: "Christopher Steel"
dc:rights: >
  Copyright 2026 Christopher Steel.
  SPDX-License-Identifier: GPL-3.0-or-later
sat:uuid: ""
sat:migration_status: pre-sat
dc:relation: "2026-12-03--14-50-00-kickoff-first-verified-backup-and-restore"
sat:changelog:
  - version: "0.1.0"
    date: "2026-12-03"
    author: "Christopher Steel"
    notes: "Initial draft, reviewed with the operator section by section before the first commit."
---

# Session: First Verified Backup and Restore Test

Version: 0.1.0
Status: Draft
Style Guide: style-guide--technical-documentation-for-technologists-v0-5-0

## Abstract

This is the record of the Claude Code session that ran the kickoff prompt in `2026-12-03--14-50-00-kickoff-first-verified-backup-and-restore-v0-2-1.md`, on flow, on branch `feat/first-verified-backup`. It records the scripts we added, the decisions behind them, the evidence from each of the eight phases, one design defect found in the 2 December recovery copy and its fix, and the process errors made during the session. The session met the kickoff's first three completion criteria: the whole-home check passed with every difference explained, the representative restores matched, and the space report was delivered.

## Outcome

| Criterion from the kickoff | Result |
| :-- | :-- |
| Whole-home check passes with every difference explained | Met. 1,608,488 files matched; 3,604 differences were recopied, and their paths rechecked with zero differences; 14 were listed as expected live session and repository edits; none unexplained |
| Phase 6 restores match | Met. Six restores, every content check at zero differences; every mode difference from the source is listed and explained |
| Phase 7 report delivered | Met |
| Session record committed | This document |

| Item | Value |
| :-- | :-- |
| Workstation | flow, Linux Mint 22.3, kernel 7.0.0-43-generic |
| Rclone | v1.76.0 (go1.27.3), user-local wrapper `~/.local/bin/rclone` |
| Source | `/home/initial`, 263,703,475,374 bytes (245.6 GiB) |
| Destination | LENNY, `/dev/sdb1`, ext4, UUID `241a200c-7814-486d-b2cf-b42377d18f58`, mounted at `/media/initial/LENNY` |
| Backup root | `LENNY/home-backups/initial/` with `current/`, `versions/<stamp>/`, `logs/` |
| Privilege | User `initial`, no sudo |
| Times | Run stamps are UTC; log timestamps are local time, UTC−05:00 |

## Survey

The survey was read-only. Rclone v1.76.0 has no `rclone config path` subcommand, which the kickoff named; we used `rclone config file`, which reports `~/.config/rclone/rclone.conf` (0600, directory 0700). The active configuration holds three remotes: `osat-local` (local), `home` (alias to `/home/initial`) and `lenny` (alias to `/media/initial/LENNY`).

The installed mapper `~/.local/bin/osat-metadata-mapper-v0.1.0.py` exists at 0700. Its parsed syntax tree is identical to the reference in `osat-rclone-implementation-status-v0.1.0.md`; the two files differ only in blank lines. The installed `backup-home.sh` copies with `--metadata` but does not use the mapper.

`current/` held no owner-read-only directories. The last full check, run after the 2 December recovery copy, finished in 1h 05m: it matched 1,610,333 files and reported 50 differences, 9 of them files missing from the backup, all under `.config/BraveSoftware`, `.cache/BraveSoftware` and `.config/Typora`. Only desktop session processes held files open under the home directory; Brave and Typora were not running.

The recovery copy log reports 3,181,586 checks against the check run's 1,610,374. The same log ends with "Attempt 2/3 succeeded", and the next dry run counted 1,611,435 checks for a single pass, so the larger figure most likely counts the retried pass twice. The log alone does not prove this.

## Scripts

We added four commands, an install step, a test runner and one disk file under `scripts/backup/`.

| File | Job |
| :-- | :-- |
| `osat-backup` | `rclone copy` from the source to `<disk>/home-backups/<user>/current`, with the mapper, `--links --one-file-system --create-empty-src-dirs`, `--backup-dir versions/<stamp>` and `--retries 1`. Dry run unless given `--run`; with `--run`, logs to `logs/<stamp>-copy.log` and prints the stamp |
| `osat-verify` | `rclone check --one-way --links --one-file-system` of the source, or one subpath, against `current`, with `--size-only` as an option. Writes the combined report to stdout and the summary to stderr |
| `osat-restore` | Restores `current`, one subpath, or one subpath of `versions/<stamp>` into a new `mktemp -d` directory, checks it against the backup, and prints the staging path |
| `osat-metadata-mapper.py` | The validated mapper, byte-identical to the installed v0.1.0 |
| `install` | Copies the four commands to `~/.local/bin` at 0700 and any disk file not yet present to `~/.config/osat-backup/disks/` at 0600. Leaves `backup-home.sh` in place |
| `test-osat-backup` | Exercises all three commands against synthetic files under `<disk>/osat-tests/kickoff-<stamp>/` |
| `disks/lenny.env` | `DISK`, `EXPECTED_UUID` and `FSTYPE` for LENNY |

Each command takes the disk name as its first argument. Before any work it refuses root, validates the name, reads the disk file, confirms the mount point, the filesystem UUID and that the filesystem type is ext4 both in the file and in `findmnt`, changes into the mount point to pin it, takes the lock `$XDG_RUNTIME_DIR/osat-backup-<disk>.lock`, and refuses a backup root that leaves the disk through a symlink or a nested mount.

Two environment variables, `OSAT_SOURCE` and `OSAT_ROOT`, override the source directory and the backup root relative to the disk. They exist for the test runner, which also points `XDG_CONFIG_HOME` at a private directory holding its own disk files, including deliberately wrong ones.

The test runner reuses the cases from `osat-rclone-config-test-v0.1.0.sh`: a 0555 directory, private and executable files, a symlink, an empty directory and an overwritten file. It also exercises the refusals, the lock, a dry run that must leave nothing behind, single-file verify and restore, a restore from `versions/<stamp>`, and a mode comparison between the source and a full restore. Three runs were made; the last two passed 43 of 43 checks, the first after the two defects described under Process errors were fixed, the second after `--retries 1` was added.

## Decisions

No ADRs resulted from these decisions.

### One command per job, with the disk guard copied into each

We decided on three separate commands for backup, verify and restore, following *Do One Thing Well* and *The Unix Way* in uc-wisdom. Each carries an identical copy of the disk guard. We considered a shared library sourced by all three and set it aside for this pass, because the kickoff named the files to add and a library is not one of them. The cost is three copies of the same 40 lines, which can drift; consolidating them is the first candidate for the make-it-right pass.

### Parse the disk file, do not source it

The disk file is policy, and the commands are mechanism. We decided to parse it line by line, accepting only `DISK`, `EXPECTED_UUID` and `FSTYPE`, and to refuse a file not owned by the user or writable by group or others. Sourcing it with `.` would be shorter, but would execute whatever the file contains. A second disk needs only a new `.env` file.

### A dry run writes nothing

`osat-backup` without `--run` writes no log and creates no directory on the disk; rclone's dry-run notices go to stderr for the operator to redirect. The dry run on 2 December left a log on the disk. We chose the stricter form so that a dry run can be run without approval, as the kickoff's guardrails assume.

### Verify writes nothing and reports on stdout

`osat-verify` writes rclone's combined report to stdout, one line per object, and the summary to stderr. We considered writing a log to the disk, as `backup-home.sh` did, and rejected it so that a verify never writes to the backup it is checking. The report then becomes the input to the next program, which is how the Phase 5 differences were grouped.

### Restore only into a new staging directory

`osat-restore` always restores into a fresh `mktemp -d` directory under `${TMPDIR:-/tmp}`, at 0700, and never takes a target. Restoring over a live path is then impossible by construction, rather than prevented by a check.

### Check a single file within its parent

`rclone check` refuses a file as its root. We decided that both `osat-verify` and `osat-restore` check a single file by checking its parent directory, limited to that one name with `--files-from-raw`. A symlink given as the subpath is refused, and the operator restores or verifies its parent instead.

### Fail a run rather than retry it

We decided that `osat-backup` passes `--retries 1`, so that a run that hits errors stops instead of retrying into the same version directory. The defect that led to this, the alternative we rejected, and the evidence are under [A design defect: retries reuse the version directory](#a-design-defect-retries-reuse-the-version-directory).

### Recopy with a full incremental run

Phase 5 called for copying each differing path again. `osat-backup` takes no subpath, and we chose a full incremental run over adding a subpath option. The run took 1m 02s and copied only what had changed; adding an option would have added code to the one command that writes to the disk.

## Dry run

The dry run took 2m 25s and wrote nothing to LENNY. It checked 1,611,435 files and would have copied 1,551 files and moved 320 replaced copies into `versions/<stamp>`, together 762.699 MiB, with no deletions and no errors. It would also have updated 1,156 modification times and 800 directories' metadata. Most of the volume was one 400.6 MiB file, the Claude Code binary `.local/share/claude/versions/2.1.335`. The rest was Firefox and Brave profiles, Typora settings, `.claude/` and small repository changes. Fourteen ibus sockets under `.cache/ibus` were reported as "Can't transfer non file/directory"; they are special files and are not errors. The backup run that followed copied and moved the same numbers of files, and its copied and moved volumes together came within 0.1 MiB of this figure.

## Backup

Run `20261204T003840253985143Z` completed with exit status 0, no errors, no retries and no deletions. It ran from 19:38 to 19:41 local time on 3 December, and Brave, Firefox and Typora were checked as closed immediately before it started. This run used `osat-backup` as first installed, before `--retries 1` was added; it needed no retries.

| Measure | Result |
| :-- | :-- |
| Copied | 1,551 files, 622.396 MiB |
| Moved to `versions/` | 320 files, 140.389 MiB |
| Deleted | 0 |
| Modification times updated | 1,156 |
| Directories updated | 801 |
| Moved files present in `versions/20261204T003840253985143Z/` | 320 of 320 |
| Elapsed | 2m 30.3s |

## The 2 December deletion events

The recovery copy `20261202T211400827869199Z` logged 280 server-side moves and 52 deletions across 228 distinct paths. 176 paths were moved once, and their earlier content is in `versions/20261202T211400827869199Z/`; three of them are Brave `Singleton*` symlinks that the log names with the `.rclonelink` suffix. The other 52 paths were each moved twice and deleted once.

### A design defect: retries reuse the version directory

The recovery copy hit errors on its first attempt, and rclone retried it automatically. A retry reuses the run's `--backup-dir`, so the second attempt wrote to the same `versions/<stamp>/` as the first. For a file that changed between the attempts, the sequence in the log is:

| Local time | Event for `.config/BraveSoftware/Brave-Browser/Default/History` |
| :-- | :-- |
| 16:17:00 | Attempt 1 moves the copy made by the initial copy at 13:51 to `versions/<stamp>/…`, then copies the live file |
| 16:33:31 | Attempt 2 finds the file changed again. To move the 16:17 copy to the same `versions/<stamp>/…` path, it deletes what is there, the copy made by the initial copy at 13:51, then moves and copies |

Every one of the 52 deletions follows a first move of the same path. The 52 copies now in `versions/20261202T211400827869199Z/` all have modification times between 14:58 and 16:17 local, after the initial copy ended at 14:37, which confirms that the content saved by the initial copy, between 13:51 and 14:37 local, is the content that was deleted.

The 52 paths are 26 under `.config/BraveSoftware`, 20 under `.cache/BraveSoftware` and 6 under `.config/Typora`, all application state that changes on its own: browser history, cookies, local state and write-ahead logs, and `typora.log`. For 32 of them an older copy survives in `versions/20261202T185130667449604Z/`. **For the other 20, the only earlier version was lost.**

The initial copy `20261202T185130667449604Z` also retried, twice, and logged 82 moves and 10 deletions, all under Brave's directories. They fit the same pattern but were not reviewed in this session.

We treat this as a defect in the backup design, not in rclone: rclone moved each replaced file to the backup directory it was given, and the design gave every attempt of one run the same directory. The fix is `--retries 1` in `osat-backup`. A failed run now stops and reports instead of retrying into the same version directory, and the next run receives a fresh stamp, so no version is ever overwritten. We considered a fresh `--backup-dir` per attempt and rejected it, since rclone exposes no per-attempt hook and a wrapper loop would duplicate rclone's retry logic. We installed the fix before the Phase 5 recopy and confirmed it with a further 43 of 43 test run.

## Verify

`osat-verify lenny` ran on the whole home from 03:35Z to 04:41Z and exited 1, with 1,608,488 files matching and 3,618 differences, 3,316 missing from the backup and 302 differing. Every difference was a file changed, created or renamed after the backup run; 16 Brave `LOG.old` files keep older modification times because Brave renames `LOG` to `LOG.old` when it starts. The operator opened Brave briefly as the verify started; its files changed at about 22:34 local.

| Group | Differs | Missing | Disposition |
| :-- | --: | --: | :-- |
| Expected, live session and repository edits: `~/.claude.json`, `.claude/`, and `scripts/backup/osat-backup` after the `--retries` change | 9 | 5 | Listed, not recopied or rechecked, as directed |
| Brave opened as the verify started, `.config/` and `.cache/BraveSoftware` | 285 | 3,306 | Recopied and rechecked |
| Desktop session activity | 8 | 5 | Each explained, recopied and rechecked |

The 13 desktop session differences were Nemo's desktop metadata, `.xsession-errors`, the GTK recent-files list, the dconf settings database, the Mesa shader cache index and four new shader cache files written when Brave started, the Flatpak and Mint software-manager metadata refreshed at 23:16 local, and one Flatpak summary file that had since been removed from the source.

Brave was found running again before the recopy, which waited until the operator had closed it. With Brave, Firefox and Typora confirmed closed, run `20261204T044605834017954Z` copied 4,035 files (218.129 MiB) and moved 312 replaced copies to `versions/`, with no deletions, no errors and no retries, in 1m 02s. The rechecks then reported zero differences on every path: `.config/BraveSoftware` (1,435 matching), `.cache/BraveSoftware` (144,981 matching), each of the twelve desktop files, and `.cache/flatpak/system-cache/summaries` (3 matching). The removed Flatpak file is outside a one-way check, and its backup copy remains in `current/`.

## Restore test

Each restore went into its own staging directory under `/tmp` and was checked against the backup by `osat-restore`. We then compared mode, type and symlink target for every entry against the source. The restores were taken from `current/` after the Phase 5 recopy.

| Restore | Content check | Against the source |
| :-- | :-- | :-- |
| `.ssh` | 40 matching, 0 differences | Identical, 42 entries |
| Git repository `areas/development/uc-wisdom` | 242 matching, 0 differences | `git fsck --full` exit 0; same HEAD `6f973e1` as the source; one untracked directory; setgid bits on six directories and the top directory's mode differ, explained below |
| Documents `areas/finances/2025/expenses/communications/namecheap`, 18 PDFs | 18 matching, 0 differences | Files identical; restored top directory 0700, source 0775 |
| Symlinks `.local/bin` | 28 matching, 0 differences | Identical, 29 entries; `claude` and `gopass` restored as links with their absolute targets |
| 0555 Go module `go/pkg/mod/github.com/lxc/incus/v7@v7.3.0` | 1,819 matching, 0 differences | 206 directories at 0555 in the source: 205 restored at 0755, the top directory at 0700; files identical |
| `versions/20261204T003840253985143Z/.bash_history` | 1 matching, 0 differences | 0600, with its 1 December modification time; identical to the copy in `versions/` and different from the current history |

`~/Documents` was empty, so we used the finance folder as the folder of documents. Four kinds of mode difference were found, each with a known cause:

- Directories at 0555 in the source restore at 0755, because the mapper adds owner-write. Restoring the original modes needs the directory-mode manifest replay, which is still not validated.
- The setgid bit is not restored. Six uc-wisdom directories at 2755 or 2775 restore at 0755 or 0775, because the local backend does not restore special mode bits by default (`metadata_restore_special_bits = false`).
- The top directory of a subpath restore is 0700. Rclone does not set metadata on the root of its destination, which `mktemp -d` creates under `umask 077`. The backup itself holds the correct mode.
- A restore of `current/` includes files deleted from the source. The restored uc-wisdom contained an untracked `lang/en/docs/technical/markdown/defaults/` with six files that are no longer in the source and were never in git. `copy` never deletes from `current/`, so `current/` is the union of everything ever backed up, not a snapshot.

The six staging directories held a copy of the SSH private keys and the finance documents in clear text and were removed at the operator's direction after the test.

## Space report

Measured late on 3 December local time, after the Phase 6 staging directories were removed. The root filesystem `/dev/nvme0n1p2` holds both `/home/initial` and Incus, and was 95% used with 49 GiB free. The Incus storage pool `default` is btrfs on a 150 GiB loop image on that filesystem, at `/var/lib/incus/storage-pools/default`, with 63 GiB used. The pool can grow by 86 GiB, more than the filesystem has free, so the root filesystem would fill before the pool does.

| Group | Contents | Size |
| :-- | :-- | --: |
| Can be downloaded again | `iso/` (Windows 26.4 GiB, Ubuntu, Mint, Debian and others), Jan's local models in `.var/app/ai.jan.Jan/data/Jan/data/llamacpp`, `.cache/`, three older Claude Code builds, `go/pkg/mod`, three cached Incus images | about 53 GiB |
| Backed up and verified in the whole-home check | `Pictures` (129.8 GiB), `archives/2026-09-25--00:16:34` (38.0 GiB), `Videos/obs` (12.0 GiB), `areas` (5.9 GiB), `resources/sys/apps` (2.1 GiB), `Downloads` (0.9 GiB) | about 189 GiB |
| Not covered | The Incus pool and its eight instances, the separate disk `/media/initial/512GB`, ibus sockets | Not recommended for deletion |

Of the second group, only paths under `areas` were also restore-tested in Phase 6. Two caveats were given with the report. Some ISO images may no longer be offered for download, including Windows 8.1 and older Windows 11 releases. And until a second disk holds its own verified backup, LENNY is the only copy of anything deleted from the second group.

## Process errors

| Error | Effect | Correction |
| :-- | :-- | :-- |
| `chmod 755` on four new scripts in the repository, without asking | Modes on files created in this session only | Reported at once; later `chmod` calls asked first |
| `chmod -R u+w` on the six restore staging directories before removing them, without asking | Modes on `/tmp` directories that were then deleted | Reported in the same reply; no other path affected |
| `rclone check` refused a single-file subpath ("is a file not a directory") | One failed test | Fixed in `osat-verify` and `osat-restore`, see Decisions |
| The test runner hung at the lock test: a bare `wait` also waited on its own `tee` process substitution | First test run stopped; it left an incomplete `osat-tests/kickoff-20261203T201937Z/` on LENNY | The runner now waits on the lock holder only |
| A comment in `osat-verify` gave `-` as the marker for files missing from the backup | Documentation only | Corrected to `+`, which is rclone's marker |
| Phase 7 total for the first group rounded down to about 52 GiB | Reported figure 0.7 GiB low | Corrected to about 53 GiB in this record |
| Misread the operator's acceptance of the session record's first section; one accepted change was not applied | Caught by the operator | Applied |

## Open items

- Consolidate the disk guard shared by the three commands.
- Review the initial copy's 82 moves and 10 deletions for the same retry defect.
- Capture a directory-mode manifest tied to a verified backup run.
- Validate the directory-mode manifest replay, so that 0555 directories and setgid bits can be restored.
- Set up the second disk with its own `.env` file and its own verified backup.
- Backup encryption, still deferred. LENNY holds `.ssh` keys and `.claude/.credentials.json` in clear text.
- `osat-tests/` on LENNY holds three test directories of synthetic files: `kickoff-20261203T201937Z` (incomplete), `kickoff-20261203T203033Z` and `kickoff-20261204T044512Z`. Six staging directories from the test runs remain under `/tmp/osat-restore-lenny.*`, and three test labs under `/tmp/osat-backup-test.*`.
- `backup-home.sh` and `osat-metadata-mapper-v0.1.0.py` remain in `~/.local/bin`, superseded by the `osat-*` commands; removing them is the operator's decision.
- `~/.config/osat-backup` was created at 0755 by `install -d`; only `disks/` is 0700.

Closed in this session:

- Kickoff version line corrected in 0.2.1.

## License

This document, *Session: First Verified Backup and Restore Test*, by **Christopher Steel**, with AI assistance from **Claude Opus 5.5 (Anthropic)**, is licensed under the [GNU General Public License v3.0 or later](https://www.gnu.org/licenses/gpl-3.0.html).

## Changelog

| Version | Status | Notes |
|---------|--------|-------|
| 0.1.0 | Draft | Initial draft, reviewed with the operator section by section before the first commit |
