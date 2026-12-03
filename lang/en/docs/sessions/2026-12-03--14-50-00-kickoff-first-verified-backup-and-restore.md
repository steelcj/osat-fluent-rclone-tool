---
title: "Kickoff: First Verified Backup and Restore"
description: The draft Claude Code kickoff prompt for getting one verified, restorable backup of /home/initial on LENNY, with scripts that take the disk as a parameter so a second external drive needs no new code, and a reviewed list of what can be removed to make room for Incus VMs.
version: 0.1.0
status: draft
date: 2026-12-03
language: en-CA
dc:contributor: "Claude Opus 5.5 (Anthropic)"
---

# Kickoff: First Verified Backup and Restore

Version: 0.1.0
Status: Draft
Style Guide: style-guide--technical-documentation-for-technologists-v0.2.0

## Where things stand

The goal is a backup of `/home/initial` that has been checked and test-restored, so that space can be reclaimed on flow for more Incus VMs. Nothing may be deleted from the source until that is true.

The record so far is in `lang/en/docs/`, chiefly `osat-rclone-implementation-status-v0.1.0.md`, `osat-rclone-configuration-proposal-v0.1.2.md` and `guides/rclone/rclone-home-directory-backup-v0.1.2.md`.

| Item | State |
| :-- | :-- |
| Initial copy, 2 December | 249.990 GiB in 45m 31s, 61,707 errors, exit status failed |
| Root cause | With `--metadata`, read-only source directories (Go module cache at 0555, OSAT Restic at 0500) became read-only on LENNY before their contents were written |
| Fix | `osat-metadata-mapper-v0.1.0.py` adds owner-write to directory modes only, using the file-type bits rather than `IsDir` |
| Synthetic tests | All fourteen mapped-copy checks in `osat-rclone-config-test-v0.1.0.sh` passed |
| Destination repair | 167 owner-read-only directories on LENNY made owner-writable, zero remaining |
| Recovery copy with mapper | 1.154 GiB, exit status 0 |
| Representative restore | 62 files from `go/pkg/mod/dario.cat`, matched, modes restored from source |
| Whole-home independent check | Never completed, differences reported in Brave and Typora data while they were running |
| 52 deletion events and 280 renames in the recovery copy | Not reviewed |
| `backup-home.sh` on flow | Version from guide 0.1.2, without the mapper |
| Approval to remove source data | Not granted |

### Points to keep in view

- `copy` with `--backup-dir` is not a mirror. Files removed from the source stay in `current/`, and replaced files move to `versions/<stamp>/`. A "Deleted" line in a copy log can be one of those moves, so check `versions/` before treating it as loss.
- Restored directories come back at 0755 where the source had 0555. The directory-mode manifest replay is not validated, so restoring original modes is still done against a reference, not from the manifest.
- `rclone check --one-way` on the whole home reads about 500 GiB across both disks. Under the energy conservation directive, ask before starting one.
- A live home is not a snapshot. Browsers, mail, editors, databases, Incus instances and VMs with images under `/home/initial` must be stopped for the runs that count.
- A second external drive will follow. Back up from the source to each disk independently, never from LENNY to the second disk, so one disk's faults cannot spread to the other.
- Backup encryption is deferred, as recorded in `CHANGELOG.md`. LENNY holds keys and credentials in clear text, so it stays disconnected and secured between runs.

## Before starting the session

From your own checkout on flow, with LENNY plugged in and mounted:

```bash
cd ~/Documents/areas/development/osat-fluent-rclone-tool
git status
git pull
```

Close Brave, Typora, mail clients and anything else writing under your home. Stop Incus instances whose storage lives in your home. Start `claude` in its default permission mode, not auto-accept, add your uc-wisdom checkout with `/add-dir` (for example `/add-dir ../uc-wisdom`), and paste the prompt below.

## Prompt

Copy everything below this line into the session.

> Work in this repository on a new branch, `feat/first-verified-backup`. Read `CLAUDE.md` and the rules it points to before writing anything. Run every command as `initial`. Never use sudo.
>
> uc-wisdom is added to this session as a read-only reference. Read `lang/en/docs/technical/the-unix-way.md`, `make-it-work-make-it-right-make-it-fast.md` and `do-one-thing-well.md` there before Phase 2, and design the scripts by them: one job per script, policy in configuration and mechanism in scripts, make it work before making it right, and no optimizing without a measurement. Never write to uc-wisdom.

### Goal

Get one backup of `/home/initial` on LENNY that has passed an independent content check and a representative restore test, using small scripts that take the disk as a parameter. Then give me a list of what could be removed to free space for Incus VMs. You never delete anything from the source.

### Guardrails

