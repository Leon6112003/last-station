class_name EarthView
extends RefCounted
## The Earth seen through the corridor windows, made entirely in code (no image files):
## - a surface map drawn once from 3D noise on the sphere (so there is no seam): deep and shallow
##   ocean, green and brown land, sandy deserts near the equator and ice at the poles;
## - a cloud map from a second noise, drifting slowly over the surface;
## - a small shader that lights the globe from a fixed sun direction, so there is a day side and a
##   night side, with faint orange city lights on the night side's land;
## - a thin glowing atmosphere around the edge, brighter on the sunlit side.
## The maps are made once per game and reused.

const MAP_WIDTH := 768
const MAP_HEIGHT := 384
const SEA_LEVEL := 0.16           # noise above this is land (leaves about two thirds ocean)
const ICE_LATITUDE := 0.82        # |sin(latitude)| above this is ice
const SUN_DIRECTION := Vector3(-0.75, 0.35, -0.55)   # from the Earth toward the sun (lights the side facing the windows)
const SPIN_SPEED := 0.0025        # how fast the surface turns (map widths per second)
const CLOUD_DRIFT := 0.0012       # clouds drift a little faster than the ground turns

static var _surface: ImageTexture
static var _clouds: ImageTexture

const EARTH_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D surface : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_direction;
uniform float spin_speed;
uniform float cloud_drift;

varying vec3 world_normal;

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 ground_uv = UV + vec2(TIME * spin_speed, 0.0);
	vec4 ground = texture(surface, ground_uv);           // rgb colour, a = land mask
	float cloud = texture(clouds, UV + vec2(TIME * (spin_speed + cloud_drift), 0.0)).r;
	float sun = dot(normalize(world_normal), normalize(sun_direction));
	float day = smoothstep(-0.12, 0.2, sun);              // a soft dusk line
	float shade = 0.25 + 0.85 * clamp(sun, 0.0, 1.0);
	vec3 lit = mix(ground.rgb, vec3(0.97, 0.98, 1.0), cloud * 0.9) * shade;
	// The night side: almost black, with warm city lights on land (dimmed under clouds).
	float cities = ground.a * step(0.9, fract(sin(dot(floor(ground_uv * vec2(1600.0, 800.0)), vec2(12.9898, 78.233))) * 43758.5453));
	vec3 night = vec3(0.01, 0.015, 0.035) + vec3(1.0, 0.72, 0.35) * cities * 0.4 * (1.0 - cloud);
	vec3 colour = mix(night, lit, day);
	// A blue haze toward the edge of the disc (the atmosphere seen at a grazing angle), on the day side.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	colour += vec3(0.25, 0.5, 1.0) * rim * (0.2 + 0.8 * day) * 0.6;
	ALBEDO = colour;
}
"""

const ATMOSPHERE_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, cull_front, depth_draw_never;

uniform vec3 sun_direction;

varying vec3 world_normal;

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Seen from outside, the back faces of a slightly bigger sphere form a ring around the globe;
	// it fades out away from the edge and is stronger on the sunlit side.
	float edge = smoothstep(0.0, 0.35, abs(dot(NORMAL, VIEW)));
	float day = smoothstep(-0.3, 0.4, dot(normalize(world_normal), normalize(sun_direction)));
	ALBEDO = vec3(0.3, 0.6, 1.0) * edge * (0.25 + 0.9 * day);
}
"""


## Adds the Earth (globe and atmosphere) centred at `centre` with the given radius.
static func build(parent: Node3D, centre: Vector3, radius: float) -> Node3D:
	var earth := Node3D.new()
	earth.name = "Earth"
	earth.position = centre
	parent.add_child(earth)

	var globe_material := ShaderMaterial.new()
	var globe_shader := Shader.new()
	globe_shader.code = EARTH_SHADER
	globe_material.shader = globe_shader
	globe_material.set_shader_parameter("surface", surface_map())
	globe_material.set_shader_parameter("clouds", cloud_map())
	globe_material.set_shader_parameter("sun_direction", SUN_DIRECTION.normalized())
	globe_material.set_shader_parameter("spin_speed", SPIN_SPEED)
	globe_material.set_shader_parameter("cloud_drift", CLOUD_DRIFT)
	_sphere(earth, "Globe", radius, globe_material, 96, 48)

	var air_material := ShaderMaterial.new()
	var air_shader := Shader.new()
	air_shader.code = ATMOSPHERE_SHADER
	air_material.shader = air_shader
	air_material.set_shader_parameter("sun_direction", SUN_DIRECTION.normalized())
	_sphere(earth, "Atmosphere", radius * 1.06, air_material, 64, 32)
	return earth


