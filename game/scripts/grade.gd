extends Control
# Present the server's result. The seal and totals stay visible on both tabs.

signal play_again
signal back_to_map
signal quit

const Kit = preload("res://ui/xp_kit.gd")
const PARTS := [
	["clues", "clues", 30], ["tries", "tries", 25],
	["clever", "cleverness", 25], ["flip", "flip", 20],
]

var seal: Kit.XpSeal
var letter: Label
var score_label: Label
var level_label: Label
var tabs: Kit.XpTabs
var bars: Array[Kit.XpProgress] = []
var values: Array[Label] = []
var penalty: Label
var best_label: Label
var lesson_label: Label
var lesson_scroll: ScrollContainer
var map_btn: Button
var stamp: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	var win := Kit.dialog(self, Kit.T("grade_title"), {
		"icon": "result", "size": Vector2(810, 446), "pad": 18, "closable": false,
	})
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 20)
	win.content.add_child(main)

	var summary := VBoxContainer.new()
	summary.alignment = BoxContainer.ALIGNMENT_CENTER
	summary.custom_minimum_size.x = 236
	summary.add_theme_constant_override("separation", 12)
	main.add_child(summary)
	level_label = Kit.label("", 15, Kit.C_LINK, true)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_child(level_label)
	seal = Kit.seal("A", 176)
	seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	letter = seal.letter
	summary.add_child(seal)
	score_label = Kit.label("", 22, Kit.C_LINK, true)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_child(score_label)

	tabs = Kit.tabs([Kit.T("tab_score"), Kit.T("tab_lesson")], {"tab_w": 124, "pad": 18})
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(tabs)
	_build_score()
	_build_lesson()

	win.content.add_child(Kit.hline())
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	win.content.add_child(actions)
	map_btn = Kit.button(Kit.T("back_to_map"), {"default": true, "min_size": Vector2(160, 36), "font_size": 15})
	map_btn.pressed.connect(back_to_map.emit)
	actions.add_child(map_btn)
	var again := Kit.button(Kit.T("play_again"), {"min_size": Vector2(154, 36), "font_size": 15})
	again.pressed.connect(play_again.emit)
	actions.add_child(again)
	var quit_btn := Kit.button(Kit.T("quit"), {"min_size": Vector2(124, 36), "font_size": 15})
	quit_btn.pressed.connect(quit.emit)
	actions.add_child(quit_btn)

func _build_score() -> void:
	var rows := VBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override("separation", 16)
	tabs.add_page(rows)
	for part in PARTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		rows.add_child(row)
		var title := Kit.label(Kit.T(part[1]), 16)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		var bar := Kit.progress_blocks({"blocks": 15, "block_w": 14, "block_h": 18})
		row.add_child(bar)
		bars.append(bar)
		var value := Kit.label("", 16, Kit.C_LINK, true)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size.x = 78
		row.add_child(value)
		values.append(value)
	rows.add_child(Kit.hline())
	penalty = Kit.label("", 14, Kit.C_RED, true)
	rows.add_child(penalty)
	var read := Kit.button(Kit.T("read_lesson"), {"min_size": Vector2(180, 34), "font_size": 14})
	read.size_flags_horizontal = Control.SIZE_SHRINK_END
	read.pressed.connect(func():
		tabs.select(1)
		tabs.buttons[1].grab_focus()
	)
	rows.add_child(read)

func _build_lesson() -> void:
	lesson_scroll = ScrollContainer.new()
	lesson_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_page(lesson_scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	lesson_scroll.add_child(body)
	body.add_child(Kit.label(Kit.T("the_lesson"), 16, Kit.C_LINK, true))
	lesson_label = Kit.label("", 18)
	lesson_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(lesson_label)
	body.add_child(Kit.hline())
	body.add_child(Kit.label(Kit.T("best_line"), 16, Kit.C_LINK, true))
	best_label = Kit.label("", 16)
	best_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(best_label)

func show_grade(data: Dictionary, level := 2) -> void:
	if stamp != null and stamp.is_valid():
		stamp.kill()
	show()
	tabs.select(0)
	map_btn.grab_focus()
	lesson_scroll.scroll_vertical = 0
	level_label.text = Kit.Tf("level_result", [level])
	score_label.text = Kit.Tf("score", [int(data.get("score", 0))])
	best_label.text = "“" + str(data.get("best_line", "")) + "”"
	lesson_label.text = str(data.get("lesson", ""))
	var parts: Dictionary = data.get("parts", {})
	var retry := int(parts.get("retry", 0))
	penalty.visible = retry != 0
	penalty.text = Kit.Tf("restarts", [-absi(retry)])
	var grade := str(data.get("grade", "D"))
	seal.set_grade(grade)
	Sound.play_music("win_sting" if grade in ["S", "A", "B"] else "lose_sting")
	Sound.play_sfx("seal_stamp", -2.0)
	seal.pivot_offset = seal.size * 0.5
	seal.modulate.a = 0.0
	seal.scale = Vector2(2.2, 2.2)
	stamp = create_tween()
	stamp.tween_property(seal, "modulate:a", 1.0, 0.12)
	stamp.parallel().tween_property(seal, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in PARTS.size():
		var points := int(parts.get(PARTS[i][0], 0))
		_show_points(0, i)
		stamp.tween_callback(Sound.play_sfx.bind("bar_fill", -8.0))
		stamp.tween_method(_show_points.bind(i), 0.0, float(points), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _show_points(points: float, index: int) -> void:
	var maximum: int = PARTS[index][2]
	bars[index].set_value(points, maximum)
	values[index].text = "%d / %d" % [roundi(points), maximum]
