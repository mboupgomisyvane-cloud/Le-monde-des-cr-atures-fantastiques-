#!/usr/bin/env python3
"""Build a compact synthetic offline fallback for story sentences.
Use Android's selected-language TTS first where available; these clips ensure
known story lines can also be heard offline without a downloaded Android voice.
"""
import json,pathlib,subprocess,concurrent.futures,tempfile
root=pathlib.Path(__file__).resolve().parents[1]
cat=json.loads((root/'assets/i18n/catalog.json').read_text())
keys=json.loads((root/'tools/dialogue_keys.json').read_text())
voices={'en':'en-us','es':'es','ja':'ja','zh':'cmn','ko':'ko','pt':'pt-br','de':'de','ar':'ar'}
jobs=[]
for lang,voice in voices.items():
 folder=root/'assets/dialogues'/lang
 folder.mkdir(parents=True,exist_ok=True)
 for key,hash_ in keys.items():
  text=cat['translations'][lang][key]
  jobs.append((lang,voice,folder/('fallback_'+hash_+'.ogg'),text))
def make(job):
 lang,voice,path,text=job
 # Pipe generated PCM to Vorbis; only audio, no TTS engine is distributed.
 result=subprocess.run(['espeak-ng','-v',voice,'-s','155','-p','47','--stdout',text],check=True,capture_output=True)
 if len(result.stdout)<1000:raise RuntimeError('Empty speech '+lang+' '+str(path))
 subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-threads','1','-i','pipe:0','-c:a','libvorbis','-q:a','1',str(path)],input=result.stdout,check=True)
 if path.stat().st_size<1000:raise RuntimeError('Invalid audio '+str(path))
 return lang
counts={}
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
 for lang in pool.map(make,jobs):
  counts[lang]=counts.get(lang,0)+1
  if counts[lang]%100==0:print('VOICE FALLBACK',lang,counts[lang],flush=True)
assert all(counts.get(code)==len(keys) for code in voices),counts
print('OFFLINE SYNTHETIC DIALOGUE FALLBACK PASS',counts,flush=True)
