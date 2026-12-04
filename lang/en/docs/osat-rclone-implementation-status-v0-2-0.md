---
dc:title: "OSAT Fluent Rclone Tool: Implementation Status"
dcterms:version: "0.2.0"
dc:creator: "Christopher Steel"
dc:contributor: "Claude Opus 5.5 (Anthropic)"
dc:description: "Evidence-based implementation record for incremental local backups of the home directory with Rclone, updated with the first whole-home verified backup and representative restores of 3 December 2026."
dcterms:created: "2026-12-02"
dcterms:modified: "2026-12-03"
dc:format: "text/markdown"
dc:language: "en"
sat:language_bcp47: "en-CA"
dc:identifier: "osat-rclone-implementation-status"
dcterms:rightsHolder: "Christopher Steel"
dc:rights: >
  Copyright 2026 Christopher Steel.
  SPDX-License-Identifier: GPL-3.0-or-later
sat:uuid: ""
sat:migration_status: pre-sat
dc:subject:
  - "rclone"
  - "backup"
  - "recovery"
  - "restore"
  - "metadata"
  - "verification"
dc:relation: "2026-12-03--15-07-50-first-verified-backup-and-restore-test"
sat:changelog:
  - version: "0.2.0"
    date: "2026-12-03"
    author: "Christopher Steel"
    notes: >
      Evidence from the 3 December session: per-disk backup, verify and
      restore scripts; a whole-home verified backup with every difference
      explained; six representative restores; review of the recovery copy's
      deletion events, with the initial copy's left pending; the retry and
      backup-dir defect with its fix.
      Brought into the versioned-documents structure: flat frontmatter,
      version block, Abstract, hyphenated filename suffix, Citation Anchor
      Pairs and a Changelog. The creator is now Christopher Steel, and the
      license is GPL-3.0-or-later with Christopher Steel as rights holder,
      replacing "pending maintainer confirmation". Reviewed with the
      operator section by section before the first commit. 0.1.0 is kept as
      its own file, osat-rclone-implementation-status-v0.1.0.md.
  - version: "0.1.0"
    date: "2026-12-02"
    author: "OSAT Fluent Rclone Tool project"
    notes: "Initial evidence record of the 2 December repair and recovery copy."
---

# OSAT Fluent Rclone Tool: Implementation Status

Version: 0.2.0
Status: Draft
Style Guide: style-guide--technical-documentation-for-technologists-v0-5-0

## Abstract

This document records what the home directory backup implementation is, and what has been shown about it, with the evidence. On 3 December 2026 a whole-home backup of `/home/initial` on LENNY passed an independent one-way content check with every difference explained, and six representative restores matched, using new per-disk scripts in `scripts/backup/`. It also records a defect in the 2 December recovery copy, through which 20 files lost their only earlier version, and its fix. The implementation is an operational candidate with one verified copy. It is not yet a complete disaster-recovery solution: there is no second copy, no encryption, and original directory modes are not yet restored from a manifest.

<a id="navigation"></a>

## Navigation

~~~mermaid
flowchart TD
    accTitle: OSAT implementation status and navigation
    accDescr: Follow the architecture, configuration, scripts, metadata mapping, recovery evidence, verification policy and remaining release gates.
    A[Architecture] --> B[Configuration]
    B --> S[Scripts]
    S --> C[Metadata mapping]
    C --> D[Recovery evidence]
    D --> E[Verification policy]
    E --> F[Release gates]
    click A href "#architecture" "Architecture"
    click B href "#configuration" "Configuration"
    click S href "#scripts" "Scripts"
    click C href "#metadata-mapping" "Metadata mapping"
    click D href "#recovery-evidence" "Recovery evidence"
    click E href "#verification-policy" "Verification policy"
    click F href "#release-gates" "Release gates"
    classDef design fill:#dbeafe,stroke:#1d4ed8,color:#172554
    classDef tested fill:#dcfce7,stroke:#166534,color:#14532d
    classDef pending fill:#fef3c7,stroke:#92400e,color:#451a03
    class A,B design
    class S,C,D,E tested
    class F pending
~~~

