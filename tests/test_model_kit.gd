extends SceneTree
## The optional 3D props (Kenney Space Station Kit): they load, they are solid, a missing model
## is ignored, and the station still builds. Run:  godot --headless --path . -s res://tests/test_model_kit.gd

var _failures: int = 0


func _initialize() -> void:
	_check(ModelKit.available(), "the model files are present")
	var world := Node3D.new()
	root.add_child(world)

	var barrel := ModelKit.place(world, "container-wide", Vector3(1.0, 0.0, 2.0), 90.0, 1.4)
	_check(barrel != null and barrel is StaticBody3D, "a solid prop is a StaticBody3D")
	_check(barrel.position.is_equal_approx(Vector3(1.0, 0.0, 2.0)), "it stands where it was placed")
	_check(is_equal_approx(barrel.rotation_degrees.y, 90.0), "it is turned by the yaw")
	_check(barrel.collision_layer == Rules.LAYER_WORLD and barrel.collision_mask == 0, "it is on the world layer and detects nothing")
	var colliders := barrel.find_children("*", "CollisionShape3D", true, false)
	_check(colliders.size() == 1, "it has one collider")
	var box := (colliders[0] as CollisionShape3D).shape as BoxShape3D
	_check(box != null and box.size.x > 0.5 and box.size.y > 0.5, "the collider is a sensible box (%s)" % str(box.size))

	var decor := ModelKit.place(world, "computer-screen", Vector3.ZERO, 0.0, 0.9, false)
	_check(decor != null and not (decor is StaticBody3D), "a decoration has no collision body")
	_check(decor.find_children("*", "CollisionShape3D", true, false).is_empty(), "and no collider")

	_check(ModelKit.place(world, "no-such-model", Vector3.ZERO) == null, "a missing model is ignored (null)")

	# The whole station still builds, and with the kit it has more nodes than without it being used.
	var station_parent := Node3D.new()
	root.add_child(station_parent)
	var station := StationBuilder.build(station_parent, PuzzleGenerator.generate(7, 0))
	_check(station.has("interactables") and not (station["interactables"] as Array).is_empty(), "the station builds with the props")
	var kit_props := 0
	for node in station_parent.find_children("*", "Node3D", true, false):
		if node.scene_file_path.ends_with("computer-screen.glb") or node.scene_file_path.ends_with("chair-cushion.glb"):
			kit_props += 1
	_check(kit_props == 3, "the kit's desk screen and two chairs are placed (crew quarters and Comms) (%d)" % kit_props)

	print("")
	if _failures == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILURE(S)" % _failures)
		quit(1)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS  " + label)
	else:
		print("FAIL  " + label)
		_failures += 1
