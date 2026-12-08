extends Node2D
## Nuvens que atravessam o mapa devagar, da esquerda para a direita. São só visuais: ficam por
## cima de tudo no mundo, meio transparentes para não esconder o que está acontecendo embaixo.

const TEXTURES := [
	preload("res://assets/Terrain/Decorations/Clouds/Clouds_01.png"),
	preload("res://assets/Terrain/Decorations/Clouds/Clouds_02.png"),
	preload("res://assets/Terrain/Decorations/Clouds/Clouds_03.png"),
	preload("res://assets/Terrain/Decorations/Clouds/Clouds_04.png"),
	preload("res://assets/Terrain/Decorations/Clouds/Clouds_05.png"),
	preload("res://assets/Terrain/Decorations/Clouds/Clouds_06.png"),
	preload("res://assets/Terrain/Decorations/Clouds/Clouds_07.png"),
	preload("res://assets/Terrain/Decorations/Clouds/Clouds_08.png"),
]

const COUNT := 10
## 0 = invisível, 1 = sólida.
const OPACITY := 0.6
const SPEED := Vector2(10.0, 24.0)  # px por segundo (mín., máx.)
## Quanto além do mapa (px) a nuvem vai antes de voltar ao começo. Folga grande para ela não
## sumir à vista do jogador, mesmo com o zoom afastado.
const MARGIN := 1100.0

var _area := Rect2()
var _speeds: Array[float] = []


## Distribui as nuvens sobre `world_rect`. Cada uma ocupa sua faixa de altura, para não se
## amontoarem.
func populate(world_rect: Rect2i) -> void:
	_area = Rect2(world_rect).grow_individual(MARGIN, 0, MARGIN, 0)
	var bands := range(COUNT)
	bands.shuffle()
	for i in COUNT:
		var cloud := Sprite2D.new()
		cloud.texture = TEXTURES[i % TEXTURES.size()]  # rodízio: todos os formatos aparecem
		cloud.flip_h = randf() < 0.5
		cloud.modulate.a = OPACITY
		# Espalhadas ao longo do caminho desde o começo da partida.
		cloud.position = Vector2(
				_area.position.x + _area.size.x * (i + randf()) / COUNT,
				_area.position.y + _area.size.y * (bands[i] + randf()) / COUNT)
		add_child(cloud)
		_speeds.append(randf_range(SPEED.x, SPEED.y))


func _process(delta: float) -> void:
	for i in get_child_count():
		var cloud := get_child(i) as Sprite2D
		cloud.position.x += _speeds[i] * delta
		if cloud.position.x > _area.end.x:
			cloud.position.x = _area.position.x
