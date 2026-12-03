import sys
from layout import *
from clipview import EXCL
def smooth(x): x=np.clip(x,0,1); return x*x*(3-2*x)
def euler(p,y,r):
    return rot([0,1,0],np.radians(y))@rot([1,0,0],np.radians(p))@rot([0,0,1],np.radians(r))
RL={
 'luger': dict(time=1.6, clip='fire reload', map=[(0.15,0.40,0.33,0.56),(0.40,0.72,0.56,0.70),(0.72,0.88,0.70,0.80)],
   gun=[(0,0,0,0,0,0,0),(0.15,8,6,28,-0.03,0.03,0.02),(0.75,8,6,28,-0.03,0.03,0.02),(0.92,0,0,0,0,0,0)],
   left=[(0,'sup'),(0.18,'sup'),(0.36,('cam',(-0.05,-0.42,-0.25),'cup')),(0.48,('node','mag',(0,-0.07,0),'cup')),(0.72,('node','mag',(0,-0.07,0),'cup')),(0.82,('node','mag',(0,-0.07,0),'cup')),(0.95,'sup')],
   events=[(0.18,'mag_out'),(0.72,'mag_in'),(0.84,'toggle')]),
 'revolver': dict(time=2.0, clip='OpenCylinders', map=[(0.08,0.24,0.0,0.6),(0.24,0.74,0.6,3.0),(0.74,0.86,3.0,4.1)],
   gun=[(0,0,0,0,0,0,0),(0.12,10,8,45,-0.04,0.03,0.03),(0.24,30,8,45,-0.04,0.05,0.03),(0.36,30,8,45,-0.04,0.05,0.03),(0.46,-5,8,40,-0.04,0.02,0.02),(0.8,-5,8,40,-0.04,0.02,0.02),(0.94,0,0,0,0,0,0)],
   left=[(0,'sup'),(0.1,'sup'),(0.2,('node','Cylinder_02',(-0.04,0,0),'side')),(0.34,('node','Cylinder_02',(-0.04,0,0),'side')),(0.46,('cam',(-0.05,-0.42,-0.25),'cup')),(0.56,('node','Cylinder_02',(-0.03,-0.03,0.01),'cup')),(0.72,('node','Cylinder_02',(-0.03,-0.03,0.01),'cup')),(0.8,('node','Cylinder_02',(-0.04,0,0),'side')),(0.95,'sup')],
   events=[(0.12,'cyl_open'),(0.3,'shells_drop'),(0.6,'shell_in'),(0.66,'shell_in'),(0.78,'cyl_close')]),
 'contender': dict(time=1.8, clip='ContenderReload', map=[(0.06,0.94,0.08,3.75)],
   gun=[(0,0,0,0,0,0,0),(0.1,6,6,22,-0.03,0.02,0.02),(0.85,6,6,22,-0.03,0.02,0.02),(0.95,0,0,0,0,0,0)],
   left=[(0,'sup'),(0.08,('node','Barrel_2',(-0.03,0.0,-0.12),'side')),(0.2,('node','Barrel_2',(-0.03,0.0,-0.12),'side')),(0.32,('cam',(-0.05,-0.42,-0.25),'cup')),(0.42,('node','Bullet_3',(0,-0.03,0),'cup')),(0.78,('node','Bullet_3',(0,-0.03,0),'cup')),(0.84,('node','Barrel_2',(0,-0.04,-0.12),'cup')),(0.93,('node','Barrel_2',(0,-0.04,-0.12),'cup')),(1.0,'sup')],
   events=[(0.1,'break_open'),(0.3,'shell_eject'),(0.78,'shell_in'),(0.9,'break_close')]),
 'shotgun': dict(time=3.2, clip='Unload/Reload', map=[(0.05,0.95,0.0,15.83)],
   gun=[(0,0,0,0,0,0,0),(0.08,8,10,35,-0.05,0.04,0.0),(0.88,8,10,35,-0.05,0.04,0.0),(0.97,0,0,0,0,0,0)],
   left=[(0,'sup'),(0.06,'sup'),(0.12,('node','Revolver_4',(-0.03,-0.03,0),'cup')),(0.3,('node','Revolver_4',(-0.03,-0.03,0),'cup')),(0.36,('cam',(-0.06,-0.42,-0.2),'cup')),(0.42,('node','Shell_1_7',(0,-0.02,0),'cup')),(0.7,('node','Shell_5_11',(0,-0.02,0),'cup')),(0.8,('node','Revolver_4',(-0.03,-0.03,0),'side')),(0.9,('node','Revolver_4',(-0.03,-0.03,0),'side')),(1.0,'sup')],
   events=[(0.12,'cyl_open'),(0.22,'shells_drop'),(0.45,'shell_in'),(0.53,'shell_in'),(0.61,'shell_in'),(0.68,'shell_in'),(0.75,'shell_in'),(0.88,'cyl_close')]),
 'rifle': dict(time=2.8, clip='Armature|ArmatureAction', map=[(0.5,0.85,0.4,3.8)],
   gun=[(0,0,0,0,0,0,0),(0.12,26,12,15,-0.05,0.04,0.05),(0.42,26,12,15,-0.05,0.04,0.05),(0.52,5,10,25,-0.04,0.03,0.03),(0.86,5,10,25,-0.04,0.03,0.03),(0.96,0,0,0,0,0,0)],
   left=[(0,'sup'),(0.12,('frac',(0.97,0.8),(0,0.06,0),'side')),(0.2,('frac',(0.97,0.8),(0,0.02,0),'side')),(0.26,('frac',(0.97,0.8),(0,0.08,0),'side')),(0.33,('frac',(0.97,0.8),(0,0.02,0),'side')),(0.42,('frac',(0.97,0.8),(0,0.06,0),'side')),(0.52,('node','Bone_Wheel_01',(-0.02,0,0),'side')),(0.85,('node','Bone_Wheel_01',(-0.02,0,0),'side')),(0.96,'sup')],
   events=[(0.18,'ram'),(0.31,'ram'),(0.55,'wind'),(0.68,'wind'),(0.8,'wind')]),
 'crossbow': dict(time=1.8, clip='allanimations', map=[(0.15,0.5,0.9,1.5),(0.62,0.85,2.12,2.5)],
   gun=[(0,0,0,0,0,0,0),(0.12,-10,8,-15,-0.02,0.03,0.0),(0.85,-10,8,-15,-0.02,0.03,0.0),(0.96,0,0,0,0,0,0)],
   left=[(0,'sup'),(0.15,('frac',(0.43,0.62),(0,0.03,0),'cup')),(0.32,('frac',(0.43,0.95),(0,0.03,0),'cup')),(0.5,('frac',(0.43,0.62),(0,0.03,0),'cup')),(0.58,('cam',(-0.06,-0.42,-0.2),'cup')),(0.66,('frac',(0.95,0.72),(0,-0.015,0),'cup')),(0.86,('frac',(0.68,0.72),(0,-0.015,0),'cup')),(0.96,'sup')],
   events=[(0.2,'lever'),(0.45,'cock'),(0.7,'bolt_in')]),
}
SHOOT={
 'luger': dict(clip='fire reload', c0=0.0, c1=0.33, dur=0.14, after=0.0, kick=0.03, rise=6, roll=1),
 'revolver': dict(clip='Shoot_Caliber_1', c0=0.0, c1=1.58, dur=0.32, after=None, kick=0.04, rise=12, roll=3),
 'contender': dict(clip=None, kick=0.06, rise=22, roll=4),
 'shotgun': dict(clip='Shoot', c0=0.0, c1=10.0, dur=0.6, after=None, kick=0.07, rise=9, roll=3),
 'rifle': dict(clip=None, kick=0.08, rise=7, roll=2),
 'crossbow': dict(clip='allanimations', c0=0.0, c1=0.33, dur=0.2, after=None, kick=0.02, rise=3, roll=0),
}
IDLE={'luger':('fire reload',0.0),'revolver':('OpenCylinders',0.0),'contender':('ContenderReload',0.0),
 'shotgun':('Unload/Reload',0.0),'rifle':('Armature|ArmatureAction',0.0),'crossbow':('allanimations',0.0)}
