class_name DdaStaircase
extends RefCounted
## PROPOSED adaptive difficulty v2 (exam Section VI, Q14). NOT wired into the game yet: the shipped
## game still uses AdaptiveDifficulty (v1). Pure functions, no nodes, so it is fully testable.
##
## Signal:  the outcome of every attempt (cleared or failed). Nothing else, so idling or wasting
##          time on purpose cannot move it.
## Target:  a 0.6 clear rate per attempt (Penta Cube Care's target).
## Method:  a weighted up-down staircase (Kaernbach 1991). After a clear the next reserve is
##          STEP_DOWN x scale seconds shorter; after a fail STEP_UP x scale seconds longer. It settles
##          where p x STEP_DOWN = (1 - p) x STEP_UP, i.e. p = STEP_UP / (STEP_UP + STEP_DOWN) = 0.6.
## Speed:   the scale starts at SCALE_START (big 40/60 s steps, so a player far from the target is
##          reached in a few attempts) and halves at every reversal (clear after fail or fail after
##          clear) down to 1 (20/30 s steps, about 6-8% of the starting reserve), so it then stays
##          steady. The ratio of the two steps never changes, so the target stays 0.6.

const STEP_DOWN := 20.0        # seconds removed after a clear (at scale 1)
const STEP_UP := 30.0          # seconds added after a fail (at scale 1)
const SCALE_START := 2.0
const SCALE_MIN := 1.0
const RESERVE_MIN := 120.0
const RESERVE_MAX := 480.0
const TARGET := STEP_UP / (STEP_UP + STEP_DOWN)   # 0.6


## A fresh controller for a new run.
static func start(reserve: float) -> Dictionary:
	return {"reserve": reserve, "scale": SCALE_START, "last": 0}   # last: +1 clear, -1 fail, 0 none


## The controller after one attempt. Returns a new dictionary (the input is not changed).
static func update(state: Dictionary, cleared: bool) -> Dictionary:
	var direction := 1 if cleared else -1
	var scale: float = state["scale"]
	if state["last"] != 0 and direction != state["last"]:
		scale = maxf(SCALE_MIN, scale * 0.5)   # a reversal: we have bracketed the target, slow down
	var step := -STEP_DOWN * scale if cleared else STEP_UP * scale
	return {
		"reserve": clampf(float(state["reserve"]) + step, RESERVE_MIN, RESERVE_MAX),
		"scale": scale,
		"last": direction,
	}


## The anti-gaming fix (Q14b). Points must not depend on how much reserve the DDA handed out,
## otherwise failing on purpose (which raises the reserve) buys a bigger time bonus later.
## The time bonus is measured against the standard reserve for the shift, not the adapted one.
static func fair_time_bonus(spent: float, standard_reserve: float) -> int:
	return maxi(0, int(floor((standard_reserve - spent) / float(Rules.TIME_BONUS_DIVISOR))))
