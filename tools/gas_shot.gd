extends SceneTree
## Developer tool: renders the gas leaks (a corridor vent and the Oxygen and Cooling room leaks) in
## each phase: quiet, warning (sputtering) and venting, then just after the jet stops.
## Needs a real window (not --headless):
##   godot --path . -s res://tools/gas_shot.gd -- /path/to/output/folder
## The "inside" view stands in the corridor vent, looking up at the crack (the air turns misty).

const SAVE_PATH := "user://gas_shot_tool.cfg"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "/tmp/last_station_gas"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	SaveManager.new(SAVE_PATH).mark_intro_seen()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.save_path = SAVE_PATH
	main.play_wake_sequence = false
	root.add_child(main)
	await process_frame
	main._start_new_game()
	for i in 20:
		await process_frame
	var player: PlayerController = main._player
	player.set_physics_process(false)
	var camera: Camera3D = player._camera
	var vent: HazardZone = main._station["hazards"][0]
	var views := [
		["corridor", vent, Vector3(vent.position.x + 4.2, 1.6, -0.6), Vector3(vent.position.x - 0.3, 1.6, 0.4)],
		["corridor_side", vent, Vector3(vent.position.x, 1.6, -1.2), Vector3(vent.position.x - 0.4, 1.8, 1.0)],
		["inside", vent, Vector3(vent.position.x + 0.5, 1.55, 0.2), vent.position + vent.leak_from + Vector3(0.0, -0.4, 0.0)],
		["close", vent, vent.position + vent.crack_center + Vector3(0.9, -0.75, -0.7), vent.position + vent.crack_center],
		["under", vent, Vector3(vent.position.x - 0.6, 1.55, -0.3), vent.position + vent.crack_center + Vector3(1.2, -0.2, 0.0)],
	]
	for room_id in main._station["room_leaks"]:
		var leak: HazardZone = main._station["room_leaks"][room_id]
		views.append([room_id, leak, leak.position + Vector3(-1.6, 0.2, 2.6), leak.position + leak.leak_from + Vector3(0.0, -0.6, 1.2)])
	for view in views:
		var zone: HazardZone = view[1]
		player.global_position = Vector3(view[2].x, 0.85, view[2].z)
		camera.global_position = view[2]
		camera.look_at(view[3])
		for other in main._station["hazards"] + main._station["room_leaks"].values():
			(other as HazardZone).set_physics_process(false)
			(other as HazardZone).get_node("GasHaze")._strength = 0.0   # start each view clear
		for phase_name in ["quiet", "warning", "venting", "after"]:
			zone._time = _time_for(zone, phase_name)
			zone.set_physics_process(false)
			for i in 45:
				zone._time += 1.0 / 60.0 if phase_name != "after" else 0.0
				zone._update_visuals()
				if view[0] == "inside" and zone.is_active():
					main._last_gas_hit_msec = Time.get_ticks_msec()   # as if the player were standing in it
				await process_frame
			root.get_texture().get_image().save_png("%s/gas_%s_%s.png" % [out_dir, view[0], phase_name])
			print("saved gas_%s_%s" % [view[0], phase_name])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	quit(0)


## A time in the zone's cycle for each phase ("after" = the first moment of the next quiet spell).
func _time_for(zone: HazardZone, phase_name: String) -> float:
	var quiet := zone._quiet_seconds()
	match phase_name:
		"quiet":
			return 0.5
		"warning":
			return quiet + 0.2
		"venting":
			return quiet + Rules.GAS_WARN_SECONDS + 0.5
		_:
			return zone.cycle_seconds() + 0.05
