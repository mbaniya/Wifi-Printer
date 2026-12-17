#!/usr/bin/env python3
"""Create an AltStore Classic feed only for actual published IPA assets."""
import json, os, pathlib, subprocess, sys, urllib.parse
repo=os.environ['GITHUB_REPOSITORY']
owner, name=repo.split('/')
site=f'https://{owner.lower()}.github.io/{name}/'
def gh(path):
    return json.loads(subprocess.check_output(['gh','api',path],text=True))
releases=gh(f'repos/{repo}/releases?per_page=30')
versions=[]
for release in releases:
    if release['draft']: continue
    asset=next((a for a in release['assets'] if a['name']=='WiFi-Printer-unsigned.ipa'),None)
    if not asset: continue
    # Version metadata is published with the release and is not inferred from arbitrary tags.
    metadata=next((a for a in release['assets'] if a['name']=='altstore-version.json'),None)
    if not metadata: continue
    try:
        details=json.loads(subprocess.check_output(['gh','api','-H','Accept: application/octet-stream',f'repos/{repo}/releases/assets/{metadata["id"]}'],text=True))
        if details['size'] != asset['size']: continue
        details['downloadURL']=asset['browser_download_url']
        versions.append(details)
    except (ValueError,KeyError,subprocess.CalledProcessError):
        continue
feed={'name':'WiFi Printer','identifier':'org.wifiprinter.source','subtitle':'Open-source local printing','iconURL':site+'logo.png','apps':[],'news':[]}
if versions:
    feed['apps']=[{'name':'WiFi Printer','bundleIdentifier':'com.mbaniya.PrintConf','developerName':'WiFi Printer contributors','localizedDescription':'Local network printing. No app account or cloud conversion. Development builds may be unverified.','iconURL':site+'logo.png','versions':versions,'appPermissions':{'entitlements':[],'privacy':{'NSLocalNetworkUsageDescription':'Send documents directly to a printer on your Wi-Fi.'}}}]
pathlib.Path('docs/altstore.json').write_text(json.dumps(feed,indent=2)+'\n')
