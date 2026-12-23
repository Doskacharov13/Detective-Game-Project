extends Control
# The start menu. It builds itself in code.
# Put this script on the root node (a Control) of Scenes/main_menu.tscn.

const FIRST_SCENE = "res://Scenes/precinct_office.tscn"
const BACKGROUND = preload("res://art/backgrounds/precinct_night_lamps.png")
const GOLD = Color(0.79, 0.64, 0.29)

var continue_button: Button
var credits_panel: Panel
var confirm_dialog: ConfirmationDialog

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_title()
	_build_buttons()
	_build_credits()
	_build_confirm_dialog()

# ---------- Building the screen ----------

func _build_background():
	var picture = TextureRect.new()
	picture.texture = BACKGROUND
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# A dark layer on top, so the title and buttons are easy to read
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.4)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _build_title():
	_add_label("THE CALENDAR CASE", Vector2(0, 140), Vector2(1920, 150), 120, GOLD)
	_add_label("A detective game", Vector2(0, 290), Vector2(1920, 50), 38, Color(0.85, 0.85, 0.85))
	var line = ColorRect.new()
	line.color = GOLD
	line.position = Vector2(760, 360)
	line.size = Vector2(400, 3)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)

func _add_label(text: String, pos: Vector2, label_size: Vector2, font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.position = pos
	label.size = label_size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 14)
	add_child(label)
	return label

func _build_buttons():
	var box = VBoxContainer.new()
	box.position = Vector2(740, 450)
	box.add_theme_constant_override("separation", 22)
	add_child(box)

	continue_button = _make_button("Continue")
	continue_button.disabled = not GameDB.has_saved_game()
	continue_button.pressed.connect(_on_continue)
	box.add_child(continue_button)

	var new_button = _make_button("New Game")
	new_button.pressed.connect(_on_new_game)
	box.add_child(new_button)

	var credits_button = _make_button("Credits")
	credits_button.pressed.connect(func(): credits_panel.visible = true)
	box.add_child(credits_button)

	var quit_button = _make_button("Quit")
	quit_button.pressed.connect(func(): get_tree().quit())
	box.add_child(quit_button)

func _make_button(text: String) -> Button:
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(440, 76)
	button.add_theme_font_size_override("font_size", 38)
	button.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.5))
	button.add_theme_stylebox_override("normal", _style(Color(0.07, 0.05, 0.04, 0.85), GOLD))
	button.add_theme_stylebox_override("hover", _style(Color(0.22, 0.16, 0.07, 0.95), GOLD))
	button.add_theme_stylebox_override("pressed", _style(Color(0.35, 0.25, 0.1, 1.0), GOLD))
	button.add_theme_stylebox_override("disabled", _style(Color(0.05, 0.05, 0.05, 0.6), Color(0.4, 0.4, 0.4)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button

func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	return style

# ---------- Credits ----------

func _build_credits():
	credits_panel = Panel.new()
	credits_panel.position = Vector2(460, 150)
	credits_panel.size = Vector2(1000, 780)
	credits_panel.add_theme_stylebox_override("panel", _style(Color(0.05, 0.04, 0.03, 0.96), GOLD))
	credits_panel.visible = false
	add_child(credits_panel)

	var text = Label.new()
	text.text = "THE CALENDAR CASE\n\nA diploma project by\nViktor Doskacharov\n\nVoices\n[to be added]\n\nMade with Godot Engine"
	text.position = Vector2(40, 40)
	text.size = Vector2(920, 600)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 34)
	credits_panel.add_child(text)

	var back = _make_button("Back")
	back.position = Vector2(280, 660)
	back.pressed.connect(func(): credits_panel.visible = false)
	credits_panel.add_child(back)

# ---------- New game confirmation ----------

func _build_confirm_dialog():
	confirm_dialog = ConfirmationDialog.new()
	confirm_dialog.title = "New game"
	confirm_dialog.dialog_text = "Start a new game? Your saved progress will be lost."
	confirm_dialog.ok_button_text = "Start new game"
	confirm_dialog.cancel_button_text = "Cancel"
	confirm_dialog.confirmed.connect(_start_new_game)
	add_child(confirm_dialog)

# ---------- Button actions ----------

func _on_continue():
	var path = GameDB.get_saved_scene_file()
	if path != "" and ResourceLoader.exists(path):
		get_tree().change_scene_to_file(path)

func _on_new_game():
	if GameDB.has_saved_game():
		confirm_dialog.popup_centered()   # ask first, because a saved game would be lost
	else:
		_start_new_game()

func _start_new_game():
	GameDB.start_new_game()
	get_tree().change_scene_to_file(FIRST_SCENE)
