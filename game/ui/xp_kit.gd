extends RefCounted
# VeerOS UI kit: early-2000s home computer look, drawn by code.
# Functions: window, button, tabs, slider, check_box, radio_button, progress_blocks,
# balloon, message_box, icon, taskbar, start_menu, desktop_icon, seal, label.
# Theme resource: res://ui/veer_theme.tres

const Base = preload("res://ui/xp_base.gd")
const Box = preload("res://ui/xp_box.gd")
const Icons = preload("res://ui/xp_icons.gd")
const Strings = preload("res://ui/xp_strings.gd")

const C_TITLE_TOP := Color("#0997FF")
const C_TITLE_MID := Color("#0053EE")
const C_TITLE_BOT := Color("#0144D0")
const C_FACE := Color("#ECE9D8")
const C_FACE_DARK := Color("#D4D0C8")
const C_BTN_BORDER := Color("#003C74")
const C_SEL := Color("#316AC5")
const C_TASKBAR := Color("#245EDC")
const C_START := Color("#3C9A3C")
const C_BALLOON := Color("#FFFFE1")
const C_PANEL_TOP := Color("#7BA2E7")
const C_PANEL_BOT := Color("#6375D6")
const C_TEXT := Color("#1A1A1A")
const C_DIM := Color("#5B5B5B")
const C_WHITE := Color("#FFFFFF")
const C_LINK := Color("#0A3D91")
const C_ORANGE := Color("#D9701A")
const C_GREEN := Color("#2E8B2E")
const C_RED := Color("#C62828")
const C_INPUT_BORDER := Color("#7F9DB9")
const C_HOVER_BLUE := Color("#E8F1FB")

static func T(key: String) -> String:
	return Base.T(key)

static func npc_name(name: String) -> String:
	return Base.npc_name(name)

static func Tf(key: String, args: Array) -> String:
	return Base.Tf(key, args)

static func theme() -> Theme:
	return Base.theme()

static func font() -> Font:
	return Base.font()

static func bold_font() -> Font:
	return Base.bold_font()

static func bold_italic_font() -> Font:
	return Base.bold_italic_font()

static func box_props(d: Dictionary) -> Dictionary:
	return Base.box_props(d)

static func box(d: Dictionary) -> Control:
	return Base.box(d)

static func draw_icon(ci: CanvasItem, kind: String, rect: Rect2, extra := {}) -> void:
	Base.draw_icon(ci, kind, rect, extra)

static func progress_palette(name: String) -> Array:
	return Base.progress_palette(name)

static func play_sfx(sfx_name: String, db := -6.0) -> void:
	Base.play_sfx(sfx_name, db)

static func label(text: String, size := 14, color := C_TEXT, bold := false) -> Label:
	return Base.label(text, size, color, bold)

static func title_label(text: String) -> Label:
	return Base.title_label(text)

static func spacer(w := 0.0, h := 0.0) -> Control:
	return Base.spacer(w, h)

static func hline() -> Control:
	return XpEtch.new()

static func dim_layer(alpha := 0.35, color := Color(0, 0, 0)) -> ColorRect:
	return Base.dim_layer(alpha, color)

static func text_box(opts := {}) -> LineEdit:
	return Base.text_box(opts)

static func icon(kind: String, px := 48.0, extra := {}) -> XpIcon:
	return XpIcon.new(kind, px, extra)

static func button(text: String, opts := {}) -> XpButton:
	return XpButton.new(text, opts)

static func icon_button(kind: String, opts := {}) -> XpIconButton:
	return XpIconButton.new(kind, opts)

static func window(title: String, opts := {}) -> XpWindow:
	return XpWindow.new(title, opts)

# Center on the expanding game canvas when opened or resized, allowing dragging in between.
static func dialog(parent: Control, title: String, opts: Dictionary) -> XpWindow:
	parent.theme = theme()
	parent.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(dim_layer(0.48, Color("#081933")))
	var win := window(title, opts)
	parent.add_child(win)
	parent.resized.connect(win.center_in_parent)
	parent.visibility_changed.connect(win.center_in_parent)
	win.center_in_parent()
	return win

static func tabs(names: Array, opts := {}) -> XpTabs:
	return XpTabs.new(names, opts)

static func progress_blocks(opts := {}) -> XpProgress:
	return XpProgress.new(opts)

static func balloon(opts := {}) -> XpBalloon:
	return XpBalloon.new(opts)

static func message_box(parent: Node, title: String, text: String, opts := {}) -> XpMsgBox:
	var mb := XpMsgBox.new(title, text, opts)
	parent.add_child(mb)
	if bool(opts.get("open", true)):
		mb.open()
	return mb

static func seal(grade := "A", px := 170.0) -> XpSeal:
	return XpSeal.new(grade, px)

static func pot_logo(px := 96.0) -> XpIcon:
	return XpIcon.new("pot", px)

static func status_light(color := Color("#3CD23C"), px := 14.0) -> XpStatusLight:
	return XpStatusLight.new(color, px)

static func level_meter(px := 18.0) -> XpLevelMeter:
	return XpLevelMeter.new(px)

static func desktop_icon(kind: String, text: String, opts := {}) -> XpDesktopIcon:
	return XpDesktopIcon.new(kind, text, opts)

static func taskbar(opts := {}) -> XpTaskbar:
	return XpTaskbar.new(opts)

static func start_menu() -> XpStartMenu:
	return XpStartMenu.new()

static func menu_bar(items: Array) -> XpMenuBar:
	return XpMenuBar.new(items)

static func menu_item(text: String, icon_kind := "", opts := {}) -> XpMenuItem:
	return XpMenuItem.new(text, icon_kind, opts)

static func check_box(text: String, opts := {}) -> CheckBox:
	return Base.check_box(text, opts)

static func radio_button(text: String, group: ButtonGroup, opts := {}) -> CheckBox:
	return Base.radio_button(text, group, opts)

static func slider(opts := {}) -> HSlider:
	return Base.slider(opts)

# =====================================================================
# Widgets
# =====================================================================

class XpIcon extends Control:
	var kind := "folder"
	var extra := {}

	func _init(p_kind := "folder", p_px := 48.0, p_extra := {}) -> void:
		kind = p_kind
		extra = p_extra
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(p_px, p_px)
		size = Vector2(p_px, p_px)

	func _draw() -> void:
		Base.draw_icon(self, kind, Rect2(Vector2.ZERO, size), extra)

	func set_kind(k: String) -> void:
		kind = k
		queue_redraw()

class XpEtch extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(0, 2)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_line(Vector2(0, 0.5), Vector2(size.x, 0.5), Color("#A0A0A0"), 1.0)
		draw_line(Vector2(0, 1.5), Vector2(size.x, 1.5), Color("#FFFFFF"), 1.0)

