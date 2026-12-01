"""Record shared authoritative upstream dependencies once after baking the shops."""
import hashlib
import json
from pathlib import Path

project=Path(__file__).resolve().parents[2]
def read(path):
    return json.loads((project/path).read_text())
def content(data):
    return hashlib.sha256(data).hexdigest()

def build():
    directory=project/'assets/v40retail/sales'
    manifest=read('assets/v40retail/sales/manifest.json')
    known={}
    dependencies=[]
    inputs={}
    def record(deps,path):
        if path not in known:
            asset=project/path
            if not asset.is_file():
                raise FileNotFoundError(asset)
            known[path]=len(dependencies)
            if path.endswith('.import'):
                parameters=asset.read_text().split('[params]',1)[1].strip().encode()
                dependencies.append(['res://'+path,content(parameters),'import_params'])
            else:
                dependencies.append(['res://'+path,content(asset.read_bytes())])
        deps.add(known[path])

    replacements=read('source/v34/retail-edit.json')['replacements']
    replacements['A1F-051']=read('source/v36/orienne.json')['by_fixture']
    fitted=read('source/v36/store-refits.json')
    for store in read('source/v32/sales-design.json')['stores']:
        deps=set()
        for fixture in store['placements']:
            id=fixture['id']
            if id in fitted:
                record(deps,'assets/v36/studios/'+fitted[id]['mesh']+'.res')
            elif id in replacements.get(store['id'],{}):
                version='v36' if store['id']=='A1F-051' else 'v34'
                model='assets/'+version+'/models/'+replacements[store['id']][id]+'.glb'
                record(deps,model)
                record(deps,model+'.import')
            else:
                asset=fixture['asset']
                key='v32-kits-r5|'+asset+'|'+store['category']+'|'+str(store.get('v32_style',0))
                record(deps,'assets/v32/kits/'+content(key.encode())+'.scn')
                record(deps,'assets/v31/collision/'+content(asset.encode())+'.res')
        inputs[store['id']]=sorted(deps)
    path="source/v36/studio-solids.json"
    manifest["inputs"]["res://"+path]=content((project/path).read_bytes())
    manifest.update(dependencies=dependencies,store_inputs=inputs)
    (directory/'manifest.json').write_text(json.dumps(manifest,separators=(',',':'),ensure_ascii=False))
    print(len(inputs),'stores',len(dependencies),'distinct fitting resources')
if __name__=='__main__':
    build()
