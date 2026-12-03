```bash
/home/initial/.local/bin/backup-home.sh --run
Transferred:      290.457 KiB / 131.408 MiB, 0%, 0 B/s, ETA -
Transferred:      290.457 KiB / 131.408 MiB, 0%, 0 B/s, ETA -
Transferred:      290.457 KiB / 131.408 MiB, 0%, 290.436 KiB/s, ETA 7m42s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 290.436 KiB/s, ETA 7m42s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 145.218 KiB/s, ETA 15m24s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 145.218 KiB/s, ETA 15m24s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 96.812 KiB/s, ETA 23m6s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 96.812 KiB/s, ETA 23m6s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 72.608 KiB/s, ETA 30m49s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 72.608 KiB/s, ETA 30m49s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 58.087 KiB/s, ETA 38m31s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 58.087 KiB/s, ETA 38m31s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 48.405 KiB/s, ETA 46m13s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 41.490 KiB/s, ETA 53m56s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 41.490 KiB/s, ETA 53m56s
Transferred:      290.457 KiB / 131.408 MiB, 0%, 41.490 KiB/s, ETA 53m56s
Transferred:      245.295 GiB / 247.725 GiB, 99%, 95.906 MiB/s, ETA 25s
Errors:             61709 (retrying may help)
Transferred:      249.990 GiB / 249.990 GiB, 100%, 98.722 MiB/s, ETA 0s
Errors:             61707 (retrying may help)
Checks:           3523073 / 3523073, 100%, Listed 8930175
Deleted:               10 (files), 0 (dirs), 10.653 MiB (freed)
Updated dirs:      385626
Renamed:               82
Transferred:      1556692 / 1556692, 100%
Server Side Moves:     82 @ 34.493 MiB
Elapsed time:     45m30.8s
```

The initial backup transferred approximately **250 GiB in 45 minutes and 31 seconds**, which is encouraging from a performance perspective.

However, the reported **61,707 errors are a significant concern**. Although Rclone reports 100% of the scheduled transfers completed, we cannot yet consider the backup successful or verified.

## **Initial backup results**

| Metric                       | Result       |
| ---------------------------- | ------------ |
| Data transferred             | 249.990 GiB  |
| Files transferred            | 1,556,692    |
| Checks performed during copy | 3,523,073    |
| Objects listed               | 8,930,175    |
| Directories updated          | 385,626      |
| Reported transfer speed      | 98.722 MiB/s |
| Server-side moves            | 82           |
| Reported file deletions      | 10           |
| Elapsed time                 | 45m 30.8s    |
| Errors                       | 61,707       |
| Transfer completion          | 100%         |
| Backup validation            | Not verified |

There are two things we need to investigate:

- Why Rclone encountered so many errors.
- Why Rclone reported deletions during a nominally non-destructive copy operation. These may be related to replacement or archival operations, but we should establish that from the logs rather than assume.

The output also does not include our script's expected `Verified run:` message. Given that our script uses `set -euo pipefail`, a failed copy command would cause it to exit before running the independent integrity check.

## **Diagnose the errors**

### **Identify the latest backup logs**

```
LOGDIR=/media/initial/LENNY/home-backups/initial/logs

ls -lht "$LOGDIR"
```

Output:

```bash
total 364M
-rw------- 1 initial initial 364M Dec  2 14:37 20261202T185130667449604Z-copy.log
```



We particularly want to establish whether a `-check.log` file was created for this run.

### **Select the most recent copy log**

```
LOG=$(ls -t "$LOGDIR"/*-copy.log | head -n 1)
echo "$LOG"
```

Output:

```bash
/media/initial/LENNY/home-backups/initial/logs/20261202T185130667449604Z-copy.log
```

### **Inspect the final log entries**

```
tail -n 40 "$LOG"
```

Output:

```bash
lots
```

### Examine the first 30 errors

```bash
grep 'ERROR' "$LOG" | head -n 30
```

Output example:

