"""Generate mobile copies of civilian models. All non-image buffers and animation data preserved.
Source GLBs remain in their original Library packs. Textures are mipmapped at import.
Usage: python tools/prepare_ambient_lod.py SOURCE_DIRECTORY TARGET_DIRECTORY
"""
import sys, pathlib, json, struct, io, hashlib
from PIL import Image
from collections import Counter

def read(p):
    data=p.read_bytes()
    magic,version,length=struct.unpack_from("<4sII",data,0)
    assert magic==b"glTF" and version==2 and length==len(data)
    n,kind=struct.unpack_from("<I4s",data,12)
    assert kind==b"JSON"
    j=json.loads(data[20:20+n])
    nbin,kind=struct.unpack_from("<I4s",data,20+n)
    assert kind==b"BIN\0"
    return j,data[28+n:28+n+nbin]

def render_mobile(src,dst):
    j,old=read(src)
    # The geometry, skin and animation accessors are not modified.
    image_views={im["bufferView"]:im for im in j.get("images",[]) if "bufferView" in im}
    out=bytearray()
    for i,bv in enumerate(j["bufferViews"]):
        binary=old[bv.get("byteOffset",0):bv.get("byteOffset",0)+bv["byteLength"]]
        if i in image_views:
            im=image_views[i]; image=Image.open(io.BytesIO(binary))
            # Keep alpha (including cut-out hair). Mobile copies have a 1024 px texture ceiling.
            image.thumbnail((1024,1024),Image.Resampling.LANCZOS)
            stream=io.BytesIO()
            alpha=image.getchannel("A") if "A" in image.getbands() else None
            if alpha is not None and alpha.getextrema()[0]<255:
                image.convert("RGBA").save(stream,format="PNG",optimize=True)
                im["mimeType"]="image/png"
            else:
                image.convert("RGB").save(stream,format="JPEG",quality=92,subsampling=0,optimize=True)
                im["mimeType"]="image/jpeg"
            binary=stream.getvalue()
        out.extend(b"\0"*((-len(out))%4))
        bv["byteOffset"]=len(out);bv["byteLength"]=len(binary);out.extend(binary)
    out.extend(b"\0"*((-len(out))%4))
    j["buffers"]=[{"byteLength":len(out)}]
    js=json.dumps(j,separators=(",",":"),ensure_ascii=False).encode()
    js+=b" "*((-len(js))%4)
    dst.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(js)+len(out))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(out),b"BIN\0")+out)
    j2,raw2=read(dst);orig,_=read(src)
    for i,(a,b) in enumerate(zip(orig["bufferViews"],j2["bufferViews"])):
        if i not in image_views:
            assert old[a.get("byteOffset",0):a.get("byteOffset",0)+a["byteLength"]]==raw2[b["byteOffset"]:b["byteOffset"]+b["byteLength"]]
    assert orig.get("animations")==j2.get("animations") and orig.get("skins")==j2.get("skins") and orig.get("accessors")==j2.get("accessors")
    return {"original_bytes":src.stat().st_size,"mobile_bytes":dst.stat().st_size,"sha256":hashlib.sha256(dst.read_bytes()).hexdigest(),"clips":[x.get("name") for x in j["animations"]],"bones":len(j.get("skins",[{}])[0].get("joints",[]))}

def main():
    source,target=map(pathlib.Path,sys.argv[1:]);target.mkdir(parents=True,exist_ok=True)
    records={}
    for p in sorted(source.glob("*.glb")):
        if "-Famille-" in p.name or "Caravanier" in p.name:
            dest=target/p.name;row=render_mobile(p,dest)
        elif "Faune06" in p.name or "CH5-Ambiance" in p.name:
            dest=target/p.name;dest.write_bytes(p.read_bytes());j,_=read(dest)
            row={"original_bytes":p.stat().st_size,"mobile_bytes":dest.stat().st_size,"sha256":hashlib.sha256(dest.read_bytes()).hexdigest(),"clips":[x.get("name") for x in j.get("animations",[])]}
        else:continue
        records[p.name]=row
        print(p.name,row["original_bytes"],"->",row["mobile_bytes"],flush=True)
    (target/"catalogue.json").write_text(json.dumps(records,indent=2,ensure_ascii=False)+"\n")
    print("TOTAL",len(records),sum(x["mobile_bytes"] for x in records.values()))
if __name__=="__main__":main()
