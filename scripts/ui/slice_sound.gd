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