- Read-only commands need no approval: `findmnt`, `lsblk`, `df`, `du`, `stat`, `find` without actions, `grep`, `rclone version`, `rclone config path`, `rclone lsf`, and `--dry-run` runs.
- Ask me before every command that writes to LENNY, every `rclone copy` without `--dry-run`, every `chmod` and every whole-home `rclone check`.
- Never write to, chmod or delete anything under `/home/initial` outside this repository and the new files named below. Never run `rclone sync`, `rclone move`, `rclone delete`, `rclone purge` or `rm -r` against any path on LENNY.
- Every script that writes checks the mount point, the filesystem UUID and ext4 before it writes, and refuses to run otherwise.
- Stop at the end of each phase, report what you found in a short table, and wait for me.
- If something does not match this prompt, stop and ask. Do not work around it.

### Phase 1: Survey, read-only

Report:

- `rclone version` and `rclone config path`, and the remote names and types in the active config. Do not print secret values.
- Whether `~/.local/bin/osat-metadata-mapper-v0.1.0.py` exists, its mode, and whether it matches the reference in `osat-rclone-implementation-status-v0.1.0.md`.
- The current contents of `~/.local/bin/backup-home.sh`.
- LENNY's mount point, UUID, filesystem and free space, and the size of `/home/initial`.
- The count of owner-read-only directories under `home-backups/initial/current`.
- The newest copy and check logs under `home-backups/initial/logs/`, and whether the last full check finished.
- Which processes have files open under `/home/initial`, as far as `lsof` or `fuser` can tell without sudo.

### Phase 2: Scripts

Add these to the repository under `scripts/backup/`, each doing one job:

| File | Job |
| :-- | :-- |
| `osat-backup` | `rclone copy` from the source to `<disk>/home-backups/<user>/current`, with the mapper, `--links --one-file-system --create-empty-src-dirs`, `--backup-dir versions/<stamp>` and a log per run. Dry run unless given `--run` |
| `osat-verify` | `rclone check --one-way` of the source, or of one subpath, against `current`. `--size-only` as an option for quick checks |
| `osat-restore` | Restore `current`, or one subpath, or one `versions/<stamp>` subpath, into a new `mktemp -d` directory, then check it. Never restores over a live path |
| `osat-metadata-mapper.py` | The validated mapper, unchanged in behaviour |

Each takes a disk name as its first argument and reads `~/.config/osat-backup/disks/<name>.env`, which holds `DISK`, `EXPECTED_UUID` and `FSTYPE`. Use one lock file per disk under `$XDG_RUNTIME_DIR`. Keep them in Bash, standard library Python for the mapper, no new dependencies. Write `lenny.env` from the Phase 1 values and an install step that copies the scripts to `~/.local/bin`, leaving `backup-home.sh` in place.

Test them against a throwaway source of synthetic files written to `lenny:osat-tests/kickoff-<stamp>/`, reusing the cases in `osat-rclone-config-test-v0.1.0.sh`: a 0555 directory, private and executable files, a symlink, an empty directory and an overwritten file. Show me the results and the diff before installing.

### Phase 3: Dry run

Run `osat-backup lenny` without `--run`. Summarize what it would transfer, by top-level directory, and anything unexpected. Wait for me before Phase 4.

### Phase 4: Backup and the deletion events

With my approval, run `osat-backup lenny --run`. Then review the 52 deletion events and 280 renames from the 2 December recovery copy, and any from this run, and show for each kind whether the earlier content exists under `versions/`.

### Phase 5: Verify

Ask me, then run `osat-verify lenny` on the whole home. For every difference, say what it is, copy that path again with the application closed, and recheck that path only. Report a final whole-home result with zero unexplained differences, or stop and tell me why not.

### Phase 6: Restore test

Restore a representative set into a staging directory and check each one: `~/.ssh` with its modes, one git repository with `git status` and `git fsck`, a folder of documents, a path containing symlinks, a 0555 Go module directory, and one file from `versions/`. Compare modes against the source and report every difference.

### Phase 7: Space report, read-only

List the largest directories under `/home/initial` and the Incus storage location. Sort them into three groups: can be downloaded again (caches, module stores, images), backed up and verified in Phases 5 and 6, and not covered. Recommend nothing for deletion in the third group. I do the deleting.

### Phase 8: Record

Write a session record in `lang/en/docs/sessions/`, update `osat-rclone-implementation-status` to a new version with the evidence from this session, and add `CHANGELOG.md` entries under `[Unreleased]`. Follow the markdown automa, and give every new or revised document the line `Style Guide: style-guide--technical-documentation-for-technologists-v0.2.0` in its version block. Commit on the branch, and do not push until I say so.

### Out of scope

Backup encryption, setting up the second disk, the Go mapper benchmark, scheduling and Windows. Design the scripts so the second disk needs only a new `.env` file.

### Done when

The whole-home check passes with every difference explained, the Phase 6 restores match, the Phase 7 report is in front of me, and the session record is committed.
