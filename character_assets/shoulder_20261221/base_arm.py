"""기본 캐릭터의 원래 팔(모양·그림 그대로)이 보조 관절을 따라가게: 가까운 새 팔 점에서 뼈 무게와 굽힌 팔 차이만 옮겨 온다.
소매 속으로 들어가는 짧은 살을 덧대 톱니 모양 끝을 가린다."""
import json,sys,numpy as np
sp=sys.argv[1]; d=json.load(open(sp+'/bodyarms.json')); A=lambda k,c=3:np.array(d[k]).reshape(-1,c)
v=A('v');nr=A('n');n=len(v);b=A('b',4).astype(int);w=A('w',4);F=A('i').astype(int); av=A('av');ab=A('ab',4).astype(int);aw=A('aw',4); names=d['names']; NB=len(names)+10
S=np.array([.1745,1.2084,.0055]);E=np.array([.3674,.9641,.0276]);H=np.array([.496,.777,.015]); nz=lambda x:x/np.linalg.norm(x,axis=-1,keepdims=True)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
W=np.zeros((n,NB));
for j in range(4): np.add.at(W,(np.arange(n),b[:,j]),w[:,j])
AW=np.zeros((len(av),NB))
for j in range(4): np.add.at(AW,(np.arange(len(av)),ab[:,j]),aw[:,j])
AE={}
for sd in 'RL':
    e=np.zeros((len(av),3)); en=np.zeros((len(av),3)); q=d['e'+sd]; k=np.array(q['v']).reshape(-1,3); f=int(q['first']); e[f:f+len(k)]=k; en[f:f+len(k)]=np.array(q['n']).reshape(-1,3); AE[sd]=(e,en)
# 팔 축에서 잰 자리(길이, 두께로 나눈 방향)로 짝을 찾는다 — 두 팔의 굵기가 조금 달라도 같은 자리끼리 만난다
def coord(p):
    q=p*[np.where(p[:,:1]<0,-1,1)[:,0].mean() if False else 1,1,1]; return q
def feat(p,sx):
    q=p*[sx,1,1]; u=nz(E-S); f=nz(H-E); tu=(q-S)@u; tf=(q-E)@f; k=ss(-.03,.03,tf)[:,None]; c=(S+np.outer(tu,u))*(1-k)+(E+np.outer(tf,f))*k; r=q-c; rho=np.linalg.norm(r,axis=1,keepdims=True)
    along=np.where(tf>-.0,tf,tu-np.linalg.norm(E-S)); return np.c_[along,r/np.maximum(rho,1e-5)*.03],tf
out=W.copy(); dv={'R':np.zeros((n,3)),'L':np.zeros((n,3))}; dn={'R':np.zeros((n,3)),'L':np.zeros((n,3))}
for sd,sx in (('R',1),('L',-1)):
    I=np.where(v[:,0]*sx>.15)[0]; J=np.where(av[:,0]*sx>.05)[0]; f,tf=feat(v[I],sx); g,_=feat(av[J],sx)
    for i in range(0,len(I),400):
        dd=((f[i:i+400,None]-g[None])**2).sum(2); kk=np.argpartition(dd,7,axis=1)[:,:8]; ww=np.exp(-np.take_along_axis(dd,kk,1)/(2*.006**2))+1e-12; ww/=ww.sum(1,keepdims=True)
        m=I[i:i+400]; t=tf[i:i+400]; keep=ss(np.linalg.norm(H-E)+.015,np.linalg.norm(H-E)+.05,t)[:,None]
        out[m]=(AW[J[kk]]*ww[:,:,None]).sum(1)*(1-keep)+W[m]*keep
        dv[sd][m]=(AE[sd][0][J[kk]]*ww[:,:,None]).sum(1)*(1-keep); dn[sd][m]=(AE[sd][1][J[kk]]*ww[:,:,None]).sum(1)*(1-keep)
# 원래 팔은 면이 고르지 않다 → 옮겨 온 무게와 굽힌 모양을 살 위에서 한 번 더 고르게 편다(부푼 팔 · 비튼 팔에 주름이 생기지 않게)
for sd,sx in (('R',1),('L',-1)):
    I=np.where(v[:,0]*sx>.15)[0]; p=v[I]; t=((p*[sx,1,1])-E)@nz(H-E); keep=ss(np.linalg.norm(H-E)+.0,np.linalg.norm(H-E)+.05,t)[:,None]
    KN=np.zeros((len(I),32),int);KW=np.zeros((len(I),32))
    for i in range(0,len(I),500):
        dd=((p[i:i+500,None]-p[None])**2).sum(2); kk=np.argpartition(dd,31,axis=1)[:,:32]; KN[i:i+500]=kk; KW[i:i+500]=np.exp(-np.take_along_axis(dd,kk,1)/(2*.011**2))
    KW/=KW.sum(1,keepdims=True)
    for arr in (out,dv[sd],dn[sd]):
        x=arr[I].copy(); y=x
        for _ in range(6): y=np.einsum('nkc,nk->nc',y[KN],KW)
        arr[I]=y*(1-keep)+x*keep
# 비틀림을 팔꿈치에서 손목까지 고르게 나눈다(jx_fore_a 0 → jx_fore_b 절반 → forearm 다)
JX=names+[k+s for s in ('.R','.L') for k in ('jx_elbow','jx_fore_a','jx_fore_b','jx_fore_c','jx_wrist')]
def spread(M,pts):
    M=M.copy()
    for sd,sx in (('R',1),('L',-1)):
        c=[JX.index(k+'.'+sd) for k in ('jx_fore_a','jx_fore_b','forearm')]; t=((pts*[sx,1,1])-E)@nz(H-E)/np.linalg.norm(H-E); s=np.clip((t-.03)/.92,0,1)
        I=np.where((pts[:,0]*sx>.15)&(M[:,c].sum(1)>1e-6))[0]; m=M[np.ix_(I,c)].sum(1); s=s[I]
        M[I,c[0]]=m*np.maximum(0,1-2*s); M[I,c[1]]=m*(1-np.abs(2*s-1)); M[I,c[2]]=m*np.maximum(0,2*s-1)
    return M
