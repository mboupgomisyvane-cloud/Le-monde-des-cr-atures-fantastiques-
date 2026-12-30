"""Losslessly decode Android GLBs for Godot. Originals in Git remain untouched."""
import ctypes, json, os, struct, subprocess, tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
PATHS=["requin dementelé boss du CH2.glb","baleine étoilé CH2.glb","serpent des courants CH2.glb","tortue des cascades CH2.glb","crabe à sauver CH2.glb"]
CHAPTER3=["chat fantôme CH3.glb","Hibou fantôme CH3.glb","corbeau des ombres CH3.glb","l'araignée hante CH 3.glb","licorne sombre CH3.glb","boss du CH 3.glb","Fantome-Mysterieux-CH3-Anime-Optimise.glb","Esprit-de-Flamme-Bleue-Aura.glb"]
NEW_ASSETS=["CH3-Cimetiere-Hante-Secret-Anime.glb","CH4-Renard-Runique-Anime.glb","CH4-Cerf-de-Cristal-Anime.glb","CH4-Cameleon-Enchante-Anime.glb","CH4-Chien-Angelique-Anime-Sans-Perte.glb","CH4-Paon-Enchante-Anime-Sans-Perte.glb","CH4-Plans-Disparus-Animes-Sans-Perte.glb"]
def append(buf,data):
    buf.extend(b"\0"*((-len(buf))%4))
    off=len(buf);buf.extend(data);return off
def unpack(path,lib):
    with path.open("rb") as f:
        h=f.read(20)
        assert h[:4]==b"glTF" and h[16:20]==b"JSON",path
        d=json.loads(f.read(struct.unpack_from("<I",h,12)[0]))
        n,typ=struct.unpack("<I4s",f.read(8))
        assert typ==b"BIN\0",path
        raw=f.read(n)
    if not {"EXT_meshopt_compression","EXT_texture_webp"}.intersection(d.get("extensionsUsed",[])):
        print("GLB_NATIVE",path.name,flush=True);return
    output=bytearray()
    webp_views={im["bufferView"] for im in d.get("images",[]) if im.get("mimeType")=="image/webp"}
    for vi,v in enumerate(d["bufferViews"]):
        e=v.get("extensions",{}).pop("EXT_meshopt_compression",None)
        if e:
            assert e["buffer"]==0 and e["byteOffset"]+e["byteLength"]<=len(raw)
            count,stride=e["count"],e["byteStride"]
            out=ctypes.create_string_buffer(count*stride)
            src=raw[e["byteOffset"]:e["byteOffset"]+e["byteLength"]]
            fn={"ATTRIBUTES":lib.meshopt_decodeVertexBuffer,"TRIANGLES":lib.meshopt_decodeIndexBuffer,"INDICES":lib.meshopt_decodeIndexSequence}[e["mode"]]
            assert fn(out,count,stride,src,len(src))==0,(path,e)
            filt=e.get("filter","NONE")
            if filt!="NONE":
                f={"OCTAHEDRAL":lib.meshopt_decodeFilterOct,"QUATERNION":lib.meshopt_decodeFilterQuat,"EXPONENTIAL":lib.meshopt_decodeFilterExp}[filt]
                f(out,count,stride)
            data=out.raw
            assert len(data)==v["byteLength"],path
        else:
            assert v["buffer"]==0,(path,v)
            start=v.get("byteOffset",0);data=raw[start:start+v["byteLength"]]
            assert len(data)==v["byteLength"]
        if vi in webp_views:
            import io
            from PIL import Image
            im=Image.open(io.BytesIO(data)).convert("RGBA")
            stream=io.BytesIO()
            im.save(stream,format="PNG")
            data=stream.getvalue()
            v["byteLength"]=len(data)
        v["buffer"]=0;v["byteOffset"]=append(output,data)
        if not v.get("extensions"): v.pop("extensions",None)
    if webp_views:
        for im in d.get("images",[]):
            if im.get("bufferView") in webp_views: im["mimeType"]="image/png"
        for tex in d.get("textures",[]):
            webp=tex.get("extensions",{}).pop("EXT_texture_webp",None)
            if webp: tex["source"]=webp["source"]
            if not tex.get("extensions"): tex.pop("extensions",None)
    for k in ("extensionsUsed","extensionsRequired"):
        if k in d:
            d[k]=[x for x in d[k] if x not in ("EXT_meshopt_compression","EXT_texture_webp")]
            if not d[k]:d.pop(k)
    output.extend(b"\0"*((-len(output))%4))
    d["buffers"]=[{"byteLength":len(output)}]
    js=json.dumps(d,separators=(",",":"),ensure_ascii=False).encode()
    js+=b" "*((-len(js))%4)
    converted=struct.pack("<4sII",b"glTF",2,28+len(js)+len(output))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(output),b"BIN\0")+output
    tmp=path.with_suffix(".tmp");tmp.write_bytes(converted);tmp.replace(path)
    print("GLB_DECODED",path.name,len(raw),len(output),"clips",len(d.get("animations",[])),flush=True)
