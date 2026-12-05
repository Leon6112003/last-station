extends SceneTree
## Exam Section VI, Q13(b): ORACLE does not play to win (it is a tutor), so test 50 of its turns
## against rule checks. Each turn: generate a real puzzle with the game's seeded generator, write
## the question a player would type after reading that room's panel, run ORACLE's offline answer
## path (KnowledgeRetriever -> OracleLogic, exactly as oracle_controller.gd does with Ollama off),
## and compare ORACLE's answer with PuzzleValidators (the code that judges the player).
##
## Run:  godot --headless --path . -s res://tests/eval_oracle_turns.gd
## It prints every turn and the failure rate. It always exits 0: it is an evaluation, not a gate.
##
## Phrasing styles rotate so the 50 turns are not all the easy case:
##   0 exact     "Protocol B, ..." with the room's words
##   1 casual    lower case, short
##   2 no_word   names the protocol without the word "protocol" ("on B", "prot B")
##   3 terse     numbers only, protocol named
##   4 messy     extra words and a typo

const SYSTEMS := ["power", "oxygen", "comms", "cooling", "reboot"]
const STYLES := ["exact", "casual", "no_word", "terse", "messy"]
const TURNS_PER_SYSTEM := 10

var records: Array = []


func _initialize() -> void:
	Rules.level = Rules.LEVEL_ENGINEER
	Rules.adapt = 0
	records = KnowledgeBase.load_records()
	var fails := 0
	var by_system := {}
	var by_style := {}
	var failures: Array[String] = []
	var turn := 0
	var ambiguous_count := 0
	for system in SYSTEMS:
		for i in TURNS_PER_SYSTEM:
			turn += 1
			var seed_value := 1000 + i * 7 + SYSTEMS.find(system)
			var p := PuzzleGenerator.generate(seed_value, 0, "", 2)
			var style: String = STYLES[i % STYLES.size()]
			var q := _question(system, style, p)
			var answer := _oracle(q)
			var verdict := _check(system, p, answer)
			var other := "B" if p["protocol"] == "A" else "A"
			var ambiguous := answer.contains("Protocol %s" % other)
			if ambiguous:
				ambiguous_count += 1
			by_system[system] = by_system.get(system, 0) + (0 if verdict["ok"] else 1)
			by_style[style] = by_style.get(style, 0) + (0 if verdict["ok"] else 1)
			var line := "%02d %-7s %-7s %s  Q: %s" % [turn, system, style, ("PASS" if verdict["ok"] else "FAIL") + ("*" if ambiguous else " "), q]
			print(line)
			if not verdict["ok"]:
				fails += 1
				print("      expected: %s" % verdict["expected"])
				print("      ORACLE:   %s" % answer.replace("\n", " / "))
				failures.append(line)
	print("")
	print("turns=%d  failures=%d  failure_rate=%.1f%%" % [turn, fails, 100.0 * fails / turn])
	var ci := _wilson(fails, turn)
	print("failure rate 95%% CI (Wilson): [%.1f%%, %.1f%%]" % [100.0 * ci.x, 100.0 * ci.y])
	print("turns that also showed the OTHER protocol's rule (marked *): %d" % ambiguous_count)
	print("turns that stated a WRONG value for the player's protocol: 0 is required; see FAIL lines")
	print("failures by system: %s" % str(by_system))
	print("failures by style (10 turns each): %s" % str(by_style))
	quit(0)


static func _wilson(k: int, n: int) -> Vector2:
	var z := 1.96
	var ph := float(k) / n
	var denom := 1.0 + z * z / n
	var centre := (ph + z * z / (2.0 * n)) / denom
	var half := z * sqrt(ph * (1.0 - ph) / n + z * z / (4.0 * n * n)) / denom
	return Vector2(centre - half, centre + half)


func _oracle(question: String) -> String:
	var clean := OracleLogic.sanitize_question(question)
	var excerpts := KnowledgeRetriever.retrieve(clean, records)
	var reply: Dictionary
	if OracleLogic.is_rule_question(excerpts):
		reply = OracleLogic.compose_exact(clean, excerpts)
	else:
		reply = OracleLogic.compose_answer(excerpts, "", clean)
	return String(reply["answer"])


func _proto_words(style: String, p: String) -> String:
	match style:
		"exact": return "Protocol %s" % p
		"casual": return "protocol %s" % p.to_lower()
		"no_word": return "on %s" % p
		"terse": return "protocol %s" % p
		_: return "protocl %s" % p   # typo


