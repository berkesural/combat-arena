import sys, numpy as np
import pathlib; _R=pathlib.Path(__file__).resolve().parents[2]; sys.path.insert(0,str(_R/'tools')); sys.path.insert(0,str(_R/'tools'/'vm'))
from vm_preview import *
from PIL import ImageDraw
W_IDS={'luger':((0,0,1),[]),'revolver':((0,0,1),[]),'contender':((0,0,-1),[]),'shotgun':((0,0,1),['Object_7','Object_9','Object_11','Object_13','Object_15']),'rifle':((1,0,0),[]),'crossbow':((0,0,1),['Object_7'])}
def load(w):
    return Gltf(_R/f'assets/models/weapons/{w}/scene.gltf')
def canon(w, G, pose=None):
    """model -> kanonik: namlu -Z, yukarı +Y; boy 1 birim, ölçek bilgisi döner"""
    fwd,hide=W_IDS[w]
    Wd=G.worlds(pose)
    parts=G.meshes(Wd,hide)
    R=np.linalg.inv(look_basis(fwd))
    M=np.eye(4); M[:3,:3]=R
    return transform_parts(parts,M), M
def side(w, pose=None, out=None, marks=(), hide_override=None):
    G=load(w); parts,M=canon(w,G,pose)
    allv=np.vstack([p[0] for p in parts]); lo=allv.min(0); hi=allv.max(0)
    # orthographic side view from +X (right side): screen x = -z (muzzle to the right), y = y
    S=700/ (hi[2]-lo[2]); H=int((hi[1]-lo[1])*S)+80; Wd=780
    img=np.ones((H,Wd,3))*0.15; zb=np.full((H,Wd),-np.inf)
    for v,tri,col in parts:
        X=(hi[2]-v[:,2])*S+40; Y=(hi[1]-v[:,1])*S+40; D=v[:,0]
        for k in range(len(tri)):
            i=tri[k]; xs=X[i]; ys=Y[i]
            x0,x1=int(max(0,xs.min())),int(min(Wd-1,xs.max()+1)); y0,y1=int(max(0,ys.min())),int(min(H-1,ys.max()+1))
            if x1<x0 or y1<y0: continue
            gx,gy=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5)
            d=(ys[1]-ys[2])*(xs[0]-xs[2])+(xs[2]-xs[1])*(ys[0]-ys[2])
            if abs(d)<1e-9: continue
            l0=((ys[1]-ys[2])*(gx-xs[2])+(xs[2]-xs[1])*(gy-ys[2]))/d; l1=((ys[2]-ys[0])*(gx-xs[2])+(xs[0]-xs[2])*(gy-ys[2]))/d; l2=1-l0-l1
            ins=(l0>=0)&(l1>=0)&(l2>=0)
            zz=l0*D[i[0]]+l1*D[i[1]]+l2*D[i[2]]
            sub=zb[y0:y1+1,x0:x1+1]; m=ins&(zz>sub); sub[m]=zz[m]; img[y0:y1+1,x0:x1+1][m]=col[k]
    im=Image.fromarray((np.clip(img,0,1)**(1/1.6)*255).astype(np.uint8)); d=ImageDraw.Draw(im)
    # grid in fractions of length (0..1 from back) and height
    L=hi[2]-lo[2]
    for f in np.arange(0,1.01,0.1):
        x=(hi[2]-(hi[2]-f*L))*S+40; d.line([x,0,x,H],fill=(60,90,60)); d.text((x+2,2),f'{f:.1f}',fill=(150,255,150))
    for f in np.arange(0,1.01,0.25):
        y=(hi[1]-(lo[1]+f*(hi[1]-lo[1])))*S+40; d.line([0,y,Wd,y],fill=(90,60,60)); d.text((2,y-10),f'{f:.2f}',fill=(255,150,150))
    for p,c in marks:
        x=(hi[2]-p[2])*S+40; y=(hi[1]-p[1])*S+40; d.ellipse([x-5,y-5,x+5,y+5],outline=c,width=2)
    if out: im.save(out)
    return lo,hi,M
if __name__=='__main__':
    for w in W_IDS:
        lo,hi,M=side(w,out=f'side_{w}.png'); print(w,np.round(lo,3),np.round(hi,3))
