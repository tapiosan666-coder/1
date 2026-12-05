"""Bake MakeHuman facial pose units onto the fitted head and its attached cards."""
import json
import math
from pathlib import Path
from mathutils import Vector, Quaternion, Euler, kdtree

SHAPES={
    "Blink":{"LeftUpperLidClosed":1.,"RightUpperLidClosed":1.,"LeftLowerLidUp":.25,"RightLowerLidUp":.25},
    "Smile":{"MouthLeftPullUp":.82,"MouthRightPullUp":.82,"LeftCheekUp":.40,"RightCheekUp":.40},
    "Concern":{"LeftInnerBrowUp":.85,"RightInnerBrowUp":.85,"MouthLeftPullDown":.45,"MouthRightPullDown":.45},
    "Frown":{"LeftBrowDown":.85,"RightBrowDown":.85,"MouthLeftPullDown":.32,"MouthRightPullDown":.32},
    "Wonder":{"ChinDown":.44,"LeftInnerBrowUp":.7,"RightInnerBrowUp":.7,"LeftUpperLidOpen":.65,"RightUpperLidOpen":.65},
}

def bake(body,attachments,rig,weights_path,units):
    rows=json.loads((units/"face-poseunits.json").read_text())["framemapping"]
    header,motion=(units/"face-poseunits.bvh").read_text().split("MOTION")
    channels={}
    joint=None
    index=0
    for line in header.splitlines():
        f=line.strip().split()
        if not f:continue
        if f[0] in ("ROOT","JOINT"):joint=f[1]
        if f[0]=="CHANNELS":
            channels[joint]={v:index+i for i,v in enumerate(f[2:])}
            index+=int(f[1])
    data=[list(map(float,s.split())) for s in motion.strip().splitlines()[2:]]
    bones=list(rig.data.bones)
    weights=json.loads(weights_path.read_text())["weights"]
    indices=body.data.attributes["vertex_id"].data
    mapping={v.value:i for i,v in enumerate(indices)}
    tree=kdtree.KDTree(len(body.data.vertices))
    for v in body.data.vertices:tree.insert(v.co,v.index)
    tree.balance()
    for obj in [body,*attachments]:obj.shape_key_add(name="Basis")
    axes=Quaternion((1,0,0),math.pi/2)
    for name,mixture in SHAPES.items():
        offsets={}
        for unit,factor in mixture.items():
            frame=data[rows.index(unit)]
            worlds={}
            heads={}
            for b in bones:
                fields=channels.get(b.name,{})
                angles=[math.radians(frame[fields[k+"rotation"]]) if k+"rotation" in fields else 0. for k in "XYZ"]
                local=axes @ Euler(angles,"ZYX").to_quaternion() @ axes.inverted()
                parent=b.parent
                worlds[b.name]=worlds[parent.name] @ local if parent else local
                heads[b.name]=heads[parent.name]+worlds[parent.name] @ (b.head_local-parent.head_local) if parent else b.head_local
                q=worlds[b.name]
                if abs(q.w)>0.9999999 and (heads[b.name]-b.head_local).length<.00001:continue
                for original,w in weights.get(b.name,[]):
                    i=mapping.get(original)
                    if i is None:continue
                    p=body.data.vertices[i].co
                    off=(heads[b.name]+q @ (p-b.head_local)-p)*(w*factor)
                    offsets[i]=offsets.get(i,Vector())+off
        key=body.shape_key_add(name=name)
        for i,off in offsets.items():key.data[i].co+=off
        for obj in attachments:
            key=obj.shape_key_add(name=name)
            for v in obj.data.vertices:
                nearby=tree.find_n(obj.matrix_local @ v.co,3)
                total=sum(1/max(d,.0001)**2 for _,_,d in nearby)
                delta=sum((offsets.get(i,Vector())/(max(d,.0001)**2*total) for _,i,d in nearby),Vector())
                key.data[v.index].co+=delta
        print("FACIAL",name,len(offsets),max((v.length for v in offsets.values()),default=0.))
