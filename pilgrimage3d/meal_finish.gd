extends RefCounted
## Four local tiles, each with color grain and roughness in the alpha channel.
## A dish keeps one opaque surface, even where the sauce touches a dry crust.
enum Finish { CERAMIC, BROTH, ROASTED, FRESH }
const Batch = preload("res://pilgrimage3d/prop_batch.gd")
const TILE := 80
const ROUGH := [0.31,0.21,0.78,0.52]
const GRAIN := [0.042,0.030,0.145,0.082]
static var _shared: StandardMaterial3D

static func _material() -> StandardMaterial3D:
	if _shared: return _shared
	var image:=Image.create(TILE*2,TILE*2,false,Image.FORMAT_RGBA8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=34891
	for k: int in 4:
		var corner:=Vector2i(k%2,k/2)*TILE
		for row in TILE:
			for x in TILE:
				var pore:=rng.randf()
				var fleck:float=GRAIN[k]*pore*pore
				if k==Finish.ROASTED and pore>.969: fleck+=.19
				var base:=Color(1.0-fleck*.66,1.0-fleck,1.0-fleck*1.16)
				base.a=clampf(ROUGH[k]+(pore-.5)*.13,0.1,.98)
				image.set_pixel(corner.x+x,corner.y+row,base)
	image.generate_mipmaps()
	var glaze:=ImageTexture.create_from_image(image)
	_shared=StandardMaterial3D.new()
	_shared.vertex_color_use_as_albedo=true
	_shared.vertex_color_is_srgb=true
	_shared.cull_mode=BaseMaterial3D.CULL_DISABLED
	_shared.albedo_texture=glaze
	_shared.roughness_texture=glaze
	_shared.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	_shared.metallic_specular=.44
	return _shared

static func bake(batch: Batch, ceramic_end: int, liquid_end: int, main: Finish) -> ArrayMesh:
	var arrays:=batch.timber.finish().surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var uv:=PackedVector2Array()
	uv.resize(points.size())
	for i in points.size():
		var p:=points[i]
		var section:=Finish.CERAMIC if i<ceramic_end else (Finish.BROTH if i<liquid_end else main)
		# Oblique projection avoids stripes on the plate's upright sides.
		var plane:=Vector2(p.x+p.y*.33,p.z-p.y*.38)*.53
		uv[i]=Vector2(section%2,section/2)*.5+Vector2(.25,.25)+plane
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,_material())
	return mesh
