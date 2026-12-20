extends RefCounted
## erzeugte texturen für das gewehr: holz mit maserung und gebläuter stahl. keine dateien, kein urheberrecht.

const SIZE := 128

static var _wood: ImageTexture
static var _steel: ImageTexture


static func wood() -> ImageTexture:
	if _wood == null:
		var noise := FastNoiseLite.new()
		noise.seed = 7
		noise.frequency = 0.03
		var fine := FastNoiseLite.new()
		fine.seed = 11
		fine.frequency = 0.35
		var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		var light := Color(0.5, 0.31, 0.15)
		var dark := Color(0.27, 0.15, 0.07)
		for y in SIZE:
			for x in SIZE:
				# die maserung läuft in x-richtung: die ringe liegen quer dazu und werden vom rauschen verbogen
				var wave := sin((float(y) + noise.get_noise_2d(x * 0.35, y * 1.8) * 26.0) * 0.5)
				var tone := clampf(0.5 + 0.5 * wave, 0.0, 1.0)
				var color := light.lerp(dark, tone * 0.7)
				var speck := fine.get_noise_2d(x * 0.15, y * 2.5) * 0.06
				image.set_pixel(x, y, Color(color.r + speck, color.g + speck, color.b + speck * 0.6))
		image.generate_mipmaps()
		_wood = ImageTexture.create_from_image(image)
	return _wood


static func steel() -> ImageTexture:
	if _steel == null:
		var noise := FastNoiseLite.new()
		noise.seed = 3
		noise.frequency = 0.5
		var wear := FastNoiseLite.new()
		wear.seed = 5
		wear.frequency = 0.05
		var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		for y in SIZE:
			for x in SIZE:
				# gebürstet: feine streifen in x-richtung, dazu helle abriebstellen
				var streak := noise.get_noise_2d(x * 0.04, y * 3.0) * 0.05
				var rub := clampf(wear.get_noise_2d(x, y) - 0.25, 0.0, 1.0) * 0.35
				var base := 0.26 + streak + rub
				image.set_pixel(x, y, Color(base, base + 0.012, base + 0.04))
		image.generate_mipmaps()
		_steel = ImageTexture.create_from_image(image)
	return _steel
