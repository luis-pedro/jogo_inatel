extends SceneTree
## Gera `assets/custom/heal_effect_no_ring.png`: o brilho de cura do Monk sem o círculo do chão,
## que dá a ideia de que alguém está curando. Sobram as cruzes e os riscos subindo.
## Uso: godot --headless --path <pasta com um project.godot vazio> --script <este arquivo> -- <raiz do jogo>

const FRAME := 192
## Desenhos (grupos de pixels ligados) mais largos que isto, ou que descem abaixo da linha do chão,
## são pedaços do círculo.
const MAX_WIDTH := 14
const GROUND_Y := 126
## Dos riscos grudados no círculo, aproveita a parte de cima e do meio do quadro.
const KEEP_ABOVE_Y := 112
const KEEP_HALF_WIDTH := 30


func _init() -> void:
	var root: String = OS.get_cmdline_user_args()[0]
	var image := Image.load_from_file(root + "/assets/Units/Blue Units/Monk/Heal_Effect.png")
	image.convert(Image.FORMAT_RGBA8)
	var seen := {}
	for y in image.get_height():
		for x in image.get_width():
			var start := Vector2i(x, y)
			if seen.has(start) or image.get_pixelv(start).a == 0.0:
				continue
			var shape := _shape(image, start, seen)
			var area := Rect2i(start, Vector2i.ONE)
			for pixel in shape:
				area = area.expand(pixel)
			if area.size.x > MAX_WIDTH or area.end.y > GROUND_Y:
				for pixel in shape:
					if pixel.y >= KEEP_ABOVE_Y or absi(pixel.x % FRAME - FRAME / 2) >= KEEP_HALF_WIDTH:
						image.set_pixelv(pixel, Color(0, 0, 0, 0))
	image.save_png(root + "/assets/custom/heal_effect_no_ring.png")
	var preview := Image.create(image.get_width(), FRAME, false, Image.FORMAT_RGBA8)
	preview.fill(Color(0.6, 0.72, 0.31))
	preview.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	preview.save_png("res://preview.png")
	quit()


## Pixels ligados a `start` (inclusive na diagonal), sem passar de um quadro para outro.
func _shape(image: Image, start: Vector2i, seen: Dictionary) -> Array[Vector2i]:
	var shape: Array[Vector2i] = []
	var pending: Array[Vector2i] = [start]
	seen[start] = true
	while not pending.is_empty():
		var pixel: Vector2i = pending.pop_back()
		shape.append(pixel)
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var next := pixel + Vector2i(dx, dy)
				if next.x < 0 or next.y < 0 or next.x >= image.get_width() or next.y >= image.get_height():
					continue
				if next.x / FRAME != start.x / FRAME or seen.has(next) or image.get_pixelv(next).a == 0.0:
					continue
				seen[next] = true
				pending.append(next)
	return shape