class XpButton extends Button:
	var bg: Control
	var kind := "normal"
	var is_default := false
	var active := false
	var hovered := false
	var _down := false
	var _focused := false

	func _init(p_text := "", p_opts := {}) -> void:
		text = p_text
		kind = str(p_opts.get("kind", "normal"))
		is_default = bool(p_opts.get("default", false))
		flat = true
		focus_mode = Control.FOCUS_ALL if bool(p_opts.get("focus", true)) else Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = p_opts.get("min_size", Vector2(75, 23))
		if p_opts.has("font_size"):
			add_theme_font_size_override("font_size", int(p_opts["font_size"]))
		else:
			add_theme_font_size_override("font_size", 13)
		add_theme_font_override("font", Base.font())
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		if kind == "task":
			for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
				add_theme_color_override(cn, Color.WHITE)
			add_theme_color_override("font_disabled_color", Color("#B8C8E8"))
			add_theme_font_override("font", Base.bold_font())
		else:
			for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
				add_theme_color_override(cn, Base.C_TEXT)
			add_theme_color_override("font_disabled_color", Color("#8A8A8A"))
		bg = Base.box({})
		bg.show_behind_parent = true
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		mouse_entered.connect(_on_enter)
		mouse_exited.connect(_on_exit)
		button_down.connect(_on_down)
		button_up.connect(_on_up)
		focus_entered.connect(_on_focus)
		focus_exited.connect(_on_blur)
		pressed.connect(_on_pressed)
		_refresh()

	func _refresh() -> void:
		var p := {}
		if kind == "flat":
			if disabled:
				p = {"top": Color(0, 0, 0, 0), "bottom": Color(0, 0, 0, 0), "border_w": 0.0}
			elif _down:
				p = {"top": Color("#C9DDF5"), "bottom": Color("#B5D0F0"), "border": Color("#7F9DB9"), "border_w": 1.0, "r": 2}
			elif hovered:
				p = {"top": Color("#F6FAFF"), "bottom": Color("#DCEBFA"), "border": Color("#7F9DB9"), "border_w": 1.0, "r": 2}
			else:
				p = {"top": Color(0, 0, 0, 0), "bottom": Color(0, 0, 0, 0), "border_w": 0.0}
		elif kind == "tab":
			if active:
				p = {"top": Color("#FFFFFF"), "bottom": Color("#ECE9D8"), "border": Color("#7F9DB9"), "border_w": 1.0, "r": [3, 3, 0, 0], "top_line": 1.0, "top_line_col": Color(1, 1, 1, 0.9)}
			elif _down:
				p = {"top": Color("#D6D2C2"), "bottom": Color("#E6E3D6"), "border": Color("#7F9DB9"), "border_w": 1.0, "r": [3, 3, 0, 0]}
			elif hovered:
				p = {"top": Color("#FFFFFF"), "bottom": Color("#F4F1E8"), "border": Color("#7F9DB9"), "border_w": 1.0, "r": [3, 3, 0, 0], "glow": Color("#FF9A3C"), "glow_w": 3.0}
			else:
				p = {"top": Color("#F7F5EC"), "bottom": Color("#DCD8C8"), "border": Color("#8A9AAE"), "border_w": 1.0, "r": [3, 3, 0, 0]}
		elif kind == "task":
			if _down or button_pressed:
				p = {"top": Color("#1E4FB5"), "bottom": Color("#2A5FC8"), "border": Color("#12307A"), "border_w": 1.0, "r": 3}
			elif hovered:
				p = {"top": Color("#7AB4F8"), "bottom": Color("#4A88E8"), "border": Color("#1B3F8F"), "border_w": 1.0, "r": 3, "glow": Color("#BFE0FF"), "glow_w": 3.0}
			else:
				p = {"top": Color("#5B9BF0"), "bottom": Color("#3A78E0"), "border": Color("#1B3F8F"), "border_w": 1.0, "r": 3, "gloss": Color(1, 1, 1, 0.16), "gloss_h": 10.0, "gloss_r": 2.0}
		else:
			if disabled:
				p = {"top": Color("#F7F6F1"), "bottom": Color("#E6E4DA"), "border": Color("#A0A0A0"), "border_w": 1.0, "r": 3}
			elif _down:
				p = {"top": Color("#D6D2C2"), "bottom": Color("#E6E3D6"), "border": Base.C_BTN_BORDER, "border_w": 1.0, "r": 3, "border2": Color(0, 0, 0, 0.14), "border2_w": 1.0}
			elif hovered:
				p = {"top": Color("#FFFFFF"), "bottom": Color("#F4F1E8"), "border": Base.C_BTN_BORDER, "border_w": 1.0, "r": 3, "glow": Color("#FF9A3C"), "glow_w": 4.0}
			elif is_default:
				p = {"top": Color("#F8FCFF"), "bottom": Color("#C9E3FB"), "border": Base.C_BTN_BORDER, "border_w": 1.0, "r": 3, "glow": Color("#6FB0F5"), "glow_w": 3.0}
			else:
				p = {"top": Color("#FFFFFF"), "bottom": Color("#ECEBE6"), "border": Base.C_BTN_BORDER, "border_w": 1.0, "r": 3}
		if _focused and not disabled and kind in ["normal", "tab"]:
			p["focus"] = true
			p["focus_inset"] = 3.0
		bg.set_props(Base.box_props(p))

	func _on_enter() -> void:
		hovered = true
		_refresh()

	func _on_exit() -> void:
		hovered = false
		_down = false
		_refresh()

	func _on_down() -> void:
		_down = true
		_refresh()

	func _on_up() -> void:
		_down = false
		_refresh()

	func _on_focus() -> void:
		_focused = true
		_refresh()

	func _on_blur() -> void:
		_focused = false
		_refresh()

	func _on_pressed() -> void:
		Base.play_sfx("button_click", -7.0)

	func _draw() -> void:
		if kind == "tab" and active:
			draw_rect(Rect2(1, size.y - 2, size.x - 2, 3), Base.C_FACE)

	func set_active(on: bool) -> void:
		button_pressed = on
		_refresh()

class XpIconButton extends Button:
	var bg: Control
	var icon_kind := "close"
	var icon_px := 16.0
	var kind := "normal"
	var extra := {}
	var hovered := false
	var _down := false
	var _focused := false

	func _init(p_kind := "close", p_opts := {}) -> void:
		icon_kind = p_kind
		kind = str(p_opts.get("kind", "normal"))
		icon_px = float(p_opts.get("px", 16.0))
		extra = p_opts.get("extra", {})
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sz: float = float(p_opts.get("btn", icon_px + 8.0))
		custom_minimum_size = Vector2(sz, sz)
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		bg = Base.box({})
		bg.show_behind_parent = true
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		mouse_entered.connect(func(): hovered = true; _refresh())
		mouse_exited.connect(func(): hovered = false; _down = false; _refresh())
		button_down.connect(func(): _down = true; _refresh())
		button_up.connect(func(): _down = false; _refresh())
		focus_entered.connect(func(): _focused = true; _refresh())
		focus_exited.connect(func(): _focused = false; _refresh())
		pressed.connect(func(): Base.play_sfx("button_click", -8.0))
		_refresh()

	func _refresh() -> void:
		var p := {}
		if kind == "close":
			if _down:
				p = {"top": Color("#B22B1E"), "mid": Color("#C63A2A"), "bottom": Color("#D85A48"), "mid_pos": 0.5, "border": Color("#6E140C"), "border_w": 1.0, "r": 3}
			elif hovered:
				p = {"top": Color("#FFC0B0"), "mid": Color("#F06A55"), "bottom": Color("#D2402E"), "mid_pos": 0.45, "border": Color("#7A1A10"), "border_w": 1.0, "r": 3, "border2": Color(1, 1, 1, 0.65), "border2_w": 1.0, "glow": Color("#FFE0D0"), "glow_w": 2.5}
			else:
				p = {"top": Color("#F6A08F"), "mid": Color("#D9533F"), "bottom": Color("#B8301F"), "mid_pos": 0.45, "border": Color("#7A1A10"), "border_w": 1.0, "r": 3, "border2": Color(1, 1, 1, 0.6), "border2_w": 1.0, "gloss": Color(1, 1, 1, 0.28), "gloss_h": 9.0, "gloss_r": 2.0}
		elif kind == "title":
			if _down:
				p = {"top": Color("#0A3FA8"), "bottom": Color("#1A55C8"), "border": Color("#FFFFFF"), "border_w": 1.0, "r": 3}
			elif hovered:
				p = {"top": Color("#6FB8FF"), "bottom": Color("#2A7AE8"), "border": Color("#FFFFFF"), "border_w": 1.0, "r": 3, "glow": Color("#FFFFFF"), "glow_w": 2.0}
			else:
				p = {"top": Color("#3F9BFF"), "bottom": Color("#0A55D8"), "border": Color(1, 1, 1, 0.75), "border_w": 1.0, "r": 3, "gloss": Color(1, 1, 1, 0.25), "gloss_h": 9.0, "gloss_r": 2.0}
		elif kind == "dropdown":
			if _down:
				p = {"top": Color("#A9C0DE"), "bottom": Color("#C4D6EC"), "border": Color("#5A7BA8"), "border_w": 1.0, "r": 2}
			elif hovered:
				p = {"top": Color("#F4F9FF"), "bottom": Color("#C9DCF2"), "border": Color("#5A7BA8"), "border_w": 1.0, "r": 2, "glow": Color("#FF9A3C"), "glow_w": 2.5}
			else:
				p = {"top": Color("#E8F0FA"), "bottom": Color("#B4C6DF"), "border": Color("#7F9DB9"), "border_w": 1.0, "r": 2}
		elif kind == "flat":
			if _down:
				p = {"top": Color("#C9DDF5"), "bottom": Color("#B5D0F0"), "border": Color("#7F9DB9"), "border_w": 1.0, "r": 2}
			elif hovered:
				p = {"top": Color("#F6FAFF"), "bottom": Color("#DCEBFA"), "border": Color("#7F9DB9"), "border_w": 1.0, "r": 2}
			else:
				p = {"top": Color(0, 0, 0, 0), "bottom": Color(0, 0, 0, 0), "border_w": 0.0}
		else:
			if disabled:
				p = {"top": Color("#F7F6F1"), "bottom": Color("#E6E4DA"), "border": Color("#A0A0A0"), "border_w": 1.0, "r": 3}
			elif _down:
				p = {"top": Color("#D6D2C2"), "bottom": Color("#E6E3D6"), "border": Base.C_BTN_BORDER, "border_w": 1.0, "r": 3}
			elif hovered:
				p = {"top": Color("#FFFFFF"), "bottom": Color("#F4F1E8"), "border": Base.C_BTN_BORDER, "border_w": 1.0, "r": 3, "glow": Color("#FF9A3C"), "glow_w": 4.0}
			else:
				p = {"top": Color("#FFFFFF"), "bottom": Color("#ECEBE6"), "border": Base.C_BTN_BORDER, "border_w": 1.0, "r": 3}
			if _focused and not disabled:
				p["focus"] = true
				p["focus_inset"] = 2.0
		bg.set_props(Base.box_props(p))
		queue_redraw()

	func _draw() -> void:
		var r := Rect2((size - Vector2(icon_px, icon_px)) * 0.5, Vector2(icon_px, icon_px))
		Base.draw_icon(self, icon_kind, r, extra)

