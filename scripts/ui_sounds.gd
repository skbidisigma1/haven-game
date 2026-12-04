
extends Node

# Change these to your sounds.
const CLICK := preload("res://assets/Sounds/PENON.wav")
const HOVER = preload("uid://m7ffj71j7x62")

var click_player := AudioStreamPlayer.new()
var hover_player := AudioStreamPlayer.new()

func _ready() -> void:
	for p in [click_player, hover_player]:
		p.bus = "Clicks"  # the Clicks slider controls both
		add_child(p)
	click_player.stream = CLICK
	hover_player.stream = HOVER
	hover_player.volume_db = -6.0  # hover is quieter than a click
	process_mode = Node.PROCESS_MODE_ALWAYS  # still works while the game is paused
	# Buttons made from now on.
	get_tree().node_added.connect(_on_node_added)
	# Buttons that already existed before this ran (the first screen).
	_hook_all.call_deferred(get_tree().root)

# Goes through a node and everything inside it.
func _hook_all(node: Node) -> void:
	_on_node_added(node)
	for child in node.get_children():
		_hook_all(child)

func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_play_click):
		node.pressed.connect(_play_click)
		node.mouse_entered.connect(_play_hover.bind(node))

func _play_click() -> void:
	click_player.pitch_scale = randf_range(0.95, 1.05)
	click_player.play()

func _play_hover(button: BaseButton) -> void:
	if button.disabled: return  # greyed-out buttons stay silent
	hover_player.pitch_scale = randf_range(0.95, 1.05)
	hover_player.play()
