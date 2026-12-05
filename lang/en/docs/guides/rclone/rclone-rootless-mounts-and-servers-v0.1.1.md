---
dc:
  title: Using rclone mounts and servers without root privileges
  description: A practical introduction to remote filesystem access and network backup services with rclone.
  language: en-CA
  date: 2026-12-04
  type: Text
  format: text/markdown
  identifier: rclone-rootless-mounts-and-servers-v0.1.1
  subject: [rclone, Linux, mounts, servers, remote backups]
  rights: CC BY 4.0 proposed
sat:
  version: 0.1.1
  status: draft
---

# Using rclone mounts and servers without root privileges

Rclone can make remote storage accessible as a local directory, expose storage to other computers over a network, and transfer files between storage locations. Mounts and servers can support remote backups, but neither is required for ordinary rclone backups.

<a id="navigation"></a>

## Navigation

~~~mermaid
flowchart TD
    accTitle: Rclone mounts, servers and backup options
    accDescr: Choose direct copying for backups, mounting for local access, or serving for network access. Each option links to its corresponding section.
    A[Rclone] --> B[Mounts]
    A --> C[Servers]
    A --> D[Direct backups]
    C --> E[Restic backups]
    B --> F[Security]
    C --> F
    D --> F
    classDef blue fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef green fill:#dcfce7,stroke:#166534,color:#14532d
    classDef amber fill:#fef3c7,stroke:#92400e,color:#78350f
    class A,B blue
    class C,D,E green
    class F amber
    click B href "#mounts"
    click C href "#servers"
    click D href "#backups"
    click E href "#restic"
    click F href "#security"
~~~

