import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
import os
F=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..") + "/aventura/interface/fontes/Cinzel.ttf"
W,H=1800,560
def mask_text(txt,size,wght,xy,anchor="mm",spacing=0):
    m=Image.new("L",(W,H),0); d=ImageDraw.Draw(m)
    f=ImageFont.truetype(F,size)
    try: f.set_variation_by_axes([wght])
    except Exception as e: print(e)
    if spacing:
        # letras com espaço extra
        larg=[d.textlength(c,font=f) for c in txt]; tot=sum(larg)+spacing*(len(txt)-1)
        x=xy[0]-tot/2
        for c,l in zip(txt,larg):
            d.text((x,xy[1]),c,font=f,fill=255,anchor="lm"); x+=l+spacing
    else:
        d.text(xy,txt,font=f,fill=255,anchor=anchor)
    return np.array(m).astype(np.float32)/255
t=mask_text("SOULGATE",250,800,(W/2,240),spacing=14)
ys,xs=np.where(t>0.5); y0,y1=ys.min(),ys.max(); x0,x1=xs.min(),xs.max()
# divisor: linhas finas + losango
div=np.zeros((H,W),np.float32)
cy=y1+58
cv2.line(div,(int(x0+40),cy),(int(W/2-46),cy),1.0,3,cv2.LINE_AA)
cv2.line(div,(int(W/2+46),cy),(int(x1-40),cy),1.0,3,cv2.LINE_AA)
for s,th in ((22,-1),):
    pts=np.array([[W/2,cy-s],[W/2+s,cy],[W/2,cy+s],[W/2-s,cy]],np.int32)
    cv2.fillPoly(div,[pts],1.0,cv2.LINE_AA)
for dx in (-34,34):
    pts=np.array([[W/2+dx,cy-8],[W/2+dx+8,cy],[W/2+dx,cy+8],[W/2+dx-8,cy]],np.int32)
    cv2.fillPoly(div,[pts],1.0,cv2.LINE_AA)
for xx in (x0+40,x1-40):
    cv2.circle(div,(int(xx),cy),6,1.0,-1,cv2.LINE_AA)
forma=np.maximum(t,div)
# ouro em degradê vertical por letra, com faixa de brilho
yy=np.linspace(0,1,H)[:,None]*np.ones((1,W))
tt=np.clip((yy*H-y0)/(y1-y0),0,1)
c_top=np.array([255,246,205]); c_mid=np.array([246,200,110]); c_bot=np.array([176,108,40])
ouro=np.where(tt[...,None]<0.5, c_top+(c_mid-c_top)*(tt[...,None]/0.5), c_mid+(c_bot-c_mid)*((tt[...,None]-0.5)/0.5))
brilho=np.exp(-((tt-0.47)/0.035)**2)[...,None]*np.array([60,50,30])
ouro=np.clip(ouro+brilho,0,255)
ouro=np.where((div>t)[...,None], np.array([238,196,120]), ouro)
# contornos
k=lambda r: cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*r+1,2*r+1))
c1=cv2.dilate(forma,k(5)); c2=cv2.dilate(forma,k(10))
c1=cv2.GaussianBlur(c1,(0,0),0.8); c2=cv2.GaussianBlur(c2,(0,0),1.2)
brilho_ext=cv2.GaussianBlur(forma,(0,0),26)*1.6
# bisel: luz em cima de cada letra
dy=cv2.GaussianBlur(forma,(0,0),2.5); gy=np.zeros_like(dy); gy[1:]=dy[1:]-dy[:-1]
bisel=np.clip(gy*6,-1,1)
ouro=np.clip(ouro*(1+bisel[...,None]*0.25),0,255)
rgb=np.zeros((H,W,3)); a=np.zeros((H,W))
def compor(cor,alfa):
    global rgb,a
    cor=np.broadcast_to(np.array(cor,dtype=np.float64),(H,W,3)) if np.ndim(cor)==1 else cor
    na=alfa+a*(1-alfa)
    rgb=np.where(na[...,None]>0,(cor*alfa[...,None]+rgb*a[...,None]*(1-alfa[...,None]))/np.maximum(na,1e-6)[...,None],rgb)
    a=na
compor([255,150,60],np.clip(brilho_ext,0,1)*0.45)
compor([30,16,8],np.clip(c2,0,1)*0.85)
compor([120,72,28],np.clip(c1,0,1))
compor(ouro,np.clip(forma,0,1))
img=np.dstack([rgb,a*255]).astype(np.uint8)
yb=np.where(a>0.02)[0]; xb=np.where(a.max(0)>0.02)[0]
img=img[max(yb.min()-10,0):yb.max()+10, max(xb.min()-10,0):xb.max()+10]
Image.fromarray(img,"RGBA").save("logo_soulgate.png")
print(img.shape)
