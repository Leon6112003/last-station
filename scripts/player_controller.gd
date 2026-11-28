class_name PlayerController
extends CharacterBody3D
## First-person controller. Builds its own collider, camera and interaction ray.
## Movement and look only work while input_enabled is true.

signal target_changed(target: Interactable)
signal first_move
signal woke_up   ## the wake-up sequence has finished and the player has control
signal stepped  ## a footstep landed (for the sound effect)

@export var move_speed: float = Rules.PLAYER_SPEED
@export var mouse_sensitivity: float = Rules.MOUSE_SENSITIVITY
@export var gravity: float = Rules.PLAYER_GRAVITY

var input_enabled: bool = false

var _camera: Camera3D
var _ray: RayCast3D
var _pitch: float = 0.0
var _target: Interactable = null
var _has_moved: bool = false
var _bob_phase: float = 0.0
var _bob_amount: float = 0.0       # 0 standing still, 1 walking: smooths the bob in and out
## The wake-up sequence: the player lies in the bunk looking up, blinks awake, sits up,
## turns toward the room and stands. Movement, looking and interacting are locked until it
## ends (any key press skips it after a few seconds).
var waking: bool = false
var wake_blink: float = 0.0            # 0 = eyes open, 1 = eyes shut (main.gd draws it as black)
var wake_bed_position: Vector3 = Vector3.INF   # where the eyes are while lying (world position)
var _wake_time: float = 0.0
var _wake_short: bool = false
var _warm_up_views: Array[Vector2] = []   # (pitch, yaw) looks still to take before waking (see play_wake_up)
var _lying_local: Vector3 = Vector3.ZERO   # where the eyes are while lying, as a room-space offset from the body
var _camera_base_y: float = 0.0
var third_person: bool = false
var zero_g: bool = false      # set by a failed gravity zone while the player is inside it
var _hover_done: bool = false # the first lift-off in this zone has finished (or was cancelled by Shift)
var _float_pose: float = 0.0  # 0 = walking pose, 1 = weightless pose (hovering or swimming)
var _swim_amount: float = 0.0 # while weightless: 0 = hovering in place, 1 = swimming (moving)
var front_view: bool = false   # third person only: the camera is in front, looking back at the face
var _avatar: Node3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _rig: CharacterRig = null   # the optional 3D astronaut model; null = the shape avatar is used

# Third person: a camera directly behind and a little above the avatar, so the reticle,
# the body and the walking direction are all on one line.
const THIRD_OFFSET := Vector3(0.0, 0.6, 2.7)   # right, up, back from the eye (before pitch)
const FRONT_OFFSET := Vector3(0.0, 0.15, -2.6)  # the front view: in front of the head, looking back at it
const THIRD_AIM_DISTANCE := 3.0                 # the camera turns to look at the point this far ahead of the eye
const CAMERA_WALL_MARGIN := 0.25                # keep the camera this far in front of a wall
const AVATAR_MIN_CAMERA_DISTANCE := 2.2   # closer than this and the body is hidden
const LEG_SWING := 0.6                          # radians
const BOB_HEIGHT := 0.03           # metres up and down while walking
const BOB_STRIDE := 3.2            # metres per full stride (two steps: left, then right)
const BOB_BLEND_SPEED := 8.0
const ZERO_G_SPEED_FACTOR := 0.7      # floating: a bit slower than walking
const ZERO_G_VERTICAL_FACTOR := 0.5   # rising and sinking (Space / Shift) is slower than moving sideways
const ZERO_G_RATE_FACTOR := 0.1       # and only a slow push to start or stop (you glide on after letting go)
const ZERO_G_MAX_CENTER_Y := 2.0      # the capsule centre cannot rise above this (the ceiling is 3 m)
const ZERO_G_HOVER_Y := 1.5           # on entering a zero-gravity zone you lift off the floor to about this height
const FLOAT_POSE_SPEED := 3.0         # how fast the astronaut changes between the walking and the swimming pose
const SWIM_TILT := -1.35              # radians the body tips forward when swimming (about 77 degrees)
const HOVER_TILT := -0.3              # and when hovering in place: just a slight lean
const SWIM_FULL_SPEED := 1.5          # m/s of drift at which the full swimming pose is used
const SWIM_BLEND_SPEED := 2.0         # how fast the pose changes between hovering and swimming
const SWIM_STROKE_RATE := 3.0         # radians per second of the arm stroke (about one stroke every 2 s)
const SWIM_ARM_MIDDLE := 2.6          # radians: the middle of the stroke (lying face down, about PI is right over the head)
const SWIM_ARM_REACH := 0.6          # radians either side: from right over the head back to under the chest
const SWIM_ARM_SPREAD := 0.15         # arms a little out from the body while stroking
const HOVER_ARM_SPREAD := 0.6         # and well out to the sides while hovering
const HOVER_LEG_SPREAD := 0.14
const FLOAT_ROLL := 0.06              # radians of slow side-to-side roll while weightless
const FLOAT_BOB := 0.04               # metres of slow up-and-down drift while weightless
const ACCELERATION := 38.0         # m/s^2: speeding up to full pace takes about 0.13 s
const DECELERATION := 30.0         # m/s^2: and a short glide to a stop, instead of an instant halt
const WAKE_EYES_OPEN_AT := 0.7      # seconds: eyes start to open
const WAKE_EYES_OPEN_DONE := 1.7
const WAKE_BLINK_AT := 2.4          # a second, quick blink
const WAKE_SIT_START := 3.0
const WAKE_STAND_START := 4.6
const WAKE_TOTAL := 6.2
const WAKE_SIT_SHIFT := 0.4       # metres the eyes move toward the bunk's open side when sitting up
const WAKE_SIT_DROP := 0.45       # sitting, the eyes are this far below standing eye height (under the upper bunk)
const WARM_UP_YAWS := 8                     # look-around directions while the eyes are shut...
const WARM_UP_PITCHES: Array[float] = [0.0, 0.7]   # ...each level and tilted up (radians)
const WAKE_LEVEL_EARLY := 0.4       # the view is level this long before the turn ends
const WAKE_STEP_OUT_SECONDS := 0.7   # standing up: moving out from under the upper bunk takes this long...
const WAKE_RISE_DELAY := 0.45        # ...and the rise to full height starts this long after it begins
const WAKE_SKIP_AFTER := 2.0        # a key press skips the sequence after this many seconds
const WAKE_LYING_PITCH_DEGREES := 65.0


