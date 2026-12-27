extends Control
# Patience shown as oil lamps. Lit lamps burn; lost ones go dark.

var total := 5:
	set(v):
		total = v
		queue_redraw()
var lit := 5:
	set(v):
		lit = v
		queue_redraw()

func _draw() -> void:
	var gap := 46.0
	for i in total:
		var x := 22.0 + i * gap
		var y := 30.0
		var on := i < lit
		# Clay bowl.
		var bowl := PackedVector2Array([
			Vector2(x - 13, y), Vector2(x + 13, y),
			Vector2(x + 8, y + 11), Vector2(x - 8, y + 11),
		])
		draw_colored_polygon(bowl, Color(0.62, 0.47, 0.28) if on else Color(0.25, 0.25, 0.28))
		if on:
			# Flame.
			var flame := PackedVector2Array([
				Vector2(x, y - 18), Vector2(x + 7, y - 5),
				Vector2(x, y), Vector2(x - 7, y - 5),
			])
			draw_colored_polygon(flame, Color(1.0, 0.72, 0.25))
			draw_circle(Vector2(x, y - 6), 3.0, Color(1.0, 0.9, 0.55))
		else:
			# A thin wisp of smoke.
			draw_line(Vector2(x, y - 14), Vector2(x + 3, y - 4), Color(0.4, 0.4, 0.43), 2.0)
