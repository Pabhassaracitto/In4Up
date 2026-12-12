"""Prepare approved design masters (Pillow + NumPy + SciPy; offline only).

Inputs are owner-selected masters under brand/chatbot-concepts, not bundled
with the app. Keep the normalized 512px UV canvas: landmark coordinates are
measured against this framing, not an auto-cropped bounding box.
"""
from PIL import Image,ImageDraw,ImageFilter
import numpy as np
from scipy import ndimage as nd
from pathlib import Path
root=Path(__file__).resolve().parents[2]
for name in ['sara-complete-bust','jade-lotus-leaf-body','in4up-fish-tail','mitta-bust-source']:
 source = 'revision-mitta-bust' if name=='mitta-bust-source' else f'revision-{name}'
 im=Image.open(root/f'brand/chatbot-concepts/{source}.png').convert('RGB')
 a=np.asarray(im).astype(float)
 # Connected neutral background only: protect interior ivory/skin highlights.
 chroma=a.max(2)-a.min(2)
 if name=='mitta-bust-source': candidate=(a[:,:,0]>a[:,:,1]+35)&(a[:,:,2]>a[:,:,1]+35)
 elif name=='sara-complete-bust': candidate=chroma<22
 elif name=='jade-lotus-leaf-body': candidate=(chroma<21)&(a.min(2)>201)
 else: candidate=(chroma<20)&(a.min(2)>229)
 if name=='jade-lotus-leaf-body':
  yy,xx=np.indices(candidate.shape);hh,ww=candidate.shape
  # Explicit foreground seed protects near-white porcelain contiguous with
  # pale checker pixels at the hair/face border. Not a global white-key.
  face=((xx/ww-.5)/.245)**2+((yy/hh-.53)/.215)**2<1
  protected=Image.new('1',(ww,hh));d=ImageDraw.Draw(protected)
  d.polygon([(int(x*ww),int(y*hh)) for x,y in [(.275,.55),(.725,.55),(.723,.625),(.705,.68),(.71,.735),(.61,.77),(.39,.77),(.29,.735),(.295,.68),(.277,.625)]],fill=1)
  candidate &= ~(face|np.array(protected))
 seed=np.zeros(candidate.shape,bool);seed[[0,-1],:]=True;seed[:,[0,-1]]=True
 bg=nd.binary_propagation(seed&candidate,mask=candidate)
 if name=='mitta-bust-source':
  black=a.max(2)<8
  bg=candidate|nd.binary_propagation(seed&black,mask=black)
 fg=~bg
 # Remove isolated background specks, preserve a single complete silhouette.
 labels,n=nd.label(fg); sizes=np.bincount(labels.ravel());sizes[0]=0
 fg=labels==sizes.argmax()
 if name=='mitta-bust-source': fg=nd.binary_erosion(fg,iterations=1)
 alpha=Image.fromarray((fg*255).astype('uint8')).filter(ImageFilter.GaussianBlur(.45 if name=='mitta-bust-source' else .65))
 rgba=im.convert('RGBA');rgba.putalpha(alpha)
 # Same 512 square framing for all assets and UV landmarks; no auto crop.
 rgba=rgba.resize((512,512),Image.Resampling.LANCZOS)
 rgba.save(root/f'brand/chatbot-concepts/production-{name}.png')
 print(name, rgba.getchannel('A').getbbox())

# Split the approved fish into an opaque torso/face and a rear fin. Both
# textures retain the identical UV square. The tiny root overlap sits behind
# the torso and prevents a transparent crack while the tail rotates.
fish=Image.open(root/'brand/chatbot-concepts/production-in4up-fish-tail.png')
mask=Image.new('L',(512,512));d=ImageDraw.Draw(mask)
d.polygon([(370,300),(512,300),(512,512),(365,512),(365,450),(374,420),(357,407),(357,378)], fill=255)
f=np.array(fish);a=f[:,:,3].copy();m=np.array(mask)>0
body=f.copy();tail=f.copy()
body[:,:,3]=np.where(nd.binary_erosion(m,iterations=3),0,a)
tail[:,:,3]=np.where(m,a,0)
# Recenter the face, not the whole silhouette (the tail is asymmetric).
scale=.9;tx=.5-scale*(220/512);ty=.03
for name,img in [('in4up-fish',f),('in4up-fish-body',body),('in4up-fish-tail',tail)]:
 out=Image.fromarray(img).transform((512,512),Image.Transform.AFFINE,
   (1/scale,0,-tx*512/scale,0,1/scale,-ty*512/scale),Image.Resampling.BICUBIC)
 out.save(root/f'assets/icons/mascot_{name.replace("-","_")}.webp',quality=95,method=6)
 out.save(root/f'brand/chatbot-concepts/production-{name}-final.png')
for source,target in [('sara-complete-bust','sara_bodhi_girl'),('jade-lotus-leaf-body','lotus_boy_origin'),('mitta-bust-source','bodhi_boy_headset')]:
 im=Image.open(root/f'brand/chatbot-concepts/production-{source}.png')
 im.save(root/f'assets/icons/mascot_{target}.webp',quality=95,method=6)
