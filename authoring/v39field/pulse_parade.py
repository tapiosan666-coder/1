"""Compose an original stereo cabinet loop with rhythm events at 105 BPM."""
from pathlib import Path
import math, wave, json
import numpy as np
out=Path(__file__).resolve().parents[2]/'assets/v39field';rng=np.random.default_rng(2948)
rate=22050;beat=60/105;total=40;track=np.zeros((int((total+2)*beat*rate),2),dtype=np.float64)
def add(t,signal,pan=.5):
 start=int(t*rate);s=signal[:len(track)-start];track[start:start+len(s),0]+=s*(1.2-pan*.42);track[start:start+len(s),1]+=s*(.78+pan*.42)
def tone(t,f,beats,vol,pan=.5,kind='keys'):
 l=np.arange(round(beats*beat*rate))/rate
 if kind=='keys':v=(np.sin(2*np.pi*f*l)+.31*np.sin(4*np.pi*f*l)+.10*np.sin(6*np.pi*f*l))*np.exp(-l*6.8)*np.minimum(1,l*165)
 else:v=(np.sin(2*np.pi*f*l)+.19*np.sin(4*np.pi*f*l))*np.minimum(l*65,1)*np.exp(-l*5)
 add(t,v*vol,pan)
notes=[];scale=[50,53,57,60,55,58,62,65,48,52,55,59,53,57,60,64];lanes=[0,1,2,1,0,2,1,0,2,1,0,2,1,2,0,1]
for b in range(total):
 sec=b*beat;l=np.arange(round(.23*rate))/rate
 if b<4:
  tone(sec,880 if b<3 else 1320,.3,.18);continue
 if b%2==0:add(sec,np.sin(2*np.pi*(49*l+11*(1-np.exp(-l*25))))*np.exp(-l*22)*.38)
 else:add(sec,rng.normal(0,.25,len(l))*np.exp(-l*17)*.28+.11*np.sin(2*np.pi*170*l)*np.exp(-l*24))
 h=np.arange(round(.07*rate))/rate;hat=rng.normal(0,.41,len(h));hat[1:]-=hat[:-1];add(sec+.5*beat,.18*hat*np.exp(-h*55),.72)
 k=(b-4)%16;f=440*2**((scale[k]-69)/12);tone(sec,f/2,.9,.22,kind='bass')
 if b in [36,37,38,39]:continue
 for off in ([0,.5] if k in [5,11] else [0]):
  lane=lanes[(k+int(off*2))%16];notes.append([round((b+off)*beat,4),lane])
  tone((b+off)*beat,f*2**((lane*3+12)/12),.78,.20,pan=.25+lane*.24)
mx=np.max(np.abs(track));track=np.tanh(track/max(1,mx)*1.0)*.85
with wave.open(str(out/'pulse-parade.wav'),'wb') as f:
 f.setparams((2,2,rate,0,'NONE','not compressed'));f.writeframes(np.round(track*32767).astype('<i2').tobytes())
(out.parent.parent/'source/v39field/rhythm.json').write_text(json.dumps({'bpm':105,'notes':notes,'end':round(40*beat,4)},separators=(',',':')))
