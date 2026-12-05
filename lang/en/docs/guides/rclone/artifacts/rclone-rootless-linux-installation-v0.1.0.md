---
dc:
  title: Installing rclone in a Linux user's home directory
  description: A secure, rootless installation, configuration, update and validation guide for rclone on Linux.
  language: en-CA
  date: 2026-12-04
  type: Text
  format: text/markdown
  identifier: rclone-rootless-linux-installation-v0.1.0
  subject: [rclone, Linux, rootless installation, backup, security]
  rights: CC BY 4.0 proposed
sat:
  version: 0.1.0
  status: draft
  reviewed_upstream: 2026-12-04
  validation: documentation-reviewed, execution-not-tested
---

# Installing rclone in a Linux user's home directory

Install and maintain rclone entirely as an ordinary Linux user, without changing system packages, system directories or administrative permissions. This guide uses a standalone executable, a private configuration directory and explicit verification before installation.

<a id="navigation"></a>

## Navigation

~~~mermaid
flowchart TD
    accTitle: Rootless rclone installation and maintenance
    accDescr: Check prerequisites, download and verify a release, install it, configure and test it, then optionally launch the GUI or update and roll back.
    A[Prerequisites] --> B[Download and verify]
    B --> C[Install and configure PATH]
    C --> D[Configure rclone]
    D --> E[Validate locally]
    E --> F[Optional web GUI]
    E --> G[Update and rollback]
    G --> E
    E --> H[Troubleshooting]
    classDef prep fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef verify fill:#fef3c7,stroke:#92400e,color:#451a03
    classDef ready fill:#dcfce7,stroke:#166534,color:#14532d
    class A,C,D prep
    class B,E,H verify
    class F,G ready
    click A href "#prerequisites" "Prerequisites"
    click B href "#download" "Download and verify"
    click C href "#install" "Install"
    click D href "#configuration" "Configuration"
    click E href "#validation" "Validation"
    click F href "#gui" "Web GUI"
    click G href "#updates" "Updates and rollback"
    click H href "#troubleshooting" "Troubleshooting"
~~~

