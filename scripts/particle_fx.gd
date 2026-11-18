class_name ParticleFx
extends RefCounted
## Small soft-puff effects built from code (no art files): drifting gas puffs and glowing
## specks for zero gravity. A SoftPuffs node animates a handful of flat, camera-facing quads
## itself, which looks the same in every renderer (the engine's particle nodes drew a stray dark
## or bright ball at the emitter's centre here).

const SOFT_TEXTURE_SIZE := 64

static var _soft_texture: Texture2D = null


## A round dot that fades to nothing at its edge, so each puff looks soft.
static func soft_texture() -> Texture2D:
	if _soft_texture == null:
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		gradient.offsets = PackedFloat32Array([0.0, 1.0])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = SOFT_TEXTURE_SIZE
		texture.height = SOFT_TEXTURE_SIZE
		_soft_texture = texture
	return _soft_texture


## Makes an emitter that is off until `emitting` is set to true. `colour.a` is the strongest a
## puff gets; `box` is the full size of the area the puffs appear in; `rise` is the upward speed.
static func make(emitter_name: String, colour: Color, box: Vector3, amount: int, lifetime: float,
		size_min: float, size_max: float, rise: float, _additive: bool = false) -> SoftPuffs:
	var puffs := SoftPuffs.new()
	puffs.name = emitter_name
	puffs.setup(colour, box, amount, lifetime, size_min, size_max, rise)
	return puffs
