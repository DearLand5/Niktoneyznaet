extends CharacterBody3D

signal footstep(position: Vector3, reach: float)
signal road_event(distance: float)
signal fallen

var camera := Camera3D.new()
var head := Node3D.new()
var lamp := SpotLight3D.new()
var enabled := true
var driving := false
var engine := false
var crouched := false
var sprint := false
var concealed := false
var battery := 100.0
var stamina := 100.0
var health := 100.0
var movement := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0
var drive_yaw := 0.0
var speed := 0.0
var throttle := 0.0
var brake := 0.0
var step := 0.0
var stride := 0.0
var settings: Dictionary
var world: Node3D
var wipers := false
var wiper: MeshInstance3D
var steering: MeshInstance3D
var view_time := 0.0
var driving_view := 0.0
var handheld: Node3D

func setup(level: Node3D, preferences: Dictionary, resume_position: Vector3, direction: float) -> void:
	world = level
	settings = preferences
	position = resume_position
	yaw = direction
	drive_yaw = direction
	collision_layer = 2
	collision_mask = 1
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.76
	capsule.radius = 0.26
	collision.shape = capsule
	collision.position.y = 0.88
	add_child(collision)
	add_child(head)
	head.position.y = 1.62
	head.add_child(camera)
	camera.current = true
	camera.near = 0.045
	camera.far = 160.0
	camera.fov = 77.0
	camera.add_child(lamp)
	lamp.position = Vector3(0.28, -0.15, -0.19)
	lamp.spot_range = 28.0
	lamp.spot_angle = 33.0
	lamp.light_energy = 4.4
	lamp.light_color = Color("#ffebc4")
	lamp.hide()
	if world.chapter in [4, 5, 6]:
		var props: RefCounted = world.p
		handheld = props.node(camera, Vector3(0.44, -0.38, -0.49), -0.16)
		props.limb(handheld, Vector3(0.18, -0.48, 0.28), Vector3(0, -0.05, 0.02), 0.085, 0.061, props.mat(Color("#3a4b4d")))
		props.sphere(handheld, Vector3(0, -0.035, -0.015), Vector3(0.15, 0.16, 0.21), props.mat(Color("#996e56")))
		props.limb(handheld, Vector3(0, 0.017, 0.16), Vector3(0, 0.033, -0.23), 0.049, 0.084, props.mat(Color("#37443e"), 0.43))
		props.limb(handheld, Vector3(0, 0.033, -0.231), Vector3(0, 0.033, -0.244), 0.071, 0.070, props.mat(Color("#cdbe93"), 0.26, 0.4))
		handheld.hide()
	rotation.y = yaw
	driving = world.chapter == 2
	if driving:
		make_cabin()

func make_cabin() -> void:
	for part in world.car.get_children():
		if part is MeshInstance3D or part is Label3D:
			part.hide()
	var p: RefCounted = world.p
	var dark: Material = p.mat(Color("#242b2a"))
	var fabric: Material = p.mat(Color("#4b5148"))
	p.box(camera, Vector3(0, -0.56, -0.96), Vector3(2.42, 0.34, 0.69), dark)
	p.box(camera, Vector3(0, 0.64, -0.84), Vector3(2.42, 0.23, 0.58), dark)
	p.box(camera, Vector3(-0.94, 0.12, -0.87), Vector3(0.14, 1.14, 0.14), fabric).rotation.z = 0.19
	p.box(camera, Vector3(0.94, 0.12, -0.87), Vector3(0.14, 1.14, 0.14), fabric).rotation.z = -0.19
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.158
	wheel.outer_radius = 0.212
	wheel.rings = 18
	wheel.ring_segments = 8
	steering = p.mesh(camera, wheel, Vector3(-0.27, -0.38, -0.61), fabric)
	steering.rotation.x = PI * 0.45
	p.box(camera, Vector3(0.51, 0.25, -0.96), Vector3(0.29, 0.115, 0.025), p.mat(Color("#87968d"), 0.13))
	p.placard(camera, Vector3(0.36, -0.31, -1.24), "98.4 FM", Color("#eab17a"), 23, 0.0035)
	for i in 3:
		p.box(camera, Vector3(-0.42 + i * 0.15, -0.30, -0.95), Vector3(0.11, 0.018, 0.02), p.mat(Color("#80a588"), 0.4, 2.2))
	wiper = p.box(camera, Vector3(-0.32, -0.26, -0.96), Vector3(0.7, 0.021, 0.014), dark)

func aim_motion(relative: Vector2) -> void:
	if not enabled or concealed:
		return
	if driving:
		driving_view = clampf(driving_view - relative.x * 0.003 * float(settings.sensitivity), -0.62, 0.62)
		return
	yaw -= relative.x * 0.003 * float(settings.sensitivity)
	pitch = clampf(pitch - relative.y * 0.003 * float(settings.sensitivity), -1.38, 1.38)

func keyboard_direction() -> Vector2:
	return Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	)

