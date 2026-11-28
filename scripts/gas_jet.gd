class_name GasJet
extends Node3D
## A jet of escaping gas from a cracked pipe, the way a pressurised leak looks on a station: a fast,
## narrow stream of white vapour (the gas cools as it expands, so moisture condenses) that slows,
## widens and thins as it travels, sinking a little because it is cold. Built from camera-facing soft
## puffs (like SoftPuffs), each born at the crack and carried along the jet. Purely visual.
##
## `intensity` is what the jet is doing: 0 = shut, 1 = full leak. `sputter` makes it hiss out in short
## irregular bursts (a valve about to let go). The jet fades in and out quickly, like a real valve.

const FADE_IN_SPEED := 4.0        # the jet starts almost at once...
const FADE_OUT_SPEED := 2.5       # ...and stops almost at once when the leak closes
const NEAR_FADE_START := 0.3      # puffs this close to the camera are invisible (so one never fills the screen)...
const NEAR_FADE_END := 1.3        # ...but the jet stays visible when you stand right by it
const SINK := 0.35                # metres the far end of the jet drops (cold gas is heavy)

var intensity: float = 0.0
var sputter: bool = false

var _shown: float = 0.0
var _time: float = 0.0
var _direction := Vector3.DOWN
var _length: float = 2.0
var _spread: float = 0.6
var _lifetime: float = 0.9
var _start_size: float = 0.2     # already a small burst of vapour at the crack (thinner read as a grey rope)
var _end_size: float = 0.75
var _peak: float = 0.5
var _side_a := Vector3.RIGHT
var _side_b := Vector3.BACK
var _puffs: Array[MeshInstance3D] = []
var _offsets: Array[float] = []
var _angles: Array[float] = []
var _wobbles: Array[float] = []


## `direction` is where the jet points, `length` how far it reaches (metres), `spread` how wide it is
## at the far end, `amount` how many puffs make it up, `peak` the strongest a puff gets (0 to 1).
func setup(direction: Vector3, length: float, spread: float, amount: int, colour: Color, peak: float) -> void:
	_direction = direction.normalized()
	_length = length
	_spread = spread
	_peak = peak
	_side_a = _direction.cross(Vector3.UP if absf(_direction.y) < 0.95 else Vector3.RIGHT).normalized()
	_side_b = _direction.cross(_side_a).normalized()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.albedo_texture = ParticleFx.mist_texture()
	material.albedo_color = Color(colour, 1.0)
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = NEAR_FADE_START
	material.distance_fade_max_distance = NEAR_FADE_END
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = material
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name) ^ amount   # the same jet every time; no random calls in game logic
	for i in amount:
		var puff := MeshInstance3D.new()
		puff.mesh = quad
		puff.transparency = 1.0
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puff)
		_puffs.append(puff)
		_offsets.append(float(i) / float(amount))
		_angles.append(rng.randf() * TAU)
		_wobbles.append(rng.randf_range(0.5, 1.0))
	visible = false


## How strong the jet is right now (0 to 1), after fading and sputtering.
func strength() -> float:
	return _shown


func _process(delta: float) -> void:
	_time += delta
	var target := intensity
	if sputter:
		# Short irregular bursts: two out-of-step waves make an uneven on-off hiss.
		var burst := sin(_time * 9.0) * sin(_time * 3.7 + 1.3)
		target *= 1.0 if burst > 0.25 else 0.0
	var speed := FADE_IN_SPEED if target > _shown else FADE_OUT_SPEED
	_shown = move_toward(_shown, target, speed * delta)
	visible = _shown > 0.01
	if not visible:
		return
	for i in _puffs.size():
		var age := fposmod(_time / _lifetime + _offsets[i], 1.0)       # 0 = leaving the crack, 1 = gone
		var travel := 1.0 - pow(1.0 - age, 2.0)                       # fast at the crack, slowing down
		var spread := _spread * travel * _wobbles[i]
		var around := _angles[i] + _time * 0.8
		var sideways := (_side_a * cos(around) + _side_b * sin(around)) * spread * 0.5
		# Turbulence: the stream frays and billows instead of running as a smooth tube.
		sideways += (_side_a * sin(_time * 6.1 + float(i) * 2.3) + _side_b * cos(_time * 5.3 + float(i) * 1.1)) * 0.12 * travel
		_puffs[i].position = _direction * _length * travel + sideways + Vector3.DOWN * SINK * age * age
		_puffs[i].scale = Vector3.ONE * lerpf(_start_size, _end_size, travel) * (0.75 + 0.5 * _wobbles[i])
		var fade_in := clampf(age / 0.08, 0.0, 1.0)
		var fade_out := pow(1.0 - age, 1.4)
		_puffs[i].transparency = 1.0 - _peak * fade_in * fade_out * _shown
