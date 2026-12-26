extends SceneTree
## 미리 읽은 경기 장면을 만들기 전에, 그 장면이 쓰는 스크립트가 다 읽혔는지 기다리는가(app/asset_warmup.gd _wait_for_scripts).
## 2026-12-26: game.gd 가 preload 한 shove.gd 가 덜 읽힌 채 경기가 시작되면 시야가 돌아가지 않았다.
##   godot --headless --path . --script res://tests/test_asset_warmup.gd
const DELAY_MS: int = 150

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	if value: return
	_failed = true
	printerr("FAIL: ", message)


func _run() -> void:
	var warmup: GDScript = load("res://app/asset_warmup.gd")
	# 장면에 붙은 스크립트뿐 아니라 그 안에서 preload 한 것까지 본다.
	var scene: PackedScene = load(warmup.GAME_SCENE)
	var from: int = Time.get_ticks_usec()
	var scripts: Array[Script] = warmup._wait_for_scripts(scene)
	var paths: Array = scripts.map(func(script: Script) -> String: return script.resource_path)
	print("scripts=%d %.1fms" % [scripts.size(), (Time.get_ticks_usec() - from) / 1000.0])
	for path: String in ["res://game/game.gd", "res://game/player/shove.gd", "res://ui/effect_icons.gd", "res://game/match/finale/finale_stage.gd"]:
		check(path in paths, "경기 장면이 쓰는 스크립트를 확인한다: %s" % path)

	# 덜 읽힌 스크립트가 있으면 다른 스레드가 다 읽을 때까지 기다린다.
	var late := GDScript.new()
	late.source_code = "extends Node"
	check(not late.can_instantiate(), "아직 읽지 않은 스크립트로 시험한다")
	var reader := Thread.new()
	reader.start(func() -> void:
		OS.delay_msec(DELAY_MS)
		late.reload())
	var begun: int = Time.get_ticks_msec()
	scripts = warmup._wait_for_scripts({"안쪽": [late]})
	var waited: int = Time.get_ticks_msec() - begun
	reader.wait_to_finish()
	check(late in scripts and late.can_instantiate() and waited >= DELAY_MS - 20, "다 읽힐 때까지 기다린다: %dms" % waited)
	if not _failed: print("PASS: asset warmup — every script the game scene uses is ready before it is built")
	quit(1 if _failed else 0)
