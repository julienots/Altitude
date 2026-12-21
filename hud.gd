extends Control
var street=""
var rival_title=""
var rival_life=0.
var rival_color=Color.WHITE
var guard=1.
var warning=-1.
var damage=0.
var suit_tap=false
var hero_mode=false
var dressing=false
var torso=Vector2(-1000,-1000)
var torso_reach=54.
var presses={}
var stick=Vector2.ZERO
var on_foot=false
var running=false
var origin=Vector2.ZERO
var fingers={}
var orbit=Vector2.ZERO
var speed=0.
var altitude=0.
var cooldown=0.
var heading=0.
var time=0.
var rush=0.
var pulse=false
var muted=false
var request=""
var cooldowns={}
var casting=""
var awaken=false
var awakened=false
var power_level=0.
const GOLD=Color("ffd070")
const Powers=preload("res://powers.gd")
const NAMES={"metal":"MÉTAL","solar":"SOLEIL","arcane":"ARCANE"}
const KEYS={KEY_1:"metal",KEY_2:"solar",KEY_3:"arcane"}
const ICE=Color("bcf5ff")
const INK=Color(.016,.047,.09,.58)
const LINE=Color(.88,.96,1.,.55)
const WHITE=Color.WHITE
func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE

func centers():
	return {"up":size-Vector2(103,257),"down":size-Vector2(103,145),"boost":size-Vector2(234,135),"power":size-Vector2(222,265),"metal":size-Vector2(331,348),"solar":size-Vector2(354,211),"arcane":size-Vector2(199,395),"awaken":size-Vector2(79,395),"reset":Vector2(size.x-159,59),"sound":Vector2(size.x-73,59)}

func recenter():
	orbit=Vector2(wrapf(-heading,-PI,PI),0.)

func clear_input():
	presses.clear()
	suit_tap=false
	awaken=false
	fingers.clear()
	request=""
	pulse=false
	stick=Vector2.ZERO

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:clear_input()

func stick_center():
	return Vector2(158,size.y-156)

func sample_stick(point):
	stick=((point-origin)/81.).limit_length()

func _input(e):
	if e is InputEventScreenTouch:
		if e.pressed:
			for k in centers():
				if k not in ["reset","sound"] and (not hero_mode or dressing):continue
				if e.position.distance_to(centers()[k])<(39 if k in ["sound","reset"] else 57):
					fingers[e.index]=k
					if k=="power":pulse=true
					if k=="awaken":awaken=true
					if k=="reset":recenter()
					if k in NAMES:request=k
					if k=="sound":muted=not muted
					return
			# The torso also works through the cape, from the rear camera.
			# A drag starting on it is still an ordinary orbit gesture.
			var local=(e.position-torso)/Vector2(torso_reach,torso_reach*1.14)
			if not dressing and local.length()<=1. and (not hero_mode or on_foot):
				fingers[e.index]="chest"
				presses[e.index]=e.position
				return
			if e.position.x<size.x*.45 and not fingers.values().has("stick"):
				fingers[e.index]="stick"
				# Use the pad itself on touch-down, or float under a thumb
				# starting elsewhere in the left input zone.
				origin=stick_center() if e.position.distance_to(stick_center())<=105. else e.position
				sample_stick(e.position)
			else:fingers[e.index]="orbit"
		else:
			if fingers.get(e.index)=="stick":stick=Vector2.ZERO
			if fingers.get(e.index)=="chest" and not e.canceled and e.position.distance_to(presses[e.index])<16.:
				suit_tap=true
			presses.erase(e.index)
			fingers.erase(e.index)
	elif e is InputEventScreenDrag:
		if fingers.get(e.index)=="chest" and e.position.distance_to(presses[e.index])>=16.:
			fingers[e.index]="orbit"
			presses.erase(e.index)
		if fingers.get(e.index)=="stick":sample_stick(e.position)
		if fingers.get(e.index)=="orbit":
			orbit.x=wrapf(orbit.x-e.relative.x*.006,-PI,PI)
			orbit.y=clampf(orbit.y+e.relative.y*.005,-.55,1.)
	elif e is InputEventKey and not e.echo:
		if e.keycode==KEY_T and e.pressed:suit_tap=true
		if e.keycode==KEY_F and e.pressed:pulse=true
		if e.keycode==KEY_E and e.pressed:awaken=true
		if e.keycode==KEY_R and e.pressed:recenter()
		if e.keycode in KEYS:
			if e.pressed:
				request=KEYS[e.keycode]
				fingers[-e.keycode]=request
			else:fingers.erase(-e.keycode)

func active(k):return fingers.values().has(k)
func label(p,s,n,col=WHITE):
	var font=ThemeDB.fallback_font
	var w=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
	draw_string(font,p+Vector2(-w*.5,1),s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,Color(0,0,0,.65))
	draw_string(font,p-Vector2(w*.5,0),s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,col)

