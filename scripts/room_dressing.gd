class_name RoomDressing
extends RefCounted
## Realistic set dressing, built from primitives in code (no assets needed):
## - the puzzle objects become real-looking equipment: switchgear cabinets for the breakers, control
##   consoles, the master reboot terminal and the gravity lever box. Each keeps its collision box; only
##   a screen, a status strip and lamps glow with its state colour (violet, then cyan when repaired)
##   and brighten when aimed at;
## - every room gets props that match what it does: switchgear, cable trays and conduit in Power, gas
##   cylinders and a valve manifold in Oxygen, server racks and a radio desk in Comms, a caged reactor,
##   coolant pipes, a heat exchanger and a pump in Cooling, and lockers, a desk and shelves in the
##   crew quarters;
## - a neutral ceiling light in each room, so the materials read as metal and paint, not one flat red.
## Big props have colliders (so nobody walks through them); small details are drawn only. Nothing
## stands in front of a console, a breaker or a doorway.

const CEILING := 3.0
const SIDE_FACE := 2.85         # a room's side walls are this far from its centre (inner face)
const BACK_FACE := -7.35        # inner face of a room's back (north) wall
const ROOM_CENTER_Z := -4.5
const TRAY_Y := 2.5             # cable trays hang under the ceiling beams
const FILL_LIGHT_ENERGY := 0.55 # the neutral work light in each room

# Materials, made once per build.
static var _m := {}


static func _materials() -> Dictionary:
	if not _m.is_empty():
		return _m
	_m = {
		"paint": paint(Color(0.56, 0.58, 0.62), 0.35, 0.5),          # light grey painted metal
		"paint_dark": paint(Color(0.2, 0.22, 0.26), 0.4, 0.5),       # dark grey panels
		"panel": paint(Color(0.66, 0.68, 0.71), 0.3, 0.55),          # lighter door panels
		"steel": paint(Color(0.62, 0.64, 0.68), 0.85, 0.3),          # bare pipes and rails
		"black": paint(Color(0.05, 0.05, 0.06), 0.1, 0.85),          # rubber, handles, cable
		"plate": paint(Color(0.03, 0.035, 0.05), 0.2, 0.6),          # dark label plates
		"yellow": paint(Color(0.95, 0.74, 0.1), 0.1, 0.6),           # hazard paint
		"red": paint(Color(0.72, 0.08, 0.07), 0.2, 0.5),
		"green_tank": paint(Color(0.12, 0.42, 0.22), 0.3, 0.45),     # oxygen cylinders
		"grey_tank": paint(Color(0.32, 0.34, 0.37), 0.4, 0.45),      # nitrogen cylinders
		"white": paint(Color(0.9, 0.91, 0.92), 0.1, 0.5),
		"blue_pipe": paint(Color(0.16, 0.36, 0.7), 0.3, 0.45),       # coolant lines
		"copper": paint(Color(0.72, 0.43, 0.26), 0.9, 0.35),
		"cable_red": paint(Color(0.55, 0.08, 0.06), 0.1, 0.8),
		"cable_grey": paint(Color(0.35, 0.36, 0.38), 0.1, 0.8),
		"wood": paint(Color(0.42, 0.3, 0.2), 0.0, 0.8),
		"fabric": paint(Color(0.26, 0.3, 0.4), 0.0, 0.95),
		"screen": glow(Color(0.25, 0.75, 0.95), 0.6),
		"led_green": glow(Color(0.2, 1.0, 0.35), 2.0),
		"led_amber": glow(Color(1.0, 0.65, 0.1), 2.0),
		"led_red": glow(Color(1.0, 0.15, 0.1), 2.0),
		"led_blue": glow(Color(0.3, 0.6, 1.0), 2.0),
		"lamp": glow(Color(1.0, 0.96, 0.88), 1.6),
	}
	return _m


# --------------------------------------------------------------------------------------------
# Equipment looks for the interactables. Details are built facing +Z in a holder, then the holder
# is turned to the interactable's real front (yaw). Labels are added by StationBuilder and sit 1 cm
# in front of the box, so plates here stay within that centimetre.
# --------------------------------------------------------------------------------------------

