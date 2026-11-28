shader_type spatial;
// 다트 머신 LED 전광판(2026-11-28 사용자 요청 "다트머신에서 쓸만한 전자시계 폰트").
// 한글 이름은 7세그먼트로 그릴 수 없어서, 진짜 오락기 전광판처럼 "점(LED) 격자"로 보이게 한다.
// cells = 낮은 해상도로 그린 글자 그림(칸 하나 = LED 하나). 칸 가운데 색을 읽어 동그란 점 하나로 켠다.
render_mode unshaded, cull_back, shadows_disabled;

uniform sampler2D cells : source_color, filter_nearest;
// LED 칸 수(가로 × 세로). led_marquee.gd 의 CELLS 와 같아야 한다.
uniform vec2 grid = vec2(160.0, 28.0);
// 꺼진 LED(어두운 호박색)와 점 사이 바탕.
uniform vec3 off_color : source_color = vec3(0.075, 0.045, 0.025);
uniform vec3 back_color : source_color = vec3(0.012, 0.010, 0.009);
// 켜진 점을 1보다 밝게 → 화면 블룸이 있으면 살짝 번진다.
uniform float brightness = 1.6;
// 점 반지름(칸 크기 비율, 0.5 = 이웃 점과 맞닿음).
uniform float dot_radius = 0.40;

void fragment() {
	vec2 g = UV * grid;
	vec2 cell = floor(g);
	vec3 lit = texture(cells, (cell + 0.5) / grid).rgb;
	// 글자 가장자리의 흐린 화소는 반쯤 켜진 LED 로 보인다 — 너무 흐리면 끈다.
	float on = smoothstep(0.18, 0.62, max(lit.r, max(lit.g, lit.b)));
	vec3 led = mix(off_color, lit * brightness, on);
	float d = length(fract(g) - 0.5);
	float aa = max(fwidth(d), 0.001);
	float dot_mask = 1.0 - smoothstep(dot_radius - aa, dot_radius + aa, d);
	// 멀리서 점 하나가 화소 하나보다 작아지면 점 무늬가 반짝인다(모아레) → 점 대신 평균 밝기로 섞는다.
	float far = clamp(max(fwidth(g.x), fwidth(g.y)) * 1.4 - 0.6, 0.0, 1.0);
	vec3 near_color = mix(back_color, led, dot_mask);
	vec3 far_color = mix(back_color, led, 0.55);
	ALBEDO = mix(near_color, far_color, far);
}
