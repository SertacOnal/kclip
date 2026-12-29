#!/usr/bin/env python3
"""Build/notarize/package locally. Never uploads a GitHub release or signing key."""
import hashlib, json, os, pathlib, platform, re, subprocess, sys
root = pathlib.Path(__file__).resolve().parents[1]
os.chdir(root)
config_path = root / ".signing.local.json"
config = json.loads(config_path.read_text()) if config_path.exists() else {}
for env_name, key in [("KCLIP_SIGN_IDENTITY", "identity"), ("KCLIP_TEAM_ID", "team_id"), ("KCLIP_NOTARY_PROFILE", "notary_profile")]:
    if key in config and env_name not in os.environ: os.environ[env_name] = config[key]
def run(*args, **kw): return subprocess.run(args, check=True, **kw)
for name in ["KCLIP_SIGN_IDENTITY", "KCLIP_TEAM_ID", "KCLIP_VERSION", "KCLIP_BUILD", "KCLIP_NOTARY_PROFILE"]:
    if not os.environ.get(name): sys.exit("Missing " + name)
version = os.environ["KCLIP_VERSION"]
if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version): sys.exit("Version must be x.y.z")
if not re.fullmatch(r"[1-9][0-9]*", os.environ["KCLIP_BUILD"]): sys.exit("Build must be a positive integer")
output = root / "dist/releases" / version
archive = output / ("kclip-" + version + "-arm64.zip")
if archive.exists(): sys.exit("Release archive already exists; choose a new version")
if platform.machine() != "arm64": sys.exit("Initial release pipeline supports Apple Silicon only")
# Fail before compiling/submitting if the selected identity is unsuitable.
if not (os.environ["KCLIP_SIGN_IDENTITY"].startswith("Developer ID Application: ") or re.fullmatch(r"[A-Fa-f0-9]{40}", os.environ["KCLIP_SIGN_IDENTITY"])):
    sys.exit("Public release requires Developer ID Application")
if not re.fullmatch(r"[A-Z0-9]{10}", os.environ["KCLIP_TEAM_ID"]): sys.exit("Invalid Apple Team ID")
run("./scripts/build.sh", env=dict(os.environ, KCLIP_RELEASE="1"))
app = root / "dist/kclip.app"
staging = root / "work/notarization"
staging.mkdir(parents=True, exist_ok=True)
submission = staging / "kclip-submit.zip"
submission.unlink(missing_ok=True)
run("ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", str(app), str(submission))
result = run("xcrun", "notarytool", "submit", str(submission), "--keychain-profile", os.environ["KCLIP_NOTARY_PROFILE"], "--wait", "--output-format", "json", capture_output=True, text=True)
receipt = json.loads(result.stdout)
(staging / "receipt.json").write_text(json.dumps(receipt, indent=2))
if receipt.get("status") != "Accepted": sys.exit("Notarization not accepted; see work/notarization/receipt.json")
run("xcrun", "stapler", "staple", str(app))
run("xcrun", "stapler", "validate", str(app))
run("spctl", "--assess", "--type", "execute", "--verbose=2", str(app))
run("python3", "scripts/check-release-signature.py", str(app), os.environ["KCLIP_TEAM_ID"])
output = root / "dist/releases" / version
output.mkdir(parents=True, exist_ok=True)
archive = output / ("kclip-" + version + "-arm64.zip")
if archive.exists(): sys.exit("Release archive already exists; do not overwrite a published version")
run("ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", str(app), str(archive))
digest = hashlib.sha256(archive.read_bytes()).hexdigest()
(output / "SHA256SUMS").write_text(digest + "  " + archive.name + "\n")
cask = f'''cask "kclip" do
  version "{version}"
  sha256 "{digest}"

  url "https://github.com/SertacOnal/kclip/releases/download/v#{{version}}/kclip-#{{version}}-arm64.zip"
  name "kclip"
  desc "Local encrypted clipboard history"
  homepage "https://github.com/SertacOnal/kclip"

  depends_on arch: :arm64
  depends_on macos: ">= :ventura"
  app "kclip.app"

  uninstall quit: "local.kclip"
end
'''
(output / "kclip.rb").write_text(cask)
print("Verified release artifacts prepared in", output)
print("No GitHub release or Homebrew tap was published.")