def interp_keys(keys,u):
    if u<=keys[0][0]: return np.array(keys[0][1:],float)
    for a,b in zip(keys,keys[1:]):
        if u<=b[0]:
            f=smooth((u-a[0])/(b[0]-a[0])); return np.array(a[1:])*(1-f)+np.array(b[1:])*f
    return np.array(keys[-1][1:],float)
def clip_time(rl,u, idle_t=0.0):
    t=None
    for u0,u1,c0,c1 in rl['map']:
        if u<u0: return t if t is not None else c0
        t=c0+(c1-c0)*min(1,(u-u0)/(u1-u0))
    return t
def gun_extra(w,u):
    rl=RL[w]; k=interp_keys(rl['gun'],u)
    M0=gun_matrix(w); g=point(w,*WP[w]['grip'],M0)
    R=euler(*k[:3]); E=np.eye(4); E[:3,:3]=R; E[:3,3]=g+k[3:]-R@g
    return E
def orient(kind,fwd,up,right,side='l'):
    if kind=='cup': return right*np.cos(0.5)+up*np.sin(0.5), -fwd
    if kind=='side': return fwd, -up
    raise KeyError(kind)
def left_target(w,u,M,G2,gW,sup_lt):
    rl=RL[w]; keys=rl['left']
    fwd,up,right,R=gun_axes(w,M)
    def tgt(spec):
        if spec=='sup': return sup_lt
        kind=spec[0]
        if kind=='cam': p=np.array(spec[1]); F,S=orient(spec[2],np.array([0,0,-1.0]),np.array([0,1.0,0]),np.array([1.0,0,0]))
        else:
            if kind=='node': base=(M@gW[G2.node(spec[1])])[:3,3]
            else: base=point(w,*spec[1],M)
            o=spec[2]; p=base+right*o[0]+up*o[1]+fwd*(-o[2])
            F,S=orient(spec[3],fwd,up,right)
        return hand_target('l',p,F,S)
    if u<=keys[0][0]: return tgt(keys[0][1])
    for a,b in zip(keys,keys[1:]):
        if u<=b[0]:
            f=smooth((u-a[0])/(b[0]-a[0])); A=tgt(a[1]); Bm=tgt(b[1])
            out=np.eye(4); out[:3,3]=A[:3,3]*(1-f)+Bm[:3,3]*f
            out[:3,:3]=q2m(slerp(m2q(A[:3,:3]),m2q(Bm[:3,:3]),f)); return out
    return tgt(keys[-1][1])
