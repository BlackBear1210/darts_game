extends CanvasLayer
## [2026-11-29 사용자 요청 ③] "음식이나 술에 맞으면 화면에 음식 또는 술이 묻음. 화면이 살짝 가려짐(음식 종류마다 다양하게)."
##
## 흐름: 방장이 음식·음료가 사람에게 맞은 것을 판정하면(LoungeWorld._hit_player · 근처에서 병이 깨짐 _break)
##   "lounge_splat" 이벤트를 모두에게 보내고, **맞은 사람 화면에서만** 이 층에 묻는다(LoungeWorld._play_splat → splat()).
## 그림 파일 없이 셰이더 하나(SPLAT_SHADER)가 종류별 모양을 그린다:
##   SAUCE 소스(햄버거·핫도그 — 케첩 빨강 + 머스터드 노랑 줄무늬, 반짝이고 주르륵 흐름)
##   CREAM 크림(크림파이 — 두껍고 하얀 덩어리 + 파이 껍질 부스러기, 천천히 미끄러짐)
##   LIQUID 액체(병·맥주잔·슬러시 — 뒤 화면이 굴절돼 비치고, 맥주는 거품 테두리 + 기포, 빨리 흘러내림)
##   CRUMBS 부스러기(감자튀김 — 튀김 막대들이 붙었다가 하나씩 떨어짐 + 케첩 한 방울)
##   FROSTING 설탕옷(도넛 — 분홍 설탕옷 + 알록달록 스프링클)
## 화면 가운데(조준점 둘레 CLEAR_RADIUS)는 비워 두고 가장자리 쪽에 묻는다 — 살짝 가려 웃기되 아예 못 보게 만들지는 않는다.
## 날아온 쪽(side −1 왼쪽 · +1 오른쪽 · 0 정면)에 큰 덩어리가 묻는다.
## 시간이 지나면 흘러내리다 옅어지고, 마우스를 흔들면(시선 돌리기) 더 빨리 닦인다(_wipe).
## 설정: "움직임 줄이기"면 흐르기·미끄러지기를 끄고, "화면 효과" 끔이면 작고 옅게만 묻는다.

const Preferences = preload("res://ui/player_preferences.gd")
const Sfx = preload("res://art/audio/sfx.gd")

const SAUCE := 0
const CREAM := 1
const LIQUID := 2
const CRUMBS := 3
const FROSTING := 4

