extends RefCounted

var materials: Dictionary = {}

func mat(color: Color, roughness: float = 0.9, glow: float = 0.0) -> StandardMaterial3D:
	var key := [color, roughness, glow]
	if materials.has(key):
		return materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.32 if roughness < 0.45 else 0.0
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	materials[key] = material
	return material

func mesh(parent: Node3D, model: Mesh, position: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = model
	instance.position = position
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

func box(parent: Node3D, position: Vector3, size: Vector3, material: Material, solid := false) -> MeshInstance3D:
	var model := BoxMesh.new()
	model.size = size
	var instance := mesh(parent, model, position, material)
	if solid:
		var body := StaticBody3D.new()
		var hit := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		hit.shape = shape
		body.add_child(hit)
		instance.add_child(body)
	return instance

func sphere(parent: Node3D, position: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var model := SphereMesh.new()
	model.radial_segments = 12
	model.rings = 6
	var instance := mesh(parent, model, position, material)
	instance.scale = size
	return instance

func limb(parent: Node3D, a: Vector3, b: Vector3, r1: float, r2: float, material: Material) -> MeshInstance3D:
	var model := CylinderMesh.new()
	model.top_radius = r2
	model.bottom_radius = r1
	model.height = a.distance_to(b)
	model.radial_segments = 7
	var instance := mesh(parent, model, (a + b) * 0.5, material)
	instance.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return instance

func node(parent: Node3D, position: Vector3, yaw := 0.0) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = position
	pivot.rotation.y = yaw
	parent.add_child(pivot)
	return pivot

func placard(parent: Node3D, position: Vector3, words: String, color := Color("#ede2bd"), size := 42, pixel := 0.012, yaw := 0.0) -> Label3D:
	var label := Label3D.new()
	label.position = position
	label.rotation.y = yaw
	label.text = words
	label.font_size = size
	label.pixel_size = pixel
	label.modulate = color
	label.outline_size = 5
	label.no_depth_test = false
	parent.add_child(label)
	return label

func lamp(parent: Node3D, position: Vector3, color: Color, power: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = position
	light.light_color = color
	light.light_energy = power
	light.omni_range = reach
	parent.add_child(light)
	return light

func beams(parent: Node3D, position: Vector3, color: Color, length: float, angle: float, power: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.position = position
	light.light_color = color
	light.light_energy = power
	light.spot_range = length
	light.spot_angle = angle
	parent.add_child(light)
	return light

func car(parent: Node3D, position: Vector3, yaw: float, paint: Color, patrol := false, jeep := false) -> Node3D:
	var root := node(parent, position, yaw)
	var body := mat(paint, 0.27)
	var glass := mat(Color("#24373e"), 0.15)
	var rubber := mat(Color("#111614"))
	var steel := mat(Color("#54625d"), 0.34)
	var head := mat(Color("#fff0bd"), 0.25, 1.35)
	var tail := mat(Color("#b5241c"), 0.4, 0.8)
	var length := 4.65 if jeep else 4.38
	box(root, Vector3(0, 0.65, 0), Vector3(1.86, 0.62, length), body)
	box(root, Vector3(0, 0.42, 0), Vector3(1.9, 0.22, length + 0.06), steel)
	canopy(root, body, glass, jeep)
	for side in [-1, 1]:
		var x := float(side)
		for z in [-1.4, 1.43]:
			limb(root, Vector3(x * 0.84, 0.37, z), Vector3(x * 1.04, 0.37, z), 0.37, 0.37, rubber)
			limb(root, Vector3(x * 1.02, 0.37, z), Vector3(x * 1.055, 0.37, z), 0.23, 0.23, steel)
		for z in [-0.31, 0.69]:
			box(root, Vector3(x * 0.939, 0.83, z), Vector3(0.035, 0.043, 0.18), steel)
		box(root, Vector3(x * 0.66, 0.76, -length * 0.5), Vector3(0.47, 0.21, 0.06), head)
		box(root, Vector3(x * 0.67, 0.76, length * 0.5), Vector3(0.39, 0.17, 0.065), tail)
		box(root, Vector3(x, 1.1, -0.56), Vector3(0.25, 0.12, 0.17), steel)
	box(root, Vector3(0, 0.66, -length * 0.503), Vector3(0.85, 0.22, 0.08), rubber)
	placard(root, Vector3(0, 0.58, length * 0.51), "М 404 КС", Color.WHITE, 20, 0.004)
	if patrol:
		box(root, Vector3(-0.31, 1.68, 0), Vector3(0.56, 0.16, 0.24), mat(Color("#bc2031"), 0.3, 2.0))
		box(root, Vector3(0.31, 1.68, 0), Vector3(0.56, 0.16, 0.24), mat(Color("#335fda"), 0.3, 2.0))
		placard(root, Vector3(0, 1.02, 2.23), "ДПС", Color.WHITE, 34, 0.007)
	return root

func person(parent: Node3D, position: Vector3, yaw: float, clothes: Color, skin: Color, hair: Color, uniform := false) -> Node3D:
	var root := node(parent, position, yaw)
	sphere(root, Vector3(0.02, 0.009, 0.04), Vector3(0.74, 0.014, 0.53), mat(Color("#2e2f2c")))
	var cloth := mat(clothes)
	var hands := mat(skin)
	var boots := mat(Color("#202722"))
	var jeans := mat(clothes.darkened(0.40))
	var hair_mat := mat(hair)
	sphere(root, Vector3(0, 1.21, 0), Vector3(0.5, 0.7, 0.27), cloth)
	limb(root, Vector3(0, 1.44, 0), Vector3(0, 1.63, 0), 0.073, 0.08, hands)
	sphere(root, Vector3(0, 1.69, -0.022), Vector3(0.238, 0.30, 0.25), hands)
	sphere(root, Vector3(0, 1.77, -0.008), Vector3(0.247, 0.20, 0.26), hair_mat)
	sphere(root, Vector3(0, 1.67, -0.147), Vector3(0.052, 0.054, 0.067), hands)
	for side in [-1, 1]:
		var x := float(side)
		var arm := node(root, Vector3(0.228 * x, 1.42, 0))
		arm.name = "LeftArm" if side < 0 else "RightArm"
		limb(arm, Vector3.ZERO, Vector3(0.06 * x, -0.28, 0.02), 0.092, 0.074, cloth)
		limb(arm, Vector3(0.06 * x, -0.28, 0.02), Vector3(0.045 * x, -0.48, -0.089), 0.071, 0.054, cloth)
		sphere(arm, Vector3(0.045 * x, -0.51, -0.101), Vector3(0.12, 0.16, 0.1), hands)
		var leg := node(root, Vector3(0.12 * x, 0.93, 0))
		leg.name = "LeftLeg" if side < 0 else "RightLeg"
		limb(leg, Vector3.ZERO, Vector3(0.01 * x, -0.44, 0.01), 0.123, 0.082, jeans)
		limb(leg, Vector3(0.01 * x, -0.44, 0.01), Vector3(0.015 * x, -0.83, 0.037), 0.081, 0.058, jeans)
		sphere(leg, Vector3(0.015 * x, -0.855, -0.026), Vector3(0.17, 0.13, 0.29), boots)
		sphere(root, Vector3(x * 0.047, 1.701, -0.133), Vector3(0.037, 0.018, 0.025), boots)
	if uniform:
		box(root, Vector3(-0.105, 1.29, -0.128), Vector3(0.075, 0.069, 0.013), mat(Color("#a2b2ac"), 0.32))
		box(root, Vector3(0, 1.818, -0.08), Vector3(0.26, 0.057, 0.23), cloth)
	return root

func animate_person(actor: Node3D, time: float, mood: String) -> void:
	var frequency := 5.2 if mood == "dance" else 3.2
	var wave := sin(time * frequency)
	var left: Node3D = actor.get_node("LeftArm")
	var right: Node3D = actor.get_node("RightArm")
	left.rotation.x = wave * 0.15
	right.rotation.x = -wave * 0.12
	actor.position.y = float(actor.get_meta("base_y", 0.0)) + sin(time * 2.8) * 0.009
	if mood == "dance":
		left.rotation.z = -0.69 + wave * 0.28
		right.rotation.z = 0.7 - wave * 0.32
		actor.rotation.z = wave * 0.052
		actor.get_node("LeftLeg").rotation.x = wave * 0.19
		actor.get_node("RightLeg").rotation.x = -wave * 0.19
	elif mood == "phone":
		right.rotation.x = -1.32
		right.rotation.z = -0.1
	elif mood == "guard":
		left.rotation.x = -1.03 + wave * 0.23

func polygon_mesh(points: PackedVector3Array, faces: Array) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in faces:
		for i in range(1, face.size() - 1):
			for index in [face[0], face[i], face[i + 1]]:
				surface.add_vertex(points[index])
	surface.generate_normals()
	return surface.commit()

func canopy(parent: Node3D, body: Material, glass: Material, square: bool) -> void:
	var rear := 1.19
	var upper_rear := 1.08 if square else 0.72
	var front := -0.85
	var upper_front := -0.42 if square else -0.30
	var points := PackedVector3Array([
		Vector3(-0.88, 0.95, front), Vector3(0.88, 0.95, front),
		Vector3(0.87, 0.95, rear), Vector3(-0.87, 0.95, rear),
		Vector3(-0.69, 1.51, upper_front), Vector3(0.69, 1.51, upper_front),
		Vector3(0.69, 1.51, upper_rear), Vector3(-0.69, 1.51, upper_rear)
	])
	var windows := polygon_mesh(points, [[0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]])
	var safety := glass.duplicate() as StandardMaterial3D
	safety.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh(parent, windows, Vector3.ZERO, safety)
	var roof := polygon_mesh(points, [[4, 7, 6, 5]])
	var finish := body.duplicate() as StandardMaterial3D
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh(parent, roof, Vector3.UP * 0.026, finish)
	for pair in [[0, 4], [1, 5], [2, 6], [3, 7]]:
		limb(parent, points[pair[0]], points[pair[1]] + Vector3.UP * 0.03, 0.054, 0.042, body)
	for side in [-1, 1]:
		var x := float(side)
		limb(parent, Vector3(0.872 * x, 0.96, 0.40), Vector3(0.694 * x, 1.52, 0.30), 0.048, 0.042, body)

func crown(ring: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apex := Vector3(0.03, 0.56, -0.04)
	var branches := 10
	for i in branches:
		var theta := float(i) / branches * TAU + ring * 0.78
		var b := float(i + 1) / branches * TAU + ring * 0.78
		var point := Vector3(cos(theta) * (0.95 + 0.13 * sin(i * 9.0)), -0.47 + sin(i * 7.3) * 0.11, sin(theta))
		var next := Vector3(cos(b) * (0.95 + 0.13 * sin((i + 1) * 9.0)), -0.47 + sin((i + 1) * 7.3) * 0.11, sin(b))
		var mid := point.lerp(next, 0.5) * Vector3(0.56, 1, 0.56)
		mid.y += 0.105
		for vertex in [point, mid, apex, mid, next, apex, point, Vector3(0, -0.38, 0), mid, mid, Vector3(0, -0.38, 0), next]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()

func mottled(tint: Color, detail: float, roughness: float) -> StandardMaterial3D:
	var base := mat(tint, roughness).duplicate() as StandardMaterial3D
	var noise := FastNoiseLite.new()
	noise.seed = 1924
	noise.frequency = 0.086
	noise.fractal_octaves = 4
	var color_map := Gradient.new()
	color_map.colors = PackedColorArray([Color(0.60, 0.63, 0.61), Color(1.0, 0.99, 0.94)])
	var texture := NoiseTexture2D.new()
	texture.width = 224
	texture.height = 224
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = color_map
	base.albedo_texture = texture
	base.uv1_triplanar = true
	base.uv1_world_triplanar = true
	base.uv1_scale = Vector3.ONE * detail
	return base
