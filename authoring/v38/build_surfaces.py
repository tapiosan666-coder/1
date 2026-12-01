from pathlib import Path
import sys
from PIL import Image,ImageOps,ImageFilter
import numpy as np
root=Path(sys.argv[1]);out=Path(__file__).resolve().parents[2]/'assets/v38/surfaces'
# Each metre-scaled material gets real albedo, tangent-space normal and roughness.
for material in ['marble_01','terrazzo_tiles','herringbone_pavement','wood_floor','grey_plaster_02']:
 folder=root/material
 rgb=Image.open(folder/'Diffuse.jpg').convert('RGB')
 norm=np.asarray(Image.open(folder/'nor_gl.jpg').convert('RGB'));rough=np.asarray(Image.open(folder/'arm.jpg').convert('RGB'))[:,:,1]
 rgb.save(out/(material+'-color.webp'),quality=91,method=4)
 Image.fromarray(np.dstack((norm,rough))).save(out/(material+'-normal-rough.png'),optimize=True)
