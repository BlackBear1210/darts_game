// 주문의 빛줄기 한 가닥(game/match/cast/spell.gd). 둥근 관을 여기서 구부린다 — 상대가 움직여도 자리 값만 바꾸면 따라간다.
// coil 0 = from 에서 to 로 꼬이며 날아간다 · 1 = 머리(from)를 감고 올라간다(to.x 반지름, to.y 높이).
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform vec4 tint : source_color = vec4(0.6, 0.35, 1.0, 1.0);
instance uniform vec3 from = vec3(0.0);
instance uniform vec3 to = vec3(0.0, 0.0, -1.0);
instance uniform vec3 bend = vec3(0.0);
instance uniform float coil = 0.0;
// 빛줄기 머리가 온 만큼 · 꼬리 길이(길 전체 = 1).
instance uniform float head = 0.0;
instance uniform float tail = 0.5;
instance uniform float thick = 0.012;
instance uniform float swirl = 0.2;
instance uniform float turns = 1.5;
instance uniform float phase = 0.0;
instance uniform float power = 1.0;

varying float along;

vec3 spot(float s) {
	float a = phase + s * turns * TAU;
	if (coil > 0.5) {
		float r = to.x * (0.80 + 0.30 * sin(s * PI));
		return from + vec3(cos(a) * r, (s - 0.5) * to.y, sin(a) * r);
	}
	vec3 way = normalize(to - from);
	vec3 side = normalize(cross(way, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, way);
	float r = swirl * mix(1.0, 0.16, smoothstep(0.0, 1.0, s));
	return mix(mix(from, bend, s), mix(bend, to, s), s) + (side * cos(a) + up * sin(a)) * r;
}

void vertex() {
	along = UV.x;
	float s = clamp(mix(head - tail, head, along), 0.0, 1.0);
	vec3 way = normalize(spot(s + 0.012) - spot(s - 0.012));
	vec3 side = normalize(cross(way, abs(way.y) < 0.92 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 out_way = side * VERTEX.x + cross(side, way) * VERTEX.y;
	float wide = thick * min(power, 1.0) * pow(along, 0.7) * sqrt(max(0.0, 1.0 - pow(max(along - 0.90, 0.0) / 0.10, 2.0)));
	NORMAL = out_way;
	VERTEX = spot(s) + out_way * wide;
}

void fragment() {
	float core = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// 가운데는 뜨겁게 희고 겉은 제 색이다. 머리 쪽일수록 밝다.
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.95, 0.86), smoothstep(0.62, 1.0, core) * (0.10 + 0.70 * along * along)) * (1.0 + 0.55 * along);
	ALPHA = clamp(smoothstep(0.0, 0.40, core) * smoothstep(0.0, 0.30, along), 0.0, 1.0);
}
