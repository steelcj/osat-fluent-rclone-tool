---
dc:
  title: Installing rclone in your Linux home directory
  description: Manual instructions for installing, verifying, configuring, backing up and updating rclone without sudo.
  language: en-CA
  date: 2026-12-04
  type: Text
  format: text/markdown
  identifier: rclone-rootless-linux-installation-v0.3.1
  subject: [rclone, Linux, rootless installation]
  rights: CC BY 4.0 proposed
sat:
  version: 0.3.1
  status: draft
---

# Installing rclone in your Linux home directory

You can install, configure and update rclone entirely within your Linux home directory without root privileges or `sudo`. Rclone is distributed as a standalone executable. No installation script is required. <a id="cite-install"></a> ([Rclone, n.d.-d](#ref-install))

<a id="navigation"></a>

## Navigation

~~~mermaid
flowchart TD
    accTitle: Manual rclone installation
    accDescr: Download, install, configure and use rclone. Update it when needed.
    A[Download] --> B[Install]
    B --> C[Configure PATH]
    C --> D[Configure rclone]
    D --> G[Backup to external disk]
    G --> E[Web GUI]
    D --> F[Update]
    classDef blue fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef green fill:#dcfce7,stroke:#166534,color:#14532d
    class A,B,C blue
    class D,E,F,G green
    click A href "#download"
    click B href "#install"
    click C href "#path"
    click D href "#config"
    click G href "#backup"
    click E href "#gui"
    click F href "#update"
~~~

Text navigation: [Download](#download), [Install](#install), [Configure PATH](#path), [Configure rclone](#config), [Backup](#backup), [Web GUI](#gui), [Update](#update), [Resources](#resources), [References](#references), [License](#license).

<a id="download"></a>

## Download rclone

Open a terminal. Check your computer's architecture:

~~~bash
uname -m
~~~

If the result is `x86_64`, use the Linux AMD64 download below. If it is `aarch64`, choose Linux ARM64 on the [official downloads page](https://rclone.org/downloads/).

Download the version file first, then download the matching archive and checksum file from the [official downloads](https://rclone.org/downloads/). <a id="cite-download"></a> ([Rclone, n.d.-b](#ref-download))

~~~bash
cd ~/Downloads

curl -fLO https://downloads.rclone.org/version.txt

version=$(awk '{print $2}' version.txt)

curl -fLO "https://downloads.rclone.org/${version}/rclone-${version}-linux-amd64.zip"

curl -fLO "https://downloads.rclone.org/${version}/SHA256SUMS"

awk -v file="rclone-${version}-linux-amd64.zip" '$2 == file || $2 == "*" file' SHA256SUMS | sha256sum -c
~~~

Expected result for the tested release:

~~~text
rclone-v1.76.0-linux-amd64.zip: OK
~~~

Do not proceed unless verification reports `OK`. The checksum confirms the archive matches the published checksum; it does not independently authenticate the publisher.

Extract the archive:

~~~bash
unzip "rclone-${version}-linux-amd64.zip"
cd "rclone-${version}-linux-amd64"
~~~

[Return to navigation](#navigation)

<a id="install"></a>

## Install rclone

Create a personal executable directory if it does not already exist:

~~~bash
mkdir -p ~/.local/bin
~~~

From inside the extracted directory, copy the executable into it:

~~~bash
cp rclone ~/.local/bin/rclone
~~~

Make it executable:

~~~bash
chmod 700 ~/.local/bin/rclone
~~~

Verify the installation:

~~~bash
~/.local/bin/rclone version
~~~

If the version appears, rclone is installed. No system files have been modified.

Output example:

~~~text
rclone v1.76.0
- os/version: linuxmint 22.3 (64 bit)
- os/kernel: 7.0.0-43-generic (x86_64)
- os/type: linux
- os/arch: amd64
- go/version: go1.27.3
- go/linking: static
- go/tags: none
~~~

[Return to navigation](#navigation)

<a id="path"></a>

## Configure PATH

Check whether the terminal can already find rclone:

~~~bash
command -v rclone
~~~

If it returns your home directory's `.local/bin/rclone`, skip this next step.

### Configure Bash

If needed edit `~/.bashrc` and add the path:

~~~bash
nano ~/.bashrc
~~~

Add this line at the end:

~~~bash
export PATH="$HOME/.local/bin:$PATH"
~~~

Save the file and reload it:

~~~bash
source ~/.bashrc
~~~

For Zsh, use `~/.zshrc` instead. Verify that the intended executable is found with `command -v rclone`, then run:

~~~bash
rclone version
~~~

[Return to navigation](#navigation)

<a id="config"></a>

## Configure rclone

Start the interactive configuration tool:

~~~bash
rclone config
~~~

Follow the prompts if you need to create a remote. Existing remotes are listed automatically. Local filesystem operations do not require a configured remote; the backup example below uses named aliases.

Find the actual configuration file location:

~~~bash
rclone config file
~~~

The usual Linux configuration location is `~/.config/rclone/rclone.conf`. <a id="cite-docs"></a> ([Rclone, n.d.-a](#ref-docs))

Once the configuration file exists, restrict access to it because it may contain credentials:

~~~bash
chmod 600 ~/.config/rclone/rclone.conf
~~~

If the reported location differs, use that location instead.

[Return to navigation](#navigation)

<a id="backup"></a>

## Back up your home directory

The following existing OSAT configuration defines a shared local filesystem backend and three aliases. It is stored in `~/.config/rclone/rclone.conf`. If these remotes already exist, there is no need to recreate them. Use `rclone config redacted` to inspect the configuration.

~~~ini
# OSAT Fluent Rclone Tool
# Configuration version: 0.1.0
# Date: 2026-12-02
# Target: Rclone v1.76.0
# Status: Production candidate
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

[4tb]
type = alias
remote = osat-local:/media/initial/4TB
~~~

| Remote | Location | Purpose |
| --- | --- | --- |
| `osat-local:` | Local filesystem backend | Shared settings |
| `home:` | `/home/initial` | Source |
| `lenny:` | `/media/initial/LENNY` | Backup disk |
| `4tb:` | `/media/initial/4TB` | Backup disk |

### Choose a backup subdirectory

An external disk can hold backups alongside other files. The remotes point to the disk roots; the path after the colon selects a directory within that disk. No configuration changes are needed.

| Destination | Rclone path | Filesystem path |
| --- | --- | --- |
| LENNY (confirmed) | `lenny:rclone/initial` | `/media/initial/LENNY/rclone/initial/` |
| 4TB (proposed) | `4tb:rclone/initial` | `/media/initial/4TB/rclone/initial/` |

The `rclone/initial` subdirectory is optional, not an rclone requirement. Choose any suitable directory, for example `backups/initial`. Rclone copies the contents of `home:` into the selected destination. Reuse the same directory for subsequent backups, verification and restoration. Avoid copying directly to the disk root if it holds unrelated files.

### Check the external disk

Plug in the desired disk and confirm it is mounted:

~~~bash
mountpoint /media/initial/LENNY
mountpoint /media/initial/4TB
~~~

Only the disk you intend to use needs to be mounted.

### Preview the backup

LENNY:

~~~bash
mountpoint -q /media/initial/LENNY && rclone copy home: lenny:rclone/initial --dry-run --progress
~~~

4TB:

~~~bash
mountpoint -q /media/initial/4TB && rclone copy home: 4tb:rclone/initial --dry-run --progress
~~~

A LENNY dry run was tested successfully, and the GUI backup was observed at `lenny:rclone/initial`. The 4TB destination remains proposed and untested. The mountpoint guard checks that the destination is mounted before starting the transfer.

### Run the backup

After reviewing the dry run, repeat the appropriate command without `--dry-run`:

~~~bash
mountpoint -q /media/initial/LENNY && rclone copy home: lenny:rclone/initial --progress
~~~

~~~bash
mountpoint -q /media/initial/4TB && rclone copy home: 4tb:rclone/initial --progress
~~~

Use the existing backup directory if it differs from `rclone/initial`; do not create a second full backup unintentionally. Keep the disk connected until the transfer finishes.

`copy` transfers new and changed files without deleting destination-only files, but may overwrite changed files. It is not versioned backup history. The local backend preserves symbolic links as `.rclonelink` files and does not traverse other filesystems within the source. Full metadata preservation is not enabled here; the previously tested metadata mapper for read-only directories remains a separate requirement. A successful dry run does not prove that every file can be copied.

### Verify the backup

For LENNY, compare source files with the destination:

~~~bash
mountpoint -q /media/initial/LENNY && rclone check home: lenny:rclone/initial --one-way
~~~

For 4TB:

~~~bash
mountpoint -q /media/initial/4TB && rclone check home: 4tb:rclone/initial --one-way
~~~

Review errors and differences. Destination-only files are allowed. Files changing during the backup may produce differences; this check is not a complete metadata or restore test.

[Return to navigation](#navigation)

<a id="gui"></a>

## Back up using the web GUI

Start the embedded GUI as your ordinary Linux user:

~~~bash
rclone gui
~~~

No root privileges or `sudo` are required. GUI authentication is separate from Linux administrator privileges. Use the authenticated browser window opened by rclone, or the local URL and credentials printed in the terminal. Keep the GUI local and do not share credentials. <a id="cite-gui"></a> ([Rclone, n.d.-c](#ref-gui))

Before starting a transfer, confirm the desired external disk is mounted using the commands above. The GUI has not been confirmed to enforce the mountpoint guard.

### Copy (backup) files

Open Explore in the GUI and select "/" in the left hand windows. Then find your home directory (your user name) in the right hand window and select the Transfer icon:

![image-20261204220345837](/home/initial/areas/development/osat-fluent-rclone-tool/lang/en/docs/guides/rclone/rclone-rootless-linux-installation-v0.3.1.assets/image-20261204220345837.png)

This will open the Transfer dialog box in the bottom left corner:

![image-20261204220736174](/home/initial/areas/development/osat-fluent-rclone-tool/lang/en/docs/guides/rclone/rclone-rootless-linux-installation-v0.3.1.assets/image-20261204220736174.png)

IMPORTANT **Do not** choose **Move here** or **Copy here** just yet! 

First Select the destination that you want to copy or move to. In the image below we select Lenny and then the directory rclone on Lenny:

![image-20261204221418296](/home/initial/areas/development/osat-fluent-rclone-tool/lang/en/docs/guides/rclone/rclone-rootless-linux-installation-v0.3.1.assets/image-20261204221418296.png)

 

- If a dry-run option is available, use it first. Otherwise preview using the terminal command above.
- Start the transfer and review its results.

The Explore and transfer-icon workflow reflects the supplied GUI notes. The GUI copy was observed at the confirmed LENNY destination; verification is still in progress. The optional GUI dry-run controls have not been independently tested. Keep the terminal open until transfers finish; press Ctrl+C to stop the GUI when finished.

[Return to navigation](#navigation)

<a id="update"></a>

## Update rclone

Stop any running rclone transfers and close the GUI before updating.

Run:

~~~bash
~/.local/bin/rclone selfupdate
~~~

Check the installed version:

~~~bash
rclone version
~~~

Because you own the executable, no `sudo` is required. Updating a release with the embedded GUI also updates its bundled interface. <a id="cite-update"></a> ([Rclone, n.d.-e](#ref-update))

[Return to navigation](#navigation)

<a id="resources"></a>

## Resources

- [Official rclone website](https://rclone.org/)
- [Rclone release history](https://rclone.org/changelog/)
- [Rclone community forum](https://forum.rclone.org/)

- [Rootless logging](rclone-rootless-logging-v0.1.1.md)

- [Mounts and servers](rclone-rootless-mounts-and-servers-v0.1.1.md)

- [Backup validation and restoration](rclone-rootless-backup-validation-v0.1.1.md)

[Return to navigation](#navigation)

<a id="references"></a>

## References

<a id="ref-docs"></a>
Rclone. (n.d.-a). *Documentation*. https://rclone.org/docs/ [Return to citation](#cite-docs)

<a id="ref-download"></a>
Rclone. (n.d.-b). *Downloads*. https://rclone.org/downloads/ [Return to citation](#cite-download)

<a id="ref-gui"></a>
Rclone. (n.d.-c). *GUI*. https://rclone.org/gui/ [Return to citation](#cite-gui)

<a id="ref-install"></a>
Rclone. (n.d.-d). *Install*. https://rclone.org/install/ [Return to citation](#cite-install)

<a id="ref-update"></a>
Rclone. (n.d.-e). *Rclone selfupdate*. https://rclone.org/commands/rclone_selfupdate/ [Return to citation](#cite-update)

[Return to navigation](#navigation)

<a id="license"></a>

## License

Proposed documentation license: [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/).

[Return to navigation](#navigation)
