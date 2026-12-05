---
dc:
  title: Rclone rootless backup validation and restoration
  description: Manual post-backup verification, restoration testing and safe disconnection of external backup disks.
  language: en-CA
  date: 2026-12-04
  type: Text
  format: text/markdown
  identifier: rclone-rootless-backup-validation-v0.1.1
  subject: [rclone, backup, verification, restoration, Linux]
  rights: CC BY 4.0 proposed
sat:
  version: 0.1.1
  status: draft
---

# Rclone rootless backup validation and restoration

A completed backup transfer is not sufficient evidence of a recoverable backup. Review the transfer results, verify file contents, test restoration and safely disconnect the external disk. These instructions require neither root nor sudo.

<a id="navigation"></a>

## Navigation

~~~mermaid
flowchart TD
    accTitle: Post-backup validation workflow
    accDescr: Confirm the disk is mounted, review logs, verify contents, test restoration and safely eject the disk. Investigate failures before treating the backup as validated.
    A[Confirm disk and completed transfer] --> B[Review logs]
    B --> C[Verify file contents]
    C --> D{Verification successful?}
    D -->|Yes| E[Test restoration]
    D -->|No| F[Investigate differences]
    F --> C
    E --> G{Restoration successful?}
    G -->|Yes| H[Safely eject disk]
    G -->|No| F
    H --> I[Repeat with second disk]
    classDef blue fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef green fill:#dcfce7,stroke:#166534,color:#14532d
    classDef amber fill:#fef3c7,stroke:#92400e,color:#78350f
    class A,B,C,E blue
    class H,I green
    class D,F,G amber
    click A href "#prepare"
    click B href "#logs"
    click C href "#verify"
    click D href "#differences"
    click E href "#restore"
    click F href "#differences"
    click G href "#restore"
    click H href "#disconnect"
    click I href "#second-disk"
~~~