## A breaker as a switchgear cabinet (box 0.7 x 1.8 x 0.4, front +Z).
static func dress_breaker(item: Interactable) -> void:
	var m := _materials()
	var holder := _equipment_holder(item, m["paint"], 0.0)
	var status := item.status_material()
	var f := 0.2
	box(holder, Vector3(0, -0.86, 0), Vector3(0.72, 0.08, 0.42), m["black"])                 # plinth
	box(holder, Vector3(0, -0.02, f + 0.003), Vector3(0.62, 1.55, 0.006), m["panel"])        # door
	box(holder, Vector3(0, 0.5, f + 0.0075), Vector3(0.56, 0.42, 0.003), m["plate"])         # label plate
	box(holder, Vector3(0, 0.82, f + 0.004), Vector3(0.5, 0.06, 0.008), status)             # status strip
	box(holder, Vector3(0, 0.0, f + 0.03), Vector3(0.2, 0.26, 0.06), m["paint_dark"])        # lever housing
	box(holder, Vector3(0, 0.05, f + 0.08), Vector3(0.06, 0.16, 0.06), m["black"], Vector3(0.35, 0, 0))   # lever
	box(holder, Vector3(0, 0.12, f + 0.1), Vector3(0.08, 0.05, 0.07), m["red"])              # lever tip
	sphere(holder, Vector3(0.2, 0.18, f + 0.02), 0.035, status)                              # indicator lamp
	box(holder, Vector3(0.27, -0.2, f + 0.03), Vector3(0.03, 0.28, 0.03), m["black"])        # door handle
	box(holder, Vector3(-0.2, 0.18, f + 0.008), Vector3(0.12, 0.1, 0.004), m["yellow"])      # warning sticker
	for i in 4:
		box(holder, Vector3(0, -0.62 - float(i) * 0.04, f + 0.008), Vector3(0.4, 0.018, 0.006), m["plate"])   # vents


## A control console (box 1.2 x 1.8 x 0.6, front +Z). `kind` adds the room's own touch:
## "oxygen" valve handwheels, "comms" a speaker grille, "cooling" coolant lines into the wall.
static func dress_console(item: Interactable, kind: String) -> void:
	var m := _materials()
	var holder := _equipment_holder(item, m["paint"], 0.0)
	var status := item.status_material()
	var f := 0.3
	box(holder, Vector3(0, -0.85, 0), Vector3(1.24, 0.1, 0.64), m["black"])                  # plinth
	box(holder, Vector3(0, 0.9, 0), Vector3(1.22, 0.04, 0.62), m["paint_dark"])              # top cap
	for side in [-1.0, 1.0]:                                                                  # cabinet doors
		box(holder, Vector3(side * 0.29, -0.42, f + 0.003), Vector3(0.55, 0.7, 0.006), m["panel"])
		box(holder, Vector3(side * 0.05, -0.36, f + 0.02), Vector3(0.03, 0.18, 0.03), m["black"])
		for i in 3:
			box(holder, Vector3(side * 0.29, -0.66 - float(i) * 0.04, f + 0.008), Vector3(0.36, 0.018, 0.006), m["plate"])
	box(holder, Vector3(0, 0.45, f + 0.004), Vector3(1.04, 0.44, 0.006), m["plate"])         # label plate
	box(holder, Vector3(0, 0.76, f + 0.002), Vector3(1.0, 0.24, 0.004), m["plate"])          # screen bezel
	box(holder, Vector3(0, 0.76, f + 0.005), Vector3(0.9, 0.17, 0.004), status)             # status screen
	# A sloping desk with buttons and knobs, below the label.
	var desk := box(holder, Vector3(0, 0.07, f + 0.1), Vector3(1.14, 0.04, 0.22), m["paint_dark"], Vector3(0.5, 0, 0))
	var button_materials := [m["led_red"], m["led_green"], m["led_amber"], m["white"], m["led_blue"]]
	for i in button_materials.size():
		box(desk, Vector3(-0.42 + float(i) * 0.1, 0.03, 0.02), Vector3(0.06, 0.025, 0.05), button_materials[i])
	for knob_x in [0.2, 0.32, 0.44]:
		cylinder(desk, Vector3(knob_x, 0.035, 0.0), 0.03, 0.035, m["black"])
	match kind:
		"oxygen":
			for side in [-1.0, 1.0]:
				torus(holder, Vector3(side * 0.62, 0.1, 0.0), 0.12, 0.022, m["red"], Vector3(0, 0, PI * 0.5))
				cylinder(holder, Vector3(side * 0.61, 0.1, 0.0), 0.025, 0.04, m["steel"], Vector3(0, 0, PI * 0.5))
		"comms":
			for i in 4:   # a speaker grille beside the screen
				box(holder, Vector3(-0.42, 0.62 + float(i) * 0.035, f + 0.008), Vector3(0.1, 0.012, 0.004), m["paint_dark"])
		"cooling":
			# Coolant lines out of the top and back into the wall (kept below the wall display).
			for side in [-1.0, 1.0]:
				cylinder(holder, Vector3(side * 0.4, 0.97, -0.12), 0.05, 0.14, m["blue_pipe"])
				cylinder(holder, Vector3(side * 0.4, 1.04, -0.3), 0.05, 0.4, m["blue_pipe"], Vector3(PI * 0.5, 0, 0))
				torus(holder, Vector3(side * 0.4, 0.95, -0.12), 0.06, 0.015, m["steel"])


