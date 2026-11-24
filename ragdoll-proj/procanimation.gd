extends Node3D

@export var rightRaycast : RayCast3D
@export var leftRaycast : RayCast3D

@export var rightLeg : Marker3D
@export var leftLeg : Marker3D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

func _physics_process(delta: float) -> void:
	if rightRaycast.is_colliding():
		var hit_point : Vector3 = rightRaycast.get_collision_point()
		rightLeg.global_position = hit_point
	if leftRaycast.is_colliding():
		var hit_point : Vector3 = leftRaycast.get_collision_point()
		leftLeg.global_position = hit_point

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
