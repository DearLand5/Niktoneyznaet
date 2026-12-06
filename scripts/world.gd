extends Node3D

const Props = preload("res://scripts/props.gd")
const Interaction = preload("res://scripts/interactable.gd")
const Creature = preload("res://scripts/creature.gd")

var p := Props.new()
var rng := RandomNumberGenerator.new()
var chapter := 1
var spawn := Vector3.ZERO
var yaw := 0.0
var env: Environment
var targets: Dictionary = {}
var actors: Array = []
var car: Node3D
var survivor: Node3D
var gate: Node3D
var cabin_door: Node3D
var grate: Node3D
var monster: Node3D
var beacons: Array[OmniLight3D] = []
var headlamps: Array[SpotLight3D] = []
var room_lights: Array[OmniLight3D] = []
var time := 0.0
var reduced_flash := false
var blood_strength := 0.7
var cover: Array[Vector3] = []
var headlights := true
var cinematic := false

func setup(index: int, settings: Dictionary) -> void:
	chapter = index
	rng.seed = 431729
	reduced_flash = not bool(settings.flash)
	blood_strength = float(settings.blood)
	environment_for(index, float(settings.brightness))
	if index == 1:
		party()
	elif index == 2:
		road(false)
	elif index == 3 or index == 0:
		road(true)
	elif index <= 6:
		forest()
	else:
		epilogue(index)

func environment_for(index: int, brightness: float) -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#132229") if index <= 4 else Color("#293238")
	if index >= 7:
		env.background_color = Color("#4c4a43")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#acbac4") if index <= 4 else Color("#c0bfab")
	env.ambient_light_energy = 0.56 * brightness
	env.fog_enabled = true
	env.fog_light_color = env.background_color.lightened(0.13)
	env.fog_density = 0.025 if index in [0, 3, 4, 5, 6] else 0.013
	var node := WorldEnvironment.new()
	node.environment = env
	add_child(node)
	var sky_light := DirectionalLight3D.new()
	sky_light.rotation_degrees = Vector3(-31, -42, 0)
	sky_light.light_color = Color("#c5d3eb") if index <= 4 else Color("#f0c1a0")
	sky_light.light_energy = (0.28 if index <= 4 else 0.56) * brightness
	add_child(sky_light)

func mark(key: String, description: String, position: Vector3, radius := 0.43) -> StaticBody3D:
	var target := Interaction.new()
	target.position = position
	target.configure(key, description, radius)
	target.anchor = position
	add_child(target)
	targets[key] = target
	return target

func clue(key: String, description: String, position: Vector3, color := Color("#d7c6a0")) -> void:
	var target := mark(key, description, position)
	var paper := p.box(target, Vector3.ZERO, Vector3(0.30, 0.045, 0.22), p.mat(color))
	paper.rotation.y = rng.randf_range(-0.25, 0.25)
	for i in 3:
		p.box(paper, Vector3(0, 0.025, -0.053 + i * 0.045), Vector3(0.21 - i * 0.022, 0.004, 0.009), p.mat(Color("#505451")))

func actor(position: Vector3, direction: float, outfit: String, skin: String, hair: String, mood: String) -> Node3D:
	var person := p.person(self, position, direction, Color(outfit), Color(skin), Color(hair), mood == "guard")
	person.set_meta("base_y", position.y)
	actors.append([person, mood, rng.randf() * 8.0])
	return person

func floor_grid(center: Vector3, columns: int, rows: int, tile: float, tint: Color) -> void:
	var floor_material := p.mat(tint)
	p.box(self, center + Vector3(0, -0.16, 0), Vector3(columns * tile, 0.25, rows * tile), floor_material, true)
	for x in columns:
		for z in rows:
			var shade := tint.lightened(rng.randf_range(0.015, 0.07))
			var at := center + Vector3((x - (columns - 1) * 0.5) * tile, -0.034, (z - (rows - 1) * 0.5) * tile)
			p.box(self, at, Vector3(tile - 0.028, 0.05, tile - 0.028), p.mat(shade))

func shell(center: Vector3, width: float, depth: float, height: float, palette: Color, gap := 2.4) -> void:
	var wall := p.mottled(palette, 0.55, 0.93)
	var frame := p.mat(palette.darkened(0.37))
	var half := width * 0.5
	p.box(self, center + Vector3(0, height, 0), Vector3(width + 0.3, 0.2, depth + 0.3), frame, true)
	p.box(self, center + Vector3(0, height * 0.5, -depth * 0.5), Vector3(width, height, 0.23), wall, true)
	for side in [-1, 1]:
		var sign_x := float(side)
		p.box(self, center + Vector3(half * sign_x, height * 0.5, 0), Vector3(0.23, height, depth), wall, true)
		var section := half - gap * 0.5
		p.box(self, center + Vector3((gap * 0.5 + section * 0.5) * sign_x, height * 0.5, depth * 0.5), Vector3(section, height, 0.23), wall, true)
		p.box(self, center + Vector3(gap * 0.5 * sign_x, 1.15, depth * 0.5), Vector3(0.14, 2.3, 0.32), frame)
	p.box(self, center + Vector3(0, height - 0.29, depth * 0.5), Vector3(gap, 0.58, 0.26), frame)

