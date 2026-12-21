extends RefCounted
## 손으로 깎은 소품 모델 창고(art/props/finale/*.res). 소품 하나 = 메시 하나, 색은 정점에 굽혀 있다.
## 메시 표면의 이름이 마감 번호(OutfitClay 의 MATTE · SHINY …)라, 읽을 때 꾸미기 소품과 같은 점토 재질을 입힌다
## → 새 재질(셰이더)이 생기지 않아 처음 나올 때 화면이 멈추지 않는다. 한 번 읽은 메시는 붙잡아 두고 다시 쓴다.
## 원점과 방향 약속은 소품마다 다르다 — docs/ASSET_REGISTER.md "마무리 소품 모델" 표를 본다.

const Clay = preload("res://art/characters/outfit_clay.gd")
const FOLDER := "res://art/props/finale/"

static var _meshes: Dictionary = {}


static func mesh(key: String) -> ArrayMesh:
	if not _meshes.has(key):
		var model: ArrayMesh = load(FOLDER + key + ".res")
		for surface in range(model.get_surface_count()):
			model.surface_set_material(surface, Clay._material(int(model.surface_get_name(surface))))
		_meshes[key] = model
	return _meshes[key]
