extends RefCounted

# A grounded counter-movement, then a short hand-off from the last
# weight-bearing pose to the free-floating animation.
const STANDING_TIME=.268
const BLEND_TIME=.255
var remaining=0.
var duration=STANDING_TIME
var age=1.
var running=0.
var support_side=-1.
var load=0.
var extension=0.
var sweep=0.
var drive=0.
var look=0.
var exit_offset=Vector3.ZERO
var joints={}

func begin(gait,speed):
	running=smoothstep(.55,3.8,speed)
	duration=STANDING_TIME
	support_side=-1.
	if running>0.:
		# Aim for the end of stance. If the last foot is already lifting,
		# take the next step rather than arresting the runner mid-stride.
		var hz=gait.cadence(speed)
		var time=fposmod(gait.duty-.014-gait.phase,.5)/hz
		if time<.087:time+=.5/hz
		duration=lerpf(STANDING_TIME,minf(time,.33),running)
		var last_step=fposmod(gait.phase+duration*hz,1.)
		var target=gait.duty*lerpf(.64,.9,running)
		if cos(TAU*(last_step-target))>0.:support_side=1.
	remaining=duration
	age=1.

func cancel():
	remaining=0.
	load=0.
	extension=0.
	sweep=0.
	drive=0.
	look=0.

func sample(dt):
	if remaining>0.:
		remaining=maxf(0.,remaining-dt)
		var u=1.-remaining/duration
		var push=clampf((u-.54)/.46,0.,1.)
		# Quadratic push gives the pelvis a non-zero upward velocity
		# at the precise instant where movement takes over.
		extension=push*push
		load=smoothstep(0.,.54,u)*(1.-extension)*(1.-.73*running)
		sweep=smoothstep(0.,.39,u)*(1.-smoothstep(.48,.91,u))*(1.-running)
		drive=smoothstep(.58,1.,u)
		look=smoothstep(.12,.79,u)
	elif age<1.:
		age+=dt
		drive=1.-smoothstep(.025,.31,age)
		look=1.-smoothstep(.015,.245,age)

func release(rig,bones):
	age=0.
	remaining=0.
	load=0.
	extension=0.
	sweep=0.
	for part in ["ThighL","ThighR","KneeL","KneeR","FootL","FootR"]:
		var id=bones[part]
		joints[id]=rig.get_bone_pose_rotation(id)

func blend_legs(rig):
	if age>=BLEND_TIME:return
	var weight=smoothstep(0.,BLEND_TIME,age)
	for id in joints:
		var air=rig.get_bone_pose_rotation(id)
		rig.set_bone_pose_rotation(id,joints[id].slerp(air,weight).normalized())