func bench(at: Vector3, dir := 0.0, leather := Color("#493831")) -> void:
	var root := p.node(self, at, dir)
	p.box(root, Vector3(0, 0.28, 0), Vector3(2.4, 0.35, 0.85), p.mat(leather.darkened(0.24)), true)
	for n in 3:
		p.box(root, Vector3(-0.8 + n * 0.8, 0.50, -0.02), Vector3(0.77, 0.18, 0.79), p.mat(leather))
		p.box(root, Vector3(-0.8 + n * 0.8, 0.78, -0.34), Vector3(0.77, 0.42, 0.19), p.mat(leather.lightened(0.12)))

func table(at: Vector3, size := Vector2(1.7, 0.85)) -> void:
	var wood := p.mat(Color("#635046"))
	p.box(self, at + Vector3(0, 0.79, 0), Vector3(size.x, 0.12, size.y), wood, true)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			p.box(self, at + Vector3(x * (size.x * 0.5 - 0.12), 0.34, z * (size.y * 0.5 - 0.12)), Vector3(0.075, 0.73, 0.075), wood)

func party() -> void:
	spawn = Vector3(0, 0.05, 2.9)
	p.box(self, Vector3(0, -0.19, 3), Vector3(74, 0.26, 74), p.mat(Color("#232b2c"), 0.45), true)
	floor_grid(Vector3(0, 0, -2.0), 16, 12, 1.2, Color("#44353b"))
	shell(Vector3(0, 0, -2), 20, 15, 3.64, Color("#4c3b48"), 3.3)
	var red := Color("#d66856")
	var cyan := Color("#65abb9")
	p.placard(self, Vector3(0, 3.04, 5.67), "К О Н Т У Р", Color("#f3ba87"), 65, 0.016)
	p.placard(self, Vector3(-4.3, 2.9, -9.32), "Б А Р", red, 53)
	p.placard(self, Vector3(6.6, 2.55, -4.01), "ТУАЛЕТ", cyan, 40)
	p.placard(self, Vector3(8.15, 2.73, 1.1), "ТИХАЯ ЗОНА", Color("#deac83"), 33, 0.009, -PI / 2)
	for x in [-8.0, -4.8, 0.0, 4.8, 8.0]:
		var hue := red if absf(x) > 5.0 or x == 0.0 else cyan
		p.lamp(self, Vector3(x, 2.92, -4.0), hue, 2.1, 7.4)
		p.box(self, Vector3(x, 3.42, -4.0), Vector3(2.2, 0.05, 0.07), p.mat(hue, 0.5, 1.6))
	p.lamp(self, Vector3(0, 2.8, 5.8), Color("#e6b278"), 3.0, 9.0)
	var bar := p.mat(Color("#5e3934"), 0.56)
	p.box(self, Vector3(-5.77, 0.57, -6.4), Vector3(6.0, 1.14, 1.02), bar, true)
	p.box(self, Vector3(-5.77, 1.17, -6.4), Vector3(6.12, 0.14, 1.17), p.mat(Color("#a68269"), 0.31))
	for height in [1.32, 1.88]:
		p.box(self, Vector3(-5.8, height, -8.88), Vector3(5.8, 0.09, 0.34), bar)
		for n in 14:
			var at := Vector3(-8.48 + n * 0.4, height + 0.16, -8.82)
			var color := Color("#855a3b").lerp(Color("#354e57"), rng.randf())
			p.limb(self, at - Vector3.UP * 0.12, at + Vector3.UP * 0.11, 0.073, 0.062, p.mat(color, 0.25))
			p.limb(self, at + Vector3.UP * 0.10, at + Vector3.UP * 0.21, 0.032, 0.028, p.mat(color.lightened(0.17), 0.27))
	var black := p.mat(Color("#302b31"))
	for side in [-1, 1]:
		var stage := p.node(self, Vector3(float(side) * 2.92, 0, -7.89))
		p.box(stage, Vector3.ZERO, Vector3(0.78, 0.98, 0.49), black)
		for height in [-0.26, 0.20]:
			p.limb(stage, Vector3(0, height, 0.21), Vector3(0, height, 0.28), 0.166, 0.149, p.mat(Color("#51505c")))
	for i in 5:
		for j in 3:
			var disc := p.mat(Color("#6b5871") if (i + j) % 2 == 0 else Color("#67514c"), 0.39)
			p.box(self, Vector3(-3.2 + i * 1.29, -0.002, -2.13 + j * 1.29), Vector3(1.26, 0.021, 1.26), disc)
	for x in [-9.78, 9.78]:
		for z in [-6.6, -2.0, 2.1]:
			p.box(self, Vector3(x, 1.69, z), Vector3(0.18, 3.38, 0.23), p.mat(Color("#69505a")))
	for i in 7:
		var at := Vector3(8.15 + i * 0.21, 0.92, 1.81 + sin(i) * 0.16)
		p.limb(self, at - Vector3.UP * 0.064, at + Vector3.UP * 0.065, 0.055, 0.071, p.mat(Color("#c5a178"), 0.21))
	actor(Vector3(-5.55, 0, -7.58), PI, "#694453", "#aa7960", "#2d211b", "guard")
	mark("bar", "Заказать воду", Vector3(-5.55, 1.25, -5.95), 0.64)
	bench(Vector3(6.85, 0, 3.7), PI, Color("#654347"))
	bench(Vector3(8.88, 0, 1.5), PI / 2, Color("#654347"))
	table(Vector3(6.9, 0, 1.94))
	var vera := actor(Vector3(5.6, 0, 2.52), -2.3, "#7b4b55", "#bf8d76", "#45302b", "phone")
	mark("vera", "Поговорить с Верой", vera.position + Vector3.UP * 1.24, 0.56)
	clue("keys", "Забрать ключи и документы", Vector3(6.9, 0.91, 1.94), Color("#b6a282"))
	var friend := actor(Vector3(-6.5, 0, 1.7), 2.8, "#4c645e", "#8d6048", "#3d352c", "idle")
	mark("friend", "Поговорить с Сашей", friend.position + Vector3.UP * 1.24, 0.66)
	for i in 7:
		var at := Vector3(-3.3 + i % 4 * 1.69, 0, -0.6 - i / 4 * 1.52)
		actor(at, rng.randf_range(-PI, PI), ["#455267", "#805153", "#52685e", "#987753"][i % 4], ["#8d604e", "#be987e", "#d0a68d"][i % 3], "#2d2521", "dance")
	mark("dance", "Остаться на танцполе", Vector3(-0.72, 0.55, -0.03), 0.69)
	p.box(self, Vector3(6.83, 1.45, -4.3), Vector3(5.95, 2.9, 0.16), p.mat(Color("#475658")), true)
	var doorway := p.node(self, Vector3(9.15, 0, -4.2))
	p.box(doorway, Vector3(0, 1.45, -1.5), Vector3(0.18, 2.9, 3.0), p.mat(Color("#475658")), true)
	p.lamp(self, Vector3(6.15, 2.49, -6.35), cyan, 2.7, 6.5)
	p.box(self, Vector3(6.78, 1.66, -8.94), Vector3(2.0, 1.23, 0.08), p.mat(Color("#7a9c9b"), 0.12))
	p.box(self, Vector3(6.75, 0.91, -8.65), Vector3(2.2, 0.13, 0.67), p.mat(Color("#a4b8af"), 0.3), true)
	mark("mirror", "Посмотреть в зеркало", Vector3(6.75, 1.54, -8.72), 0.75)
	car = p.car(self, Vector3(4.6, 0, 10.1), 0.33, Color("#394f57"))
	p.car(self, Vector3(-5.5, 0, 11), -0.16, Color("#514242"))
	p.car(self, Vector3(-9.8, 0, 12.3), -0.09, Color("#646452"))
	mark("leave", "Открыть машину", Vector3(3.51, 1.1, 10.2), 0.72)
	p.lamp(self, Vector3(4.2, 4, 10.0), Color("#d0b886"), 3.0, 13)

