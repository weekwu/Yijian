#!/usr/bin/env python3
"""Offline preprocessing: preserve folding fans, remove mounting on other paintings."""
import argparse, hashlib, json, pathlib, shutil, subprocess, tempfile
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('input',type=pathlib.Path,help='Immutable source directory with manifest.json')
parser.add_argument('output',type=pathlib.Path,help='New output directory; must not exist')
parser.add_argument('--overrides',type=pathlib.Path,help='JSON object: museum object ID -> normalized [x,y,width,height], or "preserve"')
args=parser.parse_args()
if args.output.exists(): parser.error('Output already exists; never reprocess generated JPEGs in place.')
items=json.loads((args.input/'manifest.json').read_text())
overrides=json.loads(args.overrides.read_text()) if args.overrides else {}
for ident, rect in overrides.items():
    if rect != 'preserve' and (not isinstance(rect,list) or len(rect)!=4 or min(rect)<0 or rect[2]<=0 or rect[3]<=0 or rect[0]+rect[2]>1 or rect[1]+rect[3]>1): parser.error(f'Invalid crop for {ident}')
args.output.parent.mkdir(parents=True,exist_ok=True)
with tempfile.TemporaryDirectory(prefix='yijian-paintings-') as temp:
    temp=pathlib.Path(temp); helper=temp/'prepare'
    subprocess.run(['xcrun','swiftc','-module-cache-path',str(temp/'cache'),str(pathlib.Path(__file__).with_name('PreparePainting.swift')),'-o',str(helper)],check=True)
    stage=temp/'pack';stage.mkdir()
    for item in items:
        original=args.input/item['file']; dest=stage/item['file']; override=overrides.get(str(item['objectID']))
        if pathlib.Path(item['file']).name != item['file']: parser.error('Unsafe input filename')
        if 'folding fan' in item['medium'].lower() or override=='preserve':
            rect=json.loads(subprocess.check_output([str(helper),str(original),str(dest),'preserve'],text=True)); method='preserved folding fan' if 'folding fan' in item['medium'].lower() else 'preserved by override'
        else:
            command=[str(helper),str(original),str(dest)]
            if override is not None: command += [str(v) for v in override]
            rect=json.loads(subprocess.check_output(command,text=True)); method='reviewed crop override' if override is not None else 'automatic mounting detection and 2:1 fill'
        data=dest.read_bytes();item['bytes']=len(data);item['sha256']=hashlib.sha256(data).hexdigest()
        item['preprocessing']={'tool':'Scripts/prepare-paintings.py','version':1,'method':method,'sourceSHA256':hashlib.sha256(original.read_bytes()).hexdigest(),'cropNormalized':rect}
        print(item['objectID'],method,rect,flush=True)
    (stage/'manifest.json').write_text(json.dumps(items,ensure_ascii=False,indent=2))
    if (args.input/'NOTICE.md').exists(): shutil.copy2(args.input/'NOTICE.md',stage/'NOTICE.md')
    shutil.copytree(stage,args.output)
