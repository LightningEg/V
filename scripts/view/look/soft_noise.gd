extends RefCounted
## The soft noise of the ground, the paths, the hills and the mist, as a picture made beforehand. Working it out for
## every pixel (up to 64 sines each on the ground) was the heaviest thing the graphics chip of a phone had to do.
## R: three octaves added up (0..0.875), G: one octave. The picture covers 64 x 64 units and repeats without a seam.
## View only. Made by tests/look/bake_soft_noise.gd.
const PICTURE := preload("res://assets/look/soft_noise.res")
const SPAN := 64
const CODE := """
uniform sampler2D soft_noise : repeat_enable, filter_linear_mipmap;
float noise(vec2 p){ return texture(soft_noise, p / 64.0).g; }
float fbm(vec2 p){ return texture(soft_noise, p / 64.0).r; }
"""

## A shader whose code says NOISE where these functions belong.
static func shader(code: String) -> Shader:
	var made := Shader.new()
	made.code = code.replace("NOISE", CODE)
	made.set_default_texture_parameter("soft_noise", PICTURE)
	return made