func road_center(z: float) -> float:
	var traveled := maxf(-z - 11.0, 0.0)
	return sin(traveled * 0.032) * 6.4 + sin(traveled * 0.014) * 4.0

func road(patrol: bool) -> void:
	var range_z := 276.0 if not patrol else 116.0
	var concrete := p.mottled(Color("#303838"), 0.8, 0.41)
	p.box(self, Vector3(0, -0.18, -range_z * 0.5 + 9), Vector3(134, 0.33, range_z + 65), p.mat(Color("#27322e")), true)
	for i in int(range_z / 3.0):
		var z := 12.0 - i * 3.0
		var x := road_center(z) if not patrol else 0.0
		var next_x := road_center(z - 3.0) if not patrol else 0.0
		var piece := p.node(self, Vector3((x + next_x) * 0.5, 0, z - 1.5), atan2(x - next_x, 3.0))
		p.box(piece, Vector3(0, -0.014, 0), Vector3(9.8, 0.082, 3.1), concrete)
		p.box(piece, Vector3(0, 0.037, 0), Vector3(0.09, 0.013, 1.48), p.mat(Color("#a3a289")))
		for side in [-1, 1]:
			var edge := float(side) * 4.62
			p.box(piece, Vector3(edge, 0.035, 0), Vector3(0.06, 0.013, 3.08), p.mat(Color("#7f8882")))
			if i % 3 == 0:
				p.box(piece, Vector3(edge * 1.23, 0.35, 0), Vector3(0.12, 0.7, 0.12), p.mat(Color("#9eaba0")))
			if i in range(18, 28) or i in range(48, 57):
				p.box(piece, Vector3(edge * 1.26, 0.56, 0), Vector3(0.13, 0.2, 3.07), p.mat(Color("#626f6e"), 0.35))
			if i % 13 == 4:
				p.limb(piece, Vector3(edge * 1.33, 0, 0), Vector3(edge * 1.33, 5.4, 0), 0.085, 0.06, p.mat(Color("#515c57")))
				p.box(piece, Vector3(edge * 1.26, 5.4, 0), Vector3(0.63, 0.13, 0.26), p.mat(Color("#dabe85"), 0.35, 1.0))
				p.lamp(piece, Vector3(edge * 1.25, 5.14, 0), Color("#edbc76"), 2.4, 13.0)
	var woods: Array[Vector3] = []
	for n in (670 if not patrol else 250):
		var z := rng.randf_range(-range_z, 26.0)
		var x := road_center(z) if not patrol else 0.0
		x += rng.randf_range(7.7, 53.0) * (-1.0 if n % 2 == 0 else 1.0)
		woods.append(Vector3(x, 0, z))
	trees(woods, false)
	if not patrol:
		spawn = Vector3(2.25, 0.045, 4.0)
		car = p.car(self, spawn, 0, Color("#354c56"))
		p.car(self, Vector3(road_center(-105) + 5.0, 0, -105), 0.63, Color("#61705d"))
		stain(Vector3(road_center(-137) + 2.2, 0.046, -137), 4.3)
		road_sign(Vector3(road_center(-36) + 6.2, 0, -36), "ЛЕСНОЙ УЧАСТОК\n14 КМ", -0.19)
		road_sign(Vector3(road_center(-207) + 5.8, 0, -207), "РЕМОНТНАЯ СТАНЦИЯ\n→", 0.12)
		var patrol_car := p.car(self, Vector3(road_center(-238) + 4.4, 0, -238), -0.13, Color("#898f92"), true)
		beacon(patrol_car)
	else:
		spawn = Vector3(2.1, 0.045, 4.8)
		car = p.car(self, Vector3(2.2, 0, 0), 0.02, Color("#354c56"))
		var patrol_car := p.car(self, Vector3(4.0, 0, -10.8), PI - 0.19, Color("#899a9c"), true)
		beacon(patrol_car)
		var guard := actor(Vector3(1.65, 0, -5.3), PI, "#394d51", "#ad846c", "#45372f", "guard")
		survivor = actor(Vector3(4.15, 0, -7.1), 2.86, "#3b5358", "#a57662", "#322a26", "guard")
		mark("window", "Опустить стекло", Vector3(1.19, 1.32, -0.22), 0.70)
		mark("officer", "Предъявить документы", guard.position + Vector3.UP * 1.22, 0.62)
		mark("escape", "Уйти в лес", Vector3(-6.4, 1.0, -9.6), 1.33)
		p.placard(self, Vector3(-6.5, 2.3, -9.6), "ЛЕСНАЯ ТРОПА", Color("#e0cba5"), 27, 0.012, 0.65)
		if chapter == 0:
			car.rotation.y = 0.28
			guard.hide()
			survivor.hide()
			stain(Vector3(0.7, 0.056, -3.2), 1.4)
	for side in [-1, 1]:
		var light := p.beams(car, Vector3(float(side) * 0.63, 0.74, -2.26), Color("#ffe4b2"), 37.0, 29, 4.4)
		light.rotation.x = -0.11
		headlamps.append(light)

