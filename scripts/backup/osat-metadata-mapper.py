#!/usr/bin/env python3

import json
import stat
import sys

request = json.load(sys.stdin)

metadata = request.get("Metadata")

if metadata is None:
    metadata = {}

if not isinstance(metadata, dict):
    raise ValueError("Metadata must be a JSON object")

if "mode" in metadata:
    mode = int(metadata["mode"], 8)

    if stat.S_ISDIR(mode):
        mode |= stat.S_IWUSR
        metadata["mode"] = format(mode, "07o")

json.dump({"Metadata": metadata}, sys.stdout)
