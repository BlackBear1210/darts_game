// 쏟아진 먹물 · 커피 한 덩어리(cast_fx.gd splat): 울퉁불퉁한 가운데에서 끝이 둥근 물줄기 스물둘이 뻗는다. 매끈하고 반짝인다.
shader_type spatial;
render_mode cull_back, shadows_disabled;

#include "res://art/fx/puff_noise.gdshaderinc"

instance uniform vec4 tone : source_color = vec4(1.0);
instance uniform vec4 shade : source_color = vec4(0.4);
instance uniform float seed = 0.0;
instance uniform float reach = 1.0;

// 물줄기는 길이와 굵기가 제각각이다(짧은 것이 많고 긴 것이 드물다).
float form(vec3 d) {
	float r = 0.0;
	float bump = 0.0;
	for (int i = 0; i < 22; i++) {
		vec3 h = hash33(vec3(float(i) * 2.3 + seed, seed - float(i), float(i) * 0.7));
		float z = (float(i) + 0.5) / 22.0 * 2.0 - 1.0;
		float a = float(i) * 2.39996 + seed + (h.x - 0.5) * 1.1;
		vec3 way = vec3(cos(a) * sqrt(1.0 - z * z), z, sin(a) * sqrt(1.0 - z * z));
		float off = acos(clamp(dot(d, way), -1.0, 1.0));
		float slim = off / mix(0.115, 0.20, h.y);
		float wide = off / 0.34;
		r = max(r, (0.10 + 0.62 * h.z * h.z * h.z) * exp(-pow(slim, 2.7)));
		bump = max(bump, exp(-wide * wide));
	}
	return 0.30 + (0.17 * bump + r) * reach;
}

void vertex() {
	vec3 d = normalize(VERTEX);
	vec3 t = normalize(cross(d, abs(d.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 b = cross(d, t);
	vec3 p0 = d * form(d);
	vec3 d1 = normalize(d + t * 0.03);
	vec3 d2 = normalize(d + b * 0.03);
	vec3 n = normalize(cross(d1 * form(d1) - p0, d2 * form(d2) - p0));
	NORMAL = dot(n, d) < 0.0 ? -n : n;
	VERTEX = p0;
}

void fragment() {
	float key = dot(NORMAL, normalize(vec3(-0.40, 0.82, 0.40)));
	vec3 color = mix(shade.rgb, tone.rgb, smoothstep(-0.30, 0.10, key));
	float shine = dot(NORMAL, normalize(vec3(-0.34, 0.62, 0.71)));
	color = mix(color, vec3(1.0, 0.98, 0.94), smoothstep(0.945, 0.965, shine) * 0.9);
	ALBEDO = color;
	EMISSION = color * 0.22;
	ROUGHNESS = 0.4;
}

void light() {
	DIFFUSE_LIGHT += (dot(NORMAL, LIGHT) * 0.35 + 0.65) * min(ATTENUATION * LIGHT_COLOR, vec3(1.6)) / PI;
}
