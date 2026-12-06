extends SceneTree

var game
var failures := 0
var real_visual := false
var screenshots := ""

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func target(key: String) -> void:
	var item: Node3D = game.world.targets[key]
	var player = game.player
	player.position = Vector3(item.position.x, 0.06, item.position.z + 1.65)
	player.yaw = 0.0
	player.pitch = atan2(item.position.y - 1.7, 1.65)
	player.velocity = Vector3.ZERO
	await frames(4)
	check(game.player.focus_target() == item, "focus " + key)

func lines() -> void:
	for i in 12:
		if game.current_dialogue.is_empty():
			return
		game.action("next_line")
		await process_frame

func shot(name: String) -> void:
	if not real_visual or screenshots.is_empty():
		return
	await frames(3)
	var picture := root.get_texture().get_image()
	check(picture.save_png(screenshots + name + ".png") == OK, "render " + name)

func touch(index: int, point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	game.hud._input(event)

func drag(index: int, point: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	event.relative = relative
	game.hud._input(event)

func run() -> void:
	real_visual = DisplayServer.get_name() != "headless"
	var folder := OS.get_environment("NIKTO_SCREENSHOTS")
	if not folder.is_empty():
		screenshots = folder.path_join("")
		if not screenshots.ends_with("/"):
			screenshots += "/"
		DirAccess.make_dir_recursive_absolute(screenshots)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	check(game.menu == "main" and game.world.chapter == 0, "title screen")
	await shot("title")
	game.action("new")
	await frames(3)
	check(game.chapter == 1, "chapter 1")
	await shot("party")
	touch(0, Vector2(158, 565), true)
	touch(1, Vector2(821, 408), true)
	var before: float = game.player.yaw
	drag(0, Vector2(160, 530), Vector2(2, -35))
	drag(1, Vector2(848, 398), Vector2(27, -10))
	check(game.player.movement.y < -0.5 and game.player.yaw < before, "simultaneous movement and look fingers")
	touch(0, Vector2(160, 530), false)
	touch(1, Vector2(848, 398), false)
	check(game.player.movement == Vector2.ZERO, "released movement finger")
	await target("vera")
	game.interact("vera")
	await lines()
	check(game.dialogue_choice.size() == 2, "Vera choice")
	game.action("say/vera_tell")
	await lines()
	check(game.state.vera, "Vera dialogue completion")
	await target("keys")
	game.interact("keys")
	check(game.state.keys and game.world.targets.keys.hidden, "collect keys")
	game.action("continue")
	check(game.state.keys and game.world.targets.keys.hidden, "checkpoint persists objects")
	game.interact("leave")
	await frames(3)
	check(game.cut_camera != null and game.animation.is_playing(), "departure cinematic")
	game.animation.advance(3.2)
	await frames(3)
	check(game.chapter == 2 and game.player.driving, "chapter 2")
	await shot("road")
	game.action("engine")
	var old_z: float = game.player.position.z
	game.action("gas_down")
	await frames(21)
	check(game.player.position.z < old_z and game.player.speed > 0.0, "car accelerates under gas")
	game.action("wipers")
	game.action("lights")
	check(game.player.wipers and not game.world.headlights, "wipers and headlights")
	game.player.position.z = -46
	await frames(3)
	game.action("phone")
	await frames(3)
	check(game.drive_line >= 2, "incoming call while driving")
	game.drive_line = 5
	game.drive_talk = 0
	await frames(3)
	game.action("call_yes")
	check(game.drive_branch_done and game.player.enabled, "Alice response")
	game.player.position.z = -226
	game.action("gas_up")
	game.action("brake_down")
	await frames(15)
	check(game.chapter == 3, "stop for patrol")
	await shot("patrol")
	await target("window")
	game.interact("window")
	await target("officer")
	game.interact("officer")
	await lines()
	game.action("say/admit")
	await lines()
	check(game.cut_camera != null and game.animation.is_playing(), "patrol attack cinematic")
	await frames(4)
	game.animation.advance(2.2)
	check(game.cut_camera.position.z < 1.7, "cinematic timeline moves camera")
	game.animation.advance(5.5)
	check(game.state.attacked and not game.world.headlights, "wreck and recovery")
	await target("escape")
	game.interact("escape")
	await frames(3)
	check(game.chapter == 4, "chapter 4")
	await shot("woods")
	await target("radio")
	game.interact("radio")
	await lines()
	check(game.state.radio, "radio acquired")
	game.world.monster.noise(game.world.monster.position + Vector3(3, 0, 0), 8)
	check(game.world.monster.state == "прислушивание", "beast investigates an audible source")
	game.player.health = 24
	game.hurt("спереди")
	check(game.menu == "death", "death following attack")
	game.action("retry")
	await frames(4)
	check(game.chapter == 4 and game.player.health == 100, "death restores last checkpoint")
	game.world.monster.active = false
	await target("andrey")
	game.interact("andrey")
	await lines()
	await frames(3)
	check(game.chapter == 6 and game.storage.record.unlocked >= 6, "chapter 5 survivor dialogue then chapter 6")
	game.world.monster.active = false
	await shot("station")
	await target("fuse")
	game.interact("fuse")
	await target("generator")
	game.interact("generator")
	await target("switch")
	game.interact("switch")
	check(game.state.gate and game.state.power, "generator and gate")
	var clean: Dictionary = game.storage.record.checkpoint.duplicate(true)
	for ending in 3:
		if ending > 0:
			game.storage.record.checkpoint = clean.duplicate(true)
			game.begin(6, true)
			game.world.monster.active = false
		if ending == 0:
			await target("station_med")
			game.interact("station_med")
			game.interact("andrey")
			await lines()
			game.interact("andrey")
			await lines()
			game.animation.advance(3.3)
			check(game.state.bandaged and game.state.carried, "Andrey treated and rescued")
		elif ending == 2:
			await target("restraints")
			game.interact("restraints")
			await lines()
			check(game.state.bait and not game.state.carried, "Andrey moved to siren")
		await target("jeep")
		game.interact("jeep")
		await frames(3)
		check(game.cut_camera != null, "escape cinematic %s" % ending)
		game.animation.advance(4.1)
		await frames(3)
		check(game.chapter == 7 + ending, "epilogue %s" % ending)
		await shot("epilogue_%s" % ending)
		await lines()
		check(game.menu == "result", "end card %s" % ending)
	check(game.storage.record.endings.size() == 3, "three endings persisted")
	game.action("main")
	game.action("settings")
	check(game.menu == "settings", "settings panel")
	game.action("settings_next")
	game.action("settings_next")
	await shot("settings")
	game.sound.stop_all()
	await create_timer(0.35).timeout
	await frames(3)
	print("Failures: ", failures)
	quit(0 if failures == 0 else 1)
