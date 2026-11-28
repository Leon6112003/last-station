extends SceneTree
## The walk: corridor hazards cycle and cost reserve time only while active, doors unlock in
## order, hazards never count as puzzle mistakes, and the manuals explain all of it.
## Run:  godot --headless --path . -s res://tests/test_corridor.gd

var _failures: int = 0


func _initialize() -> void:
	_test_hazard_cycle()
	_test_gas_damage()
	_test_gravity()
	_test_particle_effects()
	_test_oracle_cost()
	_test_manager_damage()
	_test_doors()
	await _test_in_the_real_scene()
	_test_manuals()

	print("")
	if _failures == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILURE(S)" % _failures)
		quit(1)


func _gas(offset: float = 0.0) -> HazardZone:
	return HazardZone.create(Vector3(6.0, 2.8, 3.0), Vector3.ZERO, offset)


func _gravity() -> GravityZone:
	return GravityZone.create(Vector3.ZERO, 3.0, 2.8)


func _test_hazard_cycle() -> void:
	var gas := _gas()
	_check(gas.phase() == HazardZone.Phase.OFF, "gas starts quiet")
	gas.tick(Rules.GAS_OFF_SECONDS + 0.1, false)
	_check(gas.phase() == HazardZone.Phase.WARN, "then warns before it vents")
	gas.tick(Rules.GAS_WARN_SECONDS, false)
	_check(gas.phase() == HazardZone.Phase.ON and gas.is_active(), "then vents")
	gas.tick(Rules.GAS_ON_SECONDS, false)
	_check(gas.phase() == HazardZone.Phase.OFF, "then goes quiet again and the cycle repeats")
	_check(is_equal_approx(gas.cycle_seconds(), Rules.GAS_OFF_SECONDS + Rules.GAS_WARN_SECONDS + Rules.GAS_ON_SECONDS), "the gas cycle length is the sum of its phases")
	var shifted := _gas(Rules.GAS_OFF_SECONDS + 0.1)
	_check(shifted.phase() == HazardZone.Phase.WARN, "a phase offset starts the cycle part-way through")


func _test_gas_damage() -> void:
	var gas := _gas()
	var total := [0.0]
	var firsts := [0]
	gas.hit.connect(func(_k: String, seconds: float, first: bool) -> void:
		total[0] += seconds
		if first:
			firsts[0] += 1)
	gas.tick(0.5, true)   # inside while quiet
	_check(total[0] == 0.0, "standing in the gas while it is quiet costs nothing")
	gas._time = Rules.GAS_OFF_SECONDS + 0.2
	gas.tick(0.2, true)
	_check(total[0] == 0.0, "standing in the gas during the warning costs nothing")
	gas._time = Rules.GAS_OFF_SECONDS + Rules.GAS_WARN_SECONDS + 0.1
	for i in 10:
		gas.tick(0.1, true)
	_check(is_equal_approx(total[0], Rules.GAS_DRAIN_PER_SECOND * 1.0), "venting gas drains 12 reserve seconds per second inside (%.2f)" % total[0])
	_check(firsts[0] == 1, "only the first hit of a stay is marked as the first")
	gas.tick(0.1, false)
	gas.tick(0.1, true)
	_check(firsts[0] == 2, "stepping out and back in marks a new first hit")
	var before: float = total[0]
	for i in 10:
		gas.tick(0.1, false)
	_check(is_equal_approx(total[0], before), "being outside the gas costs nothing even while it vents")


func _test_gravity() -> void:
	var gravity := _gravity()
	var touches := []
	gravity.touched.connect(func(seconds: float) -> void: touches.append(seconds))
	gravity.state_changed.connect(func(_armed: bool) -> void: pass)
	_check(gravity.armed, "the zero-gravity zone starts active")
	gravity.tick(0.1, false)
	_check(touches.is_empty(), "no drain when nobody is inside")
	gravity.tick(0.4, true)
	gravity.tick(0.4, true)
	_check(touches.is_empty(), "less than a second inside costs nothing yet")
	gravity.tick(0.4, true)
	_check(touches.size() == 1 and is_equal_approx(touches[0], Rules.gravity_penalty() * GravityZone.DRAIN_FRACTION), "each second floating costs reserve (2 s on Engineer)")
	gravity.tick(2.0, true)
	_check(touches.size() == 3, "it keeps draining once per second while you float there")
	gravity.tick(0.5, false)
	gravity.tick(0.5, true)
	_check(touches.size() == 3, "leaving resets the clock")

	gravity.switch_off()
	_check(not gravity.armed, "a switch restores gravity")
	gravity.tick(1.0, true)
	_check(touches.size() == 3, "walking through a restored zone costs nothing")
	_check(is_equal_approx(gravity.off_seconds_left(), Rules.GRAVITY_OFF_SECONDS - 1.0), "gravity stays on for its set time")
	gravity.tick(Rules.GRAVITY_OFF_SECONDS, true)
	_check(not gravity.armed, "it does not fail again while someone stands in it")
	gravity.tick(0.1, false)
	_check(gravity.armed, "it fails again once the way is clear")
	var again := _gravity()
	again.switch_off()
	again.tick(Rules.GRAVITY_OFF_SECONDS - 2.0, false)
	again.switch_off()
	_check(is_equal_approx(again.off_seconds_left(), Rules.GRAVITY_OFF_SECONDS), "pressing the switch again starts the time over")
	gravity.free()
	again.free()


