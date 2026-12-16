extends Node
## O "vídeo" atrás do menu inicial: o próprio jogo rodando sozinho. Monta uma pequena vila, manda
## os aldeões coletarem e passeia com a câmera. Como é o jogo de verdade, acompanha as mudanças do
## mapa e não pesa na exportação. "Jogar" recarrega a cena, então nada daqui vai para a partida.

const BARRACKS := preload("res://data/buildings/barracks.tres")
const HOUSE := preload("res://data/buildings/house.tres")
const WARRIOR := preload("res://data/units/warrior.tres")
const EXTRA_HOUSES := 2
const WARRIORS := 3
## Até onde (px, da casa inicial) os aldeões vão buscar recursos.
const GATHER_RADIUS := 700.0
const ORDER_INTERVAL := 1.2  # segundos entre uma ordem e outra
const ZOOM := 1.25
## Pontos por onde a câmera passa, em volta da vila (px).
const CAMERA_TOUR := [Vector2(-420, -120), Vector2(120, -300), Vector2(440, 80), Vector2(-60, 280)]
const TOUR_SECONDS := 8.0  # de um ponto ao outro

var _build_manager: BuildManager
var _world: World
var _camera: GameCamera
var _gather: Callable
var _spawn_soldier: Callable
var _village := Vector2.ZERO


## `gather(recurso)` manda um aldeão coletar e `spawn_soldier(unidade, quartel)` cria um guerreiro.
func setup(build_manager: BuildManager, world: World, camera: GameCamera, gather: Callable,
		spawn_soldier: Callable) -> void:
	_build_manager = build_manager
	_world = world
	_camera = camera
	_gather = gather
	_spawn_soldier = spawn_soldier


func _ready() -> void:
	var center := _world.get_center_cell()
	_village = _world.cell_to_world(center)
	_build_village(center)
	_start_camera_tour()
	var timer := Timer.new()
	timer.wait_time = ORDER_INTERVAL
	timer.autostart = true
	timer.timeout.connect(_order_villager)
	add_child(timer)


func _build_village(center: Vector2i) -> void:
	for i in EXTRA_HOUSES:
		var cell: Variant = _find_room(center, HOUSE.footprint)
		if cell != null:
			_build_manager.place(HOUSE, cell)
			GameState.add_house()
	var spot: Variant = _find_room(center, BARRACKS.footprint)
	if spot != null:
		var barracks := _build_manager.place(BARRACKS, spot)
		for i in WARRIORS:
			_spawn_soldier.call(WARRIOR, barracks)


## O lugar livre mais perto do centro, com uma célula de folga em volta. `null` se não houver.
func _find_room(center: Vector2i, footprint: Vector2i) -> Variant:
	for radius in range(3, 10):
		for x in range(-radius, radius + 1):
			for y in range(-radius, radius + 1):
				var cell := center + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == radius and _is_room(cell, footprint):
					return cell
	return null


func _is_room(cell: Vector2i, footprint: Vector2i) -> bool:
	for x in range(-1, footprint.x + 1):
		for y in range(-1, footprint.y + 1):
			if not _world.is_cell_free(cell + Vector2i(x, y)):
				return false
	return true


func _order_villager() -> void:
	if GameState.available_villagers() <= 0:
		return
	var sources := get_tree().get_nodes_in_group(PhysicsLayers.GROUP_COLLECTIBLES).filter(
			func(source): return source.worker == null and source.can_be_targeted() \
					and source.position.distance_to(_village) <= GATHER_RADIUS)
	if not sources.is_empty():
		_gather.call(sources.pick_random())


func _start_camera_tour() -> void:
	_camera.zoom = Vector2(ZOOM, ZOOM)
	_camera.position = _village + CAMERA_TOUR[-1]
	_camera.reset_smoothing()
	var tour := create_tween().set_loops()
	for offset: Vector2 in CAMERA_TOUR:
		tour.tween_property(_camera, "position", _village + offset, TOUR_SECONDS) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
