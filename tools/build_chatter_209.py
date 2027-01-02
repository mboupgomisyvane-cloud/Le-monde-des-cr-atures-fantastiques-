#!/usr/bin/env python3
"""Offline spatial NPC voice clips, using the existing espeak-ng pipeline."""
import concurrent.futures,json,pathlib,subprocess
root=pathlib.Path(__file__).resolve().parents[1]
data=json.loads((root/'assets/sfx209/chatter.json').read_text())
langs={'fr':'fr-fr','en':'en-us','es':'es','ja':'ja','zh':'cmn','ko':'ko','pt':'pt-br','de':'de','ar':'ar'}
jobs=[]
for lang,voice in langs.items():
 out=root/'assets/sfx209/npc'/lang
 out.mkdir(parents=True,exist_ok=True)
 for key,lines in data[lang].items():
  for idx,line in enumerate(lines):
   for profile in (0,1):
    tag=f'generic_{idx}_{profile}' if key=='generic' else f'ch{int(key):02d}_{idx}_{profile}'
    jobs.append((voice,profile,line,out/(tag+'.ogg')))
def render(job):
 voice,profile,line,path=job
 variant='+m3' if profile==0 else '+f3'
 pcm=subprocess.run(['espeak-ng','-v',voice+variant,'-s','162' if profile==0 else '171','-p','41' if profile==0 else '59','--stdout',line],capture_output=True,check=True).stdout
 if len(pcm)<1000:raise RuntimeError('Empty speech: '+str(path))
 subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-threads','1','-i','pipe:0','-ac','1','-ar','24000','-c:a','libvorbis','-q:a','1',str(path)],input=pcm,check=True)
 assert path.stat().st_size>1000
with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
 list(pool.map(render,jobs))
print('CHATTER 209 OFFLINE VOICES PASS',len(jobs))
