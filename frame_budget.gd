extends RefCounted

# Reduce 3D cost in two stages during prolonged slow frames. Avoid changing
# buffers on one-off spikes, and leave the touch interface at full resolution.
var level=0
var elapsed=0.
var frames=0
var grace=1.5
var headroom=0.
var recovery_wait=18.
var last_upgrade=false
var view:Viewport
var light:DirectionalLight3D
var base_scale=1.

func configure(viewport:Viewport,sun:DirectionalLight3D,height:int):
	view=viewport
	light=sun
	base_scale=clampf(840./maxi(1,height),.54,.9)
	apply_quality()

func apply_quality():
	view.scaling_3d_scale=maxf(.45,base_scale*[1.,.86,.75][level])
	view.msaa_3d=Viewport.MSAA_2X if level==0 else Viewport.MSAA_DISABLED
	light.shadow_enabled=level<2

func sample(dt:float):
	if grace>0. or dt<=0. or dt>.25:
		grace=maxf(0.,grace-dt)
		return
	elapsed+=dt
	frames+=1
	if elapsed<1.5:return
	var fps=frames/elapsed
	var prev=level
	if fps<48. and level<2:
		level+=1
		if last_upgrade:recovery_wait=60.
	elif fps>58. and level>0:
		headroom+=elapsed
		if headroom>=recovery_wait:level-=1
	else:
		headroom=0.
	if level!=prev:
		apply_quality()
		headroom=0.
		last_upgrade=level<prev
		grace=1.0
	elapsed=0.
	frames=0
