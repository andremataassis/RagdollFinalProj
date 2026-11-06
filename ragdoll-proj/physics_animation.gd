extends Skeleton3D
@onready var physical_bone_simulator_3d: PhysicalBoneSimulator3D = $PhysicalBoneSimulator3D

@export var target_skeleton: Skeleton3D

@export var linear_spring_stiffness: float = 100.0
@export var linear_spring_damping: float = 0.0

@export var angular_spring_stiffness: float = 100.0
@export var angular_spring_damping: float = 0.0
@onready var bone_simulator: PhysicalBoneSimulator3D = $PhysicalBoneSimulator3D

var physics_bones

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	physical_bone_simulator_3d.physical_bones_start_simulation()
	physics_bones = bone_simulator.get_children().filter(func(x): return x is PhysicalBone3D)
	print("Bones:" + str(physics_bones.size()))


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
func _physics_process(delta: float) -> void:
	var total_diff: float = 0
	for b : PhysicalBone3D in physics_bones:
		#Fun fact! "get_bone_global_pose" is a terrible name because the transform it returns is NOT global, it is relative to its skeleton!
		#for this reason we must tranform it to global space
		var target_transform: Transform3D = target_skeleton.global_transform * target_skeleton.get_bone_global_pose(b.get_bone_id())
		var current_transform: Transform3D = global_transform * get_bone_global_pose(b.get_bone_id())
		
		var position_difference: Vector3 = target_transform.origin - current_transform.origin
		var force: Vector3 = hookes_law(position_difference, b.linear_velocity, linear_spring_stiffness, linear_spring_damping)
		b.linear_velocity += (force * delta)
		total_diff += position_difference.length()
		
		var rotation_difference: Basis = (target_transform.basis * current_transform.basis.inverse())
		var torque = hookes_law(rotation_difference.get_euler(), b.angular_velocity, angular_spring_stiffness, angular_spring_damping)
		b.angular_velocity += (torque * delta)
	#print(total_diff / physics_bones.size())
	
func hookes_law(displacement: Vector3, current_velocity: Vector3, stiffness: float, damping: float) -> Vector3:
	return (stiffness * displacement) - (damping * current_velocity)
