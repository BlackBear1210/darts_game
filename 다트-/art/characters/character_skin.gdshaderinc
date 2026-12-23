// [캐릭터 3안] 승인 모델 몸 그림(텍스처)의 피부·머리 색만 바꾼다 — art/characters/character_looks.gd 가 쓴다.
// 텍스처 색으로 피부(밝고 따뜻한 칸)·머리카락(어둡고 따뜻한 칸)을 가려 각각 새 색으로 바꾼다. 눈·옷 그림은 그대로.
// 앞면만 그리는 판(character_skin.gdshader)과 양면 판(character_skin_two_sided.gdshader)이 이 파일을 같이 쓴다.
//
// 인형 머리(vertex_paint) — 2026-11-28 v3: 새 로우폴리 머리는 그림이 없고, 정점 색(sRGB)에 피부·흰자·눈동자·입·눈썹 색을,
//   정점 알파에 거칠기를 실었다(character_looks.gd _doll_head). 몸(목)과 같은 셰이더·같은 빛 계산이라 목 이음새에 차이가 없다.

#include "res://art/characters/character_rim.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// 새 피부색 / 원래 피부색(선형 색 공간 비율). 그림의 명암은 그대로 남는다.
uniform vec3 skin_mul = vec3(1.0);
// 새 피부색(선형). 그림 머리카락·눈썹을 지운 자리를 이 색으로 칠한다.
uniform vec3 skin_new = vec3(0.6, 0.4, 0.3);
uniform vec3 hair_new = vec3(0.05);
uniform vec3 brow_new = vec3(0.03);
// 원래 머리색 밝기(선형). 머리카락 명암을 새 색에 옮길 때 기준.
uniform float hair_ref_lum = 0.03;
// 그림 전체가 피부인 면(목). 2026-11-28: 그림 명암 대신 새 피부색 한 색 — 인형 머리(단색)와 목 이음새에서 밝기 띠가 생기지 않게.
uniform bool all_skin = false;
uniform bool vertex_paint = false;

void fragment() {
	if (vertex_paint) {
		// [2026-12-04 "그래픽 높음에서 얼굴이 반짝반짝"] 높음 화질만 MSAA 4배를 켠다. MSAA 는 삼각형 가장자리 픽셀을
		// 픽셀 가운데에서 한 번 칠하는데, 그 점이 삼각형 밖이면 정점 색이 바깥으로 늘여 계산돼(외삽) 0~1 을 벗어난다.
		// 거칠기가 0 아래로 가면 반사 하이라이트가 무한대로 튀고, 빛 번짐(glow)이 그 한 점을 얼굴만 한 하얀 원으로 키웠다.
		// TAA 가 픽셀 자리를 매 프레임 흔들어 켜졌다 꺼졌다 = 반짝임. 실측: 높음 591 → 0 픽셀(기본·MSAA 끔은 원래 0).
		// 그래서 정점 값을 실제로 쓰는 범위로 묶는다. 0.3 = HEAD_ROUGHNESS 가장 작은 값(character_looks.gd) — 눈 광택은 그대로다.
		vec3 sc = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));
		ALBEDO = mix(sc / 12.92, pow((sc + 0.055) / 1.055, vec3(2.4)), step(0.04045, sc));
		ROUGHNESS = clamp(COLOR.a, 0.3, 1.0);
		SPECULAR = 0.35;
	} else {
		vec3 c = texture(albedo_tex, UV).rgb;
		vec3 s = pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
		float v = max(s.r, max(s.g, s.b));
		float warm = s.r - s.b;
		float hair_w = (1.0 - smoothstep(0.42, 0.56, v)) * smoothstep(0.03, 0.09, warm);
		float skin_w = smoothstep(0.40, 0.58, v) * smoothstep(0.13, 0.24, warm);
		if (all_skin) { skin_w = 1.0; hair_w = 0.0; }
		float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
		vec3 hair_c = hair_new * clamp(lum / hair_ref_lum, 0.45, 1.9);
		vec3 outc = mix(c, c * skin_mul, skin_w * (1.0 - hair_w));
		outc = mix(outc, hair_c, hair_w);
		if (all_skin) { outc = skin_new * COLOR.rgb; }
		ALBEDO = outc;
		ROUGHNESS = 0.88;
		SPECULAR = 0.35;
	}
	RIM = rim_edge(ALBEDO, NORMAL, VIEW, INV_VIEW_MATRIX);
	RIM_TINT = RIM_COLOR_MIX;
}
