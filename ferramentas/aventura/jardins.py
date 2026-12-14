"""Arte de Arinar. Na raiz rode python ferramentas/aventura/jardins.py e
godot --headless -s ferramentas/aventura/gravar_jardins.gd. Requer numpy e Pillow."""
import json, random, struct
from math import sin, cos, pi, tau, sqrt
from pathlib import Path
import numpy as np
from PIL import Image

rng=random.Random(221)
R=rng.uniform
V=lambda *p:np.array(p,dtype=float)
up=V(0,1,0)
def dirx(a): return V(cos(a),0,sin(a))
def unit(v): return v/np.linalg.norm(v)
def rgb(s): return np.frombuffer(bytes.fromhex(s),np.uint8)/255.
dados=json.loads(Path('aventura/dados/arinar.json').read_text())
out=open('jardins.tmp','wb')
verts=[]
faces=[]

def batch(name):
    # Normais ponderadas, índices no sentido horário do Godot.
    a=np.array(verts)
    f=np.array(faces,dtype='<i4')
    xyz=a[:,:3]
    n=np.zeros_like(xyz)
    p,q,r=xyz[f].transpose(1,0,2)
    face=np.cross(q-p,r-p)
    for i in range(3): np.add.at(n,f[:,i],face)
    n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-10)
    assert np.min(np.linalg.norm(n,axis=1))>.9
    out.write(struct.pack('<32sII',name.encode(),len(a),len(f)))
    for arr in [xyz,n,np.clip(a[:,3:],0,1)]: out.write(arr.astype('<f4').tobytes())
    out.write(f[:,::-1].tobytes())
    print(name,len(f))
    verts.clear();faces.clear()

def face(points,c):
    i=len(verts)
    for p in points: verts.append((*p,*c,1))
    for j in range(2,len(points)): faces.append((i,i+j-1,i+j))

def stem(a,b,r,s,c,k=7):
    z=unit(b-a)
    x=unit(np.cross(z,up if abs(z[1])<.95 else V(1,0,0)))
    y=np.cross(z,x)
    u=[cos(t*tau/k)*x+sin(t*tau/k)*y for t in range(k)]
    i=len(verts)
    for j,v in enumerate(u):
        w=i+2*j; h=i+2*((j+1)%k)
        col=c*(.91+.09*cos(j*tau/k))
        verts.extend([(*(a+r*v),*col,1),(*(b+s*v),*col,1)])
        faces.extend([(w,h,w+1),(h,h+1,w+1)])
    face([b+s*v for v in u],c*1.08)
    face([a+r*v for v in reversed(u)],c*.75)

def ball(o,size,c,k=6,l=4,jitter=.08):
    i=len(verts)
    verts.append((*(o-up*size[1]),*(c*.60),1))
    for j in range(1,l):
        h=pi*(j/l-.5)
        for m in range(k):
            p=dirx(tau*(m+.5*(j%2))/k)*cos(h)+up*sin(h)
            verts.append((*(o+p*size*R(1-jitter,1+jitter)),*(c*(.94+.23*p[1])*R(.94,1.06)),1))
    top=len(verts)
    verts.append((*(o+up*size[1]),*(c*1.16),1))
    for m in range(k):
        a=i+1+m; b=i+1+(m+1)%k
        faces.append((i,a,b))
        for j in range(l-2):
            faces.extend([(a,a+k,b),(b,a+k,b+k)])
            a+=k;b+=k
        faces.append((top,b,a))

def ring(o,x,y,r,w,c,k=32,phase=0):
    for i in range(k):
        a,b=[o+r*(x*cos(t)+y*sin(t)) for t in [phase+tau*i/k,phase+tau*(i+1)/k]]
        stem(a,b,w,w,c,6)

bark=rgb('674039')
gold=rgb('e3ab55')
pine=rgb('195361')
jade=rgb('65ffed')
O=V(58,14.5,62)
for r,y,w,c in [(3.414,.17,.085,pine),(3.42,.61,.046,gold),(3.21,.756,.018,gold),(1.51,1.63,.055,gold),(1.52,1.84,.035,gold),(.38,2.46,.07,gold),(.47,2.72,.075,gold)]:
    ring(O+y*up,dirx(0),dirx(pi/2),r,w,c,8,pi/8)
