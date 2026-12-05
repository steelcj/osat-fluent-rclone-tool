---
dc:
  title: Rootless rclone logging
  description: Practical logging and retention for user-managed rclone backups and the web GUI.
  language: en-CA
  date: 2026-12-04
  type: Text
  format: text/markdown
  identifier: rclone-rootless-logging-v0.1.1
  subject: [rclone, Linux, logging, backups, XDG]
  rights: CC BY 4.0 proposed
sat:
  version: 0.1.1
  status: draft
  target: rclone v1.76.0
---

# Rootless rclone logging

This guide provides manual instructions for logging home-directory backups to LENNY and 4TB, and for logging the embedded rclone web GUI. No root privileges, scripts or external log rotation services are required.

<a id="navigation"></a>

## Navigation

~~~mermaid
flowchart TD
    accTitle: Rootless rclone logging workflow
    accDescr: Create a private log directory, select a log level, record backup or GUI activity, and review retained logs.
    A[Log directory] --> B[Logging policy]
    B --> C[Backup logging]
    B --> D[GUI logging]
    C --> E[Review and verify]
    D --> E
    E --> F[Retention and privacy]
    classDef blue fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef green fill:#dcfce7,stroke:#166534,color:#14532d
    classDef amber fill:#fef3c7,stroke:#92400e,color:#78350f
    class A,B blue
    class C,D green
    class E,F amber
    click A href "#location"
    click B href "#policy"
    click C href "#backup"
    click D href "#gui"
    click E href "#review"
    click F href "#retention"
~~~

