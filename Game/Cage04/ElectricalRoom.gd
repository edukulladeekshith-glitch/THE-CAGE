extends Node3D

signal cabinet_unlocked
signal hammer_collected

const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")
const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

var is_active: bool = false
var power_restored: bool = false
var hammer_taken: bool = false

@onready var spawn_point: Marker3D = $SpawnPoint
@onready var buzz_audio: AudioStreamPlayer3D = $BuzzAudio
@onready var panel_body: StaticBody3D = $ControlPanel
@onready var panel_status_light: OmniLight3D = $ControlPanel/StatusLight
@onready var panel_screen_mesh: MeshInstance3D = $ControlPanel/ScreenMesh
@onready var cabinet_door_pivot: Node3D = $MetalCabinet/DoorPivot
@onready var cabinet_lock_light: OmniLight3D = $MetalCabinet/LockLight
@onready var hammer_pickup: StaticBody3D = $MetalCabinet/HammerPickup
@onready var hammer_collision: CollisionShape3D = $MetalCabinet/HammerPickup/CollisionShape3D
@onready var sfx_player: AudioStreamPlayer = $RoomSFX


func _ready() -> void:
	_apply_materials()
	buzz_audio.stream = ProceduralAudio.create_electrical_buzz()
	set_active(false)


func _apply_materials() -> void:
	var wall_mat := ProceduralMaterials.create_concrete_wall(Color("#2A0B36"), 0.06, 0.84)
	var floor_mat := ProceduralMaterials.create_floor_surface(Color("#242126"), 0.16, 0.78)
	var metal_mat := ProceduralMaterials.create_brushed_metal(Color("#2A2530"), 0.52, 0.48)
	var crimson_panel := ProceduralMaterials.create_brushed_metal(Color("#6E1020"), 0.35, 0.52)
	var cabinet_mat := ProceduralMaterials.create_brushed_metal(Color("#322E38"), 0.58, 0.45)

	for child in $Structure.get_children():
		if child is MeshInstance3D:
			child.material_override = floor_mat if "Floor" in child.name else wall_mat

	for prop in $Props.get_children():
		if prop is MeshInstance3D:
			prop.material_override = crimson_panel if "Crack" in prop.name or "Pipe" in prop.name else metal_mat

	$ControlPanel/PanelBox.material_override = metal_mat
	$MetalCabinet/BackPlate.material_override = cabinet_mat
	$MetalCabinet/LeftWall.material_override = cabinet_mat
	$MetalCabinet/RightWall.material_override = cabinet_mat
	$MetalCabinet/TopPlate.material_override = cabinet_mat
	$MetalCabinet/BottomPlate.material_override = cabinet_mat
	$MetalCabinet/DoorPivot/DoorMesh.material_override = cabinet_mat

	var handle_mat := ProceduralMaterials.create_cardboard_material(Color("#5A3622"), 0.04, 0.80)
	$MetalCabinet/HammerPickup/Visual/Handle.material_override = handle_mat
	$MetalCabinet/HammerPickup/Visual/Head.material_override = ProceduralMaterials.create_brushed_metal(Color(0.72, 0.74, 0.80), 0.82, 0.30)


func set_active(enabled: bool) -> void:
	is_active = enabled
	visible = enabled
	process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	if enabled:
		sync_from_state(GameState.cage04_electrical_completed, GameState.cage04_has_hammer)
		if not buzz_audio.playing:
			buzz_audio.play()
	else:
		buzz_audio.stop()


func get_spawn_transform() -> Transform3D:
	return spawn_point.global_transform


func sync_from_state(is_power_restored: bool, is_hammer_taken: bool) -> void:
	power_restored = is_power_restored
	hammer_taken = is_hammer_taken

	var screen_mat := StandardMaterial3D.new()
	if power_restored:
		screen_mat.albedo_color = Color(0.15, 0.85, 0.45, 1.0)
		screen_mat.emission_enabled = true
		screen_mat.emission = Color(0.18, 0.92, 0.48, 1.0)
		screen_mat.emission_energy_multiplier = 2.0
		panel_status_light.light_color = Color(0.25, 0.95, 0.50)
		cabinet_lock_light.light_color = Color(0.25, 0.95, 0.50)
		cabinet_door_pivot.rotation.y = deg_to_rad(-108.0)
	else:
		screen_mat.albedo_color = Color(0.75, 0.10, 0.16, 1.0)
		screen_mat.emission_enabled = true
		screen_mat.emission = Color(0.85, 0.08, 0.14, 1.0)
		screen_mat.emission_energy_multiplier = 1.6
		panel_status_light.light_color = Color(0.95, 0.15, 0.22)
		cabinet_lock_light.light_color = Color(0.95, 0.15, 0.22)
		cabinet_door_pivot.rotation.y = 0.0
	panel_screen_mesh.material_override = screen_mat

	var show_hammer := not hammer_taken
	hammer_pickup.visible = show_hammer
	hammer_collision.disabled = (not power_restored) or hammer_taken


func restore_power() -> void:
	if power_restored:
		return
	power_restored = true
	sync_from_state(true, hammer_taken)
	cabinet_door_pivot.rotation.y = 0.0
	var tw := create_tween()
	tw.tween_property(cabinet_door_pivot, "rotation:y", deg_to_rad(-108.0), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	cabinet_unlocked.emit()


func collect_hammer() -> bool:
	if not power_restored or hammer_taken:
		return false
	hammer_taken = true
	hammer_pickup.visible = false
	hammer_collision.disabled = true
	sfx_player.stream = ProceduralAudio.create_item_pickup()
	sfx_player.play()
	hammer_collected.emit()
	return true
