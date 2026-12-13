extends Node3D

signal challenge_completed
signal challenge_failed
signal remaining_changed(remaining: int)
signal player_damaged(damage: int, is_heavy: bool)

const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")
const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

const SPAWN_POSITIONS: Array[Vector3] = [
	Vector3(-5.2, 0.0, -5.2),
	Vector3(0.0, 0.0, -6.4),
	Vector3(5.2, 0.0, -5.2),
]

var _zombies: Array[Node] = []
var _alive_count: int = 3
var _active: bool = false
var _player: CharacterBody3D = null

@onready var zombie_normal: CharacterBody3D = $Zombies/Zombie_Normal
@onready var zombie_fast: CharacterBody3D = $Zombies/Zombie_Fast
@onready var zombie_heavy: CharacterBody3D = $Zombies/Zombie_Heavy
@onready var victory_sound: AudioStreamPlayer = $VictorySound
@onready var ambient_audio: AudioStreamPlayer = $ArenaAmbience


func _ready() -> void:
	_apply_arena_materials()
	victory_sound.stream = ProceduralAudio.create_completion_chord()
	ambient_audio.stream = ProceduralAudio.create_dark_ambient_hum()

	_zombies = [zombie_normal, zombie_fast, zombie_heavy]
	for z in _zombies:
		z.died.connect(_on_zombie_died)
		z.attack_hit_player.connect(_on_zombie_hit_player)

	deactivate_arena()


func _apply_arena_materials() -> void:
	var ground_mat := ProceduralMaterials.create_floor_surface(Color("#322E30"), 0.08, 0.84)
	var wall_mat := ProceduralMaterials.create_concrete_wall(Color("#3E383F"), 0.05, 0.84)
	var wreck_mat := ProceduralMaterials.create_rusted_pipe_material(Color("#523C34"), 0.55, 0.62)
	var crate_mat := ProceduralMaterials.create_cardboard_material(Color("#54402E"), 0.04, 0.82)

	$Ground/Mesh.material_override = ground_mat
	for wall_name in ["Wall_N", "Wall_S", "Wall_W", "Wall_E"]:
		(get_node("Perimeter/%s/Mesh" % wall_name) as MeshInstance3D).material_override = wall_mat

	for obs in $Obstacles.get_children():
		var is_metal := obs.name.contains("Wreck") or obs.name.contains("Barrel")
		for sub in obs.get_children():
			if sub is MeshInstance3D:
				sub.material_override = wreck_mat if is_metal else crate_mat


func activate_arena(player_node: CharacterBody3D) -> void:
	_player = player_node
	_active = true
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	if not ambient_audio.playing:
		ambient_audio.play()
	reset_arena()


func deactivate_arena() -> void:
	_active = false
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	if ambient_audio.playing:
		ambient_audio.stop()


func reset_arena() -> void:
	_alive_count = _zombies.size()
	for i in range(_zombies.size()):
		var z := _zombies[i]
		z.set_target_player(_player)
		z.reset_zombie(global_position + SPAWN_POSITIONS[i])
	if _player:
		_player.global_position = global_position + Vector3(0.0, 0.0, 6.2)
		_player.rotation = Vector3.ZERO


func get_zombies() -> Array[Node]:
	return _zombies


func get_remaining_count() -> int:
	return _alive_count


func _process(_delta: float) -> void:
	if not _active or _player == null:
		return
	var cam: Camera3D = _player.get_camera() if _player.has_method("get_camera") else (_player.get_node_or_null("FP_Camera") as Camera3D)
	if cam == null:
		return
	var cam_pos: Vector3 = cam.global_position
	for z in _zombies:
		if is_instance_valid(z) and not z.is_dead:
			var bar := z.get_node_or_null("HealthBarRoot") as Node3D
			if bar:
				bar.look_at(Vector3(cam_pos.x, bar.global_position.y, cam_pos.z), Vector3.UP)


func _on_zombie_died(_zombie: Node) -> void:
	if not _active:
		return
	var remaining := 0
	for z in _zombies:
		if is_instance_valid(z) and not z.is_dead:
			remaining += 1
	_alive_count = remaining
	remaining_changed.emit(_alive_count)
	if _alive_count <= 0:
		_active = false
		victory_sound.play()
		challenge_completed.emit()


func _on_zombie_hit_player(dmg: int, is_heavy: bool) -> void:
	if not _active:
		return
	player_damaged.emit(dmg, is_heavy)
