extends "res://tests/test_case.gd"

const RifleModel = preload("res://world/rifle_model.gd")
const GunTextures = preload("res://world/gun_textures.gd")


func _boxes(rifle: Node3D) -> Array[AABB]:
	var result: Array[AABB] = []
	for child in rifle.get_children():
		var part := child as MeshInstance3D
		result.append(part.transform * part.mesh.get_aabb())
	return result


func test_nothing_blocks_the_line_of_sight_from_the_notch_to_the_post() -> void:
	var rifle := RifleModel.build()
	var blocking := 0
	for box in _boxes(rifle):
		# die visierlinie: x = 0, y = 0, von der kimme (z = -0.02) bis zum korn
		for z in [-0.06, -0.2, -0.4, -0.6, -0.75]:
			if box.has_point(Vector3(0.0, 0.0, z)):
				blocking += 1
	eq(blocking, 0, "teile auf der visierlinie")
	rifle.free()


func test_the_front_post_ends_exactly_on_the_sight_line() -> void:
	var rifle := RifleModel.build()
	var post_top := -INF
	for box in _boxes(rifle):
		if absf(box.get_center().z - RifleModel.FRONT_SIGHT_Z) < 0.001 and absf(box.size.x - 0.007) < 0.001:
			post_top = box.end.y
	near(post_top, RifleModel.SIGHT_LINE_Y, 0.0005, "kornspitze")
	rifle.free()


func test_the_rear_sight_has_a_notch_the_post_fits_into() -> void:
	var rifle := RifleModel.build()
	var left: AABB
	var right: AABB
	for box in _boxes(rifle):
		if absf(box.get_center().z + 0.02) < 0.001 and absf(box.size.x - 0.008) < 0.001:
			if box.get_center().x < 0.0:
				left = box
			else:
				right = box
	ok(left.size != Vector3.ZERO and right.size != Vector3.ZERO, "zwei backen gefunden")
	var gap := right.position.x - left.end.x
	ok(gap > 0.009 and gap < 0.016, "kerbe etwas breiter als das korn (7 mm): %.1f mm" % (gap * 1000.0))
	ok(left.end.y > 0.005 and right.end.y > 0.005, "die backen ragen über die visierlinie")
	rifle.free()


func test_the_rifle_has_textured_materials() -> void:
	var rifle := RifleModel.build()
	var textured := 0
	for child in rifle.get_children():
		var material := (child as MeshInstance3D).material_override as StandardMaterial3D
		if material != null and material.albedo_texture != null:
			textured += 1
	ok(textured >= 8, "holz und stahl haben texturen: %d teile" % textured)
	rifle.free()


func test_the_textures_have_a_grain_not_a_flat_color() -> void:
	for texture: ImageTexture in [GunTextures.wood(), GunTextures.steel()]:
		var image := texture.get_image()
		var low := 1.0
		var high := 0.0
		for y in range(0, image.get_height(), 4):
			for x in range(0, image.get_width(), 4):
				var value := image.get_pixel(x, y).get_luminance()
				low = minf(low, value)
				high = maxf(high, value)
		ok(high - low > 0.05, "textur hat zeichnung: %.3f" % (high - low))