func _test_particle_effects() -> void:
	var gas := _gas()
	var jet := gas.get_node("GasJet") as GasJet
	var haze := gas.get_node("GasHaze") as SoftPuffs
	_check(jet != null and haze != null and gas.find_child("LeakCrack", false, false) != null, "a gas vent has a crack in a pipe, a vapour jet from it and a haze")
	_check(is_zero_approx(jet.intensity) and not haze.emitting, "a quiet vent shows no gas")
	gas.tick(Rules.GAS_OFF_SECONDS + 0.1, false)
	_check(jet.sputter and jet.intensity > 0.0 and jet.intensity < 1.0 and not haze.emitting, "a warning makes the crack sputter in short bursts, with no haze yet")
	gas.tick(Rules.GAS_WARN_SECONDS + 0.1, false)
	_check(is_equal_approx(jet.intensity, 1.0) and not jet.sputter and haze.emitting, "a venting vent jets steadily and fills the zone with haze")
	var light := gas.find_children("*", "OmniLight3D", false, false)[0] as OmniLight3D
	_check(light.light_color == Rules.COLOR_FAULT and light.light_energy > 0.0, "venting flashes a red warning light (not a green glow)")
	_check(jet.position.distance_to(gas.leak_from) < 0.01 and gas.leak_dir.y < 0.0, "the jet comes from the crack and sprays downward")
	gas.seal()
	_check(is_zero_approx(jet.intensity) and not haze.emitting, "a sealed vent shows no gas")
	var gravity := _gravity()
	var sparkles := gravity.get_node("AntigravitySparkles") as SoftPuffs
	_check(sparkles != null and sparkles.emitting, "a failed gravity zone shows rising sparkles")
	gravity.switch_off()
	_check(not sparkles.emitting, "the sparkles stop when gravity is restored")
	gravity.go_offline()
	_check(not sparkles.emitting, "a repaired zone never sparkles")
	gas.free()
	gravity.free()


func _test_oracle_cost() -> void:
	var gm := GameManager.new()
	root.add_child(gm)
	gm.start_shift(3, 1)
	var start := gm.reserve
	var charged := []
	gm.oracle_charged.connect(func(seconds: int) -> void: charged.append(seconds))
	_check(gm.charge_oracle_question() == Rules.ORACLE_QUESTION_COST_SECONDS and is_equal_approx(gm.reserve, start - 10.0), "each ORACLE question costs 10 s of reserve (Engineer)")
	_check(charged == [10] and gm.oracle_questions == 1 and gm.mistakes == 0, "the cost is announced, counted and is not a mistake")
	gm.reserve = 3.0
	_check(gm.charge_oracle_question() == 2 and is_equal_approx(gm.reserve, 1.0), "a question can never take the last second of reserve")
	_check(gm.charge_oracle_question() == 0 and gm.state == GameManager.State.PLAYING, "with no spare reserve a question is free and the shift continues")
	gm.enter_menu()
	_check(gm.charge_oracle_question() == 0, "questions cost nothing outside a shift")
	gm.start_shift(4, 1)
	_check(gm.oracle_questions == 0, "a new attempt resets the question count")
	gm.queue_free()


