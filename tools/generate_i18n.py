#!/usr/bin/env python3
"""Offline batch translation for the game's own French strings. No runtime network calls.
Model: facebook/m2m100_418M (MIT); generated text still needs linguistic QA.
"""
import csv, json, os, re, sys, pathlib, hashlib, collections
import ctranslate2
from transformers import M2M100Tokenizer
ROOT=pathlib.Path(__file__).resolve().parents[1]
MODEL='facebook/m2m100_418M'
LANGS=['fr','en','es','ja','zh','ko','pt','de','ar']
SOURCE=json.loads((ROOT/'tools/i18n_source.json').read_text(encoding='utf-8'))
OVERRIDES={r['fr']:r for r in csv.DictReader((ROOT/'tools/i18n_overrides.tsv').open(encoding='utf-8'),delimiter='\t')}
assert all(len(r)==9 and all(r.values()) for r in OVERRIDES.values())
TOKENS=re.compile(r'(%(?:[-+0 ]?\d*(?:\.\d+)?[diouxXeEfFgGsc%]|%)|\n|[•▶◇✓›])')
FORMAT=re.compile(r'%(?:[-+0 ]?\d*(?:\.\d+)?[diouxXeEfFgGsc%]|%)')
tr=ctranslate2.Translator(sys.argv[1],device='cpu',compute_type='int8',intra_threads=min(4,os.cpu_count() or 2),inter_threads=1)
tok=M2M100Tokenizer.from_pretrained(MODEL)
# Preserve markup, spacing and printf arguments exactly; translate lexical spans.
def parts(s):
 return TOKENS.split(s)
def lexical(s):
 if not s or TOKENS.fullmatch(s):return None
 m=re.match(r'^(\s*[^\w\s]*\s*)(.*?)(\s*[^\w\s]*\s*)$',s,re.S)
 if not m:return None
 a,b,c=m.groups()
 if not re.search(r'[^\W\d_]',b,re.UNICODE):return None
 return a,b,c
segments=set()
for v in SOURCE.values():
 if v in OVERRIDES:continue
 for part in parts(v):
  x=lexical(part)
  if x:segments.add(x[1])
segments=sorted(segments,key=lambda x:(len(x),x))
print(f'CATALOG {len(SOURCE)} source keys, {len(OVERRIDES)} manual keys, {len(segments)} machine spans',flush=True)
def batch(src,lang,values,beam=2):
 tok.src_lang=src
 prefix=[tok.lang_code_to_token[lang]]
 result={}
 for i in range(0,len(values),48):
  vs=values[i:i+48]
  enc=[tok.convert_ids_to_tokens(tok.encode(x)) for x in vs]
  rr=tr.translate_batch(enc,target_prefix=[prefix]*len(vs),beam_size=beam,max_batch_size=2048,batch_type='tokens',max_decoding_length=280,return_scores=False)
  for v,r in zip(vs,rr):
   t=tok.decode(tok.convert_tokens_to_ids(r.hypotheses[0][1:]),skip_special_tokens=True).strip()
   if not t:
    # Very short labels sometimes produce only EOS; retry with a full contextual phrase.
    context = ('Dans ce monde : ' if src=='fr' else 'In this world: ')+v
    rr2=tr.translate_batch([tok.convert_ids_to_tokens(tok.encode(context))],target_prefix=[prefix],beam_size=5,min_decoding_length=2,max_decoding_length=280)[0]
    t=tok.decode(tok.convert_tokens_to_ids(rr2.hypotheses[0][1:]),skip_special_tokens=True).strip()
    if ': ' in t:t=t.split(': ',1)[1]
    elif '：' in t:t=t.split('：',1)[1]
    if not t:raise RuntimeError(f'Empty translation ({src}->{lang}): {v!r}')
    print('SHORT_LABEL_RETRY',lang,repr(v),repr(t),flush=True)
   result[v]=t
  if i%240==0:print(f'  {lang} {min(i+48,len(values))}/{len(values)}',flush=True)
 return result

def valid_spell(s,lang):
 # A long phrase should not silently remain in French for a non-Latin locale.
 if lang in ('ar','ja','zh','ko') and len(re.findall(r'[^\W\d_]+',s,re.UNICODE))>=3:
  return {'ar':r'[\u0600-\u06ff]','ja':r'[\u3040-\u30ff\u3400-\u9fff]','zh':r'[\u3400-\u9fff]','ko':r'[\uac00-\ud7af\u1100-\u11ff]'}[lang]
 return None

out={'schema':1,'model':MODEL,'source':SOURCE,'translations':{}}
english=None
for lang in LANGS[1:]:
 translated=batch('fr',lang,segments)
 if lang=='en':english=translated.copy()
 # Retry problematic non-Latin long phrases through English, still with the same model.
 retry=[s for s,v in translated.items() if valid_spell(s,lang) and not re.search(valid_spell(s,lang),v)]
 if retry and english:
  pivot=list(dict.fromkeys(english[s] for s in retry))
  second=batch('en',lang,pivot,beam=4)
  for s in retry:translated[s]=second[english[s]]
 rows={}
 unchanged=[]
 invalid=[]
 for key,source in SOURCE.items():
  if source in OVERRIDES:val=OVERRIDES[source][lang]
  else:
   components=[]
   for part in parts(source):
    x=lexical(part)
    if x:
     a,b,c=x
     valpart=translated[b]
     if b.isupper() and lang in ('en','es','pt','de'):valpart=valpart.upper()
     components.append(a+valpart+c)
    else:components.append(part)
   val=''.join(components)
  if FORMAT.findall(val)!=FORMAT.findall(source):raise RuntimeError(f'Format placeholders differ: {lang} {source!r} {val!r}')
  if not val.strip():raise RuntimeError(f'Empty {lang}/{key}')
  rows[key]=val
  if val.strip().casefold()==source.strip().casefold() and len(source.split())>=4:unchanged.append(key)
  pattern=valid_spell(source,lang)
  if pattern and not re.search(pattern,val):invalid.append(key)
 out['translations'][lang]=rows
 print(f'LANG {lang}: {len(rows)} keys; {len(unchanged)} unchanged long phrases; {len(invalid)} non-Latin script checks to review',flush=True)
 if invalid:print('SCRIPT_REVIEW',lang,invalid[:40],flush=True)
 if len(invalid)>max(8,int(len(SOURCE)*0.03)):raise RuntimeError(f'Too many untranslated {lang} phrases')
 if len(unchanged)>max(8,int(len(SOURCE)*0.03)):raise RuntimeError(f'Too many unchanged {lang} phrases')
 # Save each language, so a failed run retains the completed data in diagnostics.
 target=ROOT/'assets/i18n/catalog.json'
 target.parent.mkdir(parents=True,exist_ok=True)
 target.write_text(json.dumps(out,ensure_ascii=False,separators=(',',':'))+'\n',encoding='utf-8')
assert set(out['translations'])==set(LANGS[1:])
print('I18N_CATALOG_PASS',len(SOURCE),len(out['translations']),hashlib.sha256(target.read_bytes()).hexdigest(),flush=True)
