"""Original mono sound design. Run from any cwd with numpy, scipy and FFmpeg."""
from pathlib import Path
import subprocess
import numpy as np
from scipy.signal import butter, sosfilt

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'assets/v42/soundscape'
RATE = 24000
LENGTH = 17
N = LENGTH * RATE
rng = np.random.default_rng(42816)

def noise(n, lo, hi):
    hi = min(hi, RATE * .48)
    filtered = sosfilt(butter(2, [lo, hi], btype='bandpass', fs=RATE, output='sos'),rng.normal(0, 1, n))
    return filtered / max(np.sqrt(np.mean(filtered**2)), .01)

def pulse(t, rise, tail):
    return (1-np.exp(-t/rise))*np.exp(-t/tail)

def sprinkle(mix, when, signal, amp):
    start = int(RATE * when) % N
    split = min(N-start,len(signal))
    mix[start:start+split] += amp*signal[:split]
    if split<len(signal):
        mix[:len(signal)-split] += amp*signal[split:]

def material(mix, when, length, low, high, strength, tremble=0):
    t=np.arange(int(length*RATE))/RATE
    env=np.sin(np.pi*t/length)**1.55
    if tremble: env*=.60+.40*np.sin(tremble*t*2*np.pi+np.sin(t*17.5))
    sprinkle(mix,when,noise(len(t),low,high)*env,strength)

def resonator(mix, when, freq, tail, amp, partials=(1,2.74,4.17)):
    t=np.arange(int(min(3,tail*6)*RATE))/RATE
    signal=np.zeros(len(t))
    for i,r in enumerate(partials):
        signal+=np.sin(t*2*np.pi*freq*r)*pulse(t,.003,tail/(1+.55*i)) / (1+.9*i)
    sprinkle(mix,when,signal,amp)

def syllables(mix, when, pitch, strength):
    # Hushed nonverbal conversation. The envelopes are independent at each table.
    for offset in (0,.24,.43,.83):
        duration=rng.uniform(.12,.25)
        t=np.arange(int(duration*RATE))/RATE
        f=pitch*(1+.05*np.sin(np.pi*t/duration)+.008*np.sin(26*t))
        phase=np.cumsum(f)*2*np.pi/RATE
        voice=sum(np.sin(phase*k)/k for k in range(1,22))
        vowel=np.zeros_like(t)
        for lo,hi in [(330,680),(850,1400),(1700,2400)]:
            vowel+=sosfilt(butter(2,[lo,hi],btype='bandpass',fs=RATE,output='sos'),voice)
        sprinkle(mix,when+offset,vowel*np.sin(np.pi*t/duration)**1.4,strength)

def room(name):
    t=np.arange(N)/RATE
    bed=np.zeros(N)
    if name in ('cold-aisle','market-paper','espresso','table-service'):
        bed=.008*noise(N,160,500)*(.7+.3*np.sin(2*np.pi*t/LENGTH))
    if name in ('espresso','table-service'):
        for when in [2.4,7.8,12.7]:
            resonator(bed,when,rng.uniform(900,1500),.084,.11)
            resonator(bed,when+.09,1380,.064,.055)
        for when in (1.1,9.8): syllables(bed,when,rng.uniform(110,182),.095)
    if name=='espresso':
        for s in [4.25,12.35]:
            material(bed,s,1.3,1200,6200,.07,12)
            material(bed,s+.65,.85,440,1850,.044,47)
    elif name=='table-service':
        for s in [4.3,6.8,15.1]: material(bed,s,.38,800,3200,.057,18)
    elif name=='market-paper':
        for s in [.9,6.3,11.7]:
            material(bed,s,.62,670,5100,.071,22)
            material(bed,s+.47,.25,1700,7000,.073,49)
        for s in [3.1,9.4]: resonator(bed,s,1430,.064,.094,(1,1.006))
    elif name=='cold-aisle':
        bed+=.025*(np.sin(2*np.pi*75*t)+.38*np.sin(2*np.pi*150*t))
        for s in [4.3,12.8]:
            material(bed,s,.83,190,850,.046,37)
            resonator(bed,s+.8,175,.135,.10)
    elif name=='paper-pages':
        for s in [1.7,3.9,10.5,14.1]:
            material(bed,s,.35,940,6040,.065,31)
            material(bed,s+.38,.10,560,2600,.038)
    elif name=='hangers':
        for s in [2.6,7.3,12.9]:
            material(bed,s,.66,360,2600,.06)
            for i in range(3):resonator(bed,s+.45+i*.105,610*(1+.21*i),.038,.093)
    elif name=='arcade':
        for base,notes in [(1.1,[392,493.88,659.25]),(7.2,[329.63,392,493.88,587.33]),(14.3,[440,349.23])]:
            for i,f in enumerate(notes):resonator(bed,base+.135*i,f,.095,.105,(1,2,3))
    elif name=='audition':
        for s,f in [(2.1,164.81),(2.5,246.94),(3.2,329.63),(11.2,220),(11.7,293.67)]:
            resonator(bed,s,f,.48,.12,(1,2.005,3.003,4))
    elif name=='greenway':
        bed+=.041*noise(N,380,3200)*(.35+.23*np.sin(2*np.pi*t/LENGTH)+.15*np.cos(4*np.pi*t/LENGTH))
        for s in [.4,4.1,9.7,14.5]:material(bed,s,1.65,1400,6900,.038,9)
    elif name=='springwater':
        bed+=.021*noise(N,450,4600)*(.8+.18*np.cos(4*np.pi*t/LENGTH))
        for s in rng.uniform(0,LENGTH,108):
            f=rng.uniform(460,1570)
            u=np.arange(int(.13*RATE))/RATE
            sprinkle(bed,s,np.sin(2*np.pi*f*(u+3*u*u))*pulse(u,.002,.021),rng.uniform(.018,.066))
    elif name=='public-tables':
        for s in (1.,4.6,8.,12.2,14.7):syllables(bed,s,rng.uniform(95,194),.12)
        material(bed,6.7,.56,220,1100,.041,12)
    elif name=='atelier':
        for s in (.9,3.4,7.8,12.3):
            material(bed,s,.37,540,3400,.046,26)
            for i in range(3):resonator(bed,s+.35+.16*i,385+i*35,.085,.07)
    elif name=='clock-song':
        for when,freq in [(0.18,392.),(.98,493.88),(1.84,440.),(2.81,293.66),(4.15,392.)]:
            resonator(bed,when,freq,.80,.22,(1,2.37,3.01,4.87))
    # Familiar transients in each recording retain their relative loudness across rooms.
    delayed=np.roll(bed,int(.047*RATE))*.12+np.roll(bed,int(.119*RATE))*.047
    samples=np.int16(np.clip((bed+delayed)*1.7,-.97,.97)*32767)
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','s16le','-ar',str(RATE),'-ac','1','-i','pipe:0','-c:a','libvorbis','-q:a','4',str(OUT/(name+'.ogg'))],input=samples.tobytes(),check=True)

if __name__=='__main__':
    OUT.mkdir(parents=True,exist_ok=True)
    for clip in ('cold-aisle','market-paper','espresso','table-service','paper-pages','hangers','arcade','audition','greenway','springwater','public-tables','atelier','clock-song'):
        room(clip)
