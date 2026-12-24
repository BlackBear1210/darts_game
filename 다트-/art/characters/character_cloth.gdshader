// [캐릭터 3안] 옷 색 구역 — 상의·바지·신발을 쉬는 자세 좌표(m)로 나눠 칠한다. art/characters/character_looks.gd 가 쓴다.
// 정점이 쉬는 자세 좌표를 실어 온다: UV = (x, y), UV2.x = z  (정면 −Z, 캐릭터 오른쪽 +X, 바닥 y = 0).
// 몸이 움직여도 무늬가 옷에 붙어 다닌다(좌표가 정점에 구워져 있으므로).
// pattern: 0 = 한 색 · 1 = 준 상의 · 2 = 솜 상의 · 3 = 온 상의 · 4 = 신발(밑창 줄) · 5 = 바텐더 셔츠+조끼(2026-12-04)
// 6~11 = 꾸미기 무늬 옷(2026-12-24, art/characters/outfit_shirts.gd): 줄무늬 티 · 체크 셔츠 · 하와이안 · 야구 점퍼 · 턱시도 · 산타 옷
// 색 칸: c_main = 큰 면(꾸미기 "옷 색"을 고르면 이 칸만 바뀐다) · c_a·c_b = 덧색.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://art/characters/character_rim.gdshaderinc"

uniform int pattern = 0;
uniform vec4 c_main : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 c_a : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 c_b : source_color = vec4(0.5, 0.5, 0.5, 1.0);
// 신발: 이 높이(m) 아래는 밑창색(c_a).
uniform float sole_line = 0.018;
// 무늬 옷: 상의 밑단 높이(m). 솜은 짧은 상의라 0.865.
uniform float hem = 0.779;

// 거리 d(음수 = 안쪽)를 화면 한 칸 폭으로 부드럽게 0~1 로(경계 계단 없애기).
float aa(float d) { float w = max(fwidth(d), 1e-6); return clamp(0.5 - d / w, 0.0, 1.0); }
// 가운데 c, 반너비 h 인 사각형까지 거리.
float sd_box(vec2 q, vec2 c, vec2 h) { vec2 e = abs(q - c) - h; return length(max(e, 0.0)) + min(max(e.x, e.y), 0.0); }

// 준: 가지색 오버셔츠 · 앞 가운데 크림 속셔츠 띠 · 왼쪽 아래 황토 큰 주머니(바느질 선)
vec3 jun_top(vec3 p) {
	vec3 col = c_main.rgb;
	float front = smoothstep(-0.005, -0.04, p.z);
	float strip = sd_box(p.xy, vec2(0.006, 1.02), vec2(0.026, 0.26));
	// 깃 사이로 보이는 속셔츠: 목으로 갈수록 넓어지는 V.
	float vee = max(abs(p.x) - min(0.020 + max(0.0, p.y - 1.190) * 0.48, 0.044), p.y - 1.262);
	strip = min(strip, max(vee, 1.185 - p.y));
	col = mix(col, c_a.rgb, aa(strip) * front);
	return col;
}

// 솜: 아이보리 티셔츠(c_main) · 계단형 사선 청록 패널(c_a, 몸통) · 왼쪽 가슴 짙은 청록 주머니(c_b)
vec3 som_top(vec3 p) {
	vec3 col = c_main.rgb;
	// 소매와 몸판이 만나는 솔기(원화 자리)에서 또렷하게 나뉜다.
	float torso = aa(abs(p.x) - (0.158 + 0.20 * max(p.y - 1.165, 0.0)));
	float front = smoothstep(0.03, -0.03, p.z);
	// 앞: 캐릭터 오른쪽(+X)은 낮고 왼쪽 어깨로 갈수록 올라가는 계단 사선
	float yb_front = (p.x > 0.0237) ? (1.086 + (0.155 - p.x) * 0.32) : (1.128 + clamp((0.0237 - p.x) / 0.0132, 0.0, 1.0) * 0.042 + max(0.0105 - p.x, 0.0) * 0.36);
	float yb_back = 1.105 + (0.15 - p.x) * 0.06;
	float yb = mix(yb_back, yb_front, front);
	col = mix(col, c_a.rgb, aa(p.y - yb) * torso);
	float pocket = sd_box(p.xy, vec2(-0.0755, 1.100), vec2(0.036, 0.038));
	col = mix(col, c_b.rgb, aa(pocket) * smoothstep(0.0, -0.03, p.z));
	return col;
}