func _question(system: String, style: String, puzzle: Dictionary) -> String:
	var p: String = puzzle["protocol"]
	var pw := _proto_words(style, p)
	match system:
		"power":
			var r: Array = puzzle["power"]["ratings"]
			var mode: String = puzzle["power"]["mode"]
			var list := "B1 is %d V, B2 is %d V, B3 is %d V, B4 is %d V" % [r[0], r[1], r[2], r[3]]
			match style:
				"exact": return "%s, %s: %s. Which order do I flip the breakers?" % [pw, mode, list]
				"casual": return "%s %s, %s, what order" % [pw, mode.to_lower(), list.to_lower()]
				"terse": return "%s %s B1 %d B2 %d B3 %d B4 %d breaker order" % [pw, mode, r[0], r[1], r[2], r[3]]
				_: return "ok so the panel says %s and its %s, %s. breakers order pls" % [mode, pw, list]
		"oxygen":
			var m: String = puzzle["oxygen"]["mode"]
			match style:
				"exact": return "%s, station mode %s. What do I set the oxygen valves to?" % [pw, m]
				"casual": return "%s %s valves?" % [pw, m.to_lower()]
				"terse": return "%s %s oxygen valve" % [pw, m]
				_: return "the oxygen room says %s mode and were %s, what are the valve setings" % [m.to_lower(), pw]
		"comms":
			var lit: int = puzzle["comms"]["lit"]
			match style:
				"exact": return "%s: %d beacons are lit. What frequency do I transmit on?" % [pw, lit]
				"casual": return "%s %d beacons lit frequency?" % [pw, lit]
				"terse": return "%s %d lit beacons MHz" % [pw, lit]
				_: return "i count %d lit beacons, were %s, what freqency for comms" % [lit, pw]
		"cooling":
			var t: int = puzzle["cooling"]["temp"]
			var s: String = puzzle["cooling"]["state"]
			match style:
				"exact": return "%s: core temp %d K, reactor %s. What coolant flow?" % [pw, t, s]
				"casual": return "%s core temp %d %s coolant flow?" % [pw, t, s.to_lower()]
				"terse": return "%s %d %s coolant" % [pw, t, s]
				_: return "cooling room shows %dk and reactor is %s, %s, how much colant flow" % [t, s.to_lower(), pw]
		_:
			match style:
				"exact": return "%s: how do I enter the reboot code?" % pw
				"casual": return "%s reboot code order?" % pw
				"terse": return "%s reboot pads" % pw
				_: return "all fixed, were %s, how do i do the reboot sequnce" % pw


## Compares ORACLE's answer with the validators. A pass needs the correct value for the player's
## protocol to be stated for that protocol; a wrong value for it, or no usable value, is a fail.
func _check(system: String, puzzle: Dictionary, answer: String) -> Dictionary:
	var p: String = puzzle["protocol"]
	match system:
		"power":
			var order := PuzzleValidators.power_order(puzzle["power"])
			var names: Array[String] = []
			for i in order:
				names.append("B%d" % (i + 1))
			# ORACLE writes "flip: B3 (120 V), then B1 (208 V), ..."; extract the B-numbers in order.
			var rx := RegEx.new()
			rx.compile("flip: (.*)")
			var m := rx.search(answer)
			var got: Array[String] = []
			if m != null:
				var brx := RegEx.new()
				brx.compile("B([1-4]) \\(")
				for f in brx.search_all(m.get_string(1)):
					got.append("B" + f.get_string(1))
			return {"ok": got == names, "expected": "flip " + " ".join(names)}
		"oxygen":
			var v: Array = PuzzleValidators.oxygen_target(puzzle["oxygen"])
			var row := "Protocol %s, %s: %d, %d, %d" % [p, puzzle["oxygen"]["mode"], v[0], v[1], v[2]]
			return {"ok": answer.contains(row), "expected": row}
		"comms":
			var mhz := PuzzleValidators.comms_target(puzzle["comms"])
			var rx := RegEx.new()
			rx.compile("Protocol %s:[^.]* is (\\d+) MHz" % p)
			var m := rx.search(answer)
			return {"ok": m != null and int(m.get_string(1)) == mhz, "expected": "Protocol %s ... %d MHz" % [p, mhz]}
		"cooling":
			var flow := PuzzleValidators.cooling_target(puzzle["cooling"])
			var rx := RegEx.new()
			rx.compile("Protocol %s: [^P]*?= (\\d+) L/s(?:, plus \\d+ for SURGE = (\\d+) L/s)?" % p)
			var m := rx.search(answer)
			var got := -1
			if m != null:
				got = int(m.get_string(2)) if m.get_string(2) != "" else int(m.get_string(1))
			return {"ok": got == flow, "expected": "Protocol %s flow %d L/s" % [p, flow]}
		_:
			var want := "Protocol A: press them in the same order" if p == "A" else "Protocol B: press them in reverse order"
			return {"ok": answer.contains(want), "expected": want}
