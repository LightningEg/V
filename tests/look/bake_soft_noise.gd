extends SceneTree
## Makes assets/look/soft_noise.res (see scripts/view/look/soft_noise.gd):
##   godot --headless --path . --script res://tests/look/bake_soft_noise.gd
const SPAN := 64
const SIZE := 512

func _lattice(rng: RandomNumberGenerator, n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n * n)
	for i in n * n:
		out[i] = rng.randf()
	return out

func _octave(rng: RandomNumberGenerator, n: int) -> PackedFloat32Array:
	var at := _lattice(rng, n)
	var out := PackedFloat32Array()
	out.resize(SIZE * SIZE)
	for y in SIZE:
		var v := (float(y) + 0.5) * n / SIZE
		var j := int(v)
		var fy := smoothstep(0.0, 1.0, v - j)
		for x in SIZE:
			var u := (float(x) + 0.5) * n / SIZE
			var i := int(u)
			var fx := smoothstep(0.0, 1.0, u - i)
			var a := lerpf(at[j * n + i], at[j * n + (i + 1) % n], fx)
			var b := lerpf(at[(j + 1) % n * n + i], at[(j + 1) % n * n + (i + 1) % n], fx)
			out[y * SIZE + x] = lerpf(a, b, fy)
	return out

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222
	var octaves := [_octave(rng, SPAN), _octave(rng, SPAN * 2), _octave(rng, SPAN * 4)]
	var single := _octave(rng, SPAN)
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGH)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			image.set_pixel(x, y, Color(octaves[0][i] * 0.5 + octaves[1][i] * 0.25 + octaves[2][i] * 0.125, single[i], 0))
	image.generate_mipmaps()
	print("saved: ", ResourceSaver.save(ImageTexture.create_from_image(image), "res://assets/look/soft_noise.res", ResourceSaver.FLAG_COMPRESS))
	quit()