func road_sign(at: Vector3, message: String, tilt := 0.0) -> void:
	var root := p.node(self, at)
	root.rotation.z = tilt
	p.limb(root, Vector3.ZERO, Vector3(0, 2.6, 0), 0.06, 0.06, p.mat(Color("#707875")))
	p.box(root, Vector3(0, 2.28, 0), Vector3(2.6, 0.94, 0.11), p.mat(Color("#304747")))
	p.placard(root, Vector3(0, 2.28, 0.065), message, Color("#e0e0cb"), 35, 0.0105)

func beacon(parent: Node3D) -> void:
	beacons.append(p.lamp(parent, Vector3(-0.36, 1.9, 0), Color("#c93947"), 3.2, 14))
	beacons.append(p.lamp(parent, Vector3(0.36, 1.9, 0), Color("#447bff"), 3.2, 14))

func stain(at: Vector3, width: float) -> void:
	if blood_strength <= 0.01:
		return
	for i in 9:
		var patch := p.sphere(self, at + Vector3(rng.randf_range(-0.54, 0.54), 0.005 * i, rng.randf_range(-0.6, 0.6)), Vector3(width * rng.randf_range(0.13, 0.48), 0.009, width * rng.randf_range(0.12, 0.38)), p.mat(Color("#3a1c20").lightened(blood_strength * 0.055), 0.43))
		patch.rotation.y = rng.randf() * TAU

func trees(points: Array[Vector3], collision: bool) -> void:
	for layer in 4:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		var conifer := CylinderMesh.new()
		conifer.radial_segments = 7 if layer == 0 else 6
		conifer.top_radius = 0.53 if layer == 0 else 0.055
		conifer.bottom_radius = 1.0
		conifer.height = 1.0
		var material := p.mat(Color("#7a6d60") if layer == 0 else Color("#5d7569")).duplicate() as StandardMaterial3D
		material.vertex_color_use_as_albedo = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if layer == 0:
			conifer.material = material
			batch.mesh = conifer
		else:
			var irregular := p.crown(layer)
			irregular.surface_set_material(0, material)
			batch.mesh = irregular
		batch.instance_count = points.size()
		for i in points.size():
			var at := points[i]
			var seed_value := float(posmod(i * 8191, 3197)) / 3197.0
			var h := 4.0 + seed_value * 6.3
			var w := 0.75 + seed_value * 0.66
			var scale_vec := Vector3(0.14 + seed_value * 0.1, h, 0.14 + seed_value * 0.10) if layer == 0 else Vector3(w * (1.35 - layer * 0.22), h * 0.44, w * (1.19 - layer * 0.17))
			var height := h * 0.48 if layer == 0 else h * (0.34 + 0.18 * layer)
			var basis := Basis(Vector3.UP, seed_value * TAU).scaled(scale_vec)
			batch.set_instance_transform(i, Transform3D(basis, at + Vector3.UP * height))
			var color := Color("#4b443d").lerp(Color("#7b6c5e"), seed_value) if layer == 0 else Color("#263b34").lerp(Color("#4b6657"), seed_value)
			batch.set_instance_color(i, color)
			if layer == 0 and collision and absf(at.x) < 70.0:
				var body := StaticBody3D.new()
				var hit := CollisionShape3D.new()
				var trunk := CylinderShape3D.new()
				trunk.height = 3.5
				trunk.radius = scale_vec.x * 0.87
				hit.shape = trunk
				body.position = at + Vector3.UP * 1.75
				body.add_child(hit)
				add_child(body)
		var stand := MultiMeshInstance3D.new()
		stand.multimesh = batch
		stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stand)

