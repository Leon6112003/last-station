extends SceneTree
## Optional 3D astronaut: used when the file is present (standing on the floor, the right height,
## limbs posed from code); without it the player keeps the shape avatar.
## Run:  godot --headless --path . -s res://tests/test_character_rig.gd

var _failures: int = 0


func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var player := PlayerController.new()
	world.add_child(player)
	await process_frame

	if not CharacterRig.available():
		_check(player._rig == null, "no model file: the rig is not created")
		_check(player._legs.size() == 2 and player._arms.size() == 2, "no model file: the shape avatar is built with two arms and two legs")
	else:
		var rig: CharacterRig = player._rig
		_check(rig != null, "the model file is present: the 3D astronaut is used")
		_check(player._legs.is_empty() and player._arms.is_empty(), "the shape avatar is not built as well")
		if rig != null:
			_check(rig.model.get_parent() == player.get_node("Avatar"), "the model hangs under the Avatar node (so hiding and tilting still work)")
			var bounds := CharacterRig._mesh_bounds(rig.model)
			var height := bounds.size.y * rig.model.scale.y
			var foot := rig.model.position.y + bounds.position.y * rig.model.scale.y
			_check(absf(height - Rules.AVATAR_MODEL_HEIGHT) < 0.01, "the model is scaled to %.2f m (got %.2f)" % [Rules.AVATAR_MODEL_HEIGHT, height])
			_check(absf(foot) < 0.01, "the feet stand on the floor (bottom at %.3f)" % foot)
			_check(rig._arms.size() == 2 and rig._legs.size() == 2, "both arms and both legs are found in the rig")

			# Walking swings one leg forward and the other back; the bones really turn.
			var skeleton := rig._skeleton
			rig.pose([0.0, 0.0], [0.0, 0.0])
			var leg_rest := skeleton.get_bone_pose_rotation(rig._legs[0])
			rig.pose([-0.6, 0.6], [0.6, -0.6])
			var leg_swung := skeleton.get_bone_pose_rotation(rig._legs[0])
			_check(leg_rest.angle_to(leg_swung) > 0.5, "a walking pose turns the leg bone")
			# Lowered arms point down, not out to the side as in the model's T-pose.
			rig.pose([0.0, 0.0], [0.0, 0.0])
			var arm_bone := rig._arms[0]
			var arm_global := skeleton.get_bone_global_pose(arm_bone)
			var forearm := skeleton.get_bone_global_pose(skeleton.get_bone_children(arm_bone)[0])
			var direction := (forearm.origin - arm_global.origin).normalized()
			_check(direction.y < -0.8, "standing, the arms hang down (direction y=%.2f)" % direction.y)

	# Weightless poses: hovering in place leans a little, moving lies flat to swim, gravity stands up again.
	var avatar := player.get_node("Avatar") as Node3D
	player.set_physics_process(false)
	player.zero_g = true
	player.velocity = Vector3.ZERO
	for i in 180:
		player._update_bob(1.0 / 60.0, 0.0)
	_check(absf(avatar.rotation.x - PlayerController.HOVER_TILT) < 0.05, "hovering in place: a slight lean (tilt %.2f)" % avatar.rotation.x)
	player.velocity = Vector3(0.0, 0.0, -2.5)
	for i in 180:
		player._update_bob(1.0 / 60.0, 0.0)
	_check(absf(avatar.rotation.x - PlayerController.SWIM_TILT) < 0.05, "moving while weightless: lying flat to swim (tilt %.2f)" % avatar.rotation.x)
	_check(PlayerController.SWIM_ARM_MIDDLE + PlayerController.SWIM_ARM_REACH > 3.0, "the swimming stroke reaches right over the head")
	player.zero_g = false
	player.velocity = Vector3.ZERO
	for i in 180:
		player._update_bob(1.0 / 60.0, 0.0)
	_check(absf(avatar.rotation.x) < 0.01 and absf(avatar.rotation.z) < 0.01, "with gravity back the astronaut stands up straight")
	_check(absf(avatar.position.y + Rules.PLAYER_HEIGHT * 0.5) < 0.01, "and the feet are back on the floor")

	# Third person still shows the body, first person hides it, with either avatar.
	player.set_third_person(true)
	_check((player.get_node("Avatar") as Node3D).visible, "third person shows the astronaut")
	player.set_third_person(false)
	_check(not (player.get_node("Avatar") as Node3D).visible, "first person hides the astronaut")

	world.queue_free()
	await process_frame
	print("")
	if _failures == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILURE(S)" % _failures)
		quit(1)


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS  ", label)
	else:
		_failures += 1
		print("FAIL  ", label)
