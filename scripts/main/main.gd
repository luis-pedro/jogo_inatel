extends Node2D
## Cena principal: monta o mapa, a câmera, a construção e a interface.

## Quanto o mouse pode se mover (em px) entre apertar e soltar e ainda contar como clique.
## Acima disso é um arrasto: da câmera (botão esquerdo) ou do retângulo de seleção (direito).
const CLICK_DRAG_THRESHOLD := 8.0

## Cursor mostrado sobre cada recurso que dá para coletar: machado na árvore, picareta no ouro
## (também na pedra) e faca na ovelha. Sobre um inimigo, a espada.
const TOOL_CURSOR_TEXTURES := {
	"wood": preload("res://assets/Terrain/Resources/Tools/Tool_02.png"),
	"gold": preload("res://assets/Terrain/Resources/Tools/Tool_04.png"),
	"food": preload("res://assets/Terrain/Resources/Tools/Tool_03.png"),
	"stone": preload("res://assets/Terrain/Resources/Tools/Tool_04.png"),
	"attack": preload("res://assets/UI Elements/UI Elements/Icons/Icon_05.png"),
}
const TOOL_CURSOR_SIZE := 80
## O ícone da espada ocupa quase a imagem toda (as ferramentas, menos da metade), então é reduzido
## mais para ficar do mesmo tamanho na tela.
const ATTACK_CURSOR_SIZE := 36
const BOX_FILL := Color(1.0, 1.0, 1.0, 0.15)
const BOX_BORDER := Color(1.0, 1.0, 1.0, 0.9)
## Em grupo, cada guerreiro vai para um ponto em volta do clique: distância entre eles (px),
## quantos "passos" procurar em cada direção e o mínimo entre dois destinos.
const FORMATION_SPACING := Vector2(80, 60)
const FORMATION_REACH := 3
const FORMATION_MIN_DISTANCE := 55.0
## Marca o lugar para onde o guerreiro foi mandado.
const MOVE_MARKER_TEXTURE := preload("res://assets/UI Elements/UI Elements/Cursors/Cursor_04.png")

## Tipos de árvore sorteados ao criar o cenário (cada um com seu toco).
const TREE_TYPES := [
	preload("res://data/trees/tree1.tres"),
	preload("res://data/trees/tree2.tres"),
	preload("res://data/trees/tree3.tres"),
	preload("res://data/trees/tree4.tres"),
]

## Tipos de minério de ouro: 1 e 2 pequenos, 3 e 4 médios, 5 e 6 grandes.
const GOLD_TYPES := [
	preload("res://data/gold/gold1.tres"),
	preload("res://data/gold/gold2.tres"),
	preload("res://data/gold/gold3.tres"),
	preload("res://data/gold/gold4.tres"),
	preload("res://data/gold/gold5.tres"),
	preload("res://data/gold/gold6.tres"),
]

## O ouro nasce em poucos veios (grupos de minérios vizinhos), longe da casa e uns dos outros.
const GOLD_VEIN_COUNT := 2
const GOLD_PER_VEIN := Vector2i(3, 4)  # mín., máx.
const GOLD_CLEARING_RADIUS := 10.0
const GOLD_VEIN_SPACING := 10.0
## Distância (em células) em volta do ouro onde não nascem árvores, para dar acesso ao veio.
const GOLD_TREE_MARGIN := 1.5

## Carregado pelo caminho (e não pelo nome global `Flock`) para funcionar mesmo quando o editor
## aberto ainda não registrou a classe.
const FlockScript := preload("res://scripts/resources/flock.gd")
const SceneryScript := preload("res://scripts/world/scenery.gd")
const CloudsScript := preload("res://scripts/world/clouds.gd")
const TrainerScript := preload("res://scripts/buildings/trainer.gd")
const UnitData := preload("res://scripts/units/unit_data.gd")
const MenuScript := preload("res://scripts/ui/menu.gd")
const TitleDemoScript := preload("res://scripts/ui/title_demo.gd")
const STONE_SCENE := preload("res://scenes/resources/stone_rock.tscn")