## The master reboot terminal (box 0.5 x 1.8 x 1.4, front +X).
static func dress_reboot(item: Interactable) -> void:
	var m := _materials()
	var holder := _equipment_holder(item, m["paint"], PI * 0.5)
	var status := item.status_material()
	var f := 0.25
	box(holder, Vector3(0, -0.86, 0), Vector3(1.44, 0.08, 0.54), m["black"])
	box(holder, Vector3(0, 0.3, f + 0.004), Vector3(1.24, 0.5, 0.006), m["plate"])            # label plate
	box(holder, Vector3(0, 0.7, f + 0.002), Vector3(1.24, 0.3, 0.004), m["plate"])            # screen bezel
	box(holder, Vector3(0, 0.7, f + 0.005), Vector3(1.12, 0.22, 0.004), status)              # status screen
	var shelf := box(holder, Vector3(0, -0.1, f + 0.09), Vector3(1.0, 0.04, 0.2), m["paint_dark"], Vector3(0.35, 0, 0))
	box(shelf, Vector3(0, 0.025, 0.0), Vector3(0.7, 0.015, 0.14), m["black"])                 # keyboard
	for side in [-1.0, 1.0]:
		box(holder, Vector3(side * 0.34, -0.5, f + 0.003), Vector3(0.6, 0.5, 0.006), m["panel"])
		sphere(holder, Vector3(side * 0.55, 0.3, f + 0.02), 0.035, status)
	for i in 4:
		box(holder, Vector3(0, -0.72 - float(i) * 0.035, f + 0.008), Vector3(0.9, 0.015, 0.006), m["plate"])


## A gravity control lever box on the corridor wall (box 0.9 x 1.8 x 0.5, front -Z).
static func dress_gravity_switch(item: Interactable) -> void:
	var m := _materials()
	var holder := _equipment_holder(item, m["paint"], PI)
	var status := item.status_material()
	var f := 0.25
	box(holder, Vector3(0, -0.86, 0), Vector3(0.92, 0.08, 0.52), m["black"])
	for side in [-1.0, 1.0]:
		box(holder, Vector3(side * 0.42, 0.0, f + 0.003), Vector3(0.05, 1.7, 0.006), m["yellow"])   # hazard edges
	box(holder, Vector3(0, 0.45, f + 0.004), Vector3(0.76, 0.42, 0.006), m["plate"])
	box(holder, Vector3(0, 0.8, f + 0.004), Vector3(0.66, 0.06, 0.008), status)
	box(holder, Vector3(0, -0.12, f + 0.035), Vector3(0.3, 0.4, 0.07), m["paint_dark"])         # lever housing
	box(holder, Vector3(0, -0.05, f + 0.1), Vector3(0.06, 0.3, 0.06), m["yellow"], Vector3(0.5, 0, 0))   # lever
	box(holder, Vector3(0, 0.07, f + 0.17), Vector3(0.14, 0.06, 0.08), m["black"])              # grip
	sphere(holder, Vector3(0.24, 0.12, f + 0.02), 0.035, status)


static func _equipment_holder(item: Interactable, body: Material, yaw: float) -> Node3D:
	var mesh := item.use_equipment_body(body)
	var holder := Node3D.new()
	holder.name = "Equipment"
	holder.rotation.y = yaw
	mesh.add_child(holder)
	return holder


# --------------------------------------------------------------------------------------------
# The rooms.
# --------------------------------------------------------------------------------------------

## Dresses every room. `reactor_material` is the reactor core's glow (orange, cyan once repaired);
## the rings round the core share it.
static func dress_rooms(parent: Node3D, reactor_material: StandardMaterial3D) -> void:
	_quarters(parent, StationBuilder.BEDROOM_X)
	_power(parent, StationBuilder.ROOM_CENTERS_X["power"])
	_oxygen(parent, StationBuilder.ROOM_CENTERS_X["oxygen"])
	_comms(parent, StationBuilder.ROOM_CENTERS_X["comms"])
	_cooling(parent, StationBuilder.ROOM_CENTERS_X["cooling"], reactor_material)
	for cx in [StationBuilder.BEDROOM_X] + StationBuilder.ROOM_CENTERS_X.values():
		_ceiling_light(parent, float(cx))


