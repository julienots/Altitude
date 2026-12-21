extends "res://movement.gd"
# One skeleton controller per actor. Animation channels, ground constraints
# and cape motion are independent even when two actors share mesh resources.
var hud
var world
var powers
var suit
var aura
var impact=0.
var flinch_time=1.
var flinch_strength=0.
var impact_side=.35
var impact_back=1.
var head_echo=0.
var brace_step=0.
var cast_recoil=0.

var hero=preload("res://hero.glb").instantiate()
var rig:Skeleton3D
var bones={}
var pos=Vector3(-376,0,148)
var velocity=Vector3.ZERO
var heading=0.
var frame_time=0.
var turn=0.
var prone=0.
var tilt=0.
var brake=0.
var push=0.
var t=0.
var surge=0.
var on_land=true
var gait=preload("res://gait.gd").new()
var compression=0.
var roll=0.
var lift=0.
var publish=true
var casting=0.

func react(direction:Vector3,strength:float):
	# A sustained beam should not restart the stagger every frame.
	if flinch_time<.29:return
	var axis=direction.normalized().rotated(Vector3.UP,-heading)
	impact_side=clampf(axis.x*.86+.28*signf(cos(t*7.)),-1.,1.)
	impact_back=axis.z
	flinch_time=0.
	flinch_strength=clampf(strength,.27,1.)

func reaction(dt):
	flinch_time+=dt
	# Weight settles first. The helmet catches up and the hands recover
	# through their own damped channels, with a slight follow-through.
	impact=flinch_strength*smoothstep(0.,.122,flinch_time)*(1.-smoothstep(.128,.376,flinch_time))
	head_echo=flinch_strength*smoothstep(.047,.171,flinch_time)*(1.-smoothstep(.176,.438,flinch_time))
	cast_recoil=spring("shot_kick",powers.recoil,6.1,dt,.74)
	var stance=casting*(1.-gait.weight)*landing_weight*(1.-launch.drive)
	brace_step=spring("stance",stance,3.8,dt,1.)

func bind_actor():
	add_child(hero)
	rig=hero.get_node("Skeleton3D")
	for i in rig.get_bone_count():bones[rig.get_bone_name(i)]=i
	for suffix in ["L","R"]:
		arms[suffix]=preload("res://arm_pose.gd").new(rig,suffix)

func update_body(dt,sprint,cruise,blend,forward):
	var horizontal=Vector2(velocity.x,velocity.z).length()
	var axial=velocity.dot(forward)
	glide=spring("glide",0. if on_land else clampf((.64*cruise+.36*axial)/14.,0.,1.),2.9,dt)
	prone=clampf(spring("flight",sprint,2.55 if sprint>prone else 2.04,dt,.98),0.,1.)
	tilt=lerpf(tilt,atan2(velocity.y,maxf(horizontal,7.)),blend)
	var side_load=inertia.dot(Vector3.RIGHT.rotated(Vector3.UP,heading))
	var bank=clampf(.37*chest_turn+atan2(side_load,27.)*.55,-1.13,1.13)
	roll=spring("bank",bank*(1.-landing_weight)*lerpf(.43,1.,prone),1.85,dt,.78)
	roll_speed=clampf(rates["bank"],-3.,3.)
	var retarding=clampf(-inertia.dot(forward)/52.,0.,1.)*smoothstep(.5,11.,axial)
	brake=spring("stop",retarding,2.6,dt,.87)
	passage=spring("pelvis",.22*turn*prone,1.4,dt)
	landing_weight=clampf(spring("contact",float(on_land),4.,dt),0.,1.)
	readiness=maxf(launch.load,spring("sink",compression,4.3,dt,.65))
	anticipation=spring("flaring",descending,3.8,dt)
	gait.advance(dt,horizontal)
	cloth_phase(velocity.length(),dt)

func bend(b,x,y=0.,z=0.):
	if not publish:return
	rig.set_bone_pose_rotation(bones[b],Quaternion.from_euler(Vector3(x,y,z)))

