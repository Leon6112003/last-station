class_name HazardZone
extends Area3D
## A corridor gas vent. It cycles through quiet, warning and venting. Standing in it while it
## is VENTING drains reserve time; being in it while quiet or in warning is safe, so the
## player can wait for the right moment. The zone only reports damage with a signal;
## GameManager decides what it costs.

signal hit(kind: String, seconds: float, first: bool)

enum Phase { OFF, WARN, ON }

const KIND_GAS := "gas"
const JET_PUFFS := 64               # many thin puffs, so the jet reads as one stream (fewer looked like beads)
const JET_PEAK := 0.24               # the strongest one vapour puff gets (they overlap, so keep it thin)
const LABEL_PIXEL_SIZE := 0.0024    # the GAS word keeps the same size on screen near or far (it grew huge underneath)
const HAZE_PEAK := 0.08             # the haze is only a faint veil
const HAZE_FADE_SPEED := 0.6        # the haze clears over a second or two after the jet stops

var kind: String = KIND_GAS
var size: Vector3 = Vector3(6.0, 2.8, 3.0)

var sealed: bool = false             ## sealed for good (the system that feeds it was repaired)
var off_extra: float = 0.0           ## extra quiet seconds in each cycle (room leaks are kinder than the corridor vents)
var on_factor: float = 1.0           ## the venting time is multiplied by this
var run: int = 1                     # the shift: later shifts have shorter quiet spells and longer venting
var _time: float = 0.0
var _exposed: bool = false           # already reported damage during this stay
var _cloud_material: StandardMaterial3D
var _lamp_material: StandardMaterial3D
var _light: OmniLight3D
var _jet: GasJet               # the white vapour jet from the cracked pipe (sputters in the warning)
var _haze: SoftPuffs            # thin white haze spreading through the zone, lingering a moment after
var leak_from := Vector3.ZERO   ## where the crack is, relative to the zone's centre (set before _build)
var leak_dir := Vector3.DOWN    ## which way the gas sprays out of it
var crack_center := Vector3.ZERO   ## the middle of the cracked pipe (the frost sleeve sits round it)
var crack_axis := Vector3.RIGHT    ## the direction the cracked pipe runs
var crack_radius: float = 0.1      ## the cracked pipe's radius
var _phase_label: Label3D
var cues: bool = true               ## show a word (WAIT / SOON / GAS!) beside the lamp colour


## `phase_offset` shifts where in its cycle the vent starts, in seconds.
## `pipe` is the centre of the cracked pipe, relative to the zone's centre, `spray` the way the gas
## points out of the crack, and `pipe_axis` / `pipe_radius` the pipe's direction and size (by default
## a pipe along the middle of the ceiling, spraying straight down).
static func create(zone_size: Vector3, at: Vector3, phase_offset: float, shift: int = 1, extra_quiet: float = 0.0, venting_factor: float = 1.0,
		pipe: Vector3 = Vector3.INF, spray: Vector3 = Vector3.DOWN, pipe_axis: Vector3 = Vector3.RIGHT, pipe_radius: float = 0.1) -> HazardZone:
	var zone := HazardZone.new()
	zone.crack_center = pipe if pipe != Vector3.INF else Vector3(0.0, zone_size.y * 0.5 - 0.2, 0.0)
	zone.crack_axis = pipe_axis.normalized()
	zone.crack_radius = pipe_radius
	zone.leak_dir = spray.normalized()
	# The gas leaves the pipe's surface on the side it sprays toward.
	var outward := (zone.leak_dir - zone.crack_axis * zone.leak_dir.dot(zone.crack_axis)).normalized()
	zone.leak_from = zone.crack_center + outward * pipe_radius
	zone.run = shift
	zone.off_extra = extra_quiet
	zone.on_factor = venting_factor
	zone.size = zone_size
	zone.position = at
	zone._time = phase_offset
	zone.name = "Gas"
	zone._build()
	return zone


func _quiet_seconds() -> float:
	return Rules.gas_off_seconds(run) + off_extra


