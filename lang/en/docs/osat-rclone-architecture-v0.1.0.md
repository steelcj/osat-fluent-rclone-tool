---
title: "OSAT Fluent Rclone Tool: Architecture"
version: "0.1.0"
date: "2026-12-02"
lang: en-CA
dc:
  title: "OSAT Fluent Rclone Tool: Architecture"
  creator: "OSAT Fluent Rclone Tool project"
  date: "2026-12-02"
  description: "Current architecture of the metadata-aware incremental local backup and restoration implementation."
  language: en-CA
  type: Text
  format: text/markdown
  identifier: osat-rclone-architecture-v0.1.0
  subject: [rclone, architecture, backup, restoration, metadata, verification]
  rights: "License pending maintainer approval"
sat:
  status: draft
  maturity: operational-candidate
  scope: local-linux-backup
  evidence_date: "2026-12-02"
---

# OSAT Fluent Rclone Tool: Architecture

The OSAT Fluent Rclone Tool is a modular, metadata-aware incremental backup and restoration system. Rclone supplies the data transfer engine; OSAT supplies configuration, directory metadata transformation, persistent mode inventories and operational coordination. This document describes the current architecture, not its development history.

<a id="navigation"></a>

## Navigation

~~~mermaid
flowchart LR
    accTitle: Architecture navigation
    accDescr: Navigate the architecture and its layers, operational boundaries and supporting resources.
    N0[Architecture]
    N1[Configuration layer]
    N2[Backup layer]
    N3[Metadata management layer]
    N4[Storage layer]
    N5[Verification layer]
    N6[Restoration layer]
    N7[Operational boundaries]
    N8[Resources]
    N9[References]
    N10[License]
    N0 --> N1
    N0 --> N2
    N0 --> N3
    N0 --> N4
    N0 --> N5
    N0 --> N6
    N0 --> N7
    N7 --> N8
    N7 --> N9
    N7 --> N10
    click N0 href "#architecture" "Architecture"
    click N1 href "#configuration" "Configuration layer"
    click N2 href "#backup" "Backup layer"
    click N3 href "#metadata" "Metadata management layer"
    click N4 href "#storage" "Storage layer"
    click N5 href "#verification" "Verification layer"
    click N6 href "#restoration" "Restoration layer"
    click N7 href "#boundaries" "Operational boundaries"
    click N8 href "#resources" "Resources"
    click N9 href "#references" "References"
    click N10 href "#license" "License"
    classDef overview fill:#ede9fe,stroke:#7c3aed,color:#4c1d95
    classDef layer fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef support fill:#dcfce7,stroke:#166534,color:#14532d
    class N0 overview
    class N1,N2,N3,N4,N5,N6,N7 layer
    class N8,N9,N10 support
~~~

