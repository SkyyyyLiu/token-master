#!/usr/bin/env python3
"""Create a signed update manifest for an already built archive. No network/publishing."""
import argparse, base64, pathlib, plistlib, re, subprocess, zipfile
from urllib.parse import urlparse
from xml.etree import ElementTree as ET
from datetime import datetime,timezone
from email.utils import format_datetime

p=argparse.ArgumentParser()
p.add_argument("archive",type=pathlib.Path)
p.add_argument("output",type=pathlib.Path)
p.add_argument("--url",required=True)
p.add_argument("--account",required=True)
p.add_argument("--notes",required=True)
p.add_argument("--lab",action="store_true")
p.add_argument("--previous-build",type=int,required=True)
a=p.parse_args()
root=pathlib.Path(__file__).resolve().parent.parent
sign=root/".build/artifacts/sparkle/Sparkle/bin/sign_update"
assert sign.is_file(),"Sparkle not resolved"
generate=sign.with_name("generate_keys")
assert a.archive.is_file() and not a.output.exists(),"Need an archive and new output path"
with zipfile.ZipFile(a.archive) as z:
    name="Token Master Lab" if a.lab else "Token Master"
    info=plistlib.loads(z.read(name+".app/Contents/Info.plist"))
expected="local.antigravity.notch-ai-quota.updatelab" if a.lab else "local.antigravity.notch-ai-quota"
assert info["CFBundleIdentifier"]==expected and bool(info.get("TokenMasterUpdateLab",False))==a.lab
assert info["SURequireSignedFeed"] and info["SUVerifyUpdateBeforeExtraction"] and info["SURequireFeedBundleIdentifier"]
assert info["SUAllowsAutomaticUpdates"] is False and info["SUAutomaticallyUpdate"] is False
assert info["SUEnableSystemProfiling"] is False
assert int(info["CFBundleVersion"])>a.previous_build,"Version build must increase"
ver=info["CFBundleShortVersionString"]
assert re.fullmatch(r"\d+\.\d+\.\d+",ver),"Only stable versions (no pre-releases)"
if a.lab:
    assert a.account=="TokenMaster.UpdateLab.20261224" and urlparse(a.url).hostname=="127.0.0.1" and a.url.startswith("http://")
else:
    assert a.account=="TokenMaster.Release.20261224"
    assert a.url=="https://github.com/SkyyyyLiu/token-master/releases/download/v"+ver+"/"+a.archive.name
    assert info["SUFeedURL"]=="https://raw.githubusercontent.com/SkyyyyLiu/token-master/main/updates/appcast.xml"
pub=subprocess.check_output([str(generate),"--account",a.account,"-p"],text=True).strip()
assert pub==info["SUPublicEDKey"],"Signing key and embedded public key must match"
sig=subprocess.check_output([str(sign),"--account",a.account,"-p",str(a.archive)],text=True).strip()
assert len(base64.b64decode(sig,validate=True))==64
subprocess.run([str(sign),"--account",a.account,"--verify",str(a.archive),sig],check=True)
ns="http://www.andymatuschak.org/xml-namespaces/sparkle";ET.register_namespace("sparkle",ns)
s=lambda name:"{"+ns+"}"+name
rss=ET.Element("rss",version="2.0");channel=ET.SubElement(rss,"channel")
ET.SubElement(channel,"title").text=name+" 更新"
ET.SubElement(channel,s("bundleIdentifier")).text=expected
ET.SubElement(channel,"link").text="https://github.com/SkyyyyLiu/token-master"
item=ET.SubElement(channel,"item")
ET.SubElement(item,"title").text="Version "+ver
ET.SubElement(item,s("version")).text=info["CFBundleVersion"]
ET.SubElement(item,s("shortVersionString")).text=ver
ET.SubElement(item,s("minimumSystemVersion")).text=info["LSMinimumSystemVersion"]
ET.SubElement(item,"pubDate").text=format_datetime(datetime.now(timezone.utc),usegmt=True)
ET.SubElement(item,"description").text=a.notes
ET.SubElement(item,"enclosure",{"url":a.url,"length":str(a.archive.stat().st_size),"type":"application/octet-stream",s("edSignature"):sig})
a.output.parent.mkdir(parents=True,exist_ok=True)
ET.indent(rss,space="  ");ET.ElementTree(rss).write(a.output,encoding="utf-8",xml_declaration=True)
subprocess.run([str(sign),"--account",a.account,str(a.output)],check=True)
subprocess.run([str(sign),"--account",a.account,"--verify",str(a.output)],check=True)
print("SIGNED_FEED",a.output,"version",ver,"build",info["CFBundleVersion"])
print("No publish. For production upload verified archive to a NEW release first, then publish signed manifest.")
