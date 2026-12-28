extends Control
# Patience shown as chunky blocks: green, then yellow, then red as patience drops.

var total := 5:
	set(v):
		total = v
		_update_min()
		queue_redraw()
var lit := 5:
	set(v):
		lit = v
		queue_redraw()

const BLOCK_W := 26.0
const BLOCK_H := 18.0
const GAP := 4.0

func _update_min() -> void:
	custom_minimum_size = Vector2(maxf(1, total) * (BLOCK_W + GAP) - GAP, BLOCK_H + 4.0)

func _ready() -> void:
	_update_min()

func _draw() -> void:
	var ratio := float(lit) / float(maxi(1, total))
	var top := Color("#9BEA7A")
	var bot := Color("#2E9E2E")
	var border := Color("#1B6B2C")
	if lit <= 1:
		top = Color("#FF9A8A")
		bot = Color("#D32F2F")
		border = Color("#8E1B12")
	elif ratio <= 0.6:
		top = Color("#FFE97A")
		bot = Color("#E0A21E")
		border = Color("#8A5A0A")
	for i in total:
		var x := i * (BLOCK_W + GAP)
		var y := (size.y - BLOCK_H) * 0.5
		draw_rect(Rect2(x, y, BLOCK_W, BLOCK_H), Color("#D9D6C8"))
		draw_rect(Rect2(x, y, BLOCK_W, 1), Color("#B8B4A4"))
		draw_rect(Rect2(x, y, BLOCK_W, BLOCK_H), Color("#9A9686"), false, 1.0)
		if i < lit:
			draw_rect(Rect2(x, y, BLOCK_W, BLOCK_H), bot)
			draw_rect(Rect2(x, y, BLOCK_W, 8), top)
			draw_rect(Rect2(x, y, BLOCK_W, 1), border)
			draw_rect(Rect2(x, y, BLOCK_W, BLOCK_H), border, false, 1.0)
