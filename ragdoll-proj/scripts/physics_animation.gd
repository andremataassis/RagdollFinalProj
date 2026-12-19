extends Node3D
class_name ActiveRagdoll

# Reference to physical bone simulator
@export var physical_bone_simulator_3d: PhysicalBoneSimulator3D

# Spring forces of all forces that are applied by this script
@export_group("Forces")
@export var linear_spring_stiffness: float = 500
@export var linear_spring_damping: float = 50
@export var angular_spring_stiffness: float = 50
@export var angular_spring_damping: float = 20

@export_group("Bone References")
@export var chest_bone : PhysicalBone3D
@export var waist_bone : PhysicalBone3D
@export var head_bone : PhysicalBone3D
@export var right_foot_bone : PhysicalBone3D
@export var left_foot_bone : PhysicalBone3D
@export var right_hand_bone : PhysicalBone3D

@export_group("Procedural Animation")
@export var proc_gen_on : bool = true
@export var knockout_point : float = 0.5
@export var right_rc : RayCast3D
@export var left_rc : RayCast3D
@export var facing_direction: Basis = Basis(Vector3.ZERO.normalized(), 0)
@export var match_rotation_target: Node3D

#Older attempt, not very interesting. Keep match_animation_on set to false unless you want to see it.
@export_group("Match Animation Active Ragdoll")
@export var match_animation_on : bool = false
@export var target_skeleton: Skeleton3D
@export var my_skeleton: Skeleton3D
var physics_bones : Array[PhysicalBone3D]

# Important variables updated every physics frame
var center_of_mass : Vector3 = Vector3.ZERO
var ko_d : bool = false
var floor_level : float = 0

# Debug settings
@export_group("Debug")
@export var specific_bone_mode : bool = false
@export var bones : Array[PhysicalBone3D]
@export var visible_targetpos : bool = false
@export var com_visual : Node3D
@export var target_visual : Node3D
@export var target_rf_vis : Node3D
@export var target_lf_vis : Node3D
@export var target_hand_vis : Node3D

#Used by joints
@export_group("Soft Limits")
@export var softlimit_stiffness : float = 5.0
@export var softlimit_damping : float = 3.0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#Debug settings
	target_visual.visible = visible_targetpos
	target_rf_vis.visible = visible_targetpos
	target_lf_vis.visible = visible_targetpos
	com_visual.visible = visible_targetpos
	
	# Loop through bones
	for child in physical_bone_simulator_3d.get_children():
		if child is PhysicalBone3D:
			# Tweak these if you'd like
			child.gravity_scale = 1
			child.linear_damp = 0
			physics_bones.append(child)
			
			# Changes joint constraints across all bones
			for axis in ["x", "y", "z"]:
				if child.get("joint_constraints/" + axis + "/angular_limit_enabled") == true:
					child.set("joint_constraints/" + axis + "/angular_spring_stiffness", softlimit_stiffness)
					child.set("joint_constraints/" + axis + "/angular_spring_damping", softlimit_stiffness)
	
	# Simulate partial skeleton or full skeleton
	if specific_bone_mode:
		physical_bone_simulator_3d.physical_bones_start_simulation(bones.map(func(b): return b.bone_name))
		print(bones.size())
	else:
		physical_bone_simulator_3d.physical_bones_start_simulation()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if Input.is_key_pressed(KEY_C): ko_d = false
	if Input.is_action_just_pressed("punch"): punch(delta)
	pass

func punch(delta: float):
	var target_hand_pos = chest_bone.global_position + chest_bone.basis.y * 0.6
	target_hand_vis.global_position = target_hand_pos
	var hand_displacement = target_hand_pos - right_hand_bone.global_position
	var hand_force = Tools.hookes_law(hand_displacement, right_hand_bone.linear_velocity, linear_spring_stiffness, linear_spring_damping)
	
	right_hand_bone.linear_velocity += hand_force * delta * 0.8
	

func _physics_process(delta: float) -> void:
	if match_animation_on: match_anim(delta)
	elif proc_gen_on: 
		calculate_com()
		proc_gen(delta)

