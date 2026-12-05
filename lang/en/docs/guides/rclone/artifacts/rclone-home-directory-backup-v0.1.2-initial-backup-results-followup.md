The diagnostic results in your attached document give us a much clearer picture. **The principal problem appears to be the preservation of read-only directory permissions in the Go module cache.** The secondary problem is backing up files while desktop applications are actively modifying them.

We should be able to repair the existing backup without retransferring all 250 GiB, without using `sudo`, and without excluding the Go module cache.

## **Diagnostic findings**

| Error category                | Log occurrences |
| ----------------------------- | --------------- |
| Permission denied             | 160,811         |
| No such file or directory     | 16              |
| Total categorized occurrences | 160,827         |

The number of log occurrences exceeds the final Rclone error counter because errors can be logged repeatedly during retries.

The most important evidence is:

```
Failed to copy: openat ... .partial: permission denied
```

And:

```
Failed to copy: mkdirat ... : permission denied
```

These indicate failures when creating destination files and directories, rather than simply reading source files.

The affected paths include:

- `go/pkg/mod/dario.cat/`
- `go/pkg/mod/golang.org/toolchain@.../`
- `go/pkg/mod/github.com/docker/`

The Go module cache normally contains read-only directories. Preserving these permissions during the backup may prevent Rclone from subsequently populating those directories.

Your report also confirms that no independent verification log was created. The backup remains incomplete and unverified.

## **Confirm the directory permission problem**

Run the following commands to compare permissions on the source and destination.

```bash
SOURCE=/home/initial
DEST=/media/initial/LENNY/home-backups/initial/current
stat -c '%A %a %U:%G %n' \
  "$SOURCE/go/pkg/mod/dario.cat/mergo@v1.0.2" \
  "$DEST/go/pkg/mod/dario.cat/mergo@v1.0.2"
```

Output:

```bash
dr-xr-xr-x 555 initial:initial /home/initial/go/pkg/mod/dario.cat/mergo@v1.0.2
dr-xr-xr-x 555 initial:initial /media/initial/LENNY/home-backups/initial/current/go/pkg/mod/dario.cat/mergo@v1.0.2

```

I suspect we will see something resembling:

```
dr-xr-xr-x 555 initial:initial
```

The official Go documentation confirms that module cache directories are normally created with read-only permissions. 

The Go Programming Language

### Determine whether other directories are affected

```bash
find "$DEST" -xdev -type d ! -perm -u=w -print |
  cut -d/ -f10-12 |
  sort |
  uniq -c |
  sort -nr |
  head -30
```

Output:

```bash
     14 mod/golang.org/x
      7 mod/github.com/moby
      7 mod/github.com/docker
      6 mod/github.com/google
      6 mod/github.com/containerd
      5 mod/github.com/sigstore
      5 mod/github.com/opencontainers
      4 mod/go.opentelemetry.io/otel
      4 mod/google.golang.org/genproto
      4 mod/github.com/zitadel
      4 mod/github.com/pkg
      4 mod/github.com/mattn
      4 mod/github.com/gorilla
      4 mod/github.com/antchfx
      3 mod/github.com/vbauerster
      3 mod/github.com/vbatts
      3 mod/github.com/modern-go
      3 mod/github.com/lxc
      3 mod/github.com/klauspost
      3 mod/github.com/go-logr
      3 mod/github.com/flosch
      3 mod/github.com/containers
      2 mod/go.yaml.in/yaml
      2 mod/go.podman.io/image
      2 mod/github.com/ulikunitz
      2 mod/github.com/sylabs
      2 mod/github.com/spf13
      2 mod/github.com/smallstep
      2 mod/github.com/secure-systems-lab
      2 mod/github.com/golang

```

### Determine the distribution of permission errors

```bash
grep 'ERROR.*permission denied' "$LOG" |
  sed -E 's/^.*ERROR[[:space:]]*:[[:space:]]*//' |
  cut -d/ -f1-3 |
  sort |
  uniq -c |
  sort -nr |
  head -30
```

Output:

```bash
 160758 go/pkg/mod
     51 .local/share/osat
      1 Attempt 3/3 failed with 61707 errors and: mkdirat go/pkg
      1 Attempt 2/3 failed with 61707 errors and: mkdirat go/pkg
```

This will help establish whether the Go module cache accounts for nearly all permission errors or whether other directories require attention.

## Proposed corrective measures

I recommend addressing the underlying permissions issue rather than excluding files from our backup.

| Approach                                | Recommendation          |
| --------------------------------------- | ----------------------- |
| Run Rclone as root                      | No                      |
| Change source directory permissions     | No                      |
| Delete the existing backup              | No                      |
| Exclude the Go module cache             | Not by default          |
| Remove metadata preservation globally   | Not yet                 |
| Repair affected destination permissions | Yes, after confirmation |
| Retry the incremental backup            | Yes                     |
| Close active desktop applications       | Yes                     |
| Suppress errors                         | No                      |

The challenge is that simply making the destination directories writable may not permanently solve the problem if Rclone reapplies their original read-only permissions during subsequent runs.

We should test that behaviour on a small directory before changing our production backup script.

## **Changes to the diagnostic document**

I also see your editorial instructions concerning the document format. For the next revision, we should include:

- Dublin Core and SAT YAML metadata.
- APA 7 citations with reciprocal reference links.
- A colour-coded, navigable Mermaid diagnostic flowchart.
- Standard Markdown tables without icons.
- Original test results and diagnostic commands.
- Confirmed findings separated from hypotheses.
- Corrective measures and subsequent validation results.

## **Updated validation roadmap**

| Milestone                          | Status                |
| ---------------------------------- | --------------------- |
| External disk validation           | Passed                |
| Script syntax validation           | Passed                |
| Flag compatibility                 | Passed                |
| Initial data transfer              | Completed with errors |
| Error categorization               | Passed                |
| Probable root cause identification | Passed                |
| Root cause confirmation            | Current stage         |
| Corrective measures                | Pending               |
| Incremental retry                  | Pending               |
| Integrity verification             | Pending               |
| Restoration testing                | Pending               |
| Historical version testing         | Pending               |
| Release 0.2.0                      | Pending               |

## **References**

The relevant sources for our next documentation revision are:

Go. (n.d.). *Go modules reference*. [https://go.dev/ref/mod](https://go.dev/ref/mod?utm_source=chatgpt.com)

Rclone. (n.d.-a). *Local filesystem*. [https://rclone.org/local/](https://rclone.org/local/?utm_source=chatgpt.com)

Rclone. (n.d.-b). *Rclone copy*. [https://rclone.org/commands/rclone_copy/](https://rclone.org/commands/rclone_copy/?utm_source=chatgpt.com)

Rclone Forum. (2024, April 27). *Local-to-local with --links --metadata and no retries gives errors*. [https://forum.rclone.org/t/local-to-local-with-links-metadata-and-no-retries-gives-errors/45753](https://forum.rclone.org/t/local-to-local-with-links-metadata-and-no-retries-gives-errors/45753?utm_source=chatgpt.com)

The forum report is relevant background, but it does not establish that your installed version has the same defect.

**For now, I would leave the backup untouched and run the three diagnostic commands above.** We are close to identifying a reproducible permissions problem that we can address systematically in version 0.1.3.