func _venting_seconds() -> float:
	return Rules.gas_on_seconds(run) * on_factor


func cycle_seconds() -> float:
	return _quiet_seconds() + Rules.GAS_WARN_SECONDS + _venting_seconds()


func phase() -> Phase:
	if sealed:
		return Phase.OFF
	var t := fposmod(_time, cycle_seconds())
	if t < _quiet_seconds():
		return Phase.OFF
	if t < _quiet_seconds() + Rules.GAS_WARN_SECONDS:
		return Phase.WARN
	return Phase.ON


## Seals the vent for good. It never vents again this shift.
func seal() -> void:
	sealed = true
	_exposed = false
	_update_visuals()


func is_active() -> bool:
	return phase() == Phase.ON


func _build() -> void:
	collision_layer = 0
	collision_mask = Rules.LAYER_PLAYER
	monitoring = true
	monitorable = false
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)

	# A status lamp on the ceiling above the zone: grey (quiet), amber (warning), red (venting).
	_lamp_material = StandardMaterial3D.new()
	_lamp_material.emission_enabled = true
	# A small round beacon on a dark base (a big glowing box looked odd from underneath).
	var lamp := SphereMesh.new()
	lamp.radius = 0.13
	lamp.height = 0.2
	lamp.is_hemisphere = false
	var lamp_mesh := MeshInstance3D.new()
	lamp_mesh.mesh = lamp
	lamp_mesh.material_override = _lamp_material
	lamp_mesh.position = Vector3(0.0, size.y * 0.5 - 0.12, 0.0)
	add_child(lamp_mesh)
	var base := CylinderMesh.new()
	base.top_radius = 0.16
	base.bottom_radius = 0.16
	base.height = 0.05
	var base_material := StandardMaterial3D.new()
	base_material.albedo_color = Color(0.12, 0.13, 0.16)
	var base_mesh := MeshInstance3D.new()
	base_mesh.mesh = base
	base_mesh.material_override = base_material
	base_mesh.position = Vector3(0.0, size.y * 0.5 - 0.03, 0.0)
	add_child(base_mesh)
	# A word under the lamp, for players who cannot tell grey, amber and red apart.
	_phase_label = Label3D.new()
	_phase_label.font_size = 26
	_phase_label.fixed_size = true
	_phase_label.pixel_size = LABEL_PIXEL_SIZE
	_phase_label.outline_size = 8
	_phase_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_phase_label.no_depth_test = false
	_phase_label.position = Vector3(0.0, size.y * 0.5 - 0.5, 0.0)
	add_child(_phase_label)

	# A very faint haze filling the whole zone, so its extent reads while it vents.
	_cloud_material = StandardMaterial3D.new()
	_cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cloud_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cloud := BoxMesh.new()
	cloud.size = size * Vector3(1.0, 0.96, 0.96)
	var cloud_mesh := MeshInstance3D.new()
	cloud_mesh.mesh = cloud
	cloud_mesh.material_override = _cloud_material
	add_child(cloud_mesh)

	# The warning light: amber while the valve sputters, pulsing red while it vents.
	_light = OmniLight3D.new()
	_light.omni_range = 6.0
	_light.position = leak_from
	add_child(_light)

	# The crack itself: a dark split ringed with frost where the cold gas escapes.
	_add_crack()
	# The jet out of the crack, and the haze it spreads through the zone (white: the escaping gas
	# cools as it expands, so moisture condenses into vapour; real leaks are not green).
	_jet = GasJet.new()
	_jet.name = "GasJet"
	_jet.position = leak_from
	add_child(_jet)
	_jet.setup(leak_dir, minf(size.y * 0.9, 2.6), 1.1, JET_PUFFS, Color(0.92, 0.95, 1.0), JET_PEAK)
	_haze = ParticleFx.make("GasHaze", Color(0.85, 0.88, 0.92, HAZE_PEAK), size * Vector3(0.95, 0.6, 0.9), 16, 4.0, 0.9, 1.7, 0.08, false)
	_haze.use_texture(ParticleFx.mist_texture())
	_haze.set_near_fade(1.2, 3.5)
	_haze.fall = true
	_haze.fade_speed = HAZE_FADE_SPEED
	_haze.position.y = -size.y * 0.15
	add_child(_haze)
	_update_visuals()


