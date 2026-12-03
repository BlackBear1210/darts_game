extends CanvasLayer
## [2026-11-29 사용자 요청 ③] "음식이나 술에 맞으면 화면에 음식 또는 술이 묻음. 화면이 살짝 가려짐(음식 종류마다 다양하게)."
## [2026-12-04 사용자 요청 ①] "화면의 양 사이드에 얼룩지게 묻어야 하고, 하이바(헬멧 바이저)에 진흙이나 물이 튀는 느낌.
##   너무 시야를 가리진 말고 느낌 있게." → 다시 만들었다(예전: 화면 가운데 가까이에 큰 스티커 덩어리 3~4개).
##
## 흐름: 방장이 음식·음료가 사람에게 맞은 것을 판정하면(LoungeWorld._hit_player · 근처에서 병이 깨짐 _break)
##   "lounge_splat" 이벤트를 모두에게 보내고, **맞은 사람 화면에서만** 이 층에 묻는다(LoungeWorld._play_splat → splat()).
##   부르는 쪽(splat(look, side, seed))은 그대로다 — 그리는 방식만 바뀌었다.
##
## 바이저에 묻는 모양(그림 파일 없이 셰이더 하나 SPLAT_SHADER):
##   · 한 번 맞으면 **왼쪽·오른쪽 가장자리 띠(화면 너비의 BAND씩)에 둘 다** 묻는다. 날아온 쪽이 진하고 크게(세기 1.0),
##     반대쪽은 튄 방울 위주로 옅게(0.55). 정면이면 양쪽이 비슷하다.
##   · 띠 하나 = ① 큰 자국(진흙 튄 별 모양: 덩어리 + 사방으로 뻗은 줄기 + 끝 방울)
##              ② 흩뿌린 방울 18개(충격 방향으로 길쭉하고 꼬리는 자국 쪽 — 튄 진흙·물방울)
##              ③ 바이저 얼룩막(가장자리에 뿌옇게 번진 얇은 막 — 뒤 화면을 흐리게 비춘다)
##              ④ 바람 흐름(run): 시간이 지나면 방울 절반과 큰 자국 줄기가 바깥(화면 끝)·조금 아래로 밀려 흐르며 젖은 줄을 남긴다
##                 (달리는 오토바이 바이저에 물이 옆으로 밀려 나가는 느낌). 크림은 무거워서 거의 안 흐른다.
##   · 띠 안쪽 끝(화면 가운데 쪽)은 부드럽게 사라진다 → 화면 가운데 약 1/3 은 항상 깨끗하다(조준 방해 없음).
## 재질(종류마다 다르게):
##   SAUCE 소스(햄버거·핫도그) — 케첩 빨강 + 머스터드 노랑 줄무늬, 반짝이는 두꺼운 진흙처럼
##   CREAM 크림(크림파이) — 하얗고 두꺼운 덩어리 + 파이 껍질 부스러기, 무광, 거의 안 흐름
##   LIQUID 액체(병·맥주잔·슬러시) — 뒤 화면이 렌즈처럼 휘어 비치는 물방울, 어두운 테두리 + 반짝이는 점,
##          맥주는 큰 자국 테두리에 거품. 빨리 흐른다
##   CRUMBS 부스러기(감자튀김) — 기름 얼룩(반투명) + 튀김 조각들이 붙었다가 하나씩 떨어짐 + 케첩 한 방울
##   FROSTING 설탕옷(도넛) — 분홍 설탕옷 + 알록달록 스프링클
## 시간이 지나면 옅어지고, 마우스를 흔들면(시선 돌리기) 더 빨리 닦인다(_input).
## 설정: "움직임 줄이기"면 흐르기·떨어지기를 끄고, "화면 효과" 끔이면 작고 옅게만 묻는다.

const Preferences = preload("res://ui/player_preferences.gd")
const Sfx = preload("res://art/audio/sfx.gd")

const SAUCE := 0
const CREAM := 1
const LIQUID := 2
const CRUMBS := 3
const FROSTING := 4

