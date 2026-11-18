class_name HazardZone
extends Area3D
## A corridor gas vent. It cycles through quiet, warning and venting. Standing in it while it
## is VENTING drains reserve time; being in it while quiet or in warning is safe, so the
## player can wait for the right moment. The zone only reports damage with a signal;
## GameManager decides what it costs.

signal hit(kind: String, seconds: float, first: bool)

enum Phase { OFF, WARN, ON }

const KIND_GAS := "gas"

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
var _puffs: CPUParticles3D           # drifting green gas while venting
var _wisps: CPUParticles3D           # a few amber wisps during the warning
var _phase_label: Label3D
var cues: bool = true               ## show a word (WAIT / SOON / GAS!) beside the lamp colour


## `phase_offset` shifts where in its cycle the vent starts, in seconds.
static func create(zone_size: Vector3, at: Vector3, phase_offset: float, shift: int = 1, extra_quiet: float = 0.0, venting_factor: float = 1.0) -> HazardZone:
	var zone := HazardZone.new()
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
	var lamp := BoxMesh.new()
	lamp.size = Vector3(0.5, 0.18, 0.5)
	var lamp_mesh := MeshInstance3D.new()
	lamp_mesh.mesh = lamp
	lamp_mesh.material_override = _lamp_material
	lamp_mesh.position = Vector3(0.0, size.y * 0.5 - 0.15, 0.0)
	add_child(lamp_mesh)
	# A word under the lamp, for players who cannot tell grey, amber and red apart.
	_phase_label = Label3D.new()
	_phase_label.font_size = 26
	_phase_label.pixel_size = 0.006
	_phase_label.outline_size = 8
	_phase_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_phase_label.no_depth_test = false
	_phase_label.position = Vector3(0.0, size.y * 0.5 - 0.5, 0.0)
	add_child(_phase_label)

	# A very faint haze filling the corridor section (the drifting puffs below carry the look, so the box edges stay hidden).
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

	_light = OmniLight3D.new()
	_light.omni_range = 6.0
	_light.light_color = Color(0.3, 1.0, 0.45)
	add_child(_light)

	# Particles: soft green puffs roll through the venting zone; a few amber wisps warn first.
	_puffs = ParticleFx.make("GasPuffs", Color(0.3, 0.85, 0.45, 0.32), size * Vector3(0.95, 0.7, 0.9), 40, 2.8, 1.1, 2.2, 0.35, false)
	_puffs.position.y = -size.y * 0.2
	add_child(_puffs)
	_wisps = ParticleFx.make("GasWisps", Color(0.85, 0.65, 0.2, 0.22), size * Vector3(0.9, 0.4, 0.8), 10, 2.4, 0.7, 1.4, 0.25, false)
	_wisps.position.y = -size.y * 0.3
	add_child(_wisps)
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
			_cloud_material.albedo_color = Color(1.0, 0.8, 0.2, 0.02 + 0.03 * pulse)
		Phase.ON:
			_cloud_material.albedo_color = Color(0.3, 1.0, 0.45, 0.07 + 0.03 * pulse)
	_light.light_energy = 0.9 if current == Phase.ON else 0.0
	_puffs.emitting = current == Phase.ON
	_wisps.emitting = current == Phase.WARN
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