func _ready() -> void:
	collision_layer = Rules.LAYER_PLAYER
	collision_mask = Rules.LAYER_WORLD

	var capsule := CapsuleShape3D.new()
	capsule.radius = Rules.PLAYER_RADIUS
	capsule.height = Rules.PLAYER_HEIGHT
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	add_child(collider)

	# The body origin is the capsule centre, so the eye sits this far above it.
	_camera = Camera3D.new()
	_camera_base_y = Rules.EYE_HEIGHT - Rules.PLAYER_HEIGHT * 0.5
	_camera.position = Vector3(0.0, _camera_base_y, 0.0)
	add_child(_camera)
	_camera.current = true

	_ray = RayCast3D.new()
	_ray.target_position = Vector3(0.0, 0.0, -Rules.INTERACT_DISTANCE)
	_ray.collision_mask = Rules.LAYER_WORLD | Rules.LAYER_INTERACT
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	_ray.enabled = true
	_camera.add_child(_ray)
	_build_avatar()
	set_third_person(false)


## A friendly cartoon astronaut, built from simple shapes: a round white suit with orange trim, an
## oversized helmet with a teal mirrored visor, a small lilac backpack with two orange tanks, a belt
## with pouches and a buckle, chest straps and a control panel, jointed limbs with big gloves and
## chunky boots, and flag, mission and name patches. Drawn only in third person (no collision).
## Origin is the capsule centre; y values are metres up from the floor, and the figure is about
## as tall as the player (1.7 m), with a big head and a short body so it reads as a cartoon.
func _build_avatar() -> void:
	_avatar = Node3D.new()
	_avatar.name = "Avatar"
	_avatar.position.y = -Rules.PLAYER_HEIGHT * 0.5
	add_child(_avatar)
	var suit := _suit_material(Color8(244, 245, 250), 0.0, 0.0, 0.55)         # white suit
	var shade := _suit_material(Color8(218, 221, 232), 0.0, 0.0, 0.6)         # slightly darker panels
	var orange := _suit_material(Color8(244, 150, 40), 0.0, 0.25, 0.5)        # trim: shoulders, cuffs, belt, tanks
	var lilac := _suit_material(Color8(156, 146, 216), 0.0, 0.0, 0.55)        # backpack (matches the props)
	var dark := _suit_material(Color8(58, 64, 82), 0.3, 0.0, 0.6)             # boots, panel, pouches, hoses
	var glove := _suit_material(Color8(232, 234, 242), 0.0, 0.0, 0.7)
	var visor := _suit_material(Color8(60, 214, 196), 0.9, 0.35, 0.1)         # teal mirrored glass
	var visor_rim := _suit_material(Color8(40, 56, 70), 0.3, 0.0, 0.5)
	var shine := _suit_material(Color(1, 1, 1), 0.0, 1.5, 0.3)                # a reflection on the visor
	var red := _suit_material(Color8(214, 52, 52), 0.0, 0.4, 0.6)
	var blue := _suit_material(Color8(44, 84, 200), 0.0, 0.3, 0.6)
	var cyan := _suit_material(Rules.COLOR_CYAN, 0.0, 1.6, 0.4)
	var gold := _suit_material(Rules.COLOR_GOLD, 0.0, 1.3, 0.4)
	var lamp := _suit_material(Color(1.0, 0.95, 0.8), 0.0, 1.8, 0.4)
	# A soft warm light travels with the figure so its colours read in the dim station.
	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, 2.4, 1.6)
	glow.light_color = Color(1.0, 0.95, 0.85)
	glow.light_energy = 1.1
	glow.omni_range = 4.0
	_avatar.add_child(glow)
	# Use the 3D astronaut model when its file is present; otherwise build the shape avatar below.
	_rig = CharacterRig.create(_avatar, Rules.AVATAR_MODEL_HEIGHT)
	if _rig != null:
		return

	# Body: a round torso on a pelvis, with an orange belt, buckle and pouches.
	_avatar_shape(SphereMesh.new(), Vector3(0.0, 1.1, 0.0), Vector3(0.54, 0.5, 0.38), suit)
	_avatar_shape(BoxMesh.new(), Vector3(0.0, 0.82, 0.0), Vector3(0.44, 0.17, 0.3), suit)
	_avatar_shape(CylinderMesh.new(), Vector3(0.0, 0.93, 0.0), Vector3(0.47, 0.07, 0.33), orange)
	_avatar_shape(BoxMesh.new(), Vector3(0.0, 0.93, -0.17), Vector3(0.08, 0.06, 0.02), gold)
	for side in [-1.0, 1.0]:
		_avatar_shape(BoxMesh.new(), Vector3(side * 0.21, 0.92, -0.14), Vector3(0.1, 0.1, 0.07), dark)
	# Chest: two orange straps, a control panel with a display and three buttons, patches.
	for side in [-1.0, 1.0]:
		_avatar_shape(BoxMesh.new(), Vector3(side * 0.13, 1.14, -0.185), Vector3(0.06, 0.3, 0.02), orange)
	_avatar_shape(BoxMesh.new(), Vector3(0.0, 1.1, -0.19), Vector3(0.24, 0.15, 0.05), dark)
	_avatar_shape(BoxMesh.new(), Vector3(0.0, 1.135, -0.218), Vector3(0.14, 0.05, 0.012), cyan)
	for button_index in 3:
		var button: Material = [red, gold, blue][button_index]
		_avatar_shape(BoxMesh.new(), Vector3(-0.07 + 0.07 * float(button_index), 1.07, -0.218), Vector3(0.04, 0.03, 0.012), button)
	_avatar_shape(SphereMesh.new(), Vector3(0.17, 1.25, -0.17), Vector3(0.08, 0.08, 0.02), blue)    # mission patch
	_avatar_shape(BoxMesh.new(), Vector3(-0.17, 1.25, -0.17), Vector3(0.09, 0.03, 0.012), shade)    # name tag
	# Backpack: a small lilac pack with two orange tanks, a top light and two status lights.
	_avatar_shape(BoxMesh.new(), Vector3(0.0, 1.12, 0.25), Vector3(0.34, 0.4, 0.16), lilac)
	_avatar_shape(BoxMesh.new(), Vector3(0.0, 1.33, 0.25), Vector3(0.36, 0.05, 0.18), shade)
	for side in [-1.0, 1.0]:
		_avatar_shape(CylinderMesh.new(), Vector3(side * 0.12, 0.98, 0.33), Vector3(0.1, 0.3, 0.1), orange)
		_avatar_shape(BoxMesh.new(), Vector3(side * 0.08, 1.2, 0.335), Vector3(0.05, 0.03, 0.012), cyan)
	_avatar_shape(BoxMesh.new(), Vector3(0.0, 1.35, 0.25), Vector3(0.06, 0.03, 0.06), lamp)
	# Neck ring, a big round helmet, the teal visor with a dark rim and a reflection, side lamps,
	# and a little antenna.
	_avatar_shape(CylinderMesh.new(), Vector3(0.0, 1.33, 0.0), Vector3(0.28, 0.06, 0.28), orange)
	_avatar_shape(SphereMesh.new(), Vector3(0.0, 1.49, 0.0), Vector3(0.5, 0.5, 0.52), suit)
	_avatar_shape(SphereMesh.new(), Vector3(0.0, 1.49, -0.14), Vector3(0.42, 0.34, 0.26), visor_rim)
	_avatar_shape(SphereMesh.new(), Vector3(0.0, 1.495, -0.155), Vector3(0.39, 0.3, 0.25), visor)
	_avatar_shape(SphereMesh.new(), Vector3(-0.09, 1.57, -0.27), Vector3(0.1, 0.05, 0.02), shine)
	_avatar_shape(SphereMesh.new(), Vector3(0.1, 1.44, -0.275), Vector3(0.04, 0.025, 0.012), shine)
	for side in [-1.0, 1.0]:
		_avatar_shape(BoxMesh.new(), Vector3(side * 0.255, 1.5, -0.08), Vector3(0.04, 0.08, 0.1), orange)
		_avatar_shape(BoxMesh.new(), Vector3(side * 0.28, 1.5, -0.08), Vector3(0.02, 0.05, 0.07), lamp)
	_avatar_shape(CylinderMesh.new(), Vector3(0.17, 1.76, 0.1), Vector3(0.02, 0.12, 0.02), dark)
	_avatar_shape(SphereMesh.new(), Vector3(0.17, 1.83, 0.1), Vector3(0.05, 0.05, 0.05), orange)
	# A flag patch on the left upper arm (red, white, blue bands).
	_avatar_shape(BoxMesh.new(), Vector3(-0.4, 1.17, 0.0), Vector3(0.015, 0.045, 0.1), red)
	_avatar_shape(BoxMesh.new(), Vector3(-0.4, 1.13, 0.0), Vector3(0.015, 0.03, 0.1), suit)
	_avatar_shape(BoxMesh.new(), Vector3(-0.4, 1.095, 0.0), Vector3(0.015, 0.04, 0.1), blue)
	# Arms swing from the shoulders and legs from the hips (see _update_bob).
	for side in [-1.0, 1.0]:
		_build_arm(Vector3(side * 0.31, 1.22, 0.0), suit, orange, glove)
		_build_leg(Vector3(side * 0.12, 0.78, 0.0), suit, orange, dark, shade)


