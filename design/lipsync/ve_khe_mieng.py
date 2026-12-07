# -*- coding: utf-8 -*-
"""Vẽ khe miệng HIỆN TẠI vs ĐỀ XUẤT chồng lên mặt Sara thật."""
import math
from PIL import Image, ImageDraw, ImageFont

mLeft, mRight, mCy, cornerLift = 0.416, 0.604, 0.7215, 0.0210
mCx, mHalfW, mWidth = (mLeft+mRight)/2, (mRight-mLeft)/2, mRight-mLeft
LCOL, RCOL, PX = 5, 15, 512.0

def cols(fix):
    u=[0.0]*21
    for c in range(LCOL, RCOL+1):
        frac=(c-LCOL)/(RCOL-LCOL)
        if fix: frac = 0.5-0.5*math.cos(math.pi*frac)   # dồn cột về hai khóe
        u[c]=mLeft+mWidth*frac
    return u

def seam(jaw, rnd=0.0, spr=0.0, fix=False):
    U=cols(fix); apN=(mWidth*0.44)*jaw
    horiz=1.0-0.31*rnd+0.14*spr
    cRelax=cornerLift*min(max(0.65*rnd+0.38*jaw-0.22*spr,0.0),0.85)
    up=[];lo=[]
    for c in range(LCOL,RCOL+1):
        u=U[c]; t=max(-1,min(1,(u-mCx)/mHalfW)); tSq=t*t
        inM=(c>LCOL) and (c<RCOL)
        eU=(1-tSq)**(0.95 if fix else 1.25)*(1-0.10*math.exp(-tSq*20.0)) if inM else 0.0
        eL=(1-tSq)**(0.82 if fix else 1.08) if inM else 0.0
        vS=mCy-cornerLift*tSq
        yU=vS-0.22*apN*eU; yL=vS+0.78*apN*eL
        g=math.exp(-((u-mCx)/(mWidth*0.94))**2*0.82)
        dx=(u-mCx)*(horiz-1.0)*g
        yU+=cRelax*tSq*g; yL+=cRelax*tSq*g
        if fix:
            cW=tSq**1.6
            dC=apN*0.30*jaw*cW                       # khóe TRÔI XUỐNG cùng hàm
            dx+= -math.copysign(1,t)*mWidth*(0.085*rnd-0.055*spr+0.030*jaw)*cW
            yU+=dC; yL+=dC
        up.append(((u+dx)*PX,yU*PX)); lo.append(((u+dx)*PX,yL*PX))
    return up,lo

sara=Image.open('assets/icons/mascot_sara_bodhi_girl.webp').convert('RGB')
X0,Y0,X1,Y1,Z = 185,330,340,420,6
def panel(jaw,rnd,spr,fix,title):
    im=sara.crop((X0,Y0,X1,Y1)).resize(((X1-X0)*Z,(Y1-Y0)*Z),Image.LANCZOS)
    d=ImageDraw.Draw(im)
    up,lo=seam(jaw,rnd,spr,fix)
    f=lambda p:((p[0]-X0)*Z,(p[1]-Y0)*Z)
    d.line([f(p) for p in up],fill=(90,230,255),width=3,joint='curve')
    d.line([f(p) for p in lo],fill=(255,170,60),width=3,joint='curve')
    for p in (up[0],up[-1]):
        x,y=f(p); d.ellipse([x-7,y-7,x+7,y+7],outline=(255,70,70),width=3)
    try: fo=ImageFont.truetype('assets/fonts/noto_serif/NotoSerif-Regular.ttf',22)
    except: fo=None
    d.text((10,8),title,fill=(255,255,255),font=fo)
    return im

rows=[('Hiện tại · AA (há to)',0),('Đề xuất · AA (há to)',1)]
cases=[(1.0,0.0,0.0,'AA há to'),(0.55,0.95,0.0,'OH chu môi'),(0.35,0.0,0.95,'EE bè môi')]
W=(X1-X0)*Z; H=(Y1-Y0)*Z
sheet=Image.new('RGB',(W*3+40,H*2+60),(8,10,18))
dd=ImageDraw.Draw(sheet)
try: fo=ImageFont.truetype('assets/fonts/noto_serif/NotoSerif-Regular.ttf',20)
except: fo=None
for j,(jaw,rnd,spr,nm) in enumerate(cases):
    for i,fix in enumerate([False,True]):
        sheet.paste(panel(jaw,rnd,spr,fix,nm),(j*(W+15)+10, i*(H+25)+30))
dd.text((10,6),'HÀNG TRÊN: code hiện tại   —   HÀNG DƯỚI: đề xuất (vòng đỏ = khóe miệng)',fill=(220,230,245),font=fo)
sheet.save('design/lipsync/so_sanh_khe_mieng.webp','WEBP',quality=92,method=6)
print('✓ design/lipsync/so_sanh_khe_mieng.webp')