## 묻는 모양표. shape = 위 모양 · main/second = 두 색 · life = 남는 초 · size = 자국 크기 배율(1 = 보통)
## flow = 바람에 밀려 흐르는 빠르기(1초에 0~1, 1이면 다 흐름)
const LOOKS := {
	"burger": {"shape": SAUCE, "main": Color("c62a1d"), "second": Color("f2b51c"), "life": 5.2, "size": 0.95, "flow": 0.2},
	"hotdog": {"shape": SAUCE, "main": Color("d8341d"), "second": Color("f6c61f"), "life": 5.0, "size": 0.9, "flow": 0.24},
	"pie": {"shape": CREAM, "main": Color("fff4e2"), "second": Color("bf7a35"), "life": 6.5, "size": 1.15, "flow": 0.08},
	"donut": {"shape": FROSTING, "main": Color("ff7fbd"), "second": Color("fff7fb"), "life": 5.5, "size": 0.9, "flow": 0.1},
	"fries": {"shape": CRUMBS, "main": Color("e6a93a"), "second": Color("c62a1d"), "life": 4.6, "size": 1.0, "flow": 0.18},
	"beer": {"shape": LIQUID, "main": Color("f2b23a"), "second": Color(1.0, 0.97, 0.88, 0.95), "life": 4.6, "size": 1.05, "flow": 0.5},
	"soda": {"shape": LIQUID, "main": Color("74d6ff"), "second": Color(0.92, 0.98, 1.0, 0.4), "life": 4.0, "size": 1.0, "flow": 0.55},
	"slushie": {"shape": LIQUID, "main": Color("ff4f8a"), "second": Color(1.0, 0.85, 0.95, 0.55), "life": 5.0, "size": 1.0, "flow": 0.35},
}
## 가장자리 띠 너비(화면 너비 비율). 왼쪽 0~BAND · 오른쪽 (1−BAND)~1. 띠 안쪽 30%쯤에서 부드럽게 사라진다.
const BAND: float = 0.36
## 날아온 쪽 · 반대쪽 세기(크기·진하기).
const NEAR_STRENGTH: float = 1.0
const FAR_STRENGTH: float = 0.55
const FRONT_STRENGTH: float = 0.82
## 한꺼번에 남겨 두는 띠 수(맞을 때마다 2장). 넘치면 오래된 것부터 지운다 — 연달아 맞아도 무거워지지 않게.
const MAX_LAYERS: int = 6
## 처음 퍼지는 시간(초) — 철퍽 붙는 순간.
const GROW_SECONDS: float = 0.12
## 마우스 이동 1px 당 닦이는 시간(초). 화면 두세 번 크게 휘두르면(약 2500px) 4초쯤 빨리 사라진다.
const WIPE_PER_PIXEL: float = 0.0016

