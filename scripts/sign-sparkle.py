#!/usr/bin/env python3
"""Sign Sparkle's nested code in the order documented by its sandbox guide."""
from pathlib import Path
import subprocess
import sys
framework=Path(sys.argv[1]); identity=sys.argv[2]
base=['codesign','--force','--sign',identity,'--options','runtime']
if identity != '-': base+=['--timestamp']
for relative in ['Versions/B/XPCServices/Installer.xpc','Versions/B/XPCServices/Downloader.xpc','Versions/B/Autoupdate','Versions/B/Updater.app','']:
    command=base.copy()
    if 'Downloader.xpc' in relative: command+=['--preserve-metadata=entitlements']
    subprocess.run(command+[str(framework/relative)],check=True)
subprocess.run(['codesign','--verify','--deep','--strict',str(framework)],check=True)
