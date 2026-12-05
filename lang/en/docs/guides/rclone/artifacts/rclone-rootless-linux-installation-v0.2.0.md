---
dc:
  title: Installing rclone in your Linux home directory
  description: Simple manual instructions for installing, configuring and updating rclone without sudo.
  language: en-CA
  date: 2026-12-04
  type: Text
  format: text/markdown
  identifier: rclone-rootless-linux-installation-v0.2.0
  subject: [rclone, Linux, rootless installation]
  rights: CC BY 4.0 proposed
sat:
  version: 0.2.0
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
    D --> E[Web GUI]
    D --> F[Update]
    classDef blue fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef green fill:#dcfce7,stroke:#166534,color:#14532d
    class A,B,C blue
    class D,E,F green
    click A href "#download"
    click B href "#install"
    click C href "#path"
    click D href "#config"
    click E href "#gui"
    click F href "#update"
~~~

Text navigation: [Download](#download), [Install](#install), [Configure PATH](#path), [Configure rclone](#config), [Web GUI](#gui), [Update](#update), [Resources](#resources), [References](#references), [License](#license).

<a id="download"></a>

## Download rclone

Open a terminal. Check your computer's architecture:

~~~bash
uname -m
~~~

If the result is `x86_64`, use the Linux AMD64 download below. If it is `aarch64`, choose Linux ARM64 on the [official downloads page](https://rclone.org/downloads/).



Download the current stable Linux AMD64 release is here

~~~bash
cd ~/Downloads

curl -fLO https://downloads.rclone.org/version.txt

version=$(awk '{print $2}' version.txt)

curl -fLO "https://downloads.rclone.org/${version}/rclone-${version}-linux-amd64.zip"

curl -fLO "https://downloads.rclone.org/${version}/SHA256SUMS"

grep -F "rclone-${version}-linux-amd64.zip" SHA256SUMS | sha256sum -c
~~~

Extract the archive:

~~~bash
unzip "rclone-${version}-linux-amd64.zip"
cd "rclone-${version}-linux-amd64"
~~~

Open the extracted directory in your terminal. Its name contains the release version; use Tab completion after typing `cd rclone-v`.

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



[Return to navigation](#navigation)

<a id="path"></a>

## Configure PATH

Check whether the terminal can already find rclone:

~~~bash
command -v rclone
~~~

If it returns your home directory's `.local/bin/rclone`, skip this next step.

#### Configure .bashrc

If needed edit `~/..bashrc` and add the path:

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

Follow the prompts to create a remote if you need one. Local filesystem operations do not require a configured remote.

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

<a id="gui"></a>



## **Backup objectives**

- Automatically identify which external backup disk is mounted.
- Never write to an unmounted disk's mountpoint.
- Perform incremental, non-destructive backups using `rclone copy`.
- Preserve file metadata where possible.
- Retain our previously developed solution for read-only directories.
- Verify backup integrity.
- Operate entirely without administrative privileges.

For now, let's not change anything. Please provide the output of:

```
rclone config redacted
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS
```

We can then establish the correct configuration using your existing remotes and backup disks.

\# OSAT Fluent Rclone Tool
\# Configuration version: 0.1.0
\# Date: 2026-12-02
\# Target: Rclone v1.76.0
\# Status: Production candidate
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



Your configuration is correct. You do not need to change it.

## **Configured remotes**

| Remote        | Location                 | Purpose                    |
| ------------- | ------------------------ | -------------------------- |
| `osat-local:` | Local filesystem backend | Shared filesystem settings |
| `home:`       | `/home/initial`          | Backup source              |
| `lenny:`      | `/media/initial/LENNY`   | Backup destination         |
| `4tb:`        | `/media/initial/4TB`     | Backup destination         |

## **Check which backup disks are mounted**

```
mountpoint /media/initial/LENNY
mountpoint /media/initial/4TB
```

## **Test a backup**

LENNY:

```
mountpoint -q /media/initial/LENNY && rclone copy home: lenny:home/initial --dry-run --progress
```

4TB:

```
mountpoint -q /media/initial/4TB && rclone copy home: 4tb:home/initial --dry-run --progress
```

The `mountpoint` check prevents accidentally backing up to your internal disk when the external disk is disconnected.

## **Important considerations**

- `rclone copy` does not delete files from the destination.
- `one_file_system = true` prevents traversal into other mounted filesystems within your home directory.
- `links = true` preserves symbolic links using rclone's `.rclonelink` representation.
- We still need to address metadata preservation using our previously tested metadata mapper, which resolves the read-only directory problem.

For now, I would leave your `rclone.conf` unchanged and test both destinations using the dry-run commands above.

ok, lenny is the current disk and 

```
mountpoint -q /media/initial/LENNY && rclone copy home: lenny:home/initial --dry-run --progress
```

does a dry run so it appears that is all good. How can I use the webgui to do the backup, do I need to sign in as an admin user?





No. **You do not need to sign in as a Linux administrator or use** `sudo`**.**

The rclone web GUI runs under your existing Linux user account (`initial`) and uses your existing rclone configuration and filesystem permissions.

Start it from your terminal:

```
rclone gui
```

Any authentication requested by the web GUI is separate from Linux administrator privileges.

## **Perform the backup**

First, confirm LENNY is mounted:

```
mountpoint /media/initial/LENNY
```

In the web GUI, go to explore and select the directory you want to backup (copy) or move. For example /home/initial .

choose the transfer icon (paper airplain icon on the far rights). Select copy and then selected the target directory, for example 4tb/rclone 

look for the file browser and copy operation, using these settings:

| Setting               | Value             |
| --------------------- | ----------------- |
| Source remote         | `home:`           |
| Destination remote    | `lenny:`          |
| Destination directory | `home/initial`    |
| Operation             | Copy              |
| Dry run               | Enabled initially |

Choose **Copy**, not Sync, to avoid deleting destination files.

## **Authentication**

Rclone automatically generates GUI credentials and opens your browser already authenticated. Keep the terminal running while using the GUI. 

Rclone+1



## **Important**

Unlike your terminal command, the GUI has not been confirmed to check whether LENNY is actually mounted. Always verify this before starting a backup.

I have also not verified the exact transfer controls available in your installed GUI version.

## Open the web GUI

On recent versions with the embedded GUI, including v1.76, run:

~~~bash
rclone gui
~~~

The interface opens in your browser or provides a local URL. Keep the terminal open while using it. Press Ctrl+C to stop it. Keep the GUI bound to the local computer and do not share URLs containing credentials. <a id="cite-gui"></a> ([Rclone, n.d.-c](#ref-gui))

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
