extends MultiMeshInstance3D
## One picture for the same small thing at many places: the round spot under everybody's feet, or the sign over
## everybody's head. However many people there are, it is one draw call. Whoever has a place says where it is now;
## who says nothing costs nothing. View only.
const STEP := 32
const GONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -50, 0))
var _at: Array[Transform3D] = []
var _data := PackedColorArray()
var _free: PackedInt32Array = []

func setup(mesh: Mesh, material: Material, with_data := false) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = with_data
	multimesh.mesh = mesh
	# The whole valley: working out how far they reach at every step would cost more than it saves.
	multimesh.custom_aabb = AABB(Vector3(-150, -5, -150), Vector3(300, 20, 300))
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func take() -> int:
	if _free.is_empty():
		var had := _at.size()
		_at.resize(had + STEP)
		_data.resize(had + STEP)
		multimesh.instance_count = had + STEP # this empties them all
		for i in had + STEP:
			if i >= had:
				_at[i] = GONE
				_free.append(had + STEP - 1 - (i - had))
			multimesh.set_instance_transform(i, _at[i])
			if multimesh.use_custom_data:
				multimesh.set_instance_custom_data(i, _data[i])
	var place := _free[-1]
	_free.remove_at(_free.size() - 1)
	return place

func give_back(place: int) -> void:
	clear(place)
	_free.append(place)

func put(place: int, at: Transform3D) -> void:
	if _at[place] != at:
		_at[place] = at
		multimesh.set_instance_transform(place, at)

func clear(place: int) -> void:
	put(place, GONE)

func tell(place: int, data: Color) -> void:
	if _data[place] != data:
		_data[place] = data
		multimesh.set_instance_custom_data(place, data)

## Places that show something (tests).
func shown() -> int:
	return _at.filter(func(at): return at != GONE).size()
