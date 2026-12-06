extends Control
class_name NewBadge
# A red circle with "!" that shows when something is new (a new item, a new clue).
# Use:  NewBadge.attach(parent, position, size, func(): return something_is_new)

var check: Callable   # returns true when the badge should be visible
var base_y = 0.0

static func attach(parent: Control, pos: Vector2, badge_size: float, check_function: Callable) -> Control:
	var badge = NewBadge.new()
	badge.check = check_function
	badge.size = Vector2(badge_size, badge_size)
	badge.position = pos
	badge.base_y = pos.y
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE   # never blocks clicks
	badge.z_index = 10
	badge.visible = false
	parent.add_child(badge)
	return badge

func _process(_delta):
	visible = check.is_valid() and check.call()
	if visible:
		# a small bounce, so it catches the eye
		position.y = base_y + sin(Time.get_ticks_msec() / 140.0) * size.y * 0.06

func _draw():
	var center = size / 2.0
	var radius = size.x / 2.0 - 2.0
	draw_circle(center, radius, Color(0.85, 0.1, 0.1))
	draw_arc(center, radius, 0.0, TAU, 32, Color.WHITE, size.x * 0.06)
	var font = ThemeDB.fallback_font
	var font_size = int(size.y * 0.75)
	draw_string(font, Vector2(0.0, size.y * 0.74), "!", HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, Color.WHITE)