## A recessed ceiling panel light and a neutral work light, so the room is not lit only in red.
static func _ceiling_light(parent: Node3D, cx: float) -> void:
	var m := _materials()
	for z in [-3.6, -6.0]:
		box(parent, Vector3(cx, CEILING - 0.02, z), Vector3(1.2, 0.03, 0.5), m["paint_dark"])
		box(parent, Vector3(cx, CEILING - 0.04, z), Vector3(1.1, 0.02, 0.4), m["lamp"])
	var light := OmniLight3D.new()
	light.name = "FillLight"
	light.set_meta("fill_light", true)
	light.position = Vector3(cx, 2.7, ROOM_CENTER_Z)
	light.light_color = Color(0.95, 0.96, 1.0)
	light.light_energy = FILL_LIGHT_ENERGY
	light.omni_range = 6.5
	parent.add_child(light)


## Power: switchgear on both side walls, overhead cable trays, conduit down into each breaker, a
## rubber safety mat with a keep-clear line, and high-voltage signs.
static func _power(parent: Node3D, cx: float) -> void:
	var m := _materials()
	for side in [-1.0, 1.0]:
		for z in [ROOM_CENTER_Z + 0.9, ROOM_CENTER_Z - 0.5]:
			_switchgear(parent, Vector3(cx + side * 2.45, 0.0, z), side)
		_cable_tray(parent, cx + side * 2.15, -7.2, -2.0)
		_sign(parent, "DANGER\nHIGH VOLTAGE", Vector3(cx + side * (SIDE_FACE - 0.01), 2.3, ROOM_CENTER_Z + 0.2), -side * 90.0)
	# Conduit from the ceiling down into the top of each breaker.
	for i in Rules.BREAKER_COUNT:
		var x := cx + (float(i) - (Rules.BREAKER_COUNT - 1) * 0.5) * StationBuilder.BREAKER_SPACING
		cylinder(parent, Vector3(x, 2.05, BACK_FACE + 0.2), 0.04, 0.5, m["steel"])
		cylinder(parent, Vector3(x, 1.83, BACK_FACE + 0.2), 0.06, 0.06, m["paint_dark"])
	cylinder(parent, Vector3(cx, 2.3, BACK_FACE + 0.2), 0.05, 4.0, m["steel"], Vector3(0, 0, PI * 0.5))
	# A rubber mat in front of the breakers, with a yellow keep-clear line.
	box(parent, Vector3(cx, 0.008, -6.45), Vector3(3.8, 0.012, 0.9), m["black"])
	box(parent, Vector3(cx, 0.01, -5.95), Vector3(3.8, 0.014, 0.08), m["yellow"])
	_extinguisher(parent, Vector3(cx - SIDE_FACE + 0.12, 0.0, -2.2))


## One switchgear cabinet against a side wall (`side` -1 = west wall, so its front faces +X).
static func _switchgear(parent: Node3D, at: Vector3, side: float) -> void:
	var m := _materials()
	var body := solid_box(parent, "Cabinet", at + Vector3(0, 1.05, 0), Vector3(0.6, 2.1, 0.9), m["paint"])
	var front := -side * 0.3   # x offset of the front face, relative to the cabinet centre
	var out := -side           # which way the front faces
	box(body, Vector3(front + out * 0.004, 0.0, 0.0), Vector3(0.008, 1.9, 0.8), m["panel"])
	box(body, Vector3(front + out * 0.02, -0.1, 0.32), Vector3(0.03, 0.3, 0.03), m["black"])          # handle
	for i in 3:   # meter windows
		var dial := cylinder(body, Vector3(front + out * 0.01, 0.6, -0.25 + float(i) * 0.2), 0.06, 0.01, m["white"], Vector3(0, 0, PI * 0.5))
		box(dial, Vector3(0, 0.006, 0.02), Vector3(0.006, 0.004, 0.05), m["black"])
	var leds := [m["led_green"], m["led_green"], m["led_amber"], m["led_red"]]
	for i in leds.size():
		sphere(body, Vector3(front + out * 0.01, 0.35, -0.24 + float(i) * 0.12), 0.018, leds[i])
	box(body, Vector3(front + out * 0.009, 0.05, -0.2), Vector3(0.004, 0.14, 0.16), m["yellow"])      # warning sticker
	for i in 5:
		box(body, Vector3(front + out * 0.009, -0.6 - float(i) * 0.05, 0.0), Vector3(0.004, 0.02, 0.5), m["plate"])
	box(body, Vector3(0, -1.0, 0), Vector3(0.62, 0.1, 0.92), m["black"])


