"""Gera GLBs independentes para Arinar. Mantém esqueleto, animações e originais."""
import json, struct
from pathlib import Path
import numpy as np
from math import tau,cos,sin

def color(code):
    return np.array(list(bytes.fromhex(code)))/255
gold=color('efb854')
leather=color('603628')
def loft(rows,colors,bone,k=14):
    # Perfil de revolução elíptico: altura, raios, centro, queda do tecido à frente
    def pt(r,t):
        y,w,d,x,z,drop=r
        return np.array([x+w*cos(t),y-drop*max(0,sin(t))**4,z+d*sin(t)])
    for i,(a,b) in enumerate(zip(rows,rows[1:])):
        for s in range(k):
            u,v=tau*s/k,tau*(s+1)/k
            p,q,r,t=pt(a,u),pt(b,u),pt(b,v),pt(a,v)
            for m,n,o in [(p,q,r),(p,r,t)]:
                normal=np.cross(n-m,o-m)
                normal/=np.linalg.norm(normal)
                for pos in [m,n,o]:
                    extra.append((pos,normal,[bone,0,0,0],[1,0,0,0],[*colors[i],1]))

def piece(y,x,z,w,h,d,c,bone):
    loft([(y+h*a,w*b,d*b,x,z,0) for a,b in [(-1,.1),(-.58,1),(.58,1),(1,.1)]],[c*.76,c,c*1.08],bone,8)

def make(f):
    global extra
    extra=[]
    path=Path('modelos/moradores/npc_'+f+'.glb')
    b=path.read_bytes()
    n=struct.unpack_from('<I',b,12)[0]
    j=json.loads(b[20:20+n])
    raw=b[28+n:]
    assert [j['nodes'][i]['name'] for i in [0,3,4,9,13]]==['Hips','Spine2','Neck','LeftForeArm','RightForeArm']
    col=color(dict(roderic='962f28',clone='215777',edgar='932d37',ilma='703962',dalva='28877a',anita='bf4251',nina='2d7890',zefa='824368',anselmo='8c4333',boris='366b54',tonho='997139',cardo='375c82',carlota='604284')[f])
    skin=color('b7dfe1' if f=='clone' else 'd48c62')
    piece(1.486,0,0,.081,.119,.078,skin,4)
    # Cachecol com debrum de latão e fecho de esmalte.
    loft([(y,w,d,0,0,h) for y,w,d,h in [(1.375,.261,.183,.108),(1.391,.268,.188,.105),(1.432,.21,.159,.067),(1.446,.17,.134,.05),(1.493,.128,.117,.029),(1.487,.081,.077,.015)]],[gold,col*.86,col*.67,col,col*.78],3)
    piece(1.351,.067,.169,.043,.055,.021,gold,3)
    piece(1.351,.067,.188,.026,.033,.012,color('50d6c9'),3)
    if f not in ['boris','anselmo','roderic','tonho']:
        wide=f in ['dalva','zefa','carlota']
        loft([(y,w,d+(.02 if wide else 0),0,0,0) for y,w,d in [(.854,.258,.201),(.916,.249,.197),(.934,.246,.199),(.997,.228,.188),(1.01,.226,.187),(1.081,.218,.179),(1.165,.213,.166)]],[col*.74,gold,leather,gold,leather,col*.65],1,20)
        z=.215 if wide else .195
        piece(.969,0,z,.056,.054,.014,gold,1)
        piece(.97,0,z+.013,.034,.028,.008,leather,1)
        piece(.929,-.223,.112,.075,.098,.058,leather,0)
        piece(.963,-.226,.14,.079,.046,.047,color('955739'),0)
        piece(.953,-.226,.188,.014,.014,.01,gold,0)
    for s,bone in [(1,9),(-1,13)]:
        loft([(y,r,r,s*x,z,0) for y,r,x,z in [(.856,.052,.464,.036),(.903,.081,.458,.024),(.921,.082,.457,.023),(.978,.083,.439,.008),(.996,.097,.427,.005),(1.022,.094,.416,0),(1.137,.072,.36,-.02)]],[leather,gold,leather,gold,col,col*.83],bone,10)
    # Reempacota apenas os atributos de vértices. Preserva o bloco de animações.
    buff=bytearray()
    for i,view in enumerate(j['bufferViews']):
        block=raw[view['byteOffset']:view['byteOffset']+view['byteLength']]
        if i<5:
            acc=j['accessors'][i]
            dt='B' if i==2 else '<f4'
            a=np.frombuffer(block,dt).reshape(acc['count'],-1).copy()
            if i==0:
                base=a.copy()
                head=np.clip((a[:,1]-1.46)/.12,0,1)
                a[:,0]*=1-.163*head
                a[:,2]*=1-.112*head
                a[:,1]-=.038*np.maximum(0,a[:,1]-1.46)
            if i==4:
                # Dobras de luz e barra bordada das saias.
                x,y,z=base.T
                a[:,:3]*=(.96+.049*np.cos(16*np.arctan2(z,x))*np.clip((.93-y)*3,0,1))[:,None]
                a[:,:3]=np.clip(a[:,:3],0,1)
            a=np.vstack((a,np.array([v[i] for v in extra],dtype=dt)))
            acc['count']=len(a)
            if i==0:
                acc['min']=a.min(0).tolist()
                acc['max']=a.max(0).tolist()
            block=a.tobytes()
        view.update(byteOffset=len(buff),byteLength=len(block))
        buff.extend(block)
        buff.extend(bytes(-len(buff)%4))
    j['buffers'][0]['byteLength']=len(buff)
    meta=json.dumps(j,separators=(',',':')).encode()
    meta+=b' '*(-len(meta)%4)
    header=struct.pack('<4sIII4s',b'glTF',2,28+len(meta)+len(buff),len(meta),b'JSON')
    Path('aventura/modelos/trajes',path.name).write_bytes(header+meta+struct.pack('<I4s',len(buff),b'BIN\0')+buff)
for npc in json.loads(Path('data/moradores.json').read_text())['moradores']:
    make(Path(npc['modelo']).stem[4:])
