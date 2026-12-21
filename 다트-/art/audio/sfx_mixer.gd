extends RefCounted
## 여러 소리가 겹칠 때의 음량 정리. ui/player_preferences.gd apply_audio 가 부른다.
##  - 경기 효과음이나 말소리가 나는 동안 음악을 잠깐 줄인다(옆 버스 소리를 듣고 누르는 컴프레서).
##  - 모든 소리의 합이 상한을 넘으면 마지막에 눌러 찢어지는 소리를 막는다.
const VOICE_BUS: StringName = &"Voice"
const CEILING_DB: float = -0.5
static var _ready: bool = false


## music = 음악 버스 번호 · game = 경기 효과음 버스 이름 · game_on = 경기 효과음이 켜져 있는가(껐으면 음악을 줄일 까닭이 없다).
static func apply(music: int, game: StringName, game_on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _ready:
		_ready = true
		AudioServer.add_bus_effect(music, _duck(game, -16.0, 1.8, 300.0))
		AudioServer.add_bus_effect(music, _duck(VOICE_BUS, -32.0, 2.5, 500.0))
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = CEILING_DB
		AudioServer.add_bus_effect(0, limiter)
	AudioServer.set_bus_effect_enabled(music, 0, game_on)


static func _duck(by: StringName, threshold: float, ratio: float, release_ms: float) -> AudioEffectCompressor:
	var effect := AudioEffectCompressor.new()
	effect.sidechain = by
	effect.threshold = threshold
	effect.ratio = ratio
	effect.attack_us = 20000.0
	effect.release_ms = release_ms
	return effect
