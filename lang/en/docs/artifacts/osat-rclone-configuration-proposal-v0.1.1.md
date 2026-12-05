---
title: "Configuration-first Rclone home directory backups"
dc:
  title: "Configuration-first Rclone home directory backups"
  identifier: osat-rclone-configuration-proposal-v0.1.1
  date: 2026-12-02
  language: en-CA
  subject: [Rclone, OSAT, Linux, backup, metadata, configuration]
  description: "A configuration-first proposal and isolated validation plan for user-managed home directory backups."
  type: Text
  format: text/markdown
  rights: CC BY 4.0
sat:
  version: 0.1.1
  status: draft
  related: rclone-home-directory-backup-v0.1.2
---

# Configuration-first Rclone home directory backups

## Revision notes

Version 0.1.1 expands the native local backend configuration review and adds an isolated test of `--no-update-dir-modtime` before the mapper fallback. No production changes or new runtime test results are claimed.

## Purpose

Evaluate whether native Rclone configuration can simplify the OSAT Fluent Rclone Tool before introducing further custom metadata code. This proposal supplements the existing backup guide, version 0.1.2. It does not authorize changes to the existing LENNY backup.

The desired outcome is a user-managed, non-destructive incremental backup of `/home/initial`, preserving ordinary readable files and their supported metadata, with historical file versions and independent verification. No sudo, source permission changes or ordinary-file exclusions are proposed for production.

<a id="process-map"></a>

## Process map

~~~mermaid
flowchart TD
    accTitle: Configuration-first backup validation
    accDescr: Inspect native options, create an isolated configuration, compare native and mapped copies, validate metadata and content, then decide whether to deploy.
    A[Inspect installed capabilities] --> B[Create isolated configuration]
    B --> C[Test native metadata policy]
    C --> D{Native policy sufficient?}
    D -->|Yes| F[Validate incremental and restore tests]
    D -->|No| E[Test robust metadata mapper]
    E --> F
    F --> G{All acceptance tests pass?}
    G -->|No| H[Diagnose and revise]
    H --> C
    G -->|Yes| I[Plan controlled LENNY recovery]
    click A href "#inspect" "Inspect capabilities"
    click B href "#config" "Create configuration"
    click C href "#tests" "Run tests"
    click E href "#mapper" "Mapper fallback"
    click F href "#acceptance" "Acceptance tests"
    click H href "#findings" "Diagnostic findings"
    click I href "#deployment" "Deployment gate"
    classDef prep fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef action fill:#dcfce7,stroke:#166534,color:#14532d
    classDef decision fill:#fef3c7,stroke:#92400e,color:#451a03
    classDef failure fill:#fee2e2,stroke:#991b1b,color:#450a0a
    class A,B prep
    class C,E,F,I action
    class D,G decision
    class H failure
~~~

