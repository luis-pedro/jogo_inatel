extends SceneTree
## Gera `assets/custom/pawn_run_stone.png`: o aldeão carregando pedra, que o pack não tem. É a
## animação do ouro com a pepita pintada com as cores das pedras.
## Uso: godot --headless --path <pasta com um project.godot vazio> --script <este arquivo> -- <raiz do jogo>

## Amarelo vivo, que só existe na pepita: é por onde a pintura começa.
const SEED := Color8(233, 240, 68)
## Cor na pepita -> cor na pedra. O branco do brilho também existe fora dela, por isso só muda
## o que está ligado ao amarelo.
var _colors := {
	SEED: Color8(102, 157, 157),
	Color8(251, 255, 168): Color8(140, 195, 196),
	Color8(255, 255, 255): Color8(180, 215, 215),
	Color8(206, 165, 84): Color8(102, 157, 157),
	Color8(173, 160, 129): Color8(80, 106, 105),
	Color8(172, 122, 88): Color8(80, 106, 105),
}


func _init() -> void:
	var root: String = OS.get_cmdline_user_args()[0]
	var image := Image.load_from_file(root + "/assets/Units/Blue Units/Pawn/Pawn_Run Gold.png")
	image.convert(Image.FORMAT_RGBA8)
	var pending: Array[Vector2i] = []
	var found := {}
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).is_equal_approx(SEED):
				found[Vector2i(x, y)] = true
				pending.append(Vector2i(x, y))
	while not pending.is_empty():
		var pixel: Vector2i = pending.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := pixel + step
			if next.x < 0 or next.y < 0 or next.x >= image.get_width() or next.y >= image.get_height():
				continue
			if not found.has(next) and _colors.has(image.get_pixelv(next)):
				found[next] = true
				pending.append(next)
	for pixel: Vector2i in found:
		image.set_pixelv(pixel, _colors[image.get_pixelv(pixel)])
	image.save_png(root + "/assets/custom/pawn_run_stone.png")
	print("pixels pintados: ", found.size())
	quit()