func pose(dt,sprint=0.):
	reaction(dt)
	var airborne = 1.-landing_weight
	var hover = airborne*(1.-prone)
	var vertical = smoothstep(3.,16.,velocity.y)*hover
	var dive = smoothstep(2.,16.,-velocity.y)*hover
	var breath = sin(t*1.79+.18*sin(t*.71))
	var drive = clampf(inertia.dot(Vector3.FORWARD.rotated(Vector3.UP,heading))/55.,-.5,1.)
	var up_load = clampf(inertia.y/35.,-1.,1.)
	weight_shift(t,dt,airborne,prone)
	# Begin the change of posture in the rib cage, letting the pelvis catch up.
	# In a flare the elbows open before the legs drop underneath the body.
	flare = spring("flare",brake*(1.-.4*surge),2.02,dt,.81)
	var path = prone*(1.54-tilt)+hover*.21*glide-.34*flare+.13*drive-.16*push+.09*vertical-.10*dive
	path+=hover*(.064*casting-.18*powers.recoil)
	path+=hover*(.10*aura.gather-.12*aura.release)
	var intent = clampf(path,-.53,2.25)*airborne
	var rib_pitch = spring("ribs",intent,3.35,dt,.94)
	lean = spring("pitch",intent,2.15,dt,.89)
	bend_rate = clampf(rates.pitch,-3.,3.)
	leg_delay = clampf(spring("trail",lean,1.75,dt,.84)-lean,-.65,.65)
	var curve = clampf(rib_pitch-lean,-.36,.33)
	# Drive hands from the same input frame as the torso. Residual speed
	# on release must never lift the arms a second time.
	var reach_goal = sprint*(1.-.23*push)
	var frequency = 2.96 if reach_goal>extension else 1.31
	extension = spring("extend",reach_goal,frequency,dt,1.)
	var slip = hover*(.078*balance-.055*turn)+prone*.049*air_drift
	var direction = Basis(Vector3.UP,heading+PI+passage)
	var twist_back = (.086*balance*hover+.025*prone+.035*air_drift)*airborne
	var base = direction*Basis(Vector3.BACK,roll+slip)*Basis(Vector3.RIGHT,lean)
	var contact=landing_weight
	var grounded=gait.weight*contact
	var body_basis = base*Basis(Vector3.UP,-twist_back+gait.hip_twist*contact)*Basis(Vector3.BACK,gait.roll_hips*contact)
	var bob = hover*(.073*breath+.021*sin(t*3.1))-.057*up_load*airborne+.039*air_drift*prone
	bob+=hover*(-.13*aura.gather+.12*aura.release)
	var settle = .148*readiness-.044*launch.load+.026*landing_weight
	var offset = Vector3(.075*hover*balance+.032*air_drift,bob-settle,-.085*readiness+.034*hover*cos(1.59*t))
	offset.x+=gait.sway*contact-.046*impact*impact_side
	offset.z-=(.052*impact*impact_back+.059*cast_recoil)*contact
	offset.y-=(.027*impact+.026*brace_step+.018*cast_recoil)*contact*(1.-launch.load)
	offset.y+=gait.bob*contact
	offset.y-=.023*suit.brace*(1.-grounded)
	offset.x+=.018*suit.brace*(1.-grounded)
	offset.x+=.027*launch.load*launch.support_side
	offset.y+=.061*launch.extension
	offset.z+=.029*launch.load+.048*launch.extension*(1.-launch.running)
	# Keep the torso's transition independent of ground contact. Once
	# released, neither boot can pull the pelvis back down to the road.
	var foot_contact=0. if launch.age<.54 else contact
	offset=gait.fit_pelvis(direction,body_basis,offset,foot_contact)
	if on_land:launch.exit_offset=offset
	elif launch.age<launch.BLEND_TIME:
		offset=launch.exit_offset.lerp(offset,smoothstep(0.,launch.BLEND_TIME,launch.age))
	if publish:
		hero.transform=Transform3D(body_basis,pos-body_basis*Vector3(0,1.04,0)+direction*offset)
	var twist = twist_back-.14*chest_turn+.055*air_drift+.075*hover*balance
	twist-=2.05*gait.hip_twist*contact
	twist=lerpf(twist,gait.chest_yaw-gait.hip_twist-.14*chest_turn,grounded*gait.run)
	var arch = -.23*prone+.052*breath+.046*drive+.76*curve
	arch+=hover*(.28*aura.gather-.17*aura.release)
	arch+=spring("brace",(.16*powers.windup-.13*powers.recoil)*hover,4.1,dt)
	arch += .47*readiness+.18*anticipation-.18*push-.055*flare
	arch-=.09*launch.drive*(1.-launch.running)
	twist+=.077*launch.support_side*(launch.load-launch.drive)
	var ground_lean=(.055+(.177+gait.chest_pitch)*gait.run+.117*gait.load)*grounded-.075*gait.stop*contact
	arch+=ground_lean-.21*impact*impact_back+.067*brace_step-.156*cast_recoil*contact
	twist+=.23*impact*impact_side+.131*brace_step
	var standing=1.-grounded
	arch+=(.102*suit.brace-.069*suit.release)*standing
	twist+=(.143*suit.brace-.04*suit.release)*standing
	var lateral = -1.32*gait.roll_hips*contact-.11*hover*balance-.093*roll-.066*air_drift+.79*gait.sway*contact-.13*grounded*chest_turn
	lateral+=gait.chest_roll*grounded*gait.run+.125*impact*impact_side
	var waist = spring("waist",arch*.47,1.99,dt,.82)
	bend("Spine",waist,twist*.42,lateral*.61)
	bend("Chest",arch-waist,twist*.58,lateral*.39)
	var sight = clampf(-rib_pitch*.69-tilt*prone*.58-.48*lift-.44*readiness-.17*anticipation,-1.03,.53)
	sight-=.82*ground_lean
	sight-=.26*launch.look
	sight+=impact_back*(.16*impact-.29*head_echo)-.047*brace_step
	sight+=(.328*suit.brace-.073*suit.release)*(.18+.82*standing)
	sight+=hover*(.32*aura.gather-.26*aura.release)
	var glance = -.49*gaze+.10*sin(.84*t)*hover-(twist-twist_back)*.71
	glance+=.14*head_echo*impact_side
	bend("Neck",sight*.42,glance*.4,.14*roll-.34*lateral)
	bend("Head",sight*.58+.016*breath,glance*.6,.22*roll-.4*lateral)
	for side in [1.,-1.]:
		var suffix = "L" if side>0 else "R"
		var cycle = .67*sin(t*1.68+side*1.17)+.33*sin(t*2.91+side*.76)
		pose_arm(dt,suffix,side,hover,dive,cycle,up_load)
		pose_leg(dt,suffix,side,hover,cycle,up_load)
		gait.solve(suffix,foot_contact)
	if publish:launch.blend_legs(rig)
	if publish and suit.seal>0.:suit.touch_pose()
	animate_cape(dt,hover,drive)

