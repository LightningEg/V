extends AudioStreamPlayer
## Short sounds, all made here at the start (no files, no licences). Owner, 2026-12-23 ("Do all"): loud enough for a
## phone, danger above everything else, what happens far away is quieter.
## Every clip is made equally loud (LOUD in its loudest 50 ms); how loud it is heard is the level of its group.
## A small speaker plays little below 400 Hz, so every sound of danger has its strength between 400 and 1500 Hz and
## only its weight below. tests/polish_waves_tests.gd measures all of it.
const LOUD := -14.0
const DANGER := -2.0
const GOOD := -6.0
const FIGHT := -8.0
const SOFT := -13.0
## Up to NEAR metres from the hero a sound is as loud as it gets, then it loses so much per metre, FAR at the most.
const NEAR := 8.0
const PER_METRE := 0.9
const FAR := -20.0
## The same sound again so soon is left out, unless it is a good deal closer.
const AGAIN := 80
## These come again and again: never twice at quite the same pitch.
const VARIED := ["gather", "hit", "slash", "shot", "sniper", "splat", "step", "smash", "fire"]
const VOICES := 24
const TONES := 11025
const NOISES := 22050
## kind -> [group, samples a second, gain that brings it to LOUD, layers]. A layer is a tone
## ["tone", start, seconds, from Hz, to Hz, gain, held, over, bite] or air ["air", start, seconds, open, close, gain].
## held: false = struck (dies away), true = blown (stays until its end). over and bite: the tone sounds on that
## overtone of its Hz, and how rich it is. open to close: how bright the air is, 1 = all of it.
const PARTS := {
	# danger
	"alarm": [DANGER, TONES, 0.354, [["tone", 0.0, 0.42, 220.0, 220.0, 0.7, true, 3.0, 1.3], ["tone", 0.4, 0.75, 294.0, 290.0, 0.8, true, 3.0, 1.5]]],
	"call": [DANGER - 3.0, TONES, 0.356, [["tone", 0.0, 0.16, 330.0, 330.0, 0.7, true, 2.0, 0.9], ["tone", 0.2, 0.26, 262.0, 255.0, 0.8, true, 2.0, 0.9]]],
	"boss": [DANGER, TONES, 0.334, [["tone", 0.0, 1.35, 118.0, 62.0, 0.7, true, 7.0, 3.2], ["tone", 0.0, 1.3, 90.0, 46.0, 0.45, true, 1.0, 0.0]]],
	"hurt": [DANGER, TONES, 0.399, [["tone", 0.0, 0.2, 330.0, 170.0, 0.8, false, 3.0, 1.2], ["tone", 0.0, 0.2, 110.0, 55.0, 0.6, false, 1.0, 0.0]]],
	"down": [DANGER, TONES, 0.410, [["tone", 0.0, 0.75, 392.0, 98.0, 0.7, true, 2.0, 1.1], ["tone", 0.68, 0.24, 170.0, 60.0, 0.9, false, 3.0, 1.0]]],
	# fight
	"howl": [DANGER - 3.0, TONES, 0.413, [["tone", 0.0, 0.35, 260.0, 520.0, 0.6, true, 2.0, 1.2], ["tone", 0.3, 0.8, 520.0, 330.0, 0.7, true, 2.0, 1.2]]],
	"hit": [FIGHT, TONES, 0.541, [["tone", 0.0, 0.12, 300.0, 190.0, 0.7, false, 3.0, 1.4], ["tone", 0.0, 0.12, 145.0, 75.0, 0.5, false, 1.0, 0.0]]],
	"step": [FIGHT, TONES, 0.384, [["tone", 0.0, 0.17, 150.0, 110.0, 0.9, false, 5.0, 1.5], ["tone", 0.0, 0.17, 74.0, 44.0, 0.6, false, 1.0, 0.0]]],
	"slash": [FIGHT, NOISES, 0.899, [["air", 0.0, 0.14, 0.55, 0.12, 1.0]]],
	"shot": [FIGHT, NOISES, 0.696, [["air", 0.0, 0.2, 0.7, 0.1, 1.0]]],
	"sniper": [FIGHT + 1.0, NOISES, 0.558, [["air", 0.0, 0.42, 0.8, 0.05, 1.0]]],
	"cannon": [FIGHT + 1.0, NOISES, 0.875, [["air", 0.0, 0.5, 0.4, 0.03, 1.0]]],
	"boom": [FIGHT + 2.0, NOISES, 0.977, [["air", 0.0, 0.4, 0.35, 0.05, 1.0]]],
	"smash": [FIGHT, NOISES, 1.364, [["air", 0.0, 0.3, 0.22, 0.03, 1.0]]],
	"splat": [FIGHT, NOISES, 0.846, [["air", 0.0, 0.24, 0.5, 0.06, 1.0]]],
	"fire": [FIGHT - 2.0, NOISES, 1.660, [["air", 0.0, 0.6, 0.12, 0.05, 1.0]]],
	"worn": [FIGHT, NOISES, 0.671, [["air", 0.0, 0.05, 1.0, 0.5, 0.9], ["air", 0.07, 0.16, 0.8, 0.1, 1.0]]],
	# something good
	"complete": [GOOD, TONES, 0.475, [["tone", 0.0, 0.32, 392.0, 784.0, 0.8, false, 1.0, 0.4]]],
	"built": [GOOD, TONES, 0.454, [["tone", 0.0, 0.1, 520.0, 440.0, 0.8, false, 1.0, 1.6], ["tone", 0.13, 0.1, 520.0, 440.0, 0.7, false, 1.0, 1.6], ["tone", 0.27, 0.24, 784.0, 780.0, 0.9, false, 1.0, 0.5]]],
	"won": [GOOD + 1.0, TONES, 0.355, [["tone", 0.0, 0.16, 262.0, 262.0, 0.6, true, 2.0, 0.7], ["tone", 0.15, 0.16, 330.0, 330.0, 0.6, true, 2.0, 0.7], ["tone", 0.3, 0.6, 392.0, 392.0, 0.8, true, 2.0, 0.8]]],
	"won_boss": [GOOD + 1.0, TONES, 0.368, [["tone", 0.0, 0.16, 262.0, 262.0, 0.6, true, 2.0, 0.7], ["tone", 0.15, 0.16, 330.0, 330.0, 0.6, true, 2.0, 0.7], ["tone", 0.3, 0.3, 392.0, 392.0, 0.7, true, 2.0, 0.8], ["tone", 0.58, 0.95, 523.0, 523.0, 0.7, true, 2.0, 0.8], ["tone", 0.58, 0.95, 392.0, 392.0, 0.3, true, 2.0, 0.6]]],
	# every few seconds, so the softest
	"gather": [SOFT, TONES, 0.809, [["tone", 0.0, 0.09, 440.0, 330.0, 0.8, false, 1.0, 1.0]]],
	"deposit": [SOFT + 1.0, TONES, 0.554, [["tone", 0.0, 0.21, 330.0, 660.0, 0.8, false, 1.0, 0.7]]],
	"guide": [SOFT, TONES, 0.594, [["tone", 0.0, 0.12, 510.0, 640.0, 0.8, false, 1.0, 0.3]]],
}
var enabled := true:
	set(value):
		enabled = value
		if not value:
			stop()