class XpProgress extends Control:
	var blocks := 10
	var filled := 0.0
	var palette := "green"
	var block_w := 14.0
	var block_h := 14.0
	var gap := 2.0

	func _init(p_opts := {}) -> void:
		blocks = int(p_opts.get("blocks", 10))
		palette = str(p_opts.get("palette", "green"))
		block_w = float(p_opts.get("block_w", 14.0))
		block_h = float(p_opts.get("block_h", 14.0))
		gap = float(p_opts.get("gap", 2.0))
		filled = float(p_opts.get("filled", 0.0))
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(blocks * block_w + (blocks - 1) * gap, block_h)

	func set_value(v: float, maxv: float) -> void:
		var r: float = clampf(v / maxf(maxv, 0.001), 0.0, 1.0)
		set_filled(r * blocks)

	func set_filled(n: float) -> void:
		filled = clampf(n, 0.0, float(blocks))
		queue_redraw()

	func _draw() -> void:
		var pal := Base.progress_palette(palette)
		for i in blocks:
			var x: float = i * (block_w + gap)
			var y: float = (size.y - block_h) * 0.5
			draw_rect(Rect2(x, y, block_w, block_h), Color("#D9D6C8"))
			draw_rect(Rect2(x, y, block_w, 1), Color("#B8B4A4"))
			draw_rect(Rect2(x, y, block_w, block_h), Color("#9A9686"), false, 1.0)
			var f: float = clampf(filled - float(i), 0.0, 1.0)
			if f > 0.01:
				var fw: float = maxf(2.0, round(block_w * f))
				draw_rect(Rect2(x, y, fw, block_h), pal[1])
				draw_rect(Rect2(x, y, fw, maxf(2.0, block_h * 0.45)), pal[0])
				draw_rect(Rect2(x, y, fw, 1), pal[2])
				draw_rect(Rect2(x, y, fw, block_h), pal[2], false, 1.0)

class XpTabs extends VBoxContainer:
	signal tab_changed(index: int)
	var names: Array = []
	var buttons: Array = []
	var pages: Array = []
	var current := 0
	var _page_holder: PanelContainer
	var _page_box: Control

	func _init(p_names: Array, p_opts := {}) -> void:
		names = p_names
		add_theme_constant_override("separation", 0)
		var strip := HBoxContainer.new()
		strip.add_theme_constant_override("separation", 2)
		strip.add_child(Base.spacer(4, 0))
		add_child(strip)
		for i in names.size():
			var b := XpButton.new(str(names[i]), {"kind": "tab", "min_size": Vector2(float(p_opts.get("tab_w", 96.0)), 26.0), "font_size": 13})
			b.pressed.connect(select.bind(i))
			strip.add_child(b)
			buttons.append(b)
		_page_holder = PanelContainer.new()
		_page_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_page_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		sb.bg_color = Base.C_FACE
		sb.border_color = Base.C_INPUT_BORDER
		sb.border_width_left = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.border_width_top = 1
		sb.content_margin_left = float(p_opts.get("pad", 14.0))
		sb.content_margin_right = float(p_opts.get("pad", 14.0))
		sb.content_margin_top = float(p_opts.get("pad", 14.0))
		sb.content_margin_bottom = float(p_opts.get("pad", 14.0))
		_page_holder.add_theme_stylebox_override("panel", sb)
		add_child(_page_holder)
		_page_box = Control.new()
		_page_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_page_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_page_holder.add_child(_page_box)

	func add_page(control: Control) -> void:
		control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		control.visible = pages.is_empty()
		_page_box.add_child(control)
		pages.append(control)
		_refresh()

	func select(i: int) -> void:
		if i < 0 or i >= pages.size():
			return
		current = i
		_refresh()
		tab_changed.emit(i)

	func _refresh() -> void:
		for i in pages.size():
			pages[i].visible = i == current
		for i in buttons.size():
			var b: XpButton = buttons[i]
			var active := i == current
			b.active = active
			b.add_theme_font_override("font", Base.bold_font() if active else Base.font())
			b._refresh()
			b.queue_redraw()