## As ovelhas vivem em rebanhos, num pasto sem árvores em volta (ver `Flock`).
const FLOCK_COUNT := 3
const SHEEP_PER_FLOCK := Vector2i(3, 4)  # mín., máx.
const FLOCK_CLEARING_RADIUS := 7.0
const FLOCK_SPACING := 9.0
## Distância (em células) em volta do pasto onde não nascem árvores.
const PASTURE_TREE_MARGIN := 4.5

## Quantas árvores nascem no mapa e quão longe da casa inicial (em células) fica a clareira
## onde não nasce nenhuma, para o começo não ficar apertado.
const TREE_COUNT := 50
const START_CLEARING_RADIUS := 6.0

## Inimigo temporário, só para testar o combate (ver `enemy_warrior.gd`).
const ENEMY_SCENE := preload("res://scenes/units/enemy_warrior.tscn")
## Distância (em células) da casa inicial até ele.
const ENEMY_DISTANCE := Vector2(15.0, 20.0)  # mín., máx.
## Lugares em volta de um inimigo de onde um guerreiro consegue acertá-lo.
const ATTACK_SPOTS: Array[Vector2] = [
	Vector2(-64, 0), Vector2(64, 0), Vector2(-48, 40), Vector2(48, 40),
	Vector2(-48, -40), Vector2(48, -40), Vector2(0, 56), Vector2(0, -56),
]

@export var house_data: BuildingData
@export var pawn_scene: PackedScene
@export var tree_scene: PackedScene
@export var gold_scene: PackedScene
@export var sheep_scene: PackedScene

var _press_button := MOUSE_BUTTON_NONE  # botão apertado no mapa e ainda não solto
var _press_position := Vector2.ZERO  # na tela
var _press_world := Vector2.ZERO  # no mundo, para o retângulo não se mexer junto com a câmera
var _dragging := false
var _selection_box := Node2D.new()
var _tool_cursors := {}  # tipo de recurso -> Image
var _active_cursor := ""  # recurso sob o mouse ("" = cursor padrão)
var _selected_soldiers: Array[Node2D] = []
var _menu := MenuScript.new()

@onready var _world: World = $World
@onready var _camera: GameCamera = $Camera
@onready var _build_manager: BuildManager = $BuildManager
@onready var _entities: Node2D = $Entities
@onready var _hud: Hud = $Hud


func _ready() -> void:
	GameState.reset()
	for type in TOOL_CURSOR_TEXTURES:
		var image: Image = TOOL_CURSOR_TEXTURES[type].get_image()
		var size := ATTACK_CURSOR_SIZE if type == "attack" else TOOL_CURSOR_SIZE
		image.resize(size, size, Image.INTERPOLATE_NEAREST)
		_tool_cursors[type] = image
	_build_manager.building_completed.connect(_on_building_completed)
	_camera.set_world_limits(_world.get_world_rect())

	# Casa inicial no centro do mapa (a contagem dos 2 aldeões iniciais vem do GameState.reset()).
	var start_cell := _world.get_center_cell() - house_data.footprint / 2
	_build_manager.place(house_data, start_cell)
	var gold_cells := _spawn_gold()
	var flock_centers := _spawn_flocks(gold_cells)
	_spawn_trees(gold_cells, flock_centers)
	_spawn_test_enemy()
	_add_scenery()
	_add_clouds()
	_selection_box.draw.connect(_draw_selection_box)
	add_child(_selection_box)  # por último: fica acima de tudo no mundo
	_camera.position = _world.cell_to_world(_world.get_center_cell())
	_camera.reset_smoothing()

	_hud.build_requested.connect(_build_manager.start_placing)
	_hud.menu_opened.connect(_build_manager.stop_placing)
	_build_manager.placement_failed.connect(_hud.show_message)
	_build_manager.placing_changed.connect(
			func(is_placing: bool): _hud.set_placing(is_placing, _build_manager.can_rotate()))
	# Durante a construção o botão esquerdo posiciona o prédio, então não arrasta a câmera.
	# E um clique ou retângulo que estivesse no meio é abandonado.
	_build_manager.placing_changed.connect(func(is_placing: bool):
		_camera.left_drag_enabled = not is_placing
		_cancel_press())

	# Por último: o menu abre por cima de tudo e pausa o jogo já montado.
	_menu.opened.connect(_on_menu_opened)
	_menu.closed.connect(func(): _hud.visible = true)
	add_child(_menu)
	if _menu.is_title():
		_start_demo()


