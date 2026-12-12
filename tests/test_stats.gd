extends SceneTree
## The four extra medals, the stats / history record and the "keep my best scores" option.
## All read-only extras: none of them changes a score or a rule.
## Run:  godot --headless --path . -s res://tests/test_stats.gd

const PATH := "user://test_stats_unit.cfg"

var _failures: int = 0


func _initialize() -> void:
	_remove(PATH)

	# --- extra medals ---
	var clean := {"hazard_seconds": 0.0, "reserve_remaining": 100, "spent": 200.0, "par": 180.0, "run_number": 1}
	var got := Achievements.earned(clean, 0, Rules.LEVEL_ENGINEER)
	_check(got.has(_idx("clean_air")), "no hazard time earns Clean Air")
	_check(not got.has(_idx("close_call")), "100 s left is not a Close Call")
	var hit := {"hazard_seconds": 12.0, "reserve_remaining": 10}
	var hit_got := Achievements.earned(hit, 0, Rules.LEVEL_ENGINEER)
	_check(not hit_got.has(_idx("clean_air")), "hazard time means no Clean Air")
	_check(hit_got.has(_idx("close_call")), "under 15 s left earns Close Call")
	_check(not Achievements.earned({"reserve_remaining": 15}, 0, 1).has(_idx("close_call")), "exactly 15 s left is not a Close Call")
	_check(not Achievements.earned({}, 0, 1).has(_idx("clean_air")) and not Achievements.earned({}, 0, 1).has(_idx("close_call")), "a result without the numbers earns neither")
	_check(Achievements.earned({}, 0, 1, Rules.MOD_HARDCORE).has(_idx("hardcore")), "Hardcore on earns Hardcore Clear")
	_check(not Achievements.earned({}, 0, 1, Rules.MOD_BLACKOUT).has(_idx("hardcore")), "other extras do not")
	var fast := {"spent": 100.0, "par": 180.0}
	_check(Achievements.earned(fast, 0, 1, Rules.MOD_SPEEDRUN).has(_idx("speedrun")), "Speedrun on and under par earns Speedrun Clear")
	_check(not Achievements.earned({"spent": 200.0, "par": 180.0}, 0, 1, Rules.MOD_SPEEDRUN).has(_idx("speedrun")), "Speedrun on but over par does not")
	_check(not Achievements.earned(fast, 0, 1).has(_idx("speedrun")), "under par without Speedrun on does not")
	_check(Achievements.count() == 10, "there are ten medals (got %d)" % Achievements.count())

	# A save from before the extra medals keeps its unlocked bits and still loads.
	var old := ConfigFile.new()
	old.set_value(SaveManager.SECTION, "achievements", 0b111111)
	old.save(PATH)
	var from_old := SaveManager.new(PATH)
	_check(from_old.achievements == 0b111111, "the six old medal bits are kept")
	_check(from_old.stats_shifts == 0 and from_old.history.is_empty() and not from_old.keep_scores, "an old save has empty stats, no history and keep_scores off")
	_remove(PATH)

	# --- stats and history ---
	var save := SaveManager.new(PATH)
	_check(RunStats.describe(save).begins_with("No shifts cleared yet"), "an empty save says no shifts yet")
	save.record_shift({"mistakes": 2, "retries": 1, "hints": 1, "reserve_remaining": 120, "final": 400, "run_number": 1}, Rules.LEVEL_ENGINEER)
	save.record_shift({"mistakes": 0, "retries": 0, "hints": 0, "reserve_remaining": 80, "final": 350, "run_number": 2}, Rules.LEVEL_ENGINEER)
	_check(save.stats_shifts == 2 and save.stats_mistakes == 2 and save.stats_retries == 1 and save.stats_hints == 1, "totals add up")
	_check(save.stats_reserve_left == 200, "reserve left adds up (200)")
	var text := RunStats.describe(save)
	_check(text.contains("Shifts cleared: 2") and text.contains("Average reserve left: 100 s"), "the stats text shows the count and the average")
	_check(text.find("shift 2") < text.find("shift 1"), "the newest shift is listed first")
	var back := SaveManager.new(PATH)
	_check(back.stats_shifts == 2 and back.history.size() == 2, "stats and history persist")
	for i in 15:
		back.record_shift({"final": 100 + i, "run_number": i + 1}, Rules.LEVEL_ROOKIE)
	_check(back.history.size() == Rules.HISTORY_MAX, "history keeps only the last %d" % Rules.HISTORY_MAX)
	_check(back.stats_shifts == 17, "the lifetime count is not capped")
	_check(int(back.history[back.history.size() - 1]["score"]) == 114, "the newest entry is last")
	_check(SaveManager.new(PATH).history.size() == Rules.HISTORY_MAX, "the capped history persists")
	back.clear_stats()
	var cleared := SaveManager.new(PATH)
	_check(cleared.stats_shifts == 0 and cleared.history.is_empty(), "Reset stats empties the totals and the history")

	# Damaged history never crashes and is repaired.
	var bad := ConfigFile.new()
	bad.set_value(SaveManager.SECTION, "history", [1, "x", {"level": 99, "shift": -4, "score": -5}, {}])
	bad.set_value(SaveManager.SECTION, "stats_shifts", -3)
	bad.save(PATH)
	var fixed := SaveManager.new(PATH)
	_check(fixed.history.size() == 2 and int(fixed.history[0]["level"]) == Rules.LEVEL_SURVIVOR and int(fixed.history[0]["shift"]) == 1 and int(fixed.history[0]["score"]) == 0, "a damaged history keeps only repaired dictionaries")
	_check(fixed.stats_shifts == 0, "a negative saved total becomes 0")
	bad.set_value(SaveManager.SECTION, "history", "not an array")
	bad.save(PATH)
	_check(SaveManager.new(PATH).history.is_empty(), "a history that is not a list is ignored")

	# Stats never touch the score.
	var before := ScoreManager.final_score(200.0, 1)
	save.record_shift({"final": 999}, 1)
	_check(ScoreManager.final_score(200.0, 1) == before, "recording stats does not change the score formula")

	# --- keep my best scores ---
	var keep := SaveManager.new(PATH)
	keep.clear_stats()
	_check(not keep.keep_scores, "keep_scores is off by default")
	keep.keep_scores = true
	keep.save_settings()
	keep.record_score(300, Rules.LEVEL_ENGINEER)
	_check(SaveManager.new(PATH).keep_scores, "keep_scores is saved")
	var main_script: String = FileAccess.get_file_as_string("res://scripts/main.gd")
	_check(main_script.contains("not save.keep_scores"), "quitting only forgets the scores when keep_scores is off")

	_remove(PATH)
	print("")
	if _failures == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILURE(S)" % _failures)
		quit(1)


func _idx(id: String) -> int:
	for i in Achievements.LIST.size():
		if Achievements.LIST[i]["id"] == id:
			return i
	return -1


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS  ", label)
	else:
		print("FAIL  ", label)
		_failures += 1
