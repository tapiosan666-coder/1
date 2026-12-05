"""Limit near-character resident texture size; preserve transparent iris/hair cards."""
import io
import json
from pathlib import Path
import struct
import sys
from PIL import Image

p=Path(sys.argv[1])
original=p.read_bytes()
size=struct.unpack_from("<I",original,12)[0]
doc=json.loads(original[20:20+size])
data=original[28+size:]
images={im["bufferView"]:im for im in doc["images"]}
packed=bytearray()
for index,view in enumerate(doc["bufferViews"]):
    offset=view.get("byteOffset",0)
    content=data[offset:offset+view["byteLength"]]
    if index in images:
        im=images[index]
        pic=Image.open(io.BytesIO(content))
        pic.thumbnail((1536,1536) if "skinned" in im["name"] else (1024,1024),Image.Resampling.LANCZOS)
        buf=io.BytesIO()
        if any(k in im["name"].lower() for k in ("normal","hair","bob","short","pony","brow","lashes","eye")):
            pic.save(buf,format="PNG", optimize=True)
            im["mimeType"]="image/png"
        else:
            pic.convert("RGB").save(buf,format="JPEG",quality=90,subsampling=0,optimize=True)
            im["mimeType"]="image/jpeg"
        content=buf.getvalue()
    packed.extend(b"\0"*(-len(packed)%4))
    view["byteOffset"]=len(packed)
    view["byteLength"]=len(content)
    packed.extend(content)
for mat in doc["materials"]:
    if mat["name"] in ["Hair","Iris","Brows","Lashes"]:
        mat["alphaMode"]="MASK"
        mat["alphaCutoff"]=.32 if mat["name"] in ["Hair","Iris"] else .18
        mat["doubleSided"]=True
doc["buffers"][0]["byteLength"]=len(packed)
packed.extend(b"\0"*(-len(packed)%4))
header=json.dumps(doc,separators=(",",":")).encode()
header+=b" "*(-len(header)%4)
p.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(header)+len(packed))+struct.pack("<I4s",len(header),b"JSON")+header+struct.pack("<I4s",len(packed),b"BIN\0")+packed)
