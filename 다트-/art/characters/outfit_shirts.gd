extends RefCounted
## [무늬 옷] 꾸미기 "옷" 칸 10번부터(줄무늬 티 · 체크 셔츠 · 하와이안 · 야구 점퍼 · 턱시도 · 산타 옷). 디자인 담당 소유.
## class_name 을 만들지 않고 preload 로 부른다(player_outfit.gd · first_person_arm.gd).
##
## 옷 모양은 캐릭터 상의 그대로 두고 무늬만 바꾼다(character_cloth.gdshader 의 pattern) → 어깨 보정 · 몸짓이 그대로 맞는다.
## 캐릭터마다 덧붙은 조각(깃 · 소맷단 · 주머니 …)은 아래 표의 색으로 칠하고, 빈 글자("")면 떼어 낸다.
## 새 무늬 옷: 셰이더에 무늬를 더하고 → 여기 LIST 맨 뒤 → player_outfit.gd SLOTS · SHIRT_COLORS 맨 뒤 → player_wallet.gd 값.

const FIRST: int = 10
const SHADER: Shader = preload("res://art/characters/character_cloth.gdshader")
const LIST: Array[Dictionary] = [
	{"name": "줄무늬 티", "pattern": 6, "main": "ece3cf", "a": "2f4a73", "b": "b8343a", "collar": "2f4a73", "neck": "2f4a73", "cuff": "2f4a73"},
	{"name": "체크 셔츠", "pattern": 7, "main": "a8322d", "a": "2a2226", "b": "e6d9bd", "collar": "a8322d", "neck": "e6dcc6", "cuff": "7a2725"},
	{"name": "하와이안 셔츠", "pattern": 8, "main": "1f7f86", "a": "f2dfc0", "b": "e8695a", "collar": "1f7f86", "neck": "f0e6d2", "cuff": "1a6b72"},
	{"name": "야구 점퍼", "pattern": 9, "main": "27365f", "a": "e8dfca", "b": "d8973a", "collar": "27365f", "neck": "d8973a", "cuff": "d8973a"},
	{"name": "턱시도", "pattern": 10, "main": "27252d", "a": "f0ebdf", "b": "b8343a", "collar": "f0ebdf", "neck": "f0ebdf", "cuff": "f0ebdf"},
	{"name": "산타 옷", "pattern": 11, "main": "b52d33", "a": "f3eee4", "b": "2a2226", "collar": "f3eee4", "neck": "f3eee4", "cuff": "f3eee4"},
]
## 캐릭터 자료 clean.extras 의 조각 순서 → 역할. 여기 없는 조각(바짓단 · 발목 고리)은 캐릭터 색 그대로다.
const ROLES: Dictionary = {
	"base": ["neck"],
	"jun": ["collar", "neck", "pocket", "pocket", "cuff", "cuff"],
	"som": ["neck", "pocket", "pocket", "cuff", "", "cuff", ""],
	"on": ["collar", "cuff", "pocket", "", "cuff", "pocket", "", "neck"],
}
## 목 둘레를 속 고리가 막아 주는 캐릭터는 티셔츠에서 깃을 뗀다.
const COLLAR_OFF: Dictionary = {"줄무늬 티": ["jun"]}
## 밑단 높이(m) — 허리띠 · 밑단 띠 자리. 솜은 짧은 상의.
const HEM: Dictionary = {"som": 0.865}

static var _materials: Dictionary = {}


## 꾸미기 옷 번호의 무늬(무늬 옷이 아니면 빈 표).
static func of(index: int) -> Dictionary:
	return LIST[index - FIRST] if index >= FIRST and index - FIRST < LIST.size() else {}


## 조각 색: null = 캐릭터 색 그대로 · "" = 떼어 낸다 · Color = 이 색.
static func part_color(spec: Dictionary, id: String, order: int) -> Variant:
	var roles: Array = ROLES.get(id, [])
	var role: String = str(roles[order]) if order < roles.size() else ""
	if role == "":
		return null
	if role == "pocket" or (role == "collar" and (COLLAR_OFF.get(spec.name, []) as Array).has(id)):
		return ""
	return Color(str(spec[role]))


## 무늬 재질(옷 · 밑단 높이마다 하나를 같이 쓴다).
static func material(index: int, id: String) -> ShaderMaterial:
	var spec: Dictionary = of(index)
	var hem: float = float(HEM.get(id, 0.779))
	var key: String = "%d/%.3f" % [index, hem]
	if not _materials.has(key):
		var made := ShaderMaterial.new()
		made.resource_name = "Shirt_%d" % index
		made.shader = SHADER
		made.set_shader_parameter("pattern", int(spec.pattern))
		made.set_shader_parameter("c_main", Color(str(spec.main)))
		made.set_shader_parameter("c_a", Color(str(spec.a)))
		made.set_shader_parameter("c_b", Color(str(spec.b)))
		made.set_shader_parameter("hem", hem)
		_materials[key] = made
	return _materials[key]