## A cable tray along a room (z from z_from to z_to) carrying three cables.
static func _cable_tray(parent: Node3D, x: float, z_from: float, z_to: float) -> void:
	var m := _materials()
	var length := absf(z_to - z_from)
	var mid := (z_from + z_to) * 0.5
	box(parent, Vector3(x, TRAY_Y, mid), Vector3(0.3, 0.02, length), m["steel"])
	for edge in [-0.15, 0.15]:
		box(parent, Vector3(x + edge, TRAY_Y + 0.04, mid), Vector3(0.015, 0.08, length), m["steel"])
	var cables := [m["black"], m["cable_red"], m["cable_grey"]]
	for i in cables.size():
		cylinder(parent, Vector3(x - 0.08 + float(i) * 0.08, TRAY_Y + 0.035, mid), 0.03, length, cables[i], Vector3(PI * 0.5, 0, 0))
	for z in [z_from + 0.3, mid, z_to - 0.3]:   # hangers up to the ceiling
		box(parent, Vector3(x, (TRAY_Y + CEILING) * 0.5, z), Vector3(0.02, CEILING - TRAY_Y, 0.02), m["steel"])


## Oxygen: racks of oxygen (green) and nitrogen (grey) cylinders on the side walls, a valve
## manifold along the back wall feeding the console, gauges and handwheels.
static func _oxygen(parent: Node3D, cx: float) -> void:
	var m := _materials()
	for side in [-1.0, 1.0]:
		var tank: Material = m["green_tank"] if side < 0.0 else m["grey_tank"]
		var gas: String = "O2" if side < 0.0 else "N2"
		var x: float = cx + side * 2.45
		for z in [ROOM_CENTER_Z + 0.8, ROOM_CENTER_Z - 0.7]:
			_cylinder_rack(parent, Vector3(x, 0.0, z), tank, gas, side)
		# A pipe from the cylinders along the side wall to the back corner, then across the back wall.
		cylinder(parent, Vector3(cx + side * 2.65, 2.05, -5.2), 0.045, 4.2, m["steel"], Vector3(PI * 0.5, 0, 0))
	cylinder(parent, Vector3(cx, 2.05, BACK_FACE + 0.15), 0.06, 5.4, m["steel"], Vector3(0, 0, PI * 0.5))
	for x_offset in [-0.4, 0.4]:   # drops into the console
		cylinder(parent, Vector3(cx + x_offset, 1.95, BACK_FACE + 0.15), 0.04, 0.2, m["steel"])
	for x_offset in [-1.6, 1.6]:   # handwheel valves on the manifold
		cylinder(parent, Vector3(cx + x_offset, 2.05, BACK_FACE + 0.15), 0.08, 0.16, m["paint_dark"], Vector3(0, 0, PI * 0.5))
		torus(parent, Vector3(cx + x_offset, 2.05, BACK_FACE + 0.3), 0.1, 0.018, m["red"], Vector3(PI * 0.5, 0, 0))
	for x_offset in [-0.95, 0.95]:  # pressure gauges
		_gauge(parent, Vector3(cx + x_offset, 1.75, BACK_FACE + 0.02))


## Three gas cylinders chained in a frame against a side wall.
static func _cylinder_rack(parent: Node3D, at: Vector3, tank_material: Material, gas: String, side: float) -> void:
	var m := _materials()
	var rack := solid_box(parent, "CylinderRack", at + Vector3(side * 0.05, 0.8, 0), Vector3(0.5, 1.6, 0.9), null)
	for i in 3:
		var z := -0.28 + float(i) * 0.28
		cylinder(rack, Vector3(-side * 0.02, -0.08, z), 0.12, 1.4, tank_material)
		cylinder(rack, Vector3(-side * 0.02, 0.66, z), 0.08, 0.1, m["white"])         # shoulder
		cylinder(rack, Vector3(-side * 0.02, 0.76, z), 0.025, 0.1, m["steel"])        # valve
		torus(rack, Vector3(-side * 0.02, 0.81, z), 0.04, 0.008, m["black"])
		label(rack, gas, Vector3(-side * 0.15, 0.1, z), 22, Color(1, 1, 1, 0.9), -side * 90.0, 0)
	for y in [-0.3, 0.35]:   # the frame's restraining bars
		box(rack, Vector3(-side * 0.16, y, 0), Vector3(0.03, 0.04, 0.9), m["yellow"])
	for z in [-0.45, 0.45]:
		box(rack, Vector3(side * 0.05, 0.0, z), Vector3(0.4, 1.6, 0.03), m["paint_dark"])
	box(rack, Vector3(side * 0.05, -0.79, 0), Vector3(0.45, 0.03, 0.9), m["paint_dark"])


## A round pressure gauge on the wall (facing +Z).
static func _gauge(parent: Node3D, at: Vector3) -> void:
	var m := _materials()
	var rim := cylinder(parent, at, 0.11, 0.04, m["steel"], Vector3(PI * 0.5, 0, 0))
	cylinder(rim, Vector3(0, 0.021, 0), 0.095, 0.004, m["white"])
	box(rim, Vector3(0.03, 0.025, -0.02), Vector3(0.07, 0.004, 0.008), m["red"], Vector3(0, 0.7, 0))


