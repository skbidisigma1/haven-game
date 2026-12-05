extends Node2D

# The level backgrounds. A level's background number picks from this list. 0 is the default
const BACKGROUNDS := [
	preload("res://assets/LVBackgrounds/Blue.png"), preload("res://assets/LVBackgrounds/Red.png"), preload("res://assets/LVBackgrounds/Green.png"), preload("res://assets/LVBackgrounds/Purple.png"), preload("res://assets/LVBackgrounds/Yellow.png"),
]
# Which background to draw. Setting it redraws the arena.
var background := 0:
	set(value):
		background = value
		queue_redraw()
# Turn off to draw only the background picture (used by the end cutscene).
var show_frame := true:
	set(value):
		show_frame = value
		queue_redraw()

func _ready() -> void:
	var boundary := StaticBody2D.new()
	add_child(boundary)
	for rect in [Rect2(0, 92, 1152, 12), Rect2(0, 608, 1152, 12), Rect2(0, 104, 16, 504), Rect2(1136, 104, 16, 504)]:
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		shape.position = rect.get_center()
		boundary.add_child(shape)

func _draw() -> void:
	var picture: Texture2D = BACKGROUNDS[background] if background < BACKGROUNDS.size() else BACKGROUNDS[0]
	draw_texture_rect(picture, Rect2(16, 104, 1120, 504), false)
	if not show_frame: return
	for x in range(32, 1136, 32):
		for y in range(112, 608, 32):
			draw_rect(Rect2(x, y, 2, 2), Color(0.28, 0.37, 0.39, 0.35))
	draw_rect(Rect2(16, 104, 1120, 504), Color(0.28, 0.39, 0.41), false, 2)
