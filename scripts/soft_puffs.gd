class_name SoftPuffs
extends Node3D
## A cloud of soft puffs that drift upward, grow, and fade in and out. Each puff is a flat
## camera-facing quad with a soft round texture. Turn `emitting` on to show the cloud; it fades
## in and out smoothly. Purely visual.

const FADE_SPEED := 1.5               ## how fast the whole cloud fades in or out (per second)
const SWAY := 0.25                    ## sideways wobble in metres
const NEAR_FADE_START := 0.8          ## closer than this (metres from the camera) a puff is invisible
const NEAR_FADE_END := 3.0            ## and it is fully solid again from here

var emitting: bool = false
var fade_speed: float = FADE_SPEED     ## a slower fade makes the cloud linger after it stops (gas haze)
var fall: bool = false                 ## puffs sink instead of rising (cold, heavy gas)

var _strength: float = 0.0
var _time: float = 0.0
var _lifetime: float = 3.0
var _size_min: float = 0.5
var _size_max: float = 1.0
var _rise: float = 0.3
var _peak: float = 0.3
var _puffs: Array[MeshInstance3D] = []
var _bases: Array[Vector3] = []
var _offsets: Array[float] = []
var _sizes: Array[float] = []


func setup(colour: Color, box: Vector3, amount: int, lifetime: float, size_min: float, size_max: float, rise: float) -> void:
	_lifetime = maxf(lifetime, 0.1)
	_size_min = size_min
	_size_max = size_max
	_rise = rise
	_peak = colour.a
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.albedo_texture = ParticleFx.soft_texture()
	material.albedo_color = Color(colour, 1.0)
	# Puffs right in front of the camera fade out, so a cloud never blanks the whole screen.
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = NEAR_FADE_START
	material.distance_fade_max_distance = NEAR_FADE_END
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = material
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name) ^ amount   # the same cloud every time, with no random calls in game logic
	for i in amount:
		var puff := MeshInstance3D.new()
		puff.mesh = quad
		puff.transparency = 1.0
		add_child(puff)
		_puffs.append(puff)
		_bases.append(Vector3(rng.randf_range(-0.5, 0.5) * box.x, rng.randf_range(-0.5, 0.5) * box.y, rng.randf_range(-0.5, 0.5) * box.z))
		_offsets.append(float(i) / float(amount))
		_sizes.append(rng.randf())
	visible = false


## Uses another puff texture (for example ParticleFx.mist_texture() for gas).
func use_texture(texture: Texture2D) -> void:
	if not _puffs.is_empty():
		((_puffs[0].mesh as QuadMesh).material as StandardMaterial3D).albedo_texture = texture


## Puffs closer than `start` metres to the camera are invisible, fully drawn from `end`.
func set_near_fade(start: float, end: float) -> void:
	if not _puffs.is_empty():
		var material := (_puffs[0].mesh as QuadMesh).material as StandardMaterial3D
		material.distance_fade_min_distance = start
		material.distance_fade_max_distance = end


func _process(delta: float) -> void:
	_strength = move_toward(_strength, 1.0 if emitting else 0.0, fade_speed * delta)
	visible = _strength > 0.01
	if not visible:
		return
	_time += delta
	for i in _puffs.size():
		var age := fposmod(_time / _lifetime + _offsets[i], 1.0)        # 0 = just born, 1 = gone
		var fade := sin(PI * age)                                       # fades in, then out
		var size := lerpf(_size_min, _size_max, _sizes[i]) * (0.6 + 0.4 * age)
		var sway := Vector3(sin(_time * 0.7 + float(i)), 0.0, cos(_time * 0.6 + float(i) * 1.7)) * SWAY
		var drift := _rise * _lifetime * (age - 0.5) * (-1.0 if fall else 1.0)
		_puffs[i].position = _bases[i] + Vector3(0.0, drift, 0.0) + sway
		_puffs[i].scale = Vector3.ONE * size
		_puffs[i].transparency = 1.0 - _peak * fade * _strength
