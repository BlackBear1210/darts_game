import json,sys
import numpy as np
sp=sys.argv[1]
P=dict(L=.032,r0=.060,c=.25,delt=.060,arm0=.058,arm1=.050,trap=.036)
only=int(sys.argv[2])
for a in sys.argv[3:]:
    k,v=a.split('='); P[k]=float(v)
KEYS=[('down',(.10,-1,0),0),('side90',(1,0,0),.08),('side135',(.7,.7,0),.2),('over',(.12,1,0),.28),('front45',(.18,-.72,-.70),0),
      ('front90',(.05,0,-1),0),('front135',(.06,.72,-.7),.15),('cross',(-.62,-.12,-.78),0),('back',(.2,-.75,.65),0)]
CUT=((.09,.14),(.12,.155)) if only==0 else ((.06,.115),(P.get('c0',.07),P.get('c1',.125)))
nz=lambda x:x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-9)
def rot(a,b):
    a,b=nz(np.array(a,float)),nz(np.array(b,float)); v=np.cross(a,b); c=a@b
    K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c)
def rotv(ax,an):
    ax=nz(np.array(ax,float));K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return np.eye(3)+np.sin(an)*K+(1-np.cos(an))*K@K
def half(R):
    an=np.arccos(np.clip((np.trace(R)-1)/2,-1,1)); ax=np.array([R[2,1]-R[1,2],R[0,2]-R[2,0],R[1,0]-R[0,1]])
    return np.eye(3) if an<1e-5 else rotv(ax,an/2)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def build(who,left):
    d=json.load(open(f'{sp}/dump{who}.json')); B={k:np.array(v) for k,v in d['bones'].items()}; flip=np.array([-1.,1,1]) if left else np.ones(3); other=lambda k:(k[:-2]+('.L' if k.endswith('.R') else '.R')) if left and k[-2:] in ('.L','.R') else k; B={k:B[other(k)]*flip for k in B}
    s=d['meshes']['Top_01']['surfaces'][0]; v=np.array(s['v']).reshape(-1,3)*flip; n=len(v); F=np.array(s['i']).astype(int).reshape(-1,3); F=F[:,::-1] if left else F
    T=json.load(open(f'{sp}/draft/top{who}.json')); b=np.array(T['b']).reshape(n,4); w=np.array(T['w']).reshape(n,4); names=[other(k) for k in T['binds']]
    E=np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); E=np.unique(np.sort(E,1),axis=0); I=np.r_[E[:,0],E[:,1]]; J=np.r_[E[:,1],E[:,0]]
    deg=np.maximum(np.bincount(I,minlength=n),1)
    el=np.linalg.norm(v[E[:,0]]-v[E[:,1]],axis=1).mean(); it=int((P['L']/el)**2*2.2)+1; print(who,'edge',el.round(4),'iters',it)
    def smooth(x,k):
        for _ in range(k):
            x=.5*x+.5*np.stack([np.bincount(I,x[J,c],n) for c in range(x.shape[1])],1)/deg[:,None]
        return x
    def normals(x):
        fn=np.cross(x[F[:,2]]-x[F[:,0]],x[F[:,1]]-x[F[:,0]]); return nz(np.stack([np.bincount(F.ravel(),np.repeat(fn[:,c],3),n) for c in range(3)],1))
    first=np.zeros(n,int); first[I[::-1]]=J[::-1]
    def frame(x):
        N=normals(x); t=x[first]-x; t=nz(t-N*(t*N).sum(1,keepdims=True)); return np.stack([t,N,np.cross(t,N)],2)
    vs=smooth(v,it); Fr=frame(vs); dl=np.einsum('nji,nj->ni',Fr,v-vs)
    S=B['upper_arm.R']; ax=nz(B['forearm.R']-S); C=B['clavicle.R']
    ob=np.array(s['b']).reshape(n,-1).astype(int); ow=np.array(s['w']).reshape(n,-1)
    # 쉬는 자세에서 가까운 점끼리 섞는 표(옷 안팎 두 겹이 같이 움직이게)
    zone=np.where(v[:,0]>-.02)[0]; vz=v[zone].astype('f4'); KN=np.zeros((len(zone),24),int); KW=np.zeros((len(zone),24),'f4')
    import os; cache=f'{sp}/draft/cache{who}'+('L' if left else '')+'.npz'; hit=os.path.exists(cache)
    if hit: z_=np.load(cache); KN,KW=z_['KN'],z_['KW']
    for i in range(0,0 if hit else len(zone),800):
        dd=((vz[i:i+800,None]-vz[None])**2).sum(2); kk=np.argpartition(dd,23,axis=1)[:,:24]; KN[i:i+800]=kk; KW[i:i+800]=np.exp(-np.take_along_axis(dd,kk,1)/(2*.010**2))
    if not hit: KW/=KW.sum(1,keepdims=True)
    def blur(x,k=2):
        y=x.copy(); z=x[zone]
        for _ in range(k): z=(z[KN]*KW[:,:,None]).sum(1)
        y[zone]=z; return y
    warm=np.zeros(n)
    for j in range(4): warm+=np.where(np.isin(b[:,j],[names.index(x+'.R') for x in ('upper_arm','jx_sh_half','jx_sh_full')]),w[:,j],0)
    dvs=[];dns=[]
    for name,dr,sh in KEYS:
        Rc=rotv((0,0,1),sh); D=nz(np.array(dr,float)); R=rot(ax,Rc.T@D)   # 쇄골 기준 스윙
        St=C+Rc@(S-C)
        M={}
        for i,nm in enumerate(names): M[i]=(np.eye(3),np.zeros(3))
        put=lambda nm,Q,o,o2: M.__setitem__(names.index(nm),(Q,o2-Q@o))
        put('clavicle.R',Rc,C,C); put('upper_arm.R',Rc@R,S,St); put('jx_sh_full.R',Rc@R,S,St); put('jx_sh_half.R',Rc@half(R),S,St)
        A=np.stack([M[i][0] for i in range(len(names))]); O=np.stack([M[i][1] for i in range(len(names))])
        Bl=(A[b]*w[:,:,None,None]).sum(1); Tr=(O[b]*w[:,:,None]).sum(1)
        p=np.einsum('nij,nj->ni',Bl,v)+Tr; p0=p.copy()
        ang=np.degrees(np.arccos(np.clip(ax@R@ax,-1,1))); g=ss(15,80,np.array(ang)) if name not in('down','back') else 0.25
        # 겨드랑이 자루를 팔 둘레로 모은다
        rel=p-St; t=rel@D; rad=rel-np.outer(t,D); rho=np.linalg.norm(rad,axis=1)
        r0=P['r0']; lim=np.where(rho>r0,r0+(rho-r0)*P['c'],rho); k=(warm**1.5)*g*ss(-.02,.05,t)*(1-ss(*CUT[0],t))
        p=p+rad/np.maximum(rho,1e-6)[:,None]*((lim-rho)*k)[:,None]
        ps=smooth(p,it); p=ps+np.einsum('nij,nj->ni',frame(ps),dl)
        # 근육 덩어리 밖으로: 어깨 공 · 위팔 · 목 옆(승모근)
        near=np.clip(warm+ss(.05,.10,v[:,0])*ss(1.12,1.20,v[:,1]),0,1)
        def push(p,a,c,ra,rc):
            ab=c-a; u=np.clip((p-a)@ab/(ab@ab),0,1); q=a+u[:,None]*ab; r=ra+(rc-ra)*u; dd=p-q; l=np.linalg.norm(dd,axis=1)
            return p+dd/np.maximum(l,1e-6)[:,None]*(np.maximum(r-l,0)*near)[:,None]
        up=max(0,D[1]); fw=max(0,-D[2])
        cap=St+np.array([-.016*up,.012*up,.0])
        q=push(p,cap,St+D*.02,P['delt'],P['delt']); q=push(q,St,St+D*.17,P['arm0'],P['arm1'])
        neck=np.array([.055,1.245,-.0]); q=push(q,neck,cap+np.array([0,.012,0]),P['trap'],P['trap']+.016+.008*up)
        for _ in range(3):
            p=p+blur(smooth(q-p,2),1)
            q=push(p,cap,St+D*.02,P['delt'],P['delt']); q=push(q,St,St+D*.17,P['arm0'],P['arm1']); q=push(q,neck,cap+np.array([0,.012,0]),P['trap'],P['trap']+.016+.008*up)
        # 팔을 내린 자세는 원래 어깨 모양이 좋다 → 그쪽으로 되돌린다
        old=(np.einsum('nkij,nj->nki',A[ob],v)+O[ob]); old=(old*ow[:,:,None]).sum(1)
        back={'down':1.0,'front45':.6,'back':.6,'front90':.3,'cross':.2}.get(name,0.0); p=p+(old-p)*back
        mask=ss(.04,.085,v[:,0])*(1-ss(*((P.get('d0',.03),P.get('d1',.17)) if name in ('down','back') else CUT[1]),(v-S)@ax)); dp=(p-p0)*mask[:,None]
        # 마지막 다듬기: 쉬는 자세의 잔 모양은 지키고, 접히며 생긴 물결만 편다
        K=int(P.get('K',0 if only==0 else 10)); u_,_,vt=np.linalg.svd(Bl); Rb=u_@vt; soft=(1-back)*mask*np.clip(warm*1.6+ss(.10,.15,v[:,0]),0,1); pf=p0+dp
        if K>0: dp=dp+((blur(pf,K)+np.einsum('nij,nj->ni',Rb,v-blur(v,K)))-pf)*soft[:,None]
        inv=np.linalg.inv(Bl); dv=blur(np.einsum('nij,nj->ni',inv,dp)) if back<1 else np.einsum('nij,nj->ni',inv,dp); dp=np.einsum('nij,nj->ni',Bl,dv)
        nn=np.einsum('nji,nj->ni',Bl,normals(p0+dp)-normals(p0))
        dv[np.linalg.norm(dv,axis=1)<2e-4]=0
        print(f'  {name:9s} max {np.linalg.norm(dv,axis=1).max():.3f} n{(np.abs(dv).sum(1)>0).sum()}')
        dvs.append(dv);dns.append(nn)
    if not hit: np.savez(cache,KN=KN,KW=KW)
    return [x*flip for x in dvs],[x*flip for x in dns]
rv,rn=build(only,False); lv,ln=build(only,True)
np.concatenate([np.stack(rv+lv),np.stack(rn+ln)]).astype('<f4').tofile(f'{sp}/draft/shapes{only}.bin')
B={k:np.array(x) for k,x in json.load(open(f'{sp}/dump{only}.json'))['bones'].items()}
D=nz(np.array([(.62,-.78,.07)]+[k[1] for k in KEYS],float))
S0=B['upper_arm.R']; D[0]=nz(B['forearm.R']-S0)
if only==0: json.dump({'keys':[k[0] for k in KEYS],'dirs':D.round(5).tolist()},open(f'{sp}/draft/keys.json','w'))
