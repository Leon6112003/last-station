class_name VoiceInput
extends Node
## Optional voice questions for ORACLE: hold the "Hold to speak" button, ask, release. The microphone
## is recorded only while the button is held; the recording is turned into text offline by whisper.cpp
## (installed separately, like Ollama) and the text is then treated exactly like a typed question
## (same length cap, same sanitising, same rules: speech can never change the game).
## Nothing is sent anywhere: the recording is a temporary file on this computer, deleted afterwards.
##
## Setup (see docs/OFFLINE_AI_SETUP.md): the whisper-cli program (macOS: brew install whisper-cpp)
## and an English model file such as ggml-tiny.en.bin in a "whisper" folder next to the game
## (or in the project folder when running from source). Without them the button is disabled.

signal heard(text: String)          ## the words that were understood
signal failed(message: String)      ## a short message for the player (not set up, nothing heard, ...)
signal state_changed(state: String) ## "listening", "working" or "idle"

const BUS_NAME := "VoiceRecord"
const SAMPLE_RATE := 16000          # what Whisper expects: 16 kHz, mono, 16-bit
const MAX_SECONDS := 10.0           # recording stops by itself after this long
const MIN_SECONDS := 0.4            # shorter than this is treated as a slip of the button
const WAV_PATH := "user://voice_question.wav"
const ENGINE_NAMES: Array[String] = ["whisper-cli", "whisper-cli.exe", "whisper-cpp", "main.exe"]
## The Windows whisper.cpp release zip unpacks into a "Release" folder, so that is searched too.
const ENGINE_SUBFOLDERS: Array[String] = ["", "Release", "bin"]
const SYSTEM_ENGINE_PATHS: Array[String] = ["/opt/homebrew/bin/whisper-cli", "/usr/local/bin/whisper-cli", "/usr/bin/whisper-cli"]
const MODEL_PREFERENCE: Array[String] = ["ggml-base.en.bin", "ggml-small.en.bin", "ggml-tiny.en.bin", "ggml-base.bin", "ggml-tiny.bin"]

var state: String = "idle"
var _mic: AudioStreamPlayer
var _record: AudioEffectRecord
var _listen_time: float = 0.0
var _thread: Thread
var _output: Array = []


# --- Finding the engine and the model --------------------------------------------------------

## Folders searched for whisper-cli and the model: "whisper" next to the game, in the project
## folder (running from source) and in the user data folder.
static func search_folders() -> Array[String]:
	var folders: Array[String] = []
	folders.append(OS.get_executable_path().get_base_dir().path_join("whisper"))
	var project := ProjectSettings.globalize_path("res://")
	if not project.is_empty():
		folders.append(project.path_join("whisper"))
	folders.append(ProjectSettings.globalize_path("user://").path_join("whisper"))
	return folders


## The first whisper-cli program found in `folders` (or in their Release / bin sub-folders), or "".
static func find_engine_in(folders: Array[String]) -> String:
	for folder in folders:
		for sub in ENGINE_SUBFOLDERS:
			for engine_name in ENGINE_NAMES:
				var path := (folder if sub.is_empty() else folder.path_join(sub)).path_join(engine_name)
				if FileAccess.file_exists(path):
					return path
	return ""


## The whisper-cli program, or "" if it is not installed.
static func find_engine() -> String:
	var found := find_engine_in(search_folders())
	if not found.is_empty():
		return found
	for path in SYSTEM_ENGINE_PATHS:
		if FileAccess.file_exists(path):
			return path
	return ""


## The model file (a better English model is preferred when several are there), or "".
static func find_model() -> String:
	for folder in search_folders():
		for model_name in MODEL_PREFERENCE:
			var path := folder.path_join(model_name)
			if FileAccess.file_exists(path):
				return path
	for folder in search_folders():
		var dir := DirAccess.open(folder)
		if dir != null:
			for file in dir.get_files():
				if file.begins_with("ggml-") and file.ends_with(".bin"):
					return folder.path_join(file)
	return ""


## True when voice questions can be used (engine and model found, and not a headless run).
static func available() -> bool:
	return DisplayServer.get_name() != "headless" and not find_engine().is_empty() and not find_model().is_empty()


## Why voice questions are unavailable, in plain words ("" when they are available).
static func setup_problem() -> String:
	if find_engine().is_empty():
		return "Voice is not set up: install whisper.cpp (see docs/OFFLINE_AI_SETUP.md)."
	if find_model().is_empty():
		return "Voice is not set up: put a Whisper model (for example ggml-tiny.en.bin) in the whisper folder."
	if DisplayServer.get_name() == "headless":
		return "Voice questions need the game window (there is no microphone here)."
	return ""


# --- Recording ---------------------------------------------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # ORACLE pauses the game; recording must still run


## Starts listening (the button is held down).
func start() -> void:
	if state != "idle":
		return
	if not available():
		failed.emit(setup_problem() if not setup_problem().is_empty() else "Voice questions do not work here.")
		return
	_ensure_recorder()
	_mic.play()
	_record.set_recording_active(true)
	_listen_time = 0.0
	_set_state("listening")