// 온: 벽돌색 몸판(c_main) · 양 어깨를 잇는 크림 요크(c_a) · 가운데 짧은 플래킷
vec3 on_top(vec3 p) {
	vec3 col = c_main.rgb;
	float torso = aa(abs(p.x) - (0.197 + 0.28 * (p.y - 1.182)));
	float yoke_y = 1.218 - 0.214 * max(abs(p.x) - 0.036, 0.0);
	yoke_y = mix(1.190, yoke_y, smoothstep(0.03, -0.03, p.z));
	col = mix(col, c_a.rgb, aa(yoke_y - p.y) * torso);
	float placket = sd_box(p.xy, vec2(0.0, 1.228), vec2(0.0355, 0.080));
	col = mix(col, c_a.rgb, aa(placket) * smoothstep(0.0, -0.03, p.z));
	return col;
}

// [2026-12-04 바텐더 새 차림] 5 = 흰 셔츠(c_main) 위 조끼(c_a) · 놋쇠 단추(c_b). art/pub/bartender_look.gd 가 쓴다.
// 팔(소매)과 몸판은 정점 알파(arm = 팔 뼈 무게, bartender_look.gd 가 구워 넣는다)로 가른다 — 캐릭터마다 몸통 폭이 달라도 맞는다.
// 조끼: 밑단 0.805 m · 어깨로 갈수록 좁아지는 진동(겨드랑이 파임) · 앞 V 목선(0.98 m 에서 시작) · 뒤는 목까지.
vec3 bartender_top(vec3 p, float arm) {
	vec3 col = c_main.rgb;
	float body = 1.0 - smoothstep(0.3, 0.55, arm);
	float front = smoothstep(0.0, -0.04, p.z);
	// 진동: 1.10 m 위로 올라갈수록 조끼 가장자리가 몸 가운데로 들어온다(어깨끈 폭).
	float edge_x = mix(0.2, 0.118, smoothstep(1.10, 1.27, p.y));
	float vest = aa(abs(p.x) - edge_x) * aa(0.805 - p.y) * aa(p.y - 1.285);
	// 앞 V 목선(셔츠·나비넥타이가 보인다).
	float vee = aa(abs(p.x) - max(0.0, p.y - 0.98) * 0.34) * aa(0.98 - p.y) * front;
	vest *= body * (1.0 - vee);
	col = mix(col, c_a.rgb, vest);
	// 놋쇠 단추 셋(V 아래 앞 가운데).
	float buttons = min(min(length(p.xy - vec2(0.0, 0.955)), length(p.xy - vec2(0.0, 0.905))), length(p.xy - vec2(0.0, 0.855))) - 0.0085;
	col = mix(col, c_b.rgb, aa(buttons) * front * body);
	return col;
}

// ── 무늬 옷(6~11) ──
// 옷감 좌표: x = 둘레를 따라간 거리(m), y = 높이(소매는 어깨에서 소매 끝 쪽이 −). z = 소매면 1. 소매 끝은 어깨에서 0.20 m.
const vec3 ARM_FROM = vec3(0.175, 1.208, 0.006);
const vec3 ARM_WAY = vec3(0.6168, -0.7839, 0.0707);
vec3 cloth_at(vec3 p) {
	vec3 q = vec3(abs(p.x), p.y, p.z) - ARM_FROM;
	float along = dot(q, ARM_WAY);
	float sleeve = step(0.158 + 0.20 * max(p.y - 1.165, 0.0), abs(p.x)) * step(0.0, along + 0.06);
	vec3 r = q - ARM_WAY * along;
	vec2 torso = vec2(atan(p.x, -p.z) * 0.15, p.y);
	vec2 arm = vec2(atan(dot(r, vec3(0.7839, 0.6168, 0.0)), -r.z) * 0.062, 1.208 - along);
	return vec3(mix(torso, arm, sleeve), sleeve);
}
// 반복되는 띠: period 마다 폭 width.
float band(float v, float period, float width) { return aa(abs(mod(v, period) - period * 0.5) - width * 0.5); }

