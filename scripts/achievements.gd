class_name Achievements
extends RefCounted
## Medals earned for how a shift went. Pure functions: they only READ a finished shift's result
## and never change the score, the reserve or any rule. Unlocked medals are kept in the save file
## as a bit mask (bit n = the medal at index n of LIST), so new medals can be appended safely.

const LIST: Array[Dictionary] = [
	{"id": "flawless", "name": "Flawless", "text": "Clear a shift with no mistakes, no retries and no hints."},
	{"id": "silent", "name": "Silent Shift", "text": "Clear a shift without asking ORACLE or using a hint."},
	{"id": "swift", "name": "Swift Hands", "text": "Clear a shift using no more than half of its reserve."},
	{"id": "archivist", "name": "Archivist", "text": "Read every crew log in the Cryo Bay (then clear a shift)."},
	{"id": "marathon", "name": "Marathon", "text": "Clear shift %d of one run." % Rules.ACH_MARATHON_SHIFT},
	{"id": "survivor", "name": "Survivor Clear", "text": "Clear a shift on the Survivor level."},
	{"id": "clean_air", "name": "Clean Air", "text": "Clear a shift without losing any reserve to gas, sparks or gravity."},
	{"id": "close_call", "name": "Close Call", "text": "Clear a shift with less than %d seconds of reserve left." % Rules.ACH_CLOSE_CALL_SECONDS},
	{"id": "hardcore", "name": "Hardcore Clear", "text": "Clear a shift with the Hardcore extra switched on."},
	{"id": "speedrun", "name": "Speedrun Clear", "text": "Clear a shift under par with the Speedrun extra switched on."},
]


static func count() -> int:
	return LIST.size()


static func all_mask() -> int:
	return (1 << LIST.size()) - 1


## The indexes of the medals earned by one cleared shift. `result` is the dictionary the game
## manager builds when a shift is won; `logs_read` is how many crew logs the player has read.
static func earned(result: Dictionary, logs_read: int, level: int, mods: int = 0) -> Array[int]:
	var mistakes := int(result.get("mistakes", 0))
	var retries := int(result.get("retries", 0))
	var hints := int(result.get("hints", 0))
	var questions := int(result.get("oracle_questions", 0))
	var spent := float(result.get("spent", 0.0))
	var par := float(result.get("par", -1.0))
	var run_number := int(result.get("run_number", 1))
	var got: Array[int] = []
	if mistakes == 0 and retries == 0 and hints == 0:
		got.append(_index("flawless"))
	if questions == 0 and hints == 0:
		got.append(_index("silent"))
	if par > 0.0 and spent <= par:
		got.append(_index("swift"))
	if logs_read >= CrewLogs.count():
		got.append(_index("archivist"))
	if run_number >= Rules.ACH_MARATHON_SHIFT:
		got.append(_index("marathon"))
	if level == Rules.LEVEL_SURVIVOR:
		got.append(_index("survivor"))
	# Only judged when the result carries the number (an older or partial result never earns these).
	if result.has("hazard_seconds") and float(result["hazard_seconds"]) <= 0.0:
		got.append(_index("clean_air"))
	if result.has("reserve_remaining") and float(result["reserve_remaining"]) < float(Rules.ACH_CLOSE_CALL_SECONDS):
		got.append(_index("close_call"))
	if mods & Rules.MOD_HARDCORE != 0:
		got.append(_index("hardcore"))
	if mods & Rules.MOD_SPEEDRUN != 0 and par > 0.0 and spent <= par:
		got.append(_index("speedrun"))
	return got


static func _index(id: String) -> int:
	for i in LIST.size():
		if LIST[i]["id"] == id:
			return i
	return -1


## The list shown in the Achievements window: a tick or a dash, the name and what it needs.
static func describe(unlocked_mask: int) -> String:
	var lines: Array[String] = []
	for i in LIST.size():
		var done := unlocked_mask & (1 << i) != 0
		lines.append("%s  %s\n      %s" % ["[x]" if done else "[ ]", LIST[i]["name"], LIST[i]["text"]])
	return "\n\n".join(lines)
