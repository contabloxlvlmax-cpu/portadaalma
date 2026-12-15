"""Mosaico de calcário, ardósia e latão. Coordenadas em metros na praça."""
import numpy as np
from PIL import Image
from pathlib import Path
from math import pi

def noise(n):
    img=Image.fromarray(rng.normal(size=(n,n)).astype('f'))
    return np.asarray(img.resize((size,size),Image.Resampling.BICUBIC))
def paint(mask,rgb):
    stone[mask]=rgb

size=1536
rng=np.random.default_rng(62)
z,x=np.mgrid[:size,:size].astype('f')*24/size-12.
r=np.hypot(x,z)
a=np.arctan2(z,x)
v=noise(31)*.008+noise(205)*.006
rad=r+v
row=np.floor(rad/.56)
count=np.maximum(1,np.round((row+.5)*.64))*8
u=a/np.pi*.5*count+row*.47+v
j=np.floor(u)
f=np.sin(251.38*j+82.15*row)*.5+np.sin(141.35*j+row)*.5
stone=np.empty((size,size,3),'f')
stone[:]=[189,171,144]
stone+=f[:,:,None]*[14,15,17]
slate=[60,97,102]
gold=[224,170,82]
for mid,w in [(3.81,.26),(5.58,.27),(8.95,.32)]:
    s=np.abs(rad-mid)
    paint(s<w,slate)
    paint((s<w)&(s>w-.058),gold)
    paint((s<w-.08)&(np.abs(((a/pi*32+.5)%1)-.5)*.36+s<.121),[255,219,143])
# Rosa de oito pontas, com lados em baixo-relevo
angle=(a+pi/8)%(pi/4)-pi/8
h=rad*np.cos(angle)
b=np.abs(rad*np.sin(angle))
width=np.minimum((h-3.84)*.44,(8.57-h)*.245)
paint(b<width,[75,82,80])
paint(b<width-.055,[233,207,155])
paint((b<width-.055)&(angle<0),[190,148,98])
paint(b<width-.164,slate)
paint((b<width-.164)&(angle<0),[88,139,135])
paint((b*2.65+abs(h-5.6))<.58,gold)
# Juntas irregulares, contorno de luz e oclusão junto às estruturas
edge=np.minimum(abs((rad/.56+.5)%1-.5)*.56,abs((u+.5)%1-.5)*.73)
lum=np.interp(edge,[0,.009,.018,.034,.07],[.54,.72,.96,1.043,1])
lum*=1+noise(8)*.035+noise(49)*.025+noise(232)*.017+noise(1100)*.014
octo=np.maximum(np.maximum(abs(x),abs(z)),(abs(x)+abs(z))*.7071)
lum*=1-.47*np.exp(-np.maximum(0,octo-3.14)*3.3)
for xx,zz in [(7.045,4.933),(-7.045,4.933),(7.045,-4.933),(-7.045,-4.933),(-5.1,-10.35),(6.3,-10.1),(-11.8,4.7),(9.4,7.7)]:
    dist=np.hypot(x-xx,z-zz)
    lum*=1-.44*np.exp(-dist**2/1.1)
im=Image.fromarray(np.clip(stone*lum[:,:,None],0,255).astype('uint8'))
im.save('aventura/texturas/rosa.png')
