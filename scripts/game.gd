extends Node

const World = preload("res://scripts/world.gd")
const Player = preload("res://scripts/player.gd")
const Hud = preload("res://scripts/hud.gd")
const Save = preload("res://scripts/save.gd")
const Sound = preload("res://scripts/sound.gd")
const Creature = preload("res://scripts/creature.gd")

const SETTING_PAGES := [
	[["volume", "Общая громкость", 0.0, 1.0, 0.05], ["music", "Музыка", 0.0, 1.0, 0.05], ["air", "Окружение", 0.0, 1.0, 0.05], ["radio", "Телефон и рация", 0.0, 1.0, 0.05], ["subtitles", "Размер субтитров", 20, 32, 2]],
	[["brightness", "Яркость", 0.55, 1.6, 0.05], ["fps", "Ограничение FPS", 30, 60, 30], ["quality", "Плёночное зерно", 0.0, 1.0, 1], ["blood", "Интенсивность крови", 0.0, 1.0, 0.05], ["flash", "Проблесковые маячки", 0, 1, 1]],
	[["sensitivity", "Чувствительность", 0.3, 2.2, 0.05], ["sway", "Покачивание камеры", 0.0, 1.0, 0.05], ["drink", "Эффект опьянения", 0.0, 1.0, 0.05], ["opacity", "Прозрачность кнопок", 0.3, 1.0, 0.05], ["left_handed", "Режим для левшей", 0, 1, 1], ["button_scale", "Размер кнопок", 0.8, 1.1, 0.05], ["vibration", "Вибрация", 0, 1, 1]]
]

var storage := Save.new()
var hud := Hud.new()
var sound := Sound.new()
var world: World
var player: Player
var menu_camera: Camera3D
var settings: Dictionary
var story: Dictionary
var state: Dictionary = {}
var chapter := 0
var menu := ""
var settings_origin := "main"
var settings_page := 0
var current_dialogue := ""
var dialogue_lines: Array = []
var dialogue_index := 0
var dialogue_done := Callable()
var dialogue_choice: Array = []
var drive_talk := 0.0
var drive_line := -1
var drive_branch: Array = []
var drive_branch_done := false
var fm := 0
var road_marks: Dictionary = {}
var focused: Variant
var play_time := 0.0
var tension := 0.0
var next_breath := 0.0
var cut_camera: Camera3D
var animation: AnimationPlayer
var cinematic_done := Callable()
var cinematic_key := ""
var preparing := false

func _ready() -> void:
	story = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	storage.load_data()
	settings = storage.record.settings
	add_child(hud)
	hud.setup(settings)
	hud.action.connect(action)
	hud.move.connect(func(vector: Vector2):
		if is_instance_valid(player):
			player.movement = vector
	)
	hud.look.connect(func(relative: Vector2):
		if is_instance_valid(player):
			player.aim_motion(relative)
	)
	add_child(sound)
	sound.setup(settings)
	apply_settings()
	main_menu()

func defaults_for(index: int) -> Dictionary:
	return {
		"vera": index > 1, "keys": index > 1, "window": false, "attacked": false,
		"radio": index > 4, "andrey": index > 5, "med": 0, "cells": 0, "fuse": false,
		"power": false, "gate": false, "bandaged": false, "carried": false, "bait": false,
		"trust": 0, "photos": 0, "cabin_open": false, "grate_open": false, "siren_on": false, "evidence": false, "health": 100.0,
		"battery": 100.0, "collected": [], "time": 0.0, "missed": false
	}

func replace_world(index: int, with_player: bool, restored := {}) -> void:
	preparing = true
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	world = World.new()
	hud.weather.set_shader_parameter("strength", 0.63)
	world.name = "Level"
	add_child(world)
	world.setup(index, settings)
	player = null
	menu_camera = null
	cut_camera = null
	animation = null
	focused = null
	current_dialogue = ""
	dialogue_lines = []
	dialogue_choice = []
	drive_talk = 0.0
	drive_line = -1
	drive_branch.clear()
	drive_branch_done = false
	road_marks.clear()
	chapter = index
	hud.rain.visible = chapter in [0, 2, 3, 4]
	tension = 0.0
	hud.set_danger(0)
	hud.notification.text = ""
	sound.region(index)
	if with_player:
		var at: Vector3 = world.spawn
		var yaw: float = world.yaw
		if restored.has("position"):
			var saved: Array = restored.position
			at = Vector3(float(saved[0]), float(saved[1]), float(saved[2]))
			yaw = float(restored.get("yaw", 0.0))
		player = Player.new()
		player.name = "Player"
		world.add_child(player)
		player.setup(world, settings, at, yaw)
		player.health = float(state.health)
		player.battery = float(state.battery)
		player.footstep.connect(footstep)
		player.road_event.connect(road_event)
		player.fallen.connect(died.bind("Падение"))
		if is_instance_valid(world.monster):
			world.monster.target = player
			world.monster.struck.connect(hurt)
			world.monster.state_changed.connect(creature_state)
		if chapter >= 4 and chapter <= 6:
			world.set_power(bool(state.power))
			world.cabin_door.rotation.y = -1.57 if state.cabin_open else 0.0
			world.grate.position.y = 2.25 if state.grate_open else 0.01
			if state.gate:
				world.open_gate(false)
			world.survivor.visible = not state.carried and not state.bait
			if state.bait:
				move_andrey_to_siren()
			elif state.carried:
				hide_target("andrey")
			if state.bandaged:
				world.targets.andrey.prompt = "Помочь Андрею добраться до машины"
		for key in state.get("collected", []):
			hide_target(key)
		if chapter == 3 and state.attacked:
			wreck()
		hud.play()
		hud.layout(chapter == 2, chapter >= 4 and chapter <= 6)
		menu = ""
		set_hud()
		capture(true)
	preparing = false

