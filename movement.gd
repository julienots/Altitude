extends Node3D
# Each channel retains its own angular velocity, including across interrupted poses.
var channels={}
var rates={}
var lean=0.
var gaze=0.
var chest_turn=0.
var leg_delay=0.
var wind_phase=0.
var inertia=Vector3.ZERO
var readiness=0.
var landing_weight=0.
var launch=preload("res://launch.gd").new()
var passage=0.
var anticipation=0.
var cam_pull=0.
var demand=0.
var descending=0.
var roll_speed=0.

var glide = 0.

# One radial dead zone and a circular limit in every direction.
func stick_amount(axis:Vector2)->float:
	return clampf((axis.length()-.065)/.935,0.,1.)

func glide_speed(amount:float)->float:
	return 14.*amount*(.35+.65*amount)

func ground_speed(amount:float)->float:
	# Leave roughly half the travel for precision walking.
	if amount<.50:return 3.48*amount
	var stride=(amount-.5)*2.
	return 1.74+stride*(2.+2.06*stride)

func spring(key:String, target:float, hz:float, dt:float, damping:float=.93)->float:
	# Solve the damped oscillator for this time interval, retaining velocity
	# across reversals. No change of stiffness when frame time fluctuates.
	var x:float=channels.get(key,target)-target
	var v:float=rates.get(key,0.)
	var w=TAU*hz
	var drag=w*damping
	var decay=exp(-drag*dt)
	var c=1.
	var s=dt
	if damping<.99999:
		var freq=w*sqrt(1.-damping*damping)
		c=cos(freq*dt)
		s=sin(freq*dt)/freq
	var next=target+decay*(x*c+(v+drag*x)*s)
	rates[key]=decay*(v*c-(drag*v+w*w*x)*s)
	channels[key]=next
	return next

func cloth_phase(speed:float,dt:float):
	wind_phase=fmod(wind_phase+dt*(3.25+sqrt(speed)*1.03),TAU*100.)

# Slowly changing load across the hips, with a different period from breathing.
var balance = 0.
var air_drift = 0.
var bend_rate = 0.
var flare = 0.
var extension = 0.
var arms = {}

func weight_shift(clock: float, dt: float, airborne: float, speed: float):
	var phase = clock*1.23 + .51*sin(.83*clock)
	var shift = .71*sin(phase)+.29*sin(2.03*clock+.31)
	balance = spring("balance", shift, 1.03, dt)
	var eddy = .66*sin(clock*2.59+.76*sin(clock*1.17))+.34*sin(4.21*clock)
	air_drift = spring("drift",eddy*airborne*(.53+.47*speed),1.26,dt,.8)
