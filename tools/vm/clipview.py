import sys
from layout import *
from wside import side
EXCL={'luger':['pistol'],'shotgun':['Root_6'],'crossbow':['crossbow','L_wire_01','L_wiretip_02','R_wire_03','R_wiretip_04'],'rifle':[],'revolver':[],'contender':[]}
def clip_pose(w, clip, t, G2=None):
    G2=G2 or load(w)
    ex={G2.node(n) for n in EXCL[w]}
    only={i for i in range(len(G2.g['nodes'])) if i not in ex}
    return G2.sample(clip,t,{},only)
if __name__=='__main__':
    w,clip=sys.argv[1],sys.argv[2]; ts=[float(x) for x in sys.argv[3].split(',')]
    G2=load(w); ims=[]
    for t in ts:
        side(w,pose=clip_pose(w,clip,t,G2),out='/tmp/cv.png'); ims.append(Image.open('/tmp/cv.png').resize((390,None) if False else (390,int(Image.open('/tmp/cv.png').height*390/780))))
    H=max(i.height for i in ims); cols=3; rows=(len(ims)+cols-1)//cols
    s=Image.new('RGB',(390*cols,H*rows))
    for k,im in enumerate(ims): s.paste(im,((k%cols)*390,(k//cols)*H))
    s.save(sys.argv[4])
