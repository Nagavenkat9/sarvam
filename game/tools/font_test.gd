extends Control
# Visual check for Noto Sans, Noto Sans Telugu and Noto Sans Devanagari (joined letters).
# Run: godot --path game res://tools/font_test.tscn

const UiStyle = preload("res://scripts/ui_style.gd")

func _ready() -> void:
	theme = UiStyle.make_theme()
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.08, 0.1)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 40
	v.offset_top = 30
	v.offset_right = -40
	v.offset_bottom = -30
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var title := UiStyle.label("Font check: Noto Sans + Telugu + Devanagari", 30, UiStyle.AMBER)
	title.add_theme_font_override("font", UiStyle.bold_font())
	v.add_child(title)
	for line in [
		"English: The quick brown fox jumps over the lazy dog.",
		"తెలుగు: నమస్తే! మీరు ఎలా ఉన్నారు? ధన్యవాదాలు. ఇది తెలుగు లిపి.",
		"Telugu joined letters: క్ష శ్రీ క్క ప్ర హ్మ త్ర జ్ఞ స్త్ర ద్వ ర్క",
		"हिन्दी: नमस्ते! आप कैसे हैं? धन्यवाद। यह हिन्दी लिपि है।",
		"Hindi joined letters: क्ष श्र ज्ञ स्त्र द्व क्क प्र ह्म त्र र्क",
		"Names: Seth Dhanraj — ధనరాజ్ — धनराज",
	]:
		var l := UiStyle.label(line, 28, UiStyle.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