func chevron(p,d):
	draw_polyline(PackedVector2Array([p+Vector2(-14,6*d),p-Vector2(0,5*d),p+Vector2(14,6*d)]),WHITE,3.,true)
func draw_power(k,p):
	var col=Powers.COLORS[k].lerp(WHITE,.28)
	var amount=cooldowns.get(k,0.)/Powers.DELAYS[k]
	var selected=casting==k
	var alpha=1. if selected or amount<=0. else .52
	draw_circle(p,51,Color("0a1229ce"))
	draw_arc(p,50,0.,TAU,56,Color(col,.26),2.,true)
	draw_arc(p,50,-PI*.5,TAU*(1.-amount)-PI*.5,64,col,3.,true)
	if selected:
		draw_circle(p,48,Color(col,.25))
		draw_arc(p,54.,0.,TAU,56,Color(col,.47),2.,true)
	var center=p-Vector2(0,10)
	col.a=alpha
	match k:
		"metal":
			draw_arc(center,12,0,PI,24,col,6.,true)
			for side in [-1,1]:
				var base=center+Vector2(12*side,0)
				draw_line(base,base-Vector2(0,10),col,6.)
				draw_line(base-Vector2(0,12),base-Vector2(0,16),col,6.)
		"solar":
			draw_circle(center,7,col)
			for j in 8:
				var ray=Vector2.RIGHT.rotated(j*PI*.25)
				draw_line(center+ray*10,center+ray*17,col,2.5,true)
		"arcane":
			draw_arc(center,16,-PI*.5,TAU-PI*.5,7,col,2.5,true)
			draw_arc(center,9,0,TAU,5,col,2.5,true)
			draw_circle(center,3,col)
	label(p+Vector2(0,26),NAMES[k],15,Color(WHITE,alpha))

func draw_awakening(p):
	draw_circle(p,51,Color("22162aec").lerp(Color("ac480c"),power_level))
	draw_arc(p,50,0.,TAU,60,GOLD,2.5,true)
	if awakened:
		draw_arc(p,55,-PI*.5,TAU*maxf(.001,power_level)-PI*.5,64,Color("fffbc4"),3.,true)
	var center=p-Vector2(0,10)
	var crown=PackedVector2Array()
	for v in [Vector2(-19,-8),Vector2(-9,0),Vector2(-6,-13),Vector2(0,-21),Vector2(6,-6),Vector2(10,0),Vector2(19,-8),Vector2(13,9),Vector2(0,16),Vector2(-13,9)]:
		crown.append(center+v)
	draw_colored_polygon(crown,GOLD)
	draw_colored_polygon(PackedVector2Array([center+Vector2(0,-6),center+Vector2(6,5),center+Vector2(0,12),center+Vector2(-6,5)]),Color("fffcd4") if awakened else Color("8c3e11"))
	label(p+Vector2(0,26),"ÉVEIL",15,WHITE)

func draw_encounter():
	if damage>0.:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1.,.15,.06,damage*.28),false,12.)
	if not hero_mode or dressing:return
	if guard<1. or not rival_title.is_empty():
		draw_rect(Rect2(41,122,194,29),Color("081624dc"))
		label(Vector2(82,142),"ARMURE",13,ICE)
		draw_rect(Rect2(125,133,98,6),Color("455260"))
		draw_rect(Rect2(125,133,98*guard,6),ICE if guard>.01 else GOLD)
	if rival_title.is_empty():return
	var a=Vector2(size.x*.5-117.,83.)
	draw_rect(Rect2(a,Vector2(234,46)),Color("081624d9"))
	var text=rival_title+("   •   TIR" if warning>=0. else "")
	label(a+Vector2(117,22),text,16,rival_color.lerp(WHITE,.54))
	draw_rect(Rect2(a+Vector2(12,31),Vector2(210,5)),Color("435264"))
	draw_rect(Rect2(a+Vector2(12,31),Vector2(210*rival_life,5)),rival_color)
	if warning>=0.:draw_rect(Rect2(a+Vector2(0,44),Vector2(234*warning/.83,2)),GOLD)

