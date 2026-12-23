// [2026-12-23 테두리 빛] 어두운 바지 · 머리가 갈색 바닥과 초록 판벽에 묻히던 것을 몸 가장자리에만 빛을 얹어 떼어 놓는다.
// character_skin · character_cloth · shirt_tint 가 같이 쓴다(몸 · 옷이 같은 식이라 목 · 소매 이음새에 차이가 없다).
//
// RIM 은 "등이 비추는 만큼만" 밝아진다 → 정전 카드로 불이 꺼지면 이 빛도 함께 꺼진다(스스로 빛나는 EMISSION 으로 만들지 말 것).
// 어두운 색일수록 많이 준다: 모두 똑같이 주면 이미 밝은 피부만 번들거리고 정작 묻히던 남색 바지는 그대로였다.
// 위를 보는 가장자리(어깨 · 머리 · 허벅지 윗면)가 밝고 아래를 보는 면은 어둡다 → 천장 등을 받는 것처럼 보이고, 만화 외곽선처럼 고르게 두르지 않는다.

// 어두운 색(바지 · 머리)과 밝은 색(피부 · 흰 옷)의 세기 · 가장자리 폭(클수록 얇다) · 옷 색이 섞이는 정도(0 = 등 색 그대로, 1 = 옷 색).
const float RIM_DARK = 5.0;
const float RIM_LIGHT = 0.4;
const float RIM_POWER = 1.6;
const float RIM_COLOR_MIX = 0.35;

float rim_edge(vec3 albedo, vec3 normal, vec3 view, mat4 inv_view) {
	float edge = pow(clamp(1.0 - dot(normal, view), 0.0, 1.0), RIM_POWER);
	float up = (inv_view * vec4(normal, 0.0)).y;
	float bright = smoothstep(0.012, 0.10, dot(albedo, vec3(0.2126, 0.7152, 0.0722)));
	return mix(RIM_DARK, RIM_LIGHT, bright) * edge * smoothstep(-0.75, 0.55, up);
}
