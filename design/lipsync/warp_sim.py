# -*- coding: utf-8 -*-
"""Port TRUNG THỰC sara_portrait_mesh.dart sang Python + rasterise lưới tam giác.
Kiểm chứng: dựng tư thế NGHỈ phải ra đúng ảnh gốc (code Dart cam kết điều này)."""
import math, numpy as np
from PIL import Image

KCOLS=20; LCOL=5; CCOL=10; RCOL=15
UPSEAM=9; LOSEAM=10; ROWS=17; STRIDE=KCOLS+1

SARA=dict(mouthLeftX=0.416, mouthRightX=0.604, mouthCenterY=0.7215,
          mouthCornerLiftY=0.0210, chinBottomY=0.852, jawBottomLockY=0.93,
          jawCheekRx=0.185, eyeCenterY=0.512, eyeHeightRatio=0.078,
          eyeLeftCx=0.395, eyeRightCx=0.625, eyeWidthRatio=0.135)

def indices():
    out=[]
    def band(rt,rb):
        for c in range(KCOLS):
            tl=rt*STRIDE+c; tr=tl+1; bl=rb*STRIDE+c; br=bl+1
            out.extend([tl,tr,bl, tr,br,bl])
    for r in range(UPSEAM): band(r,r+1)
    for r in range(LOSEAM,ROWS-1): band(r,r+1)
    return np.array(out,dtype=np.int32).reshape(-1,3)

def build(sk, jaw=0.0, rnd=0.0, spr=0.0, press=0.0, bite=0.0, fix=False, size=512.0):
    mL,mR=sk['mouthLeftX'],sk['mouthRightX']
    mCx=(mL+mR)*0.5; mHalf=(mR-mL)*0.5; mW=mR-mL; mCy=sk['mouthCenterY']
    lift=sk['mouthCornerLiftY']
    u=[0.0]*STRIDE
    u[0],u[1],u[2]=0.0,0.13,0.25; u[3],u[4]=mL-0.072,mL-0.030; u[LCOL]=mL
    for c in range(LCOL+1,RCOL):
        f=(c-LCOL)/(RCOL-LCOL)
        if fix: f=0.5-0.5*math.cos(math.pi*f)
        u[c]=mL+mW*f
    u[RCOL]=mR; u[16],u[17],u[18],u[19],u[20]=mR+0.030,mR+0.072,0.75,0.87,1.0

    rawOpen=max(0.0,min(1.0,jaw*(1.0-press)))
    biteSlit=0.17*bite if bite>=0.30 else 0.0
    eff=max(0.0,min(1.0,max(rawOpen,biteSlit)))
    apN=(mW*0.44)*eff
    openBlend=min(1.0,eff*3.2)
    horiz=1.0-0.31*rnd+0.14*spr+0.04*press
    cRelax=lift*min(max(0.65*rnd+0.38*eff-0.22*spr,0.0),0.85)
    eyeCy=sk['eyeCenterY']; eyeH=sk['eyeHeightRatio']; eyeBot=eyeCy+eyeH*0.46
    chinY=sk['chinBottomY']; jawLock=sk['jawBottomLockY']

    pos=np.zeros((ROWS*STRIDE,2)); tex=np.zeros((ROWS*STRIDE,2))
    for c in range(STRIDE):
        uu=u[c]; t=max(-1.0,min(1.0,(uu-mCx)/mHalf)); tSq=t*t
        inM=(c>LCOL) and (c<RCOL)
        pU=0.95 if fix else 1.25; pL=0.82 if fix else 1.08
        eU=((1-tSq)**pU)*(1-0.10*math.exp(-tSq*20.0)) if inM else 0.0
        eL=((1-tSq)**pL) if inM else 0.0
        vSeam=mCy-lift*tSq
        uvInset=(0.0028*openBlend*(1-tSq)) if inM else 0.0
        jawWx=math.exp(-((uu-mCx)/sk['jawCheekRx'])**2*1.65)
        vR=[0.0]*ROWS
        vR[0]=0.0; vR[1]=min(0.22,eyeCy-eyeH*1.65); vR[2]=eyeCy-eyeH*1.05
        vR[3]=eyeCy-eyeH*0.48; vR[4]=eyeCy; vR[5]=eyeBot
        vR[6]=eyeBot+(vSeam-eyeBot)*0.32; vR[7]=eyeBot+(vSeam-eyeBot)*0.62
        vR[8]=eyeBot+(vSeam-eyeBot)*0.85
        vR[UPSEAM]=vSeam-uvInset; vR[LOSEAM]=vSeam+uvInset
        vR[11]=vSeam+(chinY-vSeam)*0.22; vR[12]=vSeam+(chinY-vSeam)*0.52
        vR[13]=vSeam+(chinY-vSeam)*0.82; vR[14]=chinY; vR[15]=jawLock; vR[16]=1.0
        dyU=-0.22*apN*eU; dyL=0.78*apN*eL; chinDrop=0.78*apN
        pressAmt=press if eff<0.08 else 0.0
        biteTuck=0.004*bite if bite>=0.30 else 0.0
        for r in range(ROWS):
            v0=vR[r]; dx=0.0; dy=0.0
            if 7<=r<=14:
                dU=(uu-mCx)/(mW*0.94); dV=(v0-vSeam)/(mW*0.72)
                peri=math.exp(-(dU*dU*0.82+dV*dV*1.12))
                dx+=(uu-mCx)*(horiz-1.0)*peri
                dy+=cRelax*min(1.0,tSq*peri)
                if r==7: dy+=dyU*0.25
                elif r==8: dy+=dyU*0.65+0.0042*pressAmt*eU
                elif r==UPSEAM: dy+=dyU
                elif r==LOSEAM:
                    dy+=dyL-biteTuck*eL
                    if biteTuck>0: dx-=(uu-mCx)*0.06*bite*eL
                elif r==11:
                    dy+=(dyL*0.82 if inM else chinDrop*0.58*jawWx)-0.0050*pressAmt*eL-biteTuck*0.7*eL
                elif r==12: dy+=chinDrop*0.55*jawWx
                elif r==13: dy+=chinDrop*0.46*jawWx
                elif r==14: dy+=chinDrop*0.38*jawWx
                if fix and r in (UPSEAM,LOSEAM,8,11):
                    cW=tSq**1.6
                    lay={8:0.55,UPSEAM:1.0,LOSEAM:1.0,11:0.70}[r]
                    dy+=apN*0.30*eff*cW*lay
                    dx+=-math.copysign(1,t)*mW*(0.085*rnd-0.055*spr+0.030*eff)*cW*lay
            i=r*STRIDE+c
            pos[i]=[min(1.0,max(0.0,uu+dx))*size, min(1.0,max(0.0,v0+dy))*size]
            tex[i]=[uu*size, v0*size]
    return pos,tex


