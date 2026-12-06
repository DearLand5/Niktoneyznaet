extends CanvasLayer

const UI_FONT = preload("res://art/Interface.ttf")
const TITLE_FONT = preload("res://art/Title.ttf")
const INK := Color("#ede3d2")
const DIM := Color("#b2bdb2")
const AMBER := Color("#e8b778")
const OUTLINE := Color("#657166")
const SURFACE := Color(0.055, 0.080, 0.074, 0.96)

signal action(id: String)
signal look(relative: Vector2)
signal move(vector: Vector2)

var root := Control.new()
var gameplay := Control.new()
var buttons := Control.new()
var modal := Control.new()
var subtitle := Control.new()
var upper: Label
var heading: Label
var objective: Label
var status: Label
var point: Label
var notification: Label
var notify_count := 0
var frame := ColorRect.new()
var filter := ShaderMaterial.new()
var rain := ColorRect.new()
var weather := ShaderMaterial.new()
var movement := Vector2.ZERO
var joystick := -1
var look_finger := -1
var origin := Vector2.ZERO
var stick_ring := ColorRect.new()
var stick_knob := ColorRect.new()
var held: Dictionary = {}
var hitboxes: Dictionary = {}
var driving := false
var ui_settings: Dictionary
var input_open := false
var conversation_open := false

func setup(settings: Dictionary) -> void:
	ui_settings = settings
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item in [gameplay, subtitle, modal]:
		root.add_child(item)
		item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	root.move_child(frame, 0)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filter.shader = preload("res://art/picture.gdshader")
	frame.material = filter
	root.add_child(rain)
	root.move_child(rain, 0)
	rain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather.shader = preload("res://art/rain.gdshader")
	rain.material = weather
	rain.hide()
	upper = label(gameplay, Rect2(44, 32, 900, 24), "", 15, AMBER)
	heading = label(gameplay, Rect2(44, 57, 900, 32), "", 25)
	objective = label(gameplay, Rect2(44, 93, 870, 52), "", 18, DIM)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status = label(gameplay, Rect2(790, 26, 355, 47), "", 17)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	point = label(gameplay, Rect2(330, 324, 620, 69), "", 21)
	point.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notification = label(gameplay, Rect2(308, 495, 664, 52), "", 20, AMBER)
	notification.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notification.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gameplay.add_child(buttons)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay.add_child(stick_ring)
	gameplay.add_child(stick_knob)
	for ring in [stick_ring, stick_knob]:
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var shader := Shader.new()
		shader.code = "shader_type canvas_item; uniform float edge = 0.0; void fragment() { float d=distance(UV,vec2(0.5)); COLOR=vec4(0.83,0.87,0.74,(1.0-smoothstep(0.45,0.5,d))*smoothstep(edge-0.045,edge,d)*0.46); }"
		var style := ShaderMaterial.new()
		style.shader = shader
		style.set_shader_parameter("edge", 0.45 if ring == stick_ring else 0.0)
		ring.material = style
		ring.hide()

func label(parent: Node, rect: Rect2, words: String, font_size: int, color := INK, display := false) -> Label:
	var item := Label.new()
	item.position = rect.position
	item.size = rect.size
	item.text = words
	item.add_theme_font_override("font", TITLE_FONT if display else UI_FONT)
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	item.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.87))
	item.add_theme_constant_override("shadow_offset_x", 1)
	item.add_theme_constant_override("shadow_offset_y", 2)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item

func panel(parent: Node, rect: Rect2, color: Color) -> ColorRect:
	var child := ColorRect.new()
	child.position = rect.position
	child.size = rect.size
	child.color = color
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(child)
	return child

