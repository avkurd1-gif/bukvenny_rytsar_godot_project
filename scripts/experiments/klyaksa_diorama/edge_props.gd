extends RefCounted
## Low draw-call scenery for the two outdoor stages. There are no physics bodies.
var pieces: Array[Transform3D] = []
var colors: Array[Color] = []
var wood := Color("#543824")
var iron := Color("#4c4a4b")
var hemp := Color("#af8358")


func bar(a: Vector3, b: Vector3, width: float, color: Color, depth := 0.0) -> void:
	var direction := b - a
	var basis := Basis(Quaternion(Vector3.UP,direction.normalized()))
	pieces.append(Transform3D(basis.scaled_local(Vector3(width, direction.length(), depth if depth else width)), (a+b)*.5))
	colors.append(color)


func ring(center: Vector3, radius: float, width: float, tint: Color, vertical := false) -> void:
	var prev := center + Vector3.RIGHT * radius
	for k in range(1,17):
		var angle := k*TAU/16.0
		var point := center + (Vector3.RIGHT*cos(angle) + (Vector3.UP if vertical else Vector3.BACK)*sin(angle))*radius
		bar(prev,point,width,tint)
		prev = point


func rope(a: Vector3,b: Vector3) -> void:
	var last := a
	for i in range(1,13):
		var f := i/12.0
		var point := a.lerp(b,f) - Vector3.UP * sin(PI*f)*.28
		bar(last,point,.049,hemp)
		last = point


func cask(base: Vector3, scale: float) -> void:
	for i in 16:
		var step := Vector3(cos(i*TAU/16.0),0,sin(i*TAU/16.0))*scale
		var middle := base + Vector3.UP*.57*scale + step*.445
		var tint := wood.lightened(.025*((i*7)%4))
		bar(base+step*.38,middle,.168*scale,tint)
		bar(middle,base+Vector3.UP*1.14*scale+step*.38,.168*scale,tint)
	for y in [.13,.38,.84,1.04]:
		ring(base+Vector3.UP*y*scale,(.50 if y<.22 or y>.94 else .55)*scale,.065*scale,iron)
	for i in range(-3,4):
		var span := sqrt(.39*.39-i*i*.0115)
		var mid := base + Vector3(i*.107,1.12,0)*scale
		bar(mid-Vector3.BACK*span*scale,mid+Vector3.BACK*span*scale,.101*scale,wood.lightened(.045*(i%2+1)),.038*scale)


func road() -> void:
	for s in [-1,1]:
		var inner := Vector3(.28+s*3.93,.13,-15.58)
		var outer := inner + Vector3(2.07*s,0,-.17)
		for foot in [inner,outer]:
			bar(foot,foot+Vector3.UP*1.56,.25,wood)
			for y in [1.32,1.37,1.42]:
				bar(foot+Vector3.UP*y,foot+Vector3.UP*(y+.038),.282,hemp)
		for y in [.39,1.09]:
			bar(inner+Vector3.UP*y,outer+Vector3.UP*(y+.085*s),.16,wood.lightened(.035))
		rope(inner+Vector3.UP*1.40,outer+Vector3.UP*1.40)
	cask(Vector3(-4.44,.14,-16.16),1.2)
	cask(Vector3(-3.54,.14,-15.89),.79)
	var hub := Vector3(4.64,.94,-15.49)
	ring(hub,.87,.104,wood.lightened(.03),true)
	ring(hub,.93,.051,iron,true)
	for i in 10:
		var angle := TAU*i/10.0
		bar(hub,hub+Vector3(cos(angle),sin(angle),0)*.86,.062,hemp.darkened(.27))
	bar(hub-Vector3.BACK*.14,hub+Vector3.BACK*.16,.23,iron)


func jetty() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 36072
	for k in 10:
		var x := 5.59 + k*.353
		bar(Vector3(x,.26,5.51+rng.randf_range(-.23,.23)),Vector3(x,.24,8.9),.337,wood.lightened(rng.randf()*.095),.12)
	var a := Vector3(5.41,1.31,5.68)
	var b := Vector3(7.85,1.62,5.65)
	for top in [a,b,Vector3(5.47,1.54,7.99)]:
		bar(Vector3(top.x,-.3,top.z),top,.27,wood)
		for k in 4:
			var start: Vector3 = top - Vector3.UP*(.20+.052*k)
			bar(start,start+Vector3.UP*.046,.31,hemp)
	rope(a-Vector3.UP*.25,b-Vector3.UP*.25)
	for k in 42:
		var root := Vector3(rng.randf_range(-9.8,-5.35),-.16,rng.randf_range(5.85,7.98))
		var direction := Vector3(rng.randf_range(-.58,.53),rng.randf_range(.62,2.1),-.25)
		bar(root,root+direction,.046,Color("#52625b"))
		if k%3==0:
			bar(root+direction,root+direction+direction.normalized()*.34,.113,Color("#9a6037"))
		var leaf := Vector3(.38 if k%2 else -.35,.61,.09)
		bar(root,root+leaf,.077,Color("#57735e"))
		bar(root+leaf,root+leaf+Vector3(leaf.x,.15,.10),.046,Color("#72906e"))


func finish(parent: Node3D, tapered := false) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = .70
	var batch := MultiMesh.new()
	if tapered:
		var bough := CylinderMesh.new()
		bough.radial_segments=7
		bough.top_radius=.32
		bough.bottom_radius=.59
		bough.height=1.03
		bough.rings=1
		batch.mesh=bough
	else:
		batch.mesh = BoxMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.instance_count = pieces.size()
	for i in pieces.size():
		batch.set_instance_transform(i,pieces[i])
		batch.set_instance_color(i,colors[i])
	var geometry := MultiMeshInstance3D.new()
	geometry.multimesh = batch
	geometry.material_override = material
	geometry.layers = 3
	parent.add_child(geometry)
