extends RefCounted
## Presentation only. Checks, downloads and handoffs stay in the game controller.
const MARK: Texture2D = preload("res://icons/emblem.png")
const DISPLAY: Font = preload("res://fonts/Cinzel.ttf")
const GOLD := Color("#ffda90")
const MIST := Color("#c1d2d2")
const PAPER := Color("#fff1d5")

static func build(panel: PanelContainer, data: Dictionary) -> void:
	var scale: float = panel._scale
	var column: VBoxContainer = panel.content
	column.add_theme_constant_override("separation",roundi(10*scale))
	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation",roundi(15*scale))
	column.add_child(header)
	var emblem := TextureRect.new()
	emblem.texture = MARK
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2.ONE*roundf(52*scale)
	emblem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(emblem)
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation",0)
	header.add_child(title)
	var nameplate: Label = panel._label("EDILAS",26,GOLD)
	nameplate.add_theme_font_override("font",DISPLAY)
	title.add_child(nameplate)
	var version: Label = panel._label("Installed  ·  v"+str(data.version),15,MIST)
	version.name = "InstalledVersion"
	title.add_child(version)
	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 1
	divider.color = Color("#384548")
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(divider)
	var status: Label = panel._label(data.body,17,PAPER)
	status.name = "UpdateStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.custom_minimum_size.y = 36*scale
	column.add_child(status)
	if data.get("downloading",false):
		var progress := ProgressBar.new()
		progress.name = "DownloadProgress"
		progress.custom_minimum_size.y = 26*scale
		progress.add_theme_stylebox_override("background",panel._style(Color("#132831")))
		progress.add_theme_stylebox_override("fill",panel._style(Color("#276252")))
		progress.add_theme_color_override("font_color",PAPER)
		progress.add_theme_font_size_override("font_size",roundi(15*scale))
		column.add_child(progress)
	for entry: Dictionary in data.rows:
		var primary: bool = panel.rows.is_empty() and not entry.id.begins_with("discard")
		var action: Button = panel._button(entry.label,17,primary)
		action.set_meta("id",entry.id)
		action.accessibility_name = entry.label
		action.accessibility_description = entry.detail
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		action.mouse_filter = Control.MOUSE_FILTER_PASS
		action.custom_minimum_size.y = maxf(panel._side,48*scale)
		if entry.get("busy",false):
			action.disabled = true
			action.add_theme_stylebox_override("disabled",panel._style(Color("#19313a")))
			action.add_theme_color_override("font_disabled_color",MIST)
		else:
			if not primary:
				action.add_theme_stylebox_override("normal",panel._style(Color("#132831"),Color("#35515c")))
			action.pressed.connect(panel.chosen.emit.bind(entry.id))
		column.add_child(action)
		panel.rows.append(action)
		if not entry.detail.is_empty():
			var hint: Label = panel._label(entry.detail,15,MIST)
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(hint)
