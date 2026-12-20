extends RefCounted

# A wrist describes an arc in the shoulder frame. Solve the elbow on the
# chosen side of the arc, using the actual GLB link lengths and rest axes.
var rig: Skeleton3D
var arm: int
var elbow: int
var upper_length: float
var lower_length: float
var upper_rest: Basis
var lower_rest: Basis
var sign_x: float

func _init(skeleton: Skeleton3D, suffix: String):
	rig = skeleton
	sign_x = 1.0 if suffix == "L" else -1.0
	arm = rig.find_bone("Arm"+suffix)
	elbow = rig.find_bone("Elbow"+suffix)
	var upper = rig.get_bone_rest(elbow).origin
	var lower = rig.get_bone_rest(rig.find_bone("Wrist"+suffix)).origin
	upper_length = upper.length()
	lower_length = lower.length()
	upper_rest = Basis(Quaternion(upper.normalized(),Vector3.DOWN))
	lower_rest = Basis(Quaternion(lower.normalized(),Vector3.DOWN))

func solve(angle: float, spread: float, swivel: float, flex: float):
	# A small permanent elbow bend keeps the arm away from the straight-arm
	# singularity. As the hand passes the chest, draw it closer to the body.
	flex = clampf(flex, .26, 1.97)
	var shoulder = atan2(lower_length*sin(flex), upper_length+lower_length*cos(flex))
	var frame = Basis(Vector3.RIGHT,-angle) * Basis(Vector3.BACK,sign_x*spread)
	frame *= Basis(Vector3.UP,-sign_x*swivel)
	var upper = frame * Basis(Vector3.RIGHT,shoulder) * upper_rest
	var lower = frame * Basis(Vector3.RIGHT,shoulder-flex) * lower_rest
	rig.set_bone_pose_rotation(arm,upper.get_rotation_quaternion())
	rig.set_bone_pose_rotation(elbow,(upper.transposed()*lower).get_rotation_quaternion())
