extends SceneTree
## ORACLE reading its answers aloud: the text that is spoken, the on/off setting, and that nothing
## breaks when there is no voice (headless runs have none).
## Run:  godot --headless --path . -s res://tests/test_oracle_voice.gd

var _failures: int = 0


func _initialize() -> void:
	# What is spoken.
	_check(OracleVoice.speech_text("Flip B2 first [PWR-02].") == "Flip B2 first.", "manual source tags are not read out")
	_check(OracleVoice.speech_text("Breaker B1 is 480 V and costs 20 s.") == "Breaker B1 is 480 volts and costs 20 seconds.", "units are spelled out (volts, seconds)")
	_check(OracleVoice.speech_text("Open A -> B · then C") == "Open A then B, then C", "arrows and dots become words and pauses")
	_check(OracleVoice.speech_text("  **Bold**   _text_  ") == "Bold text", "markup symbols and extra spaces are removed")
	_check(OracleVoice.speech_text("") == "", "an empty answer says nothing")
	var long_answer := ""
	for i in 40:
		long_answer += "Sentence number %d is here. " % i
	var spoken := OracleVoice.speech_text(long_answer)
	_check(spoken.length() <= OracleVoice.MAX_SPOKEN_CHARACTERS and spoken.ends_with("."), "a long answer is cut at the end of a sentence (%d characters)" % spoken.length())

	# The project switches text-to-speech on (Godot needs this to use the computer's voice).
	_check(bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)), "text-to-speech is enabled in project.godot")

	# With no voice (headless) nothing is spoken and nothing breaks; volume 0 never speaks.
	_check(not OracleVoice.speak("Hello", 0), "volume 0 (setting off or muted) speaks nothing")
	if not OracleVoice.available():
		_check(not OracleVoice.speak("Hello", 80), "with no voice on this computer, nothing is spoken and nothing breaks")
	OracleVoice.stop()
	_check(true, "stopping when nothing is speaking is safe")

	# The setting is saved and loaded, and is on by default.
	var path := "user://test_oracle_voice.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var save := SaveManager.new(path)
	_check(save.oracle_voice, "ORACLE speaks by default")
	save.oracle_voice = false
	save.save_settings()
	_check(not SaveManager.new(path).oracle_voice, "turning it off is remembered")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# The panel only speaks the answer: its volume starts at 0 until the game sets it.
	var oracle := OracleController.new()
	root.add_child(oracle)
	var panel := OraclePanel.create(oracle)
	_check(panel.voice_volume == 0, "a new ORACLE panel is silent until the game sets its volume")
	panel.free()
	oracle.free()

	print("")
	if _failures == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILURE(S)" % _failures)
		quit(1)


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS  ", label)
	else:
		_failures += 1
		print("FAIL  ", label)
