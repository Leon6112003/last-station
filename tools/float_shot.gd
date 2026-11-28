extends SceneTree
## Developer tool: renders the astronaut's floating (zero-gravity) pose over a few moments, from the
## side and from the third-person camera, both drifting forward and hovering still.
## Needs a real window (not --headless):
##   godot --path . -s res://tools/float_shot.gd -- /path/to/output/folder

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "/tmp/last_station_float"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var world := Node3D.new()
	root.add_child(world)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.12, 0.14, 0.3)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.7, 0.72, 0.9)
	environment.ambient_light_energy = 0.8
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 60, 0)
	world.add_child(light)
	var player := PlayerController.new()
	player.position = Vector3(0, 1.5, 0)
	world.add_child(player)
	await process_frame
	player.set_physics_process(false)
	player.set_third_person(true)
	player.zero_g = true
	var side := Camera3D.new()
	world.add_child(side)
	side.fov = 45.0
	side.position = Vector3(4.2, 1.4, 0.0)
	side.rotation_degrees = Vector3(0, 90, 0)
	for mode in ["moving", "still"]:
		player.velocity = Vector3(0, 0, -2.5) if mode == "moving" else Vector3.ZERO
		for shot in 4:
			# Advance the pose a little between shots so the strokes are caught at different moments.
			for i in 18:
				player._update_bob(1.0 / 60.0, 0.0)
				await process_frame
			player._avatar.visible = true
			side.current = true
			await process_frame
			root.get_texture().get_image().save_png("%s/float_%s_side_%d.png" % [out_dir, mode, shot])
			if shot == 0:
				player._camera.current = true
				player._update_bob(0.0, 0.0)
				player._avatar.visible = true
				await process_frame
				await process_frame
				root.get_texture().get_image().save_png("%s/float_%s_third.png" % [out_dir, mode])
	print("saved to ", out_dir)
	quit(0)
