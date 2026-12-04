"""Offline original field score. Inputs are authored dialogue, oscillators and noise.
Use --tts-root with unpacked Open JTalk, NIT ATR503 M001 voice and NAIST dictionary.
No network or speech engine is needed to play the resulting scenes."""
import argparse
import json
import math
import os
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR=24000
rng=np.random.default_rng(43107)
ROOT=Path(__file__).resolve().parents[3]
TAU=math.tau

def band(x,lo,hi):
    return signal.sosfilt(signal.butter(3,[lo,hi],fs=SR,btype='bandpass',output='sos'),x)

def noise(length,lo,hi):
    x=band(rng.normal(0,1,round(length*SR)),lo,hi)
    return x/max(.001,float(np.sqrt(np.mean(x*x))))

def add(track,time,sample,gain=1.):
    at=round(time*SR)
    if at<0 or at>=len(track):return
    n=min(len(sample),len(track)-at)
    track[at:at+n]+=gain*sample[:n]

def tline(seconds):
    return np.arange(round(SR*seconds))/SR

def excite(freq,duration,components,tail,attack=.018):
    t=tline(duration)
    out=np.zeros_like(t)
    for partial,weight,damping in components:
        out+=weight*np.sin(TAU*freq*partial*t)*np.exp(-t*damping/tail)
    return out*np.minimum(t/attack,1.)*np.minimum((duration-t)/.035,1.)

def swell(t,rate):
    return .70+.17*np.sin(TAU*t*rate)+.12*np.sin(TAU*t*rate*.427+1.9)

def speak(words,pace,pitch,tts,cache):
    name=cache/(str(len(list(cache.glob('voice*.wav'))))+'.wav')
    env=os.environ.copy()
    env['LD_LIBRARY_PATH']=str(tts/'usr/lib/x86_64-linux-gnu')
    dic=next((tts/'var/lib/mecab/dic/open-jtalk').glob('*/sys.dic')).parent
    voice=next((tts/'usr/share/hts-voice').rglob('*.htsvoice'))
    subprocess.run([str(tts/'usr/bin/open_jtalk'),'-m',str(voice),'-x',str(dic),
       '-s',str(SR),'-r',str(pace),'-fm',str(pitch),'-ow',str(name)],input=words.encode(),env=env,check=True)
    _,data=wavfile.read(name)
    data=data.astype(float)/32768.
    idx=np.flatnonzero(np.abs(data)>.006)
    if len(idx):data=data[max(idx[0]-1000,0):idx[-1]+1800]
    data=band(data,140,6800)
    return data/max(float(np.max(np.abs(data))),.001)

