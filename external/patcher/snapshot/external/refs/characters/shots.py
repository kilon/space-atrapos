#!/usr/bin/env python3
"""shots.py ID OUTDIR [set...]  - renders a character in the bot window. sets: body head parts clips (all by default)."""
import sys,os,json,subprocess
H=os.path.dirname(os.path.abspath(__file__)); R=os.path.abspath(H+"/../../..")
ID=sys.argv[1]; del sys.argv[1]; out=os.path.abspath(sys.argv[1]); os.makedirs(out,exist_ok=True); sets=sys.argv[2:] or ["body","head","parts"]
T=float(os.environ.get("TALL","2.35")); C=[0,1.08+(T-2.35)/2,0]; S=[]
def s(n,**k): S.append(dict(name=n,**k))
if "body" in sets:
    for n,az in (("front",0),("left",90),("back",180),("f34",35),("b34",-145)): s(n,az=az,at=C,size=T,w=800,h=1200)
if "head" in sets:
    for n,az in (("h_front",0),("h_left",90),("h_back",180),("h_34",38)): s(n,az=az,at=[0,1.86,0.0],size=1.0,w=1000,h=1000)
if "parts" in sets:
    s("p_chest",at=[0,1.38,0],size=0.7,w=1000,h=1000); s("p_chest34",az=35,el=8,at=[0,1.36,0],size=0.75,w=1000,h=1000)
    s("p_back",az=180,at=[0,1.36,0],size=0.75,w=1000,h=1000); s("p_belt",el=0,at=[0,1.02,0],size=0.5,w=1000,h=1000)
    s("p_hand",az=70,at=[0,0.05,0],bone="hand.L",size=0.42,w=1000,h=1000); s("p_hand2",az=0,at=[0,0.05,0],bone="hand.L",size=0.42,w=1000,h=1000)
    s("p_leg",az=35,at=[0.1,0.45,0],size=0.85,w=1000,h=1000); s("p_foot",az=50,el=20,at=[0.12,0.1,0.05],size=0.42,w=1000,h=1000)
    s("p_arm",az=80,at=[0.25,1.32,0],size=0.75,w=1000,h=1000)
for x in sets:
    if x.startswith("clip:"):   # clip:run:0.2,0.6:az
        p=x.split(":")
        for t in p[2].split(","): s("c_%s_%s_%s"%(p[1],t,p[3]),clip=p[1],t=float(t),az=float(p[3]),at=[0,0.95,0],size=2.3,fov=30,w=700,h=900)
    if x.startswith("shot:"): S.append(json.loads(x[5:]))
A=dict(out=out,shots=S,id=ID,skin=ID,hide=["MIN_Rifle","MIN_Bow","MIN_Axe","gear:"])
if "rifle" in sets: A["hide"]=[]
if "full" in sets: A["fast"]=False
code=open(H+"/shots.gd").read().replace("const A := {}","const A := "+json.dumps(A))
p=os.environ.get("TMPDIR","/tmp")+"/aut_shots_run.gd"; p=out+"/_run.gd"; open(p,"w").write(code)
r=subprocess.run([sys.executable,R+"/tools/live.py","run","-f",p],env=dict(os.environ,LIVE_PORT="6072"),capture_output=True,text=True)
os.remove(p); print(r.stdout[-1500:],r.stderr[-1500:])
