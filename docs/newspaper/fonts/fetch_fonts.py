#!/usr/bin/env python3
"""Install unmodified press fonts and licenses. Standard library only."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from io import BytesIO
import argparse
import json
from pathlib import Path
import time
from urllib.request import Request, urlopen
from zipfile import ZipFile

def download(url):
    for attempt in range(3):
        try:
            with urlopen(Request(url, headers={'User-Agent':'DOWE-press-font-installer/1'}),timeout=60) as response:
                return response.read()
        except OSError:
            if attempt == 2: raise
            time.sleep(1+attempt)

def digest(data):
    return sha256(data).hexdigest()

def put(folder, item, kind, verify_only, bootstrap):
    if kind == 'font':
        p,u,expected=item['path'],item['url'],item.get('sha256')
    else:
        p,u,expected=item['license_path'],item['license_url'],item.get('license_sha256')
    f=folder/p
    if expected is None and not bootstrap:
        raise ValueError(f'{p}: missing manifest checksum')
    if f.is_file() and (expected is None or digest(f.read_bytes()) == expected):
        return digest(f.read_bytes())
    if verify_only:
        raise ValueError(f'{p}: missing or hash mismatch')
    data=download(u)
    if kind=='font':
        if 'member' in item:
            with ZipFile(BytesIO(data)) as z:
                data=z.read(item['member'])
        if data[:4] not in {b'\x00\x01\x00\x00',b'OTTO',b'ttcf'}:
            raise ValueError(f'{p}: invalid font')
    elif b'License' not in data and b'LICENSE' not in data:
        raise ValueError(f'{p}: invalid license text')
    h=digest(data)
    if expected is not None and h != expected:
        raise ValueError(f'{p}: hash mismatch ({h})')
    f.parent.mkdir(parents=True,exist_ok=True)
    tmp=f.with_suffix(f.suffix+'.download')
    tmp.write_bytes(data)
    tmp.replace(f)
    return h

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--dest',type=Path,default=Path(__file__).resolve().parent)
    ap.add_argument('--verify-only',action='store_true')
    ap.add_argument('--bootstrap',action='store_true',help=argparse.SUPPRESS)
    args=ap.parse_args()
    mf=Path(__file__).resolve().with_name('font-inventory.json')
    items=json.loads(mf.read_text())
    unique={item['license_path']:item for item in items}
    with ThreadPoolExecutor(max_workers=12) as pool:
        fonts=[pool.submit(put,args.dest,i,'font',args.verify_only,args.bootstrap) for i in items]
        lics={p:pool.submit(put,args.dest,i,'license',args.verify_only,args.bootstrap) for p,i in unique.items()}
        errors=[]
        for i,f in zip(items,fonts):
            try: i['sha256']=f.result()
            except Exception as e: errors.append((i['path'],str(e)))
            try: i['license_sha256']=lics[i['license_path']].result()
            except Exception as e: errors.append((i['license_path'],str(e)))
    if errors: raise SystemExit('\n'.join(f'{p}: {err}' for p,err in dict(errors).items()))
    if args.bootstrap: mf.write_text(json.dumps(items,indent=2)+'\n')
    print(f'OK: {len(items)} font files, {len(unique)} license texts')
if __name__=='__main__': main()