```bash
2026/12/02 13:53:09 ERROR : .local/share/gvfs-metadata/uuid-241a200c-7814-486d-b2cf-b42377d18f58-f7c58fd3.log: Failed to copy: failed to open source object: lstat /home/initial/.local/share/gvfs-metadata/uuid-241a200c-7814-486d-b2cf-b42377d18f58-f7c58fd3.log: no such file or directory
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/.deepsource.toml: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/.deepsource.toml.29ef01c1.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/.gitignore: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/.gitignore.6451b1e2.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/.travis.yml: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/.travis.yml.c742ffe4.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/CODE_OF_CONDUCT.md: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/CODE_OF_CONDUCT.md.c7e5435b.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/CONTRIBUTING.md: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/CONTRIBUTING.md.fcae605c.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/FUNDING.json: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/FUNDING.json.4fb8136b.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/LICENSE: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/LICENSE.ed126270.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/README.md: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/README.md.67fd61fd.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/SECURITY.md: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/SECURITY.md.e0f86f2c.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/doc.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/doc.go.665a8fa8.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/go.mod: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/go.mod.03da63eb.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/go.sum: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/go.sum.fdce7c45.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue100_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue100_test.go.4bca87bd.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue104_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue104_test.go.a3e342a9.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue121_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue121_test.go.07f5afdf.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue123_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue123_test.go.2300bfb7.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue125_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue125_test.go.2f7ac11a.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue129_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue129_test.go.0409e34a.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue131_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue131_test.go.783edcd3.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue136_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue136_test.go.e8490cdb.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue138_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue138_test.go.c01741a6.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue143_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue143_test.go.57190663.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue149_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue149_test.go.93bea70b.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue174_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue174_test.go.f7133654.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue17_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue17_test.go.02e8d20a.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue187_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue187_test.go.d88fbbbf.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue202_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue202_test.go.3b139b8d.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue209_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue209_test.go.a362a62b.partial: permission denied
2026/12/02 13:54:35 ERROR : go/pkg/mod/dario.cat/mergo@v1.0.2/issue220_test.go: Failed to copy: openat go/pkg/mod/dario.cat/mergo@v1.0.2/issue220_test.go.66d4c941.partial: permission denied
```

### Categorize the errors

Rather than reviewing 61,707 individual errors, we can summarize their frequency.

```
grep 'ERROR' "$LOG" |
  sed -E 's/^.*ERROR[[:space:]]*:[[:space:]]*//' |
  grep -oEi 'permission denied|operation not permitted|failed to set metadata|no such file or directory|input/output error|operation not supported|source file is being updated|file already exists' |
  tr '[:upper:]' '[:lower:]' |
  sort |
  uniq -c |
  sort -nr
```

Output example:

```bash
 160811 permission denied
     16 no such file or directory
```

### Investigate the deletions

```
grep -Ei 'deleted|removing|removed' "$LOG" | tail -n 30
```

Output example:

