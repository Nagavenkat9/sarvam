extends Control
# Dev preview of the wallpaper alone.

const Kit = preload("res://ui/xp_kit.gd")
const Wallpaper = preload("res://ui/xp_wallpaper.gd")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var w: Dictionary = Wallpaper.build(self)
	for i in 30:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var out := OS.get_environment("PREVIEW_OUT")
	if out == "":
		out = "user://wall.png"
	img.save_png(out)
	print("saved " + out)
	get_tree().quit()
