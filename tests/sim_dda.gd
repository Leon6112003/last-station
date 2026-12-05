extends SceneTree
## Exam Section VI, Q14: simulated players against the game's adaptive difficulty.
## Uses the game's own Rules, AdaptiveDifficulty (v1, shipped), DdaStaircase (v2, proposed) and
## ScoreManager, so the rules are the real ones. Only the PLAYER is modelled.
##
## Run:  godot --headless --path . -s res://tests/sim_dda.gd
##
## Player model (one attempt at one shift), all in reserve seconds:
##   spent = solve time + mistakes x penalty + ORACLE questions x cost + hazard losses + reboot code
##   solve time ~ Normal(base x (1 - learn)^(shift - 1), sd)   (players get a little faster)
##   mistakes   ~ Poisson(lambda); each costs the confirm penalty (10 s) or, 1 in 4, the surge penalty (15 s)
##   hazards    ~ Normal(haz + haz_grow x growth, 30%)
## If spent >= the shift's reserve the attempt fails and the player retries the same shift.
## The profiles are ASSUMPTIONS for a struggling, a typical and a skilled player, not measured data.
##
## Controllers: "off" = fixed curve (360 s, -45 s per shift, floor 180 s); "v1" = shipped
## AdaptiveDifficulty; "v2" = proposed DdaStaircase.
## Strategies:  "honest"; "sandbag" = win slowly on purpose (idle to 85% of the reserve until the
## adaptation is at its easiest, then to 42%); "farm" = fail shift 1 on purpose 8 times, then honest.

const RUNS := 300
const SHIFTS := 10
const MAX_RETRIES := 6       # an honest player who fails 6 times in a row on one shift gives up
const FARM_FAILS := 8
const SEED := 20261203

const PROFILES := {
	"weak":    {"base": 270.0, "sd": 45.0, "lambda": 3.0, "questions": 4, "haz": 20.0, "haz_grow": 6.0, "learn": 0.03},
	"average": {"base": 190.0, "sd": 35.0, "lambda": 1.5, "questions": 2, "haz": 12.0, "haz_grow": 4.0, "learn": 0.03},
	"strong":  {"base": 120.0, "sd": 20.0, "lambda": 0.5, "questions": 0, "haz": 5.0,  "haz_grow": 2.0, "learn": 0.02},
}

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	Rules.level = Rules.LEVEL_ENGINEER
	Rules.mods = 0
	print("DDA simulation  runs=%d  shifts/run=%d  seed=%d  level=Engineer  Godot %s" % [RUNS, SHIFTS, SEED, Engine.get_version_info()["string"]])
	print("win = an attempt that clears the shift; 95% CI = Wilson; run_total = mean points per run")
	print("")
	print("== Q14(a) honest players ==")
	print("player   ctrl hardcore  attempts  win_rate  95% CI           shifts  run_total")
	for name in ["weak", "average", "strong"]:
		for ctrl in ["off", "v1", "v2"]:
			for hardcore in [false, true]:
				_print_row(name, ctrl, hardcore, "honest", false, _simulate(PROFILES[name], ctrl, hardcore, "honest", false))
	print("")
	print("Per-shift trace, no hardcore (mean over runs): S<n>: reserve / win rate")
	for name in ["weak", "strong"]:
		for ctrl in ["v1", "v2"]:
			_print_trace("%s %s" % [name, ctrl], _simulate(PROFILES[name], ctrl, false, "honest", false))
	print("")
	print("== Q14(b) gaming the system (strong player, no hardcore) ==")
	print("player   ctrl strategy  fair_score  attempts  win_rate  shifts  run_total")
	for ctrl in ["v1", "v2"]:
		for fair in [false, true]:
			for strategy in ["honest", "sandbag", "farm"]:
				var r := _simulate(PROFILES["strong"], ctrl, false, strategy, fair)
				print("%-8s %-4s %-9s %-11s %-9d %-9.3f %-7.2f %.0f" % ["strong", ctrl, strategy, "yes" if fair else "no",
					r["attempts"], float(r["wins"]) / r["attempts"], r["shifts"], r["run_total"]])
	quit(0)


