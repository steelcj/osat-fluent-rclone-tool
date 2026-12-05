---
dc:title: "Backing Up Your Home Folder: A Plain Language Guide"
dcterms:version: "0.1.0"
dc:creator: "Christopher Steel"
dc:contributor: "Claude Opus 5.5 (Anthropic)"
dc:description: "A plain language guide to backing up a home folder to an external disk with the osat backup commands, checking the backup, getting files back, and what is left before the backups can be relied on."
dcterms:created: "2026-12-04"
dcterms:modified: "2026-12-04"
dc:format: "text/markdown"
dc:language: "en"
sat:language_bcp47: "en-CA"
dc:identifier: "backing-up-your-home-folder--a-plain-language-guide"
dcterms:rightsHolder: "Christopher Steel"
dc:rights: >
  Copyright 2026 Christopher Steel.
  SPDX-License-Identifier: GPL-3.0-or-later
sat:uuid: ""
sat:migration_status: pre-sat
dc:relation: "2026-12-03--15-07-50-first-verified-backup-and-restore-test"
sat:changelog:
  - version: "0.1.0"
    date: "2026-12-04"
    author: "Christopher Steel"
    notes: "Initial draft."
---

# Backing Up Your Home Folder: A Plain Language Guide

Version: 0.1.0
Status: Draft
Style Guide: style-guide--plain-language-for-general-audiences-v0-5-0

## Abstract

This guide shows you how to back up your home folder to an external disk. It also shows you how to check a backup and how to get your files back. It is for anyone who uses the osat backup commands, even if they are new to them. The last section lists what still needs to be done before you can rely on these backups for the long term.

## What this guide is for

A backup is a second copy of your files, kept on a separate disk. If your computer breaks, is lost or is stolen, the backup lets you get your files back. It also helps when you delete or change a file by mistake.

This guide covers the backup of your home folder. Your home folder is where your own files live, such as your documents, settings and projects. On a Linux computer it is usually `/home/` followed by your user name, for example `/home/initial`.

Use this guide when you want to make a backup, check one, or get files back. Use it too before you delete files to free up space. The backup is your safety net, so check it before you rely on it.

## How the backup works

The backup uses three commands. `osat-backup` copies your home folder to the backup disk. `osat-verify` checks that the copy matches your files. `osat-restore` gets files back from the backup. All three use a tool called Rclone, which copies and compares files.

Each backup disk has a short name, such as `lenny`. You give this name to every command. A small settings file for each disk tells the commands where the disk is mounted and how to recognize it. Mounted means the disk is connected and ready to use.

On the backup disk, your backup lives in a folder named `home-backups`, then your user name. For the user `initial` on the disk `lenny`, that is `/media/initial/LENNY/home-backups/initial`. Inside it are three folders:

- `current` holds the latest copy of your home folder.
- `versions` holds older copies of files. Each backup run gets its own folder, named with the date and time of the run.
- `logs` holds a record of each backup run.