func pose_arm(dt,suffix,side,hover,dive,cycle,up_load):
	# Both arms sweep forward on the same beat. A slight difference in
	# shoulder timing and elbow bend keeps them from moving in lockstep.
	var reach = clampf(extension,0.,1.)
	var passing = sin(PI*reach)
	var outside = maxf(0.,side*roll)
	var inside = maxf(0.,-side*roll)
	var relax = (1.-.58*surge)*(1.-landing_weight*.68)
	var drift = (.16*cycle+.085*balance*side+.045*air_drift)*relax
	var hang = .24+.13*hover*side+drift-.16*readiness-.19*up_load
	hang += hover*(-.37*glide+.14*outside-.15*inside)
	var forward = 2.935+.043*cycle-.07*outside+.044*air_drift+.018*side
	var stride=gait.weight*landing_weight
	var pump=-cos(TAU*gait.phase+.42-.19*gait.run)*side
	var arm_swing=lerpf(.135+.435*pump,.596+.972*pump,gait.run)+.038*side+.032*cycle
	hang=lerpf(hang,arm_swing,stride)
	var lead=side*launch.support_side
	hang-=(.49+.08*lead)*launch.sweep
	hang+=(.36+.32*lead)*launch.drive*(1.-stride)
	var aim = lerpf(hang,forward,reach)
	aim+=impact*(.22+.27*side*impact_side)
	aim += .31*flare+.18*anticipation+.12*push
	# Curl the arms inward, then drive both elbows back on release.
	# During boost or a targeted attack, keep the player's hands on target.
	var gather=aura.gather*(1.-prone)
	var unleash=aura.release*(1.-prone)
	aim=lerpf(aim,1.31+side*.11,gather)-.36*unleash
	# Hands gather in front of the chest before the release. Compensate for
	# the spine's tilt so the attack can also be performed during BOOST.
	var strike=1.54+lean*.89+.035*cycle-.12*powers.recoil
	var open=.0
	var elbow=.42
	match powers.mode:
		"metal":
			strike+=.16*side*(1.-powers.thrust)
			open=lerpf(.95,.12,powers.thrust)
			elbow=lerpf(.86,.34,powers.thrust)
		"solar":
			strike+=powers.ray_direction.y*.56
			open=-.18+.04*side-.58*side*powers.ray_direction.dot(powers.right)
			elbow=.34+1.23*powers.windup+.23*powers.recoil
		"arcane":
			strike+=.14*sin(16.*powers.age)*side
			open=lerpf(-.28,1.04,powers.thrust)
			elbow=.78+.33*powers.windup
	if powers.mode!="":aim=clampf(strike-.33*powers.windup,0.,3.05)
	# Use the actual hand arc to time elbow flexion; a delayed, independent
	# elbow target used to leave a second visible unfolding motion.
	var touch=suit.reach if side<0. else 0.
	aim=lerpf(aim,1.025,touch)
	aim-=suit.release*(.29+.05*side)*(1.-stride)
	var attacking = aim>channels.get("sweep"+suffix,aim)
	var wave_hz = lerpf(3.16 if attacking else 1.64,5.1+gait.run*1.6,stride)-.065*side
	wave_hz=lerpf(wave_hz,4.85,maxf(launch.sweep,launch.drive)*(1.-stride))
	var angle = spring("sweep"+suffix,aim,lerpf(wave_hz,6.,touch),dt,.99)
	var arm_phase = smoothstep(.17,2.90,angle)
	var transit = sin(PI*arm_phase)
	var wide = .18+.17*hover+.33*outside+.10*inside+.094*cycle*relax
	wide += .08*absf(glide)*hover+.48*flare+.38*dive+.18*readiness+.21*anticipation
	wide = lerpf(wide,.108+.072*outside+.035*cycle,reach)+.105*passing+.088*transit+.86*push
	wide=lerpf(wide,-.26,gather)+.56*unleash+.065*aura.level*hover
	wide=lerpf(wide,.125+.023*gait.run-.155*pump-.053*gait.run,stride)
	if powers.mode!="":wide=open
	wide+=.31*impact*(1.-casting)
	wide+=suit.release*(.205+.044*side)*(1.-stride)
	var spread = spring("span"+suffix,lerpf(wide,-.51,touch),3.29-.11*side+2.9*touch,dt,.88)
	var flex = .80+.22*hover+.23*cycle*relax+.19*side*balance*hover
	flex += .34*flare+.28*readiness+.29*inside-.25*glide*hover
	flex = lerpf(flex,.39+.083*cycle+.035*side,reach)+.56*passing+.20*transit
	flex=lerpf(flex,1.78,gather)-.25*unleash
	flex=lerpf(flex,lerpf(.50+.148*pump,1.46+.33*pump,gait.run),stride)
	flex+=(.30+.24*lead)*launch.drive*(1.-stride)*(1.-reach)-.40*launch.sweep
	if powers.mode!="":flex=elbow
	flex+=.34*head_echo*(1.-casting)
	var fold = spring("elbow"+suffix,lerpf(flex,1.94,touch),4.16-.16*side+2.*touch,dt,.94)
	var swivel = spring("elbow_out"+suffix,.42+.14*cycle+.21*outside-.27*reach,2.55,dt)
	var shoulder = spring("scapula"+suffix,.082*stride*pump+.16*reach+.086*passing+.085*push+.039*cycle,3.92,dt)
	bend("Clavicle"+suffix,-.067*push,-side*(.14*reach-.09*flare+.046*cycle+.173*stride*pump),side*shoulder)
	if publish:arms[suffix].solve(angle,spread,swivel,fold)
	# Use the recorded shoulder and elbow together so the hands cross
	# at the correct time. Blending leaves attacks free to take priority.
	var running=stride*gait.run*(1.-touch)*(1.-casting)*(1.-aura.gather)*(1.-aura.release)*(1.-push)
	if publish and running>.001:
		var action=gait.Track.at(gait.Track.ARM,gait.motion+(12. if side>0. else 0.))
		arms[suffix].stride_pose(action,running,side)
	var lag = clampf(rates["sweep"+suffix],-5.,5.)
	var hand = spring("hand"+suffix,.14*cycle*relax+.19*flare+.27*push-.09*reach+.038*lag,2.6,dt,.84)
	bend("Wrist"+suffix,hand-.23*casting+.088*stride,side*(.09+.13*drift+.31*casting+.23*stride),-side*(.084*hover+.058*cycle))

