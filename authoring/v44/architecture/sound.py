"""Derive local early reflections from a shoe strike and design the air sounds of the bridges."""
from pathlib import Path
import argparse
import json
import subprocess
import numpy as np
from scipy import signal
from scipy.io import wavfile

ROOT=Path(__file__).resolve().parents[3]

def pcm(x):
    return np.int16(np.round(np.clip(x,-.999,.999)*32767))

def main():
    opts=argparse.ArgumentParser();opts.add_argument('stage',type=Path)
    stage=opts.parse_args().stage;stage.mkdir(exist_ok=True,parents=True)
    for index in range(5):
        hz,s=wavfile.read(ROOT/f'assets/v35/sound/tile_{index}.wav')
        step=s.astype(float)/32768.
        t=np.arange(int(.53*hz))/hz
        # A hollow span, short early reflections from adjoining panes, and a damped
        # low-frequency response. The original shoe contact stays at time zero.
        ir=np.zeros_like(t);ir[0]=.80
        for delay,gain in [(.009,.13),(.018,.095),(.039,.075),(.067,.028)]:
            ir[round(hz*delay)]=gain
        for hz0,level,tail in [(81,.009,.078),(116,.006,.072),(229,.004,.049)]:
            ir+=level*np.sin(2*np.pi*hz0*t)*np.exp(-t/tail)
        out=signal.fftconvolve(step,ir)
        wavfile.write(stage/f'span-step-{index}.wav',hz,pcm(out*min(1.,.85/max(.0001,max(abs(out))))))
    hz=24000
    for idx,key in enumerate(['lantern-span','reed-span']):
        rng=np.random.default_rng(440031+idx)
        seconds=[32,37][idx]
        t=np.arange(hz*seconds)/hz
        def noise(lo,hi):
            n=signal.sosfilt(signal.butter(3,[lo,hi],btype='bandpass',fs=hz,output='sos'),rng.normal(size=len(t)))
            return n/max(1e-5,np.std(n))
        def wave(f):return np.sin(2*np.pi*f*t)
        motion=.49+.21*wave(2/seconds)+.14*wave(3/seconds)+.09*wave(1/seconds)
        if idx==0:
            # Soft air through the slots above the glazed approach. There is no
            # recorded crowd or phantom footstep when the player stands still.
            x=.04*noise(68,241)+(.016+.023*motion)*noise(410,1180)
            x+=.013*motion*(wave(75)+.30*wave(151))
        else:
            x=(.016+.022*motion)*noise(175,600)+.012*noise(850,3300)
            for start in [2.2,7.4,14.2,17.1,26.3,31.0]:
                rustle=np.exp(-((t-start)/1.36)**2)
                x+=.049*rustle*noise(1700,4900)*(.55+.45*wave(6.5))
        cross=hz//4
        x[:cross]=x[-cross:]*np.linspace(1,0,cross)+x[:cross]*np.linspace(0,1,cross)
        x=x[:-cross]
        wav=stage/(key+'.wav');wavfile.write(wav,hz,pcm(x))
        subprocess.run(['ffmpeg','-v','error','-y','-i',str(wav),'-c:a','libvorbis','-q:a','5',str(stage/(key+'.ogg'))],check=True)
    markers=json.loads((ROOT/'source/v39architecture/landmarks.json').read_text())
    grouped={}
    for row in markers:
        if row[0]!='bridge':continue
        group=row[2].rsplit('-',1)[0]
        grouped.setdefault(group,[]).append(row)
    zones=[]
    for name,rows in grouped.items():
        ab=name.startswith('AB')
        center=np.array([[r[3],r[4]] for r in rows]).mean(axis=0)
        spans=np.ptp([[r[3],r[4]] for r in rows],axis=0)*.5
        spans+=np.array([4.58,2.52] if ab else [4.02,3.45])
        zones.append(dict(id=name,center=center.tolist(),half=spans.tolist(),floor=rows[0][5],clip='lantern-span' if ab else 'reed-span',space='shop' if ab else 'open'))
    (ROOT/'assets/v44/acoustics/bridges.json').write_text(json.dumps(zones,separators=(',',':')))
if __name__=='__main__':main()
