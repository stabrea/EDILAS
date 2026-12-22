extends SceneTree
const RiverArt = preload("res://journey/river_art.gd")
func _initialize() -> void:
	var river := RiverArt.new()
	var out := Image.create(174,116,false,Image.FORMAT_RGBA8)
	var names := ["","trout","pike","lantern","glass","sun"]
	for i: int in names.size():
		var texture := river.sigil(names[i],i)
		var src := texture.get_image()
		out.blit_rect(src,Rect2i(0,0,58,58),Vector2i((i%3)*58,floori(i/3.0)*58))
	out.resize(696,464,Image.INTERPOLATE_NEAREST)
	print(out.save_png("res://journey/proof/river.png"))
	quit()