Text navigation, including for renderers that disable Mermaid links: [Architecture](#architecture), [Prerequisites](#prerequisites), [Download and verify](#download), [Install](#install), [Configuration](#configuration), [Validation](#validation), [Web GUI](#gui), [Updates and rollback](#updates), [Troubleshooting](#troubleshooting), [Removal](#removal), [Resources](#resources), [References](#references), [License](#license).

<a id="architecture"></a>

## Architecture

Rclone is distributed as a standalone executable that can be extracted into a user-owned directory. The official Linux ZIP archive is suitable for this approach. No system-wide installation script is necessary. <a id="cite-install"></a> ([Rclone, n.d.-c](#ref-install))

| Purpose | Default location | Suggested permissions |
|---|---|---|
| Executable | `~/.local/bin/rclone` | `0700` |
| Configuration directory | `~/.config/rclone/` | `0700` |
| Configuration file | `~/.config/rclone/rclone.conf` | `0600` |
| Cache | `~/.cache/rclone/` | Private where practical |
| Rollback copies | `~/.local/share/rclone/rollback/` | `0700` directory |
| Optional operational logs | `~/.local/state/rclone/` | `0700` directory |

These are default or recommended locations, not a requirement to create every directory. XDG environment variables and existing configuration files can change the actual locations. The state and rollback directories are conventions introduced by this guide, not automatic rclone defaults.

~~~mermaid
flowchart LR
    accTitle: User-owned rclone components
    accDescr: The executable reads configuration, communicates with local or remote storage, and can serve a loopback-only GUI. Rollback copies support maintenance.
    A[User shell] --> B[User-owned rclone binary]
    C[Private configuration] <--> B
    B <--> D[Authorized storage]
    B --> E[Optional local GUI and API]
    F[Rollback binary] -. restoration .-> B
    classDef local fill:#dbeafe,stroke:#1e40af,color:#172554
    classDef sensitive fill:#fef3c7,stroke:#92400e,color:#451a03
    class A,B,E,F local
    class C,D sensitive
~~~

[Return to navigation](#navigation)

<a id="prerequisites"></a>

## Prerequisites

Use a normal Linux account with a writable home directory and HTTPS access to the official release server. The examples use Bash and common Linux utilities. Check availability before proceeding:

~~~bash
id -u
uname -m
uname -r
command -v curl unzip sha256sum gpg install mktemp awk
~~~

An effective UID of `0` indicates root; use your ordinary account instead. If required utilities are missing, obtain them through an approved user-space mechanism or ask the system administrator. No administrative commands are included here. A home directory mounted with `noexec` may prevent running the executable.

| Output of `uname -m` | Release architecture |
|---|---|
| `x86_64` | `amd64` |
| `aarch64` | `arm64` |
| `i386`, `i686` | `386` |
| Other | Consult the official downloads page |

The official downloads page listed v1.76.0 when this guide was prepared. Use a pinned version for reproducibility and review the supported platforms before choosing another release. <a id="cite-downloads"></a> ([Rclone, n.d.-b](#ref-downloads))

[Return to navigation](#navigation)

<a id="download"></a>

## Download and verify

The following block downloads a pinned release into a private temporary directory, verifies the publisher's signed SHA-256 manifest, checks the selected ZIP and extracts it. It deliberately stops on errors. Run it in Bash as one block. It installs only after verification and refuses to overwrite an existing executable; use the update procedure for existing installations.

Before running the block, independently compare the signing fingerprint with the official [release signing documentation](https://rclone.org/release_signing/), its GitHub source and the DNS TXT record for `key.rclone.org` if available. If the publisher rotates its signing key, review the change rather than bypassing verification. <a id="cite-signing"></a> ([Rclone, n.d.-d](#ref-signing))

~~~bash
(
  set -euo pipefail
  umask 077
  [ "$(id -u)" -ne 0 ] || { echo 'Run as an ordinary user.' >&2; exit 1; }
  version=v1.76.0
  case "$(uname -m)" in
    x86_64) arch=amd64 ;;
    aarch64) arch=arm64 ;;
    i386|i686) arch=386 ;;
    *) echo 'Select a supported architecture manually.' >&2; exit 1 ;;
  esac
  archive="rclone-${version}-linux-${arch}.zip"
  base="https://downloads.rclone.org/${version}"
  fingerprint=FBF737ECE9F8AB18604BD2AC93935E02FF3B54FA
  target="$HOME/.local/bin/rclone"
  if [ -e "$target" ] || [ -L "$target" ]; then
    echo 'Existing installation: use the update procedure.' >&2
    exit 1
  fi
  work=$(mktemp -d)
  trap 'rm -rf -- "$work"' EXIT
  cd "$work"
  curl --fail --show-error --silent --location --proto '=https' --proto-redir '=https' -O "$base/$archive"
  curl --fail --show-error --silent --location --proto '=https' --proto-redir '=https' -O "$base/SHA256SUMS"
  mkdir -m 700 gnupg
  gpg --homedir "$work/gnupg" --batch --keyserver hkps://keyserver.ubuntu.com --recv-keys "$fingerprint"
  gpg --homedir "$work/gnupg" --batch --status-fd 1 --output SHA256SUMS.verified --decrypt SHA256SUMS > signature.status
  awk -v key="$fingerprint" '$2 == "VALIDSIG" && ($3 == key || $NF == key) { valid=1 } END { exit !valid }' signature.status
  awk -v file="$archive" '$2 == file || $2 == "*" file { print; count++ } END { exit count != 1 }' SHA256SUMS.verified > selected.sha256
  sha256sum --check selected.sha256
  unzip -q "$archive"
  candidate="$work/rclone-${version}-linux-${arch}/rclone"
  "$candidate" version
  mkdir -p "$HOME/.local/bin"
  install -m 700 "$candidate" "$target"
  "$target" version
)
~~~

A successful checksum confirms that the archive matches the authenticated manifest. A checksum downloaded from the same server without signature verification is useful for corruption detection, but provides weaker protection against release tampering. A GPG warning about unknown owner trust is not itself a failed signature; the explicitly verified fingerprint is the trust anchor. Stop on a failed verification.

[Return to navigation](#navigation)

<a id="install"></a>

## Install and configure PATH

The preceding block installs the binary at `~/.local/bin/rclone`. For a manually downloaded and independently verified archive, the equivalent installation operation, run from its extracted directory, is:

~~~bash
mkdir -p "$HOME/.local/bin"
install -m 700 ./rclone "$HOME/.local/bin/rclone"
~~~

Do not run this manual command over an existing installation without retaining a rollback copy. Check how the shell resolves the executable:

~~~bash
export PATH="$HOME/.local/bin:$PATH"
hash -r
command -v rclone
type -a rclone
rclone version
~~~

If necessary, add the following line once to `~/.bashrc` for interactive Bash or `~/.zshrc` for interactive Zsh. For login shells, ensure the appropriate login profile loads the setting as well. Avoid duplicate PATH entries. On systems that already configure `~/.local/bin` through a login profile, a new login may be sufficient.

~~~bash
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
~~~

For scripts, cron and user services, prefer the explicit executable path, because their PATH may differ from an interactive shell. If another rclone installation exists, use `type -a rclone` to identify it and avoid accidentally updating the system copy.

[Return to navigation](#navigation)

<a id="configuration"></a>

## Configuration

Rclone usually stores configuration in `~/.config/rclone/rclone.conf`, but an existing file beside the executable, XDG settings or a legacy configuration can change the result. Inspect the effective location before creating or migrating configuration. <a id="cite-docs"></a> ([Rclone, n.d.-h](#ref-docs))

~~~bash
rclone config file
rclone config paths
~~~

For a new installation with the conventional XDG-compatible location, explicitly select the file and restrict permissions:

~~~bash
(
  set -e
  umask 077
  config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/rclone"
  mkdir -p "$config_dir"
  chmod 700 "$config_dir"
  rclone --config "$config_dir/rclone.conf" config touch
  chmod 600 "$config_dir/rclone.conf"
  rclone --config "$config_dir/rclone.conf" config
)
~~~

Do not silently replace an existing configuration in another location. Migrate it separately if needed. If XDG_CONFIG_HOME points outside the home directory, choose a private location inside the home instead to maintain a fully home-contained installation.

To consistently select a specific file, use either `--config` on each invocation or set the following variable in the shell or relevant user service:

~~~bash
export RCLONE_CONFIG="$HOME/.config/rclone/rclone.conf"
rclone config file
rclone listremotes
~~~

Adjust this example if you selected another location. `rclone config` supports interactive creation of storage connections. Local file operations do not require a configured remote. Configuration may contain authentication tokens and obscured passwords; obscuring is not encryption. Consider configuration encryption, restrict file permissions, and never commit configuration files or credential-bearing logs to a public repository. Token refresh may require the configuration to remain writable.

[Return to navigation](#navigation)

<a id="validation"></a>

## Validate the installation

Check the executable, configuration and a small isolated local transfer before touching real backup data.

~~~bash
rclone version
rclone config file
rclone listremotes
stat -c '%a %U %n' "$HOME/.local/bin/rclone"
~~~

~~~bash
(
  set -euo pipefail
  umask 077
  lab=$(mktemp -d)
  trap 'rm -rf -- "$lab"' EXIT
  mkdir "$lab/source" "$lab/destination"
  printf 'rclone validation\n' > "$lab/source/example.txt"
  rclone --config /dev/null copy "$lab/source" "$lab/destination" --dry-run
  rclone --config /dev/null copy "$lab/source" "$lab/destination"
  rclone --config /dev/null check "$lab/source" "$lab/destination"
  cmp "$lab/source/example.txt" "$lab/destination/example.txt"
  echo 'Local transfer validation passed.'
)
~~~

This test does not access cloud storage or modify existing backups. For a configured remote, replace `myremote` with its actual name and perform a read-only listing using `rclone lsd myremote:`. A successful local test is not proof that a full home-directory backup preserves all metadata, links or special files. Design and test those policies separately.

[Return to navigation](#navigation)

<a id="gui"></a>

## Optional embedded web GUI

The current GUI is served from the rclone binary itself. Start it as an ordinary user:

~~~bash
rclone gui
~~~

The terminal displays a local browser URL and must remain running. Stop the process with Ctrl+C when finished. The GUI and remote-control API normally use separate loopback ports. The URL may contain login credentials, so treat it as sensitive. <a id="cite-gui"></a> ([Rclone, n.d.-e](#ref-gui))

For a fixed pair of local ports or a headless machine:

~~~bash
rclone gui --addr 127.0.0.1:5580 --api-addr 127.0.0.1:5581 --no-open-browser
~~~

Open the exact login URL reported by the process. Do not disable authentication or bind either endpoint to `0.0.0.0`. On a remote Linux host, an already-authorized SSH connection can forward both ports from the local workstation:

~~~bash
ssh -N -L 5580:127.0.0.1:5580 -L 5581:127.0.0.1:5581 user@server
~~~

Run the GUI on the server in a separate terminal. Open the reported URL on the workstation while the tunnel is active. No firewall change or public port is needed. This assumes SSH access and forwarding are already permitted.

A separate trusted GUI release can be served without replacing the executable:

~~~bash
rclone gui "$HOME/.local/share/rclone/dist.zip"
~~~

Only use a verified compatible GUI build, since browser code may access the remote-control API. The command supports explicit GUI and API addresses, browser launch control and authentication options. <a id="cite-guicmd"></a> ([Rclone, n.d.-f](#ref-guicmd))

### Legacy GUI compatibility

The embedded GUI appeared in the v1.74 series. The v1.76.0 changelog records its graduation from beta and deprecation of the old `--rc-web-gui` flag. Prefer `rclone gui` over older `rclone rcd --rc-web-gui --rc-web-gui-update` examples. Updating the binary also updates the bundled GUI. A separately supplied GUI archive must be maintained separately. <a id="cite-changelog"></a> ([Rclone, n.d.-a](#ref-changelog))

[Return to navigation](#navigation)

<a id="updates"></a>

## Updates and rollback

Check available updates before applying them, review the changelog and stop active transfers and the GUI. The self-update command can check releases, select a version or save an updated executable at a separate location. <a id="cite-selfupdate"></a> ([Rclone, n.d.-g](#ref-selfupdate))

~~~bash
"$HOME/.local/bin/rclone" selfupdate --check
~~~

For a regular user-managed installation, retain the old executable before replacing it. This procedure stages the update in the same directory so promotion can be atomic. If your security policy requires publisher signature verification for every update, use the signed-manifest procedure above with the new version, staging the verified candidate instead of using selfupdate. The selfupdate mechanism checks the release SHA-256 sums; do not assume it implements the same independently pinned signature trust policy as the manual procedure.

~~~bash
(
  set -euo pipefail
  umask 077
  bin="$HOME/.local/bin/rclone"
  rollback="$HOME/.local/share/rclone/rollback"
  mkdir -p "$rollback"
  chmod 700 "$rollback"
  [ -f "$bin" ] && [ ! -L "$bin" ]
  saved=$(mktemp "$rollback/rclone.XXXXXXXX")
  install -m 700 "$bin" "$saved"
  stage=$(mktemp -d "$HOME/.local/bin/.rclone-update.XXXXXXXX")
  trap 'rm -rf -- "$stage"' EXIT
  "$bin" selfupdate --stable --output "$stage/rclone"
  chmod 700 "$stage/rclone"
  "$stage/rclone" version
  "$stage/rclone" help >/dev/null
  mv -fT "$stage/rclone" "$bin"
  "$bin" version
  printf 'Rollback binary: %s\n' "$saved"
)
~~~

Repeat the local validation test after updating, then restart the GUI if needed. Before major changes, back up the effective configuration to a private directory separately. Configuration changes and remote data changes are not undone by replacing the executable.

To roll back, stop rclone processes and substitute the exact saved path printed by the update procedure:

~~~bash
(
  set -euo pipefail
  saved="$HOME/.local/share/rclone/rollback/REPLACE_WITH_SAVED_FILENAME"
  target="$HOME/.local/bin/rclone"
  stage=$(mktemp -d "$HOME/.local/bin/.rclone-rollback.XXXXXXXX")
  trap 'rm -rf -- "$stage"' EXIT
  install -m 700 "$saved" "$stage/rclone"
  "$stage/rclone" version
  mv -fT "$stage/rclone" "$target"
  "$target" version
)
~~~

Rollback may reintroduce known vulnerabilities. Use it only as a temporary recovery measure and resolve the compatibility issue before returning to a supported release. If a backup application maintains its own pinned executable, updating `~/.local/bin/rclone` does not automatically update that separate copy.

[Return to navigation](#navigation)

<a id="troubleshooting"></a>

## Troubleshooting

| Symptom | Action |
|---|---|
| `command not found` | Check PATH and try `~/.local/bin/rclone version`. |
| Unexpected version | Inspect `type -a rclone`; use the absolute path. |
| Permission denied executing binary | Check owner, mode and whether the home filesystem is mounted `noexec`. |
| Exec format error | Download the correct CPU architecture. |
| Signature or checksum failure | Stop; recheck the release, signing key and download integrity. |
| Configuration not found | Inspect `rclone config file` and `RCLONE_CONFIG`. |
| GUI command not recognized | Check the executable version and upgrade if appropriate. |
| GUI fails to open | Inspect the printed URL, browser availability and port conflicts. |
| Mount operation fails | Check whether FUSE and the necessary user permissions are provided by the host; installation alone cannot grant them. |
| Backup reports permission errors | Inspect source readability and destination writability; rootless operation cannot override filesystem permissions. |

[Return to navigation](#navigation)

<a id="removal"></a>

## Removal

Stop running rclone processes and remove only the user-installed executable if desired:

~~~bash
rm -i -- "$HOME/.local/bin/rclone"
~~~

Preserve configuration, rollback copies and backup data unless you explicitly decide to remove them. Do not delete `~/.local/bin` or the entire XDG configuration directory. Remove any dedicated PATH or environment entries only if no other tools depend on them.

[Return to navigation](#navigation)

<a id="resources"></a>

## Resources

- [Official rclone website](https://rclone.org/)
- [Official source code and releases](https://github.com/rclone/rclone)
- [Official web GUI source and releases](https://github.com/rclone/rclone-web)
- [Local filesystem backend](https://rclone.org/local/)
- [Community discussion of rootless installation](https://askubuntu.com/questions/1357549/how-to-install-rclone-in-ubuntu-without-root)

[Return to navigation](#navigation)

<a id="references"></a>

## References

<a id="ref-changelog"></a>
Rclone. (n.d.-a). *Version history and changelog*. Retrieved December 4, 2026, from https://rclone.org/changelog/ [Return to citation](#cite-changelog)

<a id="ref-downloads"></a>
Rclone. (n.d.-b). *Downloads*. Retrieved December 4, 2026, from https://rclone.org/downloads/ [Return to citation](#cite-downloads)

<a id="ref-install"></a>
Rclone. (n.d.-c). *Install*. Retrieved December 4, 2026, from https://rclone.org/install/ [Return to citation](#cite-install)

<a id="ref-signing"></a>
Rclone. (n.d.-d). *Release signing*. Retrieved December 4, 2026, from https://rclone.org/release_signing/ [Return to citation](#cite-signing)

<a id="ref-gui"></a>
Rclone. (n.d.-e). *Rclone GUI*. Retrieved December 4, 2026, from https://rclone.org/gui/ [Return to citation](#cite-gui)

<a id="ref-guicmd"></a>
Rclone. (n.d.-f). *Rclone gui command*. Retrieved December 4, 2026, from https://rclone.org/commands/rclone_gui/ [Return to citation](#cite-guicmd)

<a id="ref-selfupdate"></a>
Rclone. (n.d.-g). *Rclone selfupdate command*. Retrieved December 4, 2026, from https://rclone.org/commands/rclone_selfupdate/ [Return to citation](#cite-selfupdate)

<a id="ref-docs"></a>
Rclone. (n.d.-h). *Usage documentation*. Retrieved December 4, 2026, from https://rclone.org/docs/ [Return to citation](#cite-docs)

[Return to navigation](#navigation)

<a id="license"></a>

## License

Proposed document license: [Creative Commons Attribution 4.0 International (CC BY 4.0)](https://creativecommons.org/licenses/by/4.0/), subject to confirmation by the document publisher. Rclone itself is separately licensed; see the [upstream license](https://rclone.org/licence/).

[Return to navigation](#navigation)
