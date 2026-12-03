import sys, numpy as np
import pathlib; _R=pathlib.Path(__file__).resolve().parents[2]; sys.path.insert(0,str(_R/'tools')); sys.path.insert(0,str(_R/'tools'/'vm'))
from vm_preview import *
from current import G, base_pose, body_matrix, R_PI, EYE, ARM_SHIFT, chain
from wside import W_IDS, load
# ---- weapon table (same values go to WeaponDefs) ----
WP={
 'luger':    dict(len=0.32, grip=(0.17,0.42), tilt=28, sup=None, at=(0.12,-0.15,-0.47), yaw=-14),
 'revolver': dict(len=0.38, grip=(0.12,0.34), tilt=18, sup=None, at=(0.12,-0.15,-0.47), yaw=-14),
 'contender':dict(len=0.46, grip=(0.12,0.36), tilt=20, sup=None, at=(0.12,-0.15,-0.47), yaw=-14),
 'shotgun':  dict(len=0.85, grip=(0.40,0.52), tilt=35, sup=(0.68,0.62), at=(0.13,-0.19,-0.30), yaw=-6),
 'rifle':    dict(len=1.15, grip=(0.21,0.42), tilt=40, sup=(0.42,0.42), at=(0.13,-0.18,-0.28), yaw=-5),
 'crossbow': dict(len=0.85, grip=(0.30,0.45), tilt=30, sup=(0.58,0.45), at=(0.13,-0.22,-0.30), yaw=-5),
}
CONVERGE=80.0
VM_FOV=68.0
GRIP_R=0.022   # palm center offset from grip center line (m)
def gun_frame(w, G2):
    fwd,hide=W_IDS[w]
    Rc=np.linalg.inv(look_basis(fwd))      # model->canonical
    # canonical box from model lo/hi corners
    Wd=G2.worlds(); parts=G2.meshes(Wd,hide)
    allv=np.vstack([p[0] for p in parts])@Rc.T
    return Rc, allv.min(0), allv.max(0), hide
CACHE={}
def gun_info(w):
    if w not in CACHE:
        G2=load(w); CACHE[w]=(G2,)+gun_frame(w,G2)
    return CACHE[w]
def frac(lo,hi,f,h):
    return np.array([(lo[0]+hi[0])/2, lo[1]+h*(hi[1]-lo[1]), hi[2]-f*(hi[2]-lo[2])])
def gun_matrix(w, extra=np.eye(4)):
    """model -> camera. extra: kamera uzayında tutuş noktası etrafında ek dönüş/öteleme (doldurma, tepme)."""
    G2,Rc,lo,hi,hide=gun_info(w); p=WP[w]
    k=p['len']/(hi[2]-lo[2])
    g=frac(lo,hi,*p['grip'])
    at=np.array(p['at'])
    aimdir=np.array([0,0,-CONVERGE])-at; Ra=rot([0,1,0],-np.radians(p.get('yaw',0)))@rot([1,0,0],np.radians(p.get('pitch',0)))@look_basis(aimdir)@rot([0,0,1],-np.radians(p.get('roll',0)))
    M=np.eye(4); M[:3,:3]=Ra@Rc*k; M[:3,3]=at - Ra@(g*k)
    return extra@M if extra is not None else M
def point(w, f, h, M):
    G2,Rc,lo,hi,hide=gun_info(w)
    c=frac(lo,hi,f,h)
    return M[:3,:3]@np.linalg.inv(Rc)@c + M[:3,3]   # careful: M includes Rc; c is canonical
# ---- skeleton helpers ----
def hand_local(side):
    pose=base_pose(); W=G.worlds(pose); Hm=W[G.node('hand_'+side)]
    def loc(n): return (np.linalg.inv(Hm)@np.append(W[G.node(n)][:3,3],1))[:3]
    m=loc('middle_01_'+side); i=loc('index_01_'+side); p=loc('pinky_01_'+side); tip=loc('middle_03_'+side)
    F=m/np.linalg.norm(m); S=p-i; S-=F*(S@F); S/=np.linalg.norm(S); N=np.cross(F,S)
    pn=N*np.sign((tip-m)@N)       # palm-facing
    palm=F*0.09 + S*0.012 + pn*0.022    # yumruk tünelinin ortası (kabza buradan geçer)
    return F,S,N,palm
