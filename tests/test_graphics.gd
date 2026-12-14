extends SceneTree
## Low graphics (Settings > Graphics): saved, applied to the viewport and the glow, restored when
## switched off; and the voice engine is also found where the Windows whisper.cpp release puts it.
## Run:  godot --headless --path . -s res://tests/test_graphics.gd

const SAVE_PATH := "user://test_graphics_save.cfg"
const VOICE_DIR := "user://test_voice_layout"

var _failures: int = 0


func _initialize() -> void:
	_remove_save()
	_test_save()
	await _test_panel()
	await _test_game()
	_test_voice_layout()
	_remove_save()
	print("")
	if _failures == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILURE(S)" % _failures)
		quit(1)


func _test_save() -> void:
	var save := SaveManager.new(SAVE_PATH)
	_check(not save.low_graphics, "low graphics is off by default (and an old save without it loads)")
	save.low_graphics = true
	save.save_settings()
	_check(SaveManager.new(SAVE_PATH).low_graphics, "low graphics is saved")
	_check(Rules.LOW_GFX_RENDER_SCALE > 0.0 and Rules.LOW_GFX_RENDER_SCALE < 1.0, "the low-graphics render scale is a smaller picture")


func _test_panel() -> void:
	var save := SaveManager.new(SAVE_PATH)
	save.low_graphics = false
	var panel := SettingsPanel.create(save)
	root.add_child(panel)
	await process_frame
	var changes := [0]
	panel.changed.connect(func() -> void: changes[0] += 1)
	panel._on_low_graphics(true)
	_check(save.low_graphics and changes[0] == 1 and SaveManager.new(SAVE_PATH).low_graphics, "the Settings switch saves low graphics and tells the game")
	panel.queue_free()
	await process_frame


func _test_game() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.save_path = SAVE_PATH
	root.add_child(main)
	await process_frame
	await process_frame
	var viewport := main.get_viewport()
	_check(viewport.msaa_3d == Viewport.MSAA_DISABLED and is_equal_approx(viewport.scaling_3d_scale, Rules.LOW_GFX_RENDER_SCALE), "a saved low-graphics choice is applied at launch (no anti-aliasing, smaller 3D picture)")
	main.save.low_graphics = false
	main._apply_graphics()
	_check(viewport.msaa_3d == Viewport.MSAA_4X and is_equal_approx(viewport.scaling_3d_scale, 1.0), "switching it off restores the project's anti-aliasing and full size")
	main._start_new_game()
	await process_frame
	_check(main._environment != null and main._environment.glow_enabled, "with it off, the station has glow")
	main.save.low_graphics = true
	main._apply_graphics()
	_check(not main._environment.glow_enabled, "with it on, the glow is switched off")
	main.save.low_graphics = false
	main._apply_graphics()
	main.queue_free()
	await process_frame


func _test_voice_layout() -> void:
	var base := ProjectSettings.globalize_path(VOICE_DIR)
	var empty: Array[String] = [base.path_join("none")]
	_check(VoiceInput.find_engine_in(empty).is_empty(), "no engine is found in an empty folder")
	DirAccess.make_dir_recursive_absolute(base.path_join("whisper/Release"))
	var folders: Array[String] = [base.path_join("whisper")]
	var engine := base.path_join("whisper/Release/whisper-cli.exe")
	var file := FileAccess.open(engine, FileAccess.WRITE)
	file.store_string("x")
	file.close()
	_check(VoiceInput.find_engine_in(folders) == engine, "whisper-cli.exe is found in the Release folder (how the Windows release zip unpacks)")
	var direct := base.path_join("whisper/whisper-cli.exe")
	file = FileAccess.open(direct, FileAccess.WRITE)
	file.store_string("x")
	file.close()
	_check(VoiceInput.find_engine_in(folders) == direct, "and one placed directly in the whisper folder is preferred")
	DirAccess.remove_absolute(direct)
	DirAccess.remove_absolute(engine)
	DirAccess.remove_absolute(base.path_join("whisper/Release"))
	DirAccess.remove_absolute(base.path_join("whisper"))
	DirAccess.remove_absolute(base)


func _remove_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS  ", label)
	else:
		_failures += 1
		print("FAIL  ", label)