func _physics_process(delta: float) -> void:
	var inside := false
	for body in get_overlapping_bodies():
		if body is PlayerController:
			inside = true
	tick(delta, inside)


## Advances the cycle and applies damage. Separate from _physics_process so it can be tested
## without physics.
func tick(delta: float, player_inside: bool) -> void:
	_time += delta
	if not player_inside:
		_exposed = false
	if player_inside and is_active():
		hit.emit(kind, Rules.gas_drain() * delta, not _exposed)
		_exposed = true
	_update_visuals()


func _update_visuals() -> void:
	var current := phase()
	var pulse := 0.5 + 0.5 * sin(_time * 8.0)
	var lamp_color := Color(0.25, 0.27, 0.32)
	if current == Phase.WARN:
		lamp_color = Color(1.0, 0.7, 0.15)
	elif current == Phase.ON:
		lamp_color = Rules.COLOR_FAULT
	_lamp_material.albedo_color = lamp_color
	_lamp_material.emission = lamp_color
	_lamp_material.emission_energy_multiplier = 0.4 if current == Phase.OFF else 1.0 + pulse
	match current:
		Phase.OFF:
			_cloud_material.albedo_color = Color(0.3, 1.0, 0.45, 0.0)
		Phase.WARN:
			_cloud_material.albedo_color = Color(0.9, 0.92, 0.95, 0.0)
		Phase.ON:
			_cloud_material.albedo_color = Color(0.88, 0.9, 0.94, 0.05 + 0.02 * pulse)
	match current:
		Phase.ON:
			_light.light_color = Rules.COLOR_FAULT
			_light.light_energy = 0.6 + 0.8 * pulse
		Phase.WARN:
			_light.light_color = Color(1.0, 0.7, 0.15)
			_light.light_energy = 0.5
		_:
			_light.light_energy = 0.0
	_jet.intensity = 1.0 if current == Phase.ON else (0.35 if current == Phase.WARN else 0.0)
	_jet.sputter = current == Phase.WARN
	_haze.emitting = current == Phase.ON
	_phase_label.visible = cues
	match current:
		Phase.OFF:
			_phase_label.text = "GAS: SEALED" if sealed else "GAS: SAFE"
			_phase_label.modulate = Rules.COLOR_CYAN if sealed else Color(0.7, 0.75, 0.8)
		Phase.WARN:
			_phase_label.text = "GAS: SOON"
			_phase_label.modulate = Color(1.0, 0.8, 0.3)
		Phase.ON:
			_phase_label.text = "GAS: DANGER"
			_phase_label.modulate = Rules.COLOR_FAULT


