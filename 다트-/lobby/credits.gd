extends RefCounted
## 크레딧 화면의 글(lobby/front_door.gd 가 그린다). 재료를 새로 넣으면 docs/ASSET_REGISTER.md 와 여기를 같이 고친다.
## 라이선스 전문은 법적 고지라 번역하지 않고 원문 그대로 보여 준다.

const MAKERS: Array = ["만든 사람", ["DARTY 팀"]]
## [제목, 줄들]. 첫 화면의 왼쪽 칸과 오른쪽 칸.
const LEFT: Array[Array] = [
	MAKERS,
	["글꼴  ·  SIL Open Font License 1.1", [
		"주아  ·  The Jua Project Authors",
		"나눔손글씨 펜  ·  NHN Corporation",
		"DARTY Sign Gothic  ·  Adobe 의 Noto Sans KR 을 고친 글꼴",
	]],
	["3D 모델  ·  CC0", ["RG Poly"]],
]
const SOUNDS: Array = ["효과음  ·  CC0", [
	"rubberduck  ·  Kenney  ·  expl0it3r  ·  antumdeluge  ·  aeva",
	"starninjas  ·  supergeek  ·  nocturnalvanguard",
	"silly-sound-effects  ·  ferk",
]]
const ENGINE: String = "Godot Engine  ·  MIT License"
## 인터넷 방이 든 판에만 들어가는 것.
const ONLINE: Array[String] = ["Epic Online Services Godot  ·  Delano Lourenco  ·  MIT License", "Epic Online Services SDK  ·  Epic Games, Inc."]
const ONLINE_COPYRIGHT: String = "Copyright (c) 2022 Delano Lourenco"
## 에픽 SDK 에 든 다른 회사 프로그램의 고지(SDK 의 ThirdPartyNotices 폴더). eos_test/export_game.py 가 내보낼 때만 넣는다.
const SDK_NOTICES: String = "res://app/eos_notices"
const FONT_LICENSES: Array[String] = ["OFL.txt", "OFL_NanumPenScript.txt", "OFL_NotoSansKR.txt"]
const RULE: String = "\n\n————————————————————\n\n"


static func right(online: bool) -> Array[Array]:
	var programs: Array = [ENGINE]
	if online: programs.append_array(ONLINE)
	return [SOUNDS, ["프로그램", programs]]


## 라이선스 전문: 엔진 → 인터넷 방 플러그인 → 에픽 SDK 에 든 프로그램들 → 글꼴 → 엔진에 든 프로그램들.
static func licenses(online: bool, notices: String = SDK_NOTICES) -> String:
	var parts: PackedStringArray = ["Godot Engine\n\n" + Engine.get_license_text().strip_edges()]
	if online:
		# 같은 MIT 라이선스라 본문은 엔진 것을 쓰고 저작권 줄만 바꾼다.
		var text: String = Engine.get_license_text()
		parts.append("Epic Online Services Godot\n\n%s\n\n%s" % [ONLINE_COPYRIGHT, text.substr(text.find("Permission is hereby granted")).strip_edges()])
		for file: String in DirAccess.get_files_at(notices) if DirAccess.dir_exists_absolute(notices) else PackedStringArray():
			parts.append("Epic Online Services SDK  ·  %s\n\n%s" % [file, FileAccess.get_file_as_string(notices.path_join(file)).strip_edges()])
	for file: String in FONT_LICENSES:
		parts.append(FileAccess.get_file_as_string("res://art/fonts/" + file).strip_edges())
	var components: PackedStringArray = ["Third-party components in Godot Engine"]
	for item: Dictionary in Engine.get_copyright_info():
		var lines: PackedStringArray = [item.name]
		for piece: Dictionary in item.parts:
			for holder: String in piece.copyright:
				lines.append("Copyright (c) " + holder)
			lines.append("License: " + piece.license)
		components.append("\n".join(lines))
	parts.append("\n\n".join(components))
	var texts: Dictionary = Engine.get_license_info()
	for license: String in texts:
		parts.append("%s\n\n%s" % [license, str(texts[license]).strip_edges()])
	return RULE.join(parts)
