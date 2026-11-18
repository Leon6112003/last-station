class_name UiStyle
extends RefCounted
## Shared look for the in-game windows (puzzle panels, Manuals, ORACLE).


## A solid dark panel. The default Godot panel is slightly see-through, which let
## the 3D world and HUD text show through the chat window.
static func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Rules.COLOR_NAVY.lightened(0.04), 0.98)
	style.border_color = Rules.COLOR_INDIGO
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	return style


## A rounded button face: a dark fill and a coloured border.
static func button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


## Gives a button the station look: dark face, `accent` border, a glow on hover and a filled
## face when pressed. Used by the puzzle panels (the main action gets the gold accent).
static func style_button(button: Button, accent: Color) -> void:
	var face := Color(0.04, 0.06, 0.15, 0.95)
	button.add_theme_stylebox_override("normal", button_style(face, Color(accent, 0.6)))
	button.add_theme_stylebox_override("hover", button_style(Color(accent, 0.22), accent))
	button.add_theme_stylebox_override("pressed", button_style(Color(accent, 0.45), accent))
	button.add_theme_stylebox_override("focus", button_style(Color(accent, 0.12), Color.WHITE))
	button.add_theme_stylebox_override("disabled", button_style(Color(face, 0.5), Color(1, 1, 1, 0.15)))
	button.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	button.add_theme_color_override("font_hover_color", accent)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.3))


## A dark display window for a number (a valve, a frequency, a flow), like a small instrument screen.
static func readout_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.03, 0.08, 1.0)
	style.border_color = Color(Rules.COLOR_CYAN, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style