out=spread(out,v); LW=spread(AW,av); lo=np.argsort(-LW,axis=1)[:,:4]; lw=np.take_along_axis(LW,lo,1); print('looks lost',(1-lw.sum(1)).max().round(3)); lw/=lw.sum(1,keepdims=True)
o=np.argsort(-out,axis=1)[:,:4]; ow=np.take_along_axis(out,o,1); ow/=ow.sum(1,keepdims=True)
arm=v[:,0].__abs__()>.15
print('lost weight',(1-np.take_along_axis(out,o,1).sum(1)).max().round(3));
nb=b.copy();nw=w.copy(); nb[arm]=o[arm];nw[arm]=ow[arm]
# 팔을 내렸을 때 소매에 가려진 끝 톱니를 안쪽으로 오므린다 → 팔이 소매 안에서 반 바퀴 돌아도 소매 밖으로 비치지 않는다(보이는 살은 그대로)
TUCK=.037; top=np.array(json.load(open(sp+'/dump0.json'))['meshes']['Top_01']['surfaces'][0]['v']).reshape(-1,3); v0=v.copy()
def cyl(p,sx):
    q=p*[sx,1,1]; u=nz(E-S); a=(q-S)@u; r=q-S-np.outer(a,u); return a,r,np.linalg.norm(r,axis=1),np.arctan2(r@np.cross(u,[0,0,1.]),r[:,2])
for sx in (1,-1):
    ta,_,tr,tg=cyl(top,sx); k=(top[:,0]*sx>.15)&(ta>.05)&(ta<.26)&(tr<.12); ta,tg=ta[k],tg[k]
    I=np.where(v[:,0]*sx>.15)[0]; a,r,rho,g=cyl(v[I],sx); I2=np.where(a<.19)[0]
    for i in I2:
        hem=ta[np.abs((tg-g[i]+np.pi)%(2*np.pi)-np.pi)<.2].max()
        if a[i]<hem-.001 and rho[i]>TUCK: v[I[i]]+=r[i]*(TUCK/rho[i]-1)*[sx,1,1]
tuck=np.where(np.abs(v-v0).sum(1)>1e-6)[0]; print('tuck',len(tuck),np.linalg.norm(v-v0,axis=1).max().round(4))
# 소매 속 살: 열린 끝 고리를 어깨 쪽으로 6cm 잇는다
key={};wid=np.array([key.setdefault(tuple(p),len(key)) for p in np.round(v,5)]); WF=wid[F]
E2=np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); K=np.sort(wid[E2],1); u,inv,c=np.unique(K,axis=0,return_inverse=True,return_counts=True); inv=inv.ravel()
nv=[];src=[];tri=[]
for sd,sx in (('R',1),('L',-1)):
    up=nz((E-S)*[sx,1,1]); s=S*[sx,1,1]
    be=E2[(c[inv]==1)]; be=be[(v[be[:,0],0]*sx>.12)&(((v[be[:,0]]-s)@up)<.2)]
    ids={}
    def add(i):
        k=wid[i]
        if k in ids: return ids[k]
        p=v[i]; t=(p-s)@up; c0=s+up*t; r=p-c0; at=[]
        for back,sc in ((.022,.94),(.075,.80)):
            nv.append(s+up*(t-back)+r*sc); src.append(i); at.append(n+len(nv)-1)
        ids[k]=at; return at
    for a,bb in be:
        p,q=add(a),add(bb)
        # 원래 면의 모서리 (a→bb) 를 반대로 돌아 이어야 같은 쪽을 본다
        tri+=[[bb,a,p[0]],[bb,p[0],q[0]],[q[0],p[0],p[1]],[q[0],p[1],q[1]]]
    print(sd,'edge',len(be),'ring',len(ids))
nv=np.array(nv);src=np.array(src);tri=np.array(tri)
iu={sd:names.index('upper_arm.'+sd) for sd in 'RL'}
rb=np.array([[iu['R' if p[0]>0 else 'L']]*2+[0,0] for p in nv]); rw=np.tile([.5,.5,0,0],(len(nv),1))
json.dump({'tuck':tuck.tolist(),'tuckv':v[tuck].round(5).ravel().tolist(),'lb':lo.ravel().tolist(),'lw':lw.round(5).ravel().tolist(),'count':n,'b':np.vstack([nb,rb]).ravel().tolist(),'w':np.vstack([nw,rw]).round(5).ravel().tolist(),'extra':nv.round(5).ravel().tolist(),'src':src.tolist(),'tri':tri.ravel().tolist(),
  **{'elbow'+sd:{'i':np.where(np.abs(dv[sd]).sum(1)>1e-5)[0].tolist()} for sd in 'RL'},**{'ev'+sd:dv[sd][np.abs(dv[sd]).sum(1)>1e-5].round(5).ravel().tolist() for sd in 'RL'},**{'en'+sd:dn[sd][np.abs(dv[sd]).sum(1)>1e-5].round(3).ravel().tolist() for sd in 'RL'}},open(sp+'/draft/base_arm.json','w'))
print('elbow n',(np.abs(dv['R']).sum(1)>1e-5).sum(),'max',np.linalg.norm(dv['R'],axis=1).max())
