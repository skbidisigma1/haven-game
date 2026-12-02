extends Resource
class_name DialogueLine

# The face shown next to this line. Leave empty for no portrait.
# How long this line stays up, in seconds. 0 = use the dialogue box's Seconds Per Line.
@export var seconds: float = 0.0

@export var portrait: Texture2D
# What this line says.
@export_multiline var text: String = ""