func proc_gen(delta: float):
	# No forces are applied if knocked out
	if ko_d: return
	
	# Determine the center of the two feet
	var feet_center : Vector3 = Vector3.ZERO
	feet_center += left_foot_bone.global_position
	feet_center += right_foot_bone.global_position
	feet_center = feet_center /2
	
	# Use raycasts to determine the floor level and whether the ragdoll has stable footing
	left_rc.global_position = left_foot_bone.global_position
	right_rc.global_position = right_foot_bone.global_position
	var left_foot_standing: bool = left_rc.is_colliding()
	if left_foot_standing: floor_level = left_rc.get_collision_point().y
	var right_foot_standing: bool = right_rc.is_colliding()
	if right_foot_standing: floor_level = right_rc.get_collision_point().y
	var standing = left_foot_standing and right_foot_standing
	
	# Calculate target position for chest
	var target_chest_pos = Vector3(0, floor_level + 1.3, 0) + Vector3(feet_center.x, 0, feet_center.z)
	target_visual.global_position = target_chest_pos #Debug visual
	# KO treshold check
	check_for_ko(target_chest_pos)
	# Calculate necessary force using Hooke's Law
	var chest_displacement = target_chest_pos - center_of_mass
	var chest_force = Tools.hookes_law(chest_displacement, waist_bone.linear_velocity, linear_spring_stiffness, linear_spring_damping)
	
	#facing direction
	if match_rotation_target != null: 
		facing_direction = match_rotation_target.global_basis.orthonormalized()
		var torque = calculate_angular_force_to_target(facing_direction, chest_bone)
		chest_bone.angular_velocity += torque * delta * 100
	
	# Apply chest force with strength based on whether ragdoll is standing or not
	if !standing: chest_bone.linear_velocity += chest_force * delta * 0.6 * Vector3(1, 0, 1)
	else: chest_bone.linear_velocity += chest_force * delta
	
	# Calculate target position for head
	var target_head_pos = chest_bone.global_position + Vector3(0, 0.3, 0)
	# Calculate necessary force using Hooke's Law
	var head_force = calculate_linear_force_to_target(target_head_pos, head_bone)
	
	# Apply head force with strength based on whether ragdoll is standing or not
	if !standing: head_bone.linear_velocity = head_force * delta * 0.5 * Vector3(1, 0, 1)
	else: head_bone.linear_velocity = head_force * delta * 0.5
	
	#smart foot placement, only triggered if feet aren't touching the floor
	if !left_foot_standing:
		# Move left foot to below the waist on the left side
		var target_l_foot_pos = Vector3(center_of_mass.x, floor_level, center_of_mass.z) + (waist_bone.basis.x * 0.2)
		target_lf_vis.global_position = target_l_foot_pos # Debug visual
		var leftfoot_force = calculate_linear_force_to_target(target_l_foot_pos, left_foot_bone)
		left_foot_bone.linear_velocity += leftfoot_force * delta * Vector3(1, 0, 1)
		
		# Rotate foot to lay flat
		var target_l_foot_rot : Basis =  Basis.from_euler(Vector3(0,0,0))
		var leftfoot_torque = calculate_angular_force_to_target(target_l_foot_rot, left_foot_bone)
		left_foot_bone.angular_velocity += leftfoot_torque * delta
	if !right_foot_standing:
		# Move right foot to below the waist on the right side
		var target_r_foot_pos = Vector3(center_of_mass.x, floor_level, center_of_mass.z) + (waist_bone.basis.x * -0.2)
		target_rf_vis.global_position = target_r_foot_pos # Debug visual
		var rightfoot_force = calculate_linear_force_to_target(target_r_foot_pos, right_foot_bone)
		right_foot_bone.linear_velocity += rightfoot_force * delta * Vector3(1, 0, 1)
		
		# Rotate foot to foot lay flat
		var target_r_foot_rot = Basis.from_euler(Vector3(0,0,0))
		var rightfoot_torque = calculate_angular_force_to_target(target_r_foot_rot, right_foot_bone)
		right_foot_bone.angular_velocity += rightfoot_torque * delta
		

#Compares center of mass to given target_pos, knock out triggers if length squared > knockout_point
func check_for_ko(target_pos: Vector3):
	var displacement = target_pos - center_of_mass
	if displacement.length_squared() > knockout_point:
		print("knocked out!")
		ko_d = true

func calculate_linear_force_to_target(target_pos: Vector3, bone: PhysicalBone3D) -> Vector3:
	var displacement = target_pos - bone.global_position
	return Tools.hookes_law(displacement, bone.linear_velocity, linear_spring_stiffness, linear_spring_damping)
	
func calculate_angular_force_to_target(target_rot: Basis, bone: PhysicalBone3D) -> Vector3:
	var target_ortho := target_rot.orthonormalized()
	var current_ortho := bone.global_basis.orthonormalized()
	
	var displacement: Basis = target_ortho * current_ortho.inverse()
	var q: Quaternion = displacement.get_rotation_quaternion()
	#enforces shortest path
	if q.w < 0.0:
		q = -q
	var angular_displacement := Vector3.ZERO
	var angle: float = q.get_angle()
	if angle > 0.0001: # Guard against zero-division inside get_axis() when already aligned
		angular_displacement = q.get_axis() * angle
	
	return Tools.hookes_law(angular_displacement, bone.angular_velocity, angular_spring_stiffness, angular_spring_damping)

# Calculates center of mass
func calculate_com():
	var weighted_sum : Vector3 = Vector3.ZERO
	var total_mass: float = 0.0
	for b : PhysicalBone3D in physics_bones:
		var mass = b.mass
		var pos = b.global_position
		weighted_sum += pos * mass
		total_mass += mass
	center_of_mass = weighted_sum / total_mass
	com_visual.global_position = center_of_mass

# Tries to match animation with other skeleton
func match_anim(delta: float):
	for b : PhysicalBone3D in physics_bones:
		#Fun fact! "get_bone_global_pose" is a terrible name because the transform it returns is NOT global, it is relative to its skeleton!
		#for this reason we must tranform it to global space
		var target_transform: Transform3D = target_skeleton.global_transform * target_skeleton.get_bone_global_pose(b.get_bone_id())
		var current_transform: Transform3D = b.global_transform
		
		var position_difference: Vector3 = target_transform.origin - current_transform.origin
		var rotation_difference: Basis = target_transform.basis * current_transform.basis.inverse()
		
		if position_difference.length_squared() > 1.5:
			b.global_position = target_transform.origin
			b.linear_velocity = Vector3.ZERO
			b.angular_velocity = Vector3.ZERO
		else:
			var force: Vector3 = Tools.hookes_law(position_difference, b.linear_velocity, linear_spring_stiffness, linear_spring_damping)
			force = force.limit_length(9999)
			b.linear_velocity += force * delta
			var torque = Tools.hookes_law(rotation_difference.get_euler(), b.angular_velocity, angular_spring_stiffness, angular_spring_damping)
			torque = torque.limit_length(9999)
			b.angular_velocity += torque * delta
