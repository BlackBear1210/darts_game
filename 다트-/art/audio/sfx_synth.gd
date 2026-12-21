extends RefCounted
## 녹음이 없는 효과음을 수식으로 만든다(저작권 걱정이 없다). 트는 곳은 sfx.gd.
## 소리 종류: bounce(통통) crank(가챠 손잡이) pop(캡슐 열림) coin(동전) buzzer(종료 부저) swish(골인) squeak(고무 장난감)
##           motor(집게 모터) fanfare(당첨) gulp(꿀꺽) tick(남은 시간 째깍) pop_up(감정표현 말풍선) ding(바 종)
##           shutter(롤 셔터 촤라락…쾅 — art/dart_machine/roll_shutter.gd)
const SAMPLE_RATE := 22050
## 소리 종류별 길이(초). 처음 부를 때 GDScript 로 한 표본씩 만들어 그 프레임이 멈추므로(2026-12-02 측정)
## app/asset_warmup.gd 가 타이틀에서 이 목록을 한 프레임에 하나씩 미리 만든다. 새 소리를 더하면 여기에도 넣는다.
const SECONDS: Dictionary = {"bounce": 0.18, "crank": 0.5, "pop": 0.3, "coin": 0.35, "buzzer": 0.8, "swish": 0.45, "squeak": 0.3,
	"motor": 0.6, "fanfare": 0.9, "gulp": 0.8, "tick": 0.06, "pop_up": 0.14, "ding": 1.1, "shutter": 0.75}


static func make(kind: String) -> AudioStreamWAV:
	var seconds: float = SECONDS.get(kind, 0.25)
	var count := int(SAMPLE_RATE * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	# 시드를 고정해 매번 같은 소리가 나게 한다.
	rng.seed = hash(kind)
	var noise_low := 0.0
	for i in range(count):
		var t := float(i) / SAMPLE_RATE
		var left := 1.0 - float(i) / count
		var noise := rng.randf_range(-1.0, 1.0)
		noise_low = lerpf(noise_low, noise, 0.08)
		var value := 0.0
		match kind:
			"gulp":
				# 꿀꺽 세 번: 목에서 나는 낮은 "꿀" 소리가 짧게 아래로 꺾이고 거품 잡음이 조금 섞인다.
				var beat := fmod(t, 0.26)
				value = sin(TAU * (230.0 - 300.0 * beat) * beat) * exp(-beat * 18.0) * 0.6 + noise_low * exp(-beat * 26.0) * 0.3
			"bounce":
				value = sin(TAU * (260.0 - 120.0 * t / seconds) * t) * exp(-t * 18) * 0.8
			"crank":
				# 딸깍딸깍 세 번.
				var click := fmod(t, seconds / 3.0)
				value = (noise * exp(-click * 160) * 0.8 + sin(TAU * 900 * t) * exp(-click * 90) * 0.3)
			"pop":
				value = sin(TAU * (500.0 + 900.0 * t) * t) * exp(-t * 22) * 0.6 + noise * exp(-t * 80) * 0.6
			"tick":
				# 시계 초침처럼 짧고 마른 소리: 높은 사인 + 아주 빠른 감쇠.
				value = sin(TAU * 1800 * t) * exp(-t * 90.0) * 0.35
			"pop_up":
				# 말풍선이 톡 튀어나오는 소리: 짧게 위로 미끄러지는 음.
				value = sin(TAU * (500.0 + 2200.0 * t) * t) * exp(-t * 22.0) * 0.4
			"shutter":
				# 롤 셔터: 얇은 금속 날개가 레일에서 빠르게 덜컹거리는 "촤라락"(딸깍 간격이 점점 촘촘해짐, 금속 울림 섞음)
				# → 0.31초(앞 바가 가운데에 닿는 순간, roll_shutter.gd SLAM_AT) 에 낮은 "쾅" + 짧은 금속 떨림.
				var slam: float = 0.31
				if t < slam:
					var rattle := fmod(t * (34.0 + 120.0 * t), 1.0)
					value = (noise * 0.55 + sin(TAU * 2350.0 * t) * 0.3) * exp(-rattle * 28.0) * minf(1.0, t * 30.0) * 0.5
				else:
					var after: float = t - slam
					value = sin(TAU * 78.0 * after) * exp(-after * 13.0) * 0.75 + noise_low * exp(-after * 22.0) * 0.9 \
						+ sin(TAU * 610.0 * after) * exp(-after * 9.0) * 0.16 + noise * exp(-after * 40.0) * 0.25
			"ding":
				# 바 종(2026-10-31 밤 건드리기): 맑은 기음 + 어긋난 배음 두 개가 천천히 사라진다(작은 종 "딩~").
				value = (sin(TAU * 1320 * t) * 0.5 + sin(TAU * 3170 * t) * 0.22 * exp(-t * 5.0) + sin(TAU * 2640 * t) * 0.12) * exp(-t * 3.2) * 0.5
			"coin":
				value = (sin(TAU * 988 * t) if t < 0.09 else sin(TAU * 1319 * t)) * exp(-fmod(t, 0.09) * 6) * 0.3 * left
			"buzzer":
				value = signf(sin(TAU * 140 * t)) * 0.22 * (1.0 if t < seconds - 0.05 else left * 20.0)
			"swish":
				value = noise_low * exp(-t * 6) * 0.8 + sin(TAU * 1568 * t) * exp(-maxf(0.0, t - 0.1) * 10) * (0.2 if t > 0.1 else 0.0)
			"squeak":
				value = sin(TAU * (900.0 + 500.0 * sin(t * 30.0)) * t) * sin(PI * t / seconds) * 0.35
			"motor":
				value = (sin(TAU * 95 * t) * 0.4 + sin(TAU * 190 * t) * 0.2 + noise_low * 0.4) * (0.6 + 0.4 * sin(t * 50.0)) * minf(1.0, left * 8.0)
			"fanfare":
				var note: float = [523.25, 659.25, 783.99, 1046.5][mini(3, int(t / 0.16))]
				value = (sin(TAU * note * t) + 0.4 * sin(TAU * note * 2.0 * t)) * 0.18 * minf(1.0, left * 4.0)
			_:
				value = noise * exp(-t * 30) * 0.4
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav
