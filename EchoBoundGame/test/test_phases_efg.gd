extends RefCounted
## Verification suite for Phases E, F, G, SoundManager, Comic Cel Style & Fonts.


static func run_all(suite: SceneTree, root: Window) -> void:
	for fpath: String in [
		"res://default_bus_layout.tres",
		"res://core/sound_manager.gd",
		"res://ui/echobound_theme.tres",
		"res://ui/DialogueBox.tscn",
		"res://levels/apartment/KaiApartment.tscn",
		"res://levels/cinematics/IncidentCinematic.tscn",
		"res://levels/facility/ResearchFacility.tscn",
		"res://assets/fonts/Chillax-Bold.otf",
		"res://assets/fonts/Satoshi-Medium.otf",
		"res://assets/fonts/CabinetGrotesk-Extrabold.otf",
		"res://assets/characters/npc_citizen.glb",
		"res://assets/characters/courier_pack.glb",
		"res://assets/characters/facility_bot.glb",
		"res://assets/vehicles/cyber_sedan.glb",
		"res://assets/vehicles/maglev_train.glb",
		"res://assets/city/street_lamp.glb",
		"res://assets/city/cyber_kiosk.glb",
		"res://assets/city/rooftop_turbine.glb",
		"res://assets/city/perimeter_pylon.glb",
		"res://assets/facility/echo_core.glb",
	]:
		suite._assert(ResourceLoader.exists(fpath), "Missing asset/scene: %s" % fpath)

	suite._assert(InputMap.has_action("pk_echo"), "Missing Phase F Echo Pulse action pk_echo")
	var sm := root.get_node_or_null("SoundManager")
	suite._assert(sm != null, "Missing Phase G SoundManager autoload")

	# Test Phase E Incident Cinematic
	var inc_scene := load("res://levels/cinematics/IncidentCinematic.tscn") as PackedScene
	suite._assert(inc_scene != null, "IncidentCinematic.tscn failed to load")
	if inc_scene:
		var inc := inc_scene.instantiate()
		root.add_child(inc)
		await suite.physics_frame
		await suite.process_frame
		suite._assert(
			inc.get_node_or_null("ChamberRoot/IncidentEchoCore") != null,
			"IncidentCinematic missing IncidentEchoCore"
		)
		inc.queue_free()
		await suite.physics_frame

	# Test Phase E Playable Research Facility
	var fac_scene := load("res://levels/facility/ResearchFacility.tscn") as PackedScene
	suite._assert(fac_scene != null, "ResearchFacility.tscn failed to load")
	if fac_scene:
		var fac := fac_scene.instantiate()
		root.add_child(fac)
		for _f in 12:
			await suite.physics_frame
		var fac_player := fac.get_node_or_null("Player") as Player
		suite._assert(
			fac_player != null and fac_player.is_on_floor(),
			"ResearchFacility Player not grounded"
		)
		suite._assert(
			fac.get_node_or_null("LabGeometry/EchoCoreReactor") != null
			and fac.get_node_or_null("LabGeometry/FacilitySentinel_0") != null
			and fac.get_node_or_null("LabGeometry/ExitPad") != null,
			"ResearchFacility missing EchoCoreReactor, Sentinels, or ExitPad"
		)
		fac.queue_free()
		await suite.physics_frame

	# Test Phase F Kai's Loft Apartment, Echo Pulse & Branching Comic Dialogue
	var apt_scene := load("res://levels/apartment/KaiApartment.tscn") as PackedScene
	suite._assert(apt_scene != null, "KaiApartment.tscn failed to load")
	if apt_scene:
		var apt := apt_scene.instantiate()
		root.add_child(apt)
		for _f in 12:
			await suite.physics_frame
		var apt_player := apt.get_node_or_null("Player") as Player
		suite._assert(
			apt_player != null and apt_player.is_on_floor(),
			"KaiApartment Player not grounded"
		)
		if apt_player:
			apt_player.trigger_echo_pulse()
			suite._assert(
				apt_player.combo_label == "ECHO SENSE",
				"Phase F Echo Pulse failed to register ECHO SENSE combo"
			)
		apt.call("_start_mira_dialogue")
		await suite.process_frame
		var dlg := apt.get("_dialogue_ui") as Node
		suite._assert(
			dlg != null and bool(dlg.call("is_active")),
			"Phase F DialogueBox failed to activate for Mira Chen"
		)
		if dlg:
			dlg.call("close_dialogue")
		apt.queue_free()
		await suite.physics_frame
