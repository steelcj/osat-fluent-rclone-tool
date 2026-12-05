---
dc:title: "Backing Up Your Home Folder with the Rclone GUI: A Plain Language Guide"
dcterms:version: "0.1.0"
dc:creator: "Christopher Steel"
dc:contributor: "Claude Opus 5.5 (Anthropic)"
dc:description: "A plain language guide to backing up a home folder to the same external disks used by the osat backup commands, using the Rclone web GUI instead of the command line, and to getting files back the same way."
dcterms:created: "2026-12-04"
dcterms:modified: "2026-12-04"
dc:format: "text/markdown"
dc:language: "en"
sat:language_bcp47: "en-CA"
dc:identifier: "backing-up-your-home-folder-with-the-rclone-gui--a-plain-language-guide"
dcterms:rightsHolder: "Christopher Steel"
dc:rights: >
  Copyright 2026 Christopher Steel.
  SPDX-License-Identifier: GPL-3.0-or-later
sat:uuid: ""
sat:migration_status: pre-sat
dc:relation: "backing-up-your-home-folder--a-plain-language-guide"
sat:changelog:
  - version: "0.1.0"
    date: "2026-12-04"
    author: "Christopher Steel"
    notes: "Initial draft. Screen-by-screen steps still to be confirmed on Rclone v1.76."
---

# Backing Up Your Home Folder with the Rclone GUI: A Plain Language Guide

Version: 0.1.0
Status: Draft
Style Guide: style-guide--plain-language-for-general-audiences-v0-5-0

## Abstract

This guide shows you how to back up your home folder with the Rclone GUI, a set of screens you use in your web browser instead of typing commands. It uses the same backup disks and the same folders as the osat backup commands, so both ways of working fit together. It also shows you how to get files back, and what the GUI does not do for you. It is for people who would rather click than type.

## Before you rely on this guide

