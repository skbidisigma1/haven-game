extends Control

const BUSES := ["Clicks", "Explosions"]

func _ready() -> void:
	for bus in BUSES:
		var slider := get_node_or_null("%" + bus) as HSlider
		if slider == null: continue
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.01
		# Start the slider where the volume currently is.
		var i := AudioServer.get_bus_index(bus)
		if i != -1:
			slider.value = db_to_linear(AudioServer.get_bus_volume_db(i))
		slider.value_changed.connect(func(v: float): GameState.set_volume(bus, v))
	var mute := get_node_or_null("%MuteAll") as CheckButton
	if mute:
		mute.button_pressed = GameState.muted
		mute.toggled.connect(_on_mute_toggled)
	var close := get_node_or_null("%Close") as Button
	if close: close.pressed.connect(hide)

func _on_mute_toggled(on: bool) -> void:
	if on != GameState.muted:
		GameState.toggle_mute()