func pose_leg(dt,suffix,side,hover,cycle,up_load):
	# The hip responds first. The shin and foot follow at successively lower
	# frequencies. The forward knee is staggered, not mirrored by the other.
	var loaded = maxf(0.,-roll*side)
	var bend = .295+.162*side+.094*cycle+.082*balance*side
	var loose = .192+.087*side+.075*cycle+.052*air_drift*side
	var fold = hover*bend+prone*loose*(1.-.38*surge)
	fold+=hover*(.12*casting+.17*powers.recoil)
	fold=lerpf(fold+.35*hover*aura.gather,.17+side*.08,hover*aura.release)
	fold += .25*loaded+.39*flare+.22*anticipation+.18*absf(leg_delay)+.12*maxf(0.,up_load)
	var thigh_aim = -.76*fold+.16*prone+.56*leg_delay-.21*flare+.09*side*hover*cycle+.17*hover*glide
	var leading=side!=launch.support_side
	thigh_aim+=(-.45 if leading else .22)*launch.drive
	fold+=(.56 if leading else .07)*launch.drive
	var thigh = spring("thigh"+suffix,thigh_aim,2.62+side*.24,dt,.84)
	var knee = spring("knee"+suffix,clampf(fold,.07,1.54),2.01+side*.18,dt,.74)
	var toe = .58*prone+.21*hover+.21*leg_delay-.24*anticipation+.15*cycle+.057*air_drift
	toe+=.52*launch.drive
	var foot = spring("ankle"+suffix,toe,1.48+side*.09,dt,.71)
	var out = -.098*side*prone+.078*roll+.056*cycle+.035*balance
	bend("Thigh"+suffix,thigh,side*(.08*hover+.057*cycle),out)
	bend("Knee"+suffix,knee)
	bend("Foot"+suffix,foot,0.,side*.063*cycle)

