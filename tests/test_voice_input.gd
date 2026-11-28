extends SceneTree
## Voice questions for ORACLE, the parts that run without a microphone: the recording is converted to
## the WAV format Whisper reads, Whisper's text is tidied, a missing engine or model is handled, and
## the panel's "Hold to speak" button is there (disabled when voice is not set up, as in headless runs).
## Run:  godot --headless --path . -s res://tests/test_voice_input.gd

var _failures: int = 0


func _initialize() -> void:
	# A 1 second 48 kHz stereo recording of a tone becomes 1 second of 16 kHz mono.
	var recording := AudioStreamWAV.new()
	recording.format = AudioStreamWAV.FORMAT_16_BITS
	recording.stereo = true
	recording.mix_rate = 48000
	var data := PackedByteArray()
	data.resize(48000 * 4)
	for i in 48000:
		var value := int(sin(TAU * 440.0 * float(i) / 48000.0) * 12000.0)
		data.encode_s16(i * 4, value)
		data.encode_s16(i * 4 + 2, value)
	recording.data = data
	var wav := VoiceInput.to_whisper_wav(recording)
	_check(wav.size() == 44 + 16000 * 2, "a 1 s 48 kHz stereo recording becomes 1 s of 16 kHz mono (%d bytes)" % wav.size())
	_check(wav.slice(0, 4).get_string_from_ascii() == "RIFF" and wav.slice(8, 12).get_string_from_ascii() == "WAVE" and wav.slice(36, 40).get_string_from_ascii() == "data", "the file has a proper WAV header")
	_check(wav.decode_u32(24) == 16000 and wav.decode_u16(22) == 1 and wav.decode_u16(34) == 16, "16 kHz, mono, 16-bit, as Whisper expects")
	var peak := 0
	for i in range(44, wav.size(), 2):
		peak = maxi(peak, absi(wav.decode_s16(i)))
	_check(peak > 11000 and peak <= 12000, "the sound keeps its level when the two channels are averaged (peak %d)" % peak)
	var silent := AudioStreamWAV.new()
	silent.format = AudioStreamWAV.FORMAT_16_BITS
	silent.mix_rate = 44100
	_check(VoiceInput.to_whisper_wav(silent).size() == 44, "an empty recording gives just the header, never an error")

	# Whisper's text is tidied before it becomes a question.
	_check(VoiceInput.clean_transcript(" Which breaker first?\n") == "Which breaker first?", "spaces and line breaks are removed")
	_check(VoiceInput.clean_transcript("[BLANK_AUDIO]") == "", "a silent recording gives no question")
	_check(VoiceInput.clean_transcript("(wind blowing) Protocol B, power room [music]") == "Protocol B, power room", "notes about non-speech sounds are removed")
	_check(VoiceInput.clean_transcript("- core temp 480") == "core temp 480", "a stray leading dash is removed")

	# Not set up (or headless): nothing crashes and the player is told why.
	_check(not VoiceInput.available(), "voice questions are off in a headless run")
	var voice := VoiceInput.new()
	root.add_child(voice)
	var messages: Array[String] = []
	voice.failed.connect(func(message: String) -> void: messages.append(message))
	voice.start()
	_check(voice.state == "idle" and messages.size() == 1, "starting without voice set up does nothing but explain (%s)" % (messages[0] if not messages.is_empty() else "no message"))
	voice.stop()
	voice.cancel()
	_check(voice.state == "idle", "stopping or cancelling when not listening is safe")
	voice.free()
	if VoiceInput.find_engine().is_empty():
		_check(VoiceInput.setup_problem().contains("whisper.cpp"), "with no engine installed, the message says to install whisper.cpp")
	elif VoiceInput.find_model().is_empty():
		_check(VoiceInput.setup_problem().contains("model"), "with no model, the message says to add a model")
	_check(bool(ProjectSettings.get_setting("audio/driver/enable_input", false)), "microphone input is enabled in project.godot")

	# The ORACLE panel has the button, disabled here, and a voice question goes the normal way.
	var oracle := OracleController.new()
	root.add_child(oracle)
	var panel := OraclePanel.create(oracle)
	root.add_child(panel)
	var speak: Button = null
	for node in panel.find_children("*", "Button", true, false):
		if (node as Button).text == "Hold to speak":
			speak = node
	_check(speak != null and speak.disabled and not speak.tooltip_text.is_empty(), "ORACLE has a Hold to speak button, disabled with a reason when voice is not set up")
	var sent := [0]
	panel.question_sent.connect(func() -> void: sent[0] += 1)
	panel._on_voice_heard("how do I fix the power breakers")
	_check(sent[0] == 1, "a spoken question is sent exactly like a typed one (same checks, same cost)")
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
