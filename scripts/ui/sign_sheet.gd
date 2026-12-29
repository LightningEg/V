extends RefCounted
## All the pictures of the maps on one sheet, with a round plate among them (2026-12-29). Drawn from one sheet, a
## hundred signs reach the phone in a handful of orders; each from its own picture they took some four hundred.
## A picture comes onto the sheet the first time it is drawn.
const CELL := 96
const EDGE := 2
const ACROSS := 8
## The rim of the plate stands here, in the middle of a soft edge.
const ROUND := 46.0
static var _sheet: Image
static var _texture: ImageTexture
static var _places := {}

static func _open() -> void:
	var side := ACROSS * (CELL + EDGE * 2)
	_sheet = Image.create(side, side, false, Image.FORMAT_RGBA8)
	for y in CELL:
		for x in CELL:
			var far := Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * CELL * 0.5)
			_sheet.set_pixel(EDGE + x, EDGE + y, Color(1, 1, 1, clampf((ROUND + 1.5 - far) / 3.0, 0.0, 1.0)))
	_texture = ImageTexture.create_from_image(_sheet)
	_places["disc"] = Rect2(EDGE, EDGE, CELL, CELL)

## Where this picture is; without a size when it has no place.
static func place(art: Texture2D) -> Rect2:
	if _sheet == null:
		_open()
	if not _places.has(art):
		var image := art.get_image() if _places.size() < ACROSS * ACROSS else null
		if image == null or image.is_empty():
			return Rect2()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		if image.get_size() != Vector2i(CELL, CELL):
			image.resize(CELL, CELL)
		var at := Vector2i(_places.size() % ACROSS, _places.size() / ACROSS) * (CELL + EDGE * 2) + Vector2i(EDGE, EDGE)
		_sheet.blit_rect(image, Rect2i(0, 0, CELL, CELL), at)
		_texture.update(_sheet)
		_places[art] = Rect2(at, Vector2(CELL, CELL))
	return _places[art]

## A round plate.
static func disc(canvas: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	if _sheet == null:
		_open()
	var half := Vector2.ONE * radius * CELL * 0.5 / ROUND
	canvas.draw_texture_rect_region(_texture, Rect2(at - half, half * 2.0), _places["disc"], color)

static func draw(canvas: CanvasItem, art: Texture2D, rect: Rect2, tint: Color = Color.WHITE) -> void:
	var from := place(art)
	if from.has_area():
		canvas.draw_texture_rect_region(_texture, rect, from, tint)
	else:
		canvas.draw_texture_rect(art, rect, false, tint)