func main_menu() -> void:
	replace_world(0, false)
	menu_camera = Camera3D.new()
	world.add_child(menu_camera)
	menu_camera.current = true
	menu_camera.fov = 70
	menu_camera.position = Vector3(3.9, 1.48, 5.85)
	menu_camera.look_at(Vector3(-0.4, 0.9, -5.0))
	show_main()

func show_main() -> void:
	menu = "main"
	capture(false)
	var options := [["Новая игра", "new"]]
	if not storage.record.checkpoint.is_empty():
		options.append(["Продолжить", "continue"])
	options.append_array([["Выбор главы", "chapters"], ["Коллекция концовок", "endings"], ["Настройки", "settings"], ["Авторы", "credits"], ["Выход", "quit"]])
	hud.menus("main", "НИКТО\nНЕ УЗНАЕТ", "Сюжетный хоррор  /  18+", options)

func begin(index: int, resume := false, preserve := false) -> void:
	var checkpoint: Dictionary = storage.record.checkpoint
	if resume and not checkpoint.is_empty():
		state = defaults_for(index)
		state.merge(checkpoint.state.duplicate(true), true)
	elif not preserve:
		state = defaults_for(index)
	play_time = float(state.time)
	replace_world(index, true, checkpoint if resume else {})
	if index <= 6 and not resume:
		save_checkpoint()
	if index > 6:
		start_epilogue(index - 7)

func capture(value: bool) -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE

func save_checkpoint() -> void:
	if not is_instance_valid(player) or chapter < 1 or chapter > 6:
		return
	state.health = player.health
	state.battery = player.battery
	state.time = play_time
	var at := player.position
	var yaw := player.yaw
	if chapter == 2:
		at = world.spawn
		yaw = 0.0
	storage.save_checkpoint(chapter, state, at, yaw)

func hide_target(key: String) -> void:
	if world.targets.has(key):
		world.targets[key].hidden = true
		world.targets[key].collision_layer = 0
		world.targets[key].hide()

func collect(key: String) -> void:
	if key not in state.collected:
		state.collected.append(key)
	hide_target(key)

func set_hud() -> void:
	if chapter <= 6:
		var information: Array = story.chapters[chapter - 1]
		hud.upper.text = "ГЛАВА %02d    /    %s" % [chapter, information[1].to_upper()]
		hud.heading.text = information[0]
		hud.objective.text = objective()
	else:
		var information: Array = story.endings[chapter - 7]
		hud.upper.text = "ЭПИЛОГ    /    " + information[2].to_upper()
		hud.heading.text = information[0]
		hud.objective.text = ""

func objective() -> String:
	match chapter:
		1:
			if not state.vera:
				return "Найди Веру в зоне отдыха справа от входа."
			if not state.keys:
				return "Забери ключи и документы со столика у Веры."
			return "Отправляйся на парковку. Твоя машина справа от выхода."
		2:
			if not player.engine:
				return "Запусти двигатель. Управляй рулём и газом."
			if road_marks.has("police"):
				return "Патруль требует остановиться. Нажми тормоз."
			return "Держись своей полосы. Следи за звонками Алисы."
		3:
			if state.attacked:
				return "Уходи по лесной тропе слева от дороги."
			if not state.window:
				return "Опусти стекло у водительской двери."
			return "Подойди к Павлу и предъяви документы."
		4:
			if not state.radio:
				return "Подбери рацию у разбитой патрульной машины."
			return "Найди ремонтную станцию. Следуй указателям. Не беги рядом с существом."
		5:
			return "Найди Андрея в левом углу ремонтной станции."
		6:
			if not state.power:
				return "Проверь генератор. Запасной предохранитель лежит на верстаке."
			if not state.gate:
				return "Открой ворота пультом справа от входа."
			if state.carried:
				return "Андрей в машине. Садись за руль."
			if state.bait:
				return "Сирена включена. Садись за руль, пока оно отвлеклось."
			return "Машина готова к выезду. Андрей ждёт твоего решения."
	return ""