class XpBalloon extends Control:
	var label: Label
	var icon_node: XpIcon
	var box: Control
	var tail_dir := "down"
	var tail_pos := 0.5
	var _pad := 10.0
	var _tail := 9.0
	var _timer: Timer
	var _w := 200.0
	var _h := 60.0
	var _has_icon := false

	func _init(p_opts := {}) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		_tail = float(p_opts.get("tail", 9.0))
		_pad = float(p_opts.get("pad", 10.0))
		box = Base.box({"top": Base.C_BALLOON, "bottom": Base.C_BALLOON, "border": Color.BLACK, "border_w": 1.0, "r": 4})
		add_child(box)
		icon_node = XpIcon.new(str(p_opts.get("icon", "")), 16.0)
		icon_node.visible = false
		add_child(icon_node)
		label = Label.new()
		label.add_theme_font_override("font", Base.font())
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", Color.BLACK)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		_timer = Timer.new()
		_timer.one_shot = true
		add_child(_timer)
		_timer.timeout.connect(hide_balloon)

	func set_content(text: String, icon_kind := "", max_w := 300.0) -> void:
		label.text = text
		_has_icon = icon_kind != ""
		icon_node.visible = _has_icon
		if _has_icon:
			icon_node.kind = icon_kind
			icon_node.queue_redraw()
		var icon_w: float = 22.0 if _has_icon else 0.0
		var f: Font = Base.font()
		var ts: Vector2 = f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, max_w - _pad * 2.0 - icon_w, 13)
		_w = clampf(ceil(ts.x) + _pad * 2.0 + icon_w, 70.0, max_w)
		_h = ceil(ts.y) + _pad * 2.0 + _tail
		size = Vector2(_w, _h)
		_layout()

	func _layout() -> void:
		var bw := _w
		var bh := _h - _tail
		var bx := 0.0
		var by := 0.0
		if tail_dir == "down":
			by = 0.0
		elif tail_dir == "up":
			by = _tail
		elif tail_dir == "right":
			bx = 0.0
			bw = _w - _tail
			bh = _h
		elif tail_dir == "left":
			bx = _tail
			bw = _w - _tail
			bh = _h
		box.position = Vector2(bx, by)
		box.size = Vector2(bw, bh)
		var icon_w: float = 22.0 if _has_icon else 0.0
		if _has_icon:
			icon_node.position = Vector2(bx + _pad, by + _pad)
			icon_node.size = Vector2(16, 16)
		label.position = Vector2(bx + _pad + icon_w, by + _pad - 1.0)
		label.size = Vector2(bw - _pad * 2.0 - icon_w, bh - _pad * 2.0 + 2.0)
		queue_redraw()

	func _draw() -> void:
		var col := Base.C_BALLOON
		var pts := PackedVector2Array()
		if tail_dir == "down":
			var tx: float = clampf(_w * tail_pos, 14.0, _w - 14.0)
			pts = PackedVector2Array([Vector2(tx - 7, _h - _tail - 1), Vector2(tx + 7, _h - _tail - 1), Vector2(tx, _h - 1)])
		elif tail_dir == "up":
			var tx2: float = clampf(_w * tail_pos, 14.0, _w - 14.0)
			pts = PackedVector2Array([Vector2(tx2 - 7, _tail + 1), Vector2(tx2 + 7, _tail + 1), Vector2(tx2, 1)])
		elif tail_dir == "right":
			var ty: float = clampf(_h * tail_pos, 14.0, _h - 14.0)
			pts = PackedVector2Array([Vector2(_w - _tail - 1, ty - 7), Vector2(_w - _tail - 1, ty + 7), Vector2(_w - 1, ty)])
		else:
			var ty2: float = clampf(_h * tail_pos, 14.0, _h - 14.0)
			pts = PackedVector2Array([Vector2(_tail + 1, ty2 - 7), Vector2(_tail + 1, ty2 + 7), Vector2(1, ty2)])
		draw_colored_polygon(pts, col)
		draw_polyline(PackedVector2Array([pts[0], pts[2], pts[1]]), Color.BLACK, 1.0, true)

	func popup(text: String, anchor: Rect2, opts := {}) -> void:
		var icon_kind := str(opts.get("icon", ""))
		set_content(text, icon_kind, float(opts.get("max_w", 300.0)))
		var par := get_parent() as Control
		var pw: float = par.size.x if par != null else 1280.0
		var ph: float = par.size.y if par != null else 720.0
		var dir := str(opts.get("dir", "down"))
		tail_dir = dir
		var pos := Vector2.ZERO
		if dir == "down":
			pos.x = anchor.get_center().x - _w * 0.5
			pos.y = anchor.position.y - _h - 2.0
			tail_pos = 0.5
		elif dir == "up":
			pos.x = anchor.get_center().x - _w * 0.5
			pos.y = anchor.end.y + 2.0
			tail_pos = 0.5
		elif dir == "right":
			pos.x = anchor.end.x + 2.0
			pos.y = anchor.get_center().y - _h * 0.5
			tail_pos = 0.5
		else:
			pos.x = anchor.position.x - _w - 2.0
			pos.y = anchor.get_center().y - _h * 0.5
			tail_pos = 0.5
		pos.x = clampf(pos.x, 4.0, pw - _w - 4.0)
		pos.y = clampf(pos.y, 4.0, ph - _h - 4.0)
		position = pos.round()
		_layout()
		visible = true
		if get_parent() != null:
			get_parent().move_child(self, -1)
		var dur := float(opts.get("seconds", 0.0))
		if dur > 0.0:
			_timer.start(dur)
		else:
			_timer.stop()

	func place_at(pos: Vector2, dir: String, tail_p := 0.5) -> void:
		tail_dir = dir
		tail_pos = tail_p
		position = pos.round()
		_layout()
		visible = true
		if get_parent() != null:
			get_parent().move_child(self, -1)

	func hide_balloon() -> void:
		_timer.stop()
		visible = false

class XpSeal extends Control:
	var letter: Label
	var grade := "A"
	var col_main := Color("#2E8B3E")
	var col_dark := Color("#1B5E20")
	var col_light := Color("#F2FFE8")

	func _init(p_grade := "A", px := 170.0) -> void:
		custom_minimum_size = Vector2(px, px)
		size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		letter = Label.new()
		letter.text = p_grade
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter.add_theme_font_override("font", Base.bold_font())
		letter.add_theme_font_size_override("font_size", int(px * 0.60))
		letter.add_theme_color_override("font_color", Color.WHITE)
		letter.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
		letter.add_theme_constant_override("shadow_offset_x", 2)
		letter.add_theme_constant_override("shadow_offset_y", 2)
		letter.position = Vector2(0, -int(px * 0.03))
		letter.size = Vector2(px, px)
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(letter)
		set_grade(p_grade)

	func set_grade(g: String) -> void:
		grade = g
		letter.text = g
		match g:
			"S":
				col_main = Color("#D4A017")
				col_dark = Color("#8A5A0A")
				col_light = Color("#FFF7D0")
			"A":
				col_main = Color("#2E8B3E")
				col_dark = Color("#1B5E20")
				col_light = Color("#F2FFE8")
			"B":
				col_main = Color("#2A6FD8")
				col_dark = Color("#143A86")
				col_light = Color("#EAF4FF")
			"C":
				col_main = Color("#D97A1E")
				col_dark = Color("#8A4A08")
				col_light = Color("#FFF3E0")
			_:
				col_main = Color("#C62828")
				col_dark = Color("#7A1414")
				col_light = Color("#FFEBEE")
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		for i in 28:
			var a := TAU * float(i) / 28.0
			draw_circle(c + Vector2(cos(a), sin(a)) * (r - 5.0), 6.0, col_dark)
		draw_circle(c, r - 3.0, col_main)
		draw_arc(c, r - 6.0, 0, TAU, 56, col_dark, 2.0, true)
		draw_arc(c, r - 13.0, 0, TAU, 56, col_light, 1.5, true)
		draw_arc(c, r - 16.0, 0, TAU, 56, col_dark, 1.0, true)
		draw_arc(c, r - 21.0, PI * 1.08, PI * 1.92, 28, Color(1, 1, 1, 0.22), 3.0, true)

class XpStatusLight extends Control:
	var color := Color("#3CD23C")

	func _init(p_color := Color("#3CD23C"), px := 14.0) -> void:
		color = p_color
		custom_minimum_size = Vector2(px, px)
		size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_color(c: Color) -> void:
		color = c
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color(0, 0, 0, 0.45))
		draw_circle(c, r - 1.5, color.darkened(0.25))
		draw_circle(c, r - 3.0, color)
		draw_circle(c + Vector2(-r * 0.25, -r * 0.25), r * 0.28, Color(1, 1, 1, 0.65))

