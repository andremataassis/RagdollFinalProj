extends Camera3D

@export var grab_distance: float = 8.0
var grabbed_object: Node3D = null
@export var linear_spring_stiffness: float = 100
@export var linear_spring_damping: float = 10

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			try_grab_object()
		else:
			release_object()
	if event is InputEventMouseButton and event.is_pressed():
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				grab_distance += 0.1
			MOUSE_BUTTON_WHEEL_DOWN:
				grab_distance -= 0.1
			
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
			grab_distance = global_transform.origin.distance_to(result["position"])
			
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