func _process(delta: float) -> void:
	if preparing:
		return
	if is_instance_valid(menu_camera):
		menu_camera.position.x = 3.9 + sin(world.time * 0.15) * 0.45
		menu_camera.position.z = 5.85 - sin(world.time * 0.11) * 0.75
		menu_camera.look_at(Vector3(-0.4, 0.87, -5))
	if not is_instance_valid(player) or not player.enabled:
		return
	play_time += delta
	if not player.driving:
		focused = player.focus_target()
		if player.concealed:
			hud.point.text = "↑\nВыйти из укрытия"
		elif focused != null:
			hud.point.text = "·\n" + focused.prompt
		else:
			hud.point.text = "·"
	else:
		hud.point.text = ""
		driving_dialogue(delta)
		sound.motor(player.engine, player.speed / 13.5)
		hud.weather.set_shader_parameter("strength", 0.28 if player.wipers else 1.0)
	var light_info := "  ·  Фонарь %d%%" % int(player.battery) if player.lamp.visible else ""
	if player.driving:
		hud.status.text = "%02d км/ч   ·   %s" % [int(player.speed * 3.6), ["98.4 FM", "104.1 FM", "Радио выкл."][fm]]
	else:
		hud.status.text = ("Ранение" if player.health < 55.0 else "") + light_info
	if is_instance_valid(world.monster):
		var distance := player.position.distance_to(world.monster.position)
		var stress := clampf(1.0 - distance / 16.0, 0, 1) if world.monster.state == "погоня" else 0.0
		tension = move_toward(tension, maxf(stress, 1.0 - player.health / 100), delta * 0.65)
		hud.set_danger(tension)
		next_breath -= delta
		if next_breath < 0 and distance < 25.0:
			next_breath = 3.7
			sound.at("breath", world.monster.position, -8.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and is_instance_valid(player) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.aim_motion(event.relative)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				if current_dialogue != "":
					action("next_line")
				elif menu == "":
					action("pause")
				elif menu == "pause":
					action("resume")
				elif chapter > 0 and menu in ["phone", "radio"]:
					action("resume")
				else:
					show_main() if chapter == 0 else pause()
			KEY_ENTER, KEY_SPACE:
				if current_dialogue != "":
					action("next_line")
				elif is_instance_valid(player) and player.driving:
					action("engine")
			KEY_E:
				action("interact")
			KEY_F:
				action("light")
			KEY_C:
				action("crouch")
			KEY_TAB:
				action("phone")
			KEY_R:
				action("radio")
			KEY_G:
				action("item")
			KEY_H:
				action("horn")
			KEY_L:
				action("lights")
			KEY_V:
				action("wipers")
			KEY_1, KEY_2:
				if not dialogue_choice.is_empty():
					var index := 0 if event.physical_keycode == KEY_1 else 1
					if index < dialogue_choice.size():
						action(dialogue_choice[index][1])

func action(id: String) -> void:
	if id.begins_with("chapter/"):
		begin(int(id.get_slice("/", 1)))
		return
	if id.begins_with("ending/"):
		begin(7 + int(id.get_slice("/", 1)))
		return
	if id.begins_with("say/"):
		choose(id.get_slice("/", 1))
		return
	match id:
		"skip_cinematic":
			finish_cinematic(cinematic_key)
		"new":
			begin(1)
			hud.banner("Действие — у предмета или собеседника.")
		"continue", "retry":
			var checkpoint: Dictionary = storage.record.checkpoint
			if not checkpoint.is_empty():
				begin(int(checkpoint.chapter), true)
		"main":
			main_menu()
		"quit":
			storage.write()
			sound.stop_all()
			await get_tree().process_frame
			get_tree().quit()
		"chapters":
			show_chapters()
		"endings":
			show_endings()
		"credits":
			menu = "credits"
			hud.menus(menu, "Авторы", "«Никто не узнает»\nСценарий, код, модели и звук созданы для этого проекта. Движок Godot · шрифт DejaVu.", [["Назад", "main"]])
		"settings":
			settings_origin = "main" if chapter == 0 else "pause"
			settings_page = 0
			show_settings()
		"settings_next":
			settings_page = (settings_page + 1) % SETTING_PAGES.size()
			show_settings()
		"settings_reset":
			settings.merge(Save.DEFAULTS, true)
			apply_settings()
			show_settings()
		"settings_back":
			show_main() if settings_origin == "main" else pause()
		"setting":
			apply_settings()
		"pause":
			if is_instance_valid(player) and player.enabled:
				pause()
		"resume":
			resume_play()
		"next_line", "skip":
			if current_dialogue != "":
				advance(id == "skip")
		"phone":
			if is_instance_valid(player) and player.enabled:
				if player.driving and drive_line >= 0 and drive_line < 4:
					select_drive_line()
				else:
					phone("messages")
		"call_yes", "call_no":
			set_drive_reply(id == "call_yes")
		"radio":
			if is_instance_valid(player) and player.enabled:
				if player.driving:
					car_action("station")
				else:
					radio()
		_:
			if id.begins_with("phone/") and is_instance_valid(player):
				phone(id.get_slice("/", 1))
			elif is_instance_valid(player) and player.enabled:
				if player.driving:
					car_action(id)
				else:
					walk_action(id)

func show_chapters() -> void:
	menu = "chapters"
	var items: Array = []
	for i in mini(int(storage.record.unlocked), 6):
		items.append(["%02d  ·  %s" % [i + 1, story.chapters[i][0]], "chapter/%d" % (i + 1)])
	items.append(["Назад", "main"])
	hud.menus(menu, "Выбор главы", "Главы открываются по мере прохождения.", items)

func show_endings() -> void:
	menu = "endings"
	var items: Array = []
	for value in storage.record.endings:
		items.append([story.endings[int(value)][0], "ending/%d" % int(value)])
	items.append(["Назад", "main"])
	hud.menus(menu, "Коллекция концовок", "Открыто %d из 3" % storage.record.endings.size(), items)

func show_settings() -> void:
	menu = "settings"
	hud.settings(SETTING_PAGES[settings_page], settings_page)

func apply_settings() -> void:
	Engine.max_fps = int(settings.fps)
	hud.filter.set_shader_parameter("grain", float(settings.quality) * 0.027)
	sound.levels()
	if is_instance_valid(world):
		world.env.ambient_light_energy = 0.56 * float(settings.brightness)
		world.reduced_flash = not bool(settings.flash)
	storage.write()

func pause() -> void:
	if not is_instance_valid(player):
		return
	player.enabled = false
	player.movement = Vector2.ZERO
	player.sprint = false
	player.throttle = 0
	player.brake = 0
	menu = "pause"
	capture(false)
	hud.menus(menu, "Пауза", "%s  ·  %s" % [story.chapters[chapter - 1][0], objective()] if chapter <= 6 else "Эпилог", [["Продолжить", "resume"], ["К контрольной точке", "retry"], ["Настройки", "settings"], ["В главное меню", "main"]])

func resume_play() -> void:
	if not is_instance_valid(player):
		return
	menu = ""
	player.enabled = true
	hud.play()
	hud.layout(player.driving, chapter >= 4 and chapter <= 6)
	capture(true)

func dialogue(key: String, after := Callable(), choices := []) -> void:
	dialogue_lines = story.dialogues[key]
	dialogue_index = 0
	dialogue_done = after
	current_dialogue = key
	dialogue_choice = choices
	player.enabled = false
	capture(false)
	show_line()

func show_line() -> void:
	var line: Array = dialogue_lines[dialogue_index]
	hud.words(line[0], line[1], current_dialogue in storage.record.seen, true)

func advance(skip: bool) -> void:
	dialogue_index = dialogue_lines.size() if skip else dialogue_index + 1
	if dialogue_index < dialogue_lines.size():
		show_line()
		return
	if current_dialogue not in storage.record.seen:
		storage.record.seen.append(current_dialogue)
		storage.write()
	current_dialogue = ""
	if not dialogue_choice.is_empty():
		hud.choice("Максим", dialogue_choice)
		return
	hud.clear_words()
	player.enabled = true
	capture(true)
	var done := dialogue_done
	dialogue_done = Callable()
	if done.is_valid():
		done.call()

func choose(key: String) -> void:
	dialogue_choice = []
	if key in ["vera_tell", "vera_hide"]:
		state.trust += 1 if key == "vera_tell" else -1
		dialogue(key, finish_vera)
	elif key in ["admit", "deny"]:
		state.trust += 1 if key == "admit" else -1
		dialogue(key, patrol_attack)

func finish_vera() -> void:
	state.vera = true
	set_hud()
	save_checkpoint()

func phone(tab: String) -> void:
	player.enabled = false
	capture(false)
	menu = "phone"
	var bars := "LTE   ▂▄▆" if chapter == 1 else ("Слабый сигнал" if chapter <= 3 else "Нет сети")
	var details := ""
	match tab:
		"messages":
			details = "Алиса · «Ты ещё у Саши? Буду ждать звонка.»\nВера · «Оставь машину здесь.»"
		"calls":
			details = ("Алиса · вызов оборвался на трассе" if chapter > 2 or state.missed else "Алиса · входящий вызов ожидается") + "\nСаша · 00:57"
		"contacts":
			details = "Алиса · личный\nСаша · личный\nВера · личный"
		"photos":
			details = "Водоотвод · след на бетоне. Выгрузка ожидает сеть." if state.photos > 0 else "Новых фотографий нет."
		"outgoing":
			sound.local("phone", -12.0)
			details = "Алиса · вызов без ответа." if chapter == 1 else "Алиса · вызов не удался. Проверь сигнал."
		"draft":
			details = "Алиса, я был не у Саши.\nОтправка отложена."
	hud.menus(menu, "Телефон", bars + "  ·  %d%%\n" % int(maxf(15.0, 92.0 - play_time / 150.0)) + details,
		[["Переписки", "phone/messages"], ["Журнал вызовов", "phone/calls"], ["Контакты", "phone/contacts"], ["Фотографии", "phone/photos"], ["Черновик", "phone/draft"], ["Позвонить Алисе", "phone/outgoing"], ["Убрать телефон", "resume"]])

func radio() -> void:
	if not state.radio:
		hud.banner("Рация не найдена.")
		return
	sound.local("radio")
	player.enabled = false
	capture(false)
	menu = "radio"
	var info := "Диспетчер: «Семнадцатый, назовите координаты.»\nАндрей: «Слышу плохо. Ремонтная станция. Жёлтая лампа над дверью.»"
	if chapter == 6:
		info = "Диспетчер: «Если меня слышно, не оставайтесь внутри. Помощь в пути.»"
	hud.menus(menu, "Полицейская рация", info, [["Убрать рацию", "resume"]])

func walk_action(id: String) -> void:
	match id:
		"interact":
			if player.concealed:
				player.concealed = false
				player.crouched = false
			elif focused != null and is_instance_valid(focused):
				interact(focused.key)
		"light":
			if chapter >= 4:
				player.flashlight()
				sound.local("switch", -16)
		"crouch":
			player.crouched = not player.crouched
		"run_down":
			player.sprint = true
		"run_up":
			player.sprint = false
		"item":
			use_item()

func car_action(id: String) -> void:
	match id:
		"interact", "engine":
			player.engine = not player.engine
			sound.local("switch")
			set_hud()
		"gas_down":
			player.throttle = 1.0
		"gas_up":
			player.throttle = 0.0
		"brake_down":
			player.brake = 1.0
		"brake_up":
			player.brake = 0.0
		"lights":
			world.headlights = not world.headlights
			sound.local("switch", -15)
		"wipers":
			player.wipers = not player.wipers
			sound.local("switch", -13)
		"horn":
			sound.local("alarm", -10)
		"station":
			fm = (fm + 1) % 3
			sound.local("radio")
			if fm < 2:
				sound.music("road" if fm == 0 else "dawn")
			else:
				sound.theme.stop()
				sound.track = ""

func road_event(distance: float) -> void:
	if distance > 37 and not road_marks.has("call"):
		road_marks.call = true
		sound.local("phone")
		drive_line = 0
		drive_talk = 8.5
		hud.banner("Входящий звонок · Алиса. Нажми «Телефон».")
	if distance > 101 and not road_marks.has("wreck"):
		road_marks.wreck = true
		hud.banner("У обочины брошена машина. Дверь открыта.")
		sound.local("hit", -16)
	if distance > 154 and not road_marks.has("lost"):
		road_marks.lost = true
		if drive_line == 0:
			state.missed = true
		drive_line = -1
		drive_branch.clear()
		hud.clear_words()
		hud.banner("Связь оборвалась.")
		sound.local("radio")
	if distance > 224 and not road_marks.has("police"):
		road_marks.police = true
		hud.banner("Остановитесь. Полиция.")
		set_hud()
	if distance > 224 and player.speed < 0.7:
		call_deferred("transition_patrol")

func transition_patrol() -> void:
	if chapter == 2:
		begin(3, false, true)

func select_drive_line() -> void:
	if drive_line == 0:
		drive_line = 1
		drive_talk = 0.0
		sound.local("switch", -12)

func set_drive_reply(truth: bool) -> void:
	if not is_instance_valid(player) or chapter != 2 or drive_branch_done:
		return
	drive_branch_done = true
	drive_branch = story.dialogues["alice_truth" if truth else "alice_lie"].duplicate(true)
	state.trust += 1 if truth else -1
	drive_talk = 0.0
	resume_play()

func driving_dialogue(delta: float) -> void:
	if drive_line <= 0 or road_marks.has("lost"):
		return
	drive_talk -= delta
	if drive_talk > 0.0:
		return
	var lines: Array = story.dialogues.alice
	if drive_line <= lines.size():
		var pair: Array = lines[drive_line - 1]
		hud.words(pair[0], pair[1], false, false)
		drive_talk = 2.3 + pair[1].length() * 0.030
		drive_line += 1
	elif not drive_branch_done:
		drive_talk = 30.0
		hud.clear_words()
		player.enabled = false
		capture(false)
		hud.choice("Ответить Алисе", [["Я пил. Сейчас остановлюсь.", "call_yes"], ["Да нормально всё.", "call_no"]])
	elif not drive_branch.is_empty():
		var pair: Array = drive_branch.pop_front()
		hud.words(pair[0], pair[1], false, false)
		drive_talk = 4.0
	else:
		hud.clear_words()
		drive_line = -1

func interact(key: String) -> void:
	match key:
		"vera":
			if state.vera:
				hud.banner("Вера: «Я всё сказала, Макс.»")
			else:
				dialogue("vera", Callable(), [["Я скажу ей сам.", "say/vera_tell"], ["Мы сегодня не виделись.", "say/vera_hide"]])
		"friend", "bar", "mirror", "dance", "cabin_log":
			dialogue(key)
		"keys":
			state.keys = true
			collect(key)
			hud.banner("Ключи и документы в кармане.")
			set_hud()
			save_checkpoint()
		"leave":
			if not state.vera or not state.keys:
				hud.banner("Сначала поговори с Верой и забери ключи.")
			else:
				depart()
		"window":
			if not state.window:
				state.window = true
				hud.banner("Павел: «Выходите с документами, пожалуйста.»")
				sound.local("switch")
				set_hud()
		"officer":
			if state.window and not state.attacked:
				dialogue("officer", Callable(), [["Да. Я пил.", "say/admit"], ["Нет. Это запах из клуба.", "say/deny"]])
			elif not state.window:
				hud.banner("Патруль просит сначала опустить стекло.")
		"escape":
			if state.attacked:
				begin(4, false, true)
		"radio":
			state.radio = true
			collect(key)
			sound.local("radio")
			dialogue("radio", func(): set_hud(); save_checkpoint())
		"alarm":
			noise_at("alarm", world.targets.alarm.position, 58.0)
		"medkit", "station_med":
			state.med += 1
			collect(key)
			hud.banner("Перевязочный пакет взят.")
			save_checkpoint()
		"battery":
			state.cells += 1
			collect(key)
			hud.banner("Батареи взяты. Используй «Предмет», когда заряд упадёт.")
			save_checkpoint()
		"tunnel":
			state.photos = 1
			dialogue(key, save_checkpoint)
		"evidence":
			state.evidence = true
			dialogue(key, save_checkpoint)
		"cabin_door":
			if not state.cabin_open:
				set_cabin_door(true)
			else:
				hud.banner("Дверь открыта. Щеколда находится внутри.")
		"cabin_latch":
			set_cabin_door(not state.cabin_open)
		"grate":
			if state.grate_open:
				hud.banner("Проход открыт.")
			else:
				state.grate_open = true
				world.create_tween().tween_property(world.grate, "position:y", 2.25, 1.25)
				noise_at("hit", world.targets.grate.position, 27.0)
				save_checkpoint()
		"tower", "descend":
			climb_tower(key == "tower")
		"tower_log":
			dialogue("tower")
		"hide":
			player.concealed = true
			player.crouched = true
			hud.banner("Ты в укрытии. Нажми «Действие», чтобы выйти.")
		"andrey":
			if not state.radio:
				hud.banner("Андрей тянется к своей рации. Найди её у разбитой машины.")
			elif chapter < 5:
				begin(5, false, true)
				meeting()
			elif chapter == 5:
				meeting()
			elif not state.bandaged:
				if int(state.med) > 0:
					state.med -= 1
					state.bandaged = true
					state.trust += 1
					world.targets.andrey.prompt = "Помочь Андрею добраться до машины"
					dialogue("bandage", save_checkpoint)
				else:
					hud.banner("Нужен перевязочный пакет. Проверь верстак.")
			elif state.gate and not state.carried and not state.bait:
				dialogue("carry", carry_andrey)
			elif not state.gate:
				hud.banner("Андрей: «Сначала открой ворота. Я там не выдержу.»")
		"fuse":
			if chapter >= 5:
				state.fuse = true
				collect(key)
				hud.banner("Силовой предохранитель взят.")
				save_checkpoint()
		"generator":
			start_power()
		"switch":
			if chapter == 6 and state.power and not state.gate:
				state.gate = true
				world.open_gate(true)
				noise_at("hit", world.gate.position, 36)
				hud.banner("Ворота открыты. Внедорожник готов к выезду.")
				set_hud()
				save_checkpoint()
			elif not state.power:
				hud.banner("Пульт без питания.")
		"siren":
			use_siren()
		"restraints":
			bait_andrey()
		"jeep":
			if chapter != 6 or not state.gate:
				hud.banner("Сначала открой наружные ворота.")
			else:
				escape_station()
		"epilogue":
			start_epilogue(chapter - 7)

func use_item() -> void:
	if chapter < 4 or chapter > 6:
		return
	if player.health < 55.0 and int(state.med) > 0:
		state.med -= 1
		player.health = minf(player.health + 42, 100)
		hud.banner("Рана перевязана.")
		save_checkpoint()
	elif player.battery < 62.0 and int(state.cells) > 0:
		state.cells -= 1
		player.battery = 100.0
		hud.banner("Батареи заменены.")
		save_checkpoint()
	else:
		var forward := -player.camera.global_transform.basis.z
		var at := player.position + Vector3(forward.x, 0.0, forward.z).normalized() * 10.0
		var stone: MeshInstance3D = world.p.sphere(world, player.camera.global_position, Vector3(0.13, 0.12, 0.14), world.p.mat(Color("#858d7e")))
		var tween := world.create_tween()
		tween.tween_method(func(t: float): stone.position = tween_stone(stone.get_meta("start"), at, t), 0.0, 1.0, 0.68)
		stone.set_meta("start", stone.position)
		tween.finished.connect(func(): stone.queue_free(); noise_at("gravel", at, 29.0))
		hud.banner("Брошен камень.")

func tween_stone(start: Vector3, end: Vector3, weight: float) -> Vector3:
	return start.lerp(end + Vector3.UP * 0.12, weight) + Vector3.UP * sin(weight * PI) * 1.28

func footstep(pos: Vector3, reach: float) -> void:
	sound.at("gravel" if chapter in [4, 5, 6] else "step", pos, -18, randf_range(0.88, 1.12))
	if is_instance_valid(world.monster):
		world.monster.noise(pos, reach)

func noise_at(sample: String, at: Vector3, reach: float) -> void:
	sound.at(sample, at)
	if is_instance_valid(world.monster):
		world.monster.noise(at, reach, reach >= 27.0)

func creature_state(next: String) -> void:
	if next == "погоня":
		sound.music("chase")
		sound.at("roar", world.monster.position, -7)
	elif next == "патруль":
		sound.region(chapter)

func hurt(side: String) -> void:
	if not player.enabled:
		return
	player.health -= 38
	if bool(settings.vibration):
		Input.vibrate_handheld(110)
	sound.local("hit")
	if player.health <= 0:
		died("Нападение " + side)
	else:
		hud.banner("Ранение. Оторвись от существа.")

func died(reason: String) -> void:
	if not is_instance_valid(player) or not player.enabled:
		return
	player.enabled = false
	menu = "death"
	capture(false)
	hud.set_danger(0.9)
	var t := player.create_tween().set_parallel(true)
	t.tween_property(player.head, "rotation:z", 1.21, 0.55)
	t.tween_property(player.head, "position:y", 0.29, 0.59)
	hud.menus(menu, "Ты погиб", reason, [["К контрольной точке", "retry"], ["В главное меню", "main"]])

func meeting() -> void:
	var encounter := "andrey_wary" if int(state.trust) < 0 else "andrey"
	dialogue(encounter, func():
		state.andrey = true
		begin(6, false, true)
		hud.banner("Андрей: «Чини генератор. Разговоры потом.»")
	)

func start_power() -> void:
	if chapter != 6:
		hud.banner("Сначала найди Андрея.")
	elif state.power:
		hud.banner("Генератор работает.")
	elif not state.fuse:
		hud.banner("Предохранитель перегорел. Запасной на верстаке.")
	else:
		state.power = true
		world.set_power(true)
		noise_at("hit", world.targets.generator.position, 43)
		world.targets.generator.prompt = "Проверить генератор"
		hud.banner("Питание восстановлено.")
		set_hud()
		save_checkpoint()

func set_cabin_door(open: bool) -> void:
	state.cabin_open = open
	world.create_tween().tween_property(world.cabin_door, "rotation:y", -1.57 if open else 0.0, 0.63)
	noise_at("switch", world.targets.cabin_door.position, 13.0)
	save_checkpoint()

func climb_tower(up: bool) -> void:
	var start := player.position
	var dest := Vector3(24, 7.69, -53.81) if up else Vector3(24, 0.016, -51.78)
	player.enabled = false
	hud.input_open = false
	hud.clear_touch()
	hud.buttons.hide()
	sound.at("step", start + Vector3.UP)
	var tween := player.create_tween()
	tween.tween_property(player, "position", Vector3(start.x, dest.y, start.z), 1.55)
	tween.tween_property(player, "position", dest, 0.46)
	tween.finished.connect(func():
		player.yaw = 0.0 if up else PI
		player.pitch = 0
		resume_play()
		hud.banner("С вышки видна ремонтная станция." if up else "Внизу снова слышен лес.")
		save_checkpoint()
	)

func use_siren() -> void:
	if chapter != 6 or not state.gate:
		hud.banner("Аварийная сирена ждёт питания и открытых ворот.")
		return
	state.siren_on = true
	noise_at("alarm", world.targets.siren.position, 68)
	hud.banner("Сирена включена. Она уведёт существо от машины.")
	if state.bait:
		set_hud()
	save_checkpoint()

func bait_andrey() -> void:
	if chapter != 6 or not state.gate or state.carried:
		hud.banner("Площадка для обслуживания сирены.")
		return
	if state.bait:
		hud.banner("Андрей уже у сирены.")
		return
	state.bait = true
	move_andrey_to_siren()
	noise_at("alarm", world.targets.siren.position, 75.0)
	state.siren_on = true
	dialogue("bait", func(): set_hud(); save_checkpoint())

func carry_andrey() -> void:
	state.carried = true
	hide_target("andrey")
	var start := world.survivor.position
	var dest := world.car.position + Vector3(-1.0, 0.03, -0.1)
	run_cinematic("carry", 3.2, start + Vector3(0, 1.65, 2.3), dest + Vector3(-3.3, 1.62, 1.8), dest + Vector3(0, 0.73, 0), func():
		world.survivor.hide()
		set_hud()
		save_checkpoint()
	)
	animate_vector(world.survivor, "position", [[0.0, start], [0.8, start + Vector3(0, 0.18, 0)], [3.2, dest]])
	animate_vector(world.survivor, "rotation", [[0.0, world.survivor.rotation], [0.95, Vector3(-0.15, -1.57, -0.20)], [3.2, Vector3(-0.15, -1.57, -0.32)]])

func move_andrey_to_siren() -> void:
	world.survivor.position = world.targets.siren.position + Vector3(0.87, -0.85, 0.74)
	world.survivor.show()
	hide_target("andrey")

func escape_station() -> void:
	var ending := 0 if state.carried else (2 if state.bait else 1)
	if ending not in storage.record.endings:
		storage.record.endings.append(ending)
		storage.write()
	var vehicle: Node3D = world.car
	var start := vehicle.global_position
	run_cinematic("escape_%d" % ending, 4.0, start + Vector3(-3.7, 1.9, 6), start + Vector3(3.9, 2.6, 10.8), start + Vector3.UP * 0.9, func(): begin(7 + ending, false, true))
	animate_vector(vehicle, "position", [[0.35, start], [3.95, start + Vector3(0.0, 0, 13.5)]])
	sound.local("motor", -8)

func start_epilogue(ending: int) -> void:
	dialogue("ending_%d" % ending, func():
		player.enabled = false
		capture(false)
		menu = "result"
		hud.menus(menu, story.endings[ending][0], story.endings[ending][1] + "\nКонцовка добавлена в коллекцию.", [["В главное меню", "main"], ["Коллекция концовок", "endings"]])
	)

func depart() -> void:
	var start := world.car.position
	run_cinematic("departure", 3.1, start + Vector3(-4.2, 1.7, 3.8), start + Vector3(-3.1, 2.4, 5.5), start + Vector3.UP, func(): begin(2, false, true))
	animate_vector(world.car, "position", [[0.3, start], [3.05, start + Vector3(-1.9, 0, -6.0)]])
	sound.local("motor", -10)

func wreck() -> void:
	world.car.rotation_degrees = Vector3(1.0, 13.0, -8.5)
	world.headlights = false
	hide_target("window")
	hide_target("officer")
	var officer: Node3D = world.actors[0][0]
	officer.rotation.x = PI * 0.48
	officer.position.y = 0.16
	world.survivor.rotation.z = 0.86
	world.survivor.position.y = 0.29
	world.stain(Vector3(1.63, 0.054, -5.36), 1.0)
	world.cinematic = true

func patrol_attack() -> void:
	var creature := Creature.new()
	world.add_child(creature)
	creature.setup(world.p, Vector3(-13, 0.045, -8), [], [])
	creature.rotation.y = -1.32
	var guard: Node3D = world.actors[0][0]
	var guard_start := guard.position
	var survivor_start: Vector3 = world.survivor.position
	run_cinematic("patrol", 7.6, Vector3(1.3, 1.73, 1.7), Vector3(-2.2, 1.4, -2.0), Vector3(-0.85, 1.19, -5.9), func():
		state.attacked = true
		if is_instance_valid(creature):
			creature.queue_free()
		wreck()
		set_hud()
		save_checkpoint()
		hud.banner("В лес. Сейчас.")
	)
	animate_vector(creature, "position", [[0.0, creature.position], [1.35, Vector3(-6.7, 0.02, -7.5)], [3.4, Vector3(1.08, 0.02, -5.9)], [4.5, Vector3(2.07, 0.02, -3.2)], [5.4, Vector3(0.69, 0.02, -2.1)], [7.6, Vector3(5.2, 0.02, -8.1)]])
	animate_vector(guard, "rotation", [[0.0, guard.rotation], [2.4, Vector3(0, 1.34, 0)], [3.7, Vector3(1.5, 1.34, 0)]])
	animate_vector(guard, "position", [[2.3, guard_start], [3.7, guard_start + Vector3(0.4, 0.18, 0.36)]])
	animate_vector(world.survivor, "position", [[3.48, survivor_start], [4.7, survivor_start + Vector3(0.34, 0.30, 0.52)]])
	animate_vector(world.survivor, "rotation", [[3.5, world.survivor.rotation], [4.75, Vector3(-0.81, 2.12, 0.86)]])
	animate_vector(world.car, "rotation", [[4.8, world.car.rotation], [5.3, Vector3(0.05, 0.23, -0.24)], [5.9, Vector3(0.02, 0.23, -0.14)]])
	var pace := creature.create_tween()
	pace.tween_method(func(_x: float):
		if is_instance_valid(creature):
			creature.animate(get_process_delta_time(), 4.0)
	, 0.0, 1.0, 7.55)
	for beat in [[1.45, "roar"], [3.28, "hit"], [4.27, "roar"], [5.05, "hit"]]:
		var expected: int = world.get_instance_id()
		var sample: String = beat[1]
		get_tree().create_timer(beat[0]).timeout.connect(func():
			if world.get_instance_id() == expected and is_instance_valid(cut_camera):
				sound.local(sample, -6)
		)

func run_cinematic(key: String, length: float, from: Vector3, to: Vector3, aim: Vector3, finished: Callable) -> void:
	player.enabled = false
	world.cinematic = true
	cinematic_done = finished
	cinematic_key = key
	capture(false)
	cut_camera = Camera3D.new()
	cut_camera.name = "CutCamera"
	world.add_child(cut_camera)
	cut_camera.current = true
	cut_camera.position = from
	cut_camera.look_at(aim)
	var start_rotation := cut_camera.rotation
	cut_camera.position = to
	cut_camera.look_at(aim)
	var end_rotation := cut_camera.rotation
	cut_camera.position = from
	cut_camera.rotation = start_rotation
	animation = AnimationPlayer.new()
	animation.name = "Cinematic"
	world.add_child(animation)
	var library := AnimationLibrary.new()
	var clip := Animation.new()
	clip.length = length
	library.add_animation("scene", clip)
	animation.add_animation_library("", library)
	animate_vector(cut_camera, "position", [[0.0, from], [length, to]])
	animate_vector(cut_camera, "rotation", [[0.0, start_rotation], [length, end_rotation]])
	var watched: bool = key in storage.record.seen
	hud.clear_words()
	hud.input_open = false
	hud.buttons.hide()
	hud.point.text = ""
	hud.reset(hud.modal)
	hud.modal.show()
	hud.panel(hud.modal, Rect2(0, 0, 1280, 37), Color("#101411"))
	hud.panel(hud.modal, Rect2(0, 683, 1280, 37), Color("#101411"))
	if watched:
		hud.button(hud.modal, Rect2(1102, 634, 140, 38), "Пропустить", "skip_cinematic", false, true)
	animation.animation_finished.connect(func(_name: StringName): finish_cinematic(key))
	animation.play("scene")

func animate_vector(target: Node3D, property: String, keys: Array) -> void:
	var clip := animation.get_animation("scene")
	var track := clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, NodePath(str(world.get_path_to(target)) + ":" + property))
	clip.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
	for entry in keys:
		clip.track_insert_key(track, float(entry[0]), entry[1])

func finish_cinematic(key: String) -> void:
	if not is_instance_valid(cut_camera):
		return
	if key not in storage.record.seen:
		storage.record.seen.append(key)
		storage.write()
	animation.stop()
	cut_camera.queue_free()
	cut_camera = null
	player.camera.current = true
	world.cinematic = false
	resume_play()
	var done := cinematic_done
	cinematic_done = Callable()
	if done.is_valid():
		done.call()
