extends Control
# Read-only Notepad for the clues collected in this level.

signal closed

const Kit = preload("res://ui/xp_kit.gd")

var clues: Array = []
var found: Dictionary = {}
var rows: Array[Label] = []
var win: Kit.XpWindow
var count: Label
var scroll: ScrollContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	win = Kit.dialog(self, Kit.T("notes_title"), {"size": Vector2(720, 370), "icon": "notes"})
	win.closed.connect(_close)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	win.content.add_child(heading)
	heading.add_child(Kit.icon("clue", 26))
	heading.add_child(Kit.label(Kit.T("clue_notes"), 17, Kit.C_LINK, true))
	count = Kit.label("", 14, Kit.C_LINK)
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(count)

	var paper := PanelContainer.new()
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.border_color = Kit.C_INPUT_BORDER
	style.set_border_width_all(1)
	style.set_content_margin_all(14)
	paper.add_theme_stylebox_override("panel", style)
	win.content.add_child(paper)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 8)
	scroll.add_child(page)
	for i in 3:
		if i > 0:
			page.add_child(Kit.hline())
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 48
		row.add_theme_constant_override("separation", 14)
		page.add_child(row)
		row.add_child(Kit.label("%02d" % (i + 1), 15, Kit.C_LINK, true))
		var line := Kit.label("", 17)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(line)
		rows.append(line)

	var status := HBoxContainer.new()
	win.content.add_child(status)
	var hint := Kit.label(Kit.T("notes_hint"), 14, Kit.C_DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(hint)
	var close := Kit.button(Kit.T("close"), {"min_size": Vector2(124, 32), "font_size": 14})
	close.pressed.connect(_close)
	status.add_child(close)

func set_clues(clue_list: Array, found_map: Dictionary) -> void:
	clues = clue_list
	found = found_map
	_update()

func _update() -> void:
	count.text = Kit.Tf("clues_count", [found.size(), clues.size()])
	for i in rows.size():
		var collected := i < clues.size() and found.has(clues[i].id)
		rows[i].text = clues[i].text if collected else Kit.T("notes_empty")
		rows[i].add_theme_color_override("font_color", Kit.C_TEXT if collected else Kit.C_DIM)

func open() -> void:
	_update()
	scroll.scroll_vertical = 0
	win.open()
	show()

func _close() -> void:
	hide()
	closed.emit()

# Intercept Tab before focus navigation can consume the notebook shortcut.
func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("notebook") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		_close()
