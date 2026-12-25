extends CanvasLayer

signal transition_started(scene_path: String)
signal transition_finished(scene_path: String)

const TRANSITION_SCENE := "res://UI/SceneTransition.tscn"

@onready var _fade_rect: ColorRect = $FadeRect
@onready var _loading_box: VBoxContainer = $LoadingBox
@onready var _loading_lbl: Label = $LoadingBox/LoadingLabel
@onready var _progress_bar: ProgressBar = $LoadingBox/ProgressBar

var _is_transitioning: bool = false


static func go(tree: SceneTree, scene_path: String, label_text: String = "LOADING SECTOR...") -> bool:
	if tree == null or scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return false
	var root := tree.get_root()
	if root == null:
		return false
	var tr := root.get_node_or_null("SceneTransition")
	if tr == null:
		var ps := load(TRANSITION_SCENE) as PackedScene
		if not ps:
			return false
		tr = ps.instantiate()
		tr.name = "SceneTransition"
		root.add_child(tr)
	if tr.is_transitioning():
		return false
	tr.transition_to(scene_path, label_text)
	return true


func is_transitioning() -> bool:
	return _is_transitioning


func transition_to(scene_path: String, label_text: String = "LOADING SECTOR...") -> bool:
	if _is_transitioning:
		return false
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return false

	_is_transitioning = true
	transition_started.emit(scene_path)

	if _fade_rect:
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
		var tw := create_tween()
		tw.tween_property(_fade_rect, "color:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw.finished

	var tree := get_tree()
	if tree:
		tree.paused = false

	var req_err := ResourceLoader.load_threaded_request(scene_path)
	if req_err != OK:
		_finish_transition(scene_path)
		return false

	if _loading_lbl:
		_loading_lbl.text = label_text
	if _progress_bar:
		_progress_bar.value = 0.0

	var start_msec := Time.get_ticks_msec()
	var progress := []
	var packed: PackedScene = null
	while true:
		var st := ResourceLoader.load_threaded_get_status(scene_path, progress)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			packed = ResourceLoader.load_threaded_get(scene_path) as PackedScene
			break
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			break
		if _loading_box and (Time.get_ticks_msec() - start_msec) >= 120:
			_loading_box.visible = true
		if _progress_bar and progress.size() > 0:
			_progress_bar.value = float(progress[0])
		await get_tree().process_frame

	if _loading_box:
		_loading_box.visible = false

	if packed and tree:
		tree.change_scene_to_packed(packed)
		await tree.process_frame

	_finish_transition(scene_path)
	return packed != null


func _finish_transition(scene_path: String) -> void:
	if _fade_rect:
		var tw := create_tween()
		tw.tween_property(_fade_rect, "color:a", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		await tw.finished
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false
	transition_finished.emit(scene_path)