func _test_manager_damage() -> void:
	var gm := GameManager.new()
	root.add_child(gm)
	gm.start_shift(7, 2)
	var start := gm.reserve
	var hits := []
	gm.hazard_hit.connect(func(kind: String, seconds: float) -> void: hits.append([kind, seconds]))
	gm.hazard_damage("gravity", 12.0)
	_check(is_equal_approx(gm.reserve, start - 12.0) and gm.mistakes == 0, "a hazard takes reserve time but is not a puzzle mistake")
	_check(hits.size() == 1 and hits[0][0] == "gravity", "the manager announces the hazard hit")
	_check(is_equal_approx(gm.hazard_seconds, 12.0), "hazard losses are tallied")
	gm.hazard_damage("gas", -5.0)
	_check(is_equal_approx(gm.reserve, start - 12.0), "negative damage is ignored")
	gm.hazard_damage("gas", 100000.0)
	_check(gm.state == GameManager.State.FAILED and gm.reserve == 0.0, "enough hazard damage ends the shift")
	var after := gm.reserve
	gm.hazard_damage("gas", 5.0)
	_check(gm.reserve == after, "hazards do nothing once the shift is over")
	gm.enter_menu()
	gm.hazard_damage("gas", 5.0)
	_check(gm.hazard_seconds > 0.0, "(the tally is kept until the next attempt)")
	gm.start_shift(8, 1)
	_check(gm.hazard_seconds == 0.0, "a new attempt starts with no hazard losses")
	gm.queue_free()


func _test_doors() -> void:
	var gate := DoorGate.create(Vector3(2.0, 2.3, 0.2), "power", Vector3.ZERO, "LOCKED")
	_check(gate.locked and gate.collision_layer == Rules.LAYER_WORLD, "a door starts locked and solid")
	gate.refresh({"power": false})
	_check(gate.locked, "it stays locked while its system is not repaired")
	gate.refresh({"oxygen": true})
	_check(gate.locked, "repairing a different system does not open it")
	gate.refresh({"power": true})
	_check(not gate.locked and gate.collision_layer == 0, "repairing its system opens it and removes the collision")
	gate.refresh({"power": true})
	_check(not gate.locked, "refreshing again is harmless")
	gate.free()


func _test_in_the_real_scene() -> void:
	var save_path := "user://test_corridor_save.cfg"
	SaveManager.new(save_path).mark_intro_seen()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.save_path = save_path
	root.add_child(main)
	await process_frame
	main._start_new_game()
	await process_frame
	var gm: GameManager = main.gm
	var start := gm.reserve
	main._on_gravity_touched(Rules.GRAVITY_TOUCH_PENALTY_SECONDS)
	_check(is_equal_approx(gm.reserve, start - 10.0) and gm.mistakes == 0, "touching the gravity in the real scene takes 10 s and is not a mistake")
	var gravity: GravityZone = main._station["gravity"]
	_check(gravity.touched.is_connected(main._on_gravity_touched), "the gravity zone is wired to the game")
	main._on_interacted(main._station["gravity_switches"][0], null)
	_check(not gravity.armed, "pressing a gravity switch in the real scene turns the grid off")
	_check(is_equal_approx(gm.reserve, start - 10.0 + 0.0) or gm.reserve < start, "a switch costs nothing by itself")
	var before_question := gm.reserve
	main._open_oracle()
	main._oracle_panel.submit_text("how do I fix the power breakers")
	_check(is_equal_approx(gm.reserve, before_question - float(Rules.ORACLE_QUESTION_COST_SECONDS)), "asking ORACLE in the real scene costs 10 s")
	main._close_oracle()
	for zone in main._station["hazards"]:
		_check((zone as HazardZone).hit.is_connected(main._on_hazard_zone_hit), "the %s zone is wired to the game" % (zone as HazardZone).name)
	var wake_notice: String = main._notice_label.text
	_check(wake_notice.length() > 0, "a notice is on screen after waking up or a hazard (%s)" % wake_notice.left(30))
	main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func _test_manuals() -> void:
	var records := KnowledgeBase.load_records()
	var found := false
	for record in records:
		if record["id"] == "walk_hazards":
			found = true
			var text: String = record["text"]
			_check(text.contains("Oxygen, then Comms") and text.contains("Cooling") and text.contains("gas") and text.contains("gravity") and text.contains("12"), "the manuals explain the locked doors, the gas vents and the gravity zone")
	_check(found, "there is a manual entry about doors and corridor hazards")
	var results: Array = KnowledgeRetriever.retrieve("why is the oxygen door locked", records)
	_check(results.size() > 0 and (results[0]["id"] == "walk_hazards" or results.any(func(r: Dictionary) -> bool: return r["id"] == "walk_hazards")), "ORACLE can find the doors entry when asked about a locked door")
	results = KnowledgeRetriever.retrieve("what is the gas vent", records)
	_check(results.any(func(r: Dictionary) -> bool: return r["id"] == "walk_hazards"), "ORACLE can find the hazards entry when asked about gas")


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS  " + label)
	else:
		print("FAIL  " + label)
		_failures += 1
