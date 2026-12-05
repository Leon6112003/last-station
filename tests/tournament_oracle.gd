extends SceneTree
## Exam Section VI, Q13(b): a tournament between three versions of ORACLE's answer logic, judged by the
## game's own validators (PuzzleValidators), with win rates, 95% confidence intervals and Elo ratings.
##
## Run:  godot --headless --path . -s res://tests/tournament_oracle.gd
##
## Players (all offline, deterministic, no game code is changed):
##   baseline  "Manual mode": quotes the best manual sentences, never computes (OracleLogic.compose_answer)
##   v1        ORACLE as shipped: exact rule answers computed in code (OracleLogic.compose_exact)
##   v2        v1 + question normalisation: "on B", "protocl A", "prot b" are rewritten to "protocol X"
##             before the same path runs. This is a proposed fix; it lives only in this test.
## A "game" = one player question, both players answer, the validators judge:
##   1.0 point  correct value for the player's protocol, and the other protocol's rule not shown
##   0.5 point  correct value, but the other protocol's rule is shown too (the player must choose)
##   0   point  no usable value, or a wrong one
## Higher points wins; equal points is a draw. 120 questions x 3 pairings = 360 games.
## Elo: start 1500, K = 16, games in random order; averaged over 200 shuffles (Elo depends on order).

const SYSTEMS := ["power", "oxygen", "comms", "cooling", "reboot"]
const STYLES := ["exact", "casual", "no_word", "terse", "messy"]
const QUESTIONS_PER_SYSTEM := 24
const PLAYERS := ["baseline", "v1", "v2"]
const ELO_K := 16.0
const ELO_START := 1500.0
const SHUFFLES := 200
const SEED := 20261203

var records: Array = []
var norm_word := RegEx.new()
var norm_on := RegEx.new()


