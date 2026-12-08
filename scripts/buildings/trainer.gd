extends Node
## Componente que dá a um prédio a capacidade de transformar aldeões em tropas. É adicionado como
## filho do `Building` quando ele fica pronto.
##
## Pedir um guerreiro manda o aldeão livre mais próximo até a porta. Ele entra, é treinado (um de
## cada vez) e sai como guerreiro.

signal trained(unit: UnitData)

const UnitData := preload("res://scripts/units/unit_data.gd")
const QUEUE_LIMIT := 5

var unit: UnitData
var title := ""
## Aldeões a caminho deste quartel.
var incoming := 0
## Aldeões já dentro, esperando ou em treino.
var queued := 0
## De 0 a 1, para o primeiro da fila.
var progress := 0.0

var _world: World
var _building: Building
## Ponto livre em frente à porta, até onde o caminho é calculado.
var _door := Vector2.ZERO
var _bar: ProgressBar


## Chamar antes de entrar na árvore, com o prédio que vai treinar.
func setup(building: Building, world: World, door: Vector2) -> void:
	_building = building
	_world = world
	_door = door
	unit = building.data.trains
	title = building.data.display_name
	_bar = building.create_progress_bar()
	# Desce a barra até o telhado: a imagem do quartel tem uma sobra transparente em cima.
	_bar.position.y += building.data.textures[building.variant].get_image().get_used_rect().position.y
	_bar.visible = false


## Paga e chama um aldeão. Retorna "" se deu certo, ou o motivo para mostrar ao jogador.
func enqueue() -> String:
	if incoming + queued >= QUEUE_LIMIT:
		return "A fila de treino está cheia."
	if not GameState.can_afford(unit.cost):
		return "Recursos insuficientes."
	if GameState.available_villagers() <= 0:
		return "Nenhum aldeão disponível."
	if GameState.recruitable_villagers() <= 0:
		return "Pelo menos um aldeão precisa continuar no reino."
	var task := Pawn.find_nearest_available(get_tree().get_nodes_in_group(PhysicsLayers.GROUP_UNITS),
			func(pawn: Pawn): return _world.find_path(pawn.position, _door))
	if task.is_empty():
		return "Nenhum aldeão consegue chegar até o quartel."
	GameState.spend(unit.cost)
	GameState.start_recruit()
	incoming += 1
	var path: PackedVector2Array = task.path
	path.append(_building.get_entrance_point())
	task.pawn.assign_enlist(self, path)
	return ""


## Um aldeão a caminho entrou pela porta.
func receive_recruit() -> void:
	incoming -= 1
	queued += 1
	_bar.visible = true


func _process(delta: float) -> void:
	if queued == 0:
		return
	progress += delta / unit.train_time
	if progress >= 1.0:
		progress = 0.0
		queued -= 1
		_bar.visible = queued > 0
		trained.emit(unit)
	_bar.value = progress
