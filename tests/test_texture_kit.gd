extends SceneTree
## Optional textures: a missing file gives null and the drawn texture is used instead.
## Run:  godot --headless --path . -s res://tests/test_texture_kit.gd

var _failures: int = 0


func _initialize() -> void:
	for name in TextureKit.NAMES:
		var found := TextureKit.load_texture(name)
		var fallback := ProcTextures.plating()
		var chosen := TextureKit.texture_or(name, fallback)
		if found == null:
			_check(chosen == fallback, "no '%s' image: the drawn texture is used" % name)
			_check(not TextureKit.available(name), "'%s' is reported as not available" % name)
		else:
			_check(chosen == found, "a '%s' image is used when present" % name)
	var theme := Color(0.3, 0.2, 0.5)
	for name in TextureKit.NAMES:
		var tint := TextureKit.tint_for(name, theme)
		if TextureKit.available(name):
			_check(tint.v > theme.v, "a real '%s' image gets a lighter tint so it is not too dark" % name)
		else:
			_check(tint == theme, "a drawn '%s' texture keeps the theme colour" % name)
	_check(TextureKit.load_texture("no_such_texture_name") == null, "an unknown name gives null, never an error")
	_check(TextureKit.NAMES == ["wall", "floor", "ceiling"] and TextureKit.EXTENSIONS.has("jpg"), "the expected names and file types are listed")

	var builder_material := ProcTextures.material(Color(0.5, 0.5, 0.6), TextureKit.texture_or("wall", ProcTextures.plating()), 0.5)
	_check(builder_material.albedo_texture != null, "the wall material always has a texture")

	print("")
	if _failures == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILURE(S)" % _failures)
		quit(1)


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS  ", label)
	else:
		_failures += 1
		print("FAIL  ", label)
