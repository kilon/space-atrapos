#!/usr/bin/env python3
"""sheet.py DIR OUT.png names... - renders side by side (h=900)"""
import sys
from PIL import Image
d,o,n=sys.argv[1],sys.argv[2],sys.argv[3:]
ims=[Image.open(f"{d}/{x}.png").convert("RGB") for x in n]
h=1000; ims=[i.resize((int(i.width*h/i.height),h),Image.LANCZOS) for i in ims]
W=Image.new("RGB",(sum(i.width for i in ims),h)); x=0
for i in ims: W.paste(i,(x,0)); x+=i.width
W.save(o)
