---
title: "OSAT Fluent Rclone Tool: Implementation status"
version: "0.1.0"
date: "2026-12-02"
lang: en-CA
dc:
  title: "OSAT Fluent Rclone Tool: Implementation status"
  creator: "OSAT Fluent Rclone Tool project"
  date: "2026-12-02"
  description: "Evidence-based implementation record for incremental local home directory backups."
  language: en-CA
  type: Text
  subject: [rclone, backup, recovery, metadata, verification]
  rights: "License to be confirmed by project maintainer"
sat:
  status: draft
  maturity: operational-candidate
  evidence_date: "2026-12-02"
  scope: local-linux-backup
---

# OSAT Fluent Rclone Tool: Implementation status

## Executive summary

The implementation is worth retaining. On 2 December 2026, a previously incomplete local home directory backup was repaired and a full incremental copy completed with exit status 0. A representative real-world backup and restoration also passed independent content checks, including after original restrictive directory modes were restored. The architecture is an operational candidate, not yet a fully certified disaster-recovery solution. Whole-home verification is still in progress and differences have been reported in active application data.

<a id="navigation"></a>

## Navigation

~~~mermaid
flowchart TD
    accTitle: OSAT implementation status and navigation
    accDescr: Follow the architecture, configuration, metadata mapping, recovery evidence, verification policy and remaining release gates.
    A[Architecture] --> B[Configuration]
    B --> C[Metadata mapping]
    C --> D[Recovery evidence]
    D --> E[Verification policy]
    E --> F[Release gates]
    click A href "#architecture" "Architecture"
    click B href "#configuration" "Configuration"
    click C href "#metadata-mapping" "Metadata mapping"
    click D href "#recovery-evidence" "Recovery evidence"
    click E href "#verification-policy" "Verification policy"
    click F href "#release-gates" "Release gates"
    classDef design fill:#dbeafe,stroke:#1d4ed8,color:#172554
    classDef tested fill:#dcfce7,stroke:#166534,color:#14532d
    classDef pending fill:#fef3c7,stroke:#92400e,color:#451a03
    class A,B,C design
    class D tested
    class E,F pending
~~~

