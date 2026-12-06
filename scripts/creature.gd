extends CharacterBody3D

signal struck(approach: String)
signal state_changed(state: String)

var active := false
var target: CharacterBody3D
var state := "патруль"
var routes: Array = []
var hiding: Array = []
var route_index := 0
var heard := Vector3.ZERO
var last_known := Vector3.ZERO
var age := 0.0
var cooldown := 0.0
var phase := 0.0
var eye: Node3D
var jaw: Node3D
var hips: Node3D
var legs: Array[Node3D] = []
var forelegs: Array[Node3D] = []
var drift := 1.0

func setup(p: RefCounted, at: Vector3, patrol: Array, covers: Array) -> void:
	position = at
	routes = patrol
	hiding = covers
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 2.45
	capsule.radius = 0.40
	shape.position.y = 1.21
	shape.shape = capsule
	add_child(shape)
	var flesh: Material = p.mat(Color("#928d78"))
	var shade: Material = p.mat(Color("#5a5850"))
	var bone: Material = p.mat(Color("#b1a387"))
	var black: Material = p.mat(Color("#42322b"))
	hips = p.node(self, Vector3.ZERO)
	p.sphere(hips, Vector3(0, 1.98, 0.47), Vector3(0.69, 0.63, 1.36), shade)
	p.sphere(hips, Vector3(0, 1.89, -0.46), Vector3(0.55, 0.64, 1.54), flesh)
	p.limb(hips, Vector3(0, 2.06, 0.73), Vector3(0, 2.00, -1.02), 0.25, 0.21, flesh)
	for i in 9:
		var z := 0.81 - i * 0.21
		var height := 2.23 - absf(z) * 0.09
		p.limb(hips, Vector3(0, height - 0.04, z), Vector3(0, height + 0.14, z + 0.075), 0.13, 0.045, bone)
		for side in [-1.0, 1.0]:
			if i in range(1, 8):
				p.limb(hips, Vector3(side * 0.13, height - 0.10, z), Vector3(side * 0.33, 1.92, z - 0.11), 0.068, 0.039, bone)
				p.limb(hips, Vector3(side * 0.33, 1.92, z - 0.11), Vector3(side * 0.14, 1.66, z - 0.24), 0.044, 0.027, bone)
	p.limb(hips, Vector3(0, 1.99, 0.94), Vector3(0.12, 1.68, 2.08), 0.22, 0.13, flesh)
	p.limb(hips, Vector3(0.12, 1.68, 2.08), Vector3(0.27, 1.31, 3.04), 0.13, 0.064, shade)
	p.limb(hips, Vector3(0.27, 1.31, 3.04), Vector3(0.42, 1.23, 3.67), 0.065, 0.015, flesh)
	p.limb(hips, Vector3(0, 1.99, -0.98), Vector3(0, 2.37, -1.52), 0.20, 0.14, shade)
	p.limb(hips, Vector3(0, 2.37, -1.52), Vector3(0, 2.46, -1.84), 0.15, 0.16, flesh)
	eye = p.node(hips, Vector3(0, 2.48, -1.72))
	p.sphere(eye, Vector3(0, 0, -0.32), Vector3(0.50, 0.38, 0.8), flesh)
	p.sphere(eye, Vector3(0, -0.032, -0.65), Vector3(0.35, 0.23, 0.56), shade)
	jaw = p.node(eye, Vector3(0, -0.123, -0.19))
	p.sphere(jaw, Vector3(0, -0.02, -0.34), Vector3(0.31, 0.135, 0.72), black)
	for side in [-1.0, 1.0]:
		p.sphere(eye, Vector3(side * 0.204, 0.024, -0.31), Vector3(0.15, 0.135, 0.175), black)
		p.sphere(eye, Vector3(side * 0.267, 0.03, -0.34), Vector3(0.058, 0.055, 0.08), p.mat(Color("#e1e4ce"), 0.3, 0.65))
		for t in 6:
			p.limb(jaw, Vector3(side * 0.105, 0.035, -0.25 - t * 0.066), Vector3(side * 0.10, 0.085, -0.27 - t * 0.066), 0.019, 0.005, bone)
		var leg: Node3D = p.node(hips, Vector3(side * 0.35, 1.98, 0.46))
		legs.append(leg)
		p.limb(leg, Vector3.ZERO, Vector3(side * 0.13, -0.79, -0.42), 0.20, 0.14, shade)
		p.limb(leg, Vector3(side * 0.13, -0.79, -0.42), Vector3(side * 0.17, -1.38, 0.3), 0.135, 0.082, flesh)
		p.limb(leg, Vector3(side * 0.17, -1.38, 0.3), Vector3(side * 0.13, -1.92, -0.02), 0.083, 0.079, flesh)
		for digit in 3:
			var toe := Vector3(side * 0.13 + (digit - 1) * 0.078, -1.94, -0.21)
			p.limb(leg, toe + Vector3(0, 0.03, 0.21), toe - Vector3(0, 0, 0.32 - absi(digit - 1) * 0.09), 0.045, 0.013, black)
		var arm: Node3D = p.node(hips, Vector3(side * 0.23, 1.94, -0.87))
		forelegs.append(arm)
		p.limb(arm, Vector3.ZERO, Vector3(side * 0.16, -0.4, 0.20), 0.095, 0.068, flesh)
		p.limb(arm, Vector3(side * 0.16, -0.4, 0.20), Vector3(side * 0.22, -0.59, -0.23), 0.066, 0.039, flesh)
		for digit in 2:
			p.limb(arm, Vector3(side * 0.22 + digit * 0.06, -0.59, -0.23), Vector3(side * 0.22 + digit * 0.075, -0.76, -0.43), 0.026, 0.007, bone)