## Atrás do menu inicial o jogo roda sozinho: quem olha não manda em nada.
func _start_demo() -> void:
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	_camera.set_process(false)
	_camera.set_process_unhandled_input(false)
	var demo := TitleDemoScript.new()
	demo.setup(_build_manager, _world, _camera, _assign_gatherer, _spawn_soldier)
	add_child(demo)


## Larga o que estava no meio. Na tela inicial o painel do jogo também some.
func _on_menu_opened() -> void:
	_cancel_press()
	_build_manager.stop_placing()
	_hud.close_menus()
	_hud.visible = _menu.is_paused()
	_active_cursor = ""
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Input.set_custom_mouse_cursor(null)


func _process(_delta: float) -> void:
	_update_cursor()
	if _dragging and _press_button == MOUSE_BUTTON_RIGHT:
		_selection_box.queue_redraw()  # a câmera pode andar durante o arrasto


## O fim e o movimento do arrasto são vistos aqui, antes da interface: assim soltar o botão em
## cima de um menu ou do botão Construir não deixa o retângulo preso na tela.
func _input(event: InputEvent) -> void:
	if _press_button == MOUSE_BUTTON_NONE:
		return
	if event is InputEventMouseMotion:
		if event.position.distance_to(_press_position) > CLICK_DRAG_THRESHOLD:
			_dragging = true
	elif event is InputEventMouseButton and event.button_index == _press_button and not event.pressed:
		_finish_press(_screen_to_world(event.position))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("build_house"):  # tecla B
		_hud.toggle_build_menu()
	elif event.is_action_pressed("cancel_build"):  # Esc
		# Primeiro solta os guerreiros; sem nada para cancelar, pausa.
		if _selected_soldiers.is_empty():
			_menu.open_pause()
		else:
			_clear_selection()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		_menu.open_pause()
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_start_press(event)
	elif OS.is_debug_build() and event is InputEventKey and event.pressed and event.keycode == KEY_F2:
		# Atalho de teste: outro inimigo onde está o mouse.
		_spawn_enemy(_world.nearest_free_point(get_global_mouse_position()))
	elif OS.is_debug_build() and event is InputEventKey and event.pressed and event.keycode == KEY_F1:
		# Atalho de teste para ganhar recursos sem coletar.
		for type in GameState.resources:
			GameState.add_resource(type, 50)


## Troca o cursor pela ferramenta certa quando o mouse está sobre um recurso livre.
## Roda todo frame (e não só ao mover o mouse) porque a câmera pode se mover sob um mouse parado.
func _update_cursor() -> void:
	var hovered := ""
	# Não muda o cursor durante a construção nem quando o mouse está sobre a interface.
	if not _build_manager.is_placing() and get_viewport().gui_get_hovered_control() == null:
		var source := _find_gatherable_at(get_global_mouse_position())
		if _find_soldier_at(get_global_mouse_position()) != null:
			hovered = "clickable"
		elif _find_enemy_at(get_global_mouse_position()) != null:
			hovered = "attack"
		elif not _selected_soldiers.is_empty():
			pass  # com guerreiros selecionados, o mapa só serve para movê-los
		elif source != null and source.can_be_targeted() and source.worker == null:
			hovered = source.resource_type
		elif source == null and _find_trainer_at(get_global_mouse_position()) != null:
			hovered = "clickable"
	if hovered == _active_cursor:
		return
	_active_cursor = hovered
	# Mãozinha sobre um guerreiro (selecionar) ou um prédio que dá para abrir (quartel).
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hovered == "clickable" else Input.CURSOR_ARROW)
	# Imagem nula volta ao cursor padrão do sistema. O ponto ativo fica no centro da ferramenta.
	var cursor: Image = _tool_cursors.get(hovered)
	Input.set_custom_mouse_cursor(
		cursor,
		Input.CURSOR_ARROW,
		Vector2(cursor.get_size()) / 2.0 if cursor != null else Vector2.ZERO
	)


