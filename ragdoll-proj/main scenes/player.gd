extends CharacterBody3D

const SPEED = 5.0
const JUMP_VELOCITY = 4.5
var mouse_sensitivity : float = 0.002
@onready var head = $Head
@onready var look_cast : RayCast3D = $Head/Camera3D/RayCast3D
@onready var right_hand : TextureRect = $Control/RightHand
@onready var right_hand_default_pos: Vector2 = right_hand.position
@onready var right_hand_default_rot: float = right_hand.rotation
@onready var left_hand : TextureRect = $Control/LeftHand
@onready var left_hand_default_pos: Vector2 = left_hand.position
@onready var left_hand_default_rot: float = left_hand.rotation
@onready var camera : Camera3D = $Head/Camera3D
@onready var grab_line : Line2D = $Control/Line2D

@export_group("Grabbing")
@export var grab_distance: float = 8.0
var grab_offset: Vector3 = Vector3.ZERO
var grabbed_object: Node3D = null
@export var linear_spring_stiffness: float = 200
@export var linear_spring_damping: float = 50
@export var grab_distance_max: float = 2
@export var grab_distance_min: float = 1.3

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-89.0), deg_to_rad(89.0))
	
	if event.is_action_pressed("punch"):
		punch()
	
	if Input.is_action_just_pressed("grab"):
			try_grab_object()
	elif Input.is_action_just_released("grab"):
			release_object()
	if Input.is_action_pressed("grab"):
		if event.is_action("increase_hold"):
				grab_distance = clamp(grab_distance + 0.1, grab_distance_min, grab_distance_max)
		elif event.is_action("decrease_hold"):
				grab_distance = clamp(grab_distance - 0.1, grab_distance_min, grab_distance_max)

func punch():
	if look_cast.is_colliding():
		var colliding_object = look_cast.get_collider()
		if colliding_object is PhysicalBone3D or colliding_object is RigidBody3D:
			colliding_object.apply_impulse(-head.global_transform.basis.z * 43)
			punch_animation()

func punch_animation():
	var OFFSET = Vector2(20, 80)
	var ROTATION = 0.2
	
	var r = randi_range(0, 1)
	var hand = right_hand if r == 0 else left_hand
	var mod = 1 if r == 0 else -1
	
	hand.set_position(hand.position - Vector2(OFFSET.x * mod, OFFSET.y))
	hand.rotation -= ROTATION * mod
	await get_tree().create_timer(0.2).timeout
	hand.set_position(hand.position + Vector2(OFFSET.x * mod, OFFSET.y))
	hand.rotation += ROTATION * mod
	
func grab_animation(grabbing: bool):
	var ROTATION = 0.2
	
	if grabbing: 
		right_hand.rotation -= ROTATION
		left_hand.rotation += ROTATION
	else:
		right_hand.rotation = right_hand_default_rot
		left_hand.rotation = left_hand_default_rot
			
func try_grab_object():
	var collider = look_cast.get_collider()
	if collider is Node3D and not collider.is_in_group("not_grabbable") and collider is not StaticBody3D:
		grabbed_object = collider
		grab_distance = clamp(global_transform.origin.distance_to(collider.global_position), grab_distance_min, grab_distance_max)
		grab_offset = collider.global_position - look_cast.get_collision_point()
		grab_animation(true)
		
		if grabbed_object is PhysicalBone3D:
			var simulator = grabbed_object.get_parent()
			
			if simulator and simulator.has_method("on_grabbed"):
				simulator.on_grabbed()

func release_object():
	if grabbed_object is PhysicalBone3D:
		var simulator = grabbed_object.get_parent()
		
		if simulator and simulator.has_method("on_released"):
			simulator.on_released()
	grabbed_object = null
	grab_animation(false)

func move_grabbed_object(delta: float):
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var ray_origin: Vector3 = camera.project_ray_origin(mouse_pos)
	var ray_normal: Vector3 = camera.project_ray_normal(mouse_pos)
	
	var target_position: Vector3 = ray_origin + ray_normal * grab_distance
	var displacement: Vector3 = target_position - grabbed_object.global_position + grab_offset
	grabbed_object.linear_velocity += delta * Tools.hookes_law(displacement, grabbed_object.linear_velocity, linear_spring_stiffness, linear_spring_damping)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if grabbed_object: 
		move_grabbed_object(delta)
		grab_line.visible = true
		grab_line.points = [get_viewport().get_visible_rect().size / 2.0, camera.unproject_position(grabbed_object.global_position - grab_offset)]
	else:
		grab_line.visible = false

func _physics_process(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle jump.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Get the input direction and handle the movement/deceleration.
	var input_dir := Input.get_vector("left", "right", "up", "down")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
		if grabbed_object: grabbed_object.linear_velocity += velocity
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()