func change(next: String) -> void:
	if next == state:
		return
	state = next
	age = 0.0
	state_changed.emit(state)

func noise(source: Vector3, reach: float, force := false) -> void:
	if not active or source.distance_to(position) > reach:
		return
	if state == "погоня" and not force:
		return
	heard = source
	change("прислушивание" if not force else "звук")

func can_see() -> bool:
	var start := global_position + Vector3.UP * 1.77
	var end: Vector3 = target.global_position + Vector3.UP * (0.72 if target.crouched else 1.23)
	var offset := end - start
	var distance := offset.length()
	if target.concealed:
		return false
	if distance > (13.5 if target.crouched else 25.0):
		return false
	if distance > 3.9 and (-global_transform.basis.z).dot(offset.normalized()) < 0.28 and state != "погоня":
		return false
	if target.crouched and distance > 3.4:
		for bush in hiding:
			if bush.distance_squared_to(target.position) < 2.4:
				return false
	var ray := PhysicsRayQueryParameters3D.create(start, end, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(target) or not target.enabled:
		return
	age += delta
	cooldown = maxf(0.0, cooldown - delta)
	var distance := position.distance_to(target.position)
	var visible_target := can_see()
	if visible_target:
		last_known = target.position
		change("погоня")
	elif state == "погоня":
		change("потеря цели")
	if visible_target and distance < 1.58 and cooldown <= 0.0:
		cooldown = 1.1
		var dot_product: float = (-target.global_transform.basis.z).dot((position - target.position).normalized())
		struck.emit("сзади" if dot_product < 0.0 else "спереди")
	if state == "прислушивание" and age > 0.75:
		change("звук")
	if state == "потеря цели" and age > 1.5:
		change("поиск")
	var dest := position
	var speed := 0.0
	match state:
		"патруль":
			if position.distance_to(routes[route_index]) < 2.2:
				route_index = (route_index + 1) % routes.size()
			dest = routes[route_index]
			speed = 2.4
		"звук":
			dest = heard
			speed = 3.3
			if distance_to_flat(dest) < 1.5 or age > 14.0:
				last_known = heard
				change("следы")
		"следы":
			if age > 2.0:
				change("поиск")
		"погоня":
			dest = last_known
			speed = 5.3
		"потеря цели":
			dest = last_known
			speed = 4.65
		"поиск":
			dest = last_known + Vector3(sin(age * 0.62) * 5.7, 0, cos(age * 0.62) * 5.7)
			speed = 2.85
			if age > 12.0:
				change("патруль")
		"кормление":
			if age > 11.0:
				change("патруль")
	var direction := Vector3(dest.x - position.x, 0, dest.z - position.z).normalized()
	if speed > 0.0 and direction.length_squared() > 0.1:
		var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.UP + direction * 2.25, 1)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			var first := direction.rotated(Vector3.UP, drift * 1.05)
			var second := PhysicsRayQueryParameters3D.create(ray.from, ray.from + first * 2.0, 1)
			if not get_world_3d().direct_space_state.intersect_ray(second).is_empty():
				drift *= -1.0
			direction = direction.rotated(Vector3.UP, drift * 0.9)
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), delta * 6.3)
	velocity = direction * speed + Vector3.DOWN * 1.8
	move_and_slide()
	animate(delta, speed)

func distance_to_flat(to: Vector3) -> float:
	return Vector2(position.x, position.z).distance_to(Vector2(to.x, to.z))

func animate(delta: float, speed: float) -> void:
	phase += delta * (2.1 + speed * 1.84)
	var gait := minf(1.0, speed * 0.21)
	hips.position.y = sin(phase * 2.0) * (0.027 + gait * 0.10)
	hips.rotation.z = sin(phase) * gait * 0.08
	for i in 2:
		var wave := sin(phase + PI * i)
		legs[i].rotation.x = wave * gait * 0.50
		forelegs[i].rotation.x = -wave * gait * 0.41
	eye.rotation.y = sin(phase * 0.41) * (0.37 if state == "прислушивание" else 0.11)
	jaw.rotation.x = sin(phase * 2.44) * 0.036 + (0.32 if state == "погоня" else 0.09)
