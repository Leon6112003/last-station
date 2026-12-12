class_name PerfOverlay
extends CanvasLayer
## A small readout (F3) of frames per second, frame time and scene size, so frame rate can be
## MEASURED on any machine instead of guessed. It only reads engine counters; it never touches
## the game, and it is off at the start of every launch.

var _label: Label
var _elapsed: float = 0.0


static func create() -> PerfOverlay:
	var overlay := PerfOverlay.new()
	overlay.name = "PerfOverlay"
	overlay.layer = Rules.PERF_OVERLAY_LAYER
	overlay.visible = false
	overlay._build()
	return overlay


func _build() -> void:
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Rules.COLOR_GOLD)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.offset_right = -12
	_label.offset_bottom = -10
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	process_mode = Node.PROCESS_MODE_ALWAYS   # still updates while the game is paused


func toggle() -> void:
	visible = not visible
	_elapsed = Rules.PERF_REFRESH_SECONDS   # refresh at once


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	if _elapsed < Rules.PERF_REFRESH_SECONDS:
		return
	_elapsed = 0.0
	_label.text = readout(
		Performance.get_monitor(Performance.TIME_FPS),
		Performance.get_monitor(Performance.TIME_PROCESS),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))


## The text shown. A pure function so it can be tested without a window.
static func readout(fps: float, process_seconds: float, draw_calls: int, nodes: int) -> String:
	return "%d FPS   %.1f ms\ndraw calls %d   nodes %d" % [int(round(fps)), process_seconds * 1000.0, draw_calls, nodes]
