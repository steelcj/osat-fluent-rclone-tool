---
title: "Backing up a Linux home directory with Rclone"
dc:
  title: "Backing up a Linux home directory with Rclone"
  language: en-CA
  date: 2026-12-02
  identifier: rclone-home-directory-backup-v0.1.2
  subject: [Rclone, Linux, backup, recovery]
  type: Text
  format: text/markdown
  rights: "CC BY 4.0"
sat:
  version: 0.1.2
  status: draft
---

# Backing up a Linux home directory with Rclone

## Purpose

Create a user-managed, incremental backup of `/home/initial` to an external disk without administrative privileges. Preserve readable personal files, hidden files, empty directories, symbolic links and supported metadata. Retain overwritten file versions and source-deleted files. This is a file-level backup, not a system image or a point-in-time snapshot.

## Process map

<a id="process-map"></a>

~~~mermaid
flowchart TD
    accTitle: User home backup process
    accDescr: Identify the disk, preview the copy, perform the backup, verify files, test restoration and disconnect the disk. Stop on any failure.
    A[Prepare external disk] --> B[Preview backup]
    B --> C[Run backup]
    C --> D{Verification successful?}
    D -->|Yes| E[Test restoration]
    D -->|No| F[Investigate and retry]
    F --> B
    E --> G[Safely disconnect]
    click A href "#prepare" "Prepare external disk"
    click B href "#backup" "Preview backup"
    click C href "#backup" "Run backup"
    click D href "#verification" "Verify backup"
    click E href "#restore" "Test restoration"
    click G href "#disconnect" "Disconnect disk"
    classDef preparation fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef action fill:#dcfce7,stroke:#166534,color:#14532d
    classDef decision fill:#fef3c7,stroke:#92400e,color:#451a03
    classDef failure fill:#fee2e2,stroke:#991b1b,color:#450a0a
    class A,B preparation
    class C,E,G action
    class D decision
    class F failure
~~~

