#!/usr/bin/env python3
"""Create and sign the GitHub release feed using Sparkle's Keychain-backed tools."""
import email.utils
from pathlib import Path
import plistlib
import subprocess
import sys
import xml.etree.ElementTree as ET

NAMESPACE='http://www.andymatuschak.org/xml-namespaces/sparkle'
ET.register_namespace('sparkle',NAMESPACE)
ACCOUNT='kclip-updates'


def feed_xml(version, build, length, signature):
    root=ET.Element('rss',{'version':'2.0'})
    channel=ET.SubElement(root,'channel')
    ET.SubElement(channel,'title').text='kclip updates'
    ET.SubElement(channel,'link').text='https://github.com/SertacOnal/kclip'
    ET.SubElement(channel,'description').text='Signed kclip releases'
    ET.SubElement(channel,'{'+NAMESPACE+'}bundleIdentifier').text='local.kclip'
    item=ET.SubElement(channel,'item')
    ET.SubElement(item,'title').text='kclip '+version
    ET.SubElement(item,'pubDate').text=email.utils.formatdate(usegmt=True)
    ET.SubElement(item,'{'+NAMESPACE+'}version').text=str(build)
    ET.SubElement(item,'{'+NAMESPACE+'}shortVersionString').text=version
    ET.SubElement(item,'{'+NAMESPACE+'}minimumSystemVersion').text='13.0'
    ET.SubElement(item,'enclosure',{'url':f'https://github.com/SertacOnal/kclip/releases/download/v{version}/kclip-{version}-arm64.zip','length':str(length),'type':'application/octet-stream','{'+NAMESPACE+'}edSignature':signature})
    return ET.tostring(root,encoding='utf-8',xml_declaration=True)


def create(root, archive, version, build, output):
    tools=root/'.build/artifacts/kclip/Sparkle/bin'
    def run(*args): return subprocess.check_output([str(a) for a in args],text=True).strip()
    public=run(tools/'generate_keys','--account',ACCOUNT,'-p')
    expected=plistlib.loads((root/'Resources/Info.plist').read_bytes())['SUPublicEDKey']
    if public != expected: raise ValueError('Sparkle signing key does not match the app public key')
    signature=run(tools/'sign_update','--account',ACCOUNT,'-p',archive)
    run(tools/'sign_update','--account',ACCOUNT,'--verify',archive,signature)
    output.write_bytes(feed_xml(version,build,archive.stat().st_size,signature))
    run(tools/'sign_update','--account',ACCOUNT,output)
    run(tools/'sign_update','--account',ACCOUNT,'--verify',output)


if __name__=='__main__':
    root=Path(__file__).resolve().parents[1]
    create(root,Path(sys.argv[1]),sys.argv[2],int(sys.argv[3]),Path(sys.argv[4]))