## The damage the gas comes out of: a pipe joint that has failed. Two flanges have pulled apart
## unevenly (the gap is widest on the side the gas sprays from), some bolts are missing and one hangs
## loose, bits of torn metal stick out of the gap, and frost has built up in uneven patches with small
## icicles below. Placed from a seed made from the zone's position, so it never changes between runs
## and uses no game randomness.
func _add_crack() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(position.round()))
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.5, 0.52, 0.56)
	metal.metallic = 0.8
	metal.roughness = 0.35
	var torn := StandardMaterial3D.new()
	torn.albedo_color = Color(0.62, 0.6, 0.58)
	torn.metallic = 0.9
	torn.roughness = 0.25
	var frost := StandardMaterial3D.new()
	frost.albedo_color = Color(0.74, 0.79, 0.84)   # greyish rime, not bright white
	frost.roughness = 1.0
	var stain := StandardMaterial3D.new()
	stain.albedo_color = Color(0.12, 0.13, 0.14)
	stain.roughness = 0.2

	# A frame for the joint: x runs along the pipe, y points out of the crack (toward the jet).
	var along := crack_axis.normalized()
	var outward := (leak_from - crack_center).normalized()
	var frame := Node3D.new()
	frame.name = "LeakCrack"
	frame.position = crack_center
	frame.basis = Basis(along, outward, along.cross(outward)).orthonormalized()
	add_child(frame)
	var r := crack_radius
	var flange_radius := r + 0.045

	# The two flanges, tilted apart so the gap opens toward the leak side.
	for side in [-1.0, 1.0]:
		var flange := _crack_part(frame, _cylinder(flange_radius, 0.035), metal, Vector3(side * 0.045, side * 0.006, 0.0))
		flange.rotation = Vector3(0.0, 0.0, PI * 0.5 + side * 0.09)
		# Bolts round each flange: all six on one, only some left on the other.
		for b in 6:
			if side > 0.0 and b in [1, 2, 4]:
				continue
			var angle := TAU * float(b) / 6.0
			_crack_part(frame, _cylinder(0.012, 0.07), metal,
				Vector3(side * 0.045, cos(angle) * (flange_radius - 0.015), sin(angle) * (flange_radius - 0.015))).rotation = Vector3(0.0, 0.0, PI * 0.5)
	# One bolt hangs loose under the joint.
	_crack_part(frame, _cylinder(0.012, 0.07), metal, Vector3(0.07, -flange_radius - 0.02, 0.02)).rotation = Vector3(0.6, 0.0, 0.3)

	# Torn metal sticking out of the gap on the leak side.
	for t in 5:
		var shard := _crack_part(frame, _box(Vector3(rng.randf_range(0.02, 0.05), 0.004, rng.randf_range(0.02, 0.04))), torn,
			Vector3(rng.randf_range(-0.012, 0.012), r + rng.randf_range(0.0, 0.02), rng.randf_range(-0.06, 0.06)))
		shard.rotation = Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.9, 0.9))

	# Frost as a thin, patchy crust: soft-edged patches lying on the pipe that blend into one another
	# (crisp shapes looked like painted dots), densest at the gap and thinning out along the pipe.
	var rime := StandardMaterial3D.new()
	rime.albedo_texture = ParticleFx.mist_texture()
	rime.albedo_color = Color(0.88, 0.92, 0.97)
	rime.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rime.cull_mode = BaseMaterial3D.CULL_DISABLED
	rime.roughness = 1.0
	for f in 26:
		var spread := pow(rng.randf(), 1.5)                     # most frost close to the gap
		var along_offset := 0.25 * spread * (1.0 if rng.randf() < 0.5 else -1.0)
		var around := rng.randf_range(-2.2, 2.2) * (1.0 - 0.5 * spread)   # mostly on the leak side
		var normal := Vector3(0.0, cos(around), sin(around))
		var patch_mesh := QuadMesh.new()
		patch_mesh.size = Vector2(rng.randf_range(0.08, 0.2) * (1.0 - 0.5 * spread), rng.randf_range(0.06, 0.12))
		var patch := _crack_part(frame, patch_mesh, rime, Vector3(along_offset, 0.0, 0.0) + normal * (r + 0.003 + 0.001 * float(f % 3)))
		patch.basis = Basis(Vector3.RIGHT, normal.cross(Vector3.RIGHT), normal)
	for c in 3:
		var icicle := CylinderMesh.new()
		icicle.top_radius = 0.012
		icicle.bottom_radius = 0.0
		icicle.height = rng.randf_range(0.06, 0.13)
		var drip := MeshInstance3D.new()
		drip.mesh = icicle
		drip.material_override = frost
		add_child(drip)
		drip.position = crack_center + along * rng.randf_range(-0.15, 0.15) + Vector3.DOWN * (r + icicle.height * 0.5)
	# A dark wet streak on the pipe where the condensation runs off.
	_crack_part(frame, _sphere(1.0), stain, Vector3(rng.randf_range(0.1, 0.2), -r * 0.6, r * 0.8)).scale = Vector3(0.12, 0.01, 0.04)


func _crack_part(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part


func _cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	return mesh


func _box(box_size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	return mesh


func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	return mesh