const SPLAT_SHADER := """
shader_type canvas_item;
render_mode blend_mix, unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform int shape = 0;
uniform vec4 main_color : source_color = vec4(0.78, 0.16, 0.1, 1.0);
uniform vec4 second_color : source_color = vec4(0.95, 0.7, 0.1, 1.0);
uniform float seed = 1.0;
// 0 = 왼쪽 띠(화면 왼쪽 끝이 바깥) · 1 = 오른쪽 띠(거울로 뒤집어 같은 식을 쓴다)
uniform float outer = 0.0;
// 띠 너비 / 화면 높이 · 화면 높이 / 720 (해상도가 달라도 명암 굵기가 같게)
uniform float band_w = 0.64;
uniform float px_scale = 1.0;
uniform float strength = 1.0;
uniform float grow = 1.0;
uniform float run = 0.0;
uniform float fall = 0.0;
uniform float fade = 1.0;
uniform float clock = 0.0;

float hash(float n) { return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}
float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.000001), 0.0, 1.0);
	return length(pa - ba * h);
}
// 돌린 막대(튀김 조각·스프링클)까지 거리. 안쪽이 음수.
float stick(vec2 p, vec2 c, float angle, vec2 half_size) {
	vec2 q = p - c;
	float s = sin(angle);
	float k = cos(angle);
	q = vec2(k * q.x + s * q.y, -s * q.x + k * q.y);
	vec2 d = abs(q) - half_size;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}
vec3 sprinkle_color(float r) {
	if (r < 0.25) { return vec3(0.35, 0.8, 1.0); }
	if (r < 0.5) { return vec3(1.0, 0.92, 0.35); }
	if (r < 0.75) { return vec3(0.55, 0.95, 0.55); }
	return vec3(0.75, 0.5, 1.0);
}
// 겹쳐 칠하기(위 top 을 아래 under 위에).
vec4 over(vec4 top, vec4 under) {
	float a = top.a + under.a * (1.0 - top.a);
	vec3 c = (top.rgb * top.a + under.rgb * under.a * (1.0 - top.a)) / max(a, 0.0001);
	return vec4(c, a);
}

void fragment() {
	// q = (화면 끝에서 안쪽으로 잰 거리, 위에서 아래로) — 둘 다 화면 높이 단위.
	vec2 q = vec2(mix(UV.x, 1.0 - UV.x, outer) * band_w, UV.y);
	bool thick = shape == 1;
	bool wet = shape == 2 || shape == 3;
	float s = strength;
	float g = grow;
	// 큰 자국 자리: 화면 끝에서 0.08~0.21, 높이 30~70%.
	vec2 c0 = vec2(mix(0.08, 0.21, hash(1.3)), mix(0.30, 0.70, hash(2.9)));
	float R = mix(0.058, 0.08, hash(4.1)) * s;
	// 바람(0~1): 바깥(−x)·조금 아래로 민다. 크림은 무거워서 1/4 만.
	float wind = run * (thick ? 0.25 : 1.0);
	float f = 0.0;

	// ① 큰 자국 — 덩어리 4개.
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		vec2 c = c0;
		float r = R;
		if (i > 0) {
			c += (vec2(hash(fi * 1.7 + 3.0), hash(fi * 2.3 + 5.0)) - 0.5) * R * 1.7;
			r = R * mix(0.42, 0.68, hash(fi * 3.1));
		}
		r *= g;
		vec2 d = q - c;
		f += r * r / (dot(d, d) + 0.00001);
	}
	// ② 사방으로 뻗은 줄기 9개 + 끝 방울(진흙이 바이저에 철퍽 튄 별 모양).
	for (int i = 0; i < 9; i++) {
		float fi = float(i);
		float a = (fi + hash(fi * 5.7) * 0.7) / 9.0 * 6.2832;
		vec2 dir = vec2(cos(a), sin(a));
		vec2 tip = c0 + dir * R * mix(1.25, 2.5, hash(fi * 6.3)) * g;
		float w = R * mix(0.09, 0.16, hash(fi * 7.1)) * g;
		float dl = seg(q, c0, tip);
		f += w * w / (dl * dl + 0.00001) * 0.6;
		float tr = R * mix(0.14, 0.27, hash(fi * 8.9)) * g;
		vec2 e = q - tip;
		f += tr * tr / (dot(e, e) + 0.00001);
	}
	// ③ 흩뿌린 방울 18개 — 충격 방향으로 길쭉, 꼬리는 자국 쪽. 절반은 바람에 밀려 흐르며 젖은 줄(streak)을 남긴다.
	float streak = 0.0;
	for (int i = 0; i < 18; i++) {
		float fi = float(i);
		float a = hash(fi * 1.9 + 11.0) * 6.2832;
		vec2 u = vec2(cos(a), sin(a));
		vec2 p0 = c0 + u * R * mix(2.2, 5.6, hash(fi * 2.7 + 13.0)) * mix(0.6, 1.0, g);
		float r = mix(0.0035, 0.011, pow(hash(fi * 3.7 + 17.0), 1.6)) * (0.55 + 0.45 * s) * g;
		float moving = step(0.45, hash(fi * 4.9 + 19.0));
		vec2 p = p0 + vec2(-1.0, 0.28) * wind * mix(0.05, 0.17, hash(fi * 5.3 + 23.0)) * moving;
		vec2 d = q - p;
		float along = dot(d, u);
		float across = dot(d, vec2(-u.y, u.x));
		f += r * r / (along * along / 2.4 + across * across + 0.00001);
		float tail = seg(q, p, p - u * r * 3.2);
		f += (r * 0.42) * (r * 0.42) / (tail * tail + 0.00001);
		if (moving > 0.5) {
			// 흐른 자리: 살짝 구불구불하고(바이저 위 물길), 방울에서 멀수록(먼저 지나간 곳) 옅다.
			vec2 wq = q + vec2(0.0, sin(q.x * 90.0 + fi * 2.3) * r * 0.35);
			float ws = seg(wq, p0, p);
			float near_drop = 1.0 - 0.75 * clamp(length(q - p) / max(length(p - p0), 0.0001), 0.0, 1.0);
			streak = max(streak, (1.0 - smoothstep(r * 0.2, r * 0.7, ws)) * near_drop);
		}
	}
	// 큰 자국에서도 세 줄기가 바람에 밀려 바깥으로 흐른다.
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		vec2 start = c0 + (vec2(hash(fi * 9.1 + 29.0), hash(fi * 9.7 + 31.0)) - 0.5) * R * 1.2;
		vec2 end = start + vec2(-1.0, 0.35 + hash(fi * 3.3) * 0.5) * wind * R * mix(1.2, 2.6, hash(fi * 7.7 + 37.0));
		float w = R * 0.15 * g;
		float dl = seg(q, start, end);
		f += w * w / (dl * dl + 0.00001) * 0.7;
		vec2 e = q - end;
		f += (w * 1.3) * (w * 1.3) / (dot(e, e) + 0.00001);
	}

	// 입체감: 세기(f)를 높이로 보고 화면 기울기로 면 방향을 만든다 → 빛 · 반짝임 · 렌즈 굴절.
	// 테두리만 울퉁불퉁(fr) · 면 방향은 매끈한 f 로(울퉁불퉁한 값을 미분하면 2x2 픽셀 계단이 생긴다).
	float fr = f * (0.84 + 0.32 * noise(q * 38.0 + vec2(seed * 3.1, seed)));
	float inside = smoothstep(0.94, 1.06, fr);
	float h = smoothstep(1.0, thick ? 3.4 : 2.4, f);
	vec2 grad = vec2(dFdx(h), dFdy(h)) * (thick ? 20.0 : 30.0) * px_scale;
	vec3 n = normalize(vec3(-grad, 1.0));
	vec3 light = normalize(vec3(-0.45, -0.6, 0.66));
	float diffuse = clamp(dot(n, light), 0.0, 1.0);
	float spec = pow(clamp(dot(reflect(-light, n), vec3(0.0, 0.0, 1.0)), 0.0, 1.0), thick ? 9.0 : 32.0);
	vec3 base = main_color.rgb;
	vec3 behind = textureLod(screen_tex, SCREEN_UV + grad * 0.012, 1.2).rgb;
	vec3 blur = textureLod(screen_tex, SCREEN_UV, 3.0).rgb;
	vec3 col;
	float alpha;
	if (wet) {
		// 물·기름: 뒤 화면이 렌즈처럼 휘어 비친다 · 가장자리(표면장력 테두리)는 어둡게 · 반짝이는 점.
		float rim = 1.0 - smoothstep(1.0, 1.4, fr);
		col = behind * mix(vec3(1.0), base * 1.4, shape == 3 ? 0.4 : 0.5) + base * 0.05;
		col *= 1.0 - rim * 0.28;
		col += vec3(spec) * 0.95;
		alpha = inside * (shape == 3 ? 0.58 : 0.74);
		if (shape == 2 && second_color.a > 0.8) {
			// 맥주 거품: 큰 자국 테두리 쪽 크림색.
			float core = 1.0 - smoothstep(R, R * 1.7, length(q - c0));
			float foam = rim * core * smoothstep(0.3, 0.62, noise(q * 34.0 + seed));
			col = mix(col, second_color.rgb, foam * 0.9);
			alpha = max(alpha, inside * foam);
		}
		// 작은 기포(천천히 위로).
		col += vec3(smoothstep(0.88, 0.97, noise(q * 55.0 + vec2(0.0, clock * 0.6))) * h * 0.2);
	} else {
		if (shape == 0) {
			// 소스: 케첩 위에 머스터드 줄무늬.
			float m = smoothstep(0.56, 0.63, noise(vec2(q.x * 26.0, q.y * 10.0) + vec2(seed, 0.0)));
			base = mix(base, second_color.rgb, m);
		} else if (shape == 1) {
			// 크림: 파이 껍질 부스러기.
			base = mix(base, second_color.rgb, smoothstep(0.84, 0.9, noise(q * 130.0 + seed * 3.0)));
		} else if (shape == 4) {
			// 설탕옷: 스프링클.
			vec2 cell = floor(q * 70.0);
			vec2 local = fract(q * 70.0) - 0.5;
			if (hash2(cell) > 0.62) {
				float d = stick(local, vec2(0.0), hash2(cell + 3.1) * 3.14159, vec2(0.26, 0.075));
				base = mix(base, sprinkle_color(hash2(cell + 7.0)), smoothstep(0.03, -0.03, d) * smoothstep(1.2, 1.6, fr));
			}
		}
		col = base * (0.58 + 0.5 * diffuse) + vec3(spec) * (thick ? 0.2 : 0.7);
		alpha = inside * main_color.a * (thick ? 0.97 : 0.93);
	}
	if (shape == 3) {
		// 감자튀김: 기름 얼룩 위에 튀김 조각 8개(fall 이 오르면 하나씩 떨어짐) + 케첩 한 방울.
		// 케첩: 작은 덩어리 셋 + 짧은 줄기 넷(작은 튄 자국) — 동그라미 하나로 보이지 않게.
		vec2 kc = c0 + vec2(0.035, -0.045) * s;
		float kf = 0.0;
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			vec2 kd = q - (kc + (vec2(hash(fk * 4.3 + 61.0), hash(fk * 5.9 + 67.0)) - 0.5) * R * 0.45);
			float kr = R * mix(0.12, 0.2, hash(fk * 6.7 + 71.0)) * g;
			kf += kr * kr / (dot(kd, kd) + 0.00001);
		}
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float ka = hash(fk * 7.3 + 73.0) * 6.2832;
			vec2 ktip = kc + vec2(cos(ka), sin(ka)) * R * mix(0.35, 0.65, hash(fk * 8.1 + 79.0)) * g;
			float kw = R * 0.045 * g;
			float kl = seg(q, kc, ktip);
			kf += kw * kw / (kl * kl + 0.00001);
			vec2 ke = q - ktip;
			kf += (kw * 1.6) * (kw * 1.6) / (dot(ke, ke) + 0.00001);
		}
		float ketchup = smoothstep(0.94, 1.06, kf * (0.84 + 0.32 * noise(q * 40.0 + seed)));
		col = mix(col, second_color.rgb * (0.7 + 0.45 * diffuse) + vec3(spec) * 0.6, ketchup);
		alpha = max(alpha, ketchup * 0.95);
		for (int i = 0; i < 8; i++) {
			float fi = float(i);
			float leave = smoothstep(hash(fi * 8.3) * 0.6, hash(fi * 8.3) * 0.6 + 0.35, fall);
			vec2 c = c0 + (vec2(hash(fi * 1.7 + 41.0), hash(fi * 2.3 + 43.0)) - 0.5) * R * vec2(3.4, 4.8);
			c.y += leave * leave * 0.6;
			float ang = hash(fi * 3.9 + 47.0) * 3.14159;
			vec2 hs = vec2(mix(0.022, 0.04, hash(fi * 5.3 + 53.0)), mix(0.005, 0.0075, hash(fi * 6.1 + 59.0))) * (0.7 + 0.3 * s) * g;
			float d = stick(q, c, ang, hs);
			float body = smoothstep(0.0015, -0.0015, d) * (1.0 - leave);
			vec2 lq = q - c;
			float tip = abs(cos(ang) * lq.x + sin(ang) * lq.y) / hs.x;
			vec3 fry = mix(vec3(0.98, 0.8, 0.38), vec3(0.72, 0.45, 0.16), smoothstep(0.6, 1.0, tip));
			col = mix(col, fry * (0.8 + 0.3 * smoothstep(0.0, 0.004, -d)), body);
			alpha = max(alpha, body);
		}
	}
	// ③ 바이저 얼룩막: 가장자리에 뿌옇게 번진 얇은 막(큰 자국 높이 둘레). 뒤 화면을 흐리게 비춘다.
	float edge = (0.13 + 0.07 * noise(vec2(q.y * 5.0, seed * 1.3))) * s;
	float film = (1.0 - smoothstep(edge * 0.25, edge, q.x)) * exp(-pow((q.y - c0.y) / 0.32, 2.0));
	film *= (0.45 + 0.55 * noise(q * 14.0 + seed * 2.0)) * 0.34 * g;
	vec3 film_col = wet ? blur * mix(vec3(1.0), main_color.rgb, 0.45) * 1.05 : mix(blur, main_color.rgb * 0.7, 0.55);
	// ④ 흐른 자리 젖은 줄.
	vec3 streak_col = wet ? behind * mix(vec3(1.0), main_color.rgb * 1.3, 0.5) + vec3(0.06) : main_color.rgb * 0.72;
	vec4 res = vec4(film_col, film);
	res = over(vec4(streak_col, streak * wind * (wet ? 0.5 : 0.6)), res);
	res = over(vec4(col, alpha), res);
	// 띠 안쪽 끝(화면 가운데 쪽)은 부드럽게 사라진다 → 가운데는 늘 깨끗하다.
	res.a *= (1.0 - smoothstep(band_w * 0.66, band_w * 0.96, q.x)) * fade;
	COLOR = res;
}
"""