func _initialize() -> void:
	Rules.level = Rules.LEVEL_ENGINEER
	Rules.adapt = 0
	records = KnowledgeBase.load_records()
	norm_word.compile("(?i)\\bprot(?:ocol|ocl|cool|o)?\\s*([ab])\\b")
	norm_on.compile("(?i)\\bon\\s+([ab])(?=\\s*[,.?!]|\\s*$)")

	# ---- answer every question with every player
	var questions := []
	for system in SYSTEMS:
		for i in QUESTIONS_PER_SYSTEM:
			var seed_value := 7000 + i * 13 + SYSTEMS.find(system)
			var p := PuzzleGenerator.generate(seed_value, 0, "", 2)
			var style: String = STYLES[i % STYLES.size()]
			var q := _question(system, style, p)
			var row := {"system": system, "style": style, "q": q, "puzzle": p, "points": {}, "answers": {}}
			for player in PLAYERS:
				var a := _answer(player, q)
				row["answers"][player] = a
				row["points"][player] = _points(system, p, a)
			questions.append(row)

	print("ORACLE tournament  questions=%d  pairings=3  games=%d  seed=%d  Godot %s" % [
		questions.size(), questions.size() * 3, SEED, Engine.get_version_info()["string"]])
	print("")
	print("== Accuracy per player (a question counts as solved at >= 0.5 points) ==")
	print("player    solved  95% CI           clean (1.0)  mean points")
	for player in PLAYERS:
		var solved := 0
		var clean := 0
		var pts := 0.0
		for row in questions:
			var x: float = row["points"][player]
			pts += x
			solved += 1 if x >= 0.5 else 0
			clean += 1 if x >= 1.0 else 0
		var ci := _wilson(solved, questions.size())
		print("%-9s %3d/%d  [%.3f, %.3f]   %3d/%d      %.3f" % [player, solved, questions.size(), ci.x, ci.y, clean, questions.size(), pts / questions.size()])

	# ---- games
	var games := []
	var pairs := [["v1", "baseline"], ["v2", "baseline"], ["v2", "v1"]]
	print("")
	print("== Head to head (score = (wins + 0.5 draws) / games) ==")
	print("pairing           W    D    L    score  95% CI")
	for pair in pairs:
		var w := 0
		var d := 0
		var l := 0
		for row in questions:
			var a: float = row["points"][pair[0]]
			var b: float = row["points"][pair[1]]
			var result := 1.0 if a > b else (0.0 if a < b else 0.5)
			games.append({"a": pair[0], "b": pair[1], "score": result})
			if result == 1.0: w += 1
			elif result == 0.0: l += 1
			else: d += 1
		var n := w + d + l
		var score := (w + 0.5 * d) / n
		var ci := _wilson_score(score, n)
		print("%-4s vs %-9s  %3d  %3d  %3d    %.3f  [%.3f, %.3f]" % [pair[0], pair[1], w, d, l, score, ci.x, ci.y])

	# ---- Elo, averaged over shuffled game orders
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var sums := {}
	var sq := {}
	for player in PLAYERS:
		sums[player] = 0.0
		sq[player] = 0.0
	for s in SHUFFLES:
		var order := games.duplicate()
		for i in range(order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = order[i]
			order[i] = order[j]
			order[j] = t
		var r := {}
		for player in PLAYERS:
			r[player] = ELO_START
		for g in order:
			var expected := 1.0 / (1.0 + pow(10.0, (r[g["b"]] - r[g["a"]]) / 400.0))
			r[g["a"]] += ELO_K * (g["score"] - expected)
			r[g["b"]] -= ELO_K * (g["score"] - expected)
		for player in PLAYERS:
			sums[player] += r[player]
			sq[player] += r[player] * r[player]
	print("")
	print("== Elo (start 1500, K=16, mean +/- sd over %d shuffled orders) ==" % SHUFFLES)
	for player in PLAYERS:
		var mean: float = sums[player] / SHUFFLES
		var sd := sqrt(maxf(0.0, sq[player] / SHUFFLES - mean * mean))
		print("%-9s %.0f +/- %.0f" % [player, mean, sd])

	# ---- results by phrasing style
	print("")
	print("== Solved by phrasing style ==")
	for style in STYLES:
		var line := "%-8s" % style
		for player in PLAYERS:
			var k := 0
			var n := 0
			for row in questions:
				if row["style"] == style:
					n += 1
					k += 1 if float(row["points"][player]) >= 0.5 else 0
			line += "  %s %d/%d" % [player, k, n]
		print(line)

	# ---- games the shipped ORACLE (v1) played badly
	print("")
	print("== Games where v1 (shipped) scored 0 ==")
	var bad := 0
	for row in questions:
		if float(row["points"]["v1"]) == 0.0:
			bad += 1
			if bad <= 2:
				print("- [%s/%s] Q: %s" % [row["system"], row["style"], row["q"]])
				print("    expected: %s" % _check(row["system"], row["puzzle"], row["answers"]["v1"])["expected"])
				print("    v1: %s" % String(row["answers"]["v1"]).replace("\n", " / ").left(260))
	print("total: %d of %d questions" % [bad, questions.size()])

	# ---- held-out phrasings: written AFTER v2's fix, never used to design it
	var held := ["using protocol-%s", "%s protocol", "Protocol: %s", "proto %s", "the screen shows %s"]
	print("")
	print("== Held-out phrasings (not seen when v2's fix was written): solved per player ==")
	var hk := {}
	for player in PLAYERS:
		hk[player] = 0
	var hn := 0
	for system in SYSTEMS:
		for i in held.size():
			var p := PuzzleGenerator.generate(9100 + i * 17 + SYSTEMS.find(system), 0, "", 2)
			var pw: String = held[i] % p["protocol"]
			var q := _question_with(system, pw, p)
			hn += 1
			for player in PLAYERS:
				hk[player] += 1 if _points(system, p, _answer(player, q)) >= 0.5 else 0
	for player in PLAYERS:
		var ci := _wilson(hk[player], hn)
		print("%-9s %d/%d  [%.3f, %.3f]" % [player, hk[player], hn, ci.x, ci.y])

	# ---- one game the best player still played badly (or lost)
	print("")
	print("== Games where v2 did not score full points ==")
	var shown := 0
	for row in questions:
		if float(row["points"]["v2"]) < 1.0:
			shown += 1
			if shown <= 3:
				print("- [%s/%s] Q: %s" % [row["system"], row["style"], row["q"]])
				print("    expected: %s" % _check(row["system"], row["puzzle"], row["answers"]["v2"])["expected"])
				print("    v2 (%.1f pt): %s" % [row["points"]["v2"], String(row["answers"]["v2"]).replace("\n", " / ").left(260)])
	print("total: %d of %d questions" % [shown, questions.size()])

	# ---- the normalisation must not invent a protocol in ordinary sentences
	print("")
	print("== v2 normalisation false-positive check ==")
	var plain := ["the label on a panel says DAY", "what happens on a wrong breaker", "is there a manual on a reboot?",
		"I tripped on a cable, what now", "how do I put a value on a valve", "click on a pad then wait",
		"protect the reactor how", "what is prototype mode", "on board what is the reserve", "turn on all valves"]
	var fp := 0
	for s in plain:
		var n := _normalise(s)
		if n != s:
			fp += 1
			print("  CHANGED: '%s' -> '%s'" % [s, n])
	print("ordinary sentences changed: %d of %d" % [fp, plain.size()])
	quit(0)


func _normalise(q: String) -> String:
	var out := norm_word.sub(q, "protocol $1", true)
	out = norm_on.sub(out, "protocol $1", true)
	return out


func _answer(player: String, question: String) -> String:
	var clean := OracleLogic.sanitize_question(question)
	if player == "v2":
		clean = _normalise(clean)
	var excerpts := KnowledgeRetriever.retrieve(clean, records)
	var reply: Dictionary
	if player != "baseline" and OracleLogic.is_rule_question(excerpts):
		reply = OracleLogic.compose_exact(clean, excerpts)
	else:
		reply = OracleLogic.compose_answer(excerpts, "", clean)
	return String(reply["answer"])


func _points(system: String, puzzle: Dictionary, answer: String) -> float:
	if not _check(system, puzzle, answer)["ok"]:
		return 0.0
	var other := "B" if puzzle["protocol"] == "A" else "A"
	return 0.5 if answer.contains("Protocol %s" % other) else 1.0


static func _wilson(k: int, n: int) -> Vector2:
	return _wilson_score(float(k) / n, n)


static func _wilson_score(ph: float, n: int) -> Vector2:
	var z := 1.96
	var denom := 1.0 + z * z / n
	var centre := (ph + z * z / (2.0 * n)) / denom
	var half := z * sqrt(ph * (1.0 - ph) / n + z * z / (4.0 * n * n)) / denom
	return Vector2(centre - half, centre + half)


# ---- question writing and judging: same as tests/eval_oracle_turns.gd ----

## A question in the "exact" template, with any protocol wording.
func _question_with(system: String, pw: String, puzzle: Dictionary) -> String:
	var q := _question(system, "exact", puzzle)
	return q.replace("Protocol %s" % puzzle["protocol"], pw)


func _proto_words(style: String, p: String) -> String:
	match style:
		"exact": return "Protocol %s" % p
		"casual": return "protocol %s" % p.to_lower()
		"no_word": return "on %s" % p
		"terse": return "protocol %s" % p
		_: return "protocl %s" % p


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


func _check(system: String, puzzle: Dictionary, answer: String) -> Dictionary:
	var p: String = puzzle["protocol"]
	match system:
		"power":
			var order := PuzzleValidators.power_order(puzzle["power"])
			var names: Array[String] = []
			for i in order:
				names.append("B%d" % (i + 1))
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
