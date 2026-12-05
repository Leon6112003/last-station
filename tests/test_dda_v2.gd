extends SceneTree
## Exam Section VI, Q14: tests for the proposed staircase DDA (DdaStaircase) and the anti-gaming fix.
## Run:  godot --headless --path . -s res://tests/test_dda_v2.gd

const SEED := 4242
var _failures: int = 0
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	Rules.level = Rules.LEVEL_ENGINEER
	Rules.mods = 0
	Rules.adapt = 0
	_test_steps()
	_test_converges()
	_test_gaming_fix()
	print("")
	if _failures == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILURE(S)" % _failures)
		quit(1)


func _test_steps() -> void:
	var S := DdaStaircase
	_check(is_equal_approx(S.TARGET, 0.6), "the step ratio targets a 0.6 clear rate")
	var s := S.start(360.0)
	s = S.update(s, true)
	_check(is_equal_approx(s["reserve"], 320.0), "a clear at the start removes 40 s (big first steps)")
	s = S.update(s, false)
	_check(is_equal_approx(s["scale"], 1.0) and is_equal_approx(s["reserve"], 350.0), "a fail after a clear is a reversal: the scale halves and 30 s is added")
	var low := {"reserve": 125.0, "scale": 1.0, "last": 1}
	_check(is_equal_approx(S.update(low, true)["reserve"], S.RESERVE_MIN), "the reserve never goes below the minimum")
	var high := {"reserve": 470.0, "scale": 1.0, "last": -1}
	_check(is_equal_approx(S.update(high, false)["reserve"], S.RESERVE_MAX), "the reserve never goes above the maximum")
	var before := {"reserve": 300.0, "scale": 2.0, "last": 0}
	S.update(before, true)
	_check(is_equal_approx(before["reserve"], 300.0), "update does not change its input")


## A player who needs N(mean, 25) seconds: whatever the mean, the clear rate after the first
## 30 attempts should sit near 0.6.
func _test_converges() -> void:
	for mean in [150.0, 250.0, 350.0]:
		rng.seed = SEED
		var s := DdaStaircase.start(360.0)
		var wins := 0
		var n := 0
		for i in 2000:
			var won := rng.randfn(mean, 25.0) < float(s["reserve"])
			s = DdaStaircase.update(s, won)
			if i >= 30:
				n += 1
				wins += 1 if won else 0
		var rate := float(wins) / n
		_check(rate > 0.55 and rate < 0.65, "a player needing ~%d s settles at a %.3f clear rate (target 0.6)" % [int(mean), rate])


## Gaming: fail shift 1 on purpose 8 times to push the reserve up, then play normally. With the
## shipped score (time bonus from the adapted reserve) that earns more than honest play; with the
## fair score (time bonus from the standard reserve) it must not.
func _test_gaming_fix() -> void:
	var honest_shipped := _run_total(false, false)
	var farm_shipped := _run_total(true, false)
	var honest_fair := _run_total(false, true)
	var farm_fair := _run_total(true, true)
	print("  mean run total, shipped score: honest %.0f, farming fails %.0f" % [honest_shipped, farm_shipped])
	print("  mean run total, fair score:    honest %.0f, farming fails %.0f" % [honest_fair, farm_fair])
	_check(farm_shipped > honest_shipped, "WITHOUT the fix, failing on purpose pays (the exploit is real)")
	_check(farm_fair <= honest_fair, "WITH the fix, failing on purpose no longer pays")


func _run_total(farm: bool, fair: bool) -> float:
	rng.seed = SEED
	var total := 0.0
	for run in 200:
		var s := DdaStaircase.start(float(Rules.reserve_start()))
		for shift in range(1, 11):
			var standard := float(Rules.reserve_for(shift, 0))
			var retries := 0
			var farm_left := 8 if (farm and shift == 1) else 0
			while true:
				var reserve: float = s["reserve"]
				var spent := maxf(60.0, rng.randfn(140.0, 25.0))
				var won := spent < reserve and farm_left == 0
				s = DdaStaircase.update(s, won)
				if won:
					var bonus := DdaStaircase.fair_time_bonus(spent, standard) if fair else ScoreManager.time_bonus(reserve - spent)
					total += maxi(0, Rules.BASE_POINTS + bonus - ScoreManager.retry_penalty(retries))
					break
				retries += 1
				farm_left = maxi(0, farm_left - 1)
				if retries > 20:
					break
	return total / 200.0


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS  " + label)
	else:
		_failures += 1
		print("FAIL  " + label)