var clips := {}
## Who hears it: the hero. Without one everything is close.
var listener: Node3D
var _played: Dictionary = {} # kind -> [msec, dB lost on the way]

func _ready() -> void:
	for kind in PARTS:
		clips[kind] = _clip(PARTS[kind])
	var many := AudioStreamPolyphonic.new()
	many.polyphony = VOICES
	stream = many
	_guard_bus()

## However many sounds meet in a wave, nothing leaves the game louder than this.
static func _guard_bus() -> void:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limiter)

## `at`: where it happens (a Vector3). Left out for what the player does or must hear.
func feedback(kind: String, at: Variant = null) -> void:
	if not enabled or not clips.has(kind) or DisplayServer.get_name() == "headless":
		return
	var lost := faded(at)
	var now := Time.get_ticks_msec()
	var last: Array = _played.get(kind, [-1000, 0.0])
	if now - int(last[0]) < AGAIN and lost < float(last[1]) + 6.0:
		return
	_played[kind] = [now, lost]
	play_now(kind, lost)

## One after another, each a little higher: a whole vein comes in.
const STEP_UP := 1.09
const APART := 0.07
func run_up(kind: String, many: int) -> void:
	if not enabled or not clips.has(kind) or DisplayServer.get_name() == "headless":
		return
	play_now(kind)
	if many > 1:
		var row := create_tween()
		for i in range(1, mini(many, 10)):
			row.tween_interval(APART)
			row.tween_callback(play_now.bind(kind, 0.0, pow(STEP_UP, i)))

