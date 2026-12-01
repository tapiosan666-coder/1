"""Inspect masks from check_visual_lane.gd. The stage's background is black."""
from pathlib import Path
import json, sys
from PIL import Image
import numpy as np
folder=Path(sys.argv[1])
checks=[]
for receive in json.loads((folder/"analytic.json").read_text()):
    rgb=np.asarray(Image.open(folder/(receive["view"]+".png")).convert("RGB"))
    ys,xs=np.where(rgb.max(axis=2)>25)
    if len(xs):
        box=(int(xs.min()),int(ys.min()),int(xs.max()),int(ys.max()))
        px,py=receive["cpu_target_pixel"]
        scale=receive["pixel_per_meter"]
        err_x=abs(.5*(box[0]+box[2])-px)/scale
        err_y=abs(box[3]-py)/scale
        receive.update(image_bounds=box,center_to_scanner_lane_m=round(err_x,3),foot_to_floor_m=round(err_y,3))
        receive["pass"]=err_x<.37 and err_y<.15 and 1.45<(box[3]-box[1])/scale<2.15
    else:
        receive.update(error="no visible person", **{"pass":False})
    print(receive)
    checks.append(receive)
good=all(c["pass"] for c in checks)
(folder/"results.json").write_text(json.dumps({"pass":good,"method":"Actual Godot 4.6.3 Forward+ isolated viewport carrying the shipping meshes, materials, ID4124's genuine lane; projected gameplay position compared to segmented visible feet and mid-width (animation moves limbs about the root). This is not a mall walkthrough or a GPU FPS test.","checks":checks},indent=2))
sys.exit(0 if good else 1)
