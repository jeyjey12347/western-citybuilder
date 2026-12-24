extends ShaderMaterial
## der boden im ganzen tal: texturen je sorte (fotos, waldboden gemalt), gemischt nach den gewichten aus LandPaint.cover.
## die bilder liegen in assets/ground (tools/boden_fotos.py, tools/boden_texturen.py). wer sie tauscht,
## behält namen, größe und aufbau: <name>.png farbe, <name>_relief.png r, g = normale (x, z), b = höhe.
## die farbe im spiel kommt aus LandPaint, vom bild zählt nur die abweichung von seinem mittel.

const LandPaint = preload("res://world/land_paint.gd")

const LAYERS: Array[String] = ["grass", "dry", "forest", "gravel", "scree", "rock", "snow"]
## kantenlänge einer kachel in metern. muss 512 glatt teilen: der nullpunkt springt in solchen schritten.
const TILES: Array[float] = [4.0, 4.0, 4.0, 2.0, 4.0, 8.0, 8.0]
## große muster: fels und schnee aus der ferne (zweimal), flecken im gras (zweimal)
const WIDE: Array[float] = [64.0, 256.0, 32.0, 128.0]

const CODE := """
shader_type spatial;

uniform sampler2DArray colors : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray reliefs : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D spots : filter_linear_mipmap, repeat_enable;
uniform vec3 means[7];
uniform float tiles[7];
uniform vec4 wide;
uniform vec3 stony : source_color;
uniform vec3 forest : source_color;
uniform vec3 rock : source_color;
uniform vec3 snow : source_color;
uniform vec3 gravel : source_color;
uniform bool detail = true;
global uniform float snow_cover;
global uniform float ground_wet;

varying vec3 place;
varying vec3 up;
varying vec4 cover;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
	cover = CUSTOM0;
}

// eine fläche, von einer seite aufgelegt: abweichung vom mittel, normale und höhe
void lay(int kind, vec2 uv, vec2 dx, vec2 dy, out vec3 color, out vec3 relief) {
	color = min(textureGrad(colors, vec3(uv, float(kind)), dx, dy).rgb / means[kind], vec3(2.6));
	relief = textureGrad(reliefs, vec3(uv, float(kind)), dx, dy).rgb;
	relief.xy = relief.xy * 2.0 - 1.0;
}

// eine sorte an diesem punkt. steile wände bekommen das bild von den zwei seiten, die am besten passen.
void sample_kind(int kind, float size, vec3 at, vec3 dx, vec3 dy, vec3 n, out vec3 color, out vec3 bump, out float height) {
	vec3 relief;
	vec3 weight = pow(abs(n), vec3(6.0));
	if (kind < 4) {
		weight = vec3(0.0, 1.0, 0.0);
	}
	float least = min(weight.x, min(weight.y, weight.z));
	weight = max(weight - least, 0.0);
	weight /= weight.x + weight.y + weight.z;
	color = vec3(0.0);
	bump = vec3(0.0);
	height = 0.0;
	if (weight.y > 0.02) {
		vec3 c;
		lay(kind, at.xz / size, dx.xz / size, dy.xz / size, c, relief);
		color += c * weight.y;
		bump += vec3(relief.x, 0.0, relief.y) * weight.y;
		height += relief.z * weight.y;
	}
	if (weight.x > 0.02) {
		vec3 c;
		lay(kind, vec2(at.z, -at.y) / size, vec2(dx.z, -dx.y) / size, vec2(dy.z, -dy.y) / size, c, relief);
		color += c * weight.x;
		bump += vec3(0.0, -relief.y, relief.x) * weight.x;
		height += relief.z * weight.x;
	}
	if (weight.z > 0.02) {
		vec3 c;
		lay(kind, vec2(at.x, -at.y) / size, vec2(dx.x, -dx.y) / size, vec2(dy.x, -dy.y) / size, c, relief);
		color += c * weight.z;
		bump += vec3(relief.x, -relief.y, 0.0) * weight.z;
		height += relief.z * weight.z;
	}
}

// nah, mittel, fern: fels und schnee behalten ihr muster bis zum horizont, alles andere wird glatt.
void kind_at(int kind, float gap, vec3 at, vec3 dx, vec3 dy, vec3 n, out vec3 color, out vec3 bump, out float height) {
	float small = tiles[kind];
	if (kind < 5) {
		float fade = 1.0 - smoothstep(60.0, 220.0, gap);
		color = vec3(1.0);
		bump = vec3(0.0);
		height = 0.5;
		if (fade > 0.0) {
			vec3 c; vec3 b; float h;
			sample_kind(kind, small, at, dx, dy, n, c, b, h);
			color = mix(color, c, fade);
			bump = b * fade;
			height = mix(height, h, fade);
		}
		return;
	}
	bool close = gap < 400.0;
	float blend = close ? smoothstep(30.0, 300.0, gap) : smoothstep(900.0, 3500.0, gap);
	float first = close ? small : wide.x;
	float second = close ? wide.x : wide.y;
	color = vec3(0.0);
	bump = vec3(0.0);
	height = 0.0;
	if (blend < 1.0) {
		vec3 c; vec3 b; float h;
		sample_kind(kind, first, at, dx, dy, n, c, b, h);
		color += c * (1.0 - blend);
		bump += b * (1.0 - blend);
		height += h * (1.0 - blend);
	}
	if (blend > 0.0) {
		vec3 c; vec3 b; float h;
		sample_kind(kind, second, at, dx, dy, n, c, b, h);
		color += c * blend;
		bump += b * blend;
		height += h * blend;
	}
}

void fragment() {
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
	vec3 normal_up = normalize(up);
	// gefallener schnee: nicht an steilen wänden, nicht im bach
	float holds = smoothstep(0.5, 0.75, normal_up.y) * smoothstep(-0.6, -0.42, place.y);
	float soaked = ground_wet * (1.0 - snow_cover);
	if (!detail) {
		vec3 flat_color = mix(tint, stony, COLOR.a);
		flat_color = mix(flat_color, forest, cover.r);
		flat_color = mix(flat_color, rock, cover.g);
		flat_color = mix(flat_color, snow, cover.b);
		flat_color = mix(flat_color, gravel, cover.a) * (1.0 - 0.3 * soaked);
		ALBEDO = mix(flat_color, snow, snow_cover * holds);
	} else {
		vec3 n = normal_up;
		vec3 dx = dFdx(place);
		vec3 dy = dFdy(place);
		float gap = length(VERTEX);
		float spot = textureGrad(spots, place.xz / wide.z, dx.xz / wide.z, dy.xz / wide.z).r - 0.5;
		float field = textureGrad(spots, place.zx / wide.w, dx.zx / wide.w, dy.zx / wide.w).r - 0.5;
		float rough = spot + field;
		// die grenzen laufen unregelmäßig statt entlang der eckpunkte
		vec4 edge = clamp((cover - 0.5) * 1.5 + 0.5 + rough * 0.7 * smoothstep(0.0, 0.25, cover) * smoothstep(1.0, 0.75, cover), 0.0, 1.0);
		// geröll liegt am fuß der felsen
		float loose = smoothstep(0.02, 0.35, cover.g);
		float weight[7];
		// erst flecken, dann eine geschlossene decke
		float lying = clamp(snow_cover * 2.2 - 0.6 + rough * 1.3, 0.0, 1.0) * smoothstep(0.0, 0.1, snow_cover) * holds;
		weight[6] = max(lying, edge.b * (1.0 - edge.a));
		float left = 1.0 - weight[6];
		weight[3] = edge.a * left;
		left -= weight[3];
		weight[5] = edge.g * left;
		left -= weight[5];
		weight[2] = edge.r * left;
		left -= weight[2];
		weight[4] = clamp(loose + rough * 0.8 * smoothstep(0.0, 0.3, loose) * smoothstep(1.0, 0.7, loose), 0.0, 1.0);
		// auf dem steinigen hang nur flecken, dazwischen dürres gras
		weight[4] = max(weight[4], smoothstep(0.02, 0.3, rough) * COLOR.a) * left;
		left -= weight[4];
		float withered = clamp(smoothstep(0.62, 1.12, tint.r / max(tint.g, 0.001)) + rough * 0.6 + COLOR.a, 0.0, 1.0);
		weight[0] = left * (1.0 - withered);
		weight[1] = left * withered;

		// nur die zwei stärksten zeichnen; die dritte wird abgezogen, damit beim wechsel nichts springt
		int a = 0;
		int b = 1;
		if (weight[1] > weight[0]) {
			a = 1;
			b = 0;
		}
		float third = 0.0;
		for (int i = 2; i < 7; i++) {
			if (weight[i] > weight[a]) {
				third = weight[b];
				b = a;
				a = i;
			} else if (weight[i] > weight[b]) {
				third = weight[b];
				b = i;
			} else {
				third = max(third, weight[i]);
			}
		}
		float share = (weight[b] - third) / max(weight[a] + weight[b] - 2.0 * third, 0.0001);

		vec3 base[7];
		base[0] = tint;
		base[1] = mix(tint, stony * vec3(1.12, 1.1, 0.95), COLOR.a * 0.7);
		base[2] = forest;
		base[3] = gravel;
		base[4] = mix(stony, rock, clamp(cover.g * 2.0, 0.0, 1.0));
		base[5] = rock;
		base[6] = snow;

		vec3 color; vec3 bump; float height;
		kind_at(a, gap, place, dx, dy, n, color, bump, height);
		color *= base[a];
		if (share > 0.01) {
			vec3 color_b; vec3 bump_b; float height_b;
			kind_at(b, gap, place, dx, dy, n, color_b, bump_b, height_b);
			// das höhere liegt oben: steine schauen aus dem gras
			float over = smoothstep(-0.22, 0.22, (height_b - height) * 0.6 * smoothstep(0.0, 0.15, share) + (share - 0.5) * 1.2);
			over *= smoothstep(0.01, 0.06, share);
			color = mix(color, color_b * base[b], over);
			bump = mix(bump, bump_b, over);
		}
		color *= 1.0 + spot * 0.22 + field * 0.3;
		// nasser boden ist dunkler und glänzt ein wenig
		float damp = soaked * (1.0 - weight[6]);
		color *= 1.0 - 0.32 * damp;
		ROUGHNESS = 1.0 - 0.35 * damp;
		ALBEDO = clamp(color, 0.0, 1.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bump), 0.0)).xyz);
	}
}
"""