def reload_frame(w,u,size=(640,360)):
    rl=RL[w]; G2,Rc,lo,hi,hide=gun_info(w)
    ex={G2.node(n) for n in EXCL[w]}; only={i for i in range(len(G2.g['nodes'])) if i not in ex}
    ct=clip_time(rl,u)
    gpose=G2.sample(rl['clip'],ct,{},only)
    gW=G2.worlds(gpose)
    E=gun_extra(w,u); M=gun_matrix(w,E)
    set_sh(w); pose,B=setup_pose()
    rt,sup=targets(w,M)
    lt=left_target(w,u,M,G2,gW,sup)
    pose=ik(pose,B,'r',rt); pose=ik(pose,B,'l',lt)
    W=G.worlds(pose)
    parts=transform_parts(G.meshes(W),B)+transform_parts(G2.meshes(gW,hide),M)
    return render(parts,fov_deg=VM_FOV,size=size,marks=[(lt[:3,3],(255,0,0))])
if __name__=='__main__':
    w=sys.argv[1]; us=[float(x) for x in sys.argv[2].split(',')] if len(sys.argv)>2 else [0,0.12,0.25,0.4,0.55,0.7,0.85,1.0]
    ims=[reload_frame(w,u,(480,270)) for u in us]
    from PIL import ImageDraw
    s=Image.new('RGB',(960,270*((len(ims)+1)//2)))
    for k,(u,im) in enumerate(zip(us,ims)):
        ImageDraw.Draw(im).text((5,5),f'u={u:.2f}',fill=(255,255,0)); s.paste(im,((k%2)*480,(k//2)*270))
    s.save(f'rl_{w}.png')
