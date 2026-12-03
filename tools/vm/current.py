import sys, numpy as np
import pathlib; _R=pathlib.Path(__file__).resolve().parents[2]; sys.path.insert(0,str(_R/'tools')); sys.path.insert(0,str(_R/'tools'/'vm'))
from vm_preview import *
G=Gltf(_R/'assets/models/gladiator/gladiator.gltf')
kids={}
for c,p in G.parent.items(): kids.setdefault(p,[]).append(c)
def chain(name):
    out=[];st=[G.node(name)]
    while st:
        b=st.pop(); out.append(b); st+=kids.get(b,[])
    return out
right=set(chain('clavicle_r'))
left=set(chain('clavicle_l'))
for f in ['index_01_r','middle_01_r','ring_01_r','pinky_01_r','thumb_01_r']:
    for b in chain(f): right.discard(b); left.add(b)
def base_pose(aim_t=0.0):
    pose=G.sample('Pistol_Aim_Neutral',aim_t,{},right)
    pose=G.sample('Punch_Jab',0.0,pose,left)
    return pose
R_PI=np.diag([-1,1,-1.0])
EYE=np.array([0,0.09,0.14]); ARM_SHIFT=np.array([0,-0.06,-0.06])
def body_matrix(W):
    head=W[G.node('Head')][:3,3]
    B=np.eye(4); B[:3,:3]=R_PI
    B[:3,3]=-(R_PI@head + R_PI@EYE)
    return B
if __name__=='__main__':
    pose=base_pose()
    W=G.worlds(pose); B=body_matrix(W)
    # clavicle shift
    to_skel=np.linalg.inv(B[:3,:3])
    for c in ['clavicle_l','clavicle_r']:
        i=G.node(c); p=G.parent[i]; t,q,s=pose.get(i,G.rest[i])
        pose[i]=(t+np.linalg.inv(W[p][:3,:3])@(to_skel@ARM_SHIFT), q, s)
    W=G.worlds(pose)
    hd=G.node('Head'); t,q,s=pose.get(hd,G.rest[hd]); pose[hd]=(t,q,np.ones(3)*0.001); W=G.worlds(pose)
    parts=transform_parts(G.meshes(W),B)
    hand=B@W[G.node('hand_r')]; mid=B@W[G.node('middle_01_r')]
    palm=(hand[:3,3]+mid[:3,3])/2
    print('palm cam',np.round(palm,3))
    print('hand basis cam\n',np.round(hand[:3,:3],2))
    render(parts,marks=[(palm,(0,255,0))]).save('current.png')
