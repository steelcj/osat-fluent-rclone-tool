# Changelog

All notable changes to osat-fluent-rclone-tool are recorded here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions track the `VERSIO
N` file and the git tags. Dates are ISO 8601.

## [Unreleased]

### Added

- Claude Code kickoff prompt for a first verified backup and restore of the home directory on LENNY, with per-disk scripts ready for a second external drive: [lang/en/docs/sessions/2026-12-03--14-50-00-kickoff-first-verified-backup-and-restore-v0-2-1.md](lang/en/docs/sessions/2026-12-03--14-50-00-kickoff-first-verified-backup-and-restore-v0-2-1.md)
- Per-disk backup commands in `scripts/backup/`: `osat-backup` (dry run unless `--run`), `osat-verify` (one-way check of the home directory or a subpath), `osat-restore` (into a new staging directory only), the metadata mapper, an `install` step and the `test-osat-backup` runner. Each reads `~/.config/osat-backup/disks/<name>.env` and checks the mount point, UUID and ext4 before any work; `disks/lenny.env` describes LENNY.
- Session record of the first whole-home verified backup and representative restores: [lang/en/docs/sessions/2026-12-03--15-07-50-first-verified-backup-and-restore-test-v0-1-0.md](lang/en/docs/sessions/2026-12-03--15-07-50-first-verified-backup-and-restore-test-v0-1-0.md)
- Implementation status 0.2.0, with the evidence from that session: [lang/en/docs/osat-rclone-implementation-status-v0-2-0.md](lang/en/docs/osat-rclone-implementation-status-v0-2-0.md)

### Fixed

- A retried backup run reused its `--backup-dir`, so a file that changed between attempts lost the version saved by the first attempt. In the 2 December recovery copy this deleted 52 earlier versions, 20 of them the only earlier copy. `osat-backup` passes `--retries 1`, so a failed run stops and the next run gets a fresh version directory.

### Changed

- `CLAUDE.md` now points to the style guides in uc-wisdom, under `lang/en/docs/technical/markdown/guides/`, replacing the `lang/en/docs/guides/style-guides/` path, which did not exist.

### Deferred

- Backup encryption, deferred to a later release so that working, verified backups and restores come first. Until it lands, the backup disk holds SSH keys, credentials and personal documents in clear text, so keep it disconnected and physically secured between runs. Candidate approaches to evaluate: LUKS on the backup disk, or an rclone `crypt` remote layered over the existing local remote.

## [0.2.3] - 2026-12-03

* New configuration proposal

## [0.2.2] - 2026-12-02

### cut and publish v0.2.2

### Changed

- Migrated English documentation to [lang/en/docs](lang/en/docs/README.md) and updated internal navigation.

## [0.2.1] - 2026-12-02

* mograted misc scripts in root to scripts-misc in development directory (out of this repo)
* Consolidated uc-repo cut and publish release scrips, files and guide
* Tested backup to external drive using manual guide [rclone-home-directory-backup-v0.1.2.md](lang/en/docs/guides/rclone/rclone-home-directory-backup-v0.1.2.md)
* Consolidated all content into en/docs

## [0.2.0] - 2026-08-03

### Added

- File Fairy payload