def prepare_dialogues():
    import hashlib, zipfile, io
    reg=json.loads((ROOT/"tools"/"dialogues-fr-registre.json").read_text())
    target=ROOT/"assets"/"dialogues"
    target.mkdir(parents=True,exist_ok=True)
    parts=sorted((ROOT/"tools").glob("dialogues-fr.part-*"))
    assert len(parts)==10
    packed=b"".join(p.read_bytes() for p in parts)
    assert hashlib.sha256(packed).hexdigest()=="8e5df817173b5b625de91179c455e8548b8ffd42137db02d04fb793ade6c1a26"
    with zipfile.ZipFile(io.BytesIO(packed)) as pack:
        assert len(reg)==92
        files={key+".ogg" for key in reg}
        assert set(pack.namelist())==files and len(pack.namelist())==len(files)
        for key,data in reg.items():
            assert key.replace("_","").isalnum(),key
            raw=pack.read(key+".ogg")
            assert raw[:4]==b"OggS" and len(raw)==data["bytes"] and hashlib.sha256(raw).hexdigest()==data["sha256"],key
            (target/(key+".ogg")).write_bytes(raw)
    print("92 FRENCH CINEMATIC VOICES UNPACKED AND VERIFIED",flush=True)

def main():
    prepare_dialogues()
    src=ROOT/"tools"/"meshoptimizer"
    with tempfile.TemporaryDirectory() as t:
        so=Path(t)/"libmeshopt.so"
        subprocess.run(["g++","-shared","-fPIC","-O2","-std=c++11","-o",str(so),*[str(src/x) for x in ("indexcodec.cpp","vertexcodec.cpp","vertexfilter.cpp")]],check=True)
        lib=ctypes.CDLL(str(so))
        for name in ("meshopt_decodeVertexBuffer","meshopt_decodeIndexBuffer","meshopt_decodeIndexSequence"):
            f=getattr(lib,name);f.restype=ctypes.c_int;f.argtypes=[ctypes.c_void_p,ctypes.c_size_t,ctypes.c_size_t,ctypes.c_void_p,ctypes.c_size_t]
        for name in ("meshopt_decodeFilterOct","meshopt_decodeFilterQuat","meshopt_decodeFilterExp"):
            f=getattr(lib,name);f.restype=None;f.argtypes=[ctypes.c_void_p,ctypes.c_size_t,ctypes.c_size_t]
        for name in PATHS+CHAPTER3+NEW_ASSETS+["cheval pour se déplacer dans le chapitre3 il est animé.glb","celui qui dit la quête secondaire CH5 anime-compresse.glb","CH5-Cle-Magique-Quete-Secondaire-Animee-Compressee.glb"]:
            p=ROOT/"assets"/"glb"/name
            if not p.is_file():raise FileNotFoundError(p)
            unpack(p,lib)
        # The supplied boss is required for 1.4.3 and later. Preserve its compressed Git original.
        rat=ROOT/"assets"/"glb"/"rat guerrier boss du CH4 anime-compresse.glb"
        if not rat.is_file(): raise FileNotFoundError(rat)
        assert rat.stat().st_size<=25_000_000,rat
        unpack(rat,lib)
        for p in sorted((ROOT/"assets"/"glb").glob("CH5-*-Anime-Optimise.glb")):
            assert p.stat().st_size<=25_000_000,p
            unpack(p,lib)
        for p in sorted((ROOT/"assets"/"glb").glob("CH6-*.glb")):
            assert p.stat().st_size<=25_000_000,p
            unpack(p,lib)
        import hashlib
        registry=json.loads((ROOT/"tools"/"CH7-registre-optimisation.json").read_text())
        files=sorted((ROOT/"assets"/"glb").glob("CH7-*.glb"))
        assert len(files)==len(registry)==8
        manifest={a["name"]:a for a in registry}
        for p in files:
            assert p.stat().st_size<=25_000_000,p
            assert hashlib.sha256(p.read_bytes()).hexdigest()==manifest[p.name]["sha256"],p
            unpack(p,lib)
    print("FIVE ORIGINAL CHAPTER 2 ASSETS DECODED",flush=True)
if __name__=="__main__":main()


