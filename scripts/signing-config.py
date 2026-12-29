#!/usr/bin/env python3
"""Read non-secret local signing settings, without executing shell input."""
import json, pathlib, sys
path = pathlib.Path(__file__).resolve().parents[1] / ".signing.local.json"
config = json.loads(path.read_text()) if path.exists() else {}
value = config.get(sys.argv[1], "")
if not isinstance(value, str) or "\n" in value or "\r" in value:
    sys.exit("Invalid local signing configuration")
print(value)