func _physics_process(delta: float) -> void:
	if not enabled:
		return
	view_time += delta
	var key := keyboard_direction()
	var stick := movement if movement.length() > 0.06 else key
	if driving:
		drive(delta, stick)
		return
	if concealed:
		head.position.y = lerpf(head.position.y, 0.47, delta * 8.0)
		return
	rotation.y = yaw
	var direction := basis * Vector3(stick.x, 0, stick.y).limit_length(1)
	var running := (sprint or Input.is_physical_key_pressed(KEY_SHIFT)) and not crouched and stamina > 1 and stick.length() > 0.12
	var gait := 5.7 if running else (1.66 if crouched else 3.42)
	if health < 40:
		gait *= 0.81
	stamina = clampf(stamina + (-18.0 if running else 12.0) * delta, 0, 100)
	var target_vel := direction * gait
	velocity.x = move_toward(velocity.x, target_vel.x, delta * 18.0)
	velocity.z = move_toward(velocity.z, target_vel.z, delta * 18.0)
	velocity.y = -0.1 if is_on_floor() else velocity.y - delta * 17.0
	move_and_slide()
	var pace := Vector2(velocity.x, velocity.z).length()
	stride += pace * delta * 3.2
	var bob := sin(stride) * minf(pace, 5.8) * 0.012 * float(settings.sway)
	var party_sway := 0.022 * float(settings.drink) if world.chapter == 1 else 0.0
	head.position.y = lerpf(head.position.y, (0.84 if crouched else 1.62) + bob, minf(delta * 9.0, 1.0))
	head.rotation = Vector3(pitch + sin(view_time * 2.3) * party_sway, 0, cos(view_time * 2.0) * party_sway)
	lamp.rotation.z = bob * 0.65
	if is_instance_valid(handheld):
		handheld.visible = lamp.visible
		handheld.position.y = -0.38 + bob * 0.53 + cos(view_time * 2.3) * 0.009
		handheld.rotation.z = bob * 0.9
	if pace > 0.3:
		step += pace * delta
		if step > (1.62 if running else 1.12):
			step = 0.0
			footstep.emit(position, 19.0 if running else (3.4 if crouched else 8.5))
	if lamp.visible:
		battery = maxf(0.0, battery - delta * 0.27)
		lamp.visible = battery > 0.0
	if position.y < -2.0:
		fallen.emit()

func drive(delta: float, stick: Vector2) -> void:
	var gas := maxf(throttle, -stick.y)
	var stop := maxf(brake, stick.y)
	var travel := -position.z
	var center: float = world.road_center(position.z)
	var ideal_lane := center + 2.2
	var offroad := absf(position.x - center) > 4.4
	var limit := 7.0 if offroad else 13.5
	if travel > 218:
		limit = 4.1
	var acceleration := gas * 6.0 - stop * 17.0 - 1.06
	speed = clampf(speed + acceleration * delta, 0.0, limit) if engine else move_toward(speed, 0.0, delta * 5.0)
	var course: float = clampf((ideal_lane - position.x) * 0.20 + (world.road_center(position.z - 5.0) - center) * 0.13, -0.46, 0.46)
	drive_yaw = lerpf(drive_yaw, -course - stick.x * 0.59, delta * 4.2)
	rotation.y = drive_yaw
	var forward := -basis.z
	position += forward * speed * delta
	position.x = clampf(position.x, center - 7.1, center + 7.1)
	position.z = maxf(position.z, -236.0)
	head.position.y = 1.48 + sin(view_time * 13.5) * 0.012 * speed / 13.5
	driving_view = move_toward(driving_view, 0.0, delta * 0.24)
	head.rotation = Vector3(-0.031, driving_view, stick.x * -0.032)
	steering.rotation.y = stick.x * 0.7
	wiper.rotation.z = sin(view_time * 4.4) * 0.98 + 0.85 if wipers else 0.04
	world.car.position = position - Vector3.UP * 0.045
	world.car.rotation.y = rotation.y
	road_event.emit(travel)

func focus_target() -> Variant:
	if driving or concealed:
		return null
	var space := get_world_3d().direct_space_state
	var start := camera.global_position
	var forward := -camera.global_transform.basis.z
	var ray := PhysicsRayQueryParameters3D.create(start, start + forward * 3.2, 5)
	var hit := space.intersect_ray(ray)
	if not hit.is_empty() and hit.collider.collision_layer == 4 and not hit.collider.hidden:
		return hit.collider
	var best: Variant = null
	var score := 0.57
	for candidate in world.targets.values():
		if candidate.hidden:
			continue
		var offset: Vector3 = candidate.position - start
		if offset.length_squared() > 8.5 or offset.length_squared() < 0.003:
			continue
		var dot := offset.normalized().dot(forward)
		if dot <= score:
			continue
		var ahead := PhysicsRayQueryParameters3D.create(start, candidate.position, 1)
		if not space.intersect_ray(ahead).is_empty():
			continue
		score = dot
		best = candidate
	return best

func flashlight() -> bool:
	lamp.visible = not lamp.visible and battery > 0.0
	return lamp.visible