class XpLevelMeter extends Control:
	var level := 0.0
	var bars := 14

	func _init(px := 18.0) -> void:
		custom_minimum_size = Vector2(bars * 5.0, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_level(v: float) -> void:
		level = clampf(v, 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		for i in bars:
			var h: float = 4.0 + (size.y - 4.0) * float(i + 1) / float(bars)
			var x: float = i * 5.0
			var y: float = size.y - h
			var on: bool = float(i) / float(bars) < level
			var col := Color("#3CD23C") if i < bars * 0.6 else (Color("#FFD23E") if i < bars * 0.85 else Color("#FF5A4A"))
			if not on:
				col = Color("#B8B4A4")
			draw_rect(Rect2(x, y, 4.0, h), col)
			if on:
				draw_rect(Rect2(x, y, 4.0, 1.0), Color(1, 1, 1, 0.45))

class XpWindow extends Control:
	signal closed
	var title_label: Label
	var title_icon: XpIcon
	var title_bar: Control
	var close_btn: XpIconButton
	var frame: Control
	var body: MarginContainer
	var content: VBoxContainer
	var closable := true
	var draggable := true
	var silver := false
	var grey := false
	var body_pad := 12
	var _dragging := false
	var _drag_off := Vector2.ZERO
	var _title_text := ""
	var _icon_kind := ""
	var _min_w := 0.0
	var _min_h := 0.0

	func _init(p_title := "", p_opts := {}) -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_title_text = p_title
		closable = bool(p_opts.get("closable", true))
		draggable = bool(p_opts.get("draggable", true))
		silver = bool(p_opts.get("silver", false))
		grey = bool(p_opts.get("grey", false))
		body_pad = int(p_opts.get("pad", 12))
		_icon_kind = str(p_opts.get("icon", ""))
		var sz: Vector2 = p_opts.get("size", Vector2(480, 320))
		_min_w = float(p_opts.get("min_w", 0.0))
		_min_h = float(p_opts.get("min_h", 0.0))
		size = sz
		custom_minimum_size = sz
		mouse_filter = Control.MOUSE_FILTER_STOP
		frame = Base.box(_frame_props())
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(frame)
		title_bar = Base.box(_title_props())
		title_bar.mouse_filter = Control.MOUSE_FILTER_STOP
		title_bar.mouse_default_cursor_shape = Control.CURSOR_MOVE if draggable else Control.CURSOR_ARROW
		title_bar.gui_input.connect(_on_title_input)
		add_child(title_bar)
		title_icon = XpIcon.new(_icon_kind, 16.0)
		title_icon.visible = _icon_kind != ""
		title_bar.add_child(title_icon)
		title_label = Label.new()
		title_label.text = _title_text
		title_label.add_theme_font_override("font", Base.bold_font())
		title_label.add_theme_font_size_override("font_size", 13)
		title_label.add_theme_color_override("font_color", Color("#0A2A5A") if (silver or grey) else Color.WHITE)
		title_label.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.5) if silver else Color(0, 0, 0, 0.5))
		title_label.add_theme_constant_override("shadow_offset_x", 1)
		title_label.add_theme_constant_override("shadow_offset_y", 1)
		title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title_label.clip_text = true
		title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_bar.add_child(title_label)
		close_btn = XpIconButton.new("close", {"px": 21.0, "kind": "close", "btn": 21.0})
		close_btn.visible = closable
		close_btn.pressed.connect(close)
		title_bar.add_child(close_btn)
		body = MarginContainer.new()
		body.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(body)
		content = VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 8)
		body.add_child(content)
		resized.connect(_layout)
		_layout()

	func _ready() -> void:
		_layout()

	func _frame_props() -> Dictionary:
		if grey:
			return {"top": Color("#D4D0C8"), "bottom": Color("#D4D0C8"), "r": [8, 8, 0, 0], "border": Color("#7A7A7A"), "border_w": 3.0, "border2": Color(1, 1, 1, 0.45), "border2_w": 1.0}
		return {"top": Base.C_FACE, "bottom": Base.C_FACE, "r": [8, 8, 0, 0], "border": Color("#0053EE"), "border_w": 3.0, "border2": Color(1, 1, 1, 0.5), "border2_w": 1.0}

	func _title_props() -> Dictionary:
		if grey:
			return {"top": Color("#C8C8C8"), "mid": Color("#9A9A9A"), "bottom": Color("#787878"), "mid_pos": 0.45, "r": [6, 6, 0, 0], "gloss": Color(1, 1, 1, 0.22), "gloss_h": 12.0, "gloss_r": 5.0}
		if silver:
			return {"top": Color("#F6FAFF"), "mid": Color("#C6D8EE"), "bottom": Color("#8FA9CF"), "mid_pos": 0.5, "r": [6, 6, 0, 0], "gloss": Color(1, 1, 1, 0.45), "gloss_h": 12.0, "gloss_r": 5.0}
		return {"top": Base.C_TITLE_TOP, "mid": Base.C_TITLE_MID, "bottom": Base.C_TITLE_BOT, "mid_pos": 0.45, "r": [6, 6, 0, 0], "gloss": Color(1, 1, 1, 0.16), "gloss_h": 12.0, "gloss_r": 5.0}

	func _layout() -> void:
		if frame == null:
			return
		var w := size.x
		var h := size.y
		title_bar.position = Vector2(3, 3)
		title_bar.size = Vector2(w - 6, 27)
		var tx := 8.0
		if title_icon.visible:
			title_icon.position = Vector2(7, 5)
			title_icon.size = Vector2(16, 16)
			tx = 27.0
		var right_pad := 30.0 if closable else 8.0
		title_label.position = Vector2(tx, 0)
		title_label.size = Vector2(maxf(10.0, title_bar.size.x - tx - right_pad), 27)
		close_btn.position = Vector2(title_bar.size.x - 4 - 21, 3)
		close_btn.size = Vector2(21, 21)
		body.position = Vector2(3, 30)
		body.size = Vector2(w - 6, h - 33)
		body.add_theme_constant_override("margin_left", body_pad)
		body.add_theme_constant_override("margin_right", body_pad)
		body.add_theme_constant_override("margin_top", body_pad)
		body.add_theme_constant_override("margin_bottom", body_pad)

	func _on_title_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					bring_to_front()
					if draggable:
						_dragging = true
						_drag_off = get_global_mouse_position() - global_position
						set_process_input(true)
				else:
					_stop_drag()
				title_bar.accept_event()

	func _input(event: InputEvent) -> void:
		if not _dragging:
			return
		if event is InputEventMouseMotion:
			var target := get_global_mouse_position() - _drag_off
			var par := get_parent()
			if par is Control:
				var pr: Rect2 = (par as Control).get_global_rect()
				target.x = clampf(target.x, pr.position.x - size.x + 80.0, pr.end.x - 80.0)
				target.y = clampf(target.y, pr.position.y, pr.end.y - 30.0)
			global_position = target
		elif event is InputEventMouseButton and not (event as InputEventMouseButton).pressed:
			_stop_drag()

	func _stop_drag() -> void:
		_dragging = false
		set_process_input(false)

	func bring_to_front() -> void:
		if get_parent() != null:
			get_parent().move_child(self, -1)

	func open() -> void:
		visible = true
		bring_to_front()

	func close() -> void:
		visible = false
		closed.emit()

	func set_title(t: String) -> void:
		_title_text = t
		title_label.text = t

	func set_icon(kind: String) -> void:
		_icon_kind = kind
		title_icon.kind = kind
		title_icon.visible = kind != ""
		title_icon.queue_redraw()
		_layout()

	func fit_content() -> void:
		var ms := content.get_combined_minimum_size()
		size = Vector2(maxf(_min_w, ms.x + body_pad * 2.0 + 6.0), maxf(_min_h, ms.y + body_pad * 2.0 + 33.0))
		_layout()

	func center_in_parent() -> void:
		var par := get_parent() as Control
		if par != null:
			position = ((par.size - size) * 0.5).round()