## dB that a sound at this place loses on its way to the hero.
func faded(at: Variant) -> float:
	if not at is Vector3 or listener == null:
		return 0.0
	var far := Vector2(at.x - listener.global_position.x, at.z - listener.global_position.z).length()
	return maxf(FAR, (NEAR - far) * PER_METRE) if far > NEAR else 0.0

func play_now(kind: String, lost: float = 0.0, higher: float = 0.0) -> void:
	if not playing:
		play()
	var pitch := higher if higher > 0.0 else (randf_range(0.94, 1.06) if VARIED.has(kind) else 1.0)
	(get_stream_playback() as AudioStreamPlaybackPolyphonic).play_stream(clips[kind], 0.0, float(PARTS[kind][0]) + lost, pitch)

static func _clip(row: Array) -> AudioStreamWAV:
	var rate: int = row[1]
	var end := 0.0
	for l in row[3]:
		end = maxf(end, l[1] + l[2])
	var mix := PackedFloat32Array()
	mix.resize(int(end * rate) + 1)
	for l in row[3]:
		if l[0] == "air":
			_air(mix, rate, l)
		else:
			_tone(mix, rate, l)
	var bytes := PackedByteArray()
	bytes.resize(mix.size() * 2)
	var gain: float = row[2] * 32767.0
	for i in mix.size():
		bytes.encode_s16(i * 2, clampi(int(mix[i] * gain), -32768, 32767))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.data = bytes
	return clip

static func _tone(mix: PackedFloat32Array, rate: int, l: Array) -> void:
	var first := int(l[1] * rate)
	var count := int(l[2] * rate)
	var turn: float = TAU * l[3] / rate
	var bend: float = TAU * (l[4] - l[3]) / rate / count
	var gain: float = l[5]
	var held: bool = l[6]
	var over: float = l[7]
	var bite: float = l[8]
	var one := 1.0 / count
	var phase := 0.0
	for i in count:
		var part := i * one
		phase += turn + bend * i
		var loud := minf(1.0, minf(part * 14.0, (1.0 - part) * 3.0)) if held else minf(1.0, part * 18.0) * (1.0 - part) * (1.0 - part)
		mix[first + i] += sin(phase * over + (bite * sin(phase) if bite > 0.0 else 0.0)) * loud * gain

## Air and blasts: noise that gets duller.
static func _air(mix: PackedFloat32Array, rate: int, l: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var first := int(l[1] * rate)
	var count := int(l[2] * rate)
	var open: float = l[3]
	var close: float = l[4]
	var gain: float = l[5]
	var held := 0.0
	var one := 1.0 / count
	for i in count:
		var part := i * one
		held = lerpf(held, rng.randf_range(-1.0, 1.0), lerpf(open, close, part))
		mix[first + i] += held * minf(1.0, part * 25.0) * (1.0 - part) * (1.0 - part) * gain
