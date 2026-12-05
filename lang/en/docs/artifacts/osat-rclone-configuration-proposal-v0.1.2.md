---
title: "Configuration-first Rclone home directory backups"
dc:
  title: "Configuration-first Rclone home directory backups"
  identifier: osat-rclone-configuration-proposal-v0.1.2
  date: 2026-12-02
  language: en-CA
  subject: [Rclone, OSAT, Linux, backup, metadata, configuration]
  description: "A configuration-first proposal and isolated validation plan for user-managed home directory backups."
  type: Text
  format: text/markdown
  rights: CC BY 4.0
sat:
  version: 0.1.2
  status: functional-tests-passed-production-pending
  related: rclone-home-directory-backup-v0.1.2
---

# Configuration-first Rclone home directory backups

## Revision notes

Version 0.1.2 incorporates the December 2, 2026 automated integration results from flow, preserves the tested Python reference, adds a Go candidate and benchmark, and introduces a gated recovery runbook. No production repair or full backup success is claimed.

## Purpose

Evaluate whether native Rclone configuration can simplify the OSAT Fluent Rclone Tool before introducing further custom metadata code. This proposal supplements the existing backup guide, version 0.1.2. The recovery runbook requires explicit operator review and separate authorization before any writes to the existing LENNY backup.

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