class XpMsgBox extends Control:
	signal answered(id: String)
	var win: XpWindow
	var text_label: Label
	var icon_node: XpIcon
	var buttons := {}
	var default_id := ""
	var cancel_id := ""
	var _opts := {}

	func _init(p_title := "", p_text := "", p_opts := {}) -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_opts = p_opts
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		visible = false
		_build(p_title, p_text)

	func _build(p_title: String, p_text: String) -> void:
		var grey: bool = bool(_opts.get("grey", false))
		var dim := ColorRect.new()
		dim.color = Color(0.35, 0.35, 0.35, 0.55) if grey else Color(0, 0, 0, 0.28)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(dim)
		var width: float = float(_opts.get("width", 430.0))
		var icon_kind: String = str(_opts.get("icon", "info"))
		var icon_px: float = 48.0 if icon_kind != "none" else 0.0
		var pad := 14.0
		var text_w: float = width - 6.0 - pad * 2.0 - (icon_px + 14.0 if icon_px > 0.0 else 0.0)
		var f: Font = Base.font()
		var tsize: Vector2 = f.get_multiline_string_size(p_text, HORIZONTAL_ALIGNMENT_LEFT, text_w, 14)
		var text_h: float = maxf(20.0, tsize.y)
		var row_h: float = maxf(icon_px, text_h)
		var btn_h := 25.0
		var h: float = 33.0 + pad * 2.0 + row_h + 14.0 + btn_h
		win = XpWindow.new(p_title, {"size": Vector2(width, h), "closable": bool(_opts.get("closable", false)), "grey": grey, "pad": int(pad), "icon": str(_opts.get("title_icon", ""))})
		add_child(win)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.custom_minimum_size = Vector2(0, row_h)
		win.content.add_child(row)
		if icon_px > 0.0:
			icon_node = XpIcon.new(icon_kind, icon_px)
			icon_node.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			if grey:
				icon_node.modulate = Color(0.72, 0.72, 0.72)
			row.add_child(icon_node)
		text_label = Label.new()
		text_label.text = p_text
		text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text_label.custom_minimum_size = Vector2(text_w, 0)
		text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_label.add_theme_font_override("font", f)
		text_label.add_theme_font_size_override("font_size", 14)
		text_label.add_theme_color_override("font_color", Color("#1A1A1A"))
		row.add_child(text_label)
		var btn_row := HBoxContainer.new()
		btn_row.alignment = BoxContainer.ALIGNMENT_END
		btn_row.add_theme_constant_override("separation", 8)
		win.content.add_child(btn_row)
		var defs: Array = _opts.get("buttons", [["ok", Base.T("ok"), true]])
		for b in defs:
			var id := str(b[0])
			var label_text := str(b[1])
			var is_def := bool(b[2]) if b.size() > 2 else false
			var disabled := bool(b[3]) if b.size() > 3 else false
			var btn := XpButton.new(label_text, {"default": is_def, "min_size": Vector2(84, 25)})
			btn.disabled = disabled
			btn.pressed.connect(_answer.bind(id))
			btn_row.add_child(btn)
			buttons[id] = btn
			if is_def and not disabled:
				default_id = id
			if id == "cancel" or id == "close":
				cancel_id = id
		if cancel_id == "" and not buttons.is_empty():
			cancel_id = str(defs[defs.size() - 1][0])
		resized.connect(_center)
		_center()

	func _center() -> void:
		if win != null:
			win.position = ((size - win.size) * 0.5).round()

	func open() -> void:
		visible = true
		if get_parent() != null:
			get_parent().move_child(self, -1)
		_center()
		if default_id != "" and buttons.has(default_id):
			(buttons[default_id] as Button).grab_focus.call_deferred()

	func close() -> void:
		visible = false

	func _answer(id: String) -> void:
		close()
		answered.emit(id)

	func _input(event: InputEvent) -> void:
		if not visible:
			return
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			if cancel_id != "":
				_answer(cancel_id)
			else:
				close()

class XpMenuItem extends Button:
	var bg: Control
	var icon_node: XpIcon
	var title_label: Label
	var sub_label: Label
	var style := "light"
	var hovered := false
	var _focused := false
	var _down := false

	func _init(p_text := "", p_icon := "", p_opts := {}) -> void:
		text = ""
		style = str(p_opts.get("style", "light"))
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(float(p_opts.get("w", 200.0)), float(p_opts.get("h", 40.0)))
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		bg = Base.box({})
		bg.show_behind_parent = true
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		icon_node = XpIcon.new(p_icon, 24.0)
		icon_node.visible = p_icon != ""
		icon_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon_node)
		title_label = Base.label(p_text, 13, Color("#1A1A1A"), bool(p_opts.get("bold", false)))
		title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_label.clip_text = true
		add_child(title_label)
		var sub := str(p_opts.get("sub", ""))
		sub_label = Base.label(sub, 11, Color("#6A6A6A"))
		sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_label.clip_text = true
		sub_label.visible = sub != ""
		add_child(sub_label)
		resized.connect(_layout)
		mouse_entered.connect(func(): hovered = true; _refresh())
		mouse_exited.connect(func(): hovered = false; _down = false; _refresh())
		button_down.connect(func(): _down = true; _refresh())
		button_up.connect(func(): _down = false; _refresh())
		focus_entered.connect(func(): _focused = true; _refresh())
		focus_exited.connect(func(): _focused = false; _refresh())
		pressed.connect(func(): Base.play_sfx("button_click", -8.0))
		_refresh()

	func _ready() -> void:
		_layout()

	func _layout() -> void:
		var h := size.y
		icon_node.position = Vector2(10, roundf((h - 24.0) * 0.5))
		icon_node.size = Vector2(24, 24)
		var tx := 42.0 if icon_node.visible else 12.0
		var tw := maxf(10.0, size.x - tx - 8.0)
		if sub_label.visible:
			title_label.position = Vector2(tx, 4)
			title_label.size = Vector2(tw, 18)
			title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sub_label.position = Vector2(tx, 21)
			sub_label.size = Vector2(tw, 15)
		else:
			title_label.position = Vector2(tx, 0)
			title_label.size = Vector2(tw, h)
			title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	func _refresh() -> void:
		var p := {}
		var hot := hovered or _focused
		if style == "footer":
			if _down:
				p = {"top": Color("#1E4FB5"), "bottom": Color("#2A5FC8"), "border": Color("#12307A"), "border_w": 1.0, "r": 2}
			elif hot:
				p = {"top": Color("#6FA8F5"), "bottom": Color("#3A78E0"), "border": Color("#FFFFFF"), "border_w": 1.0, "r": 2}
			else:
				p = {"top": Color(0, 0, 0, 0), "bottom": Color(0, 0, 0, 0), "border_w": 0.0}
			title_label.add_theme_color_override("font_color", Color.WHITE)
			title_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
			title_label.add_theme_constant_override("shadow_offset_x", 1)
			title_label.add_theme_constant_override("shadow_offset_y", 1)
		else:
			if _down:
				p = {"top": Color("#2A5FC8"), "bottom": Color("#1E4FB5"), "border": Color("#12307A"), "border_w": 1.0, "r": 2}
			elif hot:
				p = {"top": Color("#4A88E8"), "bottom": Color("#316AC5"), "border": Color("#1B3F8F"), "border_w": 1.0, "r": 2}
			else:
				p = {"top": Color(0, 0, 0, 0), "bottom": Color(0, 0, 0, 0), "border_w": 0.0}
			title_label.add_theme_color_override("font_color", Color.WHITE if hot else Color("#1A1A1A"))
			sub_label.add_theme_color_override("font_color", Color("#DCE8FF") if hot else Color("#6A6A6A"))
		bg.set_props(Base.box_props(p))

class XpPowerButton extends Button:
	var hovered := false
	var _down := false

	func _init(px := 34.0) -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(px, px)
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(func(): hovered = true; queue_redraw())
		mouse_exited.connect(func(): hovered = false; _down = false; queue_redraw())
		button_down.connect(func(): _down = true; queue_redraw())
		button_up.connect(func(): _down = false; queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		pressed.connect(func(): Base.play_sfx("button_click", -7.0))

	func _draw() -> void:
		var c := size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 1.0
		draw_circle(c + Vector2(0, 1.5), r, Color(0, 0, 0, 0.3))
		var top := Color("#FF9A8A")
		var mid := Color("#D9533F")
		var bot := Color("#A82A1E")
		var edge := Color("#6E140C")
		if _down:
			top = Color("#D9533F")
			mid = Color("#B8301F")
			bot = Color("#8E1B12")
		elif hovered or has_focus():
			top = Color("#FFC0B0")
			mid = Color("#F06A55")
			bot = Color("#C63A2A")
		draw_circle(c, r, edge)
		draw_circle(c, r - 2.0, bot)
		draw_circle(c, r - 4.0, mid)
		draw_circle(c + Vector2(0, -r * 0.2), r * 0.68, top.lerp(mid, 0.3))
		draw_circle(c + Vector2(0, -r * 0.38), r * 0.42, top)
		Base.draw_icon(self, "power", Rect2(c - Vector2(18, 18), Vector2(36, 36)), {"color": Color.WHITE})

class XpStartButton extends Button:
	var bg: Control
	var icon_node: XpIcon
	var hovered := false
	var _down := false

	func _init(p_text := "Start") -> void:
		text = p_text
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(98, 30)
		add_theme_font_override("font", Base.bold_italic_font())
		add_theme_font_size_override("font_size", 15)
		for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			add_theme_color_override(cn, Color.WHITE)
		add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
		add_theme_constant_override("shadow_offset_x", 1)
		add_theme_constant_override("shadow_offset_y", 1)
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 34.0
		empty.content_margin_right = 8.0
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, empty)
		bg = Base.box({})
		bg.show_behind_parent = true
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		icon_node = XpIcon.new("pot", 20.0)
		add_child(icon_node)
		resized.connect(_layout)
		mouse_entered.connect(func(): hovered = true; _refresh())
		mouse_exited.connect(func(): hovered = false; _down = false; _refresh())
		button_down.connect(func(): _down = true; _refresh())
		button_up.connect(func(): _down = false; _refresh())
		focus_entered.connect(_refresh)
		focus_exited.connect(_refresh)
		pressed.connect(func(): Base.play_sfx("button_click", -6.0))
		_refresh()
		_layout()

	func _layout() -> void:
		icon_node.position = Vector2(9, (size.y - 20.0) * 0.5)
		icon_node.size = Vector2(20, 20)

	func _refresh() -> void:
		var p := {}
		if _down:
			p = {"top": Color("#2E7D32"), "mid": Color("#2A7A2E"), "bottom": Color("#256B28"), "mid_pos": 0.45, "r": [0, 9, 9, 0], "border": Color("#164A1A"), "border_w": 1.0}
		elif hovered:
			p = {"top": Color("#7ADB7A"), "mid": Color("#48AE48"), "bottom": Color("#358A38"), "mid_pos": 0.45, "r": [0, 9, 9, 0], "border": Color("#1B5E20"), "border_w": 1.0, "glow": Color("#D8FFD0"), "glow_w": 3.0, "gloss": Color(1, 1, 1, 0.38), "gloss_h": 13.0, "gloss_r": 8.0}
		else:
			p = {"top": Color("#5CC85C"), "mid": Color("#3C9A3C"), "bottom": Color("#2E7D32"), "mid_pos": 0.45, "r": [0, 9, 9, 0], "border": Color("#1B5E20"), "border_w": 1.0, "gloss": Color(1, 1, 1, 0.34), "gloss_h": 13.0, "gloss_r": 8.0}
		if has_focus():
			p["focus"] = true
			p["focus_inset"] = 3.0
			p["focus_col"] = Color(1, 1, 1, 0.85)
		bg.set_props(Base.box_props(p))