func forest() -> void:
	spawn = Vector3(0, 0.05, 9) if chapter == 4 else Vector3(8.0, 0.05, -100.0)
	p.box(self, Vector3(0, -0.26, -48), Vector3(200, 0.49, 174), p.mottled(Color("#4b5346"), 0.6, 0.77), true)
	for side in [-1.0, 1.0]:
		p.box(self, Vector3(side * 82, 2, -48), Vector3(0.5, 4, 170), p.mat(Color("#34433a")), true).hide()
	for z in [-133.0, 27.0]:
		p.box(self, Vector3(0, 2, z), Vector3(164, 4, 0.5), p.mat(Color("#34433a")), true).hide()
	var path_material := p.mottled(Color("#6c604c"), 0.65, 0.87)
	var trails := [
		[Vector3(0, 0, 10), Vector3(-11, 0, -15), Vector3(-23, 0, -31), Vector3(-22, 0, -55), Vector3(-4, 0, -70), Vector3(8, 0, -85), Vector3(8, 0, -101)],
		[Vector3(-11, 0, -15), Vector3(19, 0, -30), Vector3(23, 0, -53), Vector3(35, 0, -72), Vector3(35, 0, -94), Vector3(8, 0, -101)],
		[Vector3(-23, 0, -31), Vector3(0, 0, -37), Vector3(19, 0, -30)],
		[Vector3(-4, 0, -70), Vector3(23, 0, -53)]
	]
	var voids: Array[Vector3] = [Vector3(-23, 0, -35), Vector3(25, 0, -55), Vector3(35, 0, -74), Vector3(8, 0, -108), Vector3(0, 0, 7)]
	for trail in trails:
		for i in range(trail.size() - 1):
			var a: Vector3 = trail[i]
			var b: Vector3 = trail[i + 1]
			var root := p.node(self, (a + b) * 0.5, atan2((a - b).x, (a - b).z))
			p.box(root, Vector3(0, -0.009, 0), Vector3(3.0, 0.016, a.distance_to(b) + 2.5), path_material)
			for k in range(1, int(a.distance_to(b)), 6):
				voids.append(a.move_toward(b, k))
	var points: Array[Vector3] = []
	for i in 940:
		var at := Vector3(rng.randf_range(-78, 78), 0, rng.randf_range(-130, 23))
		var available := true
		for center in voids:
			if center.distance_squared_to(at) < (256.0 if center.z < -98 else 26.0):
				available = false
				break
		if available:
			points.append(at)
	trees(points, true)
	for i in 122:
		var at := Vector3(rng.randf_range(-62, 63), 0.1, rng.randf_range(-96, 17))
		var color := Color("#3d5544").lerp(Color("#647060"), rng.randf())
		if i % 3 == 0:
			cover.append(at)
			for n in 4:
				p.sphere(self, at + Vector3(rng.randf_range(-0.65, 0.65), rng.randf_range(0.03, 0.52), rng.randf_range(-0.6, 0.6)), Vector3(1.08, 0.65, 0.88), p.mat(color))
		else:
			var rock := p.sphere(self, at, Vector3(rng.randf_range(0.6, 2.4), rng.randf_range(0.31, 0.64), rng.randf_range(0.5, 1.6)), p.mat(Color("#56635c")))
			rock.rotation.y = rng.randf_range(0, TAU)
	p.box(self, Vector3(0, 0.01, 13), Vector3(64, 0.045, 8), p.mat(Color("#303a3b"), 0.40))
	var wreck := p.car(self, Vector3(-4, 0, 10), 1.6, Color("#526161"), true)
	beacon(wreck)
	mark("alarm", "Включить сигнализацию", Vector3(-4.95, 1.1, 10.8), 0.65)
	clue("radio", "Поднять полицейскую рацию", Vector3(-0.9, 0.95, 7.5), Color("#3a5356"))
	p.box(self, Vector3(-0.9, 0.43, 7.5), Vector3(0.71, 0.88, 0.57), p.mat(Color("#636b58")), true)
	stain(Vector3(-1.3, 0.03, 5.1), 1.2)
	road_sign(Vector3(-2.9, 0, -4.8), "ДОМ ЛЕСНИКА  ↖\nВЫШКА  ↗")
	road_sign(Vector3(-10.2, 0, -15.6), "←  ДОМ ЛЕСНИКА\n   ТОННЕЛЬ  →")
	road_sign(Vector3(20.3, 0, -34.3), "ВЫШКА   ↑\nСТАНЦИЯ   ↖")
	road_sign(Vector3(5.4, 0, -76.7), "↑  РЕМОНТНАЯ СТАНЦИЯ")
	cabin()
	tunnel()
	tower()
	station()
	monster = Creature.new()
	add_child(monster)
	monster.setup(p, Vector3(-31, 0.04, -74) if chapter == 4 else Vector3(29, 0.04, -82), [Vector3(-34, 0.04, -74), Vector3(-25, 0.04, -19), Vector3(17, 0.04, -30), Vector3(40, 0.04, -84), Vector3(19, 0.04, -98)], cover)
	monster.active = true