This is a draft. The Rclone GUI was rewritten in Rclone version 1.74 <a id="cite-rclone-gui"></a>([Rclone, n.d.-a](#ref-rclone-gui)), and the steps that say which button to click have not yet been checked against the screens in version 1.76. Until they have, do one trial backup to the backup disk and run a check before you count on it.

The settings in [Starting the GUI for a backup](#starting-the-gui-for-a-backup) also need to be confirmed in that trial. They should make the GUI copy files the same way `osat-backup` does, but this has not been tested yet.

## What the GUI is

The GUI is a program that runs on your computer and shows its screens in your web browser. You start it from a terminal, and it opens your browser for you. The terminal window must stay open while you use it ([Rclone, n.d.-a](#ref-rclone-gui)).

The GUI has these main screens ([Rclone, n.d.-a](#ref-rclone-gui)):

- Dashboard shows what is happening now.
- Explorer lets you browse your own disks and start copying files.
- Remotes lets you browse storage you have set up in Rclone.
- Mounts and Serves are for other uses and are not needed for backups.
- Settings lets you change Rclone's settings.

The GUI is only for you. It listens on your own computer, and it makes up a user name and password each time it starts. The browser page it opens logs you in with them ([Rclone, n.d.-b](#ref-rclone-gui-command)).

## What the GUI does not do for you

The osat backup commands do some safety checks for you. The GUI does not. When you use the GUI, you must do these checks yourself:

- Check that the right backup disk is plugged in and mounted. The GUI will copy to any folder you point it at. If the disk is not mounted, the folder is just an empty folder on your laptop, and your laptop's disk can fill up.
- Make sure no osat command is using the same disk at the same time.
- Check the backup when it is done. Use `osat-verify` for this, as shown in [Checking the backup](#checking-the-backup).

## The folders on the backup disk

The GUI uses the same folders as the osat backup commands. For the user `initial` on the disk `LENNY`, they are in `/media/initial/LENNY/home-backups/initial`:

- `current` holds the latest copy of your home folder.
- `versions` holds older copies of files, one folder for each backup.
- `logs` holds a record of each backup.

For the second disk, use its own mount point in place of `/media/initial/LENNY`.

Never copy into any other folder on the backup disk. Never use Sync or Move with these folders. Sync deletes files from the backup when you delete them from your computer, and Move deletes them from your computer.

## Starting the GUI for a backup

You start the GUI with extra settings, so that it copies files the same way `osat-backup` does. These settings keep older copies of changed files, copy file permissions correctly, and write a log.

These steps are numbered because the order matters.

1. Plug in the backup disk.
2. Check that it is mounted and is the right disk. The command below shows its ID and type.

   ```bash
   findmnt -n -o UUID,FSTYPE /media/initial/LENNY
   ```

   Compare the result with the settings file for that disk, `~/.config/osat-backup/disks/lenny.env`. Both values must match. If the command shows nothing, the disk is not mounted. Stop here.
3. Close your programs, especially web browsers other than the one you will use for the GUI, email and text editors.
4. Start the GUI with the backup settings. Copy all of these lines into a terminal at once.

   ```bash
   B=/media/initial/LENNY/home-backups/initial
   STAMP=$(date -u +%Y%m%dT%H%M%S%NZ)
   ~/.local/bin/rclone gui \
     --metadata --metadata-mapper ~/.local/bin/osat-metadata-mapper.py \
     --links --one-file-system \
     --backup-dir "$B/versions/$STAMP" \
     --log-level INFO --log-file "$B/logs/$STAMP-gui.log"
   ```

   Your browser opens the GUI. Leave the terminal window open.

What the settings do:

- `--metadata` and `--metadata-mapper` copy file dates and permissions, and fix read-only folders so the copy does not fail.
- `--links` copies shortcuts, called symlinks, as shortcuts.
- `--one-file-system` stays on your laptop's disk and does not copy other disks mounted inside your home folder.
- `--backup-dir` moves the older copy of a changed file into `versions` instead of overwriting it.
- `--log-file` writes a record of the backup into `logs`.

## Making a backup in the GUI

These steps are numbered because the order matters.

1. Open Explorer.
2. On one side, go to your home folder, for example `/home/initial`.
3. On the other side, go to the `current` folder on the backup disk, for example `/media/initial/LENNY/home-backups/initial/current`.
4. Choose the contents of your home folder and start a copy into `current`. Choose Copy, never Sync or Move.
5. Watch the Dashboard. It shows how much has been copied and how fast.
6. Wait until the Dashboard shows that the transfer has finished.
7. Close the GUI with the logout button at the top right of the page, then press Ctrl and C in the terminal window to stop it.

The first backup to an empty disk copies everything and takes a long time, about 2 hours for 245 GiB on a slower disk. Later backups copy only what has changed and take minutes.

Start the GUI again with a new stamp, as in step 4 of [Starting the GUI for a backup](#starting-the-gui-for-a-backup), for every backup. Each backup then keeps its older copies in its own `versions` folder.

## Checking the backup

The GUI's guide does not describe a way to compare your files with the backup. Use the `osat-verify` command for this. It does not change anything.

These steps are numbered because the order matters.

1. Keep your programs closed.
2. Run a full check. For about 245 GiB, it takes 1 to 2 hours, depending on the disk.

   ```bash
   osat-verify lenny
   ```

3. Check the result with `echo $?`. Zero means every file matches.

If a check reports differences, see the section on checking in [Backing Up Your Home Folder: A Plain Language Guide](backing-up-your-home-folder--a-plain-language-guide-v0-1-0.md).

## Getting files back

Use a plain GUI session for this, without the backup settings. If you start the GUI with the backup settings, any file you replace while restoring is moved into the backup disk's `versions` folder.

These steps are numbered because the order matters.

1. Plug in the backup disk and check that it is mounted, as in step 2 of [Starting the GUI for a backup](#starting-the-gui-for-a-backup).
2. Make an empty folder to restore into.

   ```bash
   mkdir -p ~/restore-staging
   ```

3. Start the GUI without the backup settings.

   ```bash
   ~/.local/bin/rclone gui
   ```

4. In Explorer, go to the `current` folder on the backup disk and find what you need. For an older copy of a file, look in the `versions` folders instead. Each one is named with the date and time of a backup, in UTC.
5. Copy what you need into `~/restore-staging`. Never copy straight into the folder where your current files are.
6. Look at the restored files and make sure they are the ones you want.
7. Move them where you want them, then delete `~/restore-staging`.
8. Close the GUI and stop it in the terminal.

## Keeping the GUI safe

The Rclone project gives this advice ([Rclone, n.d.-a](#ref-rclone-gui)):

- Never start the GUI with `--no-auth`. That turns off the password, and is only for testing.
- Keep the GUI on your own computer. Do not make it reachable from your network.
- If you set your own user name and password, make the password strong.

The backup disk is not encrypted yet. Anyone who has it can read your files. Unplug it when you are done, and keep it somewhere safe.

## Choosing between the GUI and the osat commands

Both put the same backup in the same folders, so you can use either. The osat commands are safer, because they check the disk for you, stop if another backup is running, and report success or failure clearly. Use the GUI if you prefer to see your files while you work, and do the checks in [What the GUI does not do for you](#what-the-gui-does-not-do-for-you) every time.

## License

This document, *Backing Up Your Home Folder with the Rclone GUI: A Plain Language Guide*, by **Christopher Steel**, with AI assistance from **Claude Opus 5.5 (Anthropic)**, is licensed under the [GNU General Public License v3.0 or later](https://www.gnu.org/licenses/gpl-3.0.html).

## Resources

### Rclone GUI

- [The Rclone GUI](#ref-rclone-gui)
- [The rclone gui command](#ref-rclone-gui-command)

### Related guides

- [Backing Up Your Home Folder: A Plain Language Guide](backing-up-your-home-folder--a-plain-language-guide-v0-1-0.md)

## References

<a id="ref-rclone-gui"></a>Rclone. (n.d.-a). *GUI*. Retrieved December 4, 2026, from https://rclone.org/gui/
[Return to citation](#cite-rclone-gui)

<a id="ref-rclone-gui-command"></a>Rclone. (n.d.-b). *rclone gui*. Retrieved December 4, 2026, from https://rclone.org/commands/rclone_gui/
[Return to citation](#cite-rclone-gui)

## Changelog

| Version | Status | Notes |
|---------|--------|-------|
| 0.1.0 | Draft | Initial draft. Screen-by-screen steps still to be confirmed on Rclone v1.76 |