## RUNS runs of SHIFTS shifts. Returns totals and a per-shift breakdown.
func _simulate(p: Dictionary, ctrl: String, hardcore: bool, strategy: String, fair: bool) -> Dictionary:
	rng.seed = SEED
	Rules.adaptive = ctrl == "v1"
	var attempts := 0
	var wins := 0
	var shifts_cleared := 0
	var run_total_sum := 0.0
	var per_shift := []
	for k in SHIFTS:
		per_shift.append({"attempts": 0, "wins": 0, "reserve": 0.0, "n": 0})
	for run in RUNS:
		var steps := 0                 # v1 state
		var previous_ratio := -1.0     # v1 state
		var v2 := DdaStaircase.start(float(Rules.reserve_start()))   # v2 state
		var run_total := 0
		var alive := true
		for shift in range(1, SHIFTS + 1):
			if not alive:
				break
			Rules.adapt = steps if ctrl == "v1" else 0
			var standard := float(Rules.reserve_for(shift, 0))
			var retries := 0
			var farm_left := FARM_FAILS if (strategy == "farm" and shift == 1) else 0
			var cleared := false
			var slot: Dictionary = per_shift[shift - 1]
			slot["n"] += 1
			while not cleared:
				var reserve: float = v2["reserve"] if ctrl == "v2" else float(Rules.reserve_for_shift(shift))
				slot["reserve"] += reserve
				attempts += 1
				slot["attempts"] += 1
				var a := _attempt(p, shift)
				var won: bool = a["spent"] < reserve and farm_left == 0
				if ctrl == "v2":
					v2 = DdaStaircase.update(v2, won)
				if won:
					cleared = true
					wins += 1
					slot["wins"] += 1
					var spent: float = a["spent"]
					if strategy == "sandbag":
						spent = _sandbag(spent, reserve, steps)
					if ctrl == "v1":
						var ev := AdaptiveDifficulty.evaluate(spent, reserve, a["mistakes"], retries, previous_ratio, steps, true)
						previous_ratio = ev["ratio"]
						steps = ev["steps"]
					run_total += _score(reserve, spent, retries, standard, fair)
					shifts_cleared += 1
				else:
					retries += 1
					if farm_left > 0:
						farm_left -= 1
						continue      # a deliberate fail: the farmer never gives up during farming
					if hardcore or retries >= MAX_RETRIES:
						alive = false
						if hardcore:
							run_total = 0   # Hardcore: a failed shift clears the run score
						break
		run_total_sum += run_total
	Rules.adapt = 0
	Rules.adaptive = true
	return {
		"attempts": attempts, "wins": wins,
		"shifts": float(shifts_cleared) / RUNS,
		"run_total": run_total_sum / RUNS,
		"per_shift": per_shift,
	}


## Shipped score (ScoreManager) or, with `fair`, the time bonus measured against the standard reserve.
func _score(reserve: float, spent: float, retries: int, standard: float, fair: bool) -> int:
	if not fair:
		return ScoreManager.final_score(reserve - spent, retries)
	var points := maxi(0, Rules.BASE_POINTS + DdaStaircase.fair_time_bonus(spent, standard) - ScoreManager.retry_penalty(retries))
	return int(round(float(points) * Rules.score_multiplier()))


func _sandbag(spent: float, reserve: float, steps: int) -> float:
	var target := 0.85 if steps > AdaptiveDifficulty.STEPS_MIN else 0.42
	return maxf(spent, minf(target * reserve, reserve - 1.0))


func _attempt(p: Dictionary, shift: int) -> Dictionary:
	var growth := maxi(shift - 1 + Rules.adapt, 0)
	var base: float = p["base"] * pow(1.0 - p["learn"], shift - 1)
	if shift == 1:
		base *= 0.85   # shift 1 is the guided shift
	var solve := maxf(45.0, rng.randfn(base, p["sd"]))
	var mistakes := _poisson(p["lambda"])
	var penalty := 0.0
	for i in mistakes:
		penalty += float(Rules.surge_penalty() if rng.randf() < 0.25 else Rules.confirm_penalty())
	var questions: float = p["questions"] * Rules.oracle_cost()
	var haz_mean: float = p["haz"] + p["haz_grow"] * growth
	var hazards := maxf(0.0, rng.randfn(haz_mean, haz_mean * 0.3))
	var code := float(Rules.sequence_length(shift)) * 2.0
	return {"spent": solve + penalty + questions + hazards + code, "mistakes": mistakes}


func _poisson(lam: float) -> int:
	var l := exp(-lam)
	var k := 0
	var prod := rng.randf()
	while prod > l:
		k += 1
		prod *= rng.randf()
	return k


static func wilson(wins: int, n: int) -> Vector2:
	if n == 0:
		return Vector2.ZERO
	var z := 1.96
	var ph := float(wins) / n
	var denom := 1.0 + z * z / n
	var centre := (ph + z * z / (2.0 * n)) / denom
	var half := z * sqrt(ph * (1.0 - ph) / n + z * z / (4.0 * n * n)) / denom
	return Vector2(centre - half, centre + half)


func _print_row(name: String, ctrl: String, hardcore: bool, _strategy: String, _fair: bool, r: Dictionary) -> void:
	var ci := wilson(r["wins"], r["attempts"])
	print("%-8s %-4s %-9s %-9d %-9.3f [%.3f, %.3f]   %-7.2f %.0f" % [
		name, ctrl, "yes" if hardcore else "no", r["attempts"],
		float(r["wins"]) / r["attempts"], ci.x, ci.y, r["shifts"], r["run_total"]])


func _print_trace(label: String, r: Dictionary) -> void:
	var line := "%-10s" % label
	for k in SHIFTS:
		var s: Dictionary = r["per_shift"][k]
		if s["n"] == 0:
			continue
		line += " S%d:%3.0f/%.2f" % [k + 1, s["reserve"] / maxi(1, s["attempts"]), float(s["wins"]) / maxi(1, s["attempts"])]
	print(line)
