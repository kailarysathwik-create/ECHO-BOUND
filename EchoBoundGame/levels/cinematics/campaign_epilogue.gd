extends Control
## The story ends here and opens the city for free roam.

@onready var explore_button: Button = %ExploreButton
@onready var menu_button: Button = %MenuButton


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.current_state = gm.GameState.CUTSCENE
	explore_button.pressed.connect(_explore_city)
	menu_button.pressed.connect(_return_to_menu)
	explore_button.grab_focus()


func _explore_city() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.advance_campaign(gm.CampaignStage.EPILOGUE):
		return
	if gm:
		gm.start_standalone(gm.VERTICAL_SLICE_SCENE, true)
	else:
		get_tree().change_scene_to_file("res://levels/vertical_slice/VerticalSliceLevel.tscn")


func _return_to_menu() -> void:
	get_tree().change_scene_to_file("res://ui/MainMenu.tscn")


func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	draw_rect(bounds, Color("101a30"))
	var horizon := size.y * 0.72
	for i: int in range(1, 15):
		var x := size.x * float(i) / 15.0
		draw_line(Vector2(x, horizon), Vector2(x, size.y), Color("233955"), 1.0)
	for i: int in range(5):
		var y := lerpf(horizon, size.y, pow(float(i) / 4.0, 2.0))
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("294663"), 1.0)
	draw_line(Vector2(0, horizon), Vector2(size.x, horizon), Color("4cb8d1"), 2.0)
