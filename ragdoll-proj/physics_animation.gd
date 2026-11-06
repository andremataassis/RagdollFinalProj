extends PhysicalBoneSimulator3D
@onready var physical_bone_simulator_3d: PhysicalBoneSimulator3D = $PhysicalBoneSimulator3D

@export var target_skeleton: Skeleton3D
@export var my_skeleton: Skeleton3D

@export var linear_spring_stiffness: float = 1
@export var linear_spring_damping: float = 0.8

@export var angular_spring_stiffness: float = 1
@export var angular_spring_damping: float = 0.8

var physics_bones

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	physical_bones_start_simulation()
	physics_bones = get_children().filter(func(x): return x is PhysicalBone3D)
	print("Bones:" + str(physics_bones.size()))


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _physics_process(delta: float) -> void:
	var i = 0
	for b : PhysicalBone3D in physics_bones:
		i += 1
		#Fun fact! "get_bone_global_pose" is a terrible name because the transform it returns is NOT global, it is relative to its skeleton!
		#for this reason we must tranform it to global space
		var target_transform: Transform3D = target_skeleton.global_transform * target_skeleton.get_bone_global_pose(b.get_bone_id())
		var current_transform: Transform3D = global_transform * my_skeleton.get_bone_global_pose(b.get_bone_id())
		
		var position_difference: Vector3 = target_transform.origin - current_transform.origin
		if position_difference.length_squared() > 0.1:
			b.global_position = target_transform.origin
		else:
			var force: Vector3 = hookes_law(position_difference, b.linear_velocity, linear_spring_stiffness, linear_spring_damping)
			b.linear_velocity += (force * delta)
		
		var rotation_difference: Basis = (target_transform.basis * current_transform.basis.inverse())
		var torque = hookes_law(rotation_difference.get_euler(), b.angular_velocity, angular_spring_stiffness, angular_spring_damping)
		b.angular_velocity += torque * delta
	
func hookes_law(displacement: Vector3, current_velocity: Vector3, stiffness: float, damping: float) -> Vector3:
	return (stiffness * displacement) - (damping * current_velocity)