Text navigation: [Log directory](#location), [Logging policy](#policy), [Backup logging](#backup), [GUI logging](#gui), [Review and verify](#review), [Retention and privacy](#retention), [Resources](#resources), [References](#references), [License](#license).

<a id="location"></a>

## Log directory

Store logs in `~/.local/state/rclone/`. This follows the XDG convention for persistent user state, including logs. If `XDG_STATE_HOME` is set to a different absolute directory, use that directory instead of `~/.local/state`. <a id="cite-xdg"></a> ([freedesktop.org, n.d.](#ref-xdg))

~~~bash
mkdir -p ~/.local/state/rclone
chmod 700 ~/.local/state/rclone
umask 077
~~~

The umask applies to the current shell and restricts newly created files. The private directory protects its contents from other ordinary users. Existing log files should have permissions `600`.

Recommended layout:

~~~text
~/.local/state/rclone/
├── lenny-backup.log
├── lenny-check.log
├── 4tb-backup.log
├── 4tb-check.log
└── gui.log
~~~

Keep logs on the workstation so they remain available even when the external disks are disconnected.

[Return to navigation](#navigation)

<a id="policy"></a>

## Logging policy

Use the following settings as a starting point. Rclone supports four log levels, file output and native rotation. <a id="cite-logging"></a> ([Rclone, n.d.-b](#ref-logging))

| Setting | Recommendation |
| --- | --- |
| Log level | `INFO` for backups and verification |
| GUI log level | `NOTICE` for routine use, `INFO` for transfer details |
| Timestamps | `--log-format date,time,UTC` |
| Rotation size | `10M` |
| Old files per log | `5` |
| Maximum age of rotated files | `30d` |
| Compression | Enabled |

Use `DEBUG` only for troubleshooting, and `ERROR` only when deliberately suppressing routine information. The default `NOTICE` is useful for lower-volume logs. UTC provides consistent timestamps across machines; omit `UTC` if local timestamps are preferred.

[Return to navigation](#navigation)

<a id="backup"></a>

## Backup logging

These commands assume the existing remotes `home:`, `lenny:` and `4tb:` are configured. The mountpoint guard checks that the destination is mounted before starting a transfer. Do not unplug a disk during a backup.

The examples use the confirmed LENNY subdirectory `rclone/initial` and the proposed equivalent on 4TB. If you choose another directory, use that same path in both copy and check commands. The disk aliases remain unchanged.

### LENNY

~~~bash
mountpoint -q /media/initial/LENNY && \
rclone copy home: lenny:rclone/initial --progress \
  --log-level INFO --log-format date,time,UTC \
  --log-file "$HOME/.local/state/rclone/lenny-backup.log" \
  --log-file-max-size 10M --log-file-max-backups 5 \
  --log-file-max-age 30d --log-file-compress
~~~

### 4TB

~~~bash
mountpoint -q /media/initial/4TB && \
rclone copy home: 4tb:rclone/initial --progress \
  --log-level INFO --log-format date,time,UTC \
  --log-file "$HOME/.local/state/rclone/4tb-backup.log" \
  --log-file-max-size 10M --log-file-max-backups 5 \
  --log-file-max-age 30d --log-file-compress
~~~

Add `--dry-run` before executing either command for a simulation. Use `copy`, not `sync`, to retain destination-only files. Copy may still overwrite changed files; these commands do not implement version history or full metadata preservation.

[Return to navigation](#navigation)

<a id="gui"></a>

## Web GUI logging

~~~bash
rclone gui \
  --log-level INFO --log-format date,time,UTC \
  --log-file "$HOME/.local/state/rclone/gui.log" \
  --log-file-max-size 10M --log-file-max-backups 5 \
  --log-file-max-age 30d --log-file-compress
~~~

The GUI runs as your regular Linux user. Retain its default local-only network binding and authentication. <a id="cite-gui"></a> ([Rclone, n.d.-c](#ref-gui))

Check the external disk mountpoint before starting a GUI transfer. The GUI command does not provide the shell mountpoint guard. GUI activity is recorded in the process log, not automatically in the separate destination-specific CLI logs. Confirm actual transfer logging with a small test copy. If logging redirects startup information, consult the GUI log privately for connection details. Stop the GUI with Ctrl+C when finished.

[Return to navigation](#navigation)

<a id="review"></a>

## Review and verify

Watch an active backup from a second terminal:

~~~bash
tail -F ~/.local/state/rclone/lenny-backup.log
~~~

Find errors in the current log:

~~~bash
grep -F 'ERROR' ~/.local/state/rclone/lenny-backup.log
~~~

Immediately after a backup command finishes, inspect its exit status:

~~~bash
echo $?
~~~

Zero indicates success for the guarded command; a nonzero result requires investigation. Earlier retry errors may appear in a log even if the operation eventually succeeds. An empty error search is not proof of integrity.

Verify the LENNY backup separately, with applications that modify source files stopped where practical:

~~~bash
mountpoint -q /media/initial/LENNY && \
rclone check home: lenny:rclone/initial --one-way \
  --log-level INFO --log-format date,time,UTC \
  --log-file "$HOME/.local/state/rclone/lenny-check.log" \
  --log-file-max-size 10M --log-file-max-backups 5 \
  --log-file-max-age 30d --log-file-compress
~~~

For 4TB, substitute `/media/initial/4TB`, `4tb:rclone/initial` and `4tb-check.log`. The one-way check permits extra destination files, consistent with non-destructive copies. It checks file data, not complete filesystem metadata or restore readiness. <a id="cite-check"></a> ([Rclone, n.d.-a](#ref-check))

Because the logs themselves are inside `home:`, they may change during copying or checking. If desired, add `--exclude '/.local/state/rclone/**'` consistently to copy and check to omit only these operational logs. This is optional, not a default exclusion. Preserve closed logs separately if required.

[Return to navigation](#navigation)

<a id="retention"></a>

## Retention and privacy

The proposed rotation policy keeps the active file and up to five rotated files for each operation. Age-based cleanup applies to rotated logs when rotation maintenance runs, not as an independent daily cleanup service. A busy backup can consume the retention allowance quickly. Adjust limits after observing a full backup.

Check disk usage and permissions:

~~~bash
du -sh ~/.local/state/rclone
ls -lh ~/.local/state/rclone
~~~

Logs may expose private filenames, paths, remote details and potentially authentication information. Do not publish raw logs or commit them to Git. Redact sensitive information before sharing. Avoid HTTP header or authentication dumps. Do not run multiple rclone processes against the same rotating log file simultaneously.

A log is an operational record, not a substitute for verification or a restore test. The recommended rotation policy and GUI logging examples have been checked against the official documentation but have not been live-tested on this workstation.

[Return to navigation](#navigation)

<a id="resources"></a>

## Resources

- [Rclone global flags](https://rclone.org/flags/)
- [Rclone copy](https://rclone.org/commands/rclone_copy/)
- [Rclone community forum](https://forum.rclone.org/)
- [Rootless installation](rclone-rootless-linux-installation-v0.3.1.md)

- [Mounts and servers](rclone-rootless-mounts-and-servers-v0.1.1.md)

- [Backup validation and restoration](rclone-rootless-backup-validation-v0.1.1.md)

[Return to navigation](#navigation)

<a id="references"></a>

## References

<a id="ref-xdg"></a>
freedesktop.org. (n.d.). *XDG Base Directory Specification*. https://specifications.freedesktop.org/basedir/latest/ [Return to citation](#cite-xdg)

<a id="ref-check"></a>
Rclone. (n.d.-a). *Rclone check*. https://rclone.org/commands/rclone_check/ [Return to citation](#cite-check)

<a id="ref-logging"></a>
Rclone. (n.d.-b). *Documentation*. https://rclone.org/docs/#logging [Return to citation](#cite-logging)

<a id="ref-gui"></a>
Rclone. (n.d.-c). *Rclone gui*. https://rclone.org/commands/rclone_gui/ [Return to citation](#cite-gui)

[Return to navigation](#navigation)

<a id="license"></a>

## License

Proposed documentation license: [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/).

[Return to navigation](#navigation)
