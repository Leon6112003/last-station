class_name RunStats
extends RefCounted
## The text of the Stats window. Pure display: it reads the save and changes nothing.


static func describe(save: SaveManager) -> String:
	if save.stats_shifts == 0:
		return "No shifts cleared yet.\nClear a shift and your totals and last shifts appear here."
	var shifts := save.stats_shifts
	var lines: Array[String] = [
		"Shifts cleared: %d" % shifts,
		"Mistakes: %d  (%.1f per shift)" % [save.stats_mistakes, float(save.stats_mistakes) / shifts],
		"Retries: %d     Hints: %d" % [save.stats_retries, save.stats_hints],
		"Average reserve left: %d s" % int(round(float(save.stats_reserve_left) / shifts)),
		"",
		"LAST %d SHIFTS (newest first)" % mini(shifts, Rules.HISTORY_MAX),
	]
	for i in range(save.history.size() - 1, -1, -1):
		var entry: Dictionary = save.history[i]
		lines.append("%s, shift %d: %d points, %d s left, %d mistakes" % [
			Rules.LEVEL_NAMES[int(entry["level"])], entry["shift"], entry["score"], entry["left"], entry["mistakes"]])
	return "\n".join(lines)
