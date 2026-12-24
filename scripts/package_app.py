#!/usr/bin/env python3
"""Package SwiftPM app + verified pinned Sparkle framework. Never publishes or installs."""
import base64, os, pathlib, plistlib, re, subprocess, sys, tempfile
from urllib.parse import urlparse

root = pathlib.Path(sys.argv[1]).resolve()
lab = os.environ.get("TOKEN_MASTER_UPDATE_LAB") == "1"
version = os.environ.get("TOKEN_MASTER_VERSION", (root/"VERSION").read_text().strip())
build = os.environ.get("TOKEN_MASTER_BUILD", (root/"BUILD_NUMBER").read_text().strip())
if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version) or not re.fullmatch(r"[1-9][0-9]*", build):
    sys.exit("Version must be X.Y.Z with an increasing positive integer build number")
name = "Token Master Lab" if lab else "Token Master"
bundle_id = "local.antigravity.notch-ai-quota.updatelab" if lab else "local.antigravity.notch-ai-quota"
feed = os.environ.get("TOKEN_MASTER_FEED", "https://raw.githubusercontent.com/SkyyyyLiu/token-master/main/updates/appcast.xml")
u = urlparse(feed)
official = "https://raw.githubusercontent.com/SkyyyyLiu/token-master/main/updates/appcast.xml"
if (not lab and feed != official) or (lab and not (u.scheme == "http" and u.hostname == "127.0.0.1" and u.port)):
    sys.exit("Production is bound to the official HTTPS feed; only isolated Lab may use loopback HTTP")
production_key = (root/"updates/public-key.txt").resolve()
keyfile = pathlib.Path(os.environ.get("TOKEN_MASTER_PUBLIC_KEY_FILE", production_key)).resolve()
if lab and (keyfile == production_key or keyfile.read_text().strip() == production_key.read_text().strip()):
    sys.exit("Lab requires its own public-key file, never the production key")
if not lab and keyfile != production_key:
    sys.exit("Production requires the pinned release public key")
key = keyfile.read_text().strip()
assert len(base64.b64decode(key, validate=True)) == 32, "Invalid Ed25519 public key"
output = pathlib.Path(os.environ.get("TOKEN_MASTER_OUTPUT", str(root/"dist"/(name+".app")))).expanduser().resolve()
if output.exists(): sys.exit("Output already exists; select a new staging location")
output.parent.mkdir(parents=True, exist_ok=True)
# The lab's fixture code must not be present in production binaries, even if a plist is modified.
build_command = ["swift","build","-c","release"] + (["-Xswiftc","-DTOKEN_MASTER_UPDATE_LAB"] if lab else [])
subprocess.run(build_command,cwd=root,check=True)
versioned = pathlib.Path(subprocess.check_output(build_command+["--show-bin-path"],cwd=root,text=True).strip())
frameworks = [p for p in (root/".build/artifacts").rglob("Sparkle.framework") if p.is_dir() and "macos-" in str(p)]
if len(frameworks)!=1:
    sys.exit(f"Expected one macOS Sparkle framework, found {len(frameworks)}")
framework = frameworks[0]
subprocess.run(["/usr/bin/codesign","--verify","--deep","--strict",str(framework)], check=True)
# Stage only in the caller-selected output directory. A failed build never overwrites prior .app.
with tempfile.TemporaryDirectory(prefix=".tokenmaster-build-",dir=output.parent) as tmp:
    app = pathlib.Path(tmp)/output.name
    contents = app/"Contents"
    for d in ("MacOS","Resources","Frameworks"): (contents/d).mkdir(parents=True,exist_ok=True)
    subprocess.run(["/usr/bin/ditto",str(versioned/"NotchAIQuota"),str(contents/"MacOS/NotchAIQuota")],check=True)
    (contents/"MacOS/NotchAIQuota").chmod(0o755)
    subprocess.run(["/usr/bin/ditto",str(root/"Resources"),str(contents/"Resources")],check=True)
    # MIT and Sparkle's bundled third-party notices accompany the redistribution.
    subprocess.run(["/usr/bin/ditto",str(root/"LICENSE"),str(contents/"Resources/TokenMaster-LICENSE.txt")],check=True)
    subprocess.run(["/usr/bin/ditto",str(root/".build/artifacts/sparkle/Sparkle/LICENSE"),str(contents/"Resources/Sparkle-LICENSE.txt")],check=True)
    embedded = contents/"Frameworks/Sparkle.framework"
    subprocess.run(["/usr/bin/ditto",str(framework),str(embedded)],check=True)
    plist = {
      "CFBundleDevelopmentRegion":"zh_CN", "CFBundleExecutable":"NotchAIQuota",
      "CFBundleIdentifier":bundle_id, "CFBundleInfoDictionaryVersion":"6.0",
      "CFBundleName":name, "CFBundleDisplayName":"Token Master 更新测试" if lab else name,
      "CFBundleIconFile":"AppIcon", "CFBundlePackageType":"APPL",
      "CFBundleShortVersionString":version, "CFBundleVersion":build,
      "LSMinimumSystemVersion":"14.0", "LSUIElement":True, "NSHighResolutionCapable":True,
      "NSSupportsAutomaticGraphicsSwitching":True,
      "SUFeedURL":feed, "SUPublicEDKey":key, "SUEnableAutomaticChecks":True,
      "SUScheduledCheckInterval":3600, "SUAutomaticallyUpdate":False,
      "SUAllowsAutomaticUpdates":False, "SUEnableSystemProfiling":False,
      "SUVerifyUpdateBeforeExtraction":True, "SURequireSignedFeed":True,
      "SURequireFeedBundleIdentifier":True, "SUAllowsPackageUpdates":False,
      "SUShowReleaseNotes":True,
    }
    if lab:
        plist["TokenMasterUpdateLab"] = True
        # Local HTTP exists only in independently identified laboratory bundles.
        plist["NSAppTransportSecurity"] = {"NSAllowsLocalNetworking": True}
    with (contents/"Info.plist").open("wb") as f: plistlib.dump(plist,f)
    identity = os.environ.get("TOKEN_MASTER_CODESIGN_IDENTITY", "-")
    if identity != "-":
        # Nested code must be signed inside-out, not with --deep. Preserve required entitlements;
        # this Developer ID path still requires notarization and production testing.
        sign = ["/usr/bin/codesign","--force","--options","runtime","--timestamp","--sign",identity]
        version_dir = embedded/"Versions/Current"
        autoupdate=version_dir/"Autoupdate"
        if autoupdate.is_file():
            subprocess.run(sign+[str(autoupdate)],check=True)
        helpers=sorted([p for p in version_dir.rglob("*") if p.suffix in (".app",".xpc") and p.is_dir() and not p.is_symlink()],key=lambda p:len(p.parts),reverse=True)
        for helper in helpers:
            subprocess.run(sign+["--preserve-metadata=entitlements",str(helper)],check=True)
        subprocess.run(sign+[str(embedded)],check=True)
        subprocess.run(sign+[str(app)],check=True)
    else:
        # Official Sparkle artifacts ship signed helpers. Leave their signatures intact.
        subprocess.run(["/usr/bin/codesign","--force","--sign","-",str(app)],check=True)
    subprocess.run(["/usr/bin/codesign","--verify","--deep","--strict",str(app)],check=True)
    subprocess.run(["/usr/bin/otool","-L",str(contents/"MacOS/NotchAIQuota")],check=True)
    app.rename(output)
print("BUILT", output, version, "build", build, "lab" if lab else "production-candidate")
print("Signed bundle verified; ad-hoc is not Apple notarization. No install or publish occurred.")