## die bilder werden einmal geladen und von allen geteilt
static var _shared := {}


func _init() -> void:
	shader = Shader.new()
	shader.code = CODE
	if _shared.is_empty():
		_shared = _load()
	for name: String in _shared:
		set_shader_parameter(name, _shared[name])
	set_shader_parameter("tiles", PackedFloat32Array(TILES))
	set_shader_parameter("wide", Vector4(WIDE[0], WIDE[1], WIDE[2], WIDE[3]))
	set_shader_parameter("stony", LandPaint.STONY)
	set_shader_parameter("forest", LandPaint.FOREST)
	set_shader_parameter("rock", LandPaint.ROCK)
	set_shader_parameter("snow", LandPaint.SNOW)
	set_shader_parameter("gravel", LandPaint.GRAVEL)
	set_detail(true)


## aus: nur farben, wie vor den texturen (für schwache grafikkarten und zum vergleichen).
func set_detail(on: bool) -> void:
	set_shader_parameter("detail", on)


static func _load() -> Dictionary:
	var colors: Array[Image] = []
	var reliefs: Array[Image] = []
	var means := PackedVector3Array()
	for name in LAYERS:
		var color: Image = (load("res://assets/ground/%s.png" % name) as Texture2D).get_image()
		colors.append(color)
		reliefs.append((load("res://assets/ground/%s_relief.png" % name) as Texture2D).get_image())
		means.append(_mean(color))
	var color_layers := Texture2DArray.new()
	color_layers.create_from_images(colors)
	var relief_layers := Texture2DArray.new()
	relief_layers.create_from_images(reliefs)
	var noise := FastNoiseLite.new()
	noise.seed = 1865
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var spots := noise.get_seamless_image(256, 256)
	spots.generate_mipmaps()
	return {"colors": color_layers, "reliefs": relief_layers, "means": means, "spots": ImageTexture.create_from_image(spots)}


## mittlere farbe in linearem licht, damit der boden so hell bleibt, wie LandPaint ihn haben will.
static func _mean(source: Image) -> Vector3:
	var image: Image = source.duplicate()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.resize(32, 32, Image.INTERPOLATE_TRILINEAR)
	var sum := Vector3.ZERO
	for y in 32:
		for x in 32:
			var color := image.get_pixel(x, y).srgb_to_linear()
			sum += Vector3(color.r, color.g, color.b)
	return sum / 1024.0


## netz mit gewichten je eckpunkt.
static func mesh(vertices: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, covers: PackedByteArray, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_CUSTOM0] = covers
	arrays[Mesh.ARRAY_INDEX] = indices
	return from_arrays(arrays)


static func from_arrays(arrays: Array) -> ArrayMesh:
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return result


static func put(covers: PackedByteArray, i: int, cover: Color) -> void:
	covers.encode_u32(i * 4, cover.to_abgr32())
