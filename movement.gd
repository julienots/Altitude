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
var launch_clock=0.
var preload_weight=0.
var passage=0.
var anticipation=0.
var cam_pull=0.
var demand=0.
var descending=0.
var roll_speed=0.

func spring(key:String, target:float, hz:float, dt:float, damping:float=.93)->float:
	var x:float=channels.get(key,target)
	var v:float=rates.get(key,0.)
	var w=TAU*hz
	# Implicit damped oscillator, stable even when a frame takes 60 ms.
	var a=1.+2.*damping*w*dt
	v=(v+w*w*dt*(target-x))/(a+w*w*dt*dt)
	x+=dt*v
	rates[key]=v
	channels[key]=x
	return x

func cloth_phase(speed:float,dt:float):
	wind_phase=fmod(wind_phase+dt*(3.25+sqrt(speed)*1.03),TAU*100.)
