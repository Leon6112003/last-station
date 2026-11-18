class_name ParticleFx
extends RefCounted
## Small particle effects built from code (no art files): soft puffs for gas and glowing
## sparkles for zero gravity. They use CPUParticles3D, which works in the GL Compatibility renderer.

const SOFT_TEXTURE_SIZE := 64

static var _soft_texture: Texture2D = null


## A round dot that fades to nothing at its edge, so each particle looks like a soft puff of light.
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


## Makes an emitter that is off until `emitting` is set to true.
## `box` is the full size of the area the particles appear in; `rise` is the upward speed.
static func make(emitter_name: String, colour: Color, box: Vector3, amount: int, lifetime: float,
		size_min: float, size_max: float, rise: float, additive: bool) -> CPUParticles3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = soft_texture()
	material.no_depth_test = false
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = material

	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(colour, 0.0), colour, Color(colour, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])

	var particles := CPUParticles3D.new()
	particles.name = emitter_name
	particles.mesh = quad
	particles.emitting = false
	particles.amount = amount
	particles.lifetime = lifetime
	particles.local_coords = true
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = box * 0.5
	particles.direction = Vector3.UP
	particles.spread = 25.0
	particles.gravity = Vector3.ZERO
	particles.initial_velocity_min = rise * 0.6
	particles.initial_velocity_max = rise * 1.2
	particles.scale_amount_min = size_min
	particles.scale_amount_max = size_max
	particles.color_ramp = fade
	return particles