Text navigation, also usable when Mermaid links are disabled: [Architecture](#architecture), [Configuration](#configuration), [Scripts](#scripts), [Metadata mapping](#metadata-mapping), [Recovery evidence](#recovery-evidence), [Verification policy](#verification-policy), [Release gates](#release-gates), [Resources](#resources), [References](#references), [License](#license), [Changelog](#changelog).

## Architecture

The design uses ordinary user privileges, a small metadata mapper, and an explicit backup lifecycle. It copies all readable ordinary home files, including hidden files, without changing source permissions and without excluding application directories by default. Symlinks are preserved as links rather than followed. Separate mounted filesystems and special files such as sockets are outside its scope.

| Component | Observed environment, 3 December 2026 |
| :-- | :-- |
| Workstation | flow, Linux Mint 22.3 |
| User | initial |
| Source | `/home/initial`, 245.6 GiB |
| Rclone | 1.76.0, user-local wrapper |
| Destination | LENNY, ext4, `/media/initial/LENNY`, 3.6 TiB |
| Expected disk UUID | 241a200c-7814-486d-b2cf-b42377d18f58 |
| Backup operation | Incremental copy with a timestamped backup directory per run |
| Privilege | No sudo |

<a name="apa-rclone-copy-citation"></a>Copy retains files that exist only at the destination, and overwritten destination objects can be retained in the backup directory ([Rclone, n.d.-a](#apa-rclone-copy-reference)). `current/` is therefore the union of everything ever backed up, not a point-in-time snapshot: a restore of a directory includes files since deleted from the source. Within one run, a retry reuses the backup directory and can overwrite a version saved earlier in the same run; `osat-backup` therefore disables retries.

~~~mermaid
flowchart LR
    accTitle: Local incremental backup architecture
    accDescr: Home data passes through Rclone and its mapper into the current backup. Replaced files go to versions; logs are stored separately. The directory mode inventory is not yet automated.
    H[Home] --> R[Rclone copy]
    M[Metadata mapper] --> R
    R --> C[Current backup]
    R --> V[Historical versions]
    R --> L[Operation logs]
    H --> P[Directory mode inventory, not automated]
    classDef data fill:#dbeafe,stroke:#1d4ed8,color:#172554
    classDef process fill:#dcfce7,stroke:#166534,color:#14532d
    classDef pending fill:#fef3c7,stroke:#92400e,color:#451a03
    class H,C,V,L data
    class P pending
    class R,M process
~~~

~~~text
LENNY/home-backups/initial/
├── current/
├── versions/<UTC-run-id>/
├── logs/
└── metadata/   (2 December inventories only)
~~~

[Return to navigation](#navigation)

## Configuration

The active Rclone configuration file is `~/.config/rclone/rclone.conf`, at 0600 in a 0700 directory. Rclone 1.76.0 has no `rclone config path` subcommand; `rclone config file` reports the path. On 3 December it held three remotes: `osat-local` of type local, `home`, an alias to `osat-local:/home/initial`, and `lenny`, an alias to `osat-local:/media/initial/LENNY`. Its backend options, read on 4 December, match the version 0.1.0 design exactly:

~~~ini
[osat-local]
type = local
copy_links = false
links = true
skip_links = false
skip_specials = false
one_file_system = true
no_check_updated = false
no_set_modtime = false
metadata_restore_special_bits = false
fatal_if_no_space = true
time_type = mtime
~~~

The scripts in `scripts/backup/` do not depend on these remotes. They pass local paths to Rclone and set `--links` and `--one-file-system` as flags, so the backup does not change if the remotes are edited. Options set only on the remote, such as `fatal_if_no_space`, do not apply to them.

<a name="apa-rclone-local-citation"></a>The local backend supports directory metadata and symbolic links, with platform and privilege limitations; special mode bits are not restored by default ([Rclone, n.d.-c](#apa-rclone-local-reference)).

Each disk is described by a file `~/.config/osat-backup/disks/<name>.env`. The commands parse it rather than execute it, accept only these three keys, and refuse it if it is not owned by the user or is writable by group or others. The file for LENNY:

~~~bash
# LENNY, the first backup disk. Values from findmnt on 2026-12-03.
DISK=/media/initial/LENNY
EXPECTED_UUID=241a200c-7814-486d-b2cf-b42377d18f58
FSTYPE=ext4
~~~

[Return to navigation](#navigation)

## Scripts

Three commands, the mapper and an install step replace the reference command of version 0.1.0. They live in `scripts/backup/` and are installed to `~/.local/bin` by `scripts/backup/install`. The earlier `~/.local/bin/backup-home.sh`, which does not use the mapper, and `osat-metadata-mapper-v0.1.0.py` are left in place and superseded; removing them is the operator's decision.

| Command | Job |
| :-- | :-- |
| `osat-backup <disk> [--run]` | Copies the home directory to `<disk>/home-backups/<user>/current` with `--metadata --metadata-mapper`, `--links --one-file-system --create-empty-src-dirs`, `--backup-dir versions/<stamp>` and `--retries 1`. A dry run unless `--run` is given; a dry run writes nothing to the disk. With `--run` it logs to `logs/<stamp>-copy.log` and prints the stamp |
| `osat-verify <disk> [--size-only] [subpath]` | One-way check of the source, or one subpath, against `current/`. Writes nothing; the combined report goes to stdout and the summary to stderr |
| `osat-restore <disk> [--from current\|versions/<stamp>] [subpath]` | Restores into a new `mktemp -d` directory under `${TMPDIR:-/tmp}`, checks the result against the backup, and prints the staging path. Never restores over a live path |
| `osat-metadata-mapper.py` | The mapper below, unchanged in behaviour from version 0.1.0 |

Every command refuses root, reads and parses the disk file without executing it, and confirms the mount point, the filesystem UUID and the ext4 filesystem type before doing any work. It then changes into the mount point to pin it, takes the lock `$XDG_RUNTIME_DIR/osat-backup-<disk>.lock`, and refuses a backup root that leaves the disk through a symlink or a nested mount. A second disk needs only a new `.env` file.

`OSAT_SOURCE` and `OSAT_ROOT` override the source directory and the backup root relative to the disk; they exist for the test runner.

`scripts/backup/test-osat-backup <disk>` exercises the three commands against synthetic files under `<disk>/osat-tests/kickoff-<stamp>/`. Of three test runs on 3 December, the last two passed 43 of 43 checks, the second after `--retries 1` was added, covering the refusals, the lock, the dry run, the mapped modes, an overwritten file retained in `versions/`, single-file verify and restore, and a restore from `versions/<stamp>`. The first run's defects and fixes are in the session record.

`--retries 1` closes a defect found in the 2 December recovery copy: a retry reuses the run's backup directory, so a file that changed between attempts had the version saved by the first attempt deleted by the second. See [The 2 December deletion events](#the-2-december-deletion-events).

[Return to navigation](#navigation)

## Metadata mapping

Native metadata preservation reproduced a directory ordering problem: destination directories acquired restrictive source modes before all their contents were written. Go module directories with 0555 and OSAT Restic directories with 0500 prevented creation of partial files and subdirectories. Disabling metadata avoided the failure but lost important file modes in testing.

The validated Python reference adds only owner-write permission to directory modes. It leaves regular file modes and other supplied metadata unchanged. Directory type is determined from POSIX mode bits, not the mapper's IsDir field, which was unreliable in the observed requests. It is installed as `~/.local/bin/osat-metadata-mapper.py`; the earlier `osat-metadata-mapper-v0.1.0.py` is byte-identical.

~~~python
#!/usr/bin/env python3

import json
import stat
import sys

request = json.load(sys.stdin)

metadata = request.get("Metadata")

if metadata is None:
    metadata = {}

if not isinstance(metadata, dict):
    raise ValueError("Metadata must be a JSON object")

if "mode" in metadata:
    mode = int(metadata["mode"], 8)

    if stat.S_ISDIR(mode):
        mode |= stat.S_IWUSR
        metadata["mode"] = format(mode, "07o")

json.dump({"Metadata": metadata}, sys.stdout)
~~~

| Source mode | Backup and restored mode |
| :-- | :-- |
| Directory 0500 | 0700 |
| Directory 0555 | 0755 |
| Directory 0755 | 0755 |
| Regular file 0444 | 0444 |
| Regular file 0600 | 0600 |
| Regular file 0755 | 0755 |
| Directory with setgid, 2755 or 2775 | 0755 or 0775; special bits are not restored |
| Top directory of a subpath restore, any mode | 0700; a restore effect, not a mapper effect: the staging directory from `mktemp -d` |

<a name="apa-rclone-docs-citation"></a>Rclone metadata mapping applies during object transfers, but metadata-only changes on otherwise unchanged objects are not necessarily propagated ([Rclone, n.d.-d](#apa-rclone-docs-reference)). The mapper is not a general solution for inaccessible source directories, ownership mismatches, or directories lacking traversal permission.

### Persistent directory modes

Capture original modes from the source before recovery. Use relative names, NUL-terminated records and depth-first ordering. The first tab separates mode from path; subsequent tabs belong to the path. The root record has an empty relative path.

~~~bash
# Run only after the LENNY mount and UUID checks.
# MANIFEST is a fresh absolute filename in the verified, private metadata directory on LENNY.
(
    set -euo pipefail
    umask 077
    cd /home/initial
    find . -xdev -depth -type d -printf '%m\t%P\0' > "$MANIFEST.partial"
    mv -- "$MANIFEST.partial" "$MANIFEST"
    sha256sum "$MANIFEST" > "$MANIFEST.sha256"
)
~~~

Never publish a partial inventory after a failed traversal. A final manifest must be associated with a successful, sufficiently quiescent backup run; the existing inventory predates the recovery copy, and none was captured on 3 December.

Restore into a private staging directory, verify content, then apply original subdirectory modes deepest first. A manifest-driven restore implementation must validate checksums, record syntax, relative paths, containment and symlink-free directory ancestry before applying modes. The source-reference method passed the real-directory test of 2 December; a source-independent manifest replay has not yet been validated. A checksum detects accidental changes, not malicious replacement of both manifest and checksum. The 3 December restore of one Go module returned 205 directories at 0755 that are 0555 in the source; until the replay is validated, original modes are restored only by reference to the live source.

[Return to navigation](#navigation)

## Recovery evidence

The 2 December figures are from project test and terminal output reported that day. The 3 December figures are from the session recorded in `sessions/2026-12-03--15-07-50-first-verified-backup-and-restore-test-v0-1-0.md`, read from the run logs and command output on flow.

| Run | Run stamp (UTC) | Local start | Copied | Moved to versions | Deleted | Errors | Elapsed | Exit |
| :-- | :-- | :-- | --: | --: | --: | --: | :-- | :-- |
| Initial copy | `20261202T185130667449604Z` | 2 Dec 13:51 | 1,556,692 files, 249.990 GiB | 82 | 10 | 61,707 after three attempts | 45m 30.8s | Failed |
| Recovery copy | `20261202T211400827869199Z` | 2 Dec 16:14 | 56,700 files, 1.154 GiB | 280 | 52 | None in the final summary; succeeded on attempt 2 of 3 | 17m 23s | 0 |
| First scripted backup | `20261204T003840253985143Z` | 3 Dec 19:38 | 1,551 files, 622.396 MiB | 320 | 0 | 0 | 2m 30.3s | 0 |
| Recopy after verify | `20261204T044605834017954Z` | 3 Dec 23:46 | 4,035 files, 218.129 MiB | 312 | 0 | 0 | 1m 02.4s | 0 |

### Root cause and repair

The initial log analysis counted 160,758 Go module permission-denied occurrences, 51 OSAT occurrences, and three attempt summaries, all failed (61,723, 61,707 and 61,707 errors). The occurrence counts are from 2 December and were not recounted on 3 December. These are log occurrences, not unique missing files. A pre-repair inventory recorded 167 owner-read-only destination directories, then an owner-write-only change repaired them. Source modes were not changed by this repair. On 3 December `current/` held no owner-read-only directories.

### The 2 December deletion events

The recovery copy's 280 moves and 52 deletions cover 228 distinct paths. 176 paths were moved once, and their earlier content is in `versions/20261202T211400827869199Z/`. The other 52 were moved twice: the recovery copy retried after errors, and the retry reused the same backup directory. For each of these files, which had changed between the attempts, the second attempt deleted the version saved by the first, which was the content saved by the initial copy between 13:51 and 14:37 local, and moved a newer copy into its place. The surviving copies' modification times, 14:58 to 16:17 local, confirm this.

All 52 are application state, 26 under `.config/BraveSoftware`, 20 under `.cache/BraveSoftware` and 6 under `.config/Typora`. For 32 of them an older copy survives in `versions/20261202T185130667449604Z/`. For 20, the only earlier version was lost. The initial copy also retried, twice, and logged 82 moves and 10 deletions, all under Brave's directories; they fit the same pattern but have not been reviewed. `osat-backup` now passes `--retries 1`, so a failed run stops instead of retrying, and the next run receives a fresh backup directory.

### Whole-home verification

`osat-verify lenny` ran on the whole home on 3 December 2026 from 22:35 to 23:41 local (03:35Z to 04:41Z). It matched 1,608,488 files and reported 3,618 differences, all files changed, created or renamed after the backup run; 16 Brave `LOG.old` files keep older modification times because Brave renames `LOG` to `LOG.old` when it starts.

| Group | Count | Disposition |
| :-- | --: | :-- |
| Matching | 1,608,488 | |
| Brave opened as the verify started | 3,591 | Recopied with Brave closed; `.config/BraveSoftware` (1,435) and `.cache/BraveSoftware` (144,981) rechecked with zero differences |
| Desktop session activity: Nemo, `.xsession-errors`, recent files, dconf, Mesa shader cache, Flatpak and Mint metadata | 13 | Each explained, recopied and rechecked with zero differences |
| Live Claude Code session and repository edits | 14 | Listed as expected, not rechecked |
| Unexplained | 0 | |

### Representative restores

| Restore | Content check | Modes against the source |
| :-- | :-- | :-- |
| `.ssh` | 40 matching | Identical |
| Git repository `areas/development/uc-wisdom` | 242 matching; `git fsck --full` clean; same HEAD | Setgid bits not restored; top directory 0700; restore includes an untracked directory of six files since deleted from the source |
| 18 PDF documents | 18 matching | Top directory 0700 |
| `.local/bin`, with absolute symlinks | 28 matching | Identical; links restored as links |
| 0555 Go module `github.com/lxc/incus/v7@v7.3.0` | 1,819 matching | 206 directories at 0555: 205 restored at 0755, the top directory at 0700 |
| One file from `versions/20261204T003840253985143Z/` | 1 matching | Identical to the version, 0600 |

The top directory of a subpath restore is 0700 because Rclone does not set metadata on the root of its destination, which `mktemp -d` creates. The 2 December real-world test of `go/pkg/mod/dario.cat`, 62 files with modes restored from the source as reference, also passed.

### Performance

The Python process-per-request mapper is a plausible bottleneck on small-file workloads, but no measurement attributes any run time to it. The 3 December incremental runs took 1 to 2.5 minutes over 1.6 million files. As a rough indication, not a benchmark: the real backup run took 5 seconds longer than its dry run over the same 1.6 million files, with 1,551 transfers and 801 directory updates. Retain Python as the reference, and benchmark a compiled alternative against identical fixtures before replacing it.

[Return to navigation](#navigation)

## Verification policy

<a name="apa-rclone-check-citation"></a>Rclone check compares content hashes and sizes without copying; one-way mode allows extra destination files, and size-only mode trades content assurance for speed ([Rclone, n.d.-b](#apa-rclone-check-reference)). A full one-way check of this home directory reads about 245 GiB from each disk and took 66 minutes on 3 December, and 65 minutes on 2 December.

| Level | Method | Use | Evidence |
| :-- | :-- | :-- | :-- |
| Standard | Exit status and log of `osat-backup --run` | Every backup | 4 runs |
| Quick | `osat-verify <disk> --size-only` | Optional routine check | Synthetic tests only |
| Full | `osat-verify <disk>` | Baseline, periodic audit, before deleting source data | 2 and 3 December |
| Targeted | `osat-verify <disk> <subpath>` | After resolving specific differences | 13 path rechecks, 3 December |
| Offline | Applications closed during copy and check | Browsers, editors and live databases | 3 December recopy |
| Metadata | Separate mode and ownership audit | Baseline and before restoration approval | No tool; manual `find` comparison in Phase 6 |
| Recovery | `osat-restore` of representative paths, compared with the source | Periodically and before reclaiming space | Six restores, 3 December |

A difference in a live application's data is resolved by closing the application, running `osat-backup --run`, and rechecking that path with `osat-verify <disk> <subpath>`; a further whole-home check is not needed for differences resolved this way. Do not exclude whole application trees by default; cookies, preferences, databases and recovery drafts may be important.

[Return to navigation](#navigation)

## Release gates

| Gate | Status |
| :-- | :-- |
| Mapper | Validated in tests and in use |
| Per-disk backup, verify and restore scripts | Passed, 43 of 43 test checks |
| Synthetic incremental history and restoration | Passed |
| Destination permission repair | Passed |
| Whole-home incremental copy | Passed |
| Whole-home independent content verification | Passed, every difference explained |
| Review of the recovery copy's deletion events | Done; defect fixed with `--retries 1`; 20 earlier versions lost |
| Review of the initial copy's 82 moves and 10 deletions | Pending |
| `--retries 1` on a run with errors | Not yet observed |
| Quiescent application copy and targeted verification | Passed |
| Representative production restores | Passed, six restores |
| Final run-associated metadata manifest | Pending |
| Source-independent directory-mode replay | Pending |
| Restore of setgid and other special mode bits | Pending |
| Existing file mode and directory completeness audit | Partial: modes compared for six restored paths in Phase 6; no whole-home audit |
| Second disk with an independent verified backup | Pending |
| Backup encryption | Deferred |
| Approval to remove original data | Operator's decision |
| Compiled mapper benchmark | Deferred |

The present system is not a point-in-time snapshot, does not guarantee application-consistent live databases, and has not demonstrated complete ACL, xattr, special-bit, hard-link or ownership fidelity. LENNY is not encrypted and is not off-site, and it holds SSH keys and credentials in clear text. Until a second disk holds its own verified backup, LENNY is the only copy of anything deleted from the source. Verify the exact files intended for removal, and restore them independently, before deleting them.

[Return to navigation](#navigation)

## Resources

### Implementation

- Scripts and install step: `scripts/backup/` in this repository
- Disk file: `~/.config/osat-backup/disks/lenny.env`
- Configuration: `~/.config/rclone/rclone.conf`
- Logs: `LENNY/home-backups/initial/logs/`
- [Session record](sessions/2026-12-03--15-07-50-first-verified-backup-and-restore-test-v0-1-0.md)
- [Implementation status 0.1.0](osat-rclone-implementation-status-v0.1.0.md)
- [Kickoff 0.2.1](sessions/2026-12-03--14-50-00-kickoff-first-verified-backup-and-restore-v0-2-1.md)

### Rclone documentation

- [Rclone copy](#apa-rclone-copy-reference)
- [Rclone check](#apa-rclone-check-reference)
- [Local filesystem](#apa-rclone-local-reference)
- [Documentation](#apa-rclone-docs-reference)

## References

<a name="apa-rclone-copy-reference"></a>Rclone. (n.d.-a). *Rclone copy*. https://rclone.org/commands/rclone_copy/
[Return to citation](#apa-rclone-copy-citation)

<a name="apa-rclone-check-reference"></a>Rclone. (n.d.-b). *Rclone check*. https://rclone.org/commands/rclone_check/
[Return to citation](#apa-rclone-check-citation)

<a name="apa-rclone-local-reference"></a>Rclone. (n.d.-c). *Local filesystem*. https://rclone.org/local/
[Return to citation](#apa-rclone-local-citation)

<a name="apa-rclone-docs-reference"></a>Rclone. (n.d.-d). *Documentation*. https://rclone.org/docs/
[Return to citation](#apa-rclone-docs-citation)

## License

This document, *OSAT Fluent Rclone Tool: Implementation Status*, by **Christopher Steel**, with AI assistance from **Claude Opus 5.5 (Anthropic)**, is licensed under the [GNU General Public License v3.0 or later](https://www.gnu.org/licenses/gpl-3.0.html).

## Changelog

| Version | Status | Notes |
|---------|--------|-------|
| 0.2.0 | Draft | Evidence from 3 December: per-disk scripts, whole-home verified backup, six representative restores, review of the recovery copy's deletion events, with the initial copy's left pending, and the retry and backup-dir defect with its fix; brought into the versioned-documents structure; creator now Christopher Steel, and license GPL-3.0-or-later with Christopher Steel as rights holder, replacing "pending maintainer confirmation"; reviewed with the operator section by section before the first commit; 0.1.0 is kept as its own file, `osat-rclone-implementation-status-v0.1.0.md` |
| 0.1.0 | Draft | Initial evidence record of the 2 December repair and recovery copy |