vec3 stripe_top(vec3 p) {
	vec3 c = cloth_at(p);
	vec3 col = mix(c_main.rgb, c_a.rgb, band(c.y - 0.005, 0.060, 0.026));
	return mix(col, c_a.rgb, aa(p.y - hem - 0.016) * (1.0 - c.z));
}

vec3 check_top(vec3 p) {
	vec3 c = cloth_at(p);
	float across = band(c.y, 0.084, 0.042);
	float down = band(c.x + 0.021, 0.0785, 0.039);
	vec3 col = mix(c_main.rgb, c_a.rgb, 0.46 * across + 0.46 * down);
	// 가는 밝은 줄.
	col = mix(col, c_b.rgb, 0.40 * max(band(c.y + 0.042, 0.084, 0.0045), band(c.x + 0.060, 0.0785, 0.0045)));
	// 앞섶과 단추.
	float front = smoothstep(0.0, -0.04, p.z) * (1.0 - c.z);
	col = mix(col, c_main.rgb * 0.62, aa(abs(abs(p.x) - 0.020) - 0.0016) * front);
	col = mix(col, c_b.rgb, aa(length(vec2(p.x, mod(p.y - 0.02, 0.075) - 0.0375)) - 0.0068) * front);
	return col;
}

float petal(vec2 q, float size, float turn) { float a = atan(q.y, q.x) + turn; return length(q) - size * (0.62 + 0.38 * abs(cos(a * 2.5))); }
vec3 hawaii_top(vec3 p) {
	vec3 c = cloth_at(p);
	vec3 col = c_main.rgb;
	vec2 cell = vec2(0.0785, 0.086);
	vec2 g = c.xy / cell;
	g.x += 0.5 * mod(floor(g.y), 2.0);
	vec2 id = floor(g);
	vec2 q = (fract(g) - 0.5) * cell;
	float pick = fract(sin(dot(id, vec2(12.99, 78.23))) * 437.58);
	// 잎 둘 → 꽃 → 꽃술.
	vec2 leaf = mat2(vec2(cos(pick * 6.3), sin(pick * 6.3)), vec2(-sin(pick * 6.3), cos(pick * 6.3))) * q;
	col = mix(col, c_main.rgb * vec3(0.55, 0.78, 0.62), aa(length(vec2(leaf.x * 0.42, leaf.y * 1.5)) - 0.0165));
	col = mix(col, pick > 0.45 ? c_a.rgb : c_b.rgb, aa(petal(q, 0.025, pick * 9.0)));
	col = mix(col, vec3(0.86, 0.55, 0.12), aa(length(q) - 0.0058));
	float front = smoothstep(0.0, -0.04, p.z) * (1.0 - c.z);
	col = mix(col, c_main.rgb * 0.6, aa(abs(p.x - 0.014) - 0.0016) * front);
	col = mix(col, c_a.rgb, aa(length(vec2(p.x, mod(p.y - 0.02, 0.080) - 0.040)) - 0.0068) * front);
	return col;
}

vec3 varsity_top(vec3 p) {
	vec3 c = cloth_at(p);
	vec3 col = mix(c_main.rgb, c_a.rgb, c.z);
	float body = 1.0 - c.z;
	float front = smoothstep(0.0, -0.04, p.z) * body;
	// 소매 끝 · 밑단 시보리 띠.
	float cuff = aa(c.y - 1.050) * c.z;
	col = mix(col, c_main.rgb, cuff);
	col = mix(col, c_b.rgb, aa(abs(1.208 - c.y - 0.172) - 0.005) * c.z);
	float rib = p.y - hem;
	col = mix(col, c_main.rgb * 0.8, aa(rib - 0.040) * body);
	col = mix(col, c_b.rgb, aa(abs(rib - 0.020) - 0.0055) * body);
	// 앞섶 · 똑딱단추 · 가슴 글자 D.
	col = mix(col, c_main.rgb * 0.55, aa(abs(p.x) - 0.0018) * front);
	col = mix(col, c_a.rgb, aa(length(vec2(p.x - 0.012, mod(p.y - 0.01, 0.070) - 0.035)) - 0.0070) * front);
	vec2 q = p.xy - vec2(-0.080, 1.105);
	q.x = -q.x;
	float outer = max(length(vec2(max(q.x - 0.002, 0.0), q.y)) - 0.032, -q.x - 0.024);
	outer = max(outer, abs(q.y) - 0.032);
	float inner = max(length(vec2(max(q.x - 0.002, 0.0), q.y)) - 0.017, -q.x - 0.008);
	col = mix(col, c_a.rgb, aa(outer - 0.005) * front);
	col = mix(col, c_b.rgb, aa(max(outer, -inner)) * front);
	return col;
}

