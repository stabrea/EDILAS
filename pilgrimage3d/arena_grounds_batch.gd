extends "res://pilgrimage3d/prop_batch.gd"
## Shared static surfaces for the court, its relief, and emissive inlays.

func tri(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	timber.tri(a,b,c,color)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	timber.quad(a,b,c,d,color)

func beam(a: Vector3,b: Vector3,radius: float,color: Color) -> void:
	tube(a,b,radius,radius,color,5)

func panel(x: float, z: float, w: float, d: float, h: float, color: Color) -> void:
	var origin := Vector3(x-w*0.5,h,z-d*0.5)
	var u := Vector3.RIGHT*w
	var v := Vector3.BACK*d
	quad(origin,origin+v,origin+v+u,origin+u,color)

# An inclined face on each side keeps the silhouette of a stone or plank
# visible in raking light. The floor below the joint remains a single panel.
func slab(x: float,z: float,w: float,d: float,h: float,lip: float,tint: Color) -> void:
	var p := Vector3(x,h,z)
	var x_axis := Vector3.RIGHT*(w*0.5-lip)
	var z_axis := Vector3.BACK*(d*0.5-lip)
	var a := p-x_axis-z_axis
	var b := p-x_axis+z_axis
	var c := p+x_axis+z_axis
	var e := p+x_axis-z_axis
	var skirt := Vector3.DOWN*lip*0.49
	var a0 := a+skirt+Vector3(-lip,0,-lip)
	var b0 := b+skirt+Vector3(-lip,0,lip)
	var c0 := c+skirt+Vector3(lip,0,lip)
	var e0 := e+skirt+Vector3(lip,0,-lip)
	quad(a,b,c,e,tint)
	quad(a0,b0,b,a,tint)
	quad(b0,c0,c,b,tint)
	quad(c0,e0,e,c,tint)
	quad(e0,a0,a,e,tint)

func ring(center: Vector3, radius: float, band: float, tint: Color) -> void:
	for i: int in 72:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/72.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/72.0)
		quad(center+a*(radius-band),center+a*radius,center+b*radius,center+b*(radius-band),tint)

func stone(center: Vector3, radius: Vector3, tint: Color, jitter: float) -> void:
	var cap := center+Vector3(0.16,1,0.11)*radius
	for i: int in 6:
		var p := Vector3.RIGHT.rotated(Vector3.UP,jitter+TAU*i/6.0)*radius
		var q := Vector3.RIGHT.rotated(Vector3.UP,jitter+TAU*(i+1)/6.0)*radius
		var a := center+p
		var b := center+q
		var u := cap+p*(0.7+0.16*sin(31.0*i+jitter))-Vector3.UP*radius.y*0.21
		var v := cap+q*(0.7+0.16*sin(31.0*((i+1)%6)+jitter))-Vector3.UP*radius.y*0.21
		quad(a,b,v,u,tint.darkened(0.07*absf(sin(i*2.0+jitter))))
		tri(u,v,cap,tint)

func commit(parent: Node3D) -> void:
	var layers := bake(true)
	for i in layers.size():
		var mesh := layers[i]
		if mesh.get_surface_count() == 0:
			continue
		var node := MeshInstance3D.new()
		node.name = "Masonry" if i == 0 else "Inlays"
		node.mesh = mesh
		if i > 0:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
