extends SceneTree
## Developer tool: records the wake-up scene of a new game as numbered frames (one every
## STEP seconds), so the whole sequence can be checked for glitches.
## Needs a real window (not --headless):
##   godot --path . -s res://tools/wake_shot.gd -- /path/to/output/folder [first|third] [intro]
## "third" starts in the third-person view; "intro" keeps the first-launch How to Play card.

const STEP := 0.25
const LENGTH := 8.5
const SAVE_PATH := "user://wake_shot_tool.cfg"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "/tmp/last_station_wake"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	if not (args.size() > 2 and args[2] == "intro"):
		var save := SaveManager.new(SAVE_PATH)   # skip the first-launch card unless asked for
		save.mark_intro_seen()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.save_path = SAVE_PATH
	root.add_child(main)
	await process_frame
	main._start_new_game()
	if args.size() > 1 and args[1] == "third":
		main._player.set_third_person(true)
	var frame := 0
	var elapsed := 0.0
	var started := Time.get_ticks_msec()
	while elapsed < LENGTH:
		await process_frame
		elapsed = (Time.get_ticks_msec() - started) / 1000.0
		if elapsed >= frame * STEP:
			var player: PlayerController = main._player
			root.get_texture().get_image().save_png("%s/wake_%02d.png" % [out_dir, frame])
			print("frame %02d t=%.2f waking=%s blink=%.2f cam=%s pitch=%.2f yaw=%.1f avatar=%s" % [frame, elapsed, player.waking, player.wake_blink,
				player._camera.position, player._pitch, rad_to_deg(player.rotation.y), player._avatar.visible])
			frame += 1
	var cam: Camera3D = main._player._camera
	print("END body=%s yaw=%.1f camera=%s looking=%s door=(%.1f, %.1f)" % [main._player.global_position, rad_to_deg(main._player.global_rotation.y), cam.global_position, -cam.global_transform.basis.z, StationBuilder.BEDROOM_X, StationBuilder.HUB_BACK_Z])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	quit(0)
