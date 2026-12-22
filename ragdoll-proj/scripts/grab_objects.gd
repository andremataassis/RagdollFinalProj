extends Camera3D

@export var grab_distance: float = 8.0
var grabbed_object: Node3D = null
@export var linear_spring_stiffness: float = 80
@export var linear_spring_damping: float = 30
@export var grab_distance_max: float = 2
@export var grab_distance_min: float = 1.3

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

func _input(event: InputEvent) -> void:
	if Input.is_action_just_pressed("grab"):
			try_grab_object()
	elif Input.is_action_just_released("grab"):
			release_object()
	if Input.is_action_pressed("grab"):
		if event.is_action("increase_hold"):
				grab_distance = clamp(grab_distance + 0.1, grab_distance_min, grab_distance_max)
		elif event.is_action("decrease_hold"):
				grab_distance = clamp(grab_distance - 0.1, grab_distance_min, grab_distance_max)
			
func try_grab_object():
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var ray_origin: Vector3 = project_ray_origin(mouse_pos)
	var ray_normal: Vector3 = project_ray_normal(mouse_pos)
	var ray_end: Vector3 = ray_origin + ray_normal * 1000.0
	
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	var result: Dictionary = space_state.intersect_ray(query)
	
	if not result.is_empty() and result.has("collider"):
		var collider = result["collider"]
		if collider is Node3D and not collider.is_in_group("not_grabbable"):
			grabbed_object = collider
			grab_distance = clamp(global_transform.origin.distance_to(result["position"]), grab_distance_min, grab_distance_max)
			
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

func move_grabbed_object(delta: float):
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var ray_origin: Vector3 = project_ray_origin(mouse_pos)
	var ray_normal: Vector3 = project_ray_normal(mouse_pos)
	
	var target_position: Vector3 = ray_origin + ray_normal * grab_distance
	var displacement: Vector3 = target_position - grabbed_object.global_position
	grabbed_object.linear_velocity += delta * Tools.hookes_law(displacement, grabbed_object.linear_velocity, linear_spring_stiffness, linear_spring_damping)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if grabbed_object: move_grabbed_object(delta)
