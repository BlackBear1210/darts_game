// 만화 연기 한 덩어리(cast_fx.gd smoke): 공 일곱 개를 붙인 뭉게구름 모양. 두 단계 밝기에 방 조명이 얹힌다.
shader_type spatial;
render_mode cull_back, specular_disabled, shadows_disabled;

#include "res://art/fx/puff_noise.gdshaderinc"

instance uniform vec4 tone : source_color = vec4(1.0);
instance uniform vec4 shade : source_color = vec4(0.6, 0.5, 0.6, 1.0);
instance uniform float seed = 0.0;

// 가운데에서 d 쪽으로 겉면까지의 거리(공들의 합집합을 부드럽게 이은 것).
float form(vec3 d) {
	float sum = 0.0;
	for (int i = 0; i < 7; i++) {
		vec3 h = hash33(vec3(float(i) * 3.7 + seed, float(i) * 1.9 - seed, seed * 0.7)) * 2.0 - 1.0;
		vec3 c = normalize(h + vec3(0.001)) * mix(0.30, 0.46, fract(h.x * 7.3));
		float big = mix(0.50, 0.62, fract(h.y * 5.1));
		float b = dot(d, c);
		float hit = b + sqrt(max(big * big - dot(c, c) + b * b, 0.0));
		sum += exp(hit * 22.0);
	}
	return log(sum) / 22.0;
}

void vertex() {
	vec3 d = normalize(VERTEX);
	vec3 t = normalize(cross(d, abs(d.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 b = cross(d, t);
	vec3 p0 = d * form(d);
	vec3 d1 = normalize(d + t * 0.06);
	vec3 d2 = normalize(d + b * 0.06);
	vec3 n = normalize(cross(d1 * form(d1) - p0, d2 * form(d2) - p0));
	NORMAL = dot(n, d) < 0.0 ? -n : n;
	VERTEX = p0;
}

void fragment() {
	float key = dot(NORMAL, normalize(vec3(-0.40, 0.82, 0.40)));
	vec3 color = mix(shade.rgb, tone.rgb, smoothstep(-0.22, 0.16, key));
	color = mix(color, mix(tone.rgb, vec3(1.0, 0.97, 0.90), 0.45), smoothstep(0.55, 0.85, key));
	ALBEDO = color;
	EMISSION = color * 0.24;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += (dot(NORMAL, LIGHT) * 0.35 + 0.65) * min(ATTENUATION * LIGHT_COLOR, vec3(1.6)) / PI;
}
