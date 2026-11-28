class_name OracleVoice
extends RefCounted
## Reads ORACLE's answers and hints aloud with the computer's own text-to-speech voice
## (DisplayServer.tts_*: offline, no downloads; macOS and Windows have voices built in, Linux needs
## speech-dispatcher). Only the answer text is spoken, never the manual excerpts or the player's
## question. The text is spoken, not acted on: like the panel, this cannot change the game.
## If the computer has no voice, or the game runs headless, everything here quietly does nothing.

const LANGUAGE := "en"
const MAX_SPOKEN_CHARACTERS := 600   # long answers are cut at a sentence end (they are shown in full)
const RATE := 1.05                   # a little quicker than normal speech
const PITCH := 0.95                  # and a touch lower, for a calm station computer


## True when text-to-speech is switched on for the project and the computer has an English voice.
static func available() -> bool:
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return false
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	return not DisplayServer.tts_get_voices_for_language(LANGUAGE).is_empty()


## Speaks `text` (after speech_text cleans it), stopping anything still being said.
## `volume` is 0 to 100; at 0, or with no voice available, nothing is spoken. Returns true if spoken.
static func speak(text: String, volume: int) -> bool:
	var spoken := speech_text(text)
	if volume <= 0 or spoken.is_empty() or not available():
		return false
	DisplayServer.tts_stop()
	var voice: String = DisplayServer.tts_get_voices_for_language(LANGUAGE)[0]
	DisplayServer.tts_speak(spoken, voice, clampi(volume, 0, 100), PITCH, RATE)
	return true


## Stops speaking (when ORACLE is closed, or a new question is asked).
static func stop() -> void:
	if available() and DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()


## The words to say for an answer: manual source tags like [PWR-01] and symbols that sound odd
## read aloud are removed, units are spelled out, spaces are tidied and very long answers are cut at
## the end of a sentence. Pure function (tested headless).
static func speech_text(text: String) -> String:
	var spoken := text.strip_edges()
	var tags := RegEx.new()
	tags.compile("\\[[A-Za-z0-9_-]+\\]")
	spoken = tags.sub(spoken, "", true)
	spoken = spoken.replace("->", " then ").replace("=>", " then ").replace("·", ",")
	for symbol in ["*", "#", "_", "`", "|", "<", ">"]:
		spoken = spoken.replace(symbol, " ")
	var volts := RegEx.new()
	volts.compile("(\\d)\\s?V\\b")
	spoken = volts.sub(spoken, "$1 volts", true)
	var seconds := RegEx.new()
	seconds.compile("(\\d)\\s?s\\b")
	spoken = seconds.sub(spoken, "$1 seconds", true)
	var spaces := RegEx.new()
	spaces.compile("\\s+")
	spoken = spaces.sub(spoken, " ", true).strip_edges()
	var before_stop := RegEx.new()
	before_stop.compile("\\s+([.,!?;:])")
	spoken = before_stop.sub(spoken, "$1", true)
	if spoken.length() > MAX_SPOKEN_CHARACTERS:
		var cut := spoken.substr(0, MAX_SPOKEN_CHARACTERS)
		var end := maxi(cut.rfind(". "), maxi(cut.rfind("! "), cut.rfind("? ")))
		spoken = cut.substr(0, end + 1) if end > 0 else cut
	return spoken