Additional navigation: [Performance benchmark](#benchmark), [OSAT error investigation](#osat-errors), [Controlled recovery and restoration](#recovery-runbook).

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


### Automated integration results on flow

The operator ran `osat-rclone-config-test-v0.1.0.sh` with Rclone v1.76.0, Linux Mint 22.3, kernel 7.0.0-43-generic and Go 1.27.3. The isolated test was retained at `/tmp/osat-rclone-test.E4TWSsXe`. These are operator-provided runtime results, not tests executed by the document author.

| Test | Exit | Result |
| --- | --- | --- |
| Named source listing | 0 | Passed |
| Native copy and check | 1 each | Expected failure |
| Native no-dir-modtime copy and check | 1 each | Workaround rejected |
| Metadata-free copy and check | 0 each | Contents passed; executable mode lost |
| Mapped initial copy and check | 0 each | Four matching objects |
| Mapped incremental copy and check | 0 each | Five matching objects |
| Directory, private, executable, new private modes | 0 each | Passed |
| Directory timestamp | 0 | Passed |
| Empty directory, symbolic link, link target | 0 each | Passed |
| Archived and current content | 0 each | Passed |

All fourteen mapped-copy and associated checks passed. The debug trace showed `IsDir: false` on a directory with mode `40555`, confirming the need to use file-type bits. An incremental directory request omitted `Metadata`; the mapper returned an empty metadata object and the timestamp test passed. Temporary rename operations and archive movements can invoke the mapper again. The control created executable files with mode 0600 rather than 0755. Thus neither native timestamp suppression nor removing metadata satisfies the requirements. The test did not establish preservation of all metadata, general restore correctness, or production performance.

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

<a id="cite-mapper"></a> Rclone's external mapper accepts JSON input and produces destination metadata. Calls can occur concurrently and for many objects ([Rclone, n.d.-b](#ref-docs)). The following fallback incorporates the observed missing-field correction from the sixth test proposal. The robust Python implementation passed the automated initial and incremental integration tests on flow. Original directory modes are deliberately transformed and require separate retention.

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

Benchmark native versus mapped copies on representative small-file trees using fresh destinations and `/usr/bin/time`, recording elapsed time, object count and exit status. The observed Python latency is documented below; comparative performance remains unmeasured. Retaining original directory modes in a versioned manifest is required before claiming faithful restoration; the mapper does not retain them itself.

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

<a id="benchmark"></a>

## Performance benchmark

The operator's automated test recorded about 14 to 15 ms per Python invocation, including invocations on temporary files, renames, historical moves and directories. One invocation per 1,556,692 files would accumulate about 6.5 hours of invocation latency if serialized; two would accumulate about 13 hours. These are not elapsed-time predictions. Concurrency, disk I/O and directory calls matter.

The companion `osat-rclone-benchmark-v0.1.0.sh` compares native metadata, the reference Python mapper and a standard-library Go mapper. Go was selected for a dependency-free compiled prototype; this is not a language benchmark or a final implementation choice. The two datasets use the same generated files, with writable or read-only directories. Native metadata on writable directories is the performance baseline; native metadata on read-only directories is a failure control, not a valid throughput comparison. Three repetitions rotate execution order. Copy time, CPU time, peak RSS, exit status, content verification and mode validation are recorded separately. Directory timestamps and links were exercised by the earlier functional suite, not by this benchmark.

Keep the benchmark and both mapper source files together. Go, Python 3, GNU time and Rclone must be available. No network dependencies are required by the Go source.

~~~bash
chmod 700 osat-rclone-benchmark-v0.1.0.sh
N=2000 REPEATS=3 ./osat-rclone-benchmark-v0.1.0.sh
~~~

Send `results.csv` and `results.log` from the reported temporary directory. Compare median copy time only for rows with all three exit codes zero. Increase N to 10000 if useful after inspecting free space. Data is synthetic and retained for inspection; no LENNY access occurs. This benchmark is prepared but not executed on flow. The Go source compiled locally and matched the Python reference on seven valid protocol examples; Rclone integration of Go is not yet established. Retain Python until the compiled implementation passes functional regression tests, including incremental history and missing metadata.

[Return to process map](#process-map)

<a id="osat-errors"></a>

## Investigate OSAT permission errors

Of 160,811 permission-denied log occurrences, 160,758 name the Go cache, 51 name `.local/share/osat`, and two are retry summaries. The OSAT errors cannot be classified further without their actual log lines. Run the companion read-only diagnostic script:

~~~bash
chmod 700 osat-permission-diagnostics-v0.1.0.sh
./osat-permission-diagnostics-v0.1.0.sh
~~~

The script prints matching log records and non-owner-writable directory modes in the source and destination OSAT trees. Examine the actual failing path and its ancestors with `namei -l`, `stat` and, if available, `getfacl`. A destination `openat ...partial` or `mkdirat` failure under a mode 0555 ancestor supports the known failure mechanism; a source `lstat`, source read failure, different ownership or ACL needs separate investigation. Do not chmod the source. Do not treat the 51 entries as 51 unique files. Redact sensitive names before sharing logs. This investigation remains open until the operator supplies the output.

[Return to process map](#process-map)

<a id="recovery-runbook"></a>

## Controlled LENNY repair and full verification

~~~mermaid
flowchart TD
    accTitle: Controlled LENNY recovery
    accDescr: Resolve OSAT errors and benchmark mapper, inspect disk and destination, prepare permissions, dry run, copy and check, then restore and verify.
    A[Benchmark and OSAT diagnosis] --> B[Inspect guarded destination]
    B --> C{Review and authorize repair}
    C -->|Yes| D[Record modes and enable owner write]
    C -->|No| X[Stop]
    D --> E[Dry run]
    E --> F[Incremental copy and archive]
    F --> G{Copy and content check pass?}
    G -->|No| X
    G -->|Yes| H[Staged restoration and mode checks]
    H --> I{Restore passes?}
    I -->|No| X
    I -->|Yes| J[Review before reclaiming space]
    classDef prep fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef action fill:#dcfce7,stroke:#166534,color:#14532d
    classDef decision fill:#fef3c7,stroke:#92400e,color:#451a03
    classDef stop fill:#fee2e2,stroke:#991b1b,color:#450a0a
    class A,B prep
    class D,E,F,H,J action
    class C,G,I decision
    class X stop
~~~

The companion `osat-lenny-recovery-v0.1.0.sh` is a candidate for review, not a validated production release. It defaults to inspection, requires the known UUID and ext4, checks ownership of repository roots, rejects nested mounts, shares the previous script's lock and uses a temporary empty Rclone configuration with explicit operational flags to avoid unrelated user configuration overrides. Named configuration was validated in the lab, but the recovery script deliberately keeps relative local destination paths while pinning the mounted disk as its working directory. It requires a trusted destination, no other writers, and a quiescent source. Review source nested mounts, including same-device bind mounts, separately. Close Brave and other active applications. The script does not alter original source permissions, remove original files or prune backup history.

Before writing, inspect destination read-only directories, confirm OSAT diagnoses, make a second independent copy of critical data if possible, and review available space. Preserve existing history. The preparation step records a NUL-delimited inventory of pre-existing destination directory modes, then adds owner-write only to user-owned destination directories lacking it. This deliberately changes destination modes; it is not a snapshot or rollback guarantee. Never run this against the entire disk or the source. If the destination has untrusted symlinks, ACL restrictions, unowned files or unexpected mounts, stop and investigate. The script checks top-level path components but is not hardened against concurrent hostile changes.

Install the validated Python reference (or the compiled mapper only after its regression tests pass):

~~~bash
install -m 700 osat-metadata-mapper-v0.1.0.py /home/initial/.local/bin/osat-metadata-mapper-v0.1.0.py
chmod 700 osat-lenny-recovery-v0.1.0.sh
./osat-lenny-recovery-v0.1.0.sh --inspect
~~~

Only after reviewing inspection and benchmark results, run each step separately and stop on nonzero exit:

~~~bash
./osat-lenny-recovery-v0.1.0.sh --prepare
./osat-lenny-recovery-v0.1.0.sh --dry-run
./osat-lenny-recovery-v0.1.0.sh --run
~~~

The run captures a NUL-delimited source directory mode inventory (`mode`, tab, relative path, NUL), copies using `--backup-dir` with a unique history directory, and invokes independent one-way verification only after a successful copy. The inventory is not a full metadata manifest and is not atomic with a live source. Preserve it alongside the logs. A subsequent independent check can be run with `--verify`. Inspect the exact copy and check log exit results; the copy count alone does not prove completeness. Directory-only metadata changes and unchanged file modes still require auditing. Verification does not validate ACLs, extended attributes, hard links, or directory modes. Do not reclaim source space yet.

### Representative restoration test

After successful full verification, use a small, known directory (the Go module below is an example) and a separate staging path outside the source, with adequate free space. The mapper keeps staged directories writable during transfer. Compare modes to the still-present source; this live-source comparison is a test, not a general disaster restoration tool. Restore original directory modes deepest first only after content verification. The following commands assume a trusted source and staging directory and use the Python reference. Run as initial, with no concurrent writers. Do not execute restored programs.

~~~bash
(
  set -euo pipefail
  umask 077
  RCLONE=/home/initial/.local/bin/rclone
  MAPPER=/home/initial/.local/bin/osat-metadata-mapper-v0.1.0.py
  DISK=/media/initial/LENNY
  mountpoint -q -- "$DISK"
  cd -- "$DISK"
  [[ $(findmnt -n -M "$DISK" -o UUID) == 241a200c-7814-486d-b2cf-b42377d18f58 ]]
  REL=go/pkg/mod/dario.cat/mergo@v1.0.2
  ORIGINAL=/home/initial/$REL
  BACKUP=./home-backups/initial/current/$REL
  STAGE=$(mktemp -d /tmp/osat-restore.XXXXXXXX)
  mkdir "$STAGE/files"
  : > "$STAGE/rclone.conf"
  "$RCLONE" --config "$STAGE/rclone.conf" copy "$BACKUP" "$STAGE/files" \
    --metadata --metadata-mapper "$MAPPER" --links --create-empty-src-dirs
  "$RCLONE" --config "$STAGE/rclone.conf" check "$ORIGINAL" "$STAGE/files" --links --one-way
  python3 - "$ORIGINAL" "$STAGE/files" <<'PY'
import os, stat, sys
from pathlib import Path
source, dest = map(Path, sys.argv[1:])
for root, dirs, files in os.walk(source, topdown=False, followlinks=False):
    p = Path(root)
    for name in dirs + files:
        a = p / name
        b = dest / a.relative_to(source)
        sm, dm = a.lstat().st_mode, b.lstat().st_mode
        assert stat.S_IFMT(sm) == stat.S_IFMT(dm), str(a)
        if stat.S_ISLNK(sm):
            assert os.readlink(a) == os.readlink(b), str(a)
        elif stat.S_ISREG(sm):
            assert stat.S_IMODE(sm) == stat.S_IMODE(dm), str(a)
    b = dest / p.relative_to(source)
    assert b.is_dir() and not b.is_symlink(), str(b)
    b.chmod(stat.S_IMODE(p.stat().st_mode) & 0o777)
    assert stat.S_IMODE(b.stat().st_mode) == (stat.S_IMODE(p.stat().st_mode) & 0o777)
print('Representative modes and link targets passed')
PY
  printf 'Retained restoration: %s\n' "$STAGE"
)
~~~

Repeat with a small directory containing a private file, executable, symlink and empty directory, checking them individually. Test an actual historical version by copying it into a separate staging directory and comparing with a known prior digest or content. A full restore requires sufficient separate capacity and a restoration tool that consumes the saved source metadata inventory rather than consulting the original. No full restoration has been performed. A representative restore does not prove a point-in-time reconstruction, because current retains destination-only files and historical directories are partial archives.

[Return to process map](#process-map)

## Validation roadmap

| Milestone | Status |
| --- | --- |
| Native metadata failure reproduced | Passed |
| Metadata-free control | Passed |
| Corrected mapper initial copy | Passed |
| Incremental file content and history | Passed |
| Incremental command exit | Passed in automated retest |
| Installed configuration inspection | Pending |
| Named remote configuration tests | Passed |
| Native directory timestamp suppression test | Failed; workaround rejected |
| Robust mapper and timestamp test | Passed |
| Symlink and empty directory tests | Passed |
| Performance benchmark | Script prepared; runtime pending |
| Original metadata manifest and restoration | Pending |
| OSAT errors investigation | Pending |
| Controlled LENNY repair | Candidate prepared; blocked pending review |
| Full backup verification | Pending |
| Main guide 0.1.3 | Proposed after validation |

[Return to process map](#process-map)

## Resources

Companion files: `osat-metadata-mapper-v0.1.0.py`, `osat-metadata-mapper-v0.1.0.go`, `osat-rclone-benchmark-v0.1.0.sh`, `osat-permission-diagnostics-v0.1.0.sh` and `osat-lenny-recovery-v0.1.0.sh`.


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