## Cada botão faz duas coisas, e só ao soltar dá para saber qual foi:
## esquerdo = clique (selecionar, mover, coletar) ou arrasto da câmera (ver `game_camera.gd`);
## direito = clique (soltar a seleção) ou retângulo de seleção.
## O BuildManager "consome" os cliques de construção, então eles não chegam aqui.
func _start_press(event: InputEventMouseButton) -> void:
	_cancel_press()
	_press_button = event.button_index
	_press_position = event.position
	_press_world = _screen_to_world(event.position)


func _finish_press(world_point: Vector2) -> void:
	var button := _press_button
	var was_dragging := _dragging
	_cancel_press()
	if button == MOUSE_BUTTON_RIGHT:
		if was_dragging:
			_select_in_rect(Rect2(_press_world, world_point - _press_world).abs())
		else:
			_clear_selection()
	elif not was_dragging:
		_on_world_clicked(world_point)


func _cancel_press() -> void:
	_press_button = MOUSE_BUTTON_NONE
	_dragging = false
	_selection_box.queue_redraw()


func _screen_to_world(point: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * point


func _draw_selection_box() -> void:
	if not _dragging or _press_button != MOUSE_BUTTON_RIGHT:
		return
	var rect := Rect2(_press_world, get_global_mouse_position() - _press_world).abs()
	_selection_box.draw_rect(rect, BOX_FILL)
	_selection_box.draw_rect(rect, BOX_BORDER, false, 2.0)


## Soma à seleção todo guerreiro que o retângulo toca. Um retângulo vazio não muda nada.
func _select_in_rect(rect: Rect2) -> void:
	for node in get_tree().get_nodes_in_group(PhysicsLayers.GROUP_SOLDIERS):
		var soldier := node as Node2D
		if not soldier in _selected_soldiers and rect.intersects(soldier.get_click_rect()):
			_hud.close_menus()
			_toggle_soldier(soldier)


## Clicar num guerreiro o soma à seleção (ou tira, se já estava). Enquanto houver algum
## selecionado, as ações dos aldeões (coletar, treinar, construir) ficam desligadas e qualquer
## outro clique no mapa move os selecionados.
func _on_world_clicked(world_point: Vector2) -> void:
	var soldier := _find_soldier_at(world_point)
	if soldier != null:
		_hud.close_menus()
		_toggle_soldier(soldier)
		return
	var enemy := _find_enemy_at(world_point)
	if enemy != null:
		_hud.close_menus()
		if _selected_soldiers.is_empty():
			_hud.show_message("Selecione guerreiros para atacar.")
		else:
			_command_attack(enemy)
		return
	if not _selected_soldiers.is_empty():
		_command_soldiers(world_point)
		return
	var source := _find_gatherable_at(world_point)
	if source != null and source.can_be_targeted():
		_hud.close_menus()
		_assign_gatherer(source)
		return
	var trainer := _find_trainer_at(world_point)
	if trainer != null:
		_hud.open_train_menu(trainer)
		return
	_hud.close_menus()


## O guerreiro sob o ponto (o mais à frente), ou `null`.
func _find_soldier_at(world_point: Vector2) -> Node2D:
	return _find_fighter_at(PhysicsLayers.GROUP_SOLDIERS, world_point)


func _find_enemy_at(world_point: Vector2) -> Node2D:
	return _find_fighter_at(PhysicsLayers.GROUP_ENEMIES, world_point)


func _find_fighter_at(group: StringName, world_point: Vector2) -> Node2D:
	var best: Node2D = null
	for node in get_tree().get_nodes_in_group(group):
		var fighter := node as Node2D
		if fighter.get_click_rect().has_point(world_point) \
				and (best == null or fighter.position.y > best.position.y):
			best = fighter
	return best


## Cada selecionado vai para o lugar livre mais perto dele em volta do inimigo.
func _command_attack(enemy: Node2D) -> void:
	var spots := ATTACK_SPOTS.map(func(offset: Vector2): return enemy.position + offset) \
			.filter(func(spot: Vector2): return _world.is_point_walkable(spot))
	var free := spots.duplicate()
	var anyone := false
	for soldier in _selected_soldiers:
		if free.is_empty():
			free = spots.duplicate()  # mais guerreiros que lugares: dividem
		free.sort_custom(func(a: Vector2, b: Vector2):
			return soldier.position.distance_squared_to(a) < soldier.position.distance_squared_to(b))
		for spot in free:
			if soldier.command_attack(enemy, spot):
				free.erase(spot)
				anyone = true
				break
	if not anyone:
		_hud.show_message("Não dá para chegar até lá.")


## Num lugar aberto e longe da casa inicial.
func _spawn_test_enemy() -> void:
	var house := _world.get_center_cell()
	var cells := _free_cells(func(cell: Vector2i):
		var distance := Vector2(cell - house).length()
		if distance < ENEMY_DISTANCE.x or distance > ENEMY_DISTANCE.y:
			return false
		for x in range(-1, 2):
			for y in range(-1, 2):
				if not _world.is_cell_free(cell + Vector2i(x, y)):
					return false
		return true)
	if not cells.is_empty():
		_spawn_enemy(_world.cell_to_center(cells.pick_random()))


func _spawn_enemy(point: Vector2) -> void:
	var enemy: Node2D = ENEMY_SCENE.instantiate()
	enemy.position = point
	enemy.setup(point, _world)
	var cell := _world.world_to_cell(point)
	_world.occupy_cell(cell)  # não dá para construir em cima dele
	enemy.died.connect(func(_unit: Node2D): _world.release_cell(cell))
	_entities.add_child(enemy)


func _on_soldier_died(soldier: Node2D) -> void:
	_selected_soldiers.erase(soldier)
	_hud.set_selection(_selected_soldiers.size())
	GameState.remove_soldier()


func _toggle_soldier(soldier: Node2D) -> void:
	var selected := not soldier in _selected_soldiers
	if selected:
		_selected_soldiers.append(soldier)
	else:
		_selected_soldiers.erase(soldier)
	soldier.set_selected(selected)
	_hud.set_selection(_selected_soldiers.size())


func _clear_selection() -> void:
	for soldier in _selected_soldiers:
		soldier.set_selected(false)
	_selected_soldiers.clear()
	_hud.set_selection(0)


## Manda cada selecionado para um ponto diferente em volta do clique, para não se empilharem.
func _command_soldiers(world_point: Vector2) -> void:
	var offsets := _formation_offsets()
	var taken: Array[Vector2] = []
	for soldier in _selected_soldiers:
		for offset in offsets:
			var spot := _world.nearest_free_point(world_point + offset)
			if taken.any(func(other: Vector2): return other.distance_to(spot) < FORMATION_MIN_DISTANCE):
				continue
			var destination: Variant = soldier.command_move(spot)
			if destination != null:
				taken.append(destination)
				_show_move_marker(destination)
				break
	if taken.is_empty():
		_hud.show_message("Não dá para chegar até lá.")


## Deslocamentos em volta do ponto clicado, do mais perto para o mais longe.
func _formation_offsets() -> Array[Vector2]:
	var offsets: Array[Vector2] = []
	for x in range(-FORMATION_REACH, FORMATION_REACH + 1):
		for y in range(-FORMATION_REACH, FORMATION_REACH + 1):
			offsets.append(Vector2(x, y) * FORMATION_SPACING)
	offsets.sort_custom(func(a: Vector2, b: Vector2): return a.length_squared() < b.length_squared())
	return offsets


## Moldura que encolhe e some no destino. Entra no mundo, abaixo das construções e unidades.
func _show_move_marker(point: Vector2) -> void:
	var marker := Sprite2D.new()
	marker.texture = MOVE_MARKER_TEXTURE
	marker.position = point
	marker.scale = Vector2(0.6, 0.6)
	_world.add_child(marker)
	var tween := marker.create_tween()
	tween.tween_property(marker, "scale", Vector2(0.3, 0.3), 0.4)
	tween.tween_property(marker, "modulate:a", 0.0, 0.2)
	tween.tween_callback(marker.queue_free)


## O quartel pronto sob o ponto (o mais à frente), ou `null`.
func _find_trainer_at(world_point: Vector2) -> TrainerScript:
	var best: Building = null
	for node in get_tree().get_nodes_in_group(PhysicsLayers.GROUP_BUILDINGS):
		var building := node as Building
		if building.has_node("Trainer") and building.get_click_rect().has_point(world_point) \
				and (best == null or building.position.y > best.position.y):
			best = building
	return best.get_node("Trainer") if best != null else null


## Pergunta à física o que está sob o ponto, olhando só a camada `collectibles`.
func _find_gatherable_at(world_point: Vector2) -> Gatherable:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = world_point
	query.collision_mask = PhysicsLayers.COLLECTIBLES
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var best: Gatherable = null
	# Sprites vizinhos se sobrepõem: vale o que está mais à frente (maior y), como no desenho.
	for hit in get_world_2d().direct_space_state.intersect_point(query, 8):
		var source := hit.collider as Gatherable
		# Um recurso removido ainda existe até o fim do frame; não conta como alvo.
		if source != null and not source.is_queued_for_deletion() \
				and (best == null or source.position.y > best.position.y):
			best = source
	return best


## Escolhe o aldeão disponível com o caminho mais curto até o recurso e manda trabalhar nele.
func _assign_gatherer(source: Gatherable) -> void:
	if source.worker != null:
		_hud.show_message("Já tem um aldeão trabalhando aí.")
		return
	if GameState.available_villagers() <= 0:
		_hud.show_message("Nenhum aldeão disponível.")
		return

	var task := Pawn.find_nearest_available(get_tree().get_nodes_in_group(PhysicsLayers.GROUP_UNITS),
			func(pawn: Pawn): return _world.find_path_to_adjacent(pawn.position, source.cell))
	if task.is_empty():
		_hud.show_message("Nenhum aldeão consegue chegar até lá.")
		return
	task.pawn.assign_gather(source, task.path)


## Enfeites do mapa (ver `scenery.gd`). Entram por último, nas células que sobraram.
func _add_scenery() -> void:
	var scenery := SceneryScript.new()
	_world.add_child(scenery)
	_world.move_child(scenery, 0)  # antes do chão: espuma e pedras ficam sob a ilha
	scenery.populate(_world, _entities, _spawn_stone)
	_build_manager.cells_claimed.connect(scenery.clear_cells)


## Nuvens acima de tudo no mundo, mas abaixo do fantasma de construção (`Overlay`).
func _add_clouds() -> void:
	var clouds := CloudsScript.new()
	add_child(clouds)
	move_child(clouds, $Overlay.get_index())
	clouds.populate(_world.get_world_rect())


## Cria os veios de ouro e devolve as células ocupadas.
func _spawn_gold() -> Array[Vector2i]:
	var occupied: Array[Vector2i] = []
	for center in _pick_group_centers(GOLD_VEIN_COUNT, GOLD_CLEARING_RADIUS, GOLD_VEIN_SPACING, []):
		for cell in _grow_vein(center, randi_range(GOLD_PER_VEIN.x, GOLD_PER_VEIN.y)):
			_spawn_gold_ore(cell)
			occupied.append(cell)
	return occupied


## Cria os rebanhos, longe dos veios de ouro, e devolve o centro de cada um.
func _spawn_flocks(gold_cells: Array[Vector2i]) -> Array[Vector2i]:
	var centers := _pick_group_centers(FLOCK_COUNT, FLOCK_CLEARING_RADIUS, FLOCK_SPACING, gold_cells)
	for center in centers:
		var flock := FlockScript.new()
		flock.setup(_world, center, randi_range(SHEEP_PER_FLOCK.x, SHEEP_PER_FLOCK.y), _spawn_sheep)
		add_child(flock)
		flock.populate()
	return centers


## Sorteia até `count` células livres para centros de grupos: a pelo menos `house_distance` da
## casa inicial, a `spacing` umas das outras e longe das células em `avoid`.
func _pick_group_centers(count: int, house_distance: float, spacing: float,
		avoid: Array[Vector2i]) -> Array[Vector2i]:
	var house := _world.get_center_cell()
	var candidates := _free_cells(func(cell: Vector2i):
		return Vector2(cell - house).length() >= house_distance and _is_away_from_border(cell) \
				and not avoid.any(func(other: Vector2i): return Vector2(cell - other).length() < spacing / 2.0))
	candidates.shuffle()
	var centers: Array[Vector2i] = []
	for cell in candidates:
		if centers.size() >= count:
			break
		if not centers.any(func(other: Vector2i): return Vector2(cell - other).length() < spacing):
			centers.append(cell)
	return centers


## Sorteia as células de um veio: cada minério novo encosta (inclusive na diagonal) num já
## escolhido, sem deixar nenhum sem um lado livre para o aldeão chegar.
func _grow_vein(start: Vector2i, size: int) -> Array[Vector2i]:
	var vein: Array[Vector2i] = [start]
	for attempt in 100:
		if vein.size() >= size:
			break
		var step := Vector2i(randi_range(-1, 1), randi_range(-1, 1))
		var cell: Vector2i = vein.pick_random() + step
		if cell in vein or not _world.is_cell_free(cell) or not _is_away_from_border(cell):
			continue
		var grown: Array[Vector2i] = vein.duplicate()
		grown.append(cell)
		if grown.all(func(stone: Vector2i): return _has_open_side(stone, grown)):
			vein = grown
	return vein


func _has_open_side(cell: Vector2i, vein: Array[Vector2i]) -> bool:
	return [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(
			func(side: Vector2i): return not (cell + side) in vein and _world.is_cell_free(cell + side))


func _is_away_from_border(cell: Vector2i) -> bool:
	return cell.x >= 3 and cell.y >= 3 and cell.x < World.MAP_SIZE.x - 3 and cell.y < World.MAP_SIZE.y - 3


## Células livres do mapa que passam em `filter`.
func _free_cells(filter: Callable) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in World.MAP_SIZE.x:
		for y in World.MAP_SIZE.y:
			var cell := Vector2i(x, y)
			if _world.is_cell_free(cell) and filter.call(cell):
				cells.append(cell)
	return cells


func _spawn_sheep(cell: Vector2i) -> Sheep:
	var sheep: Sheep = sheep_scene.instantiate()
	sheep.setup(_world)
	_add_resource_node(sheep, cell)
	return sheep


func _spawn_stone(cell: Vector2i, texture: Texture2D) -> void:
	var rock := STONE_SCENE.instantiate()
	rock.texture = texture
	_add_resource_node(rock, cell)


func _spawn_gold_ore(cell: Vector2i) -> void:
	var ore: GoldOre = gold_scene.instantiate()
	ore.data = GOLD_TYPES.pick_random()
	_add_resource_node(ore, cell)


## Espalha as árvores por células livres sorteadas, fora da clareira em volta da casa inicial
## sem encostar nos veios de ouro nem invadir os pastos.
func _spawn_trees(gold_cells: Array[Vector2i], flock_centers: Array[Vector2i]) -> void:
	var house := _world.get_center_cell()
	var candidates := _free_cells(func(cell: Vector2i):
		return Vector2(cell - house).length() >= START_CLEARING_RADIUS \
				and not gold_cells.any(func(gold: Vector2i): return Vector2(cell - gold).length() <= GOLD_TREE_MARGIN) \
				and not flock_centers.any(func(flock: Vector2i): return Vector2(cell - flock).length() <= PASTURE_TREE_MARGIN))
	candidates.shuffle()
	for i in mini(TREE_COUNT, candidates.size()):
		_spawn_tree(candidates[i])


func _spawn_tree(cell: Vector2i) -> void:
	var tree: WoodTree = tree_scene.instantiate()
	tree.data = TREE_TYPES.pick_random()
	_add_resource_node(tree, cell)


## Põe um recurso no mapa, ocupando a célula (animais não bloqueiam o caminho).
func _add_resource_node(source: Gatherable, cell: Vector2i) -> void:
	source.cell = cell
	# Base um pouco abaixo do centro da célula.
	source.position = _world.cell_to_center(cell) + Vector2(0, 20)
	source.removed.connect(_on_resource_removed)
	if source.blocks_movement():
		_world.block_cell(cell)
	else:
		_world.occupy_cell(cell)
	_entities.add_child(source)


## Recurso removido (toco arrancado, ouro ou carne esgotados): a célula volta a ficar livre.
func _on_resource_removed(source: Gatherable) -> void:
	if source.blocks_movement():
		_world.unblock_cell(source.cell)
	else:
		_world.release_cell(source.cell)


## Prédio pronto: a casa gera aldeões; o quartel passa a poder treinar.
func _on_building_completed(building: Building) -> void:
	if building.data.trains != null:
		var trainer := TrainerScript.new()
		trainer.name = "Trainer"
		trainer.setup(building, _world, _door_point(building))
		trainer.trained.connect(_spawn_soldier.bind(building))
		building.add_child(trainer)
	if building.data.is_house:
		_spawn_villagers(building)


## Ponto em frente à porta do prédio.
func _door_point(building: Building) -> Vector2:
	var size := Vector2(building.data.footprint * World.TILE_SIZE)
	var center := building.position + Vector2(size.x / 2.0, -size.y / 2.0)
	var direction := Vector2(building.data.door_directions[building.variant])
	# Ponto na borda da área ocupada, saindo da porta, mais uma folga.
	# A porta pode dar numa árvore ou em outra casa: nesse caso usa o espaço livre mais próximo.
	return _world.nearest_free_point(center + direction * (size / 2.0 + Vector2(36, 36)))


## A tropa recém-treinada sai pela porta e fica de guarda por ali.
func _spawn_soldier(unit: UnitData, building: Building) -> void:
	var soldier: Node2D = unit.scene.instantiate()
	soldier.position = building.get_entrance_point()
	soldier.setup(_door_point(building), _world)
	soldier.died.connect(_on_soldier_died)
	_entities.add_child(soldier)
	GameState.add_soldier()


## Os aldeões da casa aparecem parados em frente à porta (o lado depende da orientação).
func _spawn_villagers(building: Building) -> void:
	var door := _door_point(building)
	var direction := Vector2(building.data.door_directions[building.variant])
	var along_wall := Vector2(-direction.y, direction.x)
	for i in GameState.VILLAGERS_PER_HOUSE:
		var pawn: Pawn = pawn_scene.instantiate()
		pawn.position = _world.nearest_free_point(door + along_wall * (i - 0.5) * 56)
		pawn.setup(door, _world)
		_entities.add_child(pawn)
