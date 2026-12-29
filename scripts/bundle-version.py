#!/usr/bin/env python3
"""Apply validated release metadata to both bundles before signing."""
import os, plistlib, re, sys
version = os.environ.get("KCLIP_VERSION", "0.1.0")
build = os.environ.get("KCLIP_BUILD", "1")
if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version) or not re.fullmatch(r"[1-9][0-9]*", build):
    sys.exit("Expected KCLIP_VERSION=x.y.z and positive integer KCLIP_BUILD")
for bundle in sys.argv[1:]:
    path = bundle + "/Contents/Info.plist"
    with open(path, "rb") as f: data = plistlib.load(f)
    data.update(CFBundleShortVersionString=version, CFBundleVersion=build)
    with open(path, "wb") as f: plistlib.dump(data, f)
