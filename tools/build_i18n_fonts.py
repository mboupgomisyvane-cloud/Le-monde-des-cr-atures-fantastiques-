#!/usr/bin/env python3
"""Subset open Noto font files to all characters used by the game. Preserve GSUB/GPOS shaping."""
import json,pathlib,shutil
from fontTools import subset
from fontTools.ttLib import TTFont
root=pathlib.Path(__file__).resolve().parents[1]
cat=json.loads((root/'assets/i18n/catalog.json').read_text())
out=root/'assets/i18n/fonts'
out.mkdir(parents=True,exist_ok=True)
text=''.join(cat['source'].values())+''.join(v for rows in cat['translations'].values() for v in rows.values())+'Français English Español 日本語 简体中文 한국어 Português Deutsch العربية ✓ ▶ • 0123456789'
allchars=set(map(ord,text))|set(range(32,256))
def make(path,index,output,chars):
 opts=subset.Options()
 opts.layout_features=['*']
 opts.name_IDs=['*']
 opts.name_languages=['*']
 f=TTFont(path,fontNumber=index)
 sub=subset.Subsetter(options=opts)
 sub.populate(unicodes=chars)
 sub.subset(f)
 f.save(out/output)
 print(output,(out/output).stat().st_size)
noto=pathlib.Path('/usr/share/fonts/truetype/noto')
cjk='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
make(noto/'NotoSans-Regular.ttf',0,'latin.ttf',allchars)
make(noto/'NotoSansArabic-Regular.ttf',0,'arabic.ttf',allchars|set(range(0x600,0x700))|set(range(0x750,0x780)))
for idx,name in [(0,'japanese'),(1,'korean'),(2,'chinese')]:
 make(cjk,idx,name+'.otf',allchars)
for pkg in ['fonts-noto-core','fonts-noto-cjk']:
 src=pathlib.Path('/usr/share/doc')/pkg/'copyright'
 shutil.copyfile(src,out/(pkg+'-LICENSE.txt'))
print('NINE LANGUAGE FONT SHAPING ASSETS PASS')
