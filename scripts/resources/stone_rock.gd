extends Gatherable
## Pedra da grama: minerada com a picareta. Como o ouro, é finita: quando acaba, some e libera a
## célula. Enquanto existe, ninguém anda nem constrói em cima.

const FRAME_SIZE := Vector2i(64, 64)
## Quanta pedra cada uma tem (sorteio entre estes valores).
const STONE_MIN := 10
const STONE_MAX := 30
const SHAKE_PIXELS := 3.0

## Desenho da pedra. Definir antes de entrar na cena.
var texture: Texture2D
## Pedra que ainda resta.
var stone := 0
var _extent := Vector2(16, 24)

@onready var _sprite: Sprite2D = $Sprite2D


func _init() -> void:
	resource_type = "stone"


func _ready() -> void:
	super()
	stone = randi_range(STONE_MIN, STONE_MAX)
	_sprite.texture = texture
	_sprite.flip_h = randf() < 0.5
	# Origem do nó na base do desenho, para o y_sort ordenar corretamente.
	var used := texture.get_image().get_region(Rect2i(Vector2i.ZERO, FRAME_SIZE)).get_used_rect()
	_sprite.offset = Vector2(0, FRAME_SIZE.y / 2.0 - (used.end.y - 6))
	_extent = Vector2(used.size.x / 2.0, used.size.y)
	_set_click_size(Vector2(maxf(used.size.x, 36.0), maxf(used.size.y, 32.0)))


func get_work_extent() -> Vector2:
	return Vector2(_extent.x - 4.0, _extent.y)


func can_harvest() -> bool:
	return stone > 0


## Tremida a cada batida da picareta.
func react_to_hit(from: Vector2) -> void:
	var push := SHAKE_PIXELS if from.x < position.x else -SHAKE_PIXELS
	var tween := _sprite.create_tween()
	tween.tween_property(_sprite, "position:x", push, 0.05)
	tween.tween_property(_sprite, "position:x", 0.0, 0.1)


func harvest(amount: int) -> int:
	var taken := mini(amount, stone)
	stone -= taken
	if taken > 0 and stone == 0:
		_remove_from_map()
	return taken