func cabin() -> void:
	var center := Vector3(-24, 0.0, -36)
	shell(center, 8.8, 6.4, 2.85, Color("#695d4e"))
	for i in 15:
		p.box(self, center + Vector3(-4.33 + i * 0.61, 1.39, 3.36), Vector3(0.046, 2.63, 0.067), p.mat(Color("#746350")))
	for i in 9:
		p.box(self, center + Vector3(0, 2.9 + (4 - absi(i - 4)) * 0.14, i * 0.84 - 3.36), Vector3(9.48, 0.26, 0.93), p.mat(Color("#464e44")))
	p.placard(self, center + Vector3(0, 2.50, 3.41), "ЛЕСНОЙ УЧАСТОК № 4", Color("#ead2a5"), 31, 0.009)
	cabin_door = p.node(self, center + Vector3(-1.17, 0.02, 3.2))
	p.box(cabin_door, Vector3(1.09, 1.06, 0), Vector3(2.18, 2.11, 0.14), p.mottled(Color("#66523d"), 0.65, 0.85), true)
	p.sphere(cabin_door, Vector3(1.94, 1.12, 0.13), Vector3(0.12, 0.12, 0.12), p.mat(Color("#a69d79"), 0.29))
	mark("cabin_door", "Толкнуть дверь", center + Vector3(0.69, 1.15, 3.33), 0.57)
	mark("cabin_latch", "Закрыть дверь на щеколду", center + Vector3(-0.88, 1.10, 3.04), 0.54)
	p.lamp(self, center + Vector3(0.7, 2.45, 0.6), Color("#e0aa68"), 1.85, 9.5)
	table(center + Vector3(2.14, 0, -1.85))
	clue("cabin_log", "Прочитать журнал обходов", center + Vector3(2.11, 0.90, -1.86))
	clue("medkit", "Взять аптечку", center + Vector3(1.56, 0.91, -1.59), Color("#ae5747"))
	bench(center + Vector3(-2.43, 0, -1.95), 0.0)
	mark("hide", "Укрыться под лежанкой", center + Vector3(-2.42, 0.52, -1.49), 0.67)

func tunnel() -> void:
	var at := Vector3(-22, 0, -57)
	var masonry := p.mat(Color("#5c6870"))
	for z in 7:
		for n in range(9):
			var angle := n / 8.0 * PI
			var brick := p.box(self, at + Vector3(cos(angle) * 1.86, sin(angle) * 1.86, 2.8 - z * 1.02), Vector3(0.72, 0.35, 1.1), masonry)
			brick.rotation.z = angle + PI / 2
	p.box(self, at + Vector3(0, 0, -0.27), Vector3(3.5, 0.055, 7.53), p.mat(Color("#394950"), 0.21))
	p.lamp(self, at + Vector3(0, 1.50, -1.5), Color("#6a99a4"), 2.3, 7)
	p.placard(self, at + Vector3(0, 2.25, 3.1), "ВОДООТВОД", Color("#c3d7d1"), 34)
	grate = p.node(self, at + Vector3(0, 0.01, -3.50))
	p.box(grate, Vector3(0, 0.84, 0), Vector3(2.66, 1.67, 0.12), masonry, true).hide()
	for n in 9:
		p.box(grate, Vector3(-1.2 + n * 0.3, 0.83, 0), Vector3(0.075, 1.66, 0.092), masonry)
	p.box(grate, Vector3(0, 1.52, 0), Vector3(2.59, 0.11, 0.12), masonry)
	p.box(grate, Vector3(0, 0.59, 0), Vector3(2.59, 0.10, 0.12), masonry)
	mark("grate", "Сдвинуть решётку водоотвода", at + Vector3(-0.38, 0.87, -3.32), 0.58)
	clue("tunnel", "Сфотографировать след на бетоне", at + Vector3(0.75, 0.32, -2.05), Color("#715449"))
	clue("battery", "Взять батареи", at + Vector3(-0.61, 0.31, 0.68), Color("#ad8d55"))
	p.box(self, at + Vector3(-0.62, 0.14, 0.68), Vector3(0.54, 0.30, 0.62), masonry)
	road_sign(Vector3(-21.0, 0, -64.1), "СТАНЦИЯ  ↘")
	var river := p.mat(Color("#293c42"), 0.26)
	for n in 12:
		p.sphere(self, Vector3(-10.8 + n * 2.4, 0.019, -54.0 + sin(n) * 1.4), Vector3(4.2, 0.015, 2.3), river)

