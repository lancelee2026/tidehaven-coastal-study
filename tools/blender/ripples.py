"""Periodic, band-limited wind waves. RG slopes, B height, A capillary foam noise."""
from pathlib import Path
import numpy as np
from PIL import Image
root=Path(__file__).resolve().parents[2]
rng=np.random.default_rng(936);n=512
y,x=np.mgrid[0:n,0:n]*2*np.pi/n
def field(count,low,high):
    z=np.zeros_like(x)
    for i in range(count):
        k=int(rng.integers(low,high));l=int(rng.integers(-high//2,high//2));z+=np.sin(k*x+l*y+rng.uniform(0,2*np.pi))*rng.uniform(.4,1.)/(k*k+l*l)**.38
    return (z-z.mean())/z.std()
z=field(50,2,17)+.25*field(40,17,45);a=field(45,3,28)
def norm(f,s):return np.uint8(np.clip(.5+f*s,0,1)*255)
dx=np.roll(z,-1,1)-np.roll(z,1,1);dy=np.roll(z,-1,0)-np.roll(z,1,0)
Image.fromarray(np.stack([norm(dx,.83),norm(dy,.95),norm(z,.16),norm(a,.17)],axis=-1)).save(root/'web/assets/wind-waves.png')
