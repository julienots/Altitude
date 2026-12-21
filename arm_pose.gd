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

func stride_pose(track:Vector4,amount:float,side:float):
	# Rotation vector of the captured humerus and local elbow hinge.
	# Convert the recording's forward axis, reflect it on the left,
	# and undo the source torso tilt before applying the rest axes.
	# The clavicles already contribute to the backswing on this rig.
	var rear=smoothstep(.72,1.64,track.x)
	var vector=Vector3(track.x*.94-.208*rear,-side*track.y*.84,-side*track.z*.67)
	var source=Basis(vector.normalized(),vector.length())
	var shoulder=Basis(Vector3.RIGHT,-.285)*source
	var upper=shoulder*upper_rest
	var lower=shoulder*Basis(Vector3.RIGHT,-clampf(track.w,.89,1.77))*lower_rest
	var a=rig.get_bone_pose_rotation(arm)
	var e=rig.get_bone_pose_rotation(elbow)
	rig.set_bone_pose_rotation(arm,a.slerp(upper.get_rotation_quaternion(),amount).normalized())
	rig.set_bone_pose_rotation(elbow,e.slerp((upper.transposed()*lower).get_rotation_quaternion(),amount).normalized())

# End-effector constraint for the right hand. Work in the chest frame, so
# the target follows breathing, forward lean and the twist of each stride.
func press(chest: int, clavicle: int, wrist: int, amount: float, armor_depth: float):
	if amount<=0.:return
	var chest_space=rig.get_bone_global_pose(chest).affine_inverse()
	var parent=chest_space*rig.get_bone_global_pose(clavicle)
	var socket=parent*rig.get_bone_rest(arm).origin
	var hand=Basis(Vector3.BACK,.79)*Basis(Vector3.UP,1.19)
	# Offset from the wrist pivot to the contact face of the curled fingers.
	var target=Vector3(-.011,.168,.13+armor_depth)-hand*Vector3(.048,-.078,.062)
	var path=target-socket
	var axis=path.normalized()
	var d=clampf(path.length(),absf(upper_length-lower_length)+.001,upper_length+lower_length-.001)
	var along=(d*d+upper_length*upper_length-lower_length*lower_length)/(2.*d)
	var pole=Vector3(-.65,-1.,.22).slide(axis).normalized()
	var mid=socket+axis*along+pole*sqrt(maxf(0.,upper_length*upper_length-along*along))
	var down=(mid-socket).normalized()
	var fore=(target-mid).normalized()
	# The elbow opens about a shared transverse axis.
	var hinge=fore.cross(down).normalized()
	var upper=Basis(hinge,-down,hinge.cross(-down))*upper_rest
	var lower=Basis(hinge,-fore,hinge.cross(-fore))*lower_rest
	blend_joint(arm,parent.basis.transposed()*upper,amount)
	blend_joint(elbow,upper.transposed()*lower,amount)
	blend_joint(wrist,lower.transposed()*hand,amount)

func blend_joint(id:int,rotation:Basis,weight:float):
	var base=rig.get_bone_pose_rotation(id)
	var q=rotation.orthonormalized().get_rotation_quaternion()
	rig.set_bone_pose_rotation(id,base.slerp(q,weight).normalized())