Text navigation: [Architecture](#architecture), [Configuration layer](#configuration), [Backup layer](#backup), [Metadata management layer](#metadata), [Storage layer](#storage), [Verification layer](#verification), [Restoration layer](#restoration), [Operational boundaries](#boundaries), [Resources](#resources), [References](#references), [License](#license).

<a id="architecture"></a>

## Architecture

~~~mermaid
flowchart TD
    accTitle: OSAT backup and restoration architecture
    accDescr: Source data passes through configured Rclone copy with a metadata mapper. Copy writes current data, historical versions and logs. A separate source mode manifest supports restoration alongside the current backup. Verification reads source and destination.
    A[Home directory] --> B[Native Rclone configuration]
    B --> C[Incremental copy]
    D[Metadata mapper] --> C
    C --> E[Current backup]
    C --> F[Historical versions]
    C --> G[Operation logs]
    A --> H[Original directory metadata]
    A --> I[Configurable verification]
    E --> I
    I --> G
    E --> J[Controlled restoration]
    H -.-> J
    J --> K[Original directory permissions]
    classDef source fill:#ede9fe,stroke:#7c3aed,color:#4c1d95
    classDef process fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef storage fill:#dcfce7,stroke:#166534,color:#14532d
    classDef validation fill:#fef3c7,stroke:#92400e,color:#451a03
    class A source
    class B,C,D process
    class E,F,G,H storage
    class I,J,K validation
~~~

The solid arrows describe operational relationships. The dashed arrow identifies manifest-driven restoration, which remains to be validated end to end. Verification compares source and destination; it does not modify either. The source is authoritative and is not modified by backup operations.

| Component | Responsibility |
|---|---|
| Source filesystem | Readable user data, including hidden files |
| Native configuration | Named filesystem locations and shared options |
| Incremental copy | Transfer new and changed objects |
| Metadata mapper | Maintain owner-writable backup directories |
| Current backup | Accessible backed-up data |
| Historical versions | Retain replaced destination objects |
| Operation logs | Record operation results and diagnostics |
| Directory manifest | Preserve original directory modes |
| Verification | Assess content and metadata independently |
| Restoration | Reconstruct data and original modes |

[Return to navigation](#navigation)

<a id="configuration"></a>

## Configuration layer

Named remotes separate operational commands from physical paths. The shared local backend defines filesystem behaviour; aliases expose the source and backup disk. The following configuration represents the validated design, not a fresh inspection of the installed file.

### /home/initial/.config/rclone/rclone.conf

Verify the active configuration file:

```
rclone config file
```

Content example:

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

The local backend preserves links using Rclone's link representation, limits traversal to the source filesystem and supports metadata handling subject to platform and privilege constraints. <a id="cite-local"></a>([Rclone, n.d.-b](#ref-local)).

## **Verify the active configuration file**

```
rclone config file
```

## **Edit the configuration file**

```
nano ~/.config/rclone/rclone.conf
```

## **Recommended permissions**

```
chmod 700 ~/.config/rclone
chmod 600 ~/.config/rclone/rclone.conf
```

## **Verify the configured remotes**

```
rclone listremotes
```

Expected output:

```
osat-local:
home:
lenny:
```

[Return to navigation](#navigation)

<a id="backup"></a>

## Backup layer

The backup operation uses `rclone copy` to transfer new and changed files without automatically deleting destination-only files. Replaced destination objects are retained in a timestamped backup directory when applicable. <a id="cite-copy"></a>([Rclone, n.d.-d](#ref-copy)). The operation runs as the ordinary user, includes empty directories, and uses native transfer checks.

The operational guard checks the LENNY mount, expected UUID and ext4 filesystem, verifies the executable mapper and acquires a cooperative lock before running the copy. The following is the core command pattern, not a complete standalone script. Variables are supplied by the guarded operational environment, with a fresh UTC run identifier per execution.

~~~bash
"$RCLONE" copy home: lenny:home-backups/initial/current \
    --metadata --metadata-mapper "$MAPPER" \
    --links --one-file-system --create-empty-src-dirs \
    --backup-dir "lenny:home-backups/initial/versions/$STAMP" \
    --progress --stats 30s --log-level INFO \
    --log-file "$LOGDIR/$STAMP-copy.log"
~~~

[Return to navigation](#navigation)

<a id="metadata"></a>

## Metadata management layer

The Python metadata mapper adds owner-write permission to directory modes, preserving other supplied mode bits and leaving regular file modes unchanged. It uses POSIX type bits to distinguish directories. The persistent source manifest records original directory modes separately. Metadata-only changes may not cause an otherwise unchanged file to be transferred. <a id="cite-docs"></a>([Rclone, n.d.-a](#ref-docs)).

This is the native configuration layer of our OSAT Fluent Rclone Tool architecture.

The Python metadata mapper remains a separate executable:

```
/home/initial/.local/bin/osat-metadata-mapper-v0.1.0.py
```

The `rclone config file` command is authoritative if an alternative configuration path has been specified through an environment variable or command-line option.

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

| Object | Source mode | Backup mode |
|---|---|---|
| Private directory | 0500 | 0700 |
| Read-only directory | 0555 | 0755 |
| Private file | 0600 | 0600 |
| Executable file | 0755 | 0755 |
| Read-only file | 0444 | 0444 |

The manifest uses depth-first, NUL-terminated records consisting of an octal mode, a tab and a relative path. The root path is empty. A separate SHA-256 checksum protects against accidental manifest corruption. Capture takes place in the verified private metadata area, independently of copy. The manifest records modes only, not ownership, ACLs or extended attributes. A refreshed manifest should accompany the final accepted backup.

[Return to navigation](#navigation)

<a id="storage"></a>

## Storage layer

~~~text
/media/initial/LENNY/home-backups/initial/
├── current/
├── versions/<UTC-run-id>/
├── metadata/
│   ├── <UTC-run-id>-directory-modes.nul
│   └── <UTC-run-id>-directory-modes.nul.sha256
└── logs/
    ├── <UTC-run-id>-copy.log
    └── <UTC-run-id>-check.log
~~~

| Area | Responsibility |
|---|---|
| current | Latest copied files plus retained destination-only objects |
| versions | Previous destination objects retained during replacement |
| metadata | Source directory mode inventories and repair records |
| logs | Timestamped transfer and verification evidence |

Ordinary files are directly accessible using filesystem utilities. Rclone's encoded symbolic links require link-aware restoration. Historical versions are not complete snapshots. Restrict access to the backup hierarchy independently of the modes preserved inside it.

[Return to navigation](#navigation)

<a id="verification"></a>

## Verification layer

Native transfer checks provide routine assurance. Independent checks are separate operations and can compare the entire source or selected directories. Rclone check supports one-way and size-only comparisons. <a id="cite-check"></a>([Rclone, n.d.-c](#ref-check)).

| Method | Scope | Status |
|---|---|---|
| Native transfer verification | Transferred objects | Operational |
| Comprehensive check | Source and destination content | Available; whole-home check in progress |
| Targeted check | Selected directory content | Validated on representative directory |
| Quick size-only check | Presence and size | Available native option |
| Metadata audit | File and directory permissions | Representative checks validated; full audit pending |
| Recovery test | Restored files and modes | Representative test passed |

These are operational choices, not yet a packaged verification-mode interface. Full verification is appropriate before removing original data; it need not follow every routine incremental copy. A live filesystem is not a consistent snapshot. Application differences require classification and, where necessary, quiescent recopy and verification.

[Return to navigation](#navigation)

<a id="restoration"></a>

## Restoration layer

~~~mermaid
flowchart TD
    accTitle: Controlled restoration sequence
    accDescr: Restore files into a private writable workspace, check content, apply original directory permissions from deepest to shallowest, then verify permissions and accessible content. Manifest-driven application remains pending validation.
    A[Current backup] --> B[Private writable workspace]
    B --> C[Restore content with metadata mapper]
    C --> D[Verify restored content]
    E[Original directory modes] -.-> F[Apply modes depth first]
    D --> F
    F --> G[Verify permissions and content]
    classDef source fill:#ede9fe,stroke:#7c3aed,color:#4c1d95
    classDef process fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef validation fill:#fef3c7,stroke:#92400e,color:#451a03
    class A,E source
    class B,C,F process
    class D,G validation
~~~

Restoration copies data into a private workspace before applying restrictive modes. The outer workspace remains private (0700); the restored tree's original root mode should be applied only to a separate inner data root when appropriate. The representative test restored 62 files, applied original subdirectory modes using the source as reference, and passed a final content comparison. Applying modes from the persistent manifest without the original source is not yet validated. Such a procedure must reject unsafe paths and symlink traversal before changing permissions.

[Return to navigation](#navigation)

<a id="boundaries"></a>

## Operational boundaries

The architecture operates without sudo, avoids source permission changes, and prefers native functionality. It covers readable ordinary files on the selected filesystem, including hidden files, with symbolic links preserved rather than followed. Unsupported special objects and separate mounted filesystems are outside scope. The current backup is not encrypted by this architecture and is not a complete historical snapshot.

The Python mapper remains the operational implementation. A compiled mapper is a possible optimization, not an active dependency. Full metadata fidelity, hard-link preservation, application-consistent snapshots and independent disaster recovery have not been established. The successful incremental copy is not a substitute for completed verification before disk space reclamation.

[Return to navigation](#navigation)

<a id="resources"></a>

## Resources

- [Implementation status v0.1.0](osat-rclone-implementation-status-v0.1.0.md): companion evidence and recovery record, assuming both documents reside in the same directory.
- [Rclone documentation](https://rclone.org/docs/).
- [Rclone local backend](https://rclone.org/local/).
- [Mermaid flowchart syntax](https://mermaid.js.org/syntax/flowchart.html).

Text navigation is provided independently of Mermaid rendering. Mermaid link activation depends on the site's renderer and security policy; the document does not require enabling unsafe rendering settings.

[Return to navigation](#navigation)

<a id="references"></a>

## References

<a id="ref-docs"></a>

Rclone. (n.d.-a). *Documentation*. https://rclone.org/docs/ [Return to citation](#cite-docs).

<a id="ref-local"></a>

Rclone. (n.d.-b). *Local filesystem*. https://rclone.org/local/ [Return to citation](#cite-local).

<a id="ref-check"></a>

Rclone. (n.d.-c). *Rclone check*. https://rclone.org/commands/rclone_check/ [Return to citation](#cite-check).

<a id="ref-copy"></a>

Rclone. (n.d.-d). *Rclone copy*. https://rclone.org/commands/rclone_copy/ [Return to citation](#cite-copy).

[Return to navigation](#navigation)

<a id="license"></a>

## License

Documentation license pending project maintainer approval. Third-party software and documentation remain subject to their respective licenses.

[Return to navigation](#navigation)