HL={s:hand_local(s) for s in 'rl'}
def frame_rot(Fd,Sd,side):
    F,S,N,_=HL[side]
    Sd=Sd-Fd*(Sd@Fd); Sd/=np.linalg.norm(Sd); Fd=Fd/np.linalg.norm(Fd); Nd=np.cross(Fd,Sd)
    return np.stack([Fd,Sd,Nd],1)@np.stack([F,S,N],1).T
def between(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=a@b
    if c<-0.9999: return rot(np.cross(a,[1,0,0]),np.pi)
    k=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+k+k@k/(1+c)
SHOULDER_NOW={}
def setup_pose():
    pose=base_pose(); W=G.worlds(pose); B=body_matrix(W)
    to_skel=np.linalg.inv(B[:3,:3])
    for side,c in (('l','clavicle_l'),('r','clavicle_r')):
        i=G.node(c); p=G.parent[i]; t,q,s=pose.get(i,G.rest[i])
        cur=(B@W[G.node('upperarm_'+side)])[:3,3]
        delta=np.array(SHOULDER_NOW[side])-cur
        pose[i]=(t+np.linalg.inv(W[p][:3,:3])@(to_skel@delta), q, s)
    hd=G.node('Head'); t,q,s=pose.get(hd,G.rest[hd]); pose[hd]=(t,q,np.ones(3)*0.001)
    return pose,B
SHOULDER={'r':np.array([0.19,-0.25,0.08]),'l':np.array([-0.17,-0.25,0.0])}
POLE={'r':np.array([0.35,-1.0,0.1]),'l':np.array([-0.35,-1.0,0.1])}
def ik(pose,B,side,hand_cam):
    """hand_cam: 4x4 desired hand bone transform in camera space (rotation part pure)."""
    Binv=np.linalg.inv(B); T=Binv@hand_cam
    W=G.worlds(pose)
    u_i,f_i,h_i=G.node('upperarm_'+side),G.node('lowerarm_'+side),G.node('hand_'+side)
    A=W[u_i][:3,3]; Bp=W[f_i][:3,3]; C=W[h_i][:3,3]
    l1=np.linalg.norm(Bp-A); l2=np.linalg.norm(C-Bp)
    d=T[:3,3]-A; dist=np.clip(np.linalg.norm(d),0.05,(l1+l2)*0.999); u=d/np.linalg.norm(d)
    P=Binv[:3,:3]@POLE[side]; v=P-u*(P@u); v/=np.linalg.norm(v)
    a=np.clip((l1*l1+dist*dist-l2*l2)/(2*l1*dist),-1,1)
    E=A+u*l1*a+v*l1*np.sqrt(1-a*a); Ht=A+u*dist
    # upperarm
    Ru=W[u_i][:3,:3]; Ru2=between(Bp-A,E-A)@Ru
    t,q,s=pose[u_i] if u_i in pose else G.rest[u_i]
    pose[u_i]=(t,m2q(W[G.parent[u_i]][:3,:3].T@Ru2),s)
    W=G.worlds(pose)
    Rf=W[f_i][:3,:3]; Rf2=between(W[h_i][:3,3]-W[f_i][:3,3],Ht-E)@Rf
    t,q,s=pose[f_i] if f_i in pose else G.rest[f_i]
    pose[f_i]=(t,m2q(W[G.parent[f_i]][:3,:3].T@Rf2),s)
    W=G.worlds(pose)
    t,q,s=pose[h_i] if h_i in pose else G.rest[h_i]
    pose[h_i]=(t,m2q(W[f_i][:3,:3].T@T[:3,:3]),s)
    return pose
def hand_target(side, palm_cam, Fd, Sd):
    R=frame_rot(Fd,Sd,side); _,_,_,palm=HL[side]
    M=np.eye(4); M[:3,:3]=R; M[:3,3]=palm_cam-R@palm; return M
def gun_axes(w,M):
    G2,Rc,lo,hi,hide=gun_info(w)
    R=M[:3,:3]@Rc.T; R=R/np.linalg.norm(R[:,0])
    return R@[0,0,-1.0], R@[0,1,0.0], R@[1,0,0.0], R
def targets(w,M):
    p=WP[w]; fwd,up,right,R=gun_axes(w,M)
    t=np.radians(p['tilt']); gdir=R@np.array([0,-np.cos(t),np.sin(t)])
    g=point(w,*p['grip'],M)
    Fr=rot(right,-t*0.35)@fwd      # bilek: parmaklar hafif aşağı (kabza eğiminin üçte biri)
    rt=hand_target('r', g, Fr, gdir)
    if p['sup'] is None:
        lt=hand_target('l', g+Fr*0.045+gdir*0.028, right*0.85-Fr*0.35, gdir)
    else:
        s=point(w,*p['sup'],M)
        Fl=right*np.cos(0.5)+up*np.sin(0.5)
        lt=hand_target('l', s, Fl, -fwd)
    return rt,lt
def frame(w, extra=np.eye(4), lt_override=None, gun_pose=None, out=None, size=(640,360)):
    set_sh(w); pose,B=setup_pose()
    M=gun_matrix(w,extra)
    rt,lt=targets(w,M)
    if lt_override is not None: lt=lt_override
    pose=ik(pose,B,'r',rt); pose=ik(pose,B,'l',lt)
    W=G.worlds(pose)
    parts=transform_parts(G.meshes(W),B)
    G2,Rc,lo,hi,hide=gun_info(w)
    gp=G2.worlds(gun_pose)
    parts+=transform_parts(G2.meshes(gp,hide),M)
    im=render(parts,fov_deg=VM_FOV,size=size,marks=[(rt[:3,3],(0,255,0)),(lt[:3,3],(255,0,0))])
    if out: im.save(out)
    return im
if __name__=='__main__':
    ims=[frame(w) for w in WP]
    s=Image.new('RGB',(1280,1080))
    for i,im in enumerate(ims): s.paste(im,((i%2)*640,(i//2)*360))
    s.save('idle.png')
def set_sh(w):
    two=WP[w]['sup'] is not None
    SHOULDER_NOW['r']=(0.19,-0.25,0.05) if two else (0.19,-0.25,0.08)
    SHOULDER_NOW['l']=(-0.15,-0.25,-0.16) if two else (-0.14,-0.25,-0.12)
def scene(w, extra=np.eye(4), lt_override=None, gun_pose=None, rt_override=None):
    set_sh(w); pose,B=setup_pose()
    M=gun_matrix(w,extra)
    rt,lt=targets(w,M)
    if lt_override is not None: lt=lt_override
    if rt_override is not None: rt=rt_override
    pose=ik(pose,B,'r',rt); pose=ik(pose,B,'l',lt)
    W=G.worlds(pose)
    parts=transform_parts(G.meshes(W),B)
    G2,Rc,lo,hi,hide=gun_info(w)
    parts+=transform_parts(G2.meshes(G2.worlds(gun_pose),hide),M)
    return parts,rt,lt,M
def view(parts, eye, target, fov=40, size=(640,360), marks=()):
    """render from arbitrary camera (camera-space parts)"""
    R=look_basis(np.array(target)-np.array(eye)); V=np.eye(4); V[:3,:3]=R.T; V[:3,3]=-R.T@np.array(eye)
    p2=transform_parts(parts,V)
    mk=[((V@np.append(p,1))[:3],c) for p,c in marks]
    return render(p2,fov_deg=fov,size=size,marks=mk)
def debug(w, out, **kw):
    parts,rt,lt,M=scene(w,**kw)
    g=point(w,*WP[w]['grip'],M)
    a=frame(w,**kw)
    b=view(parts, g+np.array([0.45,0.05,0.0]), g, marks=[(g,(0,255,255))])
    c=view(parts, g+np.array([-0.45,0.08,0.05]), g, marks=[(g,(0,255,255))])
    d=view(parts, g+np.array([0.0,0.45,0.05]), g, marks=[(g,(0,255,255))])
    s=Image.new('RGB',(1280,720)); s.paste(a,(0,0)); s.paste(b,(640,0)); s.paste(c,(0,360)); s.paste(d,(640,360)); s.save(out)
