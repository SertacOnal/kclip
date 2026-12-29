#!/usr/bin/env python3
"""Reject ad-hoc, wrong-team and non-Developer-ID release bundles."""
import pathlib, re, subprocess, sys, plistlib
app, team = pathlib.Path(sys.argv[1]), sys.argv[2]
if not re.fullmatch(r"[A-Z0-9]{10}", team): sys.exit("Invalid Apple Team ID")
requirement = 'anchor apple generic and certificate leaf[subject.OU] = "' + team + '" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists'
bundles=[app, app / "Contents/XPCServices/kclip-paste.xpc"]
if plistlib.loads((app / "Contents/Info.plist").read_bytes()).get("SUPublicEDKey"):
    framework=app / "Contents/Frameworks/Sparkle.framework"
    bundles += [framework, framework / "Versions/B/Autoupdate", framework / "Versions/B/Updater.app", framework / "Versions/B/XPCServices/Installer.xpc", framework / "Versions/B/XPCServices/Downloader.xpc"]
for bundle in bundles:
    subprocess.run(["codesign", "--verify", "--strict", "-R", "=" + requirement, str(bundle)], check=True)
    info = subprocess.run(["codesign", "-dvv", str(bundle)], capture_output=True, text=True, check=True).stderr
    if "runtime" not in info or "Timestamp=" not in info:
        sys.exit("Release requires hardened runtime and secure timestamp: " + str(bundle))
subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], check=True)