Text navigation (also usable when Mermaid links are disabled): [Architecture](#architecture), [Configuration](#configuration), [Metadata mapping](#metadata-mapping), [Recovery evidence](#recovery-evidence), [Verification policy](#verification-policy), [Release gates](#release-gates), [Resources](#resources), [References](#references).

## Architecture

The design uses ordinary user privileges, native Rclone configuration where practical, a small metadata mapper, and an explicit backup lifecycle. The aim is to copy all readable ordinary home files, including hidden files, without source permission changes or default application-directory exclusions. Symlinks are preserved as links rather than followed. Separate mounted filesystems and unsupported special objects are outside this scope.

| Component | Observed environment |
|---|---|
| Workstation | flow, Linux Mint 22.3 |
| User | initial |
| Source | /home/initial |
| Rclone | 1.76.0, user-local wrapper |
| Destination | LENNY, ext4, /media/initial/LENNY |
| Expected disk UUID | 241a200c-7814-486d-b2cf-b42377d18f58 |
| Backup operation | Incremental copy with timestamped backup-dir |
| Privilege | No sudo |

<a id="cite-copy"></a>Copy retains destination-only files; overwritten destination objects can be retained in the backup directory. This is not a complete snapshot or a guarantee that no internal deletion operations occur ([Rclone, n.d.-a](#ref-copy)).

~~~mermaid
flowchart LR
    accTitle: Local incremental backup architecture
    accDescr: Home data passes through Rclone and its mapper into the current backup. Replaced files go to versions; metadata inventories and logs are stored separately.
    H[Home] --> R[Rclone copy]
    M[Metadata mapper] --> R
    R --> C[Current backup]
    R --> V[Historical versions]
    R --> L[Operation logs]
    H --> P[Directory mode inventory]
    classDef data fill:#dbeafe,stroke:#1d4ed8,color:#172554
    classDef process fill:#dcfce7,stroke:#166534,color:#14532d
    class H,C,V,L,P data
    class R,M process
~~~

~~~text
LENNY/home-backups/initial/
├── current/
├── versions/<UTC-run-id>/
├── logs/
└── metadata/
~~~

[Return to navigation](#navigation)

## Configuration

The following is the configuration design used in our testing discussions. The actual installed configuration should be checked locally before packaging; this document does not claim to have independently inspected the workstation configuration file.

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

[home]
type = alias
remote = osat-local:/home/initial

[lenny]
type = alias
remote = osat-local:/media/initial/LENNY
~~~

Preserve unrelated remotes. Keep the configuration directory private (0700) and configuration file at 0600. Verify the active configuration with `rclone config path` and review remote roots locally. The runtime mount and UUID checks are not replaced by aliases.

<a id="cite-local"></a>The local backend supports directory metadata and symbolic links, with platform and privilege limitations; special mode bits are not restored by default ([Rclone, n.d.-c](#ref-local)).

### Validated copy pattern

The following is a reference command based on the successful run, not a newly tested standalone release script. Run in Bash as initial, with no competing backup processes and with the intended remotes verified. Use a fresh run identifier for each real execution. Add `--dry-run` to preview; do not treat the preview as actual verification.

~~~bash
(
    set -euo pipefail
    umask 077
    RCLONE=/home/initial/.local/bin/rclone
    MAPPER=/home/initial/.local/bin/osat-metadata-mapper-v0.1.0.py
    DISK=/media/initial/LENNY
    EXPECTED_UUID=241a200c-7814-486d-b2cf-b42377d18f58
    STAMP=$(date -u +%Y%m%dT%H%M%S%NZ)
    mountpoint -q -- "$DISK"
    cd -- "$DISK"
    [[ $(findmnt -n -M "$DISK" -o UUID) == "$EXPECTED_UUID" ]]
    [[ $(findmnt -n -M "$DISK" -o FSTYPE) == ext4 ]]
    [[ -x "$RCLONE" && -x "$MAPPER" ]]
    exec 9>"${XDG_RUNTIME_DIR:?}/rclone-home-backup.lock"
    flock -n 9
    "$RCLONE" copy home: lenny:home-backups/initial/current \
        --metadata --metadata-mapper "$MAPPER" \
        --links --one-file-system --create-empty-src-dirs \
        --backup-dir "lenny:home-backups/initial/versions/$STAMP" \
        --progress --stats 30s --log-level INFO \
        --log-file "$DISK/home-backups/initial/logs/$STAMP-copy.log"
)
~~~

The existing destination hierarchy must already exist and be trusted, with no unintended symlink or nested-mount redirection. Audit parent paths and access restrictions separately. The lock is cooperative and applies only to invocations using the same lock. Do not detach LENNY during an operation.

[Return to navigation](#navigation)

## Metadata mapping

Native metadata preservation reproduced a directory ordering problem: destination directories acquired restrictive source modes before all their contents were written. Go module directories with 0555 and OSAT Restic directories with 0500 prevented creation of partial files and subdirectories. Disabling metadata avoided the failure but lost important file modes in testing.

The validated Python reference adds only owner-write permission to directory modes. It leaves regular file modes and other supplied metadata unchanged. Directory type is determined from POSIX mode bits, not the mapper's IsDir field, which was unreliable in the observed requests.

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

| Source mode | Working destination mode |
|---|---|
| Directory 0500 | 0700 |
| Directory 0555 | 0755 |
| Directory 0755 | 0755 |
| Regular file 0444 | 0444 |
| Regular file 0600 | 0600 |
| Regular file 0755 | 0755 |

<a id="cite-docs"></a>Rclone metadata mapping is supported during applicable object transfers, but metadata-only changes on otherwise unchanged objects are not necessarily propagated ([Rclone, n.d.-d](#ref-docs)). The mapper is not a general solution for inaccessible source directories, ownership mismatches, or directories lacking traversal permission.

### Persistent directory modes

Capture original modes from the source before recovery. Use relative names, NUL-terminated records and depth-first ordering. The first tab separates mode from path; subsequent tabs belong to the path. The root record has an empty relative path.

~~~bash
# Run only after the LENNY mount and UUID checks above.
# METADATA is the verified, private metadata directory on LENNY.
(
    set -euo pipefail
    umask 077
    cd /home/initial
    find . -xdev -depth -type d -printf '%m\t%P\0' > "$MANIFEST.partial"
    mv -- "$MANIFEST.partial" "$MANIFEST"
    sha256sum "$MANIFEST" > "$MANIFEST.sha256"
)
~~~

Here `MANIFEST` must be set to a fresh absolute filename in the verified metadata directory. Never publish a partial inventory after a failed traversal. A final manifest must be associated with a successful, sufficiently quiescent backup run; the current inventory predates the recovery copy.

Restore into a private staging directory, verify content, then apply original subdirectory modes deepest first. Preserve staging root mode 0700. A manifest-driven restore implementation must validate checksums, record syntax, relative paths, containment and symlink-free directory ancestry before applying modes. The source-reference method passed the real-directory test; a source-independent manifest replay has not yet been validated. A checksum detects accidental changes, not malicious replacement of both manifest and checksum.

[Return to navigation](#navigation)

## Recovery evidence

All measurements below are from project test and terminal output reported on 2 December 2026, not independently reproduced by the document author.

| Measurement | Initial copy | Recovery dry run | Recovery copy |
|---|---:|---:|---:|
| Transfer volume | 249.990 GiB | 1.074 GiB simulated | 1.154 GiB |
| File transfers | 1,556,692 | 54,074 simulated | 56,700 |
| Checks | Not recorded here | 1,573,228 | 3,181,586 |
| Directory updates | Not recorded here | Not recorded here | 16,684 |
| Elapsed | 45m 30.8s | 21.8s | 17m 23s |
| Final reported errors | 61,707 | None reported | None reported |
| Exit status | Failed | 0 | 0 |

Counters can include retry activity and do not establish unique file counts. The recovery copy reported 280 server-side moves (82.784 MiB), 280 renames and 52 file deletions (27.049 MiB). Their exact causes and historical retention have not been reconciled with the logs. Do not interpret a copy operation as a proof of zero internal deletion events.

### Root cause and repair

The initial log analysis counted 160,758 Go module permission-denied occurrences, 51 OSAT occurrences and two retry summaries. These are log occurrences, not unique missing files. Sixteen missing-file errors were separately observed in the initial run. Destination permission failures were reproduced in controlled tests. A pre-repair inventory recorded 167 owner-read-only destination directories, then an owner-write-only change repaired them. The final count was zero. Source modes were not changed by this repair.

### Directory inventory evidence

| Item | Result |
|---|---|
| Source directory records | 200,605 |
| Inventory size | 23M (as reported by ls) |
| Inventory permissions | 0600 |
| Source inventory checksum | OK |
| Pre-repair directory records | 167 |
| Remaining owner-read-only destination directories | 0 |

Source inventory: `20261202T211002597835719Z-directory-modes.nul`.

Pre-repair inventory: `20261202T211200327538911Z-pre-repair-modes.nul`.

Both are under `LENNY/home-backups/initial/metadata/`; checksum sidecars were created for both, but only the source inventory checksum verification was reported.

### Representative real-world test

Source: `home:go/pkg/mod/dario.cat`. Destination: `lenny:osat-tests/dario.cat/current`. A backup check matched 62 files with zero differences. Repeated copy transferred nothing. Restoration to `/tmp/osat-restore.U3GCDfOj` transferred 62 files (108.582 KiB), then a check matched all 62. Six subdirectories were restored to 0555 using the original source as the reference; the staging root was excluded from chmod. The final check at 16:08 local time again matched 62 files with zero differences. Representative README mode 0444 was preserved. Synthetic testing also passed private and executable file modes, symbolic links, empty directories, directory timestamps and overwritten-file history.

### Performance

The Python process-per-metadata-request design is a plausible bottleneck on small-file workloads. The 17m 23s recovery run transferred roughly 1.154 GiB, unlike the bulk initial run. Different workloads, retries and disk activity prevent attributing the entire difference to the mapper. Retain Python as the reference; benchmark a compiled Go alternative against identical fixtures before replacing it.

[Return to navigation](#navigation)

## Verification policy

<a id="cite-check"></a>Rclone check compares content hashes and sizes without copying; one-way mode allows extra destination files and size-only mode trades content assurance for speed ([Rclone, n.d.-b](#ref-check)). Native transfer checks are useful but do not rehash every previously unchanged destination file. Full independent checks may read approximately 500 GiB across both disks for a 250 GiB dataset.

| Level | Method | Proposed use |
|---|---|---|
| Standard | Native transfer checks and exit status | Every backup |
| Quick | check --size-only --one-way | Optional routine check |
| Full | check --one-way | Initial baseline, periodic audit, before source deletion |
| Targeted | Full check of selected paths | After resolving specific differences |
| Offline | Quiescent applications during copy and check | Important live databases and final recovery |
| Metadata | Separate mode and ownership audit | Baseline and before restoration approval |
| Recovery | Restore representative data and verify | Periodically and before reclamation |

~~~bash
# After mount/UUID checks, with backup activity stopped:
rclone check home: lenny:home-backups/initial/current \
    --links --one-file-system --one-way --progress
~~~

The full check started after the successful recovery copy. At the latest supplied checkpoint it was still running. The 28 displayed error lines concern Brave and Typora application data (hash differences, size changes and missing paths). These are consistent with active application changes but are not proof of the cause. Cookies, preferences, databases and recovery drafts may be important. Do not suppress these errors or exclude entire application trees by default. Close applications, perform a targeted copy and recheck affected data; investigate any remaining differences. A final whole-home check result is not available.

[Return to navigation](#navigation)

## Release gates

| Gate | Status |
|---|---|
| Named local remotes and mapper | Validated in tests |
| Synthetic incremental history and restoration | Passed |
| Real-world 62-file restoration | Passed |
| Source directory inventory and checksum | Passed |
| Destination permission repair | Passed |
| Whole-home incremental copy | Passed |
| Whole-home independent content verification | In progress; differences reported |
| Review 52 deletion events and retry logs | Pending |
| Quiescent application copy and targeted verification | Pending |
| Final run-associated metadata manifest | Pending |
| Source-independent directory-mode replay | Pending |
| Existing file mode and directory completeness audit | Pending |
| Representative production restores | Pending |
| Approval to remove original data | Not granted |
| Compiled mapper benchmark | Deferred |

Retain the architecture and Python reference implementation. Proposed next release work is to package the validated components, make independent verification selectable, automate manifest capture and safe replay, and add regression fixtures. A future release should also verify destination parent privacy, consider an independent second backup, and document retention and recovery policy. The present system is not a point-in-time snapshot, does not guarantee application-consistent live databases, and has not demonstrated complete ACL, xattr, special-bit, hard-link or ownership fidelity. The external disk is not established as encrypted or off-site. Do not delete original data solely on the basis of the successful copy. Verify the exact files intended for removal and recover them independently first.

[Return to navigation](#navigation)

## Resources

- Local wrapper: `~/.local/bin/rclone`
- Python reference: `~/.local/bin/osat-metadata-mapper-v0.1.0.py`
- Configuration: `~/.config/rclone/rclone.conf`
- Original log: `LENNY/home-backups/initial/logs/20261202T185130667449604Z-copy.log`
- Project terminal transcript, 2 December 2026 (internal implementation evidence).
- [Rclone command reference](https://rclone.org/commands/)

## References

<a id="ref-copy"></a>Rclone. (n.d.-a). *Rclone copy*. https://rclone.org/commands/rclone_copy/ [Return to citation](#cite-copy).

<a id="ref-check"></a>Rclone. (n.d.-b). *Rclone check*. https://rclone.org/commands/rclone_check/ [Return to citation](#cite-check).

<a id="ref-local"></a>Rclone. (n.d.-c). *Local filesystem*. https://rclone.org/local/ [Return to citation](#cite-local).

<a id="ref-docs"></a>Rclone. (n.d.-d). *Documentation*. https://rclone.org/docs/ [Return to citation](#cite-docs).

## License

Project documentation license is pending maintainer confirmation. No new license is assigned by this draft. Upstream Rclone materials remain subject to their respective licenses.

[Return to navigation](#navigation)