var _shader: Shader
## 묻은 띠들: {"node": ColorRect, "born": 시각, "life", "flow", "shape", "extra": 닦인 시간}
var _splats: Array[Dictionary] = []
var _clock: float = 0.0
var _root: Control


func _init() -> void:
	# 이름표(8) 위 · 라운지 HUD(10) 아래 — 점수·키 안내 글자는 묻은 것 위에 그대로 읽힌다.
	layer = 9
	name = "ScreenSplat"


func _ready() -> void:
	_shader = Shader.new()
	_shader.code = SPLAT_SHADER
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_warm_up()


## 처음 맞는 순간 셰이더를 만드느라 한 프레임 멈추지 않게, 들어올 때 안 보이는 1px 판으로 한 번 그려 둔다.
func _warm_up() -> void:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2.ONE
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter("fade", 0.0)
	rect.material = material
	_root.add_child(rect)
	get_tree().create_timer(0.5).timeout.connect(rect.queue_free)


## 화면에 묻힌다. look = LOOKS 키(burger·pie·beer …) · side = 날아온 쪽(−1 왼쪽 · 0 정면 · +1 오른쪽) · seed = 모양 씨앗(방장이 정한다).
## 양쪽 띠에 둘 다 묻힌다(날아온 쪽이 진하게).
func splat(look: String, side: int, seed_value: int) -> void:
	if not LOOKS.has(look) or _root == null:
		return
	var spec: Dictionary = LOOKS[look]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var calm: float = 1.0 if Preferences.visual_effects else 0.68
	for band in [-1, 1]:
		var strength: float = FRONT_STRENGTH
		if side != 0:
			strength = NEAR_STRENGTH if band == side else FAR_STRENGTH
		strength *= float(spec.size) * calm * rng.randf_range(0.92, 1.08)
		_add(spec, band, strength, rng.randf_range(1.0, 99.0))
	while _splats.size() > MAX_LAYERS:
		(_splats[0].node as Node).queue_free()
		_splats.remove_at(0)
	# 철퍽 소리(내 화면에서만 — 맞은 소리 thunk 는 방장 fx 가 이미 모두에게 낸다).
	if Preferences.sfx > 0.0:
		Sfx.play(self, "pop" if int(spec.shape) != LIQUID else "swish", linear_to_db(maxf(0.0001, Preferences.sfx)) - 4.0, rng.randf_range(0.7, 0.85))