## The surface colours (rgb) with a land mask in alpha. Made once per game.
static func surface_map() -> ImageTexture:
	if _surface != null:
		return _surface
	var continents := FastNoiseLite.new()
	continents.seed = 1969
	continents.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	continents.frequency = 1.1
	continents.fractal_type = FastNoiseLite.FRACTAL_FBM
	continents.fractal_octaves = 5
	var detail := FastNoiseLite.new()
	detail.seed = 7
	detail.frequency = 4.0
	detail.fractal_octaves = 3
	var image := Image.create(MAP_WIDTH, MAP_HEIGHT, false, Image.FORMAT_RGBA8)
	var deep := Color(0.03, 0.12, 0.34)
	var shallow := Color(0.08, 0.32, 0.55)
	var green := Color(0.18, 0.4, 0.16)
	var brown := Color(0.45, 0.36, 0.22)
	var sand := Color(0.76, 0.66, 0.45)
	var ice := Color(0.93, 0.95, 0.98)
	for y in MAP_HEIGHT:
		var latitude := (0.5 - (float(y) + 0.5) / MAP_HEIGHT) * PI
		var polar := absf(sin(latitude))
		for x in MAP_WIDTH:
			var point := _sphere_point(x, latitude)
			var height := continents.get_noise_3dv(point) + 0.15 * detail.get_noise_3dv(point)
			var colour: Color
			var land := 0.0
			if polar > ICE_LATITUDE + 0.05 * detail.get_noise_3dv(point * 2.0):
				colour = ice
				land = 1.0 if height > SEA_LEVEL else 0.0
			elif height <= SEA_LEVEL:
				colour = deep.lerp(shallow, clampf((height + 0.25) / 0.27, 0.0, 1.0))
			else:
				land = 1.0
				colour = green.lerp(brown, clampf((height - SEA_LEVEL) / 0.35, 0.0, 1.0))
				# Deserts in the dry belts either side of the equator.
				var dry := 1.0 - absf(polar - 0.38) / 0.18
				colour = colour.lerp(sand, clampf(dry, 0.0, 0.8) * clampf(0.5 + detail.get_noise_3dv(point * 0.7), 0.0, 1.0))
			image.set_pixel(x, y, Color(colour.r, colour.g, colour.b, land))
	image.generate_mipmaps()
	_surface = ImageTexture.create_from_image(image)
	return _surface


## The cloud cover (white where cloudy). Made once per game.
static func cloud_map() -> ImageTexture:
	if _clouds != null:
		return _clouds
	var noise := FastNoiseLite.new()
	noise.seed = 4242
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 2.2
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 5
	var image := Image.create(MAP_WIDTH, MAP_HEIGHT, false, Image.FORMAT_L8)
	for y in MAP_HEIGHT:
		var latitude := (0.5 - (float(y) + 0.5) / MAP_HEIGHT) * PI
		for x in MAP_WIDTH:
			# Stretch the noise east-west so the clouds form long bands, like weather systems.
			var point := _sphere_point(x, latitude) * Vector3(0.6, 1.0, 0.6)
			var cover := clampf((noise.get_noise_3dv(point) - 0.05) * 2.4, 0.0, 1.0)
			image.set_pixel(x, y, Color(cover, cover, cover))
	image.generate_mipmaps()
	_clouds = ImageTexture.create_from_image(image)
	return _clouds


## The point on a unit sphere for map column `x` at `latitude` (sampling the noise in 3D avoids a seam).
static func _sphere_point(x: int, latitude: float) -> Vector3:
	var longitude := (float(x) + 0.5) / MAP_WIDTH * TAU
	return Vector3(cos(latitude) * cos(longitude), sin(latitude), cos(latitude) * sin(longitude))


static func _sphere(parent: Node3D, node_name: String, radius: float, material: Material, segments: int, rings: int) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
