extends PhysicalBoneSimulator3D
@onready var physical_bone_simulator_3d: PhysicalBoneSimulator3D = $PhysicalBoneSimulator3D


@export_group("Match Animation Active Ragdoll")
@export var match_animation_on : bool = false
@export var target_skeleton: Skeleton3D
@export var my_skeleton: Skeleton3D

@export var linear_spring_stiffness: float = 100
@export var linear_spring_damping: float = 10

@export var angular_spring_stiffness: float = 50
@export var angular_spring_damping: float = 20
var physics_bones : Array[PhysicalBone3D]

@export_group("Force-Based Active Ragdoll")
@export var force_based_on : bool = true
@export var head_bone : PhysicalBone3D
@export var feet : Array[PhysicalBone3D]
@export var pull_force = 200

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	physical_bones_start_simulation()
	for child in get_children():
		if child is PhysicalBone3D:
			child.gravity_scale = 1
			child.linear_damp = 0
			physics_bones.append(child)
	print("Bones:" + str(physics_bones.size()))
	
	physical_bones_start_simulation()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _physics_process(delta: float) -> void:
	if match_animation_on: match_anim(delta)
	elif force_based_on: force_based(delta)

func force_based(delta: float):
	head_bone.linear_velocity += Vector3.UP * pull_force * delta
	for b in feet:
		b.linear_velocity += Vector3.DOWN * pull_force * delta

func match_anim(delta: float):
	for b : PhysicalBone3D in physics_bones:
		#Fun fact! "get_bone_global_pose" is a terrible name because the transform it returns is NOT global, it is relative to its skeleton!
		#for this reason we must tranform it to global space
		var target_transform: Transform3D = target_skeleton.global_transform * target_skeleton.get_bone_global_pose(b.get_bone_id())
		var current_transform: Transform3D = my_skeleton.get_bone_global_pose(b.get_bone_id())
		
		var position_difference: Vector3 = target_transform.origin - current_transform.origin
		var rotation_difference: Basis = target_transform.basis * current_transform.basis.inverse()
		
		if b.name == "right_hand8":
			print(str(current_transform.origin) + " mapping to " + str(target_transform.origin))
			
		if position_difference.length_squared() > 1:
			my_skeleton.set_bone_pose_position(b.get_bone_id(), target_transform.origin)
			b.linear_velocity = Vector3.ZERO
			b.angular_velocity = Vector3.ZERO
		else:
			var force: Vector3 = hookes_law(position_difference, b.linear_velocity, linear_spring_stiffness, linear_spring_damping)
			force = force.limit_length(9999)
			b.linear_velocity += force * delta
			var torque = hookes_law(rotation_difference.get_euler(), b.angular_velocity, angular_spring_stiffness, angular_spring_damping)
			torque = torque.limit_length(9999)
			b.angular_velocity += torque * delta

func hookes_law(displacement: Vector3, current_velocity: Vector3, stiffness: float, damping: float) -> Vector3:
	return (stiffness * displacement) - (damping * current_velocity)