class XpTaskbar extends Control:
	signal start_pressed
	signal volume_pressed
	signal status_pressed
	signal hint_pressed
	signal task_pressed(id: String)
	var bg: Control
	var start_btn: XpStartButton
	var task_box: HBoxContainer
	var tray: Control
	var tray_bg: Control
	var status_dot: XpStatusLight
	var status_label: Label
	var hint_btn: XpIconButton
	var volume_btn: XpIconButton
	var clock_label: Label
	var tasks := {}
	var _clock_sec := -1
	var _status_text := ""
	var tray_w := 316.0

	func _init(_p_opts := {}) -> void:
		custom_minimum_size = Vector2(0, 30)
		mouse_filter = Control.MOUSE_FILTER_STOP
		process_mode = Node.PROCESS_MODE_ALWAYS
		bg = Base.box({"top": Color("#3F86F0"), "mid": Base.C_TASKBAR, "bottom": Color("#1E4FBF"), "mid_pos": 0.25, "top_line": 1.0, "top_line_col": Color(1, 1, 1, 0.55)})
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		start_btn = XpStartButton.new(Base.T("start"))
		start_btn.pressed.connect(func(): start_pressed.emit())
		add_child(start_btn)
		task_box = HBoxContainer.new()
		task_box.add_theme_constant_override("separation", 4)
		add_child(task_box)
		tray = Control.new()
		tray.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(tray)
		tray_bg = Base.box({"top": Color("#2E9BF5"), "mid": Color("#1B7BE8"), "bottom": Color("#1367D8"), "mid_pos": 0.3, "border": Color("#0F4FB8"), "border_w": 1.0, "top_line": 1.0, "top_line_col": Color(1, 1, 1, 0.45)})
		tray_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tray.add_child(tray_bg)
		status_dot = XpStatusLight.new(Color("#E8C84A"), 14.0)
		tray.add_child(status_dot)
		status_label = Base.label("", 12, Color.WHITE)
		status_label.clip_text = true
		status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		status_label.mouse_filter = Control.MOUSE_FILTER_STOP
		status_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		status_label.gui_input.connect(_on_status_input)
		tray.add_child(status_label)
		hint_btn = XpIconButton.new("bulb", {"kind": "flat", "px": 16.0, "btn": 24.0})
		hint_btn.visible = false
		hint_btn.pressed.connect(func(): hint_pressed.emit())
		tray.add_child(hint_btn)
		volume_btn = XpIconButton.new("volume", {"kind": "flat", "px": 16.0, "btn": 24.0})
		volume_btn.pressed.connect(func(): volume_pressed.emit())
		tray.add_child(volume_btn)
		clock_label = Base.label("", 13, Color.WHITE)
		clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		clock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tray.add_child(clock_label)
		resized.connect(_layout)
		_layout()
		_update_clock()

	func _ready() -> void:
		_layout()
		_update_clock()

	func _on_status_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			status_pressed.emit()

	func _layout() -> void:
		start_btn.position = Vector2(0, 0)
		start_btn.size = Vector2(98, 30)
		var tw := size.x
		tray.position = Vector2(tw - tray_w, 0)
		tray.size = Vector2(tray_w, 30)
		status_dot.position = Vector2(8, 8)
		status_dot.size = Vector2(14, 14)
		status_label.position = Vector2(26, 0)
		status_label.size = Vector2(tray_w - 26 - 118 - 2, 30)
		hint_btn.position = Vector2(tray_w - 118, 3)
		hint_btn.size = Vector2(24, 24)
		volume_btn.position = Vector2(tray_w - 90, 3)
		volume_btn.size = Vector2(24, 24)
		clock_label.position = Vector2(tray_w - 62, 0)
		clock_label.size = Vector2(58, 30)
		task_box.position = Vector2(104, 3)
		task_box.size = Vector2(maxf(0.0, tw - 104 - tray_w - 8), 24)

	func add_task(id: String, title: String, icon_kind := "", active := false) -> XpButton:
		if tasks.has(id):
			var old: XpButton = tasks[id]
			old.text = title
			old.set_active(active)
			return old
		var b := XpButton.new(title, {"kind": "task", "min_size": Vector2(150, 24)})
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 26.0 if icon_kind != "" else 8.0
		empty.content_margin_right = 8.0
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(st, empty)
		if icon_kind != "":
			var ic := XpIcon.new(icon_kind, 16.0)
			ic.position = Vector2(6, 4)
			ic.size = Vector2(16, 16)
			b.add_child(ic)
		b.pressed.connect(func(): task_pressed.emit(id))
		b.set_active(active)
		task_box.add_child(b)
		tasks[id] = b
		return b

	func set_task_active(id: String, active: bool) -> void:
		if tasks.has(id):
			(tasks[id] as XpButton).set_active(active)

	func remove_task(id: String) -> void:
		if tasks.has(id):
			var b: XpButton = tasks[id]
			task_box.remove_child(b)
			b.queue_free()
			tasks.erase(id)

	func set_status(color: Color, text: String) -> void:
		status_dot.set_color(color)
		_status_text = text
		status_label.text = text

	func enable_hint(on: bool) -> void:
		hint_btn.visible = on

	func _process(_delta: float) -> void:
		_update_clock()

	func _update_clock() -> void:
		var t := Time.get_time_dict_from_system()
		var sec: int = int(t.second) + int(t.minute) * 60
		if sec == _clock_sec:
			return
		_clock_sec = sec
		var h: int = int(t.hour)
		var ampm := "AM" if h < 12 else "PM"
		var h12: int = h % 12
		if h12 == 0:
			h12 = 12
		clock_label.text = "%d:%02d %s" % [h12, int(t.minute), ampm]

