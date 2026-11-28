extends SceneTree
## Waking up in bed: the player starts lying in the bunk looking up with eyes shut, opens
## their eyes, sits up, stands and ends facing the bedroom door. Everything is locked until
## it ends, a key press can skip it, and it never leaves the screen black.
## Run:  godot --headless --path . -s res://tests/test_wake.gd

var _failures: int = 0


func _initialize() -> void:
	for action in ["move_forward", "move_backward", "move_left", "move_right", "interact"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	await _test_sequence()
	await _test_clear_path()
	await _test_smooth_turn()
	await _test_short_wake()
	await _test_real_scene()
	await _test_first_launch_card()

	print("")
	if _failures == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILURE(S)" % _failures)
		quit(1)


func _make() -> Array:
	var world := Node3D.new()
	root.add_child(world)
	var station := StationBuilder.build(world, PuzzleGenerator.generate(1, 0))
	var player := PlayerController.new()
	player.position = station["spawn"]
	player.rotation.y = deg_to_rad(float(station["spawn_yaw"]))
	world.add_child(player)
	await process_frame
	player.set_input_enabled(true)
	player.wake_bed_position = station["bed_position"]
	return [world, player, station]


func _camera(player: PlayerController) -> Camera3D:
	return player.find_children("*", "Camera3D", false, false)[0]


func _test_sequence() -> void:
	var made := await _make()
	var world: Node3D = made[0]
	var player: PlayerController = made[1]
	var station: Dictionary = made[2]
	var camera := _camera(player)
	var woke := [0]
	player.woke_up.connect(func() -> void: woke[0] += 1)

	player.play_wake_up(true)
	_check(player.waking and is_equal_approx(player.wake_blink, 1.0), "waking starts with the eyes shut")
	var bed: Vector3 = station["bed_position"]
	_check(camera.global_position.distance_to(bed) < 0.05, "the eyes start in the lower bunk (%.2f m from it)" % camera.global_position.distance_to(bed))
	_check(camera.global_position.y < 1.0, "lying down the eyes are low (y=%.2f)" % camera.global_position.y)
	_check(_camera(player).rotation.x > deg_to_rad(50.0), "lying, the player looks up at the bunk above (%.0f degrees)" % rad_to_deg(camera.rotation.x))
	_check(not (player.get_node("Avatar") as Node3D).visible, "the body is hidden while waking")

	# First, with the eyes still shut, a quick look all round (so shaders are ready before anything shows).
	var looks := player._warm_up_views.size()
	_check(looks == PlayerController.WARM_UP_YAWS * PlayerController.WARM_UP_PITCHES.size(), "with the eyes shut the player first looks all round the room (%d views)" % looks)
	var yaws := {}
	var stayed_black := true
	while not player._warm_up_views.is_empty():
		await process_frame
		stayed_black = stayed_black and is_equal_approx(player.wake_blink, 1.0) and is_zero_approx(player._wake_time)
		yaws[snappedf(camera.rotation.y, 0.01)] = true
	_check(stayed_black, "the screen stays black and the wake-up waits while looking round")
	_check(yaws.size() >= PlayerController.WARM_UP_YAWS, "the look-around faces every direction (%d)" % yaws.size())
	_check(camera.global_position.distance_to(bed) < 0.05, "then the view is back in the lower bunk")

	# Locked: pushing forward does nothing.
	Input.action_press("move_forward")
	var start := player.global_position
	for i in 30:
		await physics_frame
	Input.action_release("move_forward")
	_check(player.global_position.distance_to(start) < 0.05, "the player cannot walk while waking up")
	_check(player._wake_time > 0.4, "time passes while waking (%.2f s)" % player._wake_time)

	# Eyes open, sit up, stand.
	player._wake_time = PlayerController.WAKE_EYES_OPEN_DONE + 0.2
	player._apply_wake()
	_check(is_equal_approx(player.wake_blink, 0.0), "the eyes are open after the first moments")
	player._wake_time = (PlayerController.WAKE_SIT_START + PlayerController.WAKE_STAND_START) * 0.5
	player._apply_wake()
	var mid_y := camera.global_position.y
	_check(mid_y > 0.85 and mid_y < 1.5 and camera.rotation.x < deg_to_rad(60.0), "sitting up, the view rises and tilts down (y=%.2f)" % mid_y)

	# Too early for a key press to skip.
	player._wake_time = 0.5
	var early := InputEventKey.new()
	early.keycode = KEY_W
	early.pressed = true
	player._unhandled_input(early)
	_check(player.waking, "a key press right away does not skip the sequence")
	player._wake_time = PlayerController.WAKE_SKIP_AFTER + 0.1
	player._unhandled_input(early)
	_check(not player.waking and woke[0] == 1, "after a moment a key press skips it, and the player has control")
	_check(is_equal_approx(player.wake_blink, 0.0) and is_equal_approx(player.rotation.y, -PI), "afterwards the eyes are open and the player faces the door")
	_check(absf(camera.position.y - (Rules.EYE_HEIGHT - Rules.PLAYER_HEIGHT * 0.5)) < 0.05 and is_equal_approx(camera.rotation.x, 0.0), "the view is back at standing eye height and level")

	# Running it to the end by itself.
	player.play_wake_up(true)
	player._advance_wake(PlayerController.WAKE_TOTAL + 0.1)
	_check(not player.waking and woke[0] == 2, "the sequence ends by itself after its full length")

	# Control works afterwards.
	var after := player.global_position
	Input.action_press("move_forward")
	for i in 30:
		await physics_frame
	Input.action_release("move_forward")
	_check(player.global_position.distance_to(after) > 0.5, "the player can walk once awake")
	world.queue_free()
	await process_frame


## The eye never passes through the bunk, its posts or a wall at any moment of the wake-up
## (a sphere about the size of the camera's near plane is checked against the world's colliders).
func _test_clear_path() -> void:
	var made := await _make()
	var world: Node3D = made[0]
	var player: PlayerController = made[1]
	var camera := _camera(player)
	await physics_frame
	var space := world.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.08
	probe.shape = ball
	probe.collision_mask = Rules.LAYER_WORLD
	player.play_wake_up(true)
	var hits: Array[String] = []
	var t := 0.0
	while t <= PlayerController.WAKE_TOTAL:
		player._wake_time = t
		player._apply_wake()
		probe.transform = Transform3D(Basis(), camera.global_position)
		var found := space.intersect_shape(probe, 1)
		if not found.is_empty():
			hits.append("t=%.2f %s" % [t, (found[0]["collider"] as Node).name])
		t += 0.05
	_check(hits.is_empty(), "the eye never passes through the bunk or a wall while waking up %s" % ("" if hits.is_empty() else str(hits.slice(0, 4))))
	world.queue_free()
	await process_frame


## The head turn is one smooth movement (it never stops partway and starts again), and the wake-up
## moves the view on every drawn frame, not only on physics steps (which made it stutter).
func _test_smooth_turn() -> void:
	var made := await _make()
	var world: Node3D = made[0]
	var player: PlayerController = made[1]
	player.play_wake_up(true)
	var step := 0.02
	var slowest := INF
	var previous := 0.0
	var t := PlayerController.WAKE_SIT_START + 0.3
	player._wake_time = t - step
	player._apply_wake()
	previous = player.rotation.y
	while t < PlayerController.WAKE_TOTAL - 0.3:
		player._wake_time = t
		player._apply_wake()
		slowest = minf(slowest, absf(player.rotation.y - previous) / step)
		previous = player.rotation.y
		t += step
	_check(slowest > 0.2, "the head keeps turning all the way from sitting to standing, never stopping halfway (slowest %.2f rad/s)" % slowest)
	# Advanced per drawn frame: idle frames (no physics step) still move the view.
	player.set_physics_process(false)
	player._warm_up_views.clear()
	player._wake_time = PlayerController.WAKE_SIT_START + 0.5
	var before := player._wake_time
	await process_frame
	await process_frame
	_check(player._wake_time > before, "the wake-up moves on with every drawn frame, even without a physics step")
	world.queue_free()
	await process_frame


func _test_short_wake() -> void:
	var made := await _make()
	var world: Node3D = made[0]
	var player: PlayerController = made[1]
	player.play_wake_up(false)
	_check(player.waking and player._wake_time >= PlayerController.WAKE_SIT_START, "a short wake (retry or later shift) starts at the sitting-up part")
	_check(PlayerController.WAKE_TOTAL - PlayerController.WAKE_SIT_START < 4.0, "the short wake takes under 4 seconds")
	player._advance_wake(10.0)
	_check(not player.waking, "the short wake also ends by itself")
	world.queue_free()
	await process_frame


func _test_real_scene() -> void:
	var save_path := "user://test_wake_save.cfg"
	SaveManager.new(save_path).mark_intro_seen()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.save_path = save_path
	main.play_wake_sequence = true
	root.add_child(main)
	await process_frame
	main._start_new_game()
	await process_frame
	_check(main._player.waking, "a new run starts with the player waking up in bed")
	_check(main._fade.color.a > 0.9, "the screen starts black (eyes shut)")
	_check(not main._player._wake_short, "the first shift of a run gets the full wake-up")

	# Retrying while still waking must never leave the screen black, and a retry does not
	# wake you up again (you are already awake).
	main._retry()
	await process_frame
	_check(not main._player.waking, "a retry does not wake the player up again")
	await create_timer(main.FADE_IN_SECONDS + 0.4).timeout
	_check(main._fade.color.a < 0.01, "after the retry the screen is clear")
	# Next Shift: also no waking up.
	main.gm.run_number = 2
	main._rebuild_world()
	await process_frame
	_check(not main._player.waking and main._player.input_enabled, "a later shift starts with the player already awake and in control")
	main._go_to_menu()
	await process_frame
	_check(main._fade.color.a < 0.01, "going to the menu mid-wake leaves no black screen")
	main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS  " + label)
	else:
		print("FAIL  " + label)
		_failures += 1


## On the very first launch the How to Play card comes first: the wake-up waits behind it and
## starts when the player presses Start.
func _test_first_launch_card() -> void:
	var save_path := "user://test_wake_intro.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.save_path = save_path
	main.play_wake_sequence = true
	root.add_child(main)
	await process_frame
	main._start_new_game()
	await process_frame
	var player: PlayerController = main._player
	var held_at: float = player._wake_time
	for i in 20:
		await process_frame
	_check(main._modal_layer != null and paused, "first launch: the How to Play card is up and the game waits behind it")
	_check(player.waking and is_equal_approx(player._wake_time, held_at), "the wake-up does not play behind the card (%.2f s -> %.2f s)" % [held_at, player._wake_time])
	var start: Button = null
	for node in (main._modal_layer as Node).find_children("*", "Button", true, false):
		if (node as Button).text == "Start":
			start = node
	_check(start != null, "the card has a Start button")
	if start != null:
		start.pressed.emit()
	for i in 40:   # the eyes-shut look-around takes a few frames first
		await process_frame
	_check(not paused and main._modal_layer == null, "pressing Start closes the card and the game runs")
	_check(player.waking and player._wake_time > held_at, "the wake-up starts once the card is closed")
	_check(String(main._notice_label.text).begins_with("YOU WAKE UP"), "and the wake-up message is shown then, not hidden behind the card")
	main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
