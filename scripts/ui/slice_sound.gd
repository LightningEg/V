extends AudioStreamPlayer
# Original, generated short feedback tones. No external audio or licenses.
var enabled := true
var clips := {}
func _ready() -> void:
	volume_db = -20
	clips["gather"] = _tone(220.0,100.0,0.10)
	clips["deposit"] = _tone(330.0,660.0,0.21)
	clips["hit"] = _tone(145.0,75.0,0.12)
	clips["hurt"] = _tone(105.0,55.0,0.18)
	clips["complete"] = _tone(392.0,784.0,0.32)
	clips["guide"]=_tone(510.0,640.0,0.12)
func feedback(kind: String) -> void:
	if enabled and clips.has(kind) and DisplayServer.get_name() != "headless":
		stream = clips[kind]
		play()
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