class XpStartMenu extends Control:
	signal item_selected(id: String)
	var bg: Control
	var items := {}
	var first_item: Button = null
	var _continue_text := ""

	func _init() -> void:
		custom_minimum_size = Vector2(430, 290)
		size = Vector2(430, 290)
		mouse_filter = Control.MOUSE_FILTER_STOP
		process_mode = Node.PROCESS_MODE_ALWAYS
		var g = null
		var loop := Engine.get_main_loop()
		if loop is SceneTree:
			g = (loop as SceneTree).root.get_node_or_null("Game")
		if g != null and not g.best.is_empty():
			_continue_text = Base.Tf("continue_level", [int(g.current_level)])
		else:
			_continue_text = Base.T("start_first")
		bg = Base.box({"top": Color("#F4F8FE"), "bottom": Color("#E4EEFA"), "border": Color("#0A3D91"), "border_w": 2.0, "r": [8, 8, 0, 0], "border2": Color(1, 1, 1, 0.7), "border2_w": 1.0})
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		# Full-width blue header with picture and name.
		var header := Base.box({"top": Color("#6FA8F5"), "mid": Color("#3A6AD8"), "bottom": Color("#1E4FB8"), "mid_pos": 0.35, "r": [7, 7, 0, 0], "gloss": Color(1, 1, 1, 0.22), "gloss_h": 22.0, "gloss_r": 6.0})
		add_child(header)
		header.position = Vector2(2, 2)
		header.size = Vector2(426, 62)
		var frame := Base.box({"top": Color.WHITE, "bottom": Color("#E8EEF8"), "border": Color("#0A3D91"), "border_w": 1.0, "r": 3})
		add_child(frame)
		frame.position = Vector2(12, 9)
		frame.size = Vector2(46, 46)
		var user_icon := XpIcon.new("user", 40.0)
		add_child(user_icon)
		user_icon.position = Vector2(15, 12)
		user_icon.size = Vector2(40, 40)
		var uname := Base.label(Base.T("user_name"), 14, Color.WHITE, true)
		uname.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
		uname.add_theme_constant_override("shadow_offset_x", 1)
		uname.add_theme_constant_override("shadow_offset_y", 1)
		uname.position = Vector2(68, 12)
		uname.size = Vector2(340, 20)
		add_child(uname)
		var usub := Base.label("VeerOS · Veerapuram", 11, Color("#DCE8FF"))
		usub.position = Vector2(68, 33)
		usub.size = Vector2(340, 16)
		add_child(usub)
		# Left column: white. Right column: pale blue.
		var left := Base.box({"top": Color("#FFFFFF"), "bottom": Color("#F4F7FC"), "border": Color("#B8C8E0"), "border_w": 1.0, "r": 0})
		add_child(left)
		left.position = Vector2(2, 64)
		left.size = Vector2(214, 174)
		var right := Base.box({"top": Color("#E4F0FD"), "bottom": Color("#C6DCF7"), "border": Color("#B8C8E0"), "border_w": 1.0, "r": 0})
		add_child(right)
		right.position = Vector2(216, 64)
		right.size = Vector2(212, 174)
		# Footer: blue with a red power button and Turn Off Computer.
		var footer := Base.box({"top": Color("#4A80E8"), "mid": Color("#2A5FD0"), "bottom": Color("#1A46B0"), "mid_pos": 0.4, "r": [0, 0, 0, 0], "top_line": 1.0, "top_line_col": Color(1, 1, 1, 0.35)})
		add_child(footer)
		footer.position = Vector2(2, 238)
		footer.size = Vector2(426, 50)
		var left_items := [
			["play", Base.T("my_kingdom"), "kingdom", {"bold": true, "sub": _continue_text}],
			["notes", Base.T("clue_notes"), "notes", {}],
			["voice", Base.T("voice_settings"), "voice", {}],
			["language", Base.T("language"), "language", {}],
		]
		var y := 70.0
		for it in left_items:
			var opts: Dictionary = {"style": "light", "w": 204.0, "h": 40.0}
			for k in it[3]:
				opts[k] = it[3][k]
			var mi := XpMenuItem.new(str(it[1]), str(it[2]), opts)
			mi.position = Vector2(7, y)
			mi.size = Vector2(204, 40)
			mi.pressed.connect(_on_item.bind(str(it[0])))
			add_child(mi)
			items[str(it[0])] = mi
			if first_item == null:
				first_item = mi
			y += 40.0
		var right_items := [
			["settings", Base.T("control_panel"), "settings"],
			["help", Base.T("help"), "help"],
			["about", Base.T("about_item"), "info"],
		]
		var ry := 70.0
		for it in right_items:
			var mi2 := XpMenuItem.new(str(it[1]), str(it[2]), {"style": "light", "w": 202.0, "h": 40.0})
			mi2.position = Vector2(221, ry)
			mi2.size = Vector2(202, 40)
			mi2.pressed.connect(_on_item.bind(str(it[0])))
			add_child(mi2)
			items[str(it[0])] = mi2
			ry += 40.0
		var pbtn := XpPowerButton.new(34.0)
		add_child(pbtn)
		pbtn.position = Vector2(12, 246)
		pbtn.size = Vector2(34, 34)
		pbtn.pressed.connect(_on_item.bind("turnoff"))
		var off := XpMenuItem.new(Base.T("turn_off_item"), "", {"style": "footer", "w": 360.0, "h": 38.0, "bold": true})
		off.position = Vector2(52, 244)
		off.size = Vector2(366, 38)
		off.pressed.connect(_on_item.bind("turnoff"))
		add_child(off)
		items["turnoff"] = off

	func _on_item(id: String) -> void:
		Base.play_sfx("button_click", -7.0)
		item_selected.emit(id)

	func open_at(pos: Vector2, parent_size: Vector2) -> void:
		var p := Vector2(clampf(pos.x, 0.0, parent_size.x - size.x), clampf(pos.y, 0.0, parent_size.y - size.y))
		position = p.round()
		visible = true
		if get_parent() != null:
			get_parent().move_child(self, -1)
		if first_item != null:
			first_item.grab_focus.call_deferred()

	func close() -> void:
		visible = false

class XpDesktopIcon extends Control:
	signal activated(id: String)
	signal chosen(id: String)
	var icon_kind := "kingdom"
	var id := ""
	var icon_node: XpIcon
	var label: Label
	var selected := false
	var hovered := false

	func _init(p_kind := "kingdom", p_text := "", p_opts := {}) -> void:
		icon_kind = p_kind
		id = str(p_opts.get("id", p_kind))
		custom_minimum_size = Vector2(112, 80)
		size = Vector2(112, 80)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		icon_node = XpIcon.new(icon_kind, 48.0)
		icon_node.position = Vector2(32, 2)
		icon_node.size = Vector2(48, 48)
		add_child(icon_node)
		label = Label.new()
		label.text = p_text
		label.add_theme_font_override("font", Base.font())
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
		label.add_theme_constant_override("outline_size", 3)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = false
		label.position = Vector2(0, 52)
		label.size = Vector2(112, 20)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		mouse_entered.connect(func(): hovered = true; queue_redraw())
		mouse_exited.connect(func(): hovered = false; queue_redraw())
		focus_entered.connect(func(): queue_redraw())
		focus_exited.connect(func(): queue_redraw())

	func _draw() -> void:
		if selected:
			draw_rect(Rect2(0, 0, size.x, size.y), Color(0.192, 0.416, 0.773, 0.55))
			draw_rect(Rect2(0.5, 0.5, size.x - 1, size.y - 1), Color(1, 1, 1, 0.85), false, 1.0)
		elif hovered:
			draw_rect(Rect2(0, 0, size.x, size.y), Color(1, 1, 1, 0.16))
		if has_focus():
			draw_rect(Rect2(2.5, 2.5, size.x - 5, size.y - 5), Color(1, 1, 1, 0.9), false, 1.0)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				# A slow second click on the same icon opens it too.
				var again := selected
				grab_focus()
				chosen.emit(id)
				if mb.double_click or again:
					activated.emit(id)
				accept_event()
		elif event is InputEventKey and event.pressed:
			var k := event as InputEventKey
			if k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
				activated.emit(id)
				accept_event()

	func set_selected(on: bool) -> void:
		selected = on
		queue_redraw()

class XpMenuBar extends HBoxContainer:
	signal item_clicked(id: String)
	var buttons := {}

	func _init(items: Array) -> void:
		add_theme_constant_override("separation", 2)
		var f: Font = Base.font()
		for it in items:
			var id := str(it[0])
			var txt := str(it[1])
			var w: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 18.0
			var b := XpButton.new(txt, {"kind": "flat", "min_size": Vector2(w, 22), "font_size": 13})
			b.pressed.connect(func(): item_clicked.emit(id))
			add_child(b)
			buttons[id] = b