func animate_cape(dt,hover,drive):
	# A damped travelling bend travels along the fabric. The outside edge
	# catches more air during a turn. Damp the hem near the ground.
	var slipstream=smoothstep(.6,20.,Vector2(velocity.x,velocity.z).length())*hover
	slipstream+=gait.weight*landing_weight*(.36+.56*gait.run)
	slipstream+=.39*launch.drive
	# Keep a running fold after the shoulders stop, with more freedom
	# towards the outer edges of the hem.
	var draft=spring("wake",slipstream,1.89,dt,.78)
	var impulse=clampf(.14*hover+.22*prone+.11*drive+.31*flare+.35*push+.25*readiness-.057*bend_rate+.50*draft,.08,1.12)
	var billow=spring("cloth",impulse+.32*impact+.14*casting+.23*powers.recoil+.36*aura.release+.08*aura.level,2.,dt,.74)
	for side in [-1,0,1]:
		var track=["Right","Mid","Left"][side+1]
		var parent_pitch=0.
		var parent_yaw=0.
		var parent_roll=0.
		for i in 7:
			var u=i/6.
			var key=track+str(i)
			var phase=wind_phase-i*1.19+side*(.33+.61*u)
			var ripple=sin(phase)+.35*sin(phase*1.66+.8*side)
			var amplitude=(.050+.083*prone+.024*surge+.063*slipstream)*(.29+u)
			var load=clampf(roll*side,-.8,.8)
			var fold=draft*landing_weight*u*(.29*sin(1.47*wind_phase-1.6*i+.59*side)+.125*side*sin(wind_phase*.78-i*.54))
			var target=billow*(1.-.63*u)+amplitude*ripple+.105*load*u+fold
			target+=.087*side*sin(t*2.7-u*3.)*hover+.18*push*sin(u*PI)
			target+=.078*u*air_drift-.092*u*bend_rate+.16*readiness*u
			if suit.changing:
				var unfurl=suit.clock-.50-.37*u-.031*side
				target+=(.61-.36*draft)*smoothstep(0.,.203,unfurl)*(1.-smoothstep(.21,.56,unfurl))
			var pitch=spring(key,clampf(target+.56*draft*u,-.08,1.18),3.7-u*1.72,dt,.74)
			var yaw=(.13*turn+.055*fold+.025*roll_speed+.068*balance)*u+.053*sin(phase*.75)*u
			var bank=(-.22*roll-.068*roll_speed-.094*air_drift)*u+.036*cos(phase)*u
			bend(key,pitch-parent_pitch,yaw-parent_yaw,bank-parent_roll)
			parent_pitch=pitch
			parent_yaw=yaw
			parent_roll=bank