## 묻는 모양표. shape = 위 모양 · main/second = 두 색 · life = 남는 초 · size = 큰 덩어리 크기(화면 높이 비율)
## drops = 곁 방울 개수 · flow = 흘러내리는 빠르기(1초에 0~1) · slide = 아래로 미끄러지는 빠르기(화면 높이/초)
const LOOKS := {
	"burger": {"shape": SAUCE, "main": Color("c62a1d"), "second": Color("f2b51c"), "life": 5.2, "size": 0.5, "drops": 2, "flow": 0.22, "slide": 0.012},
	"hotdog": {"shape": SAUCE, "main": Color("d8341d"), "second": Color("f6c61f"), "life": 5.0, "size": 0.44, "drops": 3, "flow": 0.28, "slide": 0.014},
	"pie": {"shape": CREAM, "main": Color("fff4e2"), "second": Color("bf7a35"), "life": 6.5, "size": 0.66, "drops": 1, "flow": 0.08, "slide": 0.02},
	"donut": {"shape": FROSTING, "main": Color("ff7fbd"), "second": Color("fff7fb"), "life": 5.5, "size": 0.46, "drops": 1, "flow": 0.1, "slide": 0.01},
	"fries": {"shape": CRUMBS, "main": Color("f1bf4d"), "second": Color("c62a1d"), "life": 4.4, "size": 0.62, "drops": 0, "flow": 0.0, "slide": 0.0},
	"beer": {"shape": LIQUID, "main": Color("f2b23a"), "second": Color(1.0, 0.97, 0.88, 0.95), "life": 4.6, "size": 0.62, "drops": 3, "flow": 0.55, "slide": 0.03},
	"soda": {"shape": LIQUID, "main": Color("74d6ff"), "second": Color(0.92, 0.98, 1.0, 0.4), "life": 4.0, "size": 0.58, "drops": 3, "flow": 0.6, "slide": 0.03},
	"slushie": {"shape": LIQUID, "main": Color("ff4f8a"), "second": Color(1.0, 0.85, 0.95, 0.55), "life": 5.0, "size": 0.56, "drops": 2, "flow": 0.35, "slide": 0.02},
}
## 큰 덩어리 중심이 화면 가운데에서 떨어지는 거리(화면 높이 비율). 조준점 둘레를 비운다.
const CLEAR_RADIUS: float = 0.27
const FAR_RADIUS: float = 0.42
## 처음 퍼지는 시간(초) — 철퍽 붙는 순간.
const GROW_SECONDS: float = 0.13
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
uniform float grow = 1.0;
uniform float drip = 0.0;
uniform float fade = 1.0;
uniform float aspect = 1.0;
uniform float clock = 0.0;
uniform float fall = 0.0;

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
// 덩어리 세기: 1 이상이 안쪽. 원 여러 개(메타볼) + 아래로 흘러내리는 줄기와 끝 방울.
float field(vec2 p, int blobs, int drips, float drip_len) {
	float f = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= blobs) { break; }
		float fi = float(i);
		vec2 c = vec2(0.0);
		if (i > 0) { c = (vec2(hash(fi * 1.31), hash(fi * 2.71 + 4.0)) - 0.5) * vec2(0.58 * aspect, 0.5); }
		float r = mix(0.065, 0.14, hash(fi * 5.1 + 9.0)) * (i == 0 ? 1.55 : 1.0) * grow;
		vec2 d = p - c;
		f += r * r / (dot(d, d) + 0.0001);
	}
	for (int i = 0; i < 6; i++) {
		if (i >= drips) { break; }
		float fi = float(i);
		float x = (hash(fi * 7.7 + 1.0) - 0.5) * 0.46 * aspect;
		float top = (hash(fi * 3.3 + 2.0) - 0.3) * 0.12;
		float len = drip_len * mix(0.25, 1.0, hash(fi * 9.1 + 3.0));
		float w = mix(0.013, 0.028, hash(fi * 4.4 + 6.0)) * grow;
		vec2 a = vec2(x, top);
		vec2 b = vec2(x + sin(fi * 2.1 + seed) * 0.012, top + len);
		float d = seg(p, a, b);
		f += w * w / (d * d + 0.0001);
		float bulb = w * 1.5;
		vec2 e = p - b;
		f += bulb * bulb / (dot(e, e) + 0.0001);
	}
	return f;
}
// 돌린 막대(감자튀김·스프링클)까지 거리. 안쪽이 음수.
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

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	vec4 result = vec4(0.0);
	if (shape == 3) {
		// 부스러기: 튀김 막대 14개 + 그림자. fall(0~1)이 오르면 막대가 하나씩 아래로 떨어져 사라진다.
		float shadow = 0.0;
		for (int i = 0; i < 14; i++) {
			float fi = float(i);
			float leave = smoothstep(hash(fi * 8.3) * 0.7, hash(fi * 8.3) * 0.7 + 0.3, fall);
			vec2 c = (vec2(hash(fi * 1.7), hash(fi * 2.3 + 1.0)) - 0.5) * vec2(0.72 * aspect, 0.7) * grow;
			c.y += leave * leave * 0.9;
			float ang = hash(fi * 3.9) * 3.14159;
			vec2 hs = vec2(mix(0.055, 0.095, hash(fi * 5.3)), mix(0.012, 0.017, hash(fi * 6.1)));
			float d = stick(p, c, ang, hs);
			float ds = stick(p, c + vec2(0.007, 0.011), ang, hs);
			float gone = 1.0 - leave;
			shadow = max(shadow, smoothstep(0.012, -0.004, ds) * 0.35 * gone);
			float body = smoothstep(0.003, -0.003, d) * gone;
			if (body > 0.0) {
				vec2 q = p - c;
				float along = abs(cos(ang) * q.x + sin(ang) * q.y) / hs.x;
				vec3 fry = mix(main_color.rgb * 1.08, main_color.rgb * 0.62, smoothstep(0.65, 1.0, along));
				fry *= 0.78 + 0.32 * smoothstep(0.0, 0.012, -d);
				fry += vec3(0.25) * smoothstep(-0.004, -0.009, d) * step(0.5, hash2(floor(q * 220.0)));
				result = vec4(mix(result.rgb, fry, body), max(result.a, body));
			}
		}
		// 케첩 한 방울(오른쪽 아래).
		float f = field((p - vec2(0.16 * aspect, 0.12)) * 2.6, 2, 1, drip * 0.4);
		float sauce = smoothstep(0.95, 1.05, f);
		result.rgb = mix(result.rgb, second_color.rgb * (0.8 + 0.3 * smoothstep(1.0, 2.0, f)), sauce);
		// 막대가 없는 그림자 자리는 rgb 가 0(검정)이라 옅은 그림자로 보인다.
		result.a = max(max(result.a, sauce), shadow);
	} else {
		int blobs = shape == 2 ? 6 : (shape == 1 ? 6 : 5);
		int drips = shape == 2 ? 5 : (shape == 1 ? 2 : 3);
		float drip_len = drip * (shape == 2 ? 0.42 : (shape == 1 ? 0.1 : 0.24));
		float f = field(p, blobs, drips, drip_len);
		// 가장자리를 울퉁불퉁하게(튀긴 자국).
		f *= 0.82 + 0.36 * noise(p * 17.0 + vec2(seed * 3.1, seed));
		float inside = smoothstep(0.94, 1.06, f);
		float h = smoothstep(1.0, shape == 1 ? 3.4 : 2.3, f);
		vec2 grad = vec2(dFdx(h), dFdy(h)) * (shape == 1 ? 24.0 : 38.0);
		vec3 n = normalize(vec3(-grad, 1.0));
		vec3 light = normalize(vec3(-0.45, -0.6, 0.66));
		float diffuse = clamp(dot(n, light), 0.0, 1.0);
		float spec = pow(clamp(dot(reflect(-light, n), vec3(0.0, 0.0, 1.0)), 0.0, 1.0), shape == 1 ? 9.0 : 30.0);
		vec3 base = main_color.rgb;
		if (shape == 0) {
			// 소스: 케첩 위에 머스터드 줄무늬가 섞인다.
			float m = smoothstep(0.56, 0.63, noise(vec2(p.x * 9.0, p.y * 3.5) + vec2(seed, 0.0)));
			base = mix(base, second_color.rgb, m);
		} else if (shape == 1) {
			// 크림: 파이 껍질 부스러기가 박혀 있다.
			float crumb = smoothstep(0.84, 0.9, noise(p * 46.0 + seed * 3.0));
			base = mix(base, second_color.rgb, crumb);
		} else if (shape == 4) {
			// 설탕옷: 스프링클(작은 막대) 흩뿌리기.
			vec2 g = p * 24.0;
			vec2 cell = floor(g);
			vec2 local = fract(g) - 0.5;
			if (hash2(cell) > 0.62) {
				float d = stick(local, vec2(0.0), hash2(cell + 3.1) * 3.14159, vec2(0.26, 0.075));
				base = mix(base, sprinkle_color(hash2(cell + 7.0)), smoothstep(0.03, -0.03, d) * smoothstep(1.2, 1.6, f));
			}
		}
		vec3 col = base * (0.6 + 0.52 * diffuse) + vec3(spec) * (shape == 1 ? 0.22 : 0.7);
		float alpha = inside * main_color.a;
		if (shape == 2) {
			// 액체: 뒤 화면이 일렁이며 비친다 + 테두리 거품(맥주) + 올라가는 기포.
			vec3 behind = textureLod(screen_tex, SCREEN_UV + grad * 0.006, 1.5).rgb;
			float rim = 1.0 - smoothstep(1.0, 1.45, f);
			col = mix(behind * main_color.rgb * 1.3 + main_color.rgb * 0.12, second_color.rgb, rim * second_color.a) + vec3(spec) * 0.85;
			float bubble = smoothstep(0.9, 0.96, noise(p * 34.0 + vec2(0.0, clock * 0.8)));
			col += vec3(bubble * 0.3);
			alpha = inside * mix(0.6, 0.95, rim * second_color.a);
		}
		result = vec4(col, alpha);
	}
	result.a *= fade;
	COLOR = result;
}
"""

var _shader: Shader
## 묻은 것들: {"node": ColorRect, "born": 시각, "life", "flow", "slide", "shape", "extra": 닦인 시간}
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


## 화면에 묻힌다. look = LOOKS 키(burger·pie·beer …) · side = 날아온 쪽(−1 왼쪽 · 0 정면 · +1 오른쪽) · seed = 모양 씨앗(방장이 정한다).
func splat(look: String, side: int, seed_value: int) -> void:
	if not LOOKS.has(look) or _root == null:
		return
	var spec: Dictionary = LOOKS[look]
	var screen: Vector2 = _root.get_viewport_rect().size
	var height: float = screen.y
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var calm: float = 1.0 if Preferences.visual_effects else 0.68
	# 큰 덩어리: 날아온 쪽 가장자리. 정면이면 위·아래 모서리 중 하나.
	var angle: float
	if side < 0: angle = PI + rng.randf_range(-0.75, 0.75)
	elif side > 0: angle = rng.randf_range(-0.75, 0.75)
	else: angle = (-PI * 0.5 if rng.randf() < 0.35 else PI * 0.5) + rng.randf_range(-1.0, 1.0)
	var center: Vector2 = screen * 0.5 + Vector2(cos(angle) * 1.25, sin(angle) * 0.9) * height * rng.randf_range(CLEAR_RADIUS, FAR_RADIUS)
	var size: float = float(spec.size) * height * rng.randf_range(0.9, 1.12) * calm
	_add(spec, center, size, rng.randf_range(1.0, 99.0), 1.0)
	# 곁 방울: 큰 덩어리 둘레에 작게.
	for index in range(int(spec.drops)):
		var around: Vector2 = Vector2.from_angle(rng.randf() * TAU) * size * rng.randf_range(0.45, 0.75)
		var spot: Vector2 = center + around
		# 가운데 비우기: 방울이 조준점 쪽으로 들어오면 바깥으로 밀어낸다.
		var from_center: Vector2 = spot - screen * 0.5
		if from_center.length() < CLEAR_RADIUS * height:
			spot = screen * 0.5 + from_center.normalized() * CLEAR_RADIUS * height
		_add(spec, spot, size * rng.randf_range(0.3, 0.48), rng.randf_range(1.0, 99.0), rng.randf_range(0.85, 1.0))
	# 철퍽 소리(내 화면에서만 — 맞은 소리 thunk 는 방장 fx 가 이미 모두에게 낸다).
	if Preferences.sfx > 0.0:
		Sfx.play(self, "pop" if int(spec.shape) != LIQUID else "swish", linear_to_db(maxf(0.0001, Preferences.sfx)) - 4.0, rng.randf_range(0.7, 0.85))


func _add(spec: Dictionary, center: Vector2, size: float, seed_value: float, life_scale: float) -> void:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var aspect: float = 1.25
	rect.size = Vector2(size * aspect, size)
	rect.position = center - rect.size * 0.5
	rect.pivot_offset = rect.size * 0.5
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter("shape", int(spec.shape))
	material.set_shader_parameter("main_color", spec.main)
	material.set_shader_parameter("second_color", spec.second)
	material.set_shader_parameter("seed", seed_value)
	material.set_shader_parameter("aspect", aspect)
	material.set_shader_parameter("grow", 0.0)
	rect.material = material
	_root.add_child(rect)
	_splats.append({"node": rect, "born": _clock, "life": float(spec.life) * life_scale, "flow": float(spec.flow),
		"slide": float(spec.slide), "shape": int(spec.shape), "extra": 0.0, "top": rect.position.y})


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
	var height: float = _root.get_viewport_rect().size.y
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
		# 철퍽: 0.13초 동안 빠르게 퍼지며 살짝 넘쳤다가 자리 잡는다.
		var t: float = clampf((_clock - float(data.born)) / GROW_SECONDS, 0.0, 1.0)
		var grow: float = ease(t, 0.35) + sin(t * PI) * 0.1
		material.set_shader_parameter("grow", grow)
		material.set_shader_parameter("drip", 0.0 if calm else clampf(age * float(data.flow), 0.0, 1.0))
		material.set_shader_parameter("fall", 0.0 if calm else smoothstep(life * 0.35, life * 0.95, age))
		material.set_shader_parameter("clock", _clock)
		material.set_shader_parameter("fade", 1.0 - smoothstep(life * 0.62, life, age))
		if not calm:
			# 무게 때문에 천천히 미끄러져 내려간다(크림·액체). 시간이 갈수록 조금씩 빨라진다.
			rect.position.y = float(data.top) + float(data.slide) * height * age * (1.0 + age * 0.25)


## 시선을 돌리면(마우스 이동) 묻은 것이 더 빨리 닦인다. 입력은 가로채지 않는다(카메라도 그대로 돈다).
func _input(event: InputEvent) -> void:
	if _splats.is_empty() or not (event is InputEventMouseMotion):
		return
	var wipe: float = (event as InputEventMouseMotion).relative.length() * WIPE_PER_PIXEL
	for data in _splats:
		data.extra = float(data.extra) + wipe * (0.6 if int(data.shape) == CREAM else 1.0)
