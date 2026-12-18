class_name MenuGlyph
extends Control
## Crisp vector-drawn menu row glyphs (play, plus, folder, gear, layers, power).

@export var glyph: String = "play":
	set(v):
		glyph = v
		queue_redraw()
@export var tint: Color = Color(0.92, 0.96, 1.0, 0.95):
	set(v):
		tint = v
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.36
	match glyph:
		"play":
			var pts := PackedVector2Array([
				c + Vector2(-r * 0.55, -r * 0.78),
				c + Vector2(r * 0.82, 0.0),
				c + Vector2(-r * 0.55, r * 0.78),
			])
			draw_colored_polygon(pts, tint)
		"plus":
			draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), tint, 2.2, true)
			draw_line(c + Vector2(0, -r), c + Vector2(0, r), tint, 2.2, true)
		"folder":
			var rect := PackedVector2Array([
				c + Vector2(-r, -r * 0.65),
				c + Vector2(-r * 0.2, -r * 0.65),
				c + Vector2(0.0, -r * 0.38),
				c + Vector2(r, -r * 0.38),
				c + Vector2(r, r * 0.72),
				c + Vector2(-r, r * 0.72),
				c + Vector2(-r, -r * 0.65),
			])
			draw_polyline(rect, tint, 1.9, true)
		"gear":
			draw_arc(c, r * 0.45, 0.0, TAU, 20, tint, 2.0, true)
			for i in range(8):
				var a: float = float(i) * (TAU / 8.0)
				var dir := Vector2(cos(a), sin(a))
				draw_line(c + dir * (r * 0.68), c + dir * (r * 0.98), tint, 2.2, true)
		"layers":
			for off_y: float in [-r * 0.42, 0.0, r * 0.42]:
				var d := PackedVector2Array([
					c + Vector2(0.0, off_y - r * 0.36),
					c + Vector2(r * 0.92, off_y),
					c + Vector2(0.0, off_y + r * 0.36),
					c + Vector2(-r * 0.92, off_y),
					c + Vector2(0.0, off_y - r * 0.36),
				])
				draw_polyline(d, tint, 1.6, true)
		"power":
			draw_arc(c + Vector2(0, r * 0.08), r * 0.76, -PI * 0.22, PI * 1.22, 22, tint, 2.0, true)
			draw_line(c + Vector2(0, -r * 0.92), c + Vector2(0, r * 0.02), tint, 2.2, true)