The backup adds and updates files. It never deletes them from the backup <a id="cite-rclone-copy"></a>([Rclone, n.d.-c](#ref-rclone-copy)). If you delete a file from your computer, its copy stays in `current`. If a file changes, the old copy moves to `versions` before the new copy is saved <a id="cite-rclone-docs"></a>([Rclone, n.d.-a](#ref-rclone-docs)). This means you can get back a file you deleted, and an older copy of a file you changed.

Because nothing is deleted, the backup only grows. Keep an eye on free space on the backup disk.

## What the backup does not cover

The backup copies your home folder and nothing else. It does not copy:

- Incus containers and virtual machines. A virtual machine is a whole computer running inside your computer. Back these up separately, for example with `incus export`.
- System files and settings outside your home folder, such as programs you installed.
- Other disks mounted inside your home folder. The backup stays on one disk on purpose.

The backup is not encrypted yet. Encrypted means scrambled so that only someone with the key can read it. Anyone who has the backup disk can read every file on it, including passwords and keys. See [Keeping the backup disk safe](#keeping-the-backup-disk-safe).

The backup is not a snapshot. A snapshot freezes every file at one moment. The backup copies files one after another, so a file that changes during the backup may not match the rest. This is why you close your programs first.

## Setting up for the first time

You only need to do this once on each computer. You need Rclone installed at `~/.local/bin/rclone`, and a copy of the osat-fluent-rclone-tool project. The steps are numbered because the order matters.

* Open a terminal in the project folder.
* Run the install script. It copies the commands to `~/.local/bin` and the disk settings files to `~/.config/osat-backup/disks`. It never replaces a settings file you already have.
  ```bash
  scripts/backup/install
  ```

You should see one `installed` line for each file it copied.

### Setting up a new backup disk

* Plug in the backup disk and make sure it is mounted.
* Find the drive and drive info

```bash
lsblk -o NAME,TRAN,SIZE,FSTYPE,LABEL,UUID,MOUNTPOINTS
```

example output snippet:

```bash
NAME        TRAN     SIZE FSTYPE LABEL   UUID                                 MOUNTPOINTS
sdb         usb      3.6T ext4   4TB     db295894-a7df-4622-8792-b69110635b1b /media/initial/4TB
```

Create the backup disk settings file:

In the example our disk is labled 4TB so we create it's backup settings file as follows:

```bash
nano ~/.config/osat-backup/disks/4tb.env
```

Content example taken from our disk information output above:

```bash
DISK=/media/initial/4TB  
EXPECTED_UUID=db295894-a7df-4622-8792-b69110635b1b
FSTYPE=ext4
```

`DISK` is where the disk is mounted. `EXPECTED_UUID` is the disk's unique ID. The commands refuse to run if a different disk is mounted there. `FSTYPE` is the kind of filesystem on the disk, and it must be `ext4`.

### Ensure for the correct owner and permissions

```bash
chmod 600 ~/.config/osat-backup/disks/4tb.env
chmod 700 ~/.config/osat-backup ~/.config/osat-backup/disks
```

Confirm available backup disks and permissions and ownership:

```bash
ls -l ~/.config/osat-backup/disks/
```

Output example:

```bash
-rw------- 1 initial initial  87 Dec  4 14:19 4tb.env
-rw------- 1 initial initial 156 Dec  3 16:49 lenny.env
```

#### Confirm your setting

Compare those values with the disk itself. The command below shows the real ID and filesystem type.

```bash
findmnt -n -o UUID,FSTYPE /media/initial/4TB
```

The ID and type must match the settings file.

## Making a backup

A backup of a whole home folder takes a few minutes after the first one, because only changed files are copied. The first backup takes much longer. The steps are numbered because the order matters.

1. Plug in the backup disk and make sure it is mounted.
2. Close your programs, especially web browsers, email and text editors. These change their files all the time, and a file that changes during the backup will not match.
3. Do a trial run. A trial run shows what would be copied, but copies nothing.

   ```bash
   osat-backup 4tb
   ```

   Read the list. If it is much larger than you expect, stop and find out why.
4. Run the real backup.

   ```bash
   osat-backup 4tb --run
   ```

   When it starts, it shows the name of its log file. When it ends, it shows the run's name, a date and time such as `20261204T003840253985143Z`. The time is in UTC, which is five hours ahead of Montreal in winter.
5. Check that the backup succeeded. This command shows the exit status of the last command. Zero means success.

   ```bash
   echo $?
   ```

   Any other number means the backup did not finish. See [When something goes wrong](#when-something-goes-wrong).
6. Unmount the backup disk and unplug it. Store it somewhere safe.

If a backup fails, it stops and does not try again. Run it again later. Each run saves its older copies in its own `versions` folder, so a new run never overwrites an earlier one.

## Checking a backup

A check compares your files with the backup and reports any difference. It writes nothing. There are three kinds of check.

A quick check compares file sizes only <a id="cite-rclone-check"></a>([Rclone, n.d.-b](#ref-rclone-check)). It is fast, but it can miss a file that changed without changing size.

```bash
osat-verify lenny --size-only
```

A full check reads every file on both disks and compares their contents. For a home folder of about 245 GiB, it takes about an hour.

```bash
osat-verify lenny
```

A folder check does a full check of one folder only. Give the folder's path from inside your home folder. This example checks `Documents`.

```bash
osat-verify lenny Documents
```

To run a check, follow these steps. They are numbered because the order matters.

1. Close your programs, as you did for the backup.
2. Run the check you need.
3. Read the result. Each file gets one line that starts with a symbol:
   - `=` means the file matches.
   - `+` means the file is on your computer but missing from the backup.
   - `*` means the file is in both places but is different.
   - `!` means the file could not be read.
4. Check the exit status with `echo $?`. Zero means every file matches.

Differences are normal if a file changed after the backup. To fix them, close the program that uses the file, run `osat-backup lenny --run` again, then check that folder again.

## Getting files back

`osat-restore` copies files from the backup into a new, empty folder. It never puts files straight back into your home folder. This keeps a restore from overwriting your current files by mistake. You decide what to move back.

The new folder is made inside `/tmp`. For a large restore, choose a place with more free space by setting `TMPDIR` first, as shown in step 2.

To get files back, follow these steps. They are numbered because the order matters.

1. Plug in the backup disk and make sure it is mounted.
2. Restore the folder or file you need. Give its path from inside your home folder. This example restores `Documents`.

   ```bash
   osat-restore lenny Documents
   ```

   For a large restore, add a folder with more space in front of the command, for example:

   ```bash
   mkdir -p "$HOME/restore-staging"
   TMPDIR="$HOME/restore-staging" osat-restore lenny Documents
   ```

3. Wait for it to finish. The command copies the files, then checks the copy against the backup. At the end, it shows the name of the new folder, such as `/tmp/osat-restore-lenny.Ab12Cd34`. Your files are inside it, under the same path, for example `/tmp/osat-restore-lenny.Ab12Cd34/Documents`.
4. Look at the restored files and make sure they are the ones you want.
5. Copy what you need back into your home folder. The `-a` option keeps dates and permissions.

   ```bash
   cp -a /tmp/osat-restore-lenny.Ab12Cd34/Documents/report.odt ~/Documents/
   ```

6. Delete the restore folder when you are done.

### Getting back an older copy of a file

Older copies are kept in the `versions` folder, one folder per backup run. First, find which runs have a copy of the file. This example looks for `Documents/report.odt`.

```bash
find /media/initial/LENNY/home-backups/initial/versions -path '*/Documents/report.odt'
```

Each result starts with the run's name, such as `versions/20261204T003840253985143Z`. That copy is the version of the file from just before that run replaced it. Restore it with `--from`:

```bash
osat-restore lenny --from versions/20261204T003840253985143Z Documents/report.odt
```

### What a restore does not bring back exactly

A restore brings back the contents of your files exactly. A few permissions come back slightly different:

- Folders that only allowed reading come back so that you can also write to them.
- The special group setting on some shared folders, called setgid, is not restored.
- The top folder of a restore is private to you.

This rarely matters for your own files. Tell whoever looks after the backup system if it does.

## A simple routine

A backup only helps if it is recent. This routine is a good starting point:

- Back up at the end of each week, or after any day of important work.
- Run a quick check after each backup.
- Run a full check once a month.
- Restore one folder or file once a month, to prove that restores still work.
- Check free space on the backup disk once a month with `df -h /media/initial/LENNY`.

Nothing reminds you yet when a backup is overdue. Put it in your calendar.

## Before you delete anything

You may want to delete files to free up space, for example to make room for virtual machines. Your backup is then the only copy of those files. Check it first. The steps are numbered because the order matters.

1. Decide whether the files can be downloaded again. Caches, downloaded packages and installer images usually can. Files like these do not need a backup before you delete them.
2. For anything you cannot get again, close the programs that use it and run `osat-backup lenny --run`.
3. Run a folder check on exactly what you plan to delete, for example `osat-verify lenny Projects/old-site`. It must end with zero differences.
4. Restore a sample of it with `osat-restore lenny`, and open a few of the restored files.
5. Only then delete the files from your computer.

Once a second backup disk is set up, do steps 2 to 4 on both disks before you delete anything you cannot get again.

## When something goes wrong

Each command stops with a short message when something is not right. It writes nothing to the backup disk before it stops. These are the most common messages:

| Message | What it means | What to do |
| :-- | :-- | :-- |
| `run as an ordinary user, not root` | You used `sudo` or the root account | Run the command again without `sudo` |
| `missing, or not owned by you` | The disk's settings file is missing or belongs to someone else | Run the install script, or fix the file's owner |
| `writable by group or others` | Other users could change the settings file | Run `chmod 600` on the file |
| `not a mount point` | The backup disk is not mounted | Plug in the disk and mount it |
| `unexpected filesystem UUID` | A different disk is mounted where the backup disk should be | Check that you plugged in the right disk |
| `unexpected filesystem type` | The disk is not formatted as `ext4` | Check that you plugged in the right disk |
| `another osat command holds the lock` | Another backup, check or restore is already using this disk | Wait for it to finish |
| `rclone not executable` | Rclone is not installed at `~/.local/bin/rclone` | Install Rclone there |
| `resolves elsewhere` or `is not on the ... filesystem` | A folder on the backup disk points somewhere else | Stop and ask for help before going further |

If a backup run fails partway, look in its log file in the `logs` folder. Search it for `ERROR` to find what went wrong.

## Keeping the backup disk safe

The backup is not encrypted yet. Anyone who has the disk can read your files, your passwords and your keys. Until encryption is added:

- Unplug the disk when you are not using it.
- Keep it somewhere locked or out of sight.
- Do not take it out of your home or office.
- Do not lend it or use it for anything else.

## What is left before you can rely on these backups

The backup, the checks and the restores all work and have been tested. A few things are still needed before you can rely on them for the long term. They are listed in the order we suggest doing them.

- Test that a failed backup stops cleanly. The backup is set up to stop instead of trying again, but this has not yet been seen with a real failure.
- Save a list of folder permissions with every backup. This will let a full restore bring back read-only folders exactly as they were.
- Save a list of installed programs into your home folder before each backup. A backup is much more useful on a new computer if it records what was installed.
- Set up a second backup disk, encrypted from the start. Today there is only one backup disk, so there is only one copy of your files. A second disk, backed up and checked on its own, protects you if the first one fails. Encrypt the second disk before its first backup, so it is safe to keep somewhere else.
- Rehearse a full restore once. So far, only some folders have been restored as a test. Restoring the whole home folder once proves that the worst case works.
- Add a reminder when a backup is overdue.
- Encrypt the first backup disk.

Until these are done, follow the advice in [Before you delete anything](#before-you-delete-anything) and [Keeping the backup disk safe](#keeping-the-backup-disk-safe) closely.

## License

This document, *Backing Up Your Home Folder: A Plain Language Guide*, by **Christopher Steel**, with AI assistance from **Claude Opus 5.5 (Anthropic)**, is licensed under the [GNU General Public License v3.0 or later](https://www.gnu.org/licenses/gpl-3.0.html).

## Resources

### How Rclone copies and checks files

- [Rclone documentation, including backup directories](#ref-rclone-docs)
- [The rclone check command](#ref-rclone-check)
- [The rclone copy command](#ref-rclone-copy)

## References

<a id="ref-rclone-docs"></a>Rclone. (n.d.-a). *Documentation*. Retrieved December 4, 2026, from https://rclone.org/docs/
[Return to citation](#cite-rclone-docs)

<a id="ref-rclone-check"></a>Rclone. (n.d.-b). *rclone check*. Retrieved December 4, 2026, from https://rclone.org/commands/rclone_check/
[Return to citation](#cite-rclone-check)

<a id="ref-rclone-copy"></a>Rclone. (n.d.-c). *rclone copy*. Retrieved December 4, 2026, from https://rclone.org/commands/rclone_copy/
[Return to citation](#cite-rclone-copy)

## Changelog

| Version | Status | Notes |
|---------|--------|-------|
| 0.1.0 | Draft | Initial draft |