Text navigation (also works when Mermaid links are disabled): [Prepare](#prepare), [Backup](#backup), [Verification](#verification), [Restoration](#restore), [Disconnect](#disconnect), [Limitations](#limitations), [References](#references).

<a id="prepare"></a>

## Prepare the external disk

Run all commands as `initial`, not root. The example assumes Linux Mint, a mounted external disk with an ext4 filesystem and a directory writable by the user. An encrypted LUKS disk containing ext4 is preferable because the backup includes SSH keys, credentials and personal documents. Do not format an existing disk as part of this procedure.

### Confirm user

```bash
whoami
```

Output:

```bash
<your-user-name>
```

### Confirm rclone version

```bash
/home/initial/.local/bin/rclone version
```

Output example:

```bash
rclone v1.76.0
- os/version: linuxmint 22.3 (64 bit)
- os/kernel: 7.0.0-43-generic (x86_64)
- os/type: linux
- os/arch: amd64
- go/version: go1.27.3
- go/linking: static
- go/tags: none
```

### Confirm (external) drive mount

Command:

```bash
lsblk -o NAME,TRAN,SIZE,FSTYPE,LABEL,UUID,MOUNTPOINTS
```

Output:

So in this output snipped we see that our drive is mounted at /media/initial/LENNY

```bash
NAME        TRAN     SIZE FSTYPE LABEL   UUID                                 MOUNTPOINTS
sdb         usb      3.6T                                                     
└─sdb1               3.6T ext4   LENNY   241a200c-7814-486d-b2cf-b42377d18f58 /media/initial/LENNY
```

Find the mount options:

~~~bash
findmnt -o TARGET,SOURCE,FSTYPE,OPTIONS
~~~

Outout snippet:

```bash
├─/media/initial/LENNY                 /dev/sdb1      ext4            rw,nosuid,nodev,relatime,errors=remount-ro,stripe=8191
```

We use the output of the above commands to build the following:

Identify the actual filesystem UUID and exact mount point of the external disk. The values below are placeholders, not detected hardware. If using LUKS, use the UUID of the mounted filesystem inside the unlocked container.

~~~bash
DISK='/media/initial/BACKUP'
EXPECTED_UUID='REPLACE-WITH-FILESYSTEM-UUID'
mountpoint -q -- "$DISK" && findmnt -n -M "$DISK" -o UUID,FSTYPE
df -h -- "$DISK"
du -shx /home/initial
~~~

Example:

```bash
DISK='/media/initial/LENNY'
EXPECTED_UUID='241a200c-7814-486d-b2cf-b42377d18f58'
mountpoint -q -- "$DISK" && findmnt -n -M "$DISK" -o UUID,FSTYPE
df -h -- "$DISK"
du -shx /home/initial
```

Output example when run:

```bash
Filesystem      Size  Used Avail Use% Mounted on
/dev/sdb1       3.6T  500G  3.0T  15% /media/initial/LENNY
251G	/home/initial
```

So we see that our backup drive has 3 terrabytes of available space and our users directory has 251 gigabytes of files.

You want to ensure available capacity exceeds the home directory size with additional room for historical versions. Close browsers, mail clients, editors, databases and virtual machines before backing up. Avoid changing files until verification completes.

Rclone supports ordinary filesystem paths without configuring a remote. Its local backend supports file metadata and link handling, subject to filesystem and user privileges. <a id="cite-local"></a> ([Rclone, n.d.-b](#ref-local)).

[Return to process map](#process-map)

<a id="backup"></a>

## Create and run the backup script

Rclone `copy` transfers new or changed files without removing destination-only files. `--backup-dir` moves replaced destination files into a separate history directory. <a id="cite-copy"></a> ([Rclone, n.d.-c](#ref-copy)); <a id="cite-docs"></a> ([Rclone, n.d.-a](#ref-docs)).

The destination layout is:

~~~text
BACKUP/
  home-backups/
    initial/
      current/       # latest copied files, including retained deleted files
      versions/      # overwritten files grouped by run
      logs/          # backup and verification logs
~~~

```bash
LENNY/
  home-backups/
    initial/
      current/       # latest copied files, including retained deleted files
      versions/      # overwritten files grouped by run
      logs/          # backup and verification logs
```



Save the following as `/home/initial/.local/bin/backup-home.sh`. Replace the mount point and UUID before running. The script defaults to preview mode and refuses to run against an unexpected filesystem. It does not use sudo, remove files or change ownership of the disk.

~~~bash
#!/usr/bin/env bash
set -euo pipefail
umask 077

RCLONE=/home/initial/.local/bin/rclone
SOURCE=/home/initial
DISK=/media/initial/BACKUP
EXPECTED_UUID=REPLACE-WITH-FILESYSTEM-UUID
MODE=${1:---dry-run}

[[ $(id -un) == initial && -x "$RCLONE" ]] || exit 1
case "$MODE" in
  --dry-run|--run) ;;
  *) echo 'Use --dry-run or --run' >&2; exit 2 ;;
esac

mountpoint -q -- "$DISK" || { echo 'Disk not mounted' >&2; exit 1; }
# Pin the mounted filesystem as the working directory.
cd -- "$DISK"
[[ $(findmnt -n -M "$DISK" -o UUID) == "$EXPECTED_UUID" ]] || {
  echo 'Unexpected disk UUID' >&2; exit 1;
}
[[ $(findmnt -n -M "$DISK" -o FSTYPE) == ext4 ]] || {
  echo 'Expected ext4 filesystem' >&2; exit 1;
}
[[ -w . ]] || { echo 'Disk not writable' >&2; exit 1; }

# Prevent simultaneous runs by this user.
exec 9>"${XDG_RUNTIME_DIR:?}/rclone-home-backup.lock"
flock -n 9 || { echo 'Backup already running' >&2; exit 1; }

ROOT=./home-backups/initial
CURRENT="$ROOT/current"
STAMP=$(date -u +%Y%m%dT%H%M%S%NZ)
HISTORY="$ROOT/versions/$STAMP"
FLAGS=(--links --metadata --one-file-system)

if [[ $MODE == --dry-run ]]; then
  "$RCLONE" copy "$SOURCE" "$CURRENT" "${FLAGS[@]}" \
    --backup-dir "$HISTORY" --create-empty-src-dirs --dry-run --progress
  exit 0
fi

mkdir -p -- "$ROOT/logs" "$CURRENT" "$ROOT/versions"
chmod 700 -- "$ROOT" "$ROOT/logs" "$ROOT/versions"
"$RCLONE" copy "$SOURCE" "$CURRENT" "${FLAGS[@]}" \
  --backup-dir "$HISTORY" --create-empty-src-dirs --progress \
  --log-level INFO --log-file "$ROOT/logs/$STAMP-copy.log"

"$RCLONE" check "$SOURCE" "$CURRENT" \
  --links --one-file-system --one-way \
  --log-level INFO --log-file "$ROOT/logs/$STAMP-check.log"

printf 'Verified run: %s\n' "$STAMP"
~~~

### For my disk called LENNY

Create my backup script:

```bash
nano /home/initial/.local/bin/backup-home.sh
```

I changed the disk label to be LENNY and the UUID to be '241a200c-7814-486d-b2cf-b42377d18f58'

add the edited content:

```bash
#!/usr/bin/env bash
set -euo pipefail
umask 077

RCLONE=/home/initial/.local/bin/rclone
SOURCE=/home/initial
DISK=/media/initial/LENNY
EXPECTED_UUID=241a200c-7814-486d-b2cf-b42377d18f58
MODE=${1:---dry-run}

[[ $(id -un) == initial && -x "$RCLONE" ]] || exit 1
case "$MODE" in
  --dry-run|--run) ;;
  *) echo 'Use --dry-run or --run' >&2; exit 2 ;;
esac

mountpoint -q -- "$DISK" || { echo 'Disk not mounted' >&2; exit 1; }
# Pin the mounted filesystem as the working directory.
cd -- "$DISK"
[[ $(findmnt -n -M "$DISK" -o UUID) == "$EXPECTED_UUID" ]] || {
  echo 'Unexpected disk UUID' >&2; exit 1;
}
[[ $(findmnt -n -M "$DISK" -o FSTYPE) == ext4 ]] || {
  echo 'Expected ext4 filesystem' >&2; exit 1;
}
[[ -w . ]] || { echo 'Disk not writable' >&2; exit 1; }

# Prevent simultaneous runs by this user.
exec 9>"${XDG_RUNTIME_DIR:?}/rclone-home-backup.lock"
flock -n 9 || { echo 'Backup already running' >&2; exit 1; }

ROOT=./home-backups/initial
CURRENT="$ROOT/current"
STAMP=$(date -u +%Y%m%dT%H%M%S%NZ)
HISTORY="$ROOT/versions/$STAMP"
FLAGS=(--links --metadata --one-file-system)

if [[ $MODE == --dry-run ]]; then
  "$RCLONE" copy "$SOURCE" "$CURRENT" "${FLAGS[@]}" \
    --backup-dir "$HISTORY" --create-empty-src-dirs --dry-run --progress
  exit 0
fi

mkdir -p -- "$ROOT/logs" "$CURRENT" "$ROOT/versions"
chmod 700 -- "$ROOT" "$ROOT/logs" "$ROOT/versions"
"$RCLONE" copy "$SOURCE" "$CURRENT" "${FLAGS[@]}" \
  --backup-dir "$HISTORY" --create-empty-src-dirs --progress \
  --log-level INFO --log-file "$ROOT/logs/$STAMP-copy.log"

"$RCLONE" check "$SOURCE" "$CURRENT" \
  --links --one-file-system --one-way \
  --log-level INFO --log-file "$ROOT/logs/$STAMP-check.log"

printf 'Verified run: %s\n' "$STAMP"
```

Make the script executable and review the preview before starting the real operation.

make it executable

~~~bash
chmod 700 /home/initial/.local/bin/backup-home.sh
~~~

Do a dry run

```bash
/home/initial/.local/bin/backup-home.sh --dry-run
```

Do the actual backup

```bash
/home/initial/.local/bin/backup-home.sh --run
```



### Flag compatibility and troubleshooting

The invalid flag `--local-skip-specials` has been removed from both scripts and the independent verification command. Rclone skips non-regular special objects by default. Leave warnings enabled for the first backup so unexpected exclusions remain visible.

Inspect the installed version and its supported flags:

~~~bash
/home/initial/.local/bin/rclone version
/home/initial/.local/bin/rclone help flags | grep -E 'skip-specials|one-file-system'
~~~

If updating an existing script from version 0.1.1 or earlier, retain a copy and remove the invalid flag:

~~~bash
sed -i.bak 's/ --local-skip-specials//g' /home/initial/.local/bin/backup-home.sh
bash -n /home/initial/.local/bin/backup-home.sh
/home/initial/.local/bin/backup-home.sh --dry-run
~~~

Proceed with `--run` only after reviewing a successful dry run. Do not delete source files to reclaim space until the backup, integrity verification and representative restoration test have succeeded.

The first copy may take hours. Subsequent runs skip matching files. No intentional exclusions of ordinary files or hidden directories are configured. Nested mounts and non-regular special objects are excluded deliberately. Use a dedicated trusted backup disk; do not use a destination tree containing untrusted symlinks.

[Return to process map](#process-map)

<a id="verification"></a>

## Verify the backup

The script runs a one-way content check after a successful copy. Extra destination files are intentionally permitted. Inspect the logs on the external disk, particularly any read failures or files changing during transfer. A nonzero exit status means the run must not be regarded as verified. For independent verification, after repeating the disk identity checks, run:

~~~bash
/home/initial/.local/bin/rclone check /home/initial \
  /media/initial/BACKUP/home-backups/initial/current \
  --links --one-file-system --one-way --download
~~~

The download option reads file content for verification. A successful check does not prove that every historical version, empty directory or permission was preserved. Inspect representative permissions and links and test restoration.

[Return to process map](#process-map)

<a id="restore"></a>

## Restore files safely

After confirming the disk UUID, restore to a fresh staging directory rather than overwriting the live home directory. Ensure adequate free space on the internal disk.

~~~bash
umask 077
RESTORE=$(mktemp -d /home/initial/restore-test.XXXXXXXX)
/home/initial/.local/bin/rclone copy \
  /media/initial/BACKUP/home-backups/initial/current \
  "$RESTORE" --links --metadata --create-empty-src-dirs --progress
~~~

For a small test, substitute a particular subdirectory for the full source. Inspect files and compare them with known originals. Historical versions can be recovered from the corresponding timestamped directory under `versions/`. Each directory contains only files displaced during that run, not a complete historical home directory. Review restored content before merging it into the active home directory. Move the test directory elsewhere or remove it manually after confirming it is no longer needed; otherwise future backups will include it.

[Return to process map](#process-map)

<a id="disconnect"></a>

## Safely disconnect

Once backup and restoration testing are complete, close terminals or file managers using the disk, run `sync`, and eject the disk using the desktop file manager. Store it securely and disconnected between backups. Repeat the procedure before deleting or reorganizing important local files. Keep a second independent backup if possible.

[Return to process map](#process-map)

<a id="limitations"></a>

## Limitations and design decisions

- The procedure backs up only content readable by the user. Root-owned inaccessible files require separate handling.
- Sockets, pipes, devices and nested mounted filesystems are not backed up. Symbolic link targets outside the home directory are not traversed.
- Rclone is not a complete POSIX archival utility: hard-link relationships, ACLs, special permission bits, root directory metadata and metadata-only changes are not guaranteed to be preserved. Use an archival or snapshot tool if these are essential.
- A live home directory is not an atomic snapshot. Files can change during backup or verification.
- The current directory retains files removed from the source, so it is not an exact mirror. File-to-directory changes or conflicting paths may require manual resolution.
- The backup history is not immutable, is not a complete restore-point catalogue and grows until manually managed. No automatic pruning is included.
- The LENNY mount point, filesystem UUID, ext4 filesystem and available capacity were confirmed on the actual host. The installed Rclone rejected the invalid flag in version 0.1.1 of this guide. The corrected backup and restoration procedure has not yet been validated on the actual host. The script requires Bash, util-linux tools and a user session with `XDG_RUNTIME_DIR` set.

[Return to process map](#process-map)

## Resources

- [Rclone global flags](https://rclone.org/flags/)
- [Rclone check command](https://rclone.org/commands/rclone_check/)
- [Rclone documentation](https://rclone.org/docs/)

<a id="references"></a>

## References

<a id="ref-docs"></a>

Rclone. (n.d.-a). *Documentation*. https://rclone.org/docs/ [Return to citation](#cite-docs).

<a id="ref-local"></a>

Rclone. (n.d.-b). *Local filesystem*. https://rclone.org/local/ [Return to citation](#cite-local).

<a id="ref-copy"></a>

Rclone. (n.d.-c). *Rclone copy*. https://rclone.org/commands/rclone_copy/ [Return to citation](#cite-copy).

[Return to process map](#process-map)

## License

Original guide text and example script are provided under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/). Referenced materials retain their respective licenses.

[Return to English documentation index](../../README.md)
