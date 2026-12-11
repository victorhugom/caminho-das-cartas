#!/usr/bin/env python3
"""Download six existing OMDC V0.3 audio originals; no generation or API keys.
Signed URLs expire 2026-12-11 21:00 UTC (17:00 Mato Grosso).
Run with Python 3 and ffmpeg + ffprobe on PATH. No repo changes.
"""
import argparse
import csv
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

ITEMS = [
('POL_010','sfx_basic_cast_polish_01','lYf4Abp3Y7xHihjWf1kj','4bf1CZOKH3tHi48z1su9','Punchy%20magical%20','2026-12-11T18%3A16%3A52','a72-LsffknbJXGc9nJmGaE0UsTI='),
('POL_011','sfx_basic_hit_polish_01','EEu0C9zVQr9QHYfM53ra','Dtgpcqn3ArSQoK9Zn1Tx','One%20punchy%20magi','2026-12-11T18%3A12%3A18','DCMRR5PH85CfteTOhp-SdETwPEU='),
('POL_012','sfx_earth_spikes_rupture_01','mjSdr0sY4bfxwn30bpE6','61nlNCG1mnongz8b6k8S','Heavy%20jagged%20st','2026-12-11T18%3A16%3A52','k_m11C38kZeKfnly2mkQfIUEB58='),
('POL_013','sfx_water_splash_hit_01','H38dKq3fo7tqOXeuMLVH','bGm6cLs5LfQXO46acG9G','Single%20pressuri','2026-12-11T18%3A12%3A18','2SIUs39DLDCKfhyEY5hZau1McHo='),
('POL_014','sfx_meteor_descent_01','9EN1BU8AWQ7Ahd2DGF6x','gTNHl6gEt5EkqJHeij9z','One%20incandescen','2026-12-11T18%3A12%3A18','RAtHPbsjrqxc1djWaSZJtsPndbg='),
('POL_015','sfx_meteor_impact_01','Tl7QjavXOjonoaDQWasi','Ni0VrBLteAcZLy1ow1UE','One%20heavy%20incan','2026-12-11T18%3A12%3A19','Y0gc45A5U51cA7WTD_7vPg_WrTA='),
]

def url_for(item):
    _,_,session,generation,fragment,stamp,signature = item
    prefix='ElevenLabs_audio_elevenlabs-sound-effects-v2_'
    name=prefix+fragment+'_'+stamp+'.mp3'
    return ('https://elevenlabsusercontent.com/database/workspace/ca2333f2c88645f3a63d8465d468ffd0/content_generation/'
            +session+'/'+generation+'/content.mp3?response-content-disposition=attachment%3B%20filename%3D%22'
            +name+'%22%3B%20filename%2A%3DUTF-8%27%27'+name.replace('%','%25')
            +'&Expires=1797022800&KeyName=assets-cdn-key-1&Signature='+signature)

def verify(path):
    raw=subprocess.check_output(['ffprobe','-v','error','-select_streams','a:0','-show_entries','stream=codec_name,sample_rate,channels:format=duration','-of','json',str(path)], text=True)
    p=json.loads(raw); a=p['streams'][0]; duration=float(p['format']['duration'])
    if a['codec_name']!='mp3' or duration<=0: raise ValueError('Expected nonempty MP3')
    subprocess.run(['ffmpeg','-nostdin','-v','error','-xerror','-i',str(path),'-map','0:a:0','-f','null','-'],check=True)
    return dict(bytes=path.stat().st_size,sha256=hashlib.sha256(path.read_bytes()).hexdigest(),codec=a['codec_name'],sample_rate=a['sample_rate'],channels=a['channels'],duration_seconds=duration)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dest',type=Path,default=Path(r'D:\Dev\Gamedev\_tools\omdc-audio-polish\V03\Originals'))
    args=parser.parse_args()
    if not all(shutil.which(x) for x in ('ffmpeg','ffprobe')):
        parser.error('ffmpeg and ffprobe must be on PATH; no downloads performed.')
    args.dest.mkdir(parents=True,exist_ok=True)
    rows=[]; failures=[]
    for item in ITEMS:
        ident,name,session,generation,*_=item
        target=args.dest/(name+'.mp3'); temp=None
        try:
            if target.exists():
                data=verify(target)
                print(f'{ident}: existing file decoded; provenance must be checked against prior manifest if available.')
                origin='existing_unconfirmed_provenance'
            else:
                with tempfile.NamedTemporaryFile(dir=args.dest,suffix='.mp3',delete=False) as f:
                    temp=Path(f.name)
                    with urllib.request.urlopen(url_for(item),timeout=60) as response:
                        shutil.copyfileobj(response,f)
                data=verify(temp)
                # Exclusive create: never overwrite any original.
                with target.open('xb') as out, temp.open('rb') as src:
                    shutil.copyfileobj(src,out)
                if hashlib.sha256(target.read_bytes()).hexdigest()!=data['sha256']:
                    raise ValueError('Copied file hash mismatch')
                origin='downloaded_from_signed_generation_url'
            rows.append(dict(id=ident,filename=target.name,session_id=session,generation_id=generation,origin=origin,**data))
            print(f'{ident}: OK {target.name} {data["bytes"]} bytes')
        except Exception as e:
            # Avoid echoing signed URLs or credentials in logs.
            failures.append(ident)
            print(f'{ident}: FAILED ({type(e).__name__}, HTTP status {getattr(e,"code","n/a")})',file=sys.stderr)
        finally:
            if temp is not None: temp.unlink(missing_ok=True)
    if rows:
        with tempfile.NamedTemporaryFile(mode='w',encoding='utf-8',newline='',dir=args.dest,prefix='manifest_v03_',suffix='.csv',delete=False) as f:
            writer=csv.DictWriter(f,fieldnames=list(rows[0])); writer.writeheader(); writer.writerows(rows)
            print('Manifest:',f.name)
    print(f'Validated {len(rows)}/6; failed: {", ".join(failures) or "none"}')
    return 1 if failures else 0

if __name__=='__main__':
    sys.exit(main())