## 띠 하나(band −1 = 왼쪽 · +1 = 오른쪽). 화면 크기가 바뀌어도 띠가 따라가게 앵커로 붙인다.
func _add(spec: Dictionary, band: int, strength: float, seed_value: float) -> void:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.anchor_top = 0.0
	rect.anchor_bottom = 1.0
	rect.anchor_left = 0.0 if band < 0 else 1.0 - BAND
	rect.anchor_right = BAND if band < 0 else 1.0
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter("shape", int(spec.shape))
	material.set_shader_parameter("main_color", spec.main)
	material.set_shader_parameter("second_color", spec.second)
	material.set_shader_parameter("seed", seed_value)
	material.set_shader_parameter("outer", 0.0 if band < 0 else 1.0)
	material.set_shader_parameter("strength", strength)
	material.set_shader_parameter("grow", 0.0)
	rect.material = material
	_root.add_child(rect)
	_splats.append({"node": rect, "born": _clock, "life": float(spec.life) * (1.0 if strength > 0.7 else 0.85),
		"flow": float(spec.flow), "shape": int(spec.shape), "extra": 0.0})


## 다 지운다(경기 전환·방 나가기·시험).
func clear() -> void:
	for splat_data in _splats:
		(splat_data.node as Node).queue_free()
	_splats.clear()