Text navigation: [Mounts](#mounts), [Servers](#servers), [Backups](#backups), [Restic](#restic), [Web GUI](#gui), [Security](#security), [Resources](#resources), [References](#references), [License](#license).

## Choosing the appropriate operation

| Operation | Purpose |
| --- | --- |
| Copy | Transfer files without deleting destination-only files. Existing files can be overwritten. |
| Sync | Make the destination match the source, including deletions. |
| Mount | Make storage accessible through a local filesystem directory. |
| Serve | Expose storage through a network protocol. |

<a id="mounts"></a>

## Mounts

A mount provides live filesystem access to storage such as SFTP, S3 or Google Drive. It does not create a separate backup. On Linux, rclone mounts require working FUSE support and permission to use it. <a id="cite-mount"></a> ([Rclone, n.d.-b](#ref-mount))

~~~mermaid
flowchart TD
    accTitle: Accessing remote storage through a mount
    accDescr: A configured remote is connected through rclone mount to a local directory accessible by applications.
    A[Remote storage] <--> B[Rclone mount]
    B <--> C[Local directory]
    C <--> D[File manager or application]
    classDef blue fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef green fill:#dcfce7,stroke:#166534,color:#14532d
    class A,B blue
    class C,D green
~~~

Configure a remote using `rclone config`. In this example, `remote:` is a placeholder for that configured remote.

Check access:

~~~bash
rclone lsd remote:
~~~

Create an empty mount directory and mount the remote read-only:

~~~bash
mkdir -p ~/mnt/remote
rclone mount remote: ~/mnt/remote --read-only
~~~

Open `~/mnt/remote` in your file manager. Keep the terminal running. Press Ctrl+C in that terminal to stop the mount after closing files that use it.

For writable access, omit `--read-only` and consider `--vfs-cache-mode writes` for application compatibility. Changes may affect the original remote files. Allow pending writes to finish before disconnecting.

If FUSE is unavailable, an administrator may need to enable or install it. The rclone executable itself does not require root privileges.

[Return to navigation](#navigation)

<a id="servers"></a>

## Servers

The `rclone serve` command makes a configured storage location accessible to clients through a selected protocol. <a id="cite-serve"></a> ([Rclone, n.d.-c](#ref-serve))

| Protocol | Typical use |
| --- | --- |
| SFTP | Secure remote file transfers and backup destinations. |
| Restic | Storage endpoint for encrypted, versioned Restic backups. |
| S3 | S3-compatible storage access. |
| WebDAV | Remote file access. |
| HTTP | File distribution. |
| NFS | Network filesystem access on trusted networks. |
| DLNA | Media streaming. |

~~~mermaid
flowchart TD
    accTitle: Personal backup storage server
    accDescr: Remote clients connect to an authenticated rclone server which exposes a dedicated directory on a mounted external backup disk.
    A[Laptop] --> D[Authenticated rclone server]
    B[Workstation] --> D
    C[Other server] --> D
    D --> E[Dedicated backup directory]
    E --> F[LENNY or 4TB]
    classDef blue fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef green fill:#dcfce7,stroke:#166534,color:#14532d
    class A,B,C,D blue
    class E,F green
~~~

### Example: SFTP server

Use a dedicated directory rather than exposing your home directory or existing local backup. First confirm LENNY is mounted:

~~~bash
mountpoint /media/initial/LENNY
~~~

Only continue if the disk is mounted. Create a separate directory:

~~~bash
mkdir -p /media/initial/LENNY/remote-backups
~~~

With an existing `~/.ssh/authorized_keys` containing only appropriately trusted client public keys, start a local-only SFTP server:

~~~bash
mountpoint -q /media/initial/LENNY && rclone serve sftp lenny:remote-backups --addr 127.0.0.1:2022 --authorized-keys "$HOME/.ssh/authorized_keys"
~~~

This uses a non-privileged port and public-key authentication. Rclone SFTP authentication is separate from a Linux administrator login. <a id="cite-sftp"></a> ([Rclone, n.d.-e](#ref-sftp))

From another terminal on the same computer, connect using the corresponding private key:

~~~bash
sftp -P 2022 initial@127.0.0.1
~~~

Verify the server host key using a trusted source before accepting it. To connect from another computer, use an existing secure SSH tunnel or a deliberately configured trusted network interface with appropriate firewall restrictions. The local-only example is not directly reachable over the network.

Press Ctrl+C in the server terminal to stop it. Stop the server before unplugging LENNY.

[Return to navigation](#navigation)

<a id="backups"></a>

## Backup options

### Local backups

Continue using the existing aliases for your external disks. Choose a dedicated subdirectory if the disk also holds unrelated files. The confirmed LENNY destination is `lenny:rclone/initial`; the equivalent `4tb:rclone/initial` is proposed. Other directory names are equally valid. Use the same destination for copying, checking and restoring. Check the mountpoint before each transfer:

~~~bash
mountpoint -q /media/initial/LENNY && rclone copy home: lenny:rclone/initial --dry-run --progress
~~~

Remove `--dry-run` after reviewing the proposed transfer. Use the equivalent command for `4tb:` when that disk is mounted.

### Remote backups

For off-site backups, configure a remote storage provider and optionally an rclone crypt remote layered over it. You do not need to mount or serve it first.

~~~bash
rclone copy home: encrypted-remote:home/initial --dry-run --progress
~~~

`encrypted-remote:` is an example name for a configured crypt remote. Keep its encryption credentials safely backed up separately. <a id="cite-crypt"></a> ([Rclone, n.d.-a](#ref-crypt))

Copy is incremental but is not a versioned backup by itself. Changed destination files may be overwritten. Full metadata preservation and historical retention require additional configuration and testing.

[Return to navigation](#navigation)

<a id="restic"></a>

## Rclone and Restic

Rclone can expose storage through the Restic REST API using `rclone serve restic`. Restic is the backup client and provides encrypted repositories, deduplication, historical snapshots and restoration. Rclone provides the storage endpoint. <a id="cite-restic"></a> ([Rclone, n.d.-d](#ref-restic))

~~~mermaid
flowchart LR
    accTitle: Restic backup architecture
    accDescr: Restic encrypts and deduplicates backup data before sending it to an rclone storage endpoint.
    A[Source files] --> B[Restic client]
    B --> C[REST endpoint]
    C --> D[Backup repository]
    classDef blue fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef green fill:#dcfce7,stroke:#166534,color:#14532d
    class A,B blue
    class C,D green
~~~

Use a separate repository directory, authenticated transport and a securely stored Restic repository password. Encryption does not prevent an authorized storage writer from deleting repository data. Consider append-only storage and separate retention administration where appropriate.

Another option is for Restic to use its rclone backend directly, without running a separate persistent rclone server.

[Return to navigation](#navigation)

<a id="gui"></a>

## Web GUI

For rclone v1.76.0, launch the embedded interface as your ordinary Linux user:

~~~bash
rclone gui
~~~

The Mounts and Serves sections provide graphical access to these features. Select the configured remote, local mount directory or serving protocol as appropriate. Apply the same security and mountpoint checks used for the command-line examples. The exact GUI controls and their availability have not been locally verified for this guide.

[Return to navigation](#navigation)

<a id="security"></a>

## Security and operational practices

- Prefer direct `rclone copy` for ordinary local and remote backups.
- Use read-only mounts when you only need to browse files.
- Serve a dedicated directory, not the entire home directory or backup disk.
- Use authentication and encrypted transport for remote backup services.
- Bind locally by default and deliberately restrict any network exposure.
- Verify external disk mountpoints before starting transfers or servers; a startup check does not protect against subsequent disk disconnection.
- Stop servers and mounts before disconnecting storage.
- Store logs in `~/.local/state/rclone/` with restricted permissions.
- Test backup integrity and restoration separately. A working mount or server is not evidence of a successful backup.

The command examples are illustrative and have not been executed on the target workstation. The existing LENNY dry run was successful, but this does not validate the mount or server examples.

[Return to navigation](#navigation)

<a id="resources"></a>

## Resources

- [Rclone documentation](https://rclone.org/docs/)
- [Rclone web GUI](https://rclone.org/gui/)
- [Restic documentation](https://restic.readthedocs.io/)
- [Rootless installation](rclone-rootless-linux-installation-v0.3.1.md)
- [Rootless logging](rclone-rootless-logging-v0.1.1.md)

- [Backup validation and restoration](rclone-rootless-backup-validation-v0.1.1.md)

[Return to navigation](#navigation)

<a id="references"></a>

## References

<a id="ref-crypt"></a>
Rclone. (n.d.-a). *Crypt*. https://rclone.org/crypt/ [Return to citation](#cite-crypt)

<a id="ref-mount"></a>
Rclone. (n.d.-b). *Rclone mount*. https://rclone.org/commands/rclone_mount/ [Return to citation](#cite-mount)

<a id="ref-serve"></a>
Rclone. (n.d.-c). *Rclone serve*. https://rclone.org/commands/rclone_serve/ [Return to citation](#cite-serve)

<a id="ref-restic"></a>
Rclone. (n.d.-d). *Rclone serve restic*. https://rclone.org/commands/rclone_serve_restic/ [Return to citation](#cite-restic)

<a id="ref-sftp"></a>
Rclone. (n.d.-e). *Rclone serve sftp*. https://rclone.org/commands/rclone_serve_sftp/ [Return to citation](#cite-sftp)

[Return to navigation](#navigation)

<a id="license"></a>

## License

Proposed documentation license: [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/).

[Return to navigation](#navigation)