## One arm hanging from a pivot at the shoulder: an orange shoulder ball, upper arm, orange
## elbow ring, forearm, an orange cuff and a big glove with a thumb.
func _build_arm(pivot_at: Vector3, suit: Material, trim: Material, glove: Material) -> void:
	var pivot := Node3D.new()
	pivot.position = pivot_at
	_avatar.add_child(pivot)
	_avatar_shape(SphereMesh.new(), Vector3(0.0, -0.01, 0.0), Vector3(0.2, 0.2, 0.2), trim, pivot)
	_avatar_shape(CapsuleMesh.new(), Vector3(0.0, -0.15, 0.0), Vector3(0.17, 0.3, 0.17), suit, pivot).name = "Limb"
	_avatar_shape(CylinderMesh.new(), Vector3(0.0, -0.29, 0.0), Vector3(0.18, 0.04, 0.18), trim, pivot)
	_avatar_shape(CapsuleMesh.new(), Vector3(0.0, -0.41, 0.0), Vector3(0.155, 0.26, 0.155), suit, pivot)
	_avatar_shape(CylinderMesh.new(), Vector3(0.0, -0.53, 0.0), Vector3(0.175, 0.06, 0.175), trim, pivot)
	_avatar_shape(SphereMesh.new(), Vector3(0.0, -0.62, 0.0), Vector3(0.18, 0.18, 0.18), glove, pivot)
	_avatar_shape(SphereMesh.new(), Vector3(0.0, -0.6, -0.09), Vector3(0.08, 0.08, 0.08), glove, pivot)   # thumb
	_arms.append(pivot)