vec3 tuxedo_top(vec3 p) {
	vec3 c = cloth_at(p);
	float front = smoothstep(0.0, -0.04, p.z) * (1.0 - c.z);
	float low = hem + 0.125;
	float edge = max(0.0, p.y - low) * 0.27;
	vec3 col = c_main.rgb;
	// 깃(공단처럼 조금 밝은 띠) → 흰 셔츠 → 단추.
	col = mix(col, c_main.rgb * 2.1 + 0.012, aa(abs(p.x) - edge - 0.028 * smoothstep(low, low + 0.10, p.y)) * aa(low - p.y) * front);
	col = mix(col, c_a.rgb, aa(abs(p.x) - edge) * aa(low - p.y) * front);
	col = mix(col, c_main.rgb, aa(length(vec2(p.x, mod(p.y - 0.03, 0.062) - 0.031)) - 0.0060) * aa(low + 0.02 - p.y) * front);
	col = mix(col, c_main.rgb * 0.45, aa(abs(p.x) - 0.0016) * aa(p.y - low) * front);
	col = mix(col, vec3(0.75, 0.56, 0.24), aa(length(p.xy - vec2(0.013, low - 0.028)) - 0.0078) * front);
	// 가슴 손수건.
	float cloth = max(abs(p.x + 0.095) - 0.020 + max(p.y - 1.118, 0.0) * 0.5, max(p.y - 1.136, 1.108 - p.y));
	col = mix(col, c_b.rgb, aa(cloth) * front);
	return mix(col, c_a.rgb, aa(0.178 - (1.208 - c.y)) * c.z);
}

vec3 santa_top(vec3 p) {
	vec3 c = cloth_at(p);
	float body = 1.0 - c.z;
	float front = smoothstep(0.0, -0.04, p.z) * body;
	vec3 col = mix(c_main.rgb, c_a.rgb, aa(abs(p.x) - 0.024) * front);
	col = mix(col, c_a.rgb, aa(p.y - hem - 0.036) * body);
	col = mix(col, c_a.rgb, aa(0.160 - (1.208 - c.y)) * c.z);
	// 검은 허리띠와 금 버클.
	float belt = hem + 0.092;
	col = mix(col, c_b.rgb, aa(abs(p.y - belt) - 0.021) * body);
	float buckle = sd_box(p.xy, vec2(0.0, belt), vec2(0.028, 0.026));
	col = mix(col, vec3(0.80, 0.55, 0.16), aa(max(buckle, -(buckle + 0.0105))) * front);
	return col;
}

void fragment() {
	vec3 p = vec3(UV.x, UV.y, UV2.x);
	vec3 col = c_main.rgb;
	if (pattern == 1) col = jun_top(p);
	else if (pattern == 2) col = som_top(p);
	else if (pattern == 3) col = on_top(p);
	else if (pattern == 4) col = mix(c_a.rgb, c_main.rgb, aa(sole_line - p.y));
	else if (pattern == 5) col = bartender_top(p, COLOR.a);
	else if (pattern == 6) col = stripe_top(p);
	else if (pattern == 7) col = check_top(p);
	else if (pattern == 8) col = hawaii_top(p);
	else if (pattern == 9) col = varsity_top(p);
	else if (pattern == 10) col = tuxedo_top(p);
	else if (pattern == 11) col = santa_top(p);
	ALBEDO = col * COLOR.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
	RIM = rim_edge(ALBEDO, NORMAL, VIEW, INV_VIEW_MATRIX);
	RIM_TINT = RIM_COLOR_MIX;
}
