extends SceneTree
## Per-level best scores, medals (achievements) and the F3 readout. All read-only extras:
## none of them may change a score or a rule.
## Run:  godot --headless --path . -s res://tests/test_extras.gd

const PATH := "user://test_extras_unit.cfg"

var _failures: int = 0


func _initialize() -> void:
	_remove(PATH)
	var save := SaveManager.new(PATH)

	# Per-level bests.
	_check(save.record_score(300, Rules.LEVEL_ENGINEER), "first Engineer score is a new overall best")
	_check(not save.record_score(200, Rules.LEVEL_ROOKIE), "a lower Rookie score is not an overall best")
	_check(save.best_for_level(Rules.LEVEL_ROOKIE)["score"] == 200, "Rookie keeps its own best (200)")
	_check(save.best_for_level(Rules.LEVEL_ENGINEER)["score"] == 300, "Engineer keeps its own best (300)")
	_check(save.best_for_level(Rules.LEVEL_SURVIVOR)["score"] == 0, "Survivor has no best yet")
	save.record_run(500, Rules.LEVEL_SURVIVOR)
	var reloaded := SaveManager.new(PATH)
	_check(reloaded.best_for_level(Rules.LEVEL_SURVIVOR)["run"] == 500, "per-level run best persists")
	_check(reloaded.best_score == 300, "overall best score persists")
	reloaded.clear_scores()
	var cleared := SaveManager.new(PATH)
	_check(cleared.best_for_level(Rules.LEVEL_ROOKIE)["score"] == 0 and cleared.best_run == 0, "clearing scores clears every level")

	# An old save with no per-level keys still loads.
	var old := ConfigFile.new()
	old.set_value(SaveManager.SECTION, "best_score", 123)
	old.save(PATH)
	var from_old := SaveManager.new(PATH)
	_check(from_old.best_score == 123 and from_old.best_for_level(Rules.LEVEL_ENGINEER)["score"] == 0, "an old save loads with empty level bests")

	# Medals.
	var perfect := {"mistakes": 0, "retries": 0, "hints": 0, "oracle_questions": 0, "spent": 100.0, "par": 180.0, "run_number": 1}
	var got := Achievements.earned(perfect, 0, Rules.LEVEL_ENGINEER)
	_check(got.size() == 3, "a perfect, fast shift earns flawless, silent and swift (got %d)" % got.size())
	var messy := {"mistakes": 2, "retries": 1, "hints": 1, "oracle_questions": 3, "spent": 300.0, "par": 180.0, "run_number": 5}
	var messy_got := Achievements.earned(messy, CrewLogs.count(), Rules.LEVEL_SURVIVOR)
	_check(messy_got.size() == 3, "a messy shift still earns archivist, marathon and survivor (got %d)" % messy_got.size())
	_check(Achievements.earned({}, 0, Rules.LEVEL_ENGINEER).size() == 2, "an empty result earns only the no-help medals")
	var fresh := save.unlock_achievements(got)
	_check(fresh.size() == 3, "unlocking returns the new medals")
	_check(save.unlock_achievements(got).is_empty(), "unlocking the same medals again returns nothing")
	var again := SaveManager.new(PATH)
	again.unlock_achievements(got)
	_check(SaveManager.new(PATH).achievements == again.achievements, "unlocked medals persist")
	_check(Achievements.describe(again.achievements).contains("[x]"), "the list marks unlocked medals")
	_check(Achievements.describe(0).contains("[ ]") and not Achievements.describe(0).contains("[x]"), "a fresh list has none ticked")
	_check(again.unlock_achievements([99, -1] as Array[int]).is_empty(), "out-of-range medal indexes are ignored")

	# Medals never touch the score.
	var before := ScoreManager.final_score(200.0, 1)
	Achievements.earned(perfect, 0, Rules.LEVEL_ENGINEER)
	_check(ScoreManager.final_score(200.0, 1) == before, "earning medals does not change the score formula")

	# F3 readout.
	var text := PerfOverlay.readout(59.6, 0.0123, 410, 2500)
	_check(text.contains("60 FPS") and text.contains("12.3 ms") and text.contains("draw calls 410"), "the readout formats fps, ms and draw calls")
	var overlay := PerfOverlay.create()
	_check(not overlay.visible, "the overlay starts hidden")
	overlay.toggle()
	_check(overlay.visible, "toggle shows the overlay")
	overlay.toggle()
	_check(not overlay.visible, "toggle hides it again")
	overlay.free()

	_remove(PATH)
	print("")
	if _failures == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILURE(S)" % _failures)
		quit(1)


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS  ", label)
	else:
		print("FAIL  ", label)
		_failures += 1