## One leg hanging from a pivot at the hip: thigh, an orange knee ring and pad, shin, an ankle
## ring and a chunky boot with a rounded toe and an orange sole.
func _build_leg(pivot_at: Vector3, suit: Material, trim: Material, dark: Material, shade: Material) -> void:
	var pivot := Node3D.new()
	pivot.position = pivot_at
	_avatar.add_child(pivot)
	_avatar_shape(CapsuleMesh.new(), Vector3(0.0, -0.17, 0.0), Vector3(0.2, 0.36, 0.2), suit, pivot).name = "Limb"
	_avatar_shape(CylinderMesh.new(), Vector3(0.0, -0.35, 0.0), Vector3(0.215, 0.05, 0.215), trim, pivot)
	_avatar_shape(SphereMesh.new(), Vector3(0.0, -0.35, -0.1), Vector3(0.14, 0.12, 0.06), shade, pivot)
	_avatar_shape(CapsuleMesh.new(), Vector3(0.0, -0.5, 0.0), Vector3(0.185, 0.32, 0.185), suit, pivot)
	_avatar_shape(CylinderMesh.new(), Vector3(0.0, -0.65, 0.0), Vector3(0.2, 0.05, 0.2), trim, pivot)
	_avatar_shape(BoxMesh.new(), Vector3(0.0, -0.71, -0.05), Vector3(0.22, 0.12, 0.3), dark, pivot)
	_avatar_shape(SphereMesh.new(), Vector3(0.0, -0.71, -0.18), Vector3(0.21, 0.12, 0.14), dark, pivot)
	_avatar_shape(BoxMesh.new(), Vector3(0.0, -0.765, -0.06), Vector3(0.23, 0.03, 0.36), trim, pivot)
	_legs.append(pivot)