func tower() -> void:
	var at := Vector3(24, 0, -55)
	var steel := p.mat(Color("#746e5f"), 0.36)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var foot := at + Vector3(x * 2.55, 0, z * 2.55)
			var top := at + Vector3(x * 1.42, 7.5, z * 1.42)
			p.limb(self, foot, top, 0.11, 0.085, steel)
			p.limb(self, foot + Vector3.UP * 0.2, top + Vector3(0, -2.15, -z * 2.36), 0.067, 0.059, steel)
	p.box(self, at + Vector3(0, 7.52, 0), Vector3(3.56, 0.23, 3.56), steel, true)
	p.box(self, at + Vector3(0, 9.51, 0), Vector3(4.12, 0.24, 4.01), steel)
	for i in 17:
		p.limb(self, at + Vector3(-0.42, 0.41 + 0.41 * i, 1.75), at + Vector3(0.42, 0.41 + 0.41 * i, 1.75), 0.034, 0.034, steel)
	p.lamp(self, at + Vector3(0.4, 2.99, 2.4), Color("#e7a86f"), 2.2, 10.0)
	for side in [-1, 1]:
		var edge := float(side) * 1.73
		p.box(self, at + Vector3(edge, 8.12, 0), Vector3(0.11, 1.0, 3.58), steel, true)
		p.box(self, at + Vector3(0, 8.12, edge), Vector3(3.58, 1.0, 0.11), steel, true)
	p.placard(self, at + Vector3(0, 2.52, 2.62), "ПОСТ НАБЛЮДЕНИЯ", Color("#eacba4"), 38, 0.010)
	mark("tower", "Подняться на вышку", at + Vector3(0.0, 1.05, 2.14), 0.77)
	mark("descend", "Спуститься с вышки", at + Vector3(0.0, 8.74, 1.48), 0.68)
	clue("tower_log", "Прочитать табличку", at + Vector3(-0.9, 8.83, -1.38))
	p.box(self, at + Vector3(-0.9, 8.21, -1.50), Vector3(0.84, 1.16, 0.44), steel, true)
	var service := Vector3(35, 0, -75)
	p.box(self, service + Vector3(0, 0.01, 0), Vector3(5.6, 0.052, 20.0), p.mat(Color("#606051"), 0.64))
	p.car(self, service + Vector3(1.15, 0, 0.6), -0.15, Color("#606044"), false, true)
	clue("evidence", "Осмотреть разбитый самописец", service + Vector3(-0.69, 0.80, -1.73), Color("#aa8c5d"))
	p.box(self, service + Vector3(-0.69, 0.36, -1.73), Vector3(0.69, 0.74, 0.66), steel)

func station() -> void:
	var at := Vector3(8, 0, -111)
	p.box(self, at + Vector3(0, 0.006, 2.0), Vector3(23, 0.062, 25), p.mat(Color("#53594f"), 0.59))
	shell(at, 16, 10, 4.4, Color("#626966"), 4.7)
	for i in 12:
		var x := -7.5 + i * 1.38
		p.box(self, at + Vector3(x, 2.15, 5.14), Vector3(0.09, 4.12, 0.12), p.mat(Color("#798079")))
	p.placard(self, at + Vector3(0, 3.86, 5.21), "ЛЕСНАЯ РЕМОНТНАЯ СТАНЦИЯ", Color("#e3bc83"), 49)
	p.lamp(self, at + Vector3(-4.2, 3.8, 5.5), Color("#e2af77"), 4.4, 13.0)
	p.lamp(self, at + Vector3(5.2, 3.4, 1.0), Color("#d1bc8a"), 1.8, 11.0)
	room_lights.append(p.lamp(self, at + Vector3(-3.0, 3.65, -1), Color("#d9ebb8"), 0.0, 10.5))
	room_lights.append(p.lamp(self, at + Vector3(3.1, 3.7, -1), Color("#c6d9c5"), 0.0, 11.8))
	var survivor_pos := at + Vector3(-3.7, 0.10, 3.3)
	survivor = actor(survivor_pos, 2.75, "#405256", "#a57662", "#332b25", "guard")
	actors.pop_back()
	survivor.rotation.x = -0.82
	survivor.position.y = 0.13
	survivor.get_node("LeftLeg").rotation.x = -1.12
	survivor.get_node("RightLeg").rotation.x = -0.8
	stain(survivor_pos + Vector3(0, -0.052, 0.4), 0.88)
	mark("andrey", "Поговорить с Андреем", survivor_pos + Vector3.UP * 0.91, 0.76)
	car = p.car(self, at + Vector3(3.82, 0.06, -0.73), PI, Color("#53624a"), false, true)
	mark("jeep", "Сесть во внедорожник", at + Vector3(2.81, 1.09, -0.66), 0.69)
	var steel := p.mat(Color("#3f5454"), 0.34)
	p.box(self, at + Vector3(-6.57, 0.52, -2.65), Vector3(1.88, 1.04, 1.29), steel, true)
	p.placard(self, at + Vector3(-6.57, 1.34, -1.97), "ГЕНЕРАТОР", Color("#ead6ac"), 27)
	mark("generator", "Осмотреть генератор", at + Vector3(-6.6, 0.98, -1.90), 0.60)
	table(at + Vector3(-4.62, 0.03, -3.7), Vector2(2.35, 1.06))
	clue("fuse", "Взять силовой предохранитель", at + Vector3(-4.66, 0.92, -3.62), Color("#ccab64"))
	clue("station_med", "Взять перевязочный пакет", at + Vector3(-5.09, 0.92, -3.39), Color("#a35442"))
	p.box(self, at + Vector3(6.95, 1.1, 5.61), Vector3(0.36, 1.85, 0.52), steel, true)
	p.placard(self, at + Vector3(6.69, 2.32, 5.96), "ПУЛЬТ ВОРОТ", Color("#ecd7a8"), 25, 0.009)
	mark("switch", "Открыть наружные ворота", at + Vector3(6.89, 1.28, 5.96), 0.62)
	gate = p.node(self, at + Vector3(2.2, 0, 10.35))
	p.box(gate, Vector3(0, 1.5, 0), Vector3(8.1, 2.87, 0.18), steel, true)
	for n in 14:
		p.box(gate, Vector3(-3.9 + n * 0.6, 1.52, 0.1), Vector3(0.1, 2.76, 0.1), p.mat(Color("#758377")))
	p.placard(gate, Vector3(0, 1.63, 0.19), "ПРОЕЗД", Color("#c2b79a"), 40, 0.013)
	p.lamp(self, at + Vector3(2.3, 3.9, 10.6), Color("#dbc581"), 2.5, 11.5)
	p.box(self, at + Vector3(-7.3, 0.61, 7.3), Vector3(0.88, 1.22, 0.70), steel, true)
	p.placard(self, at + Vector3(-7.30, 1.67, 7.73), "СИРЕНА", Color("#f2b29a"), 31, 0.01)
	mark("siren", "Включить аварийную сирену", at + Vector3(-7.30, 1.0, 7.75), 0.67)
	var rail := p.node(self, at + Vector3(-5.65, 0, 7.02), -0.5)
	p.box(rail, Vector3(0, 0.25, 0), Vector3(1.52, 0.13, 0.48), steel)
	for side in [-0.62, 0.62]:
		p.box(rail, Vector3(side, 0.13, 0), Vector3(0.10, 0.27, 0.60), steel)
		p.limb(rail, Vector3(side, 0.31, 0.29), Vector3(side, 0.31, -0.29), 0.038, 0.038, p.mat(Color("#a17751")))
	mark("restraints", "Намеренно привязать Андрея у сирены", at + Vector3(-5.65, 0.67, 7.07), 0.57)
	p.box(self, at + Vector3(6.4, 0.58, -2.5), Vector3(0.61, 1.17, 0.61), p.mat(Color("#8d543a")), true)
	p.box(self, at + Vector3(7.10, 0.58, -2.65), Vector3(0.53, 1.17, 0.58), p.mat(Color("#606657")), true)