def music():
    bpm=88;beat=60/bpm;bars=32;out=np.zeros(round(bars*4*beat*SR))
    chords=[[48,55,59,62,64],[45,52,55,59,60],[50,53,57,60,64],[43,53,57,59,62],
            [53,57,60,64,67],[52,56,59,62,64],[45,52,55,59,62],[43,50,53,57,62]]
    bell=[(1,.85,1),(2,.33,2.4),(3,.14,4),(4.02,.22,5.8),(6.01,.08,8)]
    pluck=[(1,.81,1),(2,.42,2.1),(3,.29,2.6),(4,.17,5)]
    melodic=[[4,2,3,1],[3,4,2],[4,3,2,1],[2,3],[3,2,1,4],[2,1,4],[1,2,3,4],[3,1]]
    for bar in range(bars):
        chord=chords[bar%8];base=bar*4*beat
        for when,weight in [(.45,.65),(2.65,.52),(3.45,.37)]:
            for k,note in enumerate(chord[1:]):
                f=440*2**((note-69)/12.)
                add(out,base+(when+.035*k)*beat,excite(f,1.6,pluck,.71),.086*weight)
        for when,note in [(0,chord[0]-12),(2.,chord[1]-12)]:
            f=440*2**((note-69)/12.)
            add(out,base+when*beat,excite(f,1.1,[(1,.85,1),(2,.21,2),(3,.11,5)],.55),.17)
        for j,n in enumerate(melodic[bar%8]):
            when=([.0,1.48,2.34,3.35] if bar%2==0 else [.52,1.8,3.,3.69])[j]
            if (bar//8)%2 and j==1:when+=.22
            pitch=chord[n]+(12 if bar//8 in [1,2] else 0)
            add(out,base+when*beat,excite(440*2**((pitch-69)/12),1.9,bell,.66),.095)
        for j in range(8):
            length=.07 if j%2 else .13;t=tline(length)
            add(out,base+(j*.5+.025*(j%2))*beat,noise(length,2500,8150)*np.sin(np.pi*t/length)**1.7,.016)
    return out

def cinema_air(length,seed):
    t=tline(length)
    return .012*noise(length,100,850)*swell(t,seed)+.004*noise(length,1450,4300)

def plaza():
    length=57;t=tline(length)
    out=.10*noise(length,120,1600)*swell(t,.07)+.069*noise(length,1150,5600)*swell(t,.113)
    # Separate droplets fall out of three copper lips into the existing riverbed.
    for at in rng.uniform(.2,length-.29,round(length*6)):
        r=rng.uniform(.045,.15);d=tline(r);f=rng.uniform(540,1540)
        drop=np.sin(TAU*f*(d+.16*d*d/r))*np.exp(-d/(r*.18))*np.minimum(d/.003,1)
        add(out,at,drop,rng.uniform(.06,.15))
    return out

def terrace():
    length=64;t=tline(length);out=.025*noise(length,130,2100)*swell(t,.042)
    for group in [5.3,16.,17.1,36.0,50.1]:
        for j in range(int(rng.integers(2,6))):
            d=tline(.165);f=rng.uniform(1950,3200)
            phrase=np.sin(TAU*(f*d+240*d*d/.165+31*np.sin(d*29)))*np.sin(np.pi*d/.165)**1.7
            add(out,group+j*.231,phrase,.055)
    return out

def work(tts,cache):
    length=49;out=cinema_air(length,.09)
    for at in [.8,7.6,19.,26.5,36.,43.]:
        for j in range(int(rng.integers(2,6))):
            d=tline(.15)
            tap=noise(.15,950,6500)*np.exp(-d/.024)*.25+excite(rng.uniform(710,1320),.15,[(1,1,1),(2.78,.46,2)],.031)
            add(out,at+j*.18,tap,.12)
    for at in [5.2,21.8,31.9,46.]:
        d=tline(.77)
        add(out,at,noise(.77,800,6350)*np.sin(np.pi*d/.77)**1.4*(.65+.35*np.cos(d*40)),.075)
    for at,line,pitch in [(11.,'焼きたてです。どうぞ。',1.3),(32.,'こちら、ひとつお願いします。',2.8)]:
        add(out,at,speak(line,1.04,pitch,tts,cache),.34)
    return out

def till(tts,cache):
    length=60;out=cinema_air(length,.086)
    for at in [2.1,2.8,4.4,15.,27.6,31.8,47.,48.]:
        add(out,at,excite(1265,.102,[(1,1,1),(2,.1,2)],.32,.006),.105)
    for at in [5.5,18.9,35.,51.]:
        d=tline(.65);add(out,at,noise(.65,1200,5700)*np.sin(np.pi*d/.65)**.9*(.5+.5*np.sin(d*97)**2),.059)
    add(out,7.9,speak('袋にお入れしますか。',.99,-.7,tts,cache),.31)
    add(out,39.4,speak('ありがとうございます。',1.03,1.6,tts,cache),.32)
    return out

def people(tts,cache):
    length=73;out=cinema_air(length,.052)
    sets=[(.8,'ここから上も見えるよ。',1.05,.3),(3.8,'ほんとだ。',1.13,3.6),
          (18.6,'あのお店、あとで寄ってみない？',1.08,2.9),(22.4,'うん、行ってみよう。',1.13,-1.1),
          (42.,'ひと休みしていこうか。',.93,-1.9),(46.,'そうしよう。',1.07,1.6),
          (60.4,'お待たせ。',1.05,.4),(62.4,'今来たところだよ。',1.12,2.6)]
    for start,words,pace,pitch in sets:
        add(out,start,speak(words,pace,pitch,tts,cache),.24)
    return out

def pa(wing,tts,cache):
    lines={'A':'ご来館、ありがとうございます。館内のご案内は、お近くのフロアガイドをご覧ください。',
           'B':'時の広場から、ご案内いたします。五分ごとに、時計の音色をお楽しみいただけます。',
           'C':'中庭へ、ようこそ。水辺のテラスで、ゆっくりお過ごしください。'}
    voice=band(speak(lines[wing],.95,1.1,tts,cache),310,4430)
    out=np.zeros(round((len(voice)/SR+3.9)*SR))
    for j,n in enumerate([69,74,76]):
        add(out,.18+j*.36,excite(440*2**((n-69)/12),1.43,[(1,1,1),(2.47,.13,2),(3.98,.05,3)],.42),.14)
    add(out,2.2,voice,.64)
    return out

def deliver(path,arr):
    # Fade the seams without imposing rhythmic volume changes on a whole district.
    n=min(len(arr)//4,round(SR*.105))
    arr[:n]*=np.linspace(0,1,n);arr[-n:]*=np.linspace(1,0,n)
    samples=np.int16(np.clip(arr,-.95,.95)*32767.)
    with tempfile.TemporaryDirectory() as name:
        wav=Path(name)/'source.wav';wavfile.write(wav,SR,samples)
        subprocess.run(['ffmpeg','-v','error','-y','-i',str(wav),'-c:a','libvorbis','-q:a','4',str(path)],check=True)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('out',type=Path);p.add_argument('--tts-root',type=Path,required=True)
    a=p.parse_args();a.out.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory() as t:
        cache=Path(t)
        clips={'boutique-score':music,'tide-basin':plaza,'terrace-canopy':terrace,
               'bake-service':lambda:work(a.tts_root,cache),'counter-till':lambda:till(a.tts_root,cache),
               'gallery-conversation':lambda:people(a.tts_root,cache)}
        for w in 'ABC':clips['pa-'+w.lower()]=lambda w=w:pa(w,a.tts_root,cache)
        for name,make in clips.items():
            out=make();deliver(a.out/(name+'.ogg'),out);print(name,round(len(out)/SR,2),flush=True)
