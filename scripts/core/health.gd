extends Node2D
## Vida de uma unidade (componente: entra como nó filho). Desenha a barra só depois do primeiro dano.

signal died

const BAR_SIZE := Vector2(48, 6)
## Altura da barra em relação aos pés do dono.
const BAR_OFFSET := Vector2(-24, -92)
const BACK_COLOR := Color(0.1, 0.1, 0.1, 0.8)
const ALLY_COLOR := Color(0.35, 0.85, 0.35)
const ENEMY_COLOR := Color(0.9, 0.3, 0.25)

var max_health := 100
var current := 100
var color := ALLY_COLOR


func setup(health: int, bar_color: Color) -> void:
	max_health = health
	current = health
	color = bar_color


func damage(amount: int) -> void:
	if current <= 0:
		return
	current = maxi(current - amount, 0)
	queue_redraw()
	if current == 0:
		died.emit()


## Devolve vida, até o máximo. Quem já morreu não volta. (O healer vai usar isto também.)
func heal(amount: int) -> void:
	if current <= 0 or current >= max_health:
		return
	current = mini(current + amount, max_health)
	queue_redraw()


func _draw() -> void:
	if current >= max_health or current <= 0:
		return
	draw_rect(Rect2(BAR_OFFSET, BAR_SIZE).grow(1), BACK_COLOR)
	draw_rect(Rect2(BAR_OFFSET, Vector2(BAR_SIZE.x * current / max_health, BAR_SIZE.y)), color)
