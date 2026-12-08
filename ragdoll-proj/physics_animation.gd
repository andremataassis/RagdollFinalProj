extends Node3D
@export var physical_bone_simulator_3d: PhysicalBoneSimulator3D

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
@export var top_bone : PhysicalBone3D
@export var feet : Array[PhysicalBone3D]
@export var pull_force = 200

@export_group("Procedural Animation")
@export var proc_gen_on : bool = true
var center_of_mass : Vector3 = Vector3.ZERO
@export var com_visual : Node3D
@export var target_visual : Node3D
@export var target_rf_vis : Node3D
@export var target_lf_vis : Node3D
@export var chest_bone : PhysicalBone3D
@export var waist_bone : PhysicalBone3D
@export var head_bone : PhysicalBone3D
@export var right_foot_bone : PhysicalBone3D
@export var left_foot_bone : PhysicalBone3D
@export var knockout_point : float = 0.5
@export var right_rc : RayCast3D
@export var left_rc : RayCast3D
var ko_d : bool = false
var floor_level : float = 0

@export_group("Debug")
@export var specific_bone_mode : bool = false
@export var bones : Array[PhysicalBone3D]

@export_group("Soft Limits")
@export var softlimit_stiffness : float = 4.5
@export var softlimit_damping : float = 0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	for child in physical_bone_simulator_3d.get_children():
		if child is PhysicalBone3D:
			child.gravity_scale = 1
			child.linear_damp = 0
			physics_bones.append(child)
			for axis in ["x", "y", "z"]:
				if child.get("joint_constraints/" + axis + "/angular_limit_enabled") == true:
					child.set("joint_constraints/" + axis + "/angular_spring_stiffness", softlimit_stiffness)
					child.set("joint_constraints/" + axis + "/angular_spring_damping", softlimit_stiffness)
	
	if specific_bone_mode:
		physical_bone_simulator_3d.physical_bones_start_simulation(bones.map(func(b): return b.bone_name))
		print(bones.size())
	else:
		physical_bone_simulator_3d.physical_bones_start_simulation()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if Input.is_key_pressed(KEY_C): ko_d = false
	pass

func _physics_process(delta: float) -> void:
	if match_animation_on: match_anim(delta)
	elif force_based_on: force_based(delta)
	elif proc_gen_on: 
		calculate_com()
		proc_gen(delta)
	

func proc_gen(delta: float):
	if ko_d: return
	var feet_center : Vector3 = Vector3.ZERO
	for foot in feet:
		feet_center += foot.global_position
	feet_center = feet_center /2
	
	left_rc.global_position = left_foot_bone.global_position
	right_rc.global_position = right_foot_bone.global_position
	var left_foot_standing: bool = left_rc.is_colliding()
	if left_foot_standing: floor_level = left_rc.get_collision_point().y
	var right_foot_standing: bool = right_rc.is_colliding()
	if right_foot_standing: floor_level = right_rc.get_collision_point().y
	var standing = left_foot_standing and right_foot_standing
	if !standing: print("fallen")
	var target_chest_pos = Vector3(0, floor_level + 1.3, 0) + Vector3(feet_center.x, 0, feet_center.z)
	check_for_ko(target_chest_pos)
	var chest_displacement = target_chest_pos - center_of_mass
	var chest_force = Tools.hookes_law(chest_displacement, waist_bone.linear_velocity, linear_spring_stiffness, linear_spring_damping)
	
	if !standing: chest_bone.linear_velocity += chest_force * delta * 0.6 * Vector3(1, 0, 1)
	else: chest_bone.linear_velocity += chest_force * delta
	
	var target_head_pos = chest_bone.global_position + Vector3(0, 0.3, 0)
	target_visual.global_position = target_head_pos
	var head_displacement = target_head_pos - head_bone.global_position
	var head_force = Tools.hookes_law(head_displacement, head_bone.linear_velocity, linear_spring_stiffness, linear_spring_damping)
	
	if !standing: head_bone.linear_velocity = head_force * delta * 0.5 * Vector3(1, 0, 1)
	else: head_bone.linear_velocity = head_force * delta * 0.5
	
	#smart foot placement
	if !left_foot_standing:
		var target_l_foot_pos = Vector3(center_of_mass.x, floor_level, center_of_mass.z) + (waist_bone.basis.x * 0.2)
		target_lf_vis.global_position = target_l_foot_pos
		var leftfoot_displacement = target_l_foot_pos - left_foot_bone.global_position
		var leftfoot_force = Tools.hookes_law(leftfoot_displacement, left_foot_bone.linear_velocity, linear_spring_stiffness, linear_spring_damping)
		left_foot_bone.linear_velocity += leftfoot_force * delta * Vector3(1, 0, 1)
		
		var target_l_foot_rot = Vector3(0,0,0)
		var leftfoot_rotdisp = target_l_foot_rot - left_foot_bone.rotation
		var leftfoot_torque = Tools.hookes_law(leftfoot_rotdisp, left_foot_bone.angular_velocity, linear_spring_stiffness, linear_spring_damping)
		left_foot_bone.angular_velocity += leftfoot_torque * delta
	if !right_foot_standing:
		var target_r_foot_pos = Vector3(center_of_mass.x, floor_level, center_of_mass.z) + (waist_bone.basis.x * -0.2)
		target_rf_vis.global_position = target_r_foot_pos
		var rightfoot_displacement = target_r_foot_pos - right_foot_bone.global_position
		var rightfoot_force = Tools.hookes_law(rightfoot_displacement, right_foot_bone.linear_velocity, linear_spring_stiffness, linear_spring_damping)
		right_foot_bone.linear_velocity += rightfoot_force * delta * Vector3(1, 0, 1)
		
		var target_r_foot_rot = Vector3(0,0,0)
		var rightfoot_rotdisp = target_r_foot_rot - right_foot_bone.rotation
		var rightfoot_torque = Tools.hookes_law(rightfoot_rotdisp, right_foot_bone.angular_velocity, linear_spring_stiffness, linear_spring_damping)
		right_foot_bone.angular_velocity += rightfoot_torque * delta
		

func check_for_ko(target_pos: Vector3):
	var displacement = target_pos - center_of_mass
	if displacement.length_squared() > knockout_point:
		print("knocked out!")
		ko_d = true

func force_based(delta: float):
	top_bone.linear_velocity += Vector3.UP * pull_force * delta
	for b in feet:
		b.linear_velocity += Vector3.DOWN * pull_force * delta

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
			
func draw_debug_line(pos1: Vector3, pos2: Vector3, ms : float = 0.0):
	var mesh_instance := MeshInstance3D.new()
	var immediate_mesh := ImmediateMesh.new()
	var material := ORMMaterial3D.new()
	
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color.RED
	
	mesh_instance.mesh = immediate_mesh
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	
	immediate_mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	immediate_mesh.surface_add_vertex(pos1)
	immediate_mesh.surface_add_vertex(pos2)
	immediate_mesh.surface_end()
	
	get_tree().get_root().add_child(mesh_instance)
	
	if ms > 0.0:
		await get_tree().create_timer(ms / 1000.0).timeout
		mesh_instance.queue_free()
	else:
		await get_tree().process_frame
		mesh_instance.queue_free()
