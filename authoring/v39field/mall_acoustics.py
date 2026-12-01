"""Original location-dependent foley. No recordings, sampled music or speech."""
from pathlib import Path
import numpy as np,wave,subprocess,tempfile
out=Path(__file__).resolve().parents[2]/'assets/v39field'
rng=np.random.default_rng(9523);sr=24000
def export(name,signal):
 signal=signal.astype(float);dest=out/(name+'.ogg')
 with tempfile.TemporaryDirectory() as work:
  src=Path(work)/'source.wav'
  with wave.open(str(src),'wb') as f:
   f.setparams((1,2,sr,0,'NONE','not compressed'));f.writeframes((np.tanh(signal)*24000).astype('<i2').tobytes())
  subprocess.run(['ffmpeg','-v','error','-y','-i',str(src),'-c:a','libvorbis','-q:a','4',str(dest)],check=True)
def colored(n,width):
 noise=rng.normal(0,1.,n+width-1);f=np.hanning(width);return np.convolve(noise,f,'valid')/np.sqrt(np.sum(f*f))
def loop(x):
 n=int(.36*sr);r=x[:-n].copy();fade=np.linspace(0,1,n);r[:n]=r[:n]*fade+x[-n:]*(1-fade);return r
n=int(8.36*sr);t=np.arange(n)/sr
belt=.16*np.sin(2*np.pi*51*t+.08*np.sin(2*np.pi*.6*t))+.045*np.sin(2*np.pi*102*t)+.037*colored(n,40)
for b in np.arange(0.,8.3,.318):
 start=int(b*sr);l=min(n-start,int(.07*sr));u=np.arange(l)/sr
 belt[start:start+l]+=(.08*np.sin(2*np.pi*220*u)+.038*colored(l,12))*np.exp(-u*43)
export('belt-drive',loop(belt))
n=int(11.36*sr);t=np.arange(n)/sr
steam=.015*colored(n,190)
for begin in [1.1,4.4,7.8]:
 i=int(begin*sr);u=np.arange(int(sr*.85))/sr;steam[i:i+len(u)]+=(.11*colored(len(u),5)+.035*colored(len(u),43))*np.sin(np.pi*u/.85)**2
for begin in [2.45,2.63,6.64,9.55]:
 i=int(begin*sr);u=np.arange(int(sr*.35))/sr;steam[i:i+len(u)]+=(.115*np.sin(2*np.pi*1640*u)+.07*np.sin(2*np.pi*2411*u))*np.exp(-u*23)
export('coffee-counter',loop(steam))
n=int(7.36*sr);t=np.arange(n)/sr
export('cold-case',loop(.08*colored(n,88)+.04*colored(n,18)+.069*np.sin(2*np.pi*74*t)+.03*np.sin(2*np.pi*149*t)))

# Store only the operating counters rather than indexing all departments at launch.
import json
project=out.parents[1]
outlets=json.loads((project/'source/v37/departments.json').read_text())
sites=[[r['id'], *r['sites'][0][:2],r['y']+.91,'coffee-counter' if r['category']=='cafe' else 'cold-case'] for r in outlets if r['category'] in ('cafe','food') and r['sites']]
(project/'source/v39field/shop-emitters.json').write_text(json.dumps(sites,separators=(',',':')))