```bash
2026/12/02 14:35:49 ERROR : go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src/cmd/go/testdata/script/mod_tidy_compat_deleted.txt: Failed to copy: mkdirat go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src: permission denied
2026/12/02 14:35:49 ERROR : go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src/cmd/go/testdata/script/work_use_deleted.txt: Failed to copy: mkdirat go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src: permission denied
2026/12/02 14:35:49 ERROR : go/pkg/mod/golang.org/toolchain@v0.0.1-go1.25.12.linux-amd64/src/cmd/go/testdata/script/mod_tidy_compat_deleted.txt: Failed to copy: mkdirat go/pkg/mod/golang.org/toolchain@v0.0.1-go1.25.12.linux-amd64/src: permission denied
2026/12/02 14:35:49 ERROR : go/pkg/mod/golang.org/toolchain@v0.0.1-go1.25.12.linux-amd64/src/cmd/go/testdata/script/work_use_deleted.txt: Failed to copy: mkdirat go/pkg/mod/golang.org/toolchain@v0.0.1-go1.25.12.linux-amd64/src: permission denied
2026/12/02 14:35:56 ERROR : go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork/internal/nftables/testdata/TestChain_deleted.golden: Failed to copy: mkdirat go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork: permission denied
2026/12/02 14:35:56 ERROR : go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork/internal/nftables/testdata/TestSet_deleted46.golden: Failed to copy: mkdirat go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork: permission denied
2026/12/02 14:35:56 ERROR : go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork/internal/nftables/testdata/TestSet_deleted4.golden: Failed to copy: mkdirat go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork: permission denied
2026/12/02 14:35:56 ERROR : go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork/internal/nftables/testdata/TestVMap_deleted.golden: Failed to copy: mkdirat go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork: permission denied
2026/12/02 14:36:22 INFO  : .config/BraveSoftware/Brave-Browser/Local State: Deleted
2026/12/02 14:36:22 INFO  : .config/BraveSoftware/Brave-Browser/Default/DIPS-wal: Deleted
2026/12/02 14:36:22 INFO  : .config/BraveSoftware/Brave-Browser/Default/History-journal: Deleted
2026/12/02 14:36:22 INFO  : .config/BraveSoftware/Brave-Browser/Default/Favicons: Deleted
2026/12/02 14:36:22 INFO  : .config/BraveSoftware/Brave-Browser/Default/History: Deleted
2026/12/02 14:36:24 INFO  : .config/BraveSoftware/Brave-Browser/Default/Local Storage/leveldb/000118.log: Deleted
2026/12/02 14:36:24 INFO  : .config/BraveSoftware/Brave-Browser/Default/IndexedDB/https_chatgpt.com_0.indexeddb.leveldb/000075.log: Deleted
2026/12/02 14:36:26 INFO  : .config/BraveSoftware/Brave-Browser/Default/WebStorage/QuotaManager-journal: Deleted
2026/12/02 14:36:29 ERROR : go/pkg/mod/golang.org/toolchain@v0.0.1-go1.25.12.linux-amd64/src/cmd/go/testdata/script/install_rebuild_removed.txt: Failed to copy: mkdirat go/pkg/mod/golang.org/toolchain@v0.0.1-go1.25.12.linux-amd64/src: permission denied
2026/12/02 14:36:29 ERROR : go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src/cmd/go/testdata/script/install_rebuild_removed.txt: Failed to copy: mkdirat go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src: permission denied
2026/12/02 14:36:29 ERROR : go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src/cmd/go/testdata/script/mod_removed_godebug.txt: Failed to copy: mkdirat go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src: permission denied
2026/12/02 14:36:29 ERROR : go/pkg/mod/golang.org/toolchain@v0.0.1-go1.25.12.linux-amd64/src/cmd/go/testdata/script/mod_tidy_compat_deleted.txt: Failed to copy: mkdirat go/pkg/mod/golang.org/toolchain@v0.0.1-go1.25.12.linux-amd64/src: permission denied
2026/12/02 14:36:29 ERROR : go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src/cmd/go/testdata/script/mod_tidy_compat_deleted.txt: Failed to copy: mkdirat go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src: permission denied
2026/12/02 14:36:29 ERROR : go/pkg/mod/golang.org/toolchain@v0.0.1-go1.25.12.linux-amd64/src/cmd/go/testdata/script/work_use_deleted.txt: Failed to copy: mkdirat go/pkg/mod/golang.org/toolchain@v0.0.1-go1.25.12.linux-amd64/src: permission denied
2026/12/02 14:36:29 ERROR : go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src/cmd/go/testdata/script/work_use_deleted.txt: Failed to copy: mkdirat go/pkg/mod/golang.org/toolchain@v0.0.1-go1.26.8.linux-amd64/src: permission denied
2026/12/02 14:36:30 INFO  : .cache/BraveSoftware/Brave-Browser/Default/Cache/Cache_Data/06388a9a10fcff1d_0: Deleted
2026/12/02 14:36:38 ERROR : go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork/internal/nftables/testdata/TestChain_deleted.golden: Failed to copy: mkdirat go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork: permission denied
2026/12/02 14:36:38 ERROR : go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork/internal/nftables/testdata/TestSet_deleted4.golden: Failed to copy: mkdirat go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork: permission denied
2026/12/02 14:36:38 ERROR : go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork/internal/nftables/testdata/TestSet_deleted46.golden: Failed to copy: mkdirat go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork: permission denied
2026/12/02 14:36:38 ERROR : go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork/internal/nftables/testdata/TestVMap_deleted.golden: Failed to copy: mkdirat go/pkg/mod/github.com/docker/docker@v28.5.2+incompatible/libnetwork: permission denied
2026/12/02 14:36:44 INFO  : .cache/BraveSoftware/Brave-Browser/Default/Cache/Cache_Data/index-dir/the-real-index: Deleted
Deleted:               10 (files), 0 (dirs), 10.653 MiB (freed)
```

## Possible causes

Based on the configuration of our backup script, these are the principal possibilities.

| Possible cause                | Relevant factor                  |
| ----------------------------- | -------------------------------- |
| Metadata restoration failures | `--metadata`                     |
| Symbolic link handling        | `--links`                        |
| Files changing during backup  | Active desktop applications      |
| Permission errors             | Backup performed without root    |
| Extended attribute failures   | Filesystem metadata              |
| Temporary files disappearing  | Live home directory              |
| Read or write failures        | Source or destination filesystem |

Rclone checks whether source files change during transfers. It also attempts to preserve permissions, group ownership and extended attributes when metadata preservation is enabled. These operations can encounter limitations when performed by an unprivileged user. 

SHOULD BE APA7 CITATIONS WITH RETURN LINKS TO REFERENCE SECTION: Rclone+1



I also found a previously reported Rclone issue involving local-to-local copies with both `--links` and `--metadata`. However, we do not yet have evidence that this is the cause of your errors. 

SHOULD BE APA7 CITATIONS WITH RETURN LINKS TO REFERENCE SECTION: rclone forum



## Current validation roadmap

SHOULD BE MARKDOWN TABLE WITH NO ICONS

External disk validation

Passed

Script syntax validation

Passed

Flag compatibility

Passed

Initial data transfer

Errors

Error diagnosis

Current stage

Corrective measures

Pending

Incremental retry

Pending

Integrity verification

Pending

Restoration testing

Pending

Historical version testing

Pending

Release 0.2.0

Pending

**Do not delete the existing backup or any original files yet.** We should be able to reuse the approximately 250 GiB already transferred, since Rclone is designed to perform incremental copies.

Please share the output of the log inspection and error categorization commands. We can then identify the underlying problem before modifying our script and releasing version 0.1.3.