## Comms: server racks with rows of lights, a radio desk with monitors and a chair, and a cable
## tray carrying the antenna feeds.
static func _comms(parent: Node3D, cx: float) -> void:
	var m := _materials()
	for side in [-1.0, 1.0]:
		for z in [ROOM_CENTER_Z + 0.9, ROOM_CENTER_Z - 0.5]:
			_server_rack(parent, Vector3(cx + side * 2.45, 0.0, z), side, int(z * 10.0 + side * 3.0))
		_cable_tray(parent, cx + side * 2.15, -7.2, -2.0)
	# A radio desk in the south-west corner, beside the door.
	var desk_x := cx - 2.45
	solid_box(parent, "RadioDesk", Vector3(desk_x, 0.74, -2.35), Vector3(0.7, 0.04, 1.2), m["paint_dark"])
	for z in [-1.85, -2.85]:
		box(parent, Vector3(desk_x, 0.36, z), Vector3(0.6, 0.72, 0.04), m["paint"])
	for i in 2:
		var mz := -2.05 - float(i) * 0.6
		box(parent, Vector3(desk_x - 0.18, 1.0, mz), Vector3(0.04, 0.32, 0.5), m["black"])
		box(parent, Vector3(desk_x - 0.155, 1.0, mz), Vector3(0.004, 0.27, 0.45), m["screen"])
		box(parent, Vector3(desk_x - 0.2, 0.8, mz), Vector3(0.12, 0.08, 0.06), m["black"])
	box(parent, Vector3(desk_x + 0.05, 0.77, -2.35), Vector3(0.16, 0.02, 0.42), m["black"])          # keyboard
	box(parent, Vector3(desk_x - 0.2, 0.84, -2.35), Vector3(0.26, 0.16, 0.3), m["paint_dark"])        # radio set
	for i in 3:
		cylinder(parent, Vector3(desk_x - 0.06, 0.84, -2.45 + float(i) * 0.1), 0.02, 0.03, m["steel"], Vector3(0, 0, PI * 0.5))
	ModelKit.place(parent, "chair-cushion", Vector3(desk_x + 0.6, 0.0, -2.35), -90.0, 1.7, false)


## A server rack against a side wall, its front facing the room, with rows of drives and lights.
static func _server_rack(parent: Node3D, at: Vector3, side: float, seed_value: int) -> void:
	var m := _materials()
	var rack := solid_box(parent, "Rack", at + Vector3(0, 1.0, 0), Vector3(0.6, 2.0, 0.8), m["black"])
	var front := -side * 0.3
	var out := -side
	var lights := [m["led_green"], m["led_blue"], m["led_amber"], m["led_green"]]
	for i in 12:
		var y := -0.8 + float(i) * 0.14
		box(rack, Vector3(front + out * 0.005, y, 0), Vector3(0.01, 0.11, 0.7), m["paint_dark"] if i % 3 != 0 else m["paint"])
		for j in 3:
			var pick: int = absi(seed_value + i * 7 + j * 3) % lights.size()
			box(rack, Vector3(front + out * 0.012, y, -0.28 + float(j) * 0.05), Vector3(0.006, 0.02, 0.02), lights[pick])
		box(rack, Vector3(front + out * 0.012, y, 0.2), Vector3(0.006, 0.07, 0.22), m["plate"])      # vent
	box(rack, Vector3(front + out * 0.03, 0.0, 0.37), Vector3(0.03, 1.8, 0.03), m["steel"])           # door hinge rail