Text navigation: [Findings](#findings), [Capabilities](#inspect), [Configuration](#config), [Architecture](#architecture), [Tests](#tests), [Mapper](#mapper), [Acceptance](#acceptance), [Deployment](#deployment), [References](#references). This alternative remains usable when Mermaid interaction is disabled.

<a id="findings"></a>

## Established findings

The following observations come from the operator's December 2, 2026 test results, not from upstream documentation.

| Observation | Result |
| --- | --- |
| Rclone executable | `/home/initial/.local/bin/rclone` |
| Reported version | 1.76.0 |
| Source | `/home/initial` |
| External disk | `/media/initial/LENNY` |
| Filesystem | ext4 |
| Filesystem UUID | `241a200c-7814-486d-b2cf-b42377d18f58` |
| Initial transfer | 249.990 GiB in 45m 30.8s |
| Final copy errors | 61,707 |
| Permission-denied log occurrences | 160,811, including retry summaries |
| Go module cache occurrences | 160,758 |
| OSAT directory occurrences | 51, still requiring investigation |
| Independent full verification | Not completed |

The isolated native metadata test reproduced the failure with a mode 0555 directory. Removing metadata allowed content transfer but did not preserve the directory mode. The corrected mapper preserved regular file modes and produced writable directories. The subsequent incremental copy retained the previous version and passed a five-file content check, but the command returned an error when a mapper request lacked the `Metadata` field.

The absence of `rclone.conf` is not established as a cause. Local paths work without configured remotes. Configuration can centralize policy, but cannot automatically change the order in which permissions are applied.

[Return to process map](#process-map)

<a id="inspect"></a>

## Inspect installed capabilities

Run these read-only commands as `initial`:

~~~bash
RCLONE=/home/initial/.local/bin/rclone
"$RCLONE" version
"$RCLONE" config file
"$RCLONE" config paths
"$RCLONE" help backend local
"$RCLONE" help backend alias
"$RCLONE" help flags | grep -Ei 'metadata|permission|mode|directory|symlink|one.file.system|links|specials'
~~~

<a id="cite-config-paths"></a> The config paths command identifies the paths used by Rclone ([Rclone, n.d.-f](#ref-config-paths)). The installed binary is the authority for supported options; online documentation may describe a different version.

Look specifically for any native setting that defers directory permission application, or allows directory modes to be managed separately from regular file modes. No documented local backend setting reviewed for this proposal establishes that capability. Do not assume a global metadata switch or static metadata assignment can selectively fix directory permissions.

[Return to process map](#process-map)

<a id="config"></a>

## Proposed native configuration

<a id="cite-alias"></a> An alias remote names an existing remote or local directory ([Rclone, n.d.-a](#ref-alias)). Use a named local backend for reusable filesystem options, and an alias for the source path.

<a id="cite-local"></a> The local backend exposes configuration keys for symlink handling, filesystem boundaries and warning behavior. These keys are distinct from the spelling of their command-line flags ([Rclone, n.d.-d](#ref-local)).

| Native configuration key | Proposed value | Purpose |
| --- | --- | --- |
| `type` | `local` | Local filesystem backend |
| `one_file_system` | `true` | Avoid traversal onto other devices |
| `links` | `true` | Preserve links rather than follow their targets |
| `copy_links` | `false` | Do not dereference links |
| `skip_specials` | `false` | Keep warnings for unsupported special objects |
| `no_check_updated` | `false` | Keep source change detection enabled |
| `skip_links` | `false` | Retain warnings when links are skipped |
| `no_set_modtime` | `false` | Retain modification-time handling |
| `metadata_restore_special_bits` | `false` | Do not restore special permission bits |
| `fatal_if_no_space` | `true` | Stop on insufficient destination space |
| `time_type` | `mtime` | Use modification time |

Same-device bind mounts may not be excluded by the filesystem boundary option. Inspect mounted subtrees separately. The invalid `--local-skip-specials` flag from the earlier guide must not be reused.

### Candidate production configuration

The following is a proposed INI fragment for `/home/initial/.config/rclone/rclone.conf`, not a command to overwrite that file. Test the isolated configuration first. If a real config already exists, merge new sections carefully and preserve its permissions and existing remotes.

~~~ini
[osat-local]
type = local
one_file_system = true
links = true
copy_links = false
skip_specials = false
no_check_updated = false
skip_links = false
no_set_modtime = false
metadata_restore_special_bits = false
fatal_if_no_space = true
time_type = mtime

[osat-home]
type = alias
remote = osat-local:/home/initial
~~~

The destination will use `osat-local:./home-backups/initial/current` after the orchestration script enters and validates the mounted filesystem. This preserves the original script's relative-path safety design. An optional absolute LENNY alias can be useful for inspection but does not verify that LENNY is mounted, and must not be used for unattended writes without a guard.

### Default local backend alternative

The special `[local]` section can configure ordinary local paths. Prefer the dedicated `[osat-local]` profile above to avoid changing unrelated operations. The following alternative is illustrative, not an additional required configuration. Confirm support and scope with the installed binary before adoption. <a id="cite-local-default"></a> ([Rclone, n.d.-d](#ref-local)).

~~~ini
[local]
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

### Global options and precedence

<a id="cite-docs"></a> Rclone documents `global.` settings that can change process-wide options during remote creation, and `override.` settings scoped to remote initialization. Conflicting global settings can depend on remote initialization order ([Rclone, n.d.-b](#ref-docs)).

For example, the following syntax is documented, but is deliberately not part of the initial profile:

~~~ini
# Illustrative only; do not enable for production yet.
global.metadata = true
global.metadata_mapper = /home/initial/.local/bin/rclone-metadata-mapper
~~~

Keep metadata, mapper selection, backup history and verification explicit on command lines until tests demonstrate consistent behavior. A single setting on a named remote is not an isolated backup or restore policy. Avoid broad global overrides and do not enable metadata filtering to exclude problematic files.

[Return to process map](#process-map)

<a id="architecture"></a>

## Proposed architecture

~~~mermaid
flowchart LR
    accTitle: Configuration and orchestration responsibilities
    accDescr: Native configuration and an optional mapper feed Rclone; the orchestrator validates the disk and controls backup, history and verification.
    A[User command] --> B[Backup orchestrator]
    C[Native rclone.conf] --> D[Rclone]
    B --> E[Mount and UUID checks]
    E --> D
    F[Optional metadata mapper] --> D
    D --> G[Current files]
    D --> H[Historical versions]
    D --> I[Verification logs]
    B -. future .-> J[Original metadata manifest]
    classDef cfg fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef run fill:#dcfce7,stroke:#166534,color:#14532d
    classDef store fill:#ede9fe,stroke:#6d28d9,color:#3b0764
    class C,F cfg
    class A,B,D,E run
    class G,H,I,J store
~~~

| Component | Responsibility |
| --- | --- |
| `rclone.conf` | Native backend settings and named source |
| Existing Bash script | Disk identity, lock, operation mode, history, logs and verification |
| Optional mapper | Selective directory permission transformation |
| Future manifest | Original directory modes and other restoration metadata |

KISS: do not introduce a second configuration file, JSON policy engine or Rust implementation until a concrete requirement justifies it. A separate backup profile can be introduced when multiple disks or users need it.

[Return to process map](#process-map)

<a id="tests"></a>

## Isolated configuration tests

These commands create a new temporary directory and never access LENNY. Run them in the same Bash session. Keep the previous tests intact.

~~~bash
umask 077
RCLONE=/home/initial/.local/bin/rclone
LAB=$(mktemp -d /tmp/osat-rclone-config.XXXXXXXX)
CFG="$LAB/rclone.conf"
mkdir -p "$LAB/source/readonly" "$LAB/source/empty"
printf 'Original content\n' > "$LAB/source/readonly/test.txt"
printf 'Synthetic private data\n' > "$LAB/source/private-key"
printf '#!/bin/sh\nexit 0\n' > "$LAB/source/executable"
chmod 600 "$LAB/source/private-key"
chmod 755 "$LAB/source/executable"
ln -s readonly/test.txt "$LAB/source/link"
chmod 555 "$LAB/source/readonly"
cat > "$CFG" <<CONFIG
[osat-local]
type = local
one_file_system = true
links = true
copy_links = false
skip_specials = false
no_check_updated = false
skip_links = false
no_set_modtime = false
metadata_restore_special_bits = false
fatal_if_no_space = true
time_type = mtime

[osat-test]
type = alias
remote = osat-local:$LAB/source
CONFIG
chmod 600 "$CFG"
"$RCLONE" --config "$CFG" listremotes
"$RCLONE" --config "$CFG" lsf osat-test: -R
~~~

Confirm both remotes appear and the link is represented correctly. If alias/backend settings do not behave as expected, use the explicit `--links --one-file-system` flags for both sides as a control and record the difference.

### Native metadata reproduction

~~~bash
"$RCLONE" --config "$CFG" copy osat-test: \
  "osat-local:$LAB/native" --metadata --create-empty-src-dirs \
  --retries 1 -v
printf 'Native copy exit: %s\n' "$?"
~~~

An error is expected on versions exhibiting the previously observed directory mode problem. If it succeeds, inspect modes and repeat an incremental test before concluding that configuration resolves the issue.

### Native directory timestamp suppression test

<a id="cite-flags"></a> The `--no-update-dir-modtime` option disables directory modification-time updates. It is not documented as a switch to defer directory permission restoration ([Rclone, n.d.-c](#ref-flags)). Test it with metadata enabled before introducing custom code. Use a fresh destination to avoid interference from earlier read-only directories.

~~~bash
mkdir -p "$LAB/native-no-dir-modtime"
"$RCLONE" --config "$CFG" copy osat-test: \
  "osat-local:$LAB/native-no-dir-modtime" --metadata --links \
  --no-update-dir-modtime --create-empty-src-dirs --retries 1 -v
printf 'Native timestamp suppression exit: %s\n' "$?"
find "$LAB/native-no-dir-modtime" -printf '%m %y %P\n'
"$RCLONE" --config "$CFG" check osat-test: \
  "osat-local:$LAB/native-no-dir-modtime" --links --one-way
printf 'Check exit: %s\n' "$?"
~~~

If the copy fails, continue to the control and mapper tests. If it succeeds, verify regular file modes, directory modes, links and empty directories, then repeat with a modified and a new file and a fresh history path. Directory timestamp preservation is intentionally not guaranteed with this flag; a successful transfer alone is not sufficient for adoption. Record the result and any trade-offs. Do not use this flag in production without validation.

~~~mermaid
flowchart TD
    accTitle: Native metadata test decision
    accDescr: Test native metadata with directory timestamp suppression, validate results, and use the mapper only if native behaviour is insufficient.
    A[Native configuration] --> B[Test directory timestamp suppression]
    B --> C{Copy and verification pass?}
    C -->|Yes| D[Inspect permissions and incremental behaviour]
    C -->|No| E[Metadata-free control]
    D --> F{Metadata requirements met?}
    F -->|Yes| G[Proceed to acceptance tests]
    F -->|No| H[Robust mapper fallback]
    E --> H
    click G href "#acceptance" "Acceptance criteria"
    click H href "#mapper" "Mapper fallback"
    classDef prep fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef action fill:#dcfce7,stroke:#166534,color:#14532d
    classDef decision fill:#fef3c7,stroke:#92400e,color:#451a03
    class A,B prep
    class D,E,G,H action
    class C,F decision
~~~

### Metadata-free control

~~~bash
"$RCLONE" --config "$CFG" copy osat-test: \
  "osat-local:$LAB/control" --create-empty-src-dirs --retries 1 -v
printf 'Control copy exit: %s\n' "$?"
"$RCLONE" --config "$CFG" check osat-test: \
  "osat-local:$LAB/control" --one-way --links
find "$LAB/control" -printf '%m %y %P\n'
~~~

A successful content check alone does not establish permission fidelity. The control is diagnostic only.

[Return to process map](#process-map)

<a id="mapper"></a>

## Fallback metadata policy

<a id="cite-mapper"></a> Rclone's external mapper accepts JSON input and produces destination metadata. Calls can occur concurrently and for many objects ([Rclone, n.d.-b](#ref-docs)). The following fallback incorporates the observed missing-field correction from the sixth test proposal. It is still experimental.

~~~bash
cat > "$LAB/metadata-mapper.py" <<'PY'
#!/usr/bin/env python3
import json
import stat
import sys

request = json.load(sys.stdin)
metadata = request.get("Metadata")
if metadata is None:
    metadata = {}
if not isinstance(metadata, dict):
    raise ValueError("Metadata must be an object")
if "mode" in metadata:
    mode = int(metadata["mode"], 8)
    if stat.S_ISDIR(mode):
        mode |= stat.S_IWUSR
        metadata["mode"] = format(mode, "07o")
json.dump({"Metadata": metadata}, sys.stdout)
PY
chmod 700 "$LAB/metadata-mapper.py"
printf '%s\n' '{}' | "$LAB/metadata-mapper.py"
printf '%s\n' '{"Metadata":{"mode":"040555"}}' | "$LAB/metadata-mapper.py"
printf '%s\n' '{"Metadata":{"mode":"0100600"}}' | "$LAB/metadata-mapper.py"
~~~

Expected outputs contain empty metadata, mode `0040755`, and unchanged mode `0100600`, respectively. Owner-write alone does not make arbitrary inaccessible directories traversable; this policy targets the observed mode 0555 failure, not every possible permission arrangement.

~~~bash
"$RCLONE" --config "$CFG" copy osat-test: \
  "osat-local:$LAB/mapped" --metadata \
  --metadata-mapper "$LAB/metadata-mapper.py" \
  --create-empty-src-dirs --retries 1 -vv --dump mapper
printf 'Mapped copy exit: %s\n' "$?"
~~~

Only use mapper debugging on synthetic data because logs may contain sensitive paths and attributes. Continue only if the copy exits zero.

~~~bash
chmod u+w "$LAB/source/readonly"
printf 'Modified content for version two\n' > "$LAB/source/readonly/test.txt"
printf 'New content\n' > "$LAB/source/readonly/new.txt"
chmod 600 "$LAB/source/readonly/new.txt"
chmod 555 "$LAB/source/readonly"
STAMP=$(date -u +%Y%m%dT%H%M%S%NZ)
HISTORY="$LAB/versions/$STAMP"
"$RCLONE" --config "$CFG" copy osat-test: \
  "osat-local:$LAB/mapped" --metadata \
  --metadata-mapper "$LAB/metadata-mapper.py" \
  --backup-dir "osat-local:$HISTORY" \
  --create-empty-src-dirs --retries 1 -vv --dump mapper
printf 'Incremental exit: %s\n' "$?"
~~~

A zero exit is required, even if all files were copied. The missing-field correction must also preserve directory modification times; a successful JSON unit test does not establish that behavior.

[Return to process map](#process-map)

<a id="acceptance"></a>

## Acceptance criteria and verification

<a id="cite-check"></a> A one-way Rclone check allows destination-only content and compares source files with their destination counterparts ([Rclone, n.d.-e](#ref-check)). It does not verify original directory modes, empty directories or every metadata field.

~~~bash
"$RCLONE" --config "$CFG" check osat-test: \
  "osat-local:$LAB/mapped" --links --one-way
printf 'Check exit: %s\n' "$?"
stat -c '%a %y %n' "$LAB/source/readonly" "$LAB/mapped/readonly"
stat -c '%a %n' "$LAB/mapped/private-key" "$LAB/mapped/executable" \
  "$LAB/mapped/readonly/new.txt"
test -d "$LAB/mapped/empty" && echo 'Empty directory present'
test -L "$LAB/mapped/link" && readlink "$LAB/mapped/link"
cat "$HISTORY/readonly/test.txt"
cat "$LAB/mapped/readonly/test.txt"
~~~

| Acceptance criterion | Expected |
| --- | --- |
| Initial and incremental copy | Exit 0 |
| Independent check | Exit 0, zero differences |
| Private key and new private file | 0600 |
| Executable | 0755 |
| Read-only source directory | Unchanged at 0555 |
| Mapped destination directory | 0755 |
| Directory modification time | Matches source |
| Empty directory | Present |
| Symbolic link | Actual link with correct target |
| Previous version | Original content |
| Current version | Modified content |
| Metadata-only changes | Test separately; not guaranteed by copy |
| Restore | Test into fresh staging directory; original modes applied after populating contents |

Benchmark native versus mapped copies on representative small-file trees using fresh destinations and `/usr/bin/time`, recording elapsed time, object count and exit status. No performance claim is made yet. Retaining original directory modes in a versioned manifest is required before claiming faithful restoration; the mapper does not retain them itself.

[Return to process map](#process-map)

<a id="deployment"></a>

## Deployment gate and existing backup recovery

<a id="cite-copy"></a> Use `copy` for incremental file transfer and explicit version history rather than a source-deletion mirror ([Rclone, n.d.-g](#ref-copy)). Overwrites and internal replacement operations can still occur; inspect logs and archives before interpreting deletion counters.

Only after acceptance tests pass should the existing backup be considered for repair. Confirm the OSAT permission errors separately. Close applications or use a quiescent source. Validate the mount, UUID and filesystem immediately before operations. Keep the private backup root at mode 0700, and use a trusted destination without unexpected symlinks or nested mounts. Inventory destination directories requiring owner-write access before any controlled repair; never run a recursive chmod against the source or the entire external disk.

The following is a read-only preflight, not a repair command:

~~~bash
(
  set -euo pipefail
  DISK=/media/initial/LENNY
  UUID=241a200c-7814-486d-b2cf-b42377d18f58
  mountpoint -q -- "$DISK"
  cd -- "$DISK"
  [[ $(findmnt -n -M "$DISK" -o UUID) == "$UUID" ]]
  [[ $(findmnt -n -M "$DISK" -o FSTYPE) == ext4 ]]
  [[ -d ./home-backups/initial/current ]]
  find ./home-backups/initial/current -xdev -type d ! -perm -u=w -printf '%m %p\n' | head -n 30 || true
)
~~~

The preview is limited to 30 paths and is not a complete inventory. The eventual repair script must retain locking, check the actual destination path and mount identity, and preserve historical data. Do not delete original files or the existing backup until the repaired backup, independent content verification and restoration testing succeed.

## Validation roadmap

| Milestone | Status |
| --- | --- |
| Native metadata failure reproduced | Passed |
| Metadata-free control | Passed |
| Corrected mapper initial copy | Passed |
| Incremental file content and history | Passed |
| Incremental command exit | Failed in fifth test |
| Installed configuration inspection | Pending |
| Named remote configuration tests | Pending |
| Native directory timestamp suppression test | Pending |
| Robust mapper and timestamp test | Pending |
| Symlink and empty directory tests | Pending |
| Performance benchmark | Pending |
| Original metadata manifest and restoration | Pending |
| OSAT errors investigation | Pending |
| Controlled LENNY repair | Blocked pending tests |
| Full backup verification | Pending |
| Main guide 0.1.3 | Proposed after validation |

[Return to process map](#process-map)

## Resources

- [Rclone global flags](https://rclone.org/flags/)
- [Rclone configuration commands](https://rclone.org/commands/rclone_config/)
- [Rclone metadata mapper](https://rclone.org/docs/#metadata-mapper)
- [Rclone local backend](https://rclone.org/local/)

<a id="references"></a>

## References

<a id="ref-alias"></a>

Rclone. (n.d.-a). *Alias*. https://rclone.org/alias/ [Return to citation](#cite-alias).

<a id="ref-docs"></a>

Rclone. (n.d.-b). *Documentation*. https://rclone.org/docs/ [Return to global configuration citation](#cite-docs) | [Return to mapper citation](#cite-mapper).

<a id="ref-flags"></a>

Rclone. (n.d.-c). *Global flags*. https://rclone.org/flags/ [Return to citation](#cite-flags).

<a id="ref-local"></a>

Rclone. (n.d.-d). *Local filesystem*. https://rclone.org/local/ [Return to native options citation](#cite-local) | [Return to default backend citation](#cite-local-default).

<a id="ref-check"></a>

Rclone. (n.d.-e). *Rclone check*. https://rclone.org/commands/rclone_check/ [Return to citation](#cite-check).

<a id="ref-config-paths"></a>

Rclone. (n.d.-f). *Rclone config paths*. https://rclone.org/commands/rclone_config_paths/ [Return to citation](#cite-config-paths).

<a id="ref-copy"></a>

Rclone. (n.d.-g). *Rclone copy*. https://rclone.org/commands/rclone_copy/ [Return to citation](#cite-copy).

[Return to process map](#process-map)

## License

Original proposal text and example code are provided under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/). Referenced materials retain their respective licenses.
