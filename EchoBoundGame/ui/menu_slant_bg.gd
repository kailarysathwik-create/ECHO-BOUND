class_name MenuSlantBg
extends Control
## Draws the translucent dark slate diagonal sidebar panel matching ECHOBOUND key art.


func _draw() -> void:
	var s := size
	if s.x <= 1.0 or s.y <= 1.0:
		return
	var top_x: float = s.x * 0.365
	var bot_x: float = s.x * 0.235
	var poly := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(top_x, 0.0),
		Vector2(bot_x, s.y),
		Vector2(0.0, s.y),
	])
	draw_colored_polygon(poly, Color(0.055, 0.082, 0.145, 0.84))
	# Hairline cyan-silver edge along diagonal cut
	draw_line(
		Vector2(top_x, 0.0),
		Vector2(bot_x, s.y),
		Color(0.62, 0.82, 0.96, 0.38),
		2.0,
		true
	)
	# Subtle bottom-left ambient cyan corner bracket above key hints
	draw_polyline(
		PackedVector2Array([
			Vector2(42.0, s.y * 0.34),
			Vector2(42.0, s.y * 0.34 - 8.0),
			Vector2(50.0, s.y * 0.34 - 8.0),
		]),
		Color(0.24, 0.88, 1.0, 0.55),
		1.5,
		true
	)