## Stops listening (the button is released) and starts turning the recording into text.
func stop() -> void:
	if state != "listening":
		return
	_record.set_recording_active(false)
	var recording := _record.get_recording()
	_mic.stop()
	if recording == null or _listen_time < MIN_SECONDS:
		_set_state("idle")
		failed.emit("Hold the button while you speak, then let go.")
		return
	var file := FileAccess.open(WAV_PATH, FileAccess.WRITE)
	if file == null:
		_set_state("idle")
		failed.emit("Could not save the recording.")
		return
	file.store_buffer(to_whisper_wav(recording))
	file.close()
	_set_state("working")
	var args := ["-m", find_model(), "-f", ProjectSettings.globalize_path(WAV_PATH), "-l", "en", "-nt", "-np"]
	_output = []
	_thread = Thread.new()
	_thread.start(_run_engine.bind(find_engine(), args))


## Cancels listening without sending anything (ORACLE closed while the button was held).
func cancel() -> void:
	if state == "listening":
		_record.set_recording_active(false)
		_mic.stop()
		_set_state("idle")


func _process(delta: float) -> void:
	if state == "listening":
		_listen_time += delta
		if _listen_time >= MAX_SECONDS:
			stop()
	elif state == "working" and _thread != null and not _thread.is_alive():
		var exit_code: int = _thread.wait_to_finish()
		_thread = null
		DirAccess.remove_absolute(ProjectSettings.globalize_path(WAV_PATH))
		_set_state("idle")
		var text := clean_transcript("\n".join(_output))
		if exit_code != 0:
			failed.emit("The speech engine did not work (error %d)." % exit_code)
		elif text.is_empty():
			failed.emit("I did not catch that. Hold the button and speak clearly.")
		else:
			heard.emit(text)


func _exit_tree() -> void:
	cancel()
	if _thread != null:
		_thread.wait_to_finish()   # the engine finishes in a second or two; never leave a thread running
		_thread = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(WAV_PATH))


## Runs whisper-cli on its own thread so the game never freezes. Returns its exit code.
func _run_engine(engine: String, args: Array) -> int:
	var lines: Array = []
	var code := OS.execute(engine, PackedStringArray(args), lines, false)
	_output = lines
	return code


func _set_state(new_state: String) -> void:
	state = new_state
	state_changed.emit(new_state)


## A silent audio bus that only records: the microphone plays into it, it is recorded, and its
## volume is turned right down so the player never hears themselves.
func _ensure_recorder() -> void:
	if _mic != null:
		return
	var bus := AudioServer.get_bus_index(BUS_NAME)
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS_NAME)
		AudioServer.add_bus_effect(bus, AudioEffectRecord.new())
		AudioServer.set_bus_volume_db(bus, -80.0)
	_record = AudioServer.get_bus_effect(bus, 0) as AudioEffectRecord
	_mic = AudioStreamPlayer.new()
	_mic.stream = AudioStreamMicrophone.new()
	_mic.bus = BUS_NAME
	_mic.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_mic)


# --- Pure helpers (tested headless) ------------------------------------------------------------

## The recording as a WAV file Whisper can read: 16 kHz, mono, 16-bit. The game records at the
## sound card's rate (often 44.1 or 48 kHz) in stereo, so the channels are averaged and the samples
## are picked at the new rate.
static func to_whisper_wav(recording: AudioStreamWAV) -> PackedByteArray:
	var data := recording.data
	var channels := 2 if recording.stereo else 1
	var frame_bytes := 2 * channels
	var frames := data.size() / frame_bytes
	var source_rate := float(recording.mix_rate)
	var out_frames := int(floor(float(frames) * SAMPLE_RATE / source_rate))
	var samples := PackedByteArray()
	samples.resize(out_frames * 2)
	for i in out_frames:
		var source := mini(int(float(i) * source_rate / SAMPLE_RATE), frames - 1)
		var total := 0
		for c in channels:
			total += data.decode_s16(source * frame_bytes + c * 2)
		samples.encode_s16(i * 2, clampi(total / channels, -32768, 32767))
	return wav_header(samples.size(), SAMPLE_RATE) + samples


## A standard 44-byte WAV header for mono 16-bit samples.
static func wav_header(data_bytes: int, rate: int) -> PackedByteArray:
	var header := PackedByteArray()
	header.resize(44)
	header.encode_u32(0, 0x46464952)          # "RIFF"
	header.encode_u32(4, 36 + data_bytes)
	header.encode_u32(8, 0x45564157)          # "WAVE"
	header.encode_u32(12, 0x20746d66)         # "fmt "
	header.encode_u32(16, 16)
	header.encode_u16(20, 1)                  # PCM
	header.encode_u16(22, 1)                  # mono
	header.encode_u32(24, rate)
	header.encode_u32(28, rate * 2)           # bytes per second
	header.encode_u16(32, 2)                  # bytes per frame
	header.encode_u16(34, 16)                 # bits per sample
	header.encode_u32(36, 0x61746164)         # "data"
	header.encode_u32(40, data_bytes)
	return header


## Whisper's text, tidied: one line, without its notes for non-speech such as [BLANK_AUDIO] or
## (wind blowing), and without stray leading dashes.
static func clean_transcript(raw: String) -> String:
	var notes := RegEx.new()
	notes.compile("\\[[^\\]]*\\]|\\([^)]*\\)|\\*[^*]*\\*")
	var text := notes.sub(raw, " ", true)
	var spaces := RegEx.new()
	spaces.compile("\\s+")
	text = spaces.sub(text, " ", true).strip_edges()
	while text.begins_with("-") or text.begins_with(">"):
		text = text.substr(1).strip_edges()
	return text
