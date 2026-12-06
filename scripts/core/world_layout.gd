extends RefCounted
# P1/P2 fixed layout. One arena boundary source shared by session and actors.
const ARENA_CENTER := Vector3(10,0,-11)
const ARENA_HALF := Vector2(4,3)
const HQ_PAD := Vector3(0,0.8,4)

static func inside_arena(pos: Vector3) -> bool:
	return absf(pos.x-ARENA_CENTER.x) <= ARENA_HALF.x and absf(pos.z-ARENA_CENTER.z) <= ARENA_HALF.y

static func clamp_arena(pos: Vector3, margin: float = 0.2) -> Vector3:
	pos.x = clampf(pos.x,ARENA_CENTER.x-ARENA_HALF.x+margin,ARENA_CENTER.x+ARENA_HALF.x-margin)
	pos.z = clampf(pos.z,ARENA_CENTER.z-ARENA_HALF.y+margin,ARENA_CENTER.z+ARENA_HALF.y-margin)
	return pos
