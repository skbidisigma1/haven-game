extends Resource
class_name CutsceneData

@export_group("Dialogue")
# The lines for this cutscene, each with its own portrait.
@export var lines: Array[DialogueLine] = []

@export_group("Zombies")
# How many road zombies spawn.
@export var zombie_count: int = 10
# How far ahead of the truck they can appear (randomized).
@export var zombie_distance_min: float = 1500.0
@export var zombie_distance_max: float = 3000.0

@export_group("Background")
# One picture per background layer
@export var background_textures: Array[Texture2D] = []
