class_name ModelKit
extends RefCounted
## Optional 3D props from the Kenney "Space Station Kit" (CC0, see LICENSES.md). The game works
## without them: if the model files are missing, `place` does nothing and returns null, and the
## station keeps its plain primitive look. A prop can have a simple box collider so the player
## cannot walk through it (the box is the model's own bounding box, scaled).

const DIR := "res://assets/kenney_space-station-kit/models/"


## True when the model files are present (checked with one common model).
static func available() -> bool:
	return ResourceLoader.exists(DIR + "floor.glb")


## Puts one model into `parent`. `position` is where the bottom centre of the model stands;
## `yaw_degrees` turns it round the vertical axis; `uniform_scale` resizes it (the kit is
## small, so props are usually scaled up). Returns the new node, or null if the model is missing.
static func place(parent: Node3D, model: String, position: Vector3, yaw_degrees: float = 0.0,
		uniform_scale: float = 1.0, solid: bool = true) -> Node3D:
	var path := DIR + model + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var instance := scene.instantiate() as Node3D
	if instance == null:
		return null

	var holder: Node3D = StaticBody3D.new() if solid else Node3D.new()
	holder.name = model.capitalize().replace(" ", "")
	holder.position = position
	holder.rotation_degrees.y = yaw_degrees
	instance.scale = Vector3.ONE * uniform_scale
	holder.add_child(instance)

	if solid:
		var body := holder as StaticBody3D
		body.collision_layer = Rules.LAYER_WORLD
		body.collision_mask = 0
		var bounds := _local_bounds(instance)
		if bounds.size.length() > 0.0:
			var shape := BoxShape3D.new()
			shape.size = bounds.size * uniform_scale
			var collider := CollisionShape3D.new()
			collider.shape = shape
			collider.position = bounds.get_center() * uniform_scale
			holder.add_child(collider)
	parent.add_child(holder)
	return holder


## Bounding box of every mesh under `root`, in `root`'s own coordinates (works outside the scene tree).
static func _local_bounds(root: Node3D) -> AABB:
	var merged := AABB()
	var first := true
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var to_root := mesh_node.transform
		var parent_node := mesh_node.get_parent()
		while parent_node != null and parent_node != root:
			if parent_node is Node3D:
				to_root = (parent_node as Node3D).transform * to_root
			parent_node = parent_node.get_parent()
		var box := to_root * mesh_node.get_aabb()
		if first:
			merged = box
			first = false
		else:
			merged = merged.merge(box)
	return merged
