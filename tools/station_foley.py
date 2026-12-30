"""Generate short original mechanical effects for the station. No recordings."""
import numpy as np
from pathlib import Path
from scipy import signal
from scipy.io.wavfile import write
out=Path(__file__).resolve().parents[1]/"assets"/"gare"
out.mkdir(exist_ok=True,parents=True)
rng=np.random.default_rng(358211)
sr=24000
def span(length):
    return np.arange(int(sr*length))/sr
def noise(t,low,high):
    y=signal.sosfilt(signal.butter(3,[low,high],btype="bandpass",fs=sr,output="sos"),rng.standard_normal(len(t)))
    return y/np.std(y)
def emit(name,x):
    x=x.copy()
    for d,w in [(.063,.19),(.107,.12),(.219,.07)]:
        n=int(sr*d)
        x[n:]+=x[:-n]*w
    x*=np.minimum(1,np.linspace(0,len(x)/500,len(x))[::-1])
    write(out/(name+".wav"),sr,np.int16(x*25500/np.max(np.abs(x))))
def metal(t,delay,pitch):
    z=t-delay
    tones=sum(w*np.sin(np.pi*2*f*pitch*z)*np.exp(-np.maximum(z,0)*k) for f,w,k in [(168,.8,23),(487,.65,27),(782,.41,18),(1148,.46,13),(2505,.25,17),(3127,.26,9)])
    return (tones+1.3*noise(t,230,7500)*np.exp(-np.maximum(z,0)*120))*(z>=0)
t=span(1.7)
emit("enclenchement",metal(t,.14,.8)*.45+metal(t,.63,1.05)*.23+metal(t,1.10,.77)+metal(t,1.18,1.17)*.37+noise(t,640,2200)*.047*np.exp(-((t-.8)/.23)**2))
t=span(3.3)
p=(1-np.exp(-np.maximum(0,t-.11)*12))*(1/(1+np.exp((t-1.48)*16)))
y=noise(t,1100,5400)*.2*np.exp(-((t-1)/1.04)**2)
for f,a in [(274,.61),(427,.5),(499,.32),(853,.13),(1002,.11),(1710,.045)]:
    phase=np.cumsum(f*(.87+.13*p+.002*np.sin(29*t)+.002*noise(t,9,55)))/sr
    y+=a*np.sin(2*np.pi*phase)*p**1.5
emit("sifflet",y*(1-np.exp(-t*10))+.08*noise(t,48,145)*np.exp(-((t-1.8)/.86)**2))
t=span(.43)
emit("piston",(.8*noise(t,42,225)+.27*noise(t,520,5100))*np.exp(-t*13)*(1-np.exp(-t*106))+metal(t,.036,.47)*.34)
t=span(1.09)
emit("impact",metal(t,.03,.35)+metal(t,.114,.77)*.51+noise(t,45,104)*np.exp(-t*6.9)+np.sin(2*np.pi*(44*t+4.4*(1-np.exp(-19*t))))*np.exp(-5*t))