func active() -> bool:
	return not _splats.is_empty()


func _process(delta: float) -> void:
	_clock += delta
	if _splats.is_empty():
		return
	var calm: bool = Preferences.reduced_motion
	for index in range(_splats.size() - 1, -1, -1):
		var data: Dictionary = _splats[index]
		var age: float = _clock - float(data.born) + float(data.extra)
		var life: float = data.life
		var rect: ColorRect = data.node
		if age >= life:
			rect.queue_free()
			_splats.remove_at(index)
			continue
		var material := rect.material as ShaderMaterial
		var height: float = maxf(rect.size.y, 1.0)
		material.set_shader_parameter("band_w", rect.size.x / height)
		material.set_shader_parameter("px_scale", height / 720.0)
		# 철퍽: 0.12초 동안 빠르게 퍼지며 살짝 넘쳤다가 자리 잡는다.
		var t: float = clampf((_clock - float(data.born)) / GROW_SECONDS, 0.0, 1.0)
		material.set_shader_parameter("grow", ease(t, 0.35) + sin(t * PI) * 0.1)
		# 바람 흐름은 처음 0.25초 뒤부터(붙은 다음에 밀려 나간다).
		material.set_shader_parameter("run", 0.0 if calm else clampf((age - 0.25) * float(data.flow), 0.0, 1.0))
		material.set_shader_parameter("fall", 0.0 if calm else smoothstep(life * 0.35, life * 0.95, age))
		material.set_shader_parameter("clock", _clock)
		material.set_shader_parameter("fade", 1.0 - smoothstep(life * 0.6, life, age))


## 시선을 돌리면(마우스 이동) 묻은 것이 더 빨리 닦인다. 입력은 가로채지 않는다(카메라도 그대로 돈다).
func _input(event: InputEvent) -> void:
	if _splats.is_empty() or not (event is InputEventMouseMotion):
		return
	var wipe: float = (event as InputEventMouseMotion).relative.length() * WIPE_PER_PIXEL
	for data in _splats:
		data.extra = float(data.extra) + wipe * (0.6 if int(data.shape) == CREAM else 1.0)
