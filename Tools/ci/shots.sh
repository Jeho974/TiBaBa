#!/bin/bash
# Extrait les captures d'un résultat Xcode, puis en imprime une version réduite dans le journal.
# Usage : shots.sh resultat.xcresult dossier
set -euo pipefail
mkdir -p "$2/raw"
xcrun xcresulttool export attachments --path "$1" --output-path "$2/raw" > /dev/null
python3 - "$2" <<'P'
import base64,json,os,re,shutil,subprocess,sys
d=sys.argv[1]
for t in json.load(open(d+'/raw/manifest.json')):
    for a in t['attachments']:
        n=re.sub(r'_\d+_[0-9A-F-]{36}','',a['suggestedHumanReadableName'])
        if not re.match(r'\d\d-',n): continue
        shutil.copy(f"{d}/raw/{a['exportedFileName']}",f"{d}/{n}")
shutil.rmtree(d+'/raw')
if os.environ.get('PRINT')=='1':
    for f in sorted(os.listdir(d)):
        s='/tmp/s.jpg'; subprocess.run(['sips','-s','format','jpeg','-s','formatOptions','62','--resampleWidth','420',f'{d}/{f}','--out',s],check=True,capture_output=True)
        print('@@IMG',f,base64.b64encode(open(s,'rb').read()).decode(),flush=True)
P
