"""TEMPORARY: contact sheet. usage: sheet.py out.png label=path [label=path ...] [--w 640]"""
import sys
from PIL import Image, ImageDraw
args=[a for a in sys.argv[2:] if not a.startswith('--')]
W=640
COLS=None
for a in sys.argv:
    if a.startswith("--cols="): COLS=int(a[7:])
if any(a.startswith("--w=") for a in sys.argv): W=int([a for a in sys.argv if a.startswith("--w=")][0][4:])
items=[a.split('=',1) for a in args]
ims=[]
for lab,p in items:
    im=Image.open(p).convert('RGB'); h=int(im.height*W/im.width); ims.append((lab,im.resize((W,h),Image.NEAREST)))
cols=COLS or min(3,len(ims)); rows=(len(ims)+cols-1)//cols; H=max(i.height for _,i in ims)+16
sh=Image.new('RGB',(cols*W,rows*H),(30,30,30)); d=ImageDraw.Draw(sh)
for k,(lab,im) in enumerate(ims):
    x=(k%cols)*W; y=(k//cols)*H; sh.paste(im,(x,y+16)); d.text((x+4,y+2),lab,fill=(255,255,255))
sh.save(sys.argv[1]); print(sh.size)