## Cooling: the reactor core in a steel cage with caps, a hazard ring on the floor, insulated
## coolant lines, a finned heat exchanger on the east wall and a pump.
static func _cooling(parent: Node3D, cx: float, reactor_material: StandardMaterial3D) -> void:
	var m := _materials()
	var core := Vector3(cx - 2.0, 0.0, ROOM_CENTER_Z)
	# Rings round the core share its glow (they turn cyan with the repair).
	for ring_y in [0.65, 1.45, 2.25]:
		cylinder(parent, core + Vector3(0, ring_y, 0), 0.62, 0.07, reactor_material)
	cylinder(parent, core + Vector3(0, 2.78, 0), 0.7, 0.16, m["paint_dark"])          # top cap
	cylinder(parent, core + Vector3(0, 0.36, 0), 0.7, 0.12, m["paint_dark"])          # bottom cap
	for i in 8:                                                                         # cage bars
		var angle := TAU * float(i) / 8.0
		cylinder(parent, core + Vector3(cos(angle) * 0.68, 1.57, sin(angle) * 0.68), 0.025, 2.3, m["steel"])
	cylinder(parent, core + Vector3(0, 0.012, 0), 1.0, 0.012, m["yellow"])            # hazard ring
	cylinder(parent, core + Vector3(0, 0.014, 0), 0.85, 0.012, m["black"])
	# Coolant lines: up from the cap, along the ceiling to the heat exchanger.
	for z_offset in [-0.3, 0.3]:
		cylinder(parent, core + Vector3(0.3, 2.9, z_offset), 0.07, 0.24, m["blue_pipe"])
		cylinder(parent, Vector3(cx + 0.15, 2.95, ROOM_CENTER_Z + z_offset), 0.07, 4.3, m["blue_pipe"], Vector3(0, 0, PI * 0.5))
	# The heat exchanger on the east wall: a cabinet with cooling fins.
	var hx := solid_box(parent, "HeatExchanger", Vector3(cx + 2.5, 1.2, ROOM_CENTER_Z), Vector3(0.6, 2.4, 1.4), m["paint"])
	for i in 18:
		box(hx, Vector3(-0.31, -0.4, -0.6 + float(i) * 0.07), Vector3(0.04, 1.3, 0.012), m["steel"])
	box(hx, Vector3(-0.305, 0.65, 0), Vector3(0.01, 0.4, 1.0), m["plate"])
	label(hx, "HEAT EXCHANGER", Vector3(-0.315, 0.65, 0), 20, Color(0.75, 0.9, 1.0), -90.0, 4)
	for z_offset in [-0.3, 0.3]:
		cylinder(hx, Vector3(-0.2, 1.42, z_offset), 0.07, 0.45, m["blue_pipe"])
	# A coolant pump: a motor on a skid, with pipes to the exchanger.
	var pump_at := Vector3(cx + 2.35, 0.0, -6.0)
	solid_box(parent, "PumpSkid", pump_at + Vector3(0, 0.08, 0), Vector3(0.8, 0.16, 0.9), m["paint_dark"])
	cylinder(parent, pump_at + Vector3(0, 0.45, 0.1), 0.2, 0.5, m["blue_pipe"], Vector3(PI * 0.5, 0, 0))
	cylinder(parent, pump_at + Vector3(0, 0.45, -0.25), 0.16, 0.2, m["steel"], Vector3(PI * 0.5, 0, 0))
	cylinder(parent, pump_at + Vector3(0.15, 0.85, 0.3), 0.06, 0.8, m["blue_pipe"])
	_gauge(parent, Vector3(cx + 1.2, 1.7, BACK_FACE + 0.02))


## Crew quarters: detailed lockers, a desk with a shelf of books, a rug, a wall clock and a poster.
static func _quarters(parent: Node3D, cx: float) -> void:
	var m := _materials()
	var bunk_z := StationBuilder.BUNK_Z
	# Locker doors, vents, handles and name tags on the three lockers (built by StationBuilder).
	for i in 3:
		var z := bunk_z - 1.3 + float(i) * 1.0
		var front := cx + 2.6 - 0.25
		box(parent, Vector3(front - 0.004, 0.95, z), Vector3(0.008, 1.8, 0.72), m["panel"])
		box(parent, Vector3(front - 0.02, 0.95, z + 0.28), Vector3(0.03, 0.2, 0.03), m["black"])
		for v in 4:
			box(parent, Vector3(front - 0.01, 1.6 + float(v) * 0.04, z), Vector3(0.004, 0.015, 0.4), m["plate"])
		box(parent, Vector3(front - 0.01, 1.35, z), Vector3(0.004, 0.06, 0.2), m["white"])
	# The desk (StationBuilder's table) gets a wooden top and a shelf of books above it.
	box(parent, Vector3(cx + 0.9, 0.81, BACK_FACE + 0.45), Vector3(1.04, 0.03, 0.64), m["wood"])
	box(parent, Vector3(cx + 0.9, 1.55, BACK_FACE + 0.12), Vector3(1.0, 0.03, 0.24), m["wood"])
	var book_colours := [Color(0.6, 0.15, 0.12), Color(0.15, 0.3, 0.55), Color(0.85, 0.7, 0.3), Color(0.2, 0.45, 0.3), Color(0.5, 0.5, 0.55)]
	var bx := cx + 0.5
	for i in 9:
		var height := 0.18 + 0.04 * float((i * 5) % 3)
		box(parent, Vector3(bx, 1.565 + height * 0.5, BACK_FACE + 0.12), Vector3(0.04, height, 0.16), paint(book_colours[i % book_colours.size()], 0.0, 0.8))
		bx += 0.05
	cylinder(parent, Vector3(cx + 1.3, 0.87, BACK_FACE + 0.4), 0.04, 0.09, m["white"])     # a mug
	box(parent, Vector3(cx + 0.4, 0.84, BACK_FACE + 0.35), Vector3(0.2, 0.02, 0.28), m["white"])   # papers
	# A rug, a wall clock and a poster of Earth.
	box(parent, Vector3(cx + 0.6, 0.026, ROOM_CENTER_Z), Vector3(1.6, 0.01, 2.2), m["fabric"])
	var clock := cylinder(parent, Vector3(cx - 0.6, 2.35, BACK_FACE + 0.02), 0.16, 0.03, m["white"], Vector3(PI * 0.5, 0, 0))
	box(clock, Vector3(0, 0.017, -0.05), Vector3(0.012, 0.004, 0.1), m["black"])
	box(clock, Vector3(0.03, 0.017, 0), Vector3(0.07, 0.004, 0.012), m["black"])
	box(parent, Vector3(cx + 0.9, 2.2, BACK_FACE + 0.01), Vector3(0.7, 0.5, 0.01), m["paint_dark"])
	sphere(parent, Vector3(cx + 0.9, 2.2, BACK_FACE + 0.02), 0.17, glow(Color(0.25, 0.5, 0.9), 0.4))
	ModelKit.place(parent, "computer-screen", Vector3(cx + 0.9, 0.82, BACK_FACE + 0.35), 0.0, 0.9, false)
	ModelKit.place(parent, "chair-cushion", Vector3(cx + 0.9, 0.0, BACK_FACE + 1.2), 180.0, 1.7, false)


