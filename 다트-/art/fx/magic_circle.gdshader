// 허공에 빛으로 그리는 마법진 한 겹(game/match/cast/spell.gd). 네모 판 하나에 한 겹씩, 세 겹을 앞뒤로 띄워 겹친다.
// part 0 = 바깥 테(다트판처럼 스무 칸) · 1 = 여덟 꼭지 별 · 2 = 가운데 네 꼭지 별(특수 카드의 표시).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform vec4 tint : source_color = vec4(0.6, 0.35, 1.0, 1.0);
instance uniform float part = 0.0;
// 맨 위에서 시계 방향으로 그려진 만큼(0~1).
instance uniform float drawn = 1.0;
instance uniform float power = 1.0;

// 판은 테보다 이만큼 넓다(빛이 번질 자리).
const float SPREAD = 1.25;

float stroke(float d, float wide) {
	float soft = max(fwidth(d), 0.0005);
	float half_wide = max(wide, soft * 0.75);
	return (1.0 - smoothstep(half_wide - soft * 0.5, half_wide + soft, abs(d))) * min(1.0, wide / (soft * 0.5)) + 0.34 * exp(-abs(d) * 26.0);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * SPREAD;
	p.y = -p.y;
	float r = length(p);
	float turn = fract(atan(p.x, p.y) / TAU);
	float lit = 0.0;
	if (part < 0.5) {
		float cell = turn * 20.0;
		float edge = (0.5 - abs(fract(cell) - 0.5)) * TAU / 20.0 * r;
		float band = smoothstep(0.79, 0.81, r) * (1.0 - smoothstep(0.94, 0.96, r));
		lit = stroke(r - 0.95, 0.016) + stroke(r - 0.80, 0.009) + stroke(edge, 0.006) * band;
		lit += band * 0.42 * step(0.5, fract(cell * 0.5));
	} else if (part < 1.5) {
		vec2 q = abs(p);
		vec2 tilted = abs(vec2(p.x + p.y, p.x - p.y) * 0.70711);
		lit = max(stroke(max(q.x, q.y) - 0.545, 0.010), stroke(max(tilted.x, tilted.y) - 0.545, 0.010));
		float a = (fract(turn * 8.0 + 0.5) - 0.5) * TAU / 8.0;
		float knob = length(vec2(cos(a), sin(a)) * r - vec2(0.771, 0.0));
		lit = max(lit, 1.0 - smoothstep(0.030, 0.042, knob));
	} else {
		float star = sqrt(abs(p.x)) + sqrt(abs(p.y)) - 0.66;
		float soft = max(fwidth(star), 0.001);
		lit = (1.0 - smoothstep(-soft, soft, star)) * 0.9 + 0.5 * exp(-max(star, 0.0) * 9.0) * step(r, 0.9);
		lit = max(lit, stroke(r - 0.40, 0.008));
	}
	float shown = 1.0 - smoothstep(drawn - 0.004, drawn + 0.004, turn);
	float nib = drawn < 0.999 ? exp(-max(drawn - turn, 0.0) * 22.0) * shown : 0.0;
	if (drawn >= 0.999) shown = 1.0;
	lit = lit * shown * (1.0 + 1.6 * nib) * (1.0 - smoothstep(1.05, SPREAD, r));
	// 꺼질 때는 비쳐 보이는 대신 선이 가늘어지며 사라진다(비치면 회색으로 탁해진다).
	float fade = clamp(power, 0.0, 1.0);
	lit = max(lit - (1.0 - fade) * 1.05, 0.0) * step(0.001, fade);
	vec3 hot = mix(tint.rgb, vec3(1.0, 0.95, 0.86), clamp(lit * 0.50 - 0.16 + nib * 0.5, 0.0, 0.85));
	ALBEDO = hot * (1.0 + 0.9 * clamp(lit, 0.0, 1.6)) * max(power, 1.0);
	ALPHA = clamp(lit * max(power, 1.0), 0.0, 1.0);
}