for i in range(8):
    d=dirx(i*pi/4); x=np.cross(up,d)
    p=O+d*3.16+up*.395
    for off,w,h,c in [(0,.32,.30,gold),(.022,.262,.255,pine),(.044,.108,.177,jade)]:
        a=p+d*off
        face([a+x*w,a+up*h,a-x*w,a-up*h],c)
    p=O+up*2.6+d*.32
    t=p+d*.37+.22*up
    stem(p,t,.095,.065,gold)
    stem(t,t+.32*up+.09*d,.077,.009,gold)
batch('Ourivesaria')
# Dois aros inclinados e gotas de cristal
for j in [-1,1]:
    x=dirx(j*.78)
    ring(V(0,0,0),x,up,.86,.033,gold,36)
    for i in [-1,1]:
        ball(x*i*.86,V(.087,.135,.087),jade)
batch('Orbitas')
for i in range(6):
    a,b=[dirx(t*pi/3)*.32 for t in [i,i+1]]
    face([a,.64*up,b],rgb(['65fff3','24c9d8','d3fff7'][i%3]))
    face([a,b,-.59*up],rgb(['1380b4','47e4ef','22a2c1'][i%3]))
batch('Alma')
# Copa assimétrica em patamares com ramificação em leque
for tree in range(2):
    root=V(0,0,0)
    p=V(.28,1.45,.12); q=V(-.23,3.15,.25); t=V(.48,5.08,.05)
    for a,b,r,s in [(root-.25*up,p,.65,.44),(p-.14*up,q,.46,.39),(q-.18*up,t,.38,.29)]:
        stem(a,b,r,s,bark,10)
    for i in range(8):
        d=dirx(i*pi/4)
        stem(d*1.15-.12*up,p*.54,.13,.32,bark)
    buds=[]
    for i in range(11):
        a=i*2.4+tree
        d=dirx(a)
        h=4.6+.37*i+R(-.22,.22)
        base=q-.3*up if i<5 else t-.4*up
        knee=d*R(.95,1.85)+up*(h-1.15)
        end=d*(4.0-.024*i*i)+up*h
        stem(base,knee,.235,.15,bark)
        stem(knee,end,.161,.063,bark)
        for j in [-1,1]:
            tip=end+dirx(a+1.56*j)*R(.7,1.45)+up*R(.18,.84)
            stem(.64*knee+.36*end,tip,.109,.028,bark,5)
            buds.append(tip)
        buds.append(end)
    batch('Ramos'+str(tree))
    for o in buds:
        col=rgb(rng.choice(['ed8394','ffb0a5','f68b9f','ffaaba'] if tree==0 else ['589340','89b740','98c556','69a645']))
        ball(o,V(1.83,1.08,1.63),col,9,5,.24)
        for i in range(9):
            d=dirx(i*2.4)
            a=o+d*R(1.03,1.86)+up*R(-.52,.66)
            ball(a,V(.74,.55,.71)*R(.59,1.2),col*R(.89,1.17),6,3,.26)
            for j in range(4):
                b=a+d*R(.42,.95)+up*R(-.61,.65)
                u=dirx(R(0,tau))*.185
                v=up*R(.075,.2)+d*.094
                face([b+u,b+v,b-u,b-v],col*R(.84,1.34))
    batch('Copa'+str(tree))
def box(p,x,y,z,c):
    for a,b,d in [(x,y,z),(y,z,x),(z,x,y)]:
        for sign in [-1,1]:
            m=p+sign*a; w=b*sign
            face([m-w-d,m+w-d,m+w+d,m-w+d],c)

