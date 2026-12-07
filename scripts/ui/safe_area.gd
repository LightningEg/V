extends RefCounted

static func margins(viewport: Viewport) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4(12,12,12,12)
	var screen_size:=DisplayServer.screen_get_size()
	var window_size:=DisplayServer.window_get_size()
	var safe:=DisplayServer.get_display_safe_area()
	var logical:=viewport.get_visible_rect().size
	if screen_size.x<=0 or screen_size.y<=0 or safe.size.x<=0 or safe.size.y<=0 or window_size.x<=0 or window_size.y<=0:
		return Vector4(12,12,12,12)
	# If system bars have already resized the app window, do not double-inset.
	if abs(window_size.x-screen_size.x)>8 or abs(window_size.y-screen_size.y)>8:
		return Vector4(12,12,12,12)
	var scale:=logical/Vector2(screen_size)
	return Vector4(maxf(12.0,safe.position.x*scale.x+8.0),maxf(12.0,safe.position.y*scale.y+8.0),maxf(12.0,(screen_size.x-safe.end.x)*scale.x+8.0),maxf(12.0,(screen_size.y-safe.end.y)*scale.y+8.0))
