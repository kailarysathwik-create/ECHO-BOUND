extends SceneTree
## Exercises the campaign handoffs without writing to the player's save file.

const ManagerScript := preload("res://core/game_manager.gd")
const STAGE := ManagerScript.CampaignStage


class TestGameManager extends "res://core/game_manager.gd":
	func _ready() -> void:
		pass

	func _load_save_metadata() -> void:
		pass

	func clear_progress() -> void:
		has_active_save = false
		pending_restore_save = false
		campaign_stage = CampaignStage.NONE
		saved_campaign_stage = CampaignStage.NONE
		free_roam_only = false
		chapter_session = false

	func save_progress(
		scene_path: String,
		player_pos: Vector3,
		time_hours: float,
		beacon_indices: PackedInt32Array = PackedInt32Array(),
		mission_id: String = "",
		mission_step: int = 0,
	) -> void:
		if chapter_session:
			return
		saved_scene = scene_path
		saved_player_pos = player_pos
		saved_time_hours = time_hours
		saved_beacons = beacon_indices
		saved_mission_id = mission_id
		saved_mission_step = mission_step
		saved_campaign_stage = campaign_stage
		has_active_save = true


var _manager: TestGameManager
var _finished: bool = false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# Keep the real autoload untouched and use an in-memory save for this run.
	root.get_node("GameManager").name = "OriginalGameManager"
	_manager = TestGameManager.new()
	_manager.name = "GameManager"
	root.add_child(_manager)
	create_timer(60.0).timeout.connect(_on_timeout)
	var intro_complete: bool = await _play_intro()
	if not intro_complete:
		return
	var city_complete: bool = await _play_city()
	if not city_complete:
		return
	var ending_complete: bool = await _play_ending()
	if not ending_complete:
		return
	var chapter_complete: bool = await _play_chapter_selection()
	if not chapter_complete:
		return
	_finished = true
	call_deferred("_finish")


func _play_intro() -> bool:
	_manager.start_new_game_opening()
	await scene_changed
	await process_frame
	if not _expect(STAGE.DEN, ManagerScript.KAI_APARTMENT_SCENE):
		return false
	current_scene.call("_leave_to_city")
	await scene_changed
	await process_frame
	return _expect(STAGE.OPENING, ManagerScript.OPENING_CINEMATIC_SCENE)


func _play_city() -> bool:
	current_scene.call("_finish_cinematic")
	await scene_changed
	await process_frame
	if not _expect(STAGE.CITY, ManagerScript.VERTICAL_SLICE_SCENE):
		return false
	var delivery := current_scene.find_child("CentralCoreDelivery", true, false)
	if delivery == null:
		_fail("City delivery is missing")
		return false
	for _step: int in 2:
		if int(delivery.get("_step")) < 2:
			delivery.call("_complete_step")
	_manager.continue_or_resume()
	await scene_changed
	await process_frame
	if not _expect(STAGE.CITY, ManagerScript.VERTICAL_SLICE_SCENE):
		return false
	delivery = current_scene.find_child("CentralCoreDelivery", true, false)
	if delivery == null or int(delivery.get("_step")) != 2:
		_fail("Delivery progress was not restored")
		return false
	for _step: int in 2:
		delivery.call("_complete_step")
	await scene_changed
	await process_frame
	return _expect(STAGE.INCIDENT, ManagerScript.INCIDENT_CINEMATIC_SCENE)


func _play_ending() -> bool:
	current_scene.call("_finish_cinematic")
	await scene_changed
	await process_frame
	if not _expect(STAGE.FACILITY, ManagerScript.RESEARCH_FACILITY_SCENE):
		return false
	var player := current_scene.get_node("Player") as Node3D
	player.global_position = current_scene.get("_exit_pos")
	Input.action_press("pk_interact")
	current_scene.call("_check_interactions")
	if _manager.campaign_stage != STAGE.FACILITY:
		_fail("Facility allowed exit before recovering the shard")
		return false
	current_scene.set("_core_collected", true)
	current_scene.call("_check_interactions")
	Input.action_release("pk_interact")
	await scene_changed
	await process_frame
	if not _expect(STAGE.EPILOGUE, ManagerScript.EPILOGUE_SCENE):
		return false
	current_scene.call("_explore_city")
	await scene_changed
	await process_frame
	if not _expect(STAGE.FREE_ROAM, ManagerScript.VERTICAL_SLICE_SCENE):
		return false
	if current_scene.find_child("CentralCoreDelivery", true, false) != null:
		_fail("Free roam still contains the campaign delivery")
		return false
	return true


func _play_chapter_selection() -> bool:
	_manager.saved_campaign_stage = STAGE.CITY
	_manager.saved_scene = ManagerScript.VERTICAL_SLICE_SCENE
	_manager.saved_mission_id = "central_core_delivery"
	_manager.saved_mission_step = 2
	_manager.start_campaign_chapter(ManagerScript.OPENING_CINEMATIC_SCENE)
	await scene_changed
	await process_frame
	if _manager.campaign_stage != STAGE.OPENING:
		_fail("Chapter selection did not start at Act I")
		return false
	current_scene.call("_finish_cinematic")
	await scene_changed
	var delivery := current_scene.find_child("CentralCoreDelivery", true, false)
	if _manager.campaign_stage != STAGE.CITY or delivery == null:
		_fail("Chapter selection did not continue to Act II")
		return false
	if int(delivery.get("_step")) != 0 or _manager.saved_mission_step != 2:
		_fail("Chapter selection changed or reused the saved campaign")
		return false
	# Verify Practice scene stays completely separate from the main campaign save
	_manager.start_standalone(ManagerScript.MOVEMENT_COURSE_SCENE)
	await scene_changed
	await process_frame
	if (
		current_scene.scene_file_path != ManagerScript.MOVEMENT_COURSE_SCENE
		or _manager.campaign_stage != STAGE.NONE
		or _manager.saved_campaign_stage != STAGE.CITY
	):
		_fail("Practice scene leaked into main campaign state")
		return false
	return true


func _finish() -> void:
	unload_current_scene()
	await process_frame
	await process_frame
	print("CAMPAIGN_SEQUENCE: ALL PASSED")
	quit(0)


func _expect(stage: int, scene_path: String) -> bool:
	if _manager.campaign_stage != stage or current_scene.scene_file_path != scene_path:
		_fail("Expected stage %d in %s" % [stage, scene_path])
		return false
	if _manager.saved_campaign_stage != stage or _manager.saved_scene != scene_path:
		_fail("Checkpoint did not follow stage %d" % stage)
		return false
	return true


func _fail(message: String) -> void:
	_finished = true
	push_error("CAMPAIGN_SEQUENCE: " + message)
	quit(1)


func _on_timeout() -> void:
	if not _finished:
		_fail("Timed out waiting for a scene transition")
