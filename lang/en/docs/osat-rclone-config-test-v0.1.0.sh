#!/usr/bin/env bash
set -euo pipefail
umask 077
RCLONE=${RCLONE:-/home/initial/.local/bin/rclone}
[[ $(id -u) != 0 ]] || { echo 'Run as an ordinary user, not root.'; exit 2; }
[[ -x "$RCLONE" ]] || { echo "Missing executable: $RCLONE"; exit 2; }
LAB=$(mktemp -d /tmp/osat-rclone-test.XXXXXXXX)
exec > >(tee "$LAB/results.log") 2>&1
printf 'Lab and results: %s\n' "$LAB"
CFG="$LAB/rclone.conf"
mkdir -p "$LAB/source/readonly" "$LAB/source/empty"
printf 'Original content\n' > "$LAB/source/readonly/test.txt"
printf 'Synthetic private data\n' > "$LAB/source/private-key"
printf '#!/bin/sh\nexit 0\n' > "$LAB/source/executable"
chmod 600 "$LAB/source/private-key"
chmod 755 "$LAB/source/executable"
ln -s readonly/test.txt "$LAB/source/link"
chmod 555 "$LAB/source/readonly"
cat > "$CFG" <<EOF
[osat-local]
type = local
one_file_system = true
links = true
copy_links = false
skip_specials = false
no_check_updated = false
skip_links = false
no_set_modtime = false
metadata_restore_special_bits = false
fatal_if_no_space = true
time_type = mtime

[osat-test]
type = alias
remote = osat-local:$LAB/source
EOF
rc() { "$RCLONE" --config "$CFG" "$@"; }
run() { local label=$1 status=0; shift; printf '\n=== %s ===\n' "$label"; "$@" || status=$?; printf 'EXIT [%s]: %s\n' "$label" "$status"; return "$status"; }
inspect() { local d=$1; if [[ -d "$d" ]]; then find "$d" -printf '%m %y %P\n'; fi; }
rc version
rc help backend local > "$LAB/local-help.txt"
rc listremotes
run 'Named source listing' rc lsf osat-test: -R || true
for variant in native native-no-dir-modtime control; do
  options=()
  case "$variant" in native) options+=(--metadata);; native-no-dir-modtime) options+=(--metadata --no-update-dir-modtime);; esac
  run "$variant copy" rc copy osat-test: "osat-local:$LAB/$variant" --links --create-empty-src-dirs --retries 1 -v "${options[@]}" || true
  inspect "$LAB/$variant"
  run "$variant check" rc check osat-test: "osat-local:$LAB/$variant" --links --one-way || true
done
cat > "$LAB/metadata-mapper.py" <<'PY'
#!/usr/bin/env python3
import json
import stat
import sys
request = json.load(sys.stdin)
metadata = request.get('Metadata')
if metadata is None:
    metadata = {}
if not isinstance(metadata, dict):
    raise ValueError('Metadata must be an object')
if 'mode' in metadata:
    mode = int(metadata['mode'], 8)
    if stat.S_ISDIR(mode):
        metadata['mode'] = format(mode | stat.S_IWUSR, '07o')
json.dump({'Metadata': metadata}, sys.stdout)
PY
chmod 700 "$LAB/metadata-mapper.py"
for request in '{}' '{"Metadata":null}' '{"Metadata":{}}' '{"Metadata":{"mode":"040555"}}' '{"Metadata":{"mode":"0100600","uid":"1000"}}'; do
 printf '%s => ' "$request"; printf '%s\n' "$request" | "$LAB/metadata-mapper.py"; printf '\n'
done
opts=(--metadata --metadata-mapper "$LAB/metadata-mapper.py" --links --create-empty-src-dirs --retries 1 -vv --dump mapper)
if run 'Mapped initial copy' rc copy osat-test: "osat-local:$LAB/mapped" "${opts[@]}"; then
 run 'Mapped initial check' rc check osat-test: "osat-local:$LAB/mapped" --links --one-way || true
 chmod u+w "$LAB/source/readonly"
 printf 'Modified content for version two\n' > "$LAB/source/readonly/test.txt"
 printf 'New content\n' > "$LAB/source/readonly/new.txt"
 chmod 600 "$LAB/source/readonly/new.txt"
 chmod 555 "$LAB/source/readonly"
 run 'Mapped incremental copy' rc copy osat-test: "osat-local:$LAB/mapped" --backup-dir "osat-local:$LAB/history" "${opts[@]}" || true
 run 'Mapped incremental check' rc check osat-test: "osat-local:$LAB/mapped" --links --one-way || true
 inspect "$LAB/mapped"
 inspect "$LAB/history"
 run 'Directory mode' test "$(stat -c %a "$LAB/mapped/readonly")" = 755 || true
 run 'Private file mode' test "$(stat -c %a "$LAB/mapped/private-key")" = 600 || true
 run 'Executable mode' test "$(stat -c %a "$LAB/mapped/executable")" = 755 || true
 run 'New private file mode' test "$(stat -c %a "$LAB/mapped/readonly/new.txt")" = 600 || true
 run 'Directory timestamp' test "$(stat -c %y "$LAB/source/readonly")" = "$(stat -c %y "$LAB/mapped/readonly")" || true
 run 'Empty directory' test -d "$LAB/mapped/empty" || true
 run 'Symbolic link' test -L "$LAB/mapped/link" || true
 run 'Link target' test "$(readlink "$LAB/mapped/link" || true)" = readonly/test.txt || true
 run 'Archived content' cmp "$LAB/history/readonly/test.txt" <(printf 'Original content\n') || true
 run 'Current content' cmp "$LAB/mapped/readonly/test.txt" "$LAB/source/readonly/test.txt" || true
fi
printf '\nReview individual EXIT results; this diagnostic runner continues after failures.\nResults: %s/results.log\n' "$LAB"
