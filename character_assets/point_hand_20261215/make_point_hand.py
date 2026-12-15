"""2단계: 가리키는 손 = 중지·약지·새끼는 쥔 손(grip)에서 더 접고, 검지·엄지는 편 손(open)에서 곧게 편다."""
import heapq, json, sys
from pathlib import Path
import numpy as np
D = Path(sys.argv[1])          # dump_hand.gd 가 쓴 폴더. 결과 point.bin 도 여기에 쓴다.
V = lambda name: np.fromfile(D / f"hand_{name}.bin", dtype=np.float32).reshape(-1, 3).astype(float)
info = json.load(open(D / "bones.json"))
first, n = info["first"], info["count"]
idx = np.fromfile(D / "hand_index.bin", dtype=np.int32).reshape(-1, 3)
tri = idx[((idx >= first) & (idx < first + n)).all(1)] - first
B = {k: np.array(v) for k, v in info.items()}
hand = B["hand.R"]
y = B["middle_01.R"] - hand; y /= np.linalg.norm(y)
x = np.array([0, 0, 1.0]); x -= y * x.dot(y); x /= np.linalg.norm(x); z = np.cross(x, y)
R = np.stack([x, y, z])                      # 손 좌표: +y 손가락 끝, -x 엄지 쪽, +z 손등
loc = lambda P: (P - hand) @ R.T
opn, grip = loc(V("open")), loc(V("grip"))

nb = [dict() for _ in range(n)]
for t in tri:
    for a, b in ((0, 1), (1, 2), (2, 0)):
        i, j = t[a], t[b]; w = np.linalg.norm(opn[i] - opn[j]); nb[i][j] = w; nb[j][i] = w

def geo(src):
    d = np.full(n, 9.0); d[src] = 0; h = [(0.0, src)]
    while h:
        e, i = heapq.heappop(h)
        if e > d[i]: continue
        for j, w in nb[i].items():
            if e + w < d[j]: d[j] = e + w; heapq.heappush(h, (e + w, j))
    return d

def tip(xlo, xhi, ylo=0.0):
    m = np.where((opn[:, 0] > xlo) & (opn[:, 0] < xhi) & (opn[:, 1] > ylo))[0]
    return m[np.argmax(opn[m, 1])]
def thumb_tip(): return int(np.argmin(opn[:, 2]))   # 편 손에서 손바닥 쪽으로 가장 나온 점
tips = {"thumb": thumb_tip(), "index": tip(-.068, -.047), "middle": tip(-.04, -.01), "ring": tip(.005, .03), "pinky": tip(.045, .07)}
G = {k: geo(v) for k, v in tips.items()}
for k, v in tips.items(): print(k, opn[v].round(3))
names = list(tips); dist = np.stack([G[k] for k in names])
owner = dist.argmin(0)

def smooth(w, k):
    for _ in range(k):
        w = np.array([0.5 * w[i] + 0.5 * np.mean([w[j] for j in nb[i]]) if nb[i] else w[i] for i in range(n)])
    return w
# 손가락 길이 안쪽은 또렷하게, 손바닥에서만 부드럽게 섞는다.
straight = np.isin(owner, [0, 1]).astype(float)
soft = smooth(straight, 14)
near = np.clip((dist.min(0) - 0.065) / 0.03, 0, 1)
w = straight * (1 - near) + soft * near
P0 = grip * (1 - w[:, None]) + opn * w[:, None]

def turn(P, weight, pivot, axis, deg):
    a = np.radians(deg) * weight; u = axis / np.linalg.norm(axis); q = P - pivot
    c, s = np.cos(a)[:, None], np.sin(a)[:, None]
    return pivot + q * c + np.cross(u, q) * s + u * (q @ u)[:, None] * (1 - c)
ss = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))

def ring(P, f, at, width=0.008):
    m = (np.abs(G[f] - at) < width) & (owner == names.index(f)); return P[m].mean(0)

def along(f, at, half):                       # 손끝 쪽 1 → 뿌리 쪽 0
    k = names.index(f); d = G[f] + np.where(owner == k, 0, 0.5 * np.clip(G[f] - dist.min(0), 0, None) * 4)
    return ss((at + half - d) / (2 * half))

def straighten(P, f, stops, amount, half=0.010):
    for at in stops:
        a, b, c = ring(P, f, at + 0.02), ring(P, f, at), ring(P, f, max(at - 0.022, 0.006))
        u, v = b - a, c - b; ax = np.cross(u, v); ang = np.degrees(np.arctan2(np.linalg.norm(ax), u @ v))
        print(f, "bend", at, round(ang, 1)); P = turn(P, along(f, at, half), b, ax, -ang * amount)
    return P

def curl(P, f, stops):                        # 손가락을 손바닥(-z) 쪽으로 접는 축(-x)으로 더 만다. 끝마디부터.
    for at, deg in stops:
        P = turn(P, along(f, at, 0.012), ring(P, f, at), np.array([-1.0, 0, 0]), deg)
    return P

def knuckle(P, deg):                          # 중지~새끼 뿌리 관절 줄을 축으로 세 손가락을 함께 접는다.
    if deg == 0: return P
    A, C = np.array([-0.022, KY[0], 0.0]), np.array([0.050, KY[1], 0.0])
    line = A[1] + (opn[:, 0] - A[0]) / (C[0] - A[0]) * (C[1] - A[1])
    m = (np.abs(opn[:, 1] - line) < 0.012) & (opn[:, 0] > -0.04) & (w < 0.5)
    A[2] = C[2] = (opn[m, 2].min() + opn[m, 2].max()) / 2
    t = ss((opn[:, 1] - line + 0.014) / 0.030) * (1 - w)
    return turn(P, t, A, A - C, deg)
KY = (0.108, 0.088)

def build(target, amount, CURL, KN=0):
    P = straighten(P0.copy(), "index", (0.030, 0.056, 0.085), 0.75)
    b, c = ring(P, "index", 0.085), ring(P, "index", 0.008)   # 검지는 손등과 나란히 똑바로 앞으로
    d = (c - b) / np.linalg.norm(c - b); t = np.array((-0.06, 1.0, 0.0)); t /= np.linalg.norm(t)
    P = turn(P, along("index", 0.085, 0.014), b, np.cross(d, t), np.degrees(np.arccos(d @ t)))
    for f in ("middle", "ring", "pinky"): P = curl(P, f, CURL if f != "pinky" else tuple((a, d * 0.8) for a, d in CURL))
    P = knuckle(P, KN)
    P = straighten(P, "thumb", (0.030,), 0.6)
    b, c = ring(P, "thumb", 0.078), ring(P, "thumb", 0.008)
    d = (c - b) / np.linalg.norm(c - b); t = np.array(target, float); t /= np.linalg.norm(t)
    ax = np.cross(d, t); ang = np.degrees(np.arctan2(np.linalg.norm(ax), d @ t)); print("thumb dir", d.round(2), "turn", round(ang * amount, 1))
    return turn(P, along("thumb", 0.078, 0.032), b, ax, ang * amount)
# 2026-12-15 사용자 확정 시안: 엄지는 옆으로 다 펴고, 세 손가락은 뿌리 관절까지 접어 주먹으로 만다.
P = build((-1, 0.35, -0.15), 1.0, ((0.030, 45), (0.056, 55), (0.085, 12)), 42)
assert np.isfinite(P).all()
(P @ R + hand).astype(np.float32).tofile(D / "point.bin")
