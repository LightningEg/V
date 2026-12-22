extends AudioStreamPlayer
# Original, generated short feedback tones. No external audio or licenses.
var enabled := true:
	set(value):
		enabled=value
		if not value:
			for voice in voices.values():
				voice.stop()
var clips := {}
var voices := {}
var played_at: Dictionary={}
func _ready() -> void:
	volume_db = -20
	clips["gather"] = _tone(220.0,100.0,0.10)
	clips["deposit"] = _tone(330.0,660.0,0.21)
	clips["hit"] = _tone(145.0,75.0,0.12)
	clips["hurt"] = _tone(105.0,55.0,0.18)
	clips["complete"] = _tone(392.0,784.0,0.32)
	clips["guide"]=_tone(510.0,640.0,0.12)
	clips["slash"]=_noise(0.14,0.55,0.12,7000.0)
	clips["shot"]=_noise(0.2,0.9,0.18,15000.0)
	clips["boom"]=_noise(0.4,0.35,0.05,17000.0)
	clips["smash"]=_noise(0.3,0.22,0.03,21000.0)
	clips["sniper"]=_noise(0.42,1.0,0.06,16000.0)
	clips["cannon"]=_noise(0.5,0.4,0.03,20000.0)
	clips["fire"]=_noise(0.6,0.12,0.05,9000.0)
	clips["alarm"]=_tone(185.0,175.0,0.85)
	clips["boss"]=_tone(118.0,58.0,1.3)
	clips["step"]=_tone(74.0,44.0,0.16)
	clips["splat"]=_noise(0.24,0.5,0.06,12000.0)
	for kind in clips:
		var voice:=AudioStreamPlayer.new()
		voice.stream=clips[kind]
		voice.volume_db=-20.0 if kind!="hurt" else -23.0
		voice.max_polyphony=1
		add_child(voice)
		voices[kind]=voice
func feedback(kind: String) -> void:
	if enabled and clips.has(kind) and DisplayServer.get_name() != "headless":
		var now:=Time.get_ticks_msec()
		if now-int(played_at.get(kind,-1000))<80:
			return
		played_at[kind]=now
		voices[kind].play()
## Air and blasts: noise that gets duller (`open` to `close`, 1 = bright).
func _noise(duration: float, open: float, close: float, loud: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(duration * rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var held := 0.0
	for i in range(count):
		var progress := float(i) / float(count)
		held = lerpf(held, rng.randf_range(-1.0, 1.0), lerpf(open, close, progress))
		bytes.encode_s16(i * 2, clampi(int(held * minf(1.0, progress * 25.0) * pow(1.0 - progress, 2.0) * loud), -32768, 32767))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.data = bytes
	return clip
func _tone(start: float, finish: float, duration: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(duration * rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var progress := float(i)/float(count)
		var frequency := lerpf(start,finish,progress)
		phase += TAU * frequency/float(rate)
		var envelope := minf(1.0,progress*18.0) * pow(1.0-progress,2.0)
		var sample := int((sin(phase)+sin(phase*1.5)*0.23+sin(phase*2.0)*0.12)*envelope*11000.0)
		bytes.encode_s16(i*2,clampi(sample,-32768,32767))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.stereo = false
	clip.data = bytes
	return clip
