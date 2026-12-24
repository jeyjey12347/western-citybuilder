extends "res://tests/test_case.gd"
## boden und berge mit texturen (design 9.22).

const Terrain = preload("res://world/terrain.gd")
const LandPaint = preload("res://world/land_paint.gd")
const LandTiles = preload("res://world/land_tiles.gd")
const TestMap = preload("res://world/test_map.gd")
const GroundMaterial = preload("res://world/ground_material.gd")
const Settings = preload("res://core/settings.gd")

const SHIFT_STEP := 512.0


func _source(name: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path("res://assets/ground/%s.png" % name))


func test_every_ground_has_colour_and_relief_and_is_listed() -> void:
	var listed := FileAccess.get_file_as_string("res://assets.md")
	for name: String in GroundMaterial.LAYERS:
		for file: String in [name, name + "_relief"]:
			var image := _source(file)
			ok(image != null and image.get_size() == Vector2i(1024, 1024), "bild fehlt oder hat die falsche größe: " + file)
			ok(file + ".png" in listed, "fehlt in assets.md: " + file)


## entscheidung vom 24.12.2026: fotos für alles, nur der waldboden bleibt gemalt.
func test_the_ground_is_photos_except_the_forest_floor() -> void:
	for line in FileAccess.get_file_as_string("res://assets.md").split("\n"):
		if not line.begins_with("| assets/ground"):
			continue
		var painted := "forest.png" in line
		eq("tools/boden_texturen.py" in line, painted, "gemalt: " + line)
		eq("ambientcg" in line.to_lower(), not painted, "foto mit quelle: " + line)
		ok("cc0" in line, "lizenz: " + line)


## an der kante darf der sprung nicht größer sein als sonst zwischen nachbarn.
func test_textures_repeat_without_a_seam() -> void:
	for name: String in GroundMaterial.LAYERS:
		var image := _source(name)
		var edge := 0.0
		var inside := 0.0
		for i in range(0, 1024, 4):
			edge += absf(image.get_pixel(0, i).v - image.get_pixel(1023, i).v) + absf(image.get_pixel(i, 0).v - image.get_pixel(i, 1023).v)
			inside += absf(image.get_pixel(500, i).v - image.get_pixel(501, i).v) + absf(image.get_pixel(i, 500).v - image.get_pixel(i, 501).v)
		ok(edge < inside * 1.8 + 1.0, "%s: kante %.2f, innen %.2f" % [name, edge, inside])


## der nullpunkt springt in schritten von 512 m; das muster darf dabei nicht springen.
func test_patterns_fit_the_moving_origin() -> void:
	eq(GroundMaterial.TILES.size(), GroundMaterial.LAYERS.size(), "eine kachelgröße je sorte")
	for size: float in GroundMaterial.TILES + GroundMaterial.WIDE:
		near(fmod(SHIFT_STEP, size), 0.0, 0.0001, "%s m teilt 512 m nicht" % size)


func test_the_material_holds_all_layers() -> void:
	var material := GroundMaterial.new()
	for name: String in ["colors", "reliefs"]:
		var layers: Texture2DArray = material.get_shader_parameter(name)
		ok(layers != null and layers.get_layers() == GroundMaterial.LAYERS.size(), name)
		ok(layers.has_mipmaps(), name + ": ohne verkleinerte stufen flimmert die ferne")
	var means: PackedVector3Array = material.get_shader_parameter("means")
	eq(means.size(), GroundMaterial.LAYERS.size(), "mittlere farben")
	for mean in means:
		ok(mean.x > 0.005 and mean.y > 0.005 and mean.z > 0.002, "mittel zu dunkel: %s" % mean)
	ok(means[6].z > means[1].z, "schnee ist heller als trockenes gras")


func test_cover_knows_rock_snow_forest_and_gravel() -> void:
	var paint := LandPaint.new()
	var meadow := paint.cover(2500.0, -600.0, 30.0, 0.05, 0.0)[1]
	ok(meadow.r < 0.05 and meadow.g < 0.05 and meadow.b < 0.05 and meadow.a < 0.05, "prärie ist gras: %s" % meadow)
	ok(paint.cover(5200.0, 100.0, 300.0, 0.3, 0.9)[1].r > 0.6, "waldboden")
	ok(paint.cover(5200.0, 100.0, 300.0, 1.5, 0.0)[1].g > 0.95, "steile wand ist fels")
	ok(paint.cover(6500.0, 100.0, 1300.0, 0.4, 0.0)[1].b > 0.9, "oben liegt schnee")
	var z := 800.0
	ok(paint.cover(Terrain.creek_x(z), z, -1.2, 0.0, 0.0)[1].a > 0.95, "im bach liegt kies")
	ok(paint.cover(145.0, 0.0, 17.0, 0.2, 0.0)[0].a > 0.9, "der hang am rand der mitte ist steinig")


func test_no_seam_between_the_home_map_and_the_valley() -> void:
	var paint := LandPaint.new()
	var terrain := Terrain.new()
	for z in range(-140, 141, 20):
		var h := terrain.height_at(150.0, z)
		var a := paint.cover(149.9, z, h, 0.4, 0.3)
		var b := paint.cover(150.1, z, h, 0.4, 0.3)
		for i in 2:
			for channel in 4:
				near(a[i][channel], b[i][channel], 0.03, "naht bei z %d" % z)


## ohne texturen sieht alles aus wie die mischung aus tönung und gewichten.
func test_plain_colour_follows_the_cover() -> void:
	var paint := LandPaint.new()
	near(paint.ground(6500.0, 100.0, 1300.0, 0.4, 0.0).b, LandPaint.SNOW.b, 0.06, "schnee")
	near(paint.ground(5200.0, 100.0, 300.0, 1.5, 0.0).r, LandPaint.ROCK.r, 0.03, "fels")


func test_meshes_carry_the_cover_and_share_one_material() -> void:
	var map: Node3D = TestMap.new()
	tree.root.add_child(map)
	map.build()
	var ground: MeshInstance3D = map.ground
	ok(ground.material_override == map.ground_material, "die mitte nutzt das bodenmaterial")
	ok(ground.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0, "die mitte trägt gewichte")
	var tiles := LandTiles.new()
	tree.root.add_child(tiles)
	tiles.setup(map.terrain, map.paint, map.ground_material)
	tiles.update(Vector2.ZERO)
	while not tiles.settled():
		tiles.update(Vector2.ZERO)
		OS.delay_msec(2)
	var tile: MeshInstance3D = tiles.get_child(0)
	ok(tile.material_override == map.ground_material, "das tal nutzt dasselbe")
	ok(tile.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0, "das tal trägt gewichte")
	tiles.free()
	map.free()


func test_ground_textures_can_be_switched_off() -> void:
	var settings := Settings.new()
	ok(settings.ground_detail, "an ab werk")
	settings.ground_detail = false
	settings.save_to("user://test_ground.cfg")
	var again := Settings.new()
	again.load_from("user://test_ground.cfg")
	ok(not again.ground_detail, "gespeichert")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ground.cfg"))
	var material := GroundMaterial.new()
	material.set_detail(false)
	eq(material.get_shader_parameter("detail"), false, "aus")