func _draw():
	draw_encounter()
	if rush>.03:
		for i in 46:
			var a=i*2.39996
			var phase=fposmod(i*.318+time*(1.9+.07*(i%9)),1.)
			var ray=Vector2(cos(a),sin(a))*size
			var p=size*.5+ray*(.29+phase*.44)
			draw_line(p,p+ray*(.014+phase*.093),Color(.82,.93,1.,.26*rush*sin(phase*PI)),1.4,true)
	var c=Vector2(size.x*.5,42)
	draw_arc(Vector2(68,53),22,-1.2,3.8,56,ICE,3,true)
	draw_colored_polygon(PackedVector2Array([Vector2(49,62),Vector2(85,31),Vector2(73,69),Vector2(68,52)]),WHITE)
	label(Vector2(165,60),"N O C T I S   II",19)
	if not street.is_empty():
		draw_rect(Rect2(41,88,194,30),Color("081624b5"))
		draw_rect(Rect2(41,88,3,30),ICE)
		label(Vector2(138,109),street,15,ICE)
	for i in range(-9,10):
		var deg=roundi(rad_to_deg(heading)/5.)+i
		var x=c.x+(deg*5.-rad_to_deg(heading))*4.2
		var major=posmod(deg,9)==0
		draw_line(Vector2(x,36),Vector2(x,46 if major else 42),LINE,1.6)
		if major:label(Vector2(x,29),["N","NE","E","SE","S","SO","O","NO"][posmod(roundi(deg/9.),8)],14)
	draw_colored_polygon(PackedVector2Array([c+Vector2(-5,15),c+Vector2(0,7),c+Vector2(5,15)]),ICE)
	var joy=origin if active("stick") else stick_center()
	draw_circle(joy,88,INK)
	draw_arc(joy,88,0,TAU,80,LINE,2,true)
	for j in 4:
		var dir=Vector2.UP.rotated(j*PI*.5)
		draw_line(joy+dir*68,joy+dir*79,ICE,3)
	if on_foot:
		var col=GOLD if running else ICE
		draw_arc(joy,45,0.,TAU,48,Color(col,.42),1.6,true)
		var status="COURSE" if running else ("MARCHE" if speed>.10 else "AU SOL")
		label(joy+Vector2(0,116),status,16,col)
	if stick.length()>.075:
		var a=stick.angle()
		draw_arc(joy,88,a-.28,a+.28,14,GOLD if running else ICE,5.,true)
	draw_circle(joy+stick*68,33,LINE)
	draw_arc(joy+stick*68,33,0,TAU,48,WHITE,1.6,true)
	if not hero_mode and not dressing and speed<.15 and not active("orbit"):draw_suit_prompt()
	for k in centers():
		if k not in ["reset","sound"] and (not hero_mode or dressing):continue
		var p=centers()[k]
		if k in NAMES:
			draw_power(k,p)
			continue
		if k=="awaken":
			draw_awakening(p)
			continue
		var r=30 if k in ["sound","reset"] else (57 if k=="boost" else 48)
		draw_circle(p,r,Color(.12,.58,.75,.66) if active(k) else INK)
		draw_arc(p,r,0,TAU,64,ICE if k in ["boost","power"] else LINE,2,true)
		match k:
			"up","down":
				chevron(p+Vector2(0,-6),1 if k=="up" else -1)
				chevron(p+Vector2(0,6),1 if k=="up" else -1)
			"boost":
				chevron(p-Vector2(0,16),1)
				chevron(p-Vector2(0,5),1)
				label(p+Vector2(0,25),"BOOST",16,ICE)
			"power":
				for j in 3:draw_arc(p-Vector2(0,10),4+j*6,0,TAU,40,ICE,2,true)
				label(p+Vector2(0,25),"ONDE",15)
				if cooldown>0:draw_arc(p,43,-PI*.5,TAU*(1.-cooldown/2.5)-PI*.5,64,WHITE,4,true)
			"reset":
				draw_arc(p,12.,0.,TAU,30,WHITE,2.,true)
				draw_circle(p,3.,ICE)
				for i in 4:
					var v=Vector2.RIGHT.rotated(i*PI*.5)
					draw_line(p+v*9,p+v*18,WHITE,2.,true)
			"sound":
				for i in 5:
					var v=Vector2(0,3+((i*7)%11))
					draw_line(p+Vector2(i*5-10,0)-v,p+Vector2(i*5-10,0)+v,WHITE,2)
				if muted:draw_line(p+Vector2(-14,14),p+Vector2(14,-14),ICE,3)
	var b=Vector2(size.x*.5,size.y-58)
	draw_rect(Rect2(b-Vector2(139,30),Vector2(278,62)),INK)
	draw_line(b-Vector2(0,14),b+Vector2(0,14),LINE,1)
	label(b+Vector2(-87,9),str(roundi(speed*3.6)),26)
	label(b+Vector2(-34,8),"KM/H",13,ICE)
	label(b+Vector2(31,8),"ALT",13,ICE)
	label(b+Vector2(87,9),str(roundi(altitude))+" m",21)

func draw_suit_prompt():
	var p=torso
	var pulse_size=15.+3.*sin(4.2*time)
	draw_circle(p,12.,Color("04263588"))
	draw_arc(p,pulse_size,0,TAU,40,Color(ICE,.55),1.6,true)
	draw_arc(p,10.,0,TAU,36,ICE,2.,true)
	draw_circle(p,3.,Color.WHITE)
	var end=p+Vector2(107,-35)
	draw_polyline(PackedVector2Array([p+Vector2(21,0),p+Vector2(51,0),end-Vector2(16,0),end]),ICE,1.4,true)
	draw_rect(Rect2(end-Vector2(0,22),Vector2(214,44)),Color("081624de"))
	draw_rect(Rect2(end-Vector2(0,22),Vector2(3,44)),ICE)
	label(end+Vector2(107,6),"TOUCHE LE TORSE",19,ICE)
