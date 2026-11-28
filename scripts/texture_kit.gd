class_name TextureKit
extends RefCounted
## Optional real texture images for the station's walls, floor and ceiling. Put free (CC0)
## images in `assets/textures/` named `wall`, `floor` and `ceiling` (.jpg, .png or .webp) and the
## station uses them. If a file is missing, the station keeps its built-in drawn texture
## (ProcTextures), so the game works without any of them.

const DIR := "res://assets/textures/"
const EXTENSIONS: Array[String] = ["jpg", "png", "webp"]
const NAMES: Array[String] = ["wall", "floor", "ceiling"]
## Real photos are darker than the drawn textures, so their tint is moved this far toward white.
const PHOTO_TINT_LIFT := 0.55


## The image named `base` (without extension), or null when there is none.
static func load_texture(base: String) -> Texture2D:
	for extension in EXTENSIONS:
		var path := "%s%s.%s" % [DIR, base, extension]
		if ResourceLoader.exists(path):
			var texture := load(path) as Texture2D
			if texture != null:
				return texture
	return null


## True when an image with that name is present.
static func available(base: String) -> bool:
	return load_texture(base) != null


## The real texture if there is one, otherwise `fallback` (the drawn texture).
static func texture_or(base: String, fallback: Texture2D) -> Texture2D:
	var real := load_texture(base)
	return real if real != null else fallback


## The tint for a surface: the theme colour as is for a drawn texture, or lifted toward white for a
## real image (photos are darker, and the full theme tint would make the walls nearly black).
static func tint_for(base: String, theme_colour: Color) -> Color:
	if available(base):
		return theme_colour.lerp(Color.WHITE, PHOTO_TINT_LIFT)
	return theme_colour
