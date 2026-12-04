"""Bake a cup lip and a local serving cycle from the completed commons fabrication manifest."""
import json,math,pathlib,sys,zlib
root=pathlib.Path(__file__).resolve().parents[3]
sites_file=pathlib.Path(sys.argv[1]) if len(sys.argv)>1 else root/'authoring/v42/commons/installations.json'
sites=json.loads(sites_file.read_text());out=[]
for r in sites:
 if r['program']!='tea':continue
 u=-r['w']*.17;v=-r['d']*.08+.19
 co,si=math.cos(r['yaw']),math.sin(r['yaw'])
 x,z=r['x']+u*co+v*si,r['z']-u*si+v*co
 chunk='%s_%s_%d_%d'%(r['wing'],r['floor'],math.floor(r['x']/32),math.floor(r['z']/32))
 out.append(dict(id=r['id']+'-tea',p=[round(x,3),round(r['ground']+1.096,3),round(z,3)],phase=zlib.crc32(r['id'].encode())%53,chunk='res://assets/v42/commons/cells/'+chunk+'.scn'))
(root/'assets/v42/soundscape/tea.json').write_text(json.dumps(out,separators=(',',':'))+'\n')
print('brewing counters',len(out))
