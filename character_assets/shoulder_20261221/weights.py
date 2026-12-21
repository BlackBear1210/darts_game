import json,sys
import numpy as np
sp=sys.argv[1]
P=dict(top=(.118,1.268),pit=(.172,1.085),rt=.062,rb=.036)
for a in sys.argv[2:]:
    k,v=a.split('='); P[k]=float(v)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
for who in (0,1,2,3):
    d=json.load(open(f'{sp}/dump{who}.json')); B={k:np.array(v) for k,v in d['bones'].items()}
    m=d['meshes']['Top_01']; names=list(m['binds']); s=m['surfaces'][0]
    v=np.array(s['v']).reshape(-1,3); n=len(v)
    b=np.array(s['b']).reshape(n,-1).astype(int); w=np.array(s['w']).reshape(n,-1)
    extra=[f'{x}.{sd}' for sd in 'RL' for x in ('jx_sh_half','jx_sh_full')]
    allb=names+extra; W=np.zeros((n,len(allb)))
    for j in range(b.shape[1]): np.add.at(W,(np.arange(n),b[:,j]),w[:,j])
    for sd,sx in (('R',1),('L',-1)):
        q=v*[sx,1,1]; side=q[:,0]>0.0
        S=B['upper_arm.R']; E=B['forearm.R']; ax=(E-S)/np.linalg.norm(E-S); t=(q-S)@ax
        a=np.array(P['top']);c=np.array(P['pit']); e=(c-a)/np.linalg.norm(c-a); nn=np.array([-e[1],e[0]])
        rel=q[:,:2]-a; dist=rel@nn; along=np.clip((rel@e)/np.linalg.norm(c-a),0,1)
        r=P['rt']+(P['rb']-P['rt'])*along
        s1=ss(-r,.35*r,dist); s2=ss(-.35*r,r,dist)
        tw=ss(.06,.17,t)
        iu=allb.index('upper_arm.'+sd)
        rest=W.copy(); rest[:,iu]=0
        # 팔을 빼고 남은 몸통 몫(없으면 가슴)
        tot=rest.sum(1); rest[tot<1e-3]=0; rest[tot<1e-3,allb.index('chest')]=1; rest/=rest.sum(1,keepdims=True)
        new=rest*(1-s1)[:,None]
        new[:,allb.index('jx_sh_half.'+sd)]+=s1-s2
        new[:,allb.index('jx_sh_full.'+sd)]+=s2*(1-tw); new[:,iu]+=s2*tw
        f=ss(P.get('f0',.2),P.get('f1',.75),along)[:,None]; mixed=W*(1-f)+new*f
        W[side]=mixed[side]
    # 소매는 위팔 대신 jx_sh_full 에 붙인다(비틀림만 덜 따라간다)
    for sd in 'RL': W[:,allb.index('jx_sh_full.'+sd)]+=W[:,allb.index('upper_arm.'+sd)]; W[:,allb.index('upper_arm.'+sd)]=0
    o=np.argsort(-W,axis=1)[:,:4]; ww=np.take_along_axis(W,o,1); ww/=ww.sum(1,keepdims=True)
    json.dump({'binds':allb,'b':o.ravel().tolist(),'w':ww.round(5).ravel().tolist()},open(f'{sp}/draft/top{who}.json','w'))
print('ok')