for i,(xx,zz,yy) in enumerate(dados['barracas']):
    o=V(xx,yy,zz)
    d=unit(O-o); x=np.cross(up,d)
    col=rgb(['b94031','236b7b','28786e','b74332'][i])
    # Toldo listrado com friso dourado e recortes
    for j in range(9):
        a=o+x*((j-4.5)*.216)
        u=x*.216
        c=col if j%2==0 else rgb('ffe2a3')
        b=a+2.68*up
        for side in [-1,1]:
            t=a+d*.69*side+up*2.29
            face([b,b+u,t+u,t],c)
            face([t,t+u,t+u-.16*up,t+.5*u-.235*up,t-.16*up],c*.93)
            face([t-.113*up,t+u-.113*up,t+u-.133*up,t-.133*up],gold)
    for j in [-1,0,1]:
        p=o+x*.51*j+up*.89+d*.055
        box(p,x*.247,up*.071,d*.32,rgb('9a552b'))
        box(p+d*.321,x*.238,up*.013,d*.009,gold)
        fruit=rgb(['da3b24','ef9b21','8cb331','715195','ffcf65','b71e39'][i+j+1])
        for s in range(3):
            for t in range(4):
                a=p+d*(t-1.5)*.136+x*(s-1)*.151+up*.109
                ball(a,V(.083,.089,.08),fruit*R(.84,1.15),5,3)
                face([a+.07*up,a+.11*up+.08*x,a+.088*up+.05*d],rgb('63933a'))
        for s in [-1,1]:
            ball(p+.2*up+x*.07*s,V(.091,.088,.092),fruit,6,3)
batch('Feira')

def garden(o,x,length,color):
    d=np.cross(x,up)
    for i in range(int(length*3.5)):
        p=o+x*R(-.5,.5)*length+d*R(-.13,.13)
        ball(p,V(.37,.37,.36)*R(.8,1.3),rgb(rng.choice(['397441','558735','236549'])),6,3,.2)
        for j in range(5):
            a=p+dirx(j*2.4)*R(.18,.37)+up*R(.17,.34)
            ball(a,V(.109,.096,.11)*R(.6,1.23),color if j else rgb('ffdf69'),5,2)
for idx,door in enumerate(dados['portas'][:8]):
    o=V(door['x'],door['y'],door['z'])
    d=V(door['nx'],0,door['nz']); x=np.cross(up,d)
    for j in [-1,1]:
        p=o+x*j*1.94+d*.19
        col=rgb(['f4564e','fff1ca','ec71a1'][idx%3])
        garden(p+.21*up,x,1.39,col)
        for m in range(5):
            w=p+x*(m-2)*.24
            for z in range(int(R(3,11))):
                a=w+up*(3.03-z*.225)+x*.09*sin(z)
                ball(a,V(.275,.264,.225)*R(.76,1.13),rgb(rng.choice(['588f34','418442','307145'])),5,3,.14)
                if R(0,1)<.38: ball(a+.19*d,V(.098,.09,.1),col,5,2)
        # Estandartes altos de linho, com losango e estrela
        if idx in [0,1,2,5]:
            t=p+up*(6.1 if idx!=0 else 7.9)+d*.22
            stem(t-.69*x,t+.69*x,.047,.047,gold)
            for off,width,h,c in [(0,.555,2.66,gold),(.019,.49,2.55,pine if idx!=2 else rgb('992c33'))]:
                a=t+d*off
                face([a-x*width,a-x*width-2.08*up,a-up*h,a+x*width-2.08*up,a+x*width],c)
            a=t+d*.04-up*1.15
            for j2 in range(4):
                u,v=[x*cos(k*pi/2)+up*sin(k*pi/2) for k in [j2,j2+1]]
                face([a+.08*u,a+.38*u,a+.139*(u+v)],gold)
                face([a+.38*u,a+.08*u,a+.139*(u-v)],gold)
    batch('Fachada'+str(idx))
for j in [-1,1]:
    a,b=V(48.7,14.5,51.8),V(39.9,22,42.3)
    side=unit(np.cross(b-a,up))*j
    for i in range(13):
        p=a+(b-a)*(i/13)+side*2.58
        garden(p+.33*up,unit(b-a),1,rgb('fff0c2') if i%3 else rgb('f37570'))
    for i in [0,4,8,12]:
        p=a+(b-a)*(i/13)+side*2.59
        stem(p,p+1.85*up,.089,.058,bark)
        stem(p+1.6*up,p+1.68*up,.21,.21,gold)
        stem(p+1.68*up,p+2.09*up,.166,.19,rgb('ffe48c'))
        stem(p+2.09*up,p+2.32*up,.274,.04,pine)
        ball(p+2.34*up,V(.068,.09,.068),gold)
batch('Escadaria')
out.close()
