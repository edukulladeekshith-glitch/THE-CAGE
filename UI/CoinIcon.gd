extends Control


func _draw() -> void:
	var center := size * 0.5
	var r := minf(size.x, size.y) * 0.44
	draw_circle(center, r, Color(0.82, 0.56, 0.14, 1.0))
	draw_circle(center, r * 0.84, Color(0.98, 0.78, 0.28, 1.0))
	draw_arc(center, r * 0.66, -PI * 0.85, -PI * 0.15, 12, Color(1.0, 0.94, 0.68, 0.85), 1.6)
	draw_line(
		Vector2(center.x, center.y - r * 0.38),
		Vector2(center.x, center.y + r * 0.38),
		Color(0.75, 0.48, 0.1, 0.95),
		2.0
	)