# ---------------- rasterise lưới tam giác (barycentric) ----------------
def render(img, pos, tex, tris, cavity=True):
    src=np.asarray(img.convert('RGB')).astype(np.float32)
    H,W,_=src.shape
    out=np.zeros_like(src); acc=np.zeros((H,W),np.float32)

    if cavity:   # khoang miệng: tô TRƯỚC, lưới phủ lên sau (giống painter)
        up=[pos[UPSEAM*STRIDE+c] for c in range(LCOL,RCOL+1)]
        lo=[pos[LOSEAM*STRIDE+c] for c in range(LCOL,RCOL+1)]
        poly=np.array(up+lo[::-1])
        if (poly[:,1].max()-poly[:,1].min())>0.5:
            from PIL import ImageDraw
            m=Image.new('L',(W,H),0); ImageDraw.Draw(m).polygon([tuple(p) for p in poly],fill=255)
            m=np.asarray(m).astype(np.float32)/255.0
            y0,y1=int(poly[:,1].min()),int(poly[:,1].max())+1
            grad=np.linspace(0,1,max(1,y1-y0))[:,None]
            cav=np.zeros((H,W,3),np.float32)
            top=np.array([0x3A,0x16,0x18],np.float32); bot=np.array([0x56,0x22,0x24],np.float32)
            cav[y0:y1]=top*(1-grad[...,None])+bot*grad[...,None]
            out+=cav*m[...,None]; acc+=m

    for a,b,c in tris:
        P=pos[[a,b,c]]; T=tex[[a,b,c]]
        x0,x1=int(np.floor(P[:,0].min())),int(np.ceil(P[:,0].max()))+1
        y0,y1=int(np.floor(P[:,1].min())),int(np.ceil(P[:,1].max()))+1
        x0,y0=max(0,x0),max(0,y0); x1,y1=min(W,x1),min(H,y1)
        if x1<=x0 or y1<=y0: continue
        yy,xx=np.mgrid[y0:y1,x0:x1]
        d=((P[1,1]-P[2,1])*(P[0,0]-P[2,0])+(P[2,0]-P[1,0])*(P[0,1]-P[2,1]))
        if abs(d)<1e-9: continue
        l1=((P[1,1]-P[2,1])*(xx-P[2,0])+(P[2,0]-P[1,0])*(yy-P[2,1]))/d
        l2=((P[2,1]-P[0,1])*(xx-P[2,0])+(P[0,0]-P[2,0])*(yy-P[2,1]))/d
        l3=1-l1-l2
        m=(l1>=-1e-4)&(l2>=-1e-4)&(l3>=-1e-4)
        if not m.any(): continue
        sx=(l1*T[0,0]+l2*T[1,0]+l3*T[2,0]).clip(0,W-1)
        sy=(l1*T[0,1]+l2*T[1,1]+l3*T[2,1]).clip(0,H-1)
        xi=np.clip(sx.astype(int),0,W-2); yi=np.clip(sy.astype(int),0,H-2)
        fx=(sx-xi)[...,None]; fy=(sy-yi)[...,None]
        s=(src[yi,xi]*(1-fx)*(1-fy)+src[yi,xi+1]*fx*(1-fy)
           +src[yi+1,xi]*(1-fx)*fy+src[yi+1,xi+1]*fx*fy)
        out[yy[m],xx[m]]+=s[m]; acc[yy[m],xx[m]]+=1
    bg=acc<0.5
    res=np.where(bg[...,None], src, out/np.maximum(acc,1e-6)[...,None])
    return Image.fromarray(res.clip(0,255).astype(np.uint8))
