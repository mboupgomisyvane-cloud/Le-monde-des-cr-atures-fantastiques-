#!/usr/bin/env python3
"""The same established offline narration fallback pipeline as the campaign."""
import concurrent.futures,json,pathlib,subprocess
root=pathlib.Path(__file__).resolve().parents[1]
text=json.loads((root/'tools/bonus_text.json').read_text())
voices={'fr':'fr-fr','en':'en-us','es':'es','ja':'ja','zh':'cmn','ko':'ko','pt':'pt-br','de':'de','ar':'ar'}
dest=root/'assets/bonus/voices';dest.mkdir(parents=True,exist_ok=True)
def render(job):
 lang,i,kind=job
 pcm=subprocess.run(['espeak-ng','-v',voices[lang],'-s','155','-p','47','--stdout',text[lang][i]],check=True,capture_output=True).stdout
 path=dest/f'{lang}_{kind}.ogg'
 subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-threads','1','-i','pipe:0','-c:a','libvorbis','-q:a','2',str(path)],input=pcm,check=True)
 assert path.stat().st_size>1000
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
 list(pool.map(render,[(lang,i,k) for lang in voices for i,k in [(6,'intro'),(7,'outro')]]))
print("BONUS 18 OFFLINE VOICE CLIPS PASS")