## A suit material: colour, how metallic and rough it is, and an optional glow (0 = none).
func _suit_material(color: Color, metallic: float, glow: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material


## Adds one part. `size` is its full width, height and depth; the stock meshes are made
## unit-sized and then scaled, so any shape can be squashed or stretched.
func _avatar_shape(mesh: Mesh, at: Vector3, size: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	if mesh is SphereMesh:
		(mesh as SphereMesh).radius = 0.5
		(mesh as SphereMesh).height = 1.0
	elif mesh is CapsuleMesh:
		(mesh as CapsuleMesh).radius = 0.5
		(mesh as CapsuleMesh).height = 1.0
	elif mesh is CylinderMesh:
		(mesh as CylinderMesh).top_radius = 0.5
		(mesh as CylinderMesh).bottom_radius = 0.5
		(mesh as CylinderMesh).height = 1.0
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.scale = size
	(parent if parent != null else _avatar).add_child(instance)
	return instance


## Switches between first person (eye camera, body hidden) and third person
## (over-the-shoulder camera, body shown). Only the view changes; the body, its
## collider and the interaction reach are identical in both.
func set_third_person(enabled: bool, front: bool = false) -> void:
	third_person = enabled
	front_view = enabled and front
	_avatar.visible = enabled
	_ray.enabled = not front_view   # the front view looks back at the player, so nothing can be aimed at
	# The ray starts at the camera, so in third person it needs the extra distance
	# back to the eye; _update_target still rejects anything out of reach of the eye.
	var back := THIRD_OFFSET.length() if enabled else 0.0
	_ray.target_position = Vector3(0.0, 0.0, -(Rules.INTERACT_DISTANCE + back))
	_update_bob(0.0, 0.0)


## Starts waking up in bed. `full` = lie, blink, sit up, stand; otherwise (a retry or a later
## shift) the player starts sitting up. Body and collider never move; only the view does.
func play_wake_up(full: bool = true) -> void:
	waking = true
	_wake_short = not full
	_wake_time = 0.0 if full else WAKE_SIT_START
	rotation.y = 0.0   # lying with the head to the north
	_lying_local = Vector3(0.0, _camera_base_y, 0.0) + Vector3(-1.0, -0.8, -0.7)
	if wake_bed_position != Vector3.INF and is_inside_tree():
		_lying_local = wake_bed_position - global_position
	velocity = Vector3.ZERO
	_set_target(null)
	_avatar.visible = false
	# While the eyes are still shut (a black screen), look all round the room for a few frames, so
	# the graphics driver prepares every material's shader before the player can see anything.
	# Otherwise each new thing that came into view during the head turn stalled the game for up to
	# a third of a second the first time.
	_warm_up_views.clear()
	if full:
		for pitch in WARM_UP_PITCHES:
			for i in WARM_UP_YAWS:
				_warm_up_views.append(Vector2(pitch, TAU * float(i) / WARM_UP_YAWS))
	_apply_wake()


## Ends the sequence now and gives control to the player, facing the bedroom door.
func skip_wake() -> void:
	if waking:
		_finish_wake()


func _finish_wake() -> void:
	waking = false
	wake_blink = 0.0
	_pitch = 0.0
	_camera.rotation.x = 0.0
	rotation.y = -PI   # facing south, toward the bedroom door
	set_third_person(third_person, front_view)
	_update_bob(0.0, 0.0)
	woke_up.emit()


func _advance_wake(delta: float) -> void:
	_wake_time += delta
	if _wake_time >= WAKE_TOTAL:
		_finish_wake()
	else:
		_apply_wake()


## Places the camera, pitch, yaw and eyelids for the current moment of the sequence.
func _apply_wake() -> void:
	var t := _wake_time
	# The eye's path is planned in room space (offsets from the body, not turned with it): from the
	# pillow, to sitting on the edge of the bunk (still under the upper bunk), to standing beside it.
	# Planning it in the body's own turning frame swung the eye through the bunk's posts and the
	# upper bunk while the body turned, which showed as big slabs flashing across the screen.
	var standing := Vector3(0.0, _camera_base_y, 0.0)
	var lying := _lying_local
	var sitting := Vector3(lying.x + WAKE_SIT_SHIFT, _camera_base_y - WAKE_SIT_DROP, lying.z)
	var sit := smoothstep(WAKE_SIT_START, WAKE_STAND_START, t)
	# Standing up: first shuffle out from under the upper bunk, then rise (rising at once would put
	# the head through the upper bunk).
	var step_out := smoothstep(WAKE_STAND_START, WAKE_STAND_START + WAKE_STEP_OUT_SECONDS, t)
	var rise := smoothstep(WAKE_STAND_START + WAKE_RISE_DELAY, WAKE_TOTAL, t)
	var place := lying.lerp(sitting, sit)
	var out := place.lerp(standing, step_out)
	place = Vector3(out.x, lerpf(place.y, standing.y, rise), out.z)
	# Gentle breathing while lying still.
	place.y += sin(t * 2.2) * 0.012 * (1.0 - sit)
	# The head turns and levels in one smooth movement from the moment you sit up until you stand:
	# head north in bed, past east while sitting, to south toward the door. (Two separate eases, one
	# for sitting and one for standing, made the turn stop dead halfway and start again.)
	var turn := smoothstep(WAKE_SIT_START, WAKE_TOTAL, t)
	var level := smoothstep(WAKE_SIT_START, WAKE_TOTAL - WAKE_LEVEL_EARLY, t)
	_pitch = lerpf(deg_to_rad(WAKE_LYING_PITCH_DEGREES), 0.0, level)
	_camera.rotation.x = _pitch
	_camera.rotation.y = 0.0
	rotation.y = lerpf(0.0, -PI, turn)
	_camera.position = Basis(Vector3.UP, rotation.y).inverse() * place   # room offset -> the body's own frame
	if _wake_short:
		wake_blink = clampf(1.0 - (t - WAKE_SIT_START) / 0.5, 0.0, 1.0)
	elif t < WAKE_EYES_OPEN_AT:
		wake_blink = 1.0
	elif t < WAKE_EYES_OPEN_DONE:
		wake_blink = 1.0 - smoothstep(WAKE_EYES_OPEN_AT, WAKE_EYES_OPEN_DONE, t)
	elif t < WAKE_BLINK_AT:
		wake_blink = 0.0
	elif t < WAKE_BLINK_AT + 0.15:
		wake_blink = (t - WAKE_BLINK_AT) / 0.15
	elif t < WAKE_BLINK_AT + 0.5:
		wake_blink = 1.0 - (t - WAKE_BLINK_AT - 0.15) / 0.35
	else:
		wake_blink = 0.0


func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled
	if not enabled:
		_set_target(null)


func _unhandled_input(event: InputEvent) -> void:
	if waking:
		# Everything is locked while waking; a key press skips the rest after a moment.
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and _wake_time >= WAKE_SKIP_AFTER:
			skip_wake()
		return
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * mouse_sensitivity)
		var limit := deg_to_rad(Rules.MAX_PITCH_DEGREES)
		_pitch = clampf(_pitch - motion.relative.y * mouse_sensitivity, -limit, limit)
		_camera.rotation.x = _pitch - _third_person_tilt()   # same value the physics step uses, so no flicker
	elif event.is_action_pressed("interact") and _target != null:
		_target.interact(self)


## The wake-up moves the view every drawn frame. (It used to move only on physics steps, a fixed
## 60 a second: whenever the frame rate drifted from that, some frames got no movement and others a
## double step, so the head turn stuttered.)
func _process(delta: float) -> void:
	if not waking:
		return
	if not _warm_up_views.is_empty():
		# One look-around view per frame, from standing eye height, while the screen is still black.
		var view: Vector2 = _warm_up_views.pop_front()
		wake_blink = 1.0
		_camera.position = Vector3(0.0, _camera_base_y, 0.0)
		_camera.rotation = Vector3(view.x, view.y, 0.0)
		if _warm_up_views.is_empty():
			_apply_wake()   # back to lying in the bunk
		return
	_advance_wake(delta)


func _physics_process(delta: float) -> void:
	var direction := Vector2.ZERO
	if input_enabled and not waking:
		direction = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")

	var wish := transform.basis * Vector3(direction.x, 0.0, direction.y)
	if zero_g:
		# Weightless: W, A, S and D move you level, like walking; Space floats you up and Shift down.
		# Nothing pulls you up or down, so you hover where you let go.
		var lift := 0.0
		if input_enabled and not waking:
			lift = Input.get_axis("float_down", "float_up")
		# Lift off the floor when the zone first catches you, up to a hover height, then stay there.
		# Pressing Shift takes over (sinking), so the lift never fights the player.
		if lift < 0.0:
			_hover_done = true
		elif not _hover_done:
			if position.y < ZERO_G_HOVER_Y - 0.02:
				lift = maxf(lift, 1.0)
			else:
				_hover_done = true
		var fly := Vector3(wish.x, 0.0, wish.z) * move_speed * ZERO_G_SPEED_FACTOR
		var fly_target := fly + Vector3.UP * lift * move_speed * ZERO_G_SPEED_FACTOR * ZERO_G_VERTICAL_FACTOR
		velocity = velocity.move_toward(fly_target, (ACCELERATION if (direction.length() > 0.01 or absf(lift) > 0.01) else DECELERATION) * ZERO_G_RATE_FACTOR * delta)
		if position.y > ZERO_G_MAX_CENTER_Y and velocity.y > 0.0:
			velocity.y = 0.0
	else:
		_hover_done = false
		# Ease towards the wanted velocity so starting and stopping feel smooth, not abrupt.
		var wanted := Vector2(wish.x, wish.z) * move_speed
		var horizontal := Vector2(velocity.x, velocity.z)
		var rate := ACCELERATION if wanted.length() > 0.01 else DECELERATION
		horizontal = horizontal.move_toward(wanted, rate * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.y
		if not is_on_floor():
			velocity.y -= gravity * delta
		else:
			velocity.y = 0.0
	move_and_slide()

	if direction.length() > 0.01 and not _has_moved:
		_has_moved = true
		first_move.emit()

	_update_bob(delta, Vector2(velocity.x, velocity.z).length())
	_update_target()


## Head bob while walking, plus a footstep every BOB_STRIDE metres. Camera only: the
## body, the collider and the interaction ray's origin on the floor never move.
func _update_bob(delta: float, horizontal_speed: float) -> void:
	var walking := horizontal_speed > 0.5 and is_on_floor()
	_bob_amount = move_toward(_bob_amount, 1.0 if walking else 0.0, BOB_BLEND_SPEED * delta)
	if walking:
		# One phase unit is one full stride. A foot lands when the legs are at their
		# widest (phase 0.25 and 0.75), so the sound is sent exactly then.
		var previous_step := floorf(_bob_phase * 2.0 - 0.5)
		_bob_phase += horizontal_speed * delta / BOB_STRIDE
		if floorf(_bob_phase * 2.0 - 0.5) > previous_step:
			stepped.emit()
	if waking:
		return   # the wake-up sequence places the camera
	var swing := sin(_bob_phase * TAU) * _bob_amount
	# While weightless there are two poses, blended by how fast you drift:
	# - hovering in place: leaning a little, arms and legs drifting slightly apart, gently bobbing;
	# - moving: the body lies flat, head first, the arms take turns reaching forward over the head
	#   (a front crawl) and the legs flutter-kick.
	# It all blends back to the walking pose when gravity returns.
	_float_pose = move_toward(_float_pose, 1.0 if zero_g else 0.0, FLOAT_POSE_SPEED * delta)
	var drift_speed := velocity.length() if zero_g else 0.0
	_swim_amount = move_toward(_swim_amount, clampf(drift_speed / SWIM_FULL_SPEED, 0.0, 1.0), SWIM_BLEND_SPEED * delta)
	var sway_time := Time.get_ticks_msec() * 0.001
	var leg_angles: Array[float] = []
	var arm_angles: Array[float] = []
	for i in 2:
		var offset := float(i) * PI   # the two limbs take turns
		var leg_walk := swing * LEG_SWING * (1.0 if i == 0 else -1.0)
		var leg_hover := 0.15 + 0.1 * sin(sway_time * 1.1 + float(i) * 2.1)
		var leg_swim := 0.1 + 0.28 * sin(sway_time * 7.0 + offset)
		leg_angles.append(lerpf(leg_walk, lerpf(leg_hover, leg_swim, _swim_amount), _float_pose))
		var arm_walk := swing * LEG_SWING * (-1.0 if i == 0 else 1.0)   # arms swing against the legs
		var arm_hover := 0.3 + 0.15 * sin(sway_time * 1.3 + float(i) * 1.7)
		var arm_swim := SWIM_ARM_MIDDLE + SWIM_ARM_REACH * sin(sway_time * SWIM_STROKE_RATE + offset)
		arm_angles.append(lerpf(arm_walk, lerpf(arm_hover, arm_swim, _swim_amount), _float_pose))
	var arm_spread := lerpf(HOVER_ARM_SPREAD, SWIM_ARM_SPREAD, _swim_amount) * _float_pose
	var leg_spread := lerpf(HOVER_LEG_SPREAD, 0.0, _swim_amount) * _float_pose
	if _rig != null:
		_rig.pose(arm_angles, leg_angles, arm_spread, leg_spread)
	for i in _legs.size():
		_legs[i].rotation = Vector3(leg_angles[i], 0.0, (-1.0 if i == 0 else 1.0) * leg_spread)
	for i in _arms.size():
		_arms[i].rotation = Vector3(arm_angles[i], 0.0, (-1.0 if i == 0 else 1.0) * arm_spread)
	# Tip the whole body forward about its middle (the origin is at the feet, so move it to compensate),
	# a little when hovering and nearly flat when swimming, with a slow weightless bob and roll.
	var tilt := lerpf(HOVER_TILT, SWIM_TILT, _swim_amount) * _float_pose
	_avatar.rotation = Vector3(tilt, 0.0, sin(sway_time * 0.7) * FLOAT_ROLL * _float_pose)
	_avatar.position = -(_avatar.basis * Vector3(0.0, Rules.PLAYER_HEIGHT * 0.5, 0.0))
	_avatar.position.y += sin(sway_time * 1.2) * FLOAT_BOB * _float_pose
	var eye := Vector3(0.0, _camera_base_y, 0.0)
	if front_view:
		# In front of the character, turned round to look back at the face.
		_camera.position = _third_person_position(eye, Basis(Vector3.RIGHT, -_pitch) * FRONT_OFFSET)
		_camera.rotation.y = PI
		_avatar.visible = _camera.position.distance_to(eye) > AVATAR_MIN_CAMERA_DISTANCE
	elif third_person:
		_camera.position = _third_person_position(eye, Basis(Vector3.RIGHT, _pitch) * THIRD_OFFSET)
		# Turn the camera a little toward the middle so the reticle (and the interaction
		# ray, which follows the camera) lands about where the character is facing.
		_camera.rotation.y = atan(THIRD_OFFSET.x / (THIRD_OFFSET.z + THIRD_AIM_DISTANCE))
		# The camera is above the eye, so tilt it down a little: the reticle then points where the eyes do.
		_camera.rotation.x = _pitch - _third_person_tilt()
		# With a wall right behind, the camera is squeezed close to the head: hide the
		# body then, so it does not fill the screen.
		_avatar.visible = _camera.position.distance_to(eye) > AVATAR_MIN_CAMERA_DISTANCE
	else:
		# The head dips at every foot landing (twice per stride), so the bob matches the steps.
		var dip := cos(_bob_phase * TAU * 2.0) * _bob_amount
		_camera.position = eye + Vector3(0.0, dip * BOB_HEIGHT, 0.0)
		_camera.rotation.y = 0.0


## How far the third-person camera is tilted down (it sits above the eye but aims where the eye does).
func _third_person_tilt() -> float:
	if third_person and not front_view:
		return atan(THIRD_OFFSET.y / (THIRD_OFFSET.z + THIRD_AIM_DISTANCE))
	return 0.0


## Camera spot for third person: behind and beside the head, turned by the pitch, and
## pulled in front of any wall between the head and that spot so it never clips.
func _third_person_position(eye_local: Vector3, offset: Vector3) -> Vector3:
	var wanted := eye_local + offset
	if not is_inside_tree():
		return wanted
	var space := get_world_3d().direct_space_state
	var from := to_global(eye_local)
	var query := PhysicsRayQueryParameters3D.create(from, to_global(wanted), Rules.LAYER_WORLD)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return wanted
	var hit_point: Vector3 = hit["position"]
	var toward_head := (from - hit_point).normalized()
	return to_local(hit_point + toward_head * CAMERA_WALL_MARGIN)


func reset_first_move() -> void:
	_has_moved = false


func _update_target() -> void:
	var found: Interactable = null
	if input_enabled and _ray.is_colliding():
		var hit := _ray.get_collider()
		var eye_distance := _ray.get_collision_point().distance_to(to_global(Vector3(0.0, _camera_base_y, 0.0)))
		if hit is Interactable and (hit as Interactable).enabled and eye_distance <= Rules.INTERACT_DISTANCE + 0.2:
			found = hit as Interactable
	_set_target(found)


func _set_target(new_target: Interactable) -> void:
	if new_target == _target:
		return
	if is_instance_valid(_target):
		_target.set_highlight(false)
	_target = new_target
	if _target != null:
		_target.set_highlight(true)
	target_changed.emit(_target)
