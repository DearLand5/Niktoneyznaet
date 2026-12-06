extends StaticBody3D

var key: String
var prompt: String
var anchor: Vector3
var hidden := false

func configure(new_key: String, description: String, radius: float) -> void:
	key = new_key
	prompt = description
	collision_layer = 4
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var reach := SphereShape3D.new()
	reach.radius = radius
	shape.shape = reach
	add_child(shape)