func style(bg: Color, outline: Color, border := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = outline
	box.set_border_width_all(border)
	box.set_corner_radius_all(3)
	box.content_margin_left = 12
	box.content_margin_right = 12
	return box

func button(parent: Node, rect: Rect2, title: String, id: String, primary := false, small := false) -> Button:
	var item := Button.new()
	item.text = title
	item.position = rect.position
	item.size = rect.size
	item.focus_mode = Control.FOCUS_NONE
	item.add_theme_font_override("font", UI_FONT)
	item.add_theme_font_size_override("font_size", 15 if small else 19)
	item.add_theme_color_override("font_color", Color("#151b17") if primary else INK)
	item.add_theme_color_override("font_hover_color", Color("#171d18") if primary else AMBER)
	item.add_theme_color_override("font_pressed_color", Color("#191b17"))
	item.add_theme_stylebox_override("normal", style(AMBER if primary else Color(0.07, 0.10, 0.09, 0.86), AMBER if primary else OUTLINE))
	item.add_theme_stylebox_override("hover", style(AMBER.lightened(0.10) if primary else Color("#24332c"), AMBER))
	item.add_theme_stylebox_override("pressed", style(AMBER.lightened(0.13), INK))
	item.pressed.connect(func(): action.emit(id))
	parent.add_child(item)
	return item

func reset(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func menus(key: String, title: String, metadata: String, options: Array) -> void:
	reset(modal)
	modal.show()
	input_open = false
	clear_touch()
	gameplay.hide()
	subtitle.hide()
	if key == "main":
		panel(modal, Rect2(0, 0, 649, 720), Color(0.028, 0.050, 0.044, 0.88))
		panel(modal, Rect2(63, 91, 56, 3), AMBER)
		label(modal, Rect2(64, 112, 565, 190), title, 70, INK, true)
		label(modal, Rect2(66, 303, 572, 31), metadata, 19, DIM)
		for i in options.size():
			var col := i % 2
			var row := i / 2
			var entry: Array = options[i]
			button(modal, Rect2(66 + col * 268, 382 + row * 57, 248, 45), entry[0], entry[1], i == 0)
	else:
		panel(modal, Rect2(0, 0, 1280, 720), Color(0.022, 0.040, 0.034, 0.75))
		panel(modal, Rect2(310, 73, 660, 575), SURFACE)
		panel(modal, Rect2(341, 103, 47, 3), AMBER)
		label(modal, Rect2(341, 121, 605, 58), title, 37, INK, true)
		var description := label(modal, Rect2(344, 191, 584, 76), metadata, 18, DIM)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		for i in options.size():
			var entry: Array = options[i]
			button(modal, Rect2(345, 263 + i * 44, 590, 37), entry[0], entry[1], i == 0)

func settings(view: Array, page: int) -> void:
	menus("settings", "Настройки", "", [])
	for i in view.size():
		var entry: Array = view[i]
		var y := 210.0 + i * 51.0
		label(modal, Rect2(350, y + 2, 272, 35), entry[1], 17)
		var slider := HSlider.new()
		slider.position = Vector2(618, y + 3)
		slider.size = Vector2(205, 30)
		slider.min_value = entry[2]
		slider.max_value = entry[3]
		slider.step = entry[4]
		slider.value = float(ui_settings[entry[0]])
		slider.focus_mode = Control.FOCUS_NONE
		slider.add_theme_stylebox_override("slider", style(Color("#27352c"), OUTLINE))
		slider.add_theme_stylebox_override("grabber_area", style(Color("#826c4c"), AMBER))
		slider.add_theme_stylebox_override("grabber_area_highlight", style(AMBER, AMBER))
		var value := label(modal, Rect2(850, y, 100, 34), setting_text(entry[0], slider.value), 16, AMBER)
		slider.value_changed.connect(func(number: float):
			ui_settings[entry[0]] = bool(number) if ui_settings[entry[0]] is bool else number
			value.text = setting_text(entry[0], number)
			action.emit("setting")
		)
		modal.add_child(slider)
	button(modal, Rect2(350, 566, 164, 47), "Назад", "settings_back")
	button(modal, Rect2(531, 566, 193, 47), "Сбросить", "settings_reset")
	button(modal, Rect2(741, 566, 194, 47), "Далее  %d/3" % (page + 1), "settings_next", true)

func setting_text(key: String, value: float) -> String:
	if ui_settings[key] is bool:
		return "Да" if bool(value) else "Нет"
	if key in ["fps", "subtitles"]:
		return str(int(value))
	return "%d%%" % int(value * 100.0)

func play() -> void:
	reset(modal)
	modal.hide()
	subtitle.hide()
	conversation_open = false
	input_open = true
	gameplay.show()
	buttons.show()

func layout(car: bool, forest: bool) -> void:
	driving = car
	reset(buttons)
	hitboxes.clear()
	buttons.modulate.a = float(ui_settings.opacity)
	var mirror := bool(ui_settings.left_handed)
	var entries: Array
	if car:
		entries = [
			["engine", "Мотор", 1082, 634, 132], ["gas", "Газ", 1130, 520, 99],
			["brake", "Тормоз", 1015, 520, 108], ["lights", "Фары", 1005, 429, 106],
			["wipers", "Дворники", 1119, 429, 127], ["phone", "Телефон", 1125, 300, 122],
			["station", "Радио", 1009, 300, 107], ["horn", "Гудок", 1118, 363, 127]
		]
	else:
		entries = [
			["interact", "Действие", 1066, 619, 177], ["run", "Бег", 1130, 520, 111],
			["crouch", "Присесть", 994, 520, 125], ["phone", "Телефон", 1119, 360, 124]
		]
		if forest:
			entries.append_array([["light", "Фонарь", 1120, 439, 123], ["item", "Предмет", 990, 439, 121], ["radio", "Рация", 1002, 360, 108]])
	for entry in entries:
		var factor := float(ui_settings.button_scale)
		var w := float(entry[4]) * factor
		var x := float(entry[2]) + (float(entry[4]) - w) * 0.5
		var rect := Rect2(1280.0 - x - w if mirror else x, float(entry[3]), w, 46.0 * factor)
		hitboxes[entry[0]] = rect
		var control := button(buttons, rect, entry[1], entry[0], entry[0] == "interact", true)
		if entry[0] in ["run", "gas", "brake"]:
			for connection in control.pressed.get_connections():
				control.pressed.disconnect(connection.callable)
			var id: String = entry[0]
			control.button_down.connect(func(): action.emit(id + "_down"))
			control.button_up.connect(func(): action.emit(id + "_up"))
	var pause_rect := Rect2(1164, 25, 82, 44)
	hitboxes["pause"] = pause_rect
	button(buttons, pause_rect, "Меню", "pause", false, true)
	var at := Vector2(1115, 654) if mirror else Vector2(135, 654)
	if car:
		var hint := label(buttons, Rect2(at.x - 104, at.y - 36, 210, 26), "←   РУЛЬ   →", 18, DIM)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		var hint := label(buttons, Rect2(at.x - 104, at.y - 36, 210, 26), "ДВИЖЕНИЕ", 14, DIM)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func banner(message: String) -> void:
	notify_count += 1
	var index := notify_count
	notification.text = message
	get_tree().create_timer(4.5).timeout.connect(func():
		if index == notify_count:
			notification.text = ""
	)

func words(speaker: String, text: String, skip: bool, blocking: bool) -> void:
	reset(subtitle)
	subtitle.show()
	conversation_open = blocking
	var back := panel(subtitle, Rect2(238, 534, 782, 156), Color(0.038, 0.069, 0.058, 0.96))
	panel(back, Rect2(0, 0, 3, 156), AMBER)
	label(back, Rect2(21, 12, 734, 28), speaker, 17, AMBER)
	var words_label := label(back, Rect2(21, 44, 727, 88), text, int(ui_settings.subtitles))
	words_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if blocking:
		button(back, Rect2(622, 108, 139, 34), "Далее", "next_line", false, true)
		if skip:
			button(back, Rect2(469, 108, 146, 34), "Пропустить", "skip", false, true)
		input_open = false
		buttons.hide()
		clear_touch()

func choice(title: String, choices: Array) -> void:
	reset(subtitle)
	subtitle.show()
	conversation_open = true
	var card := panel(subtitle, Rect2(309, 460, 662, 210), SURFACE)
	panel(card, Rect2(0, 0, 3, 210), AMBER)
	label(card, Rect2(25, 19, 610, 30), title, 20, AMBER)
	for i in choices.size():
		button(card, Rect2(25, 63 + i * 57, 612, 45), choices[i][0], choices[i][1], i == 0)

func clear_words() -> void:
	subtitle.hide()
	conversation_open = false
	if not modal.visible:
		input_open = true
		buttons.show()

func clear_touch() -> void:
	for id in held.values():
		if id in ["gas", "brake", "run"]:
			action.emit(id + "_up")
	held.clear()
	joystick = -1
	look_finger = -1
	stick_ring.hide()
	stick_knob.hide()
	move.emit(Vector2.ZERO)

func set_danger(danger: float) -> void:
	filter.set_shader_parameter("danger", danger)

func _input(event: InputEvent) -> void:
	if not input_open:
		return
	if event is InputEventScreenTouch:
		var where: Vector2 = event.position
		var index: int = event.index
		if event.pressed:
			for id in hitboxes:
				if hitboxes[id].has_point(where):
					held[index] = id
					action.emit(id + "_down" if id in ["gas", "brake", "run"] else id)
					get_viewport().set_input_as_handled()
					return
			var side := where.x > 640.0 if bool(ui_settings.left_handed) else where.x < 640.0
			if joystick == -1 and side and where.y > 260.0:
				joystick = index
				origin = where
				stick_ring.size = Vector2.ONE * 104
				stick_ring.position = where - Vector2.ONE * 52
				stick_knob.size = Vector2.ONE * 43
				stick_knob.position = where - Vector2.ONE * 21.5
				stick_ring.show()
				stick_knob.show()
			elif look_finger == -1:
				look_finger = index
		else:
			if held.has(index):
				var id: String = held[index]
				held.erase(index)
				if id in ["gas", "brake", "run"]:
					action.emit(id + "_up")
			if index == look_finger:
				look_finger = -1
			if index == joystick:
				joystick = -1
				stick_ring.hide()
				stick_knob.hide()
				move.emit(Vector2.ZERO)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == joystick:
			var distance: Vector2 = (event.position - origin).limit_length(53.0)
			stick_knob.position = origin + distance - Vector2.ONE * 21.5
			move.emit(distance / 53.0)
		elif event.index == look_finger:
			look.emit(event.relative)
		get_viewport().set_input_as_handled()
