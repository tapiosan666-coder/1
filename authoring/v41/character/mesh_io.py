"""Small glTF editor for the licensed FY-F-01 rig. All measurements in model-space metres."""
import json
import struct
from pathlib import Path

import numpy as np

DTYPES = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}
SIZES = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}


class RigModel:
    def __init__(self, path):
        data = Path(path).read_bytes()
        length = struct.unpack_from('<I', data, 12)[0]
        self.scene = json.loads(data[20:20+length])
        self.binary = bytearray(data[28+length:])
        self.joints = [self.scene['nodes'][n]['name'] for n in self.scene['skins'][0]['joints']]

    def array(self, idx):
        acc = self.scene['accessors'][idx]
        view = self.scene['bufferViews'][acc['bufferView']]
        dtype = np.dtype(DTYPES[acc['componentType']])
        size = SIZES[acc['type']]
        return np.ndarray((acc['count'], size), dtype=dtype, buffer=self.binary,
                          offset=view.get('byteOffset', 0)+acc.get('byteOffset', 0),
                          strides=(view.get('byteStride', size*dtype.itemsize), dtype.itemsize)).copy()

    def append(self, array, dtype=5126, bounds=False):
        arr = np.ascontiguousarray(array, dtype=DTYPES[dtype])
        if arr.ndim == 1:
            arr = arr[:,None]
        self.binary.extend(b'\0' * (-len(self.binary)%4))
        view = {'buffer': 0, 'byteOffset': len(self.binary), 'byteLength': arr.nbytes}
        self.scene['bufferViews'].append(view)
        self.binary.extend(arr.tobytes())
        acc = {'bufferView': len(self.scene['bufferViews'])-1, 'componentType': dtype,
               'count': len(arr), 'type': list(SIZES)[arr.shape[1]-1]}
        if bounds:
            acc.update(min=arr.min(axis=0).tolist(), max=arr.max(axis=0).tolist())
        self.scene['accessors'].append(acc)
        return len(self.scene['accessors'])-1

    def primitives(self):
        for node in self.scene['nodes']:
            if 'mesh' in node:
                for part in self.scene['meshes'][node['mesh']]['primitives']:
                    yield node['name'], part

    def save(self, path):
        self.scene['buffers'][0]['byteLength'] = len(self.binary)
        doc = json.dumps(self.scene,separators=(',',':')).encode()
        doc += b' ' * (-len(doc)%4)
        self.binary.extend(b'\0' * (-len(self.binary)%4))
        length = 28+len(doc)+len(self.binary)
        Path(path).write_bytes(struct.pack('<4sIII4s',b'glTF',2,length,len(doc),b'JSON') + doc +
                               struct.pack('<I4s',len(self.binary),b'BIN\0') + self.binary)