Text navigation: [Prepare](#prepare), [Review logs](#logs), [Verify](#verify), [Investigate differences](#differences), [Restore](#restore), [Disconnect](#disconnect), [Second disk](#second-disk), [Checklist](#checklist), [Resources](#resources), [References](#references), [License](#license).

<a id="prepare"></a>

## Prepare

Ensure the backup operation has finished and the intended external disk remains mounted.

~~~bash
mountpoint /media/initial/LENNY
~~~

The examples use the existing OSAT configuration and confirmed destination `lenny:rclone/initial` (`/media/initial/LENNY/rclone/initial/`). The equivalent `4tb:rclone/initial` is proposed and has not been confirmed. The subdirectory is user-selectable and does not require changes to the disk aliases. If the GUI backup used another destination directory, substitute that actual directory throughout. Do not assume that a completed GUI transfer used the same destination as an earlier terminal dry run.

| Remote | Purpose |
| --- | --- |
| `home:` | `/home/initial` |
| `lenny:` | `/media/initial/LENNY` |
| `4tb:` | `/media/initial/4TB` |

[Return to navigation](#navigation)

<a id="logs"></a>

## Review backup logs

If logging was enabled for the terminal backup, review its log:

~~~bash
grep -Ei 'ERROR|CRITICAL' ~/.local/state/rclone/lenny-backup.log
~~~

For a GUI backup, review the transfer result in the GUI and, if configured, `~/.local/state/rclone/gui.log`. No matching error messages is encouraging but does not establish success. Check the final transfer status and ensure the log belongs to the relevant run. If no log was configured, proceed with integrity verification.

[Return to navigation](#navigation)

<a id="verify"></a>

## Verify backup integrity

~~~bash
mountpoint -q /media/initial/LENNY && rclone check home: lenny:rclone/initial --one-way --progress
~~~

Immediately afterwards, check the exit status:

~~~bash
echo $?
~~~

An exit status of `0` indicates success; a nonzero status requires investigation, including a possible failed mountpoint check. Rclone check compares file sizes and available hashes without changing either location. The `--one-way` option allows additional files in the destination, consistent with non-destructive backups. <a id="cite-check"></a> ([Rclone, n.d.-a](#ref-check))

Look for zero errors and zero differences. Verification can take considerable time because local files may need to be read in full.

[Return to navigation](#navigation)

<a id="differences"></a>

## Investigate differences

Files may have changed since the backup, particularly browser profiles, application databases and active logs. Close applications where practical, review missing or differing files and repeat the copy and check as appropriate. Do not dismiss unexplained errors or use sync merely to eliminate destination-only files.

A successful content check does not establish that permissions, ownership, empty directories, special files or all other filesystem metadata were preserved. The current copy workflow also does not retain historical versions of overwritten files by default.

[Return to navigation](#navigation)

<a id="restore"></a>

## Test restoration

Choose a small directory containing important files. Restore it into a new temporary directory outside the home directory to avoid overwriting live data or including restored files in subsequent home backups.

~~~bash
restore_dir=$(mktemp -d /tmp/rclone-restore.XXXXXXXX)
mountpoint -q /media/initial/LENNY && rclone copy lenny:rclone/initial/Documents "$restore_dir" --progress
~~~

Replace `Documents` with an actual backed-up directory if necessary. Choose a small sample that fits on the local disk. Check the restored contents:

~~~bash
mountpoint -q /media/initial/LENNY && rclone check lenny:rclone/initial/Documents "$restore_dir" --progress
~~~

Open several restored files and confirm that they are usable. Check permissions and symbolic links where relevant. Rclone copy does not delete extra destination files. <a id="cite-copy"></a> ([Rclone, n.d.-b](#ref-copy))

Display the temporary directory location:

~~~bash
printf '%s\n' "$restore_dir"
~~~

Remove the test directory using the file manager when finished. Never remove the original backup or live source files during this test.

[Return to navigation](#navigation)

<a id="disconnect"></a>

## Safely disconnect LENNY

- Confirm all transfers, integrity checks and restoration tests have finished.
- Stop any rclone mounts or servers using the disk, and close the GUI if no longer needed.
- Close other applications accessing the external disk.
- Use the eject or safely remove action in the Linux Mint file manager, Nemo.
- Disconnect the disk only after the system confirms it is safe. If the disk is busy, investigate rather than forcing removal.

[Return to navigation](#navigation)

<a id="second-disk"></a>

## Repeat with 4TB

Connect the second disk and confirm its mountpoint. Perform the backup and then verify it independently.

~~~bash
mountpoint -q /media/initial/4TB && rclone copy home: 4tb:rclone/initial --progress
mountpoint -q /media/initial/4TB && rclone check home: 4tb:rclone/initial --one-way --progress
~~~

Repeat the restoration test using `4tb:rclone/initial` and the 4TB mountpoint. Store at least one disconnected backup disk separately, ideally off-site. Two disks kept in the same location are vulnerable to the same physical incidents.

[Return to navigation](#navigation)

<a id="checklist"></a>

## Backup validation checklist

- [ ] Backup transfer completed successfully.
- [ ] Relevant logs and transfer results reviewed.
- [ ] File integrity verified without unexplained differences.
- [ ] Sample restoration completed and files opened successfully.
- [ ] External disk safely disconnected.
- [ ] Second backup disk independently backed up and verified.
- [ ] At least one backup stored separately.

Record the validation date, disk, destination and outcome. Repeat this process after subsequent backups. Sample restoration increases confidence but does not guarantee that every file or all metadata can be restored.

[Return to navigation](#navigation)

<a id="resources"></a>

## Resources

Companion documents from this series, assuming they are stored in the same directory:

- [Rootless installation](rclone-rootless-linux-installation-v0.3.1.md)
- [Rootless logging](rclone-rootless-logging-v0.1.1.md)
- [Mounts and servers](rclone-rootless-mounts-and-servers-v0.1.1.md)
- [Rclone documentation](https://rclone.org/docs/)

[Return to navigation](#navigation)

<a id="references"></a>

## References

<a id="ref-check"></a>
Rclone. (n.d.-a). *Rclone check*. https://rclone.org/commands/rclone_check/ [Return to citation](#cite-check)

<a id="ref-copy"></a>
Rclone. (n.d.-b). *Rclone copy*. https://rclone.org/commands/rclone_copy/ [Return to citation](#cite-copy)

[Return to navigation](#navigation)

<a id="license"></a>

## License

Proposed documentation license: [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/).

[Return to navigation](#navigation)
