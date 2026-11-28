extends StaticBody2D
class_name ObstacleWall

# Set by the level (levels.gd wall(x, y, w, h)). The wall is centred on its position.
var wall_size := Vector2(24, 200)
# Every wall is this thick, whatever the level says. The level only decides the length.
@export var wall_thickness: float = 24.0

# A NinePatchRect styled in obstacle_wall.tscn. Its art is drawn as a VERTICAL wall;
# the script only stretches it to the right length and turns it sideways for horizontal walls.
@onready var art: NinePatchRect = get_node_or_null("Art")

func _ready() -> void:
	add_to_group("walls")
	# Thin the short side down to wall_thickness (the long side stays as the level set it).
	if wall_size.y >= wall_size.x: wall_size.x = wall_thickness
	else: wall_size.y = wall_thickness
	var shape := RectangleShape2D.new()
	shape.size = wall_size
	$CollisionShape2D.shape = shape
	if art:
		var vertical := wall_size.y >= wall_size.x
		var thickness: float = wall_size.x if vertical else wall_size.y
		var length: float = wall_size.y if vertical else wall_size.x
		art.size = Vector2(thickness, length)
		# Turn around the wall's centre, so a horizontal wall is the same art lying down.
		art.pivot_offset = art.size / 2.0
		art.position = -art.size / 2.0
		art.rotation_degrees = 0.0 if vertical else 90.0