func epilogue(index: int) -> void:
	var hue: Color = [Color("#8f795f"), Color("#514d59"), Color("#3d5d61")][index - 7]
	floor_grid(Vector3.ZERO, 7, 7, 1.2, hue.darkened(0.28))
	shell(Vector3.ZERO, 8, 8, 3.4, hue.darkened(0.22), 1.6)
	var window := p.mat(hue.lightened(0.27), 0.42, 0.65)
	p.box(self, Vector3(0, 1.97, -3.86), Vector3(5.7, 1.33, 0.10), window)
	for x in [-2.9, 0, 2.9]:
		p.box(self, Vector3(x, 1.98, -3.76), Vector3(0.14, 1.46, 0.15), p.mat(hue.darkened(0.5)))
	p.lamp(self, Vector3(0, 2.93, -2.43), hue.lightened(0.49), 4.0, 12)
	bench(Vector3(2.35, 0, -2.6), PI, hue.darkened(0.2))
	table(Vector3(0, 0, -0.35), Vector2(2.5, 1.03))
	if index == 7:
		var mug := p.mat(Color("#978369"), 0.28)
		for x in [-0.49, 0.61]:
			p.limb(self, Vector3(x, 0.85, -0.5), Vector3(x, 1.01, -0.5), 0.075, 0.082, mug)
		p.lamp(self, Vector3(-2.34, 2.61, -2.57), Color("#e6bc8b"), 2.6, 8.0)
		actor(Vector3(0.9, 0, -1.42), PI, "#766668", "#bb947f", "#573c32", "idle")
	elif index == 8:
		p.box(self, Vector3(-2.36, 0.84, -2.22), Vector3(1.7, 0.12, 0.64), p.mat(Color("#6d6354")))
		p.box(self, Vector3(-2.36, 1.14, -2.22), Vector3(1.08, 0.63, 0.075), p.mat(Color("#445257"), 0.38, 0.28))
		p.lamp(self, Vector3(-2.3, 1.37, -2.0), Color("#7d9bb2"), 1.42, 4.9)
		actor(Vector3(0.63, 0, -1.43), 2.84, "#4f6571", "#bb947f", "#573c32", "phone")
	else:
		p.placard(self, Vector3(-1.6, 2.77, -3.72), "СЛЕДСТВЕННЫЙ ОТДЕЛ", Color("#e2e0c3"), 33)
		p.box(self, Vector3(-0.74, 0.9, -0.49), Vector3(0.34, 0.085, 0.38), p.mat(Color("#927b52")))
		p.box(self, Vector3(0.52, 0.9, -0.46), Vector3(0.29, 0.09, 0.14), p.mat(Color("#34433b")))
		p.lamp(self, Vector3(0.45, 2.0, -0.52), Color("#cddfbc"), 2.1, 4.0)
		actor(Vector3(0.9, 0, -1.42), PI, "#394a4b", "#a37d64", "#383230", "guard")
	clue("epilogue", "Начать разговор", Vector3(0, 0.93, -0.35))
	spawn = Vector3(-0.72, 0.02, 2.7)

func set_power(on: bool) -> void:
	for light in room_lights:
		light.light_energy = 3.1 if on else 0.0

func open_gate(animated: bool) -> void:
	if gate == null:
		return
	if animated:
		create_tween().tween_property(gate, "position:y", 3.3, 2.6)
	else:
		gate.position.y = 3.3

func _process(delta: float) -> void:
	time += delta
	if not cinematic:
		for item in actors:
			p.animate_person(item[0], time + float(item[2]), item[1])
	for i in beacons.size():
		var wave := sin(time * 4.2 + i * PI)
		beacons[i].light_energy = 1.45 if reduced_flash else 1.9 + wave * 1.35
	for light in headlamps:
		light.visible = headlights