## A fire extinguisher on its wall bracket.
static func _extinguisher(parent: Node3D, at: Vector3) -> void:
	var m := _materials()
	cylinder(parent, at + Vector3(0, 0.45, 0), 0.08, 0.5, m["red"])
	cylinder(parent, at + Vector3(0, 0.74, 0), 0.03, 0.08, m["black"])
	box(parent, at + Vector3(0.04, 0.78, 0), Vector3(0.1, 0.02, 0.03), m["black"])
	box(parent, at + Vector3(-0.09, 0.45, 0), Vector3(0.02, 0.3, 0.12), m["steel"])


## A yellow warning sign with black text, on a wall (yaw turns its face).
static func _sign(parent: Node3D, text: String, at: Vector3, yaw_degrees: float) -> void:
	var m := _materials()
	var plate := box(parent, at, Vector3(0.7, 0.36, 0.01), m["yellow"], Vector3(0, deg_to_rad(yaw_degrees), 0))
	label(plate, text, Vector3(0, 0, 0.008), 20, Color(0.05, 0.05, 0.05), 0.0, 0)


# --------------------------------------------------------------------------------------------
# Building blocks.
# --------------------------------------------------------------------------------------------

static func paint(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material


static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


## A drawn-only box (no collision).
static func box(parent: Node3D, center: Vector3, size: Vector3, material: Material, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _instance(parent, mesh, center, material, rotation)


## A box the player collides with. With a null material it is invisible (a collider for its children).
static func solid_box(parent: Node3D, node_name: String, center: Vector3, size: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = center
	body.collision_layer = Rules.LAYER_WORLD
	body.collision_mask = 0
	if material != null:
		var mesh := BoxMesh.new()
		mesh.size = size
		_instance(body, mesh, Vector3.ZERO, material, Vector3.ZERO)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	return body


static func cylinder(parent: Node3D, center: Vector3, radius: float, height: float, material: Material, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 1
	return _instance(parent, mesh, center, material, rotation)


static func sphere(parent: Node3D, center: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	return _instance(parent, mesh, center, material, Vector3.ZERO)


## A ring (handwheels, collars). Lies flat (in the XZ plane) unless rotated.
static func torus(parent: Node3D, center: Vector3, radius: float, thickness: float, material: Material, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	mesh.rings = 16
	mesh.ring_segments = 8
	return _instance(parent, mesh, center, material, rotation)


static func label(parent: Node3D, text: String, position: Vector3, font_size: int, color: Color, yaw_degrees: float, outline: int) -> Label3D:
	var text_label := Label3D.new()
	text_label.text = text
	text_label.position = position
	text_label.rotation.y = deg_to_rad(yaw_degrees)
	text_label.font_size = font_size
	text_label.pixel_size = 0.004
	text_label.modulate = color
	text_label.outline_size = outline
	parent.add_child(text_label)
	return text_label


static func _instance(parent: Node3D, mesh: Mesh, center: Vector3, material: Material, rotation: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = "Detail"
	instance.mesh = mesh
	instance.material_override = material
	instance.position = center
	instance.rotation = rotation
	parent.add_child(instance)
	return instance
