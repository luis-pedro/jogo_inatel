extends Node2D
## Cenário do mapa: espuma na beira da ilha, pedras e um patinho na água, arbustos na grama.
## Também sorteia onde ficam as pedras da grama, mas quem as cria é o `main.gd`: elas são um
## recurso (ver `stone_rock.gd`). Tudo que este nó desenha é só enfeite.
##
## Este nó fica dentro do `World`, antes do `Ground`: o que é filho dele aparece acima da água e
## abaixo da ilha. Os enfeites da grama vão para o nó com y_sort, para os aldeões passarem na
## frente ou atrás deles.

const FOAM_TEXTURE := preload("res://assets/Terrain/Tileset/Water Foam.png")
const DUCK_TEXTURE := preload("res://assets/Terrain/Decorations/Rubber Duck/Rubber duck.png")
const WATER_ROCK_TEXTURES := [
	preload("res://assets/Terrain/Decorations/Rocks in the Water/Water Rocks_01.png"),
	preload("res://assets/Terrain/Decorations/Rocks in the Water/Water Rocks_02.png"),
	preload("res://assets/Terrain/Decorations/Rocks in the Water/Water Rocks_03.png"),
	preload("res://assets/Terrain/Decorations/Rocks in the Water/Water Rocks_04.png"),
]
const BUSH_TEXTURES := [
	preload("res://assets/Terrain/Decorations/Bushes/Bushe1.png"),
	preload("res://assets/Terrain/Decorations/Bushes/Bushe2.png"),
	preload("res://assets/Terrain/Decorations/Bushes/Bushe3.png"),
	preload("res://assets/Terrain/Decorations/Bushes/Bushe4.png"),
]
const ROCK_TEXTURES := [
	preload("res://assets/Terrain/Decorations/Rocks/Rock1.png"),
	preload("res://assets/Terrain/Decorations/Rocks/Rock2.png"),
	preload("res://assets/Terrain/Decorations/Rocks/Rock3.png"),
	preload("res://assets/Terrain/Decorations/Rocks/Rock4.png"),
]

const FOAM_FRAME_SIZE := Vector2i(192, 192)
const BUSH_FRAME_SIZE := Vector2i(128, 128)
const ROCK_FRAME_SIZE := Vector2i(64, 64)
const DUCK_FRAME_SIZE := Vector2i(32, 32)

const BUSH_COUNT := 24
const ROCK_COUNT := 30
const WATER_ROCK_COUNT := 18
## Distância mínima (em células) entre dois enfeites da grama, para não se amontoarem.
const LAND_SPACING := 2.0
## Clareira (em células) em volta do centro do mapa, onde começa a casa.
const START_CLEARING_RADIUS := 3.0
## Faixa de água (px a partir da ilha) onde ficam as pedras, e distância mínima entre elas.
const WATER_RING := Vector2(48.0, 200.0)
const WATER_ROCK_SPACING := 150.0
## Quanto o patinho nada para cada lado (px) e quanto leva (s).
const DUCK_SWIM_DISTANCE := 220.0
const DUCK_SWIM_SECONDS := 9.0

var _world: World
var _land: Dictionary = {}  # Vector2i -> enfeite naquela célula
var _stone_cells: Array[Vector2i] = []


## Cria tudo. Chamar depois de colocar casa e recursos, para a grama só enfeitar onde sobrou.
## `spawn_stone(cell, texture)` cria a pedra e ocupa a célula.
func populate(world: World, entities: Node2D, spawn_stone: Callable) -> void:
	_world = world
	_add_foam()
	_add_water_rocks()
	_add_duck()
	# Pedras primeiro: precisam de mais espaço em volta que os arbustos.
	_scatter_stones(spawn_stone)
	_scatter_bushes(entities)


## Algo foi construído nestas células: os arbustos delas somem.
func clear_cells(cells: Array[Vector2i]) -> void:
	for cell in cells:
		if _land.has(cell):
			_land[cell].queue_free()
			_land.erase(cell)


## Uma espuma por tile da borda. O frame é bem maior que o tile, então só a franja aparece em
## volta da ilha. Todas começam juntas, para as ondas se emendarem.
func _add_foam() -> void:
	var frames := _make_frames(FOAM_TEXTURE, FOAM_FRAME_SIZE, 10.0)
	for x in World.MAP_SIZE.x:
		for y in World.MAP_SIZE.y:
			if _world.is_buildable(Vector2i(x, y)):
				continue  # só o anel de fora
			var foam := _make_sprite(frames)
			foam.position = _world.cell_to_center(Vector2i(x, y))
			add_child(foam)


func _add_water_rocks() -> void:
	var island := Rect2(Vector2.ZERO, Vector2(World.MAP_SIZE * World.TILE_SIZE))
	var outer := island.grow(WATER_RING.y)
	var inner := island.grow(WATER_RING.x)
	var placed: Array[Vector2] = []
	for attempt in 600:
		if placed.size() >= WATER_ROCK_COUNT:
			break
		var point := Vector2(randf_range(outer.position.x, outer.end.x),
				randf_range(outer.position.y, outer.end.y))
		if inner.has_point(point) \
				or placed.any(func(other: Vector2): return point.distance_to(other) < WATER_ROCK_SPACING):
			continue
		# Em rodízio (as posições já são sorteadas), para todos os tipos aparecerem.
		var texture: Texture2D = WATER_ROCK_TEXTURES[placed.size() % WATER_ROCK_TEXTURES.size()]
		placed.append(point)
		var rock := _make_sprite(_make_frames(texture, ROCK_FRAME_SIZE, 8.0))
		rock.position = point
		add_child(rock)
		rock.frame = randi() % rock.sprite_frames.get_frame_count("default")


## Um patinho de borracha que nada de um lado para o outro abaixo da ilha.
func _add_duck() -> void:
	var duck := _make_sprite(_make_frames(DUCK_TEXTURE, DUCK_FRAME_SIZE, 4.0))
	var island_size := Vector2(World.MAP_SIZE * World.TILE_SIZE)
	var start := Vector2(island_size.x * randf_range(0.3, 0.6), island_size.y + 110.0)
	duck.position = start
	duck.scale = Vector2(1.5, 1.5)
	add_child(duck)
	# O tween é do próprio patinho, então para junto com ele.
	var swim := duck.create_tween().set_loops()
	# O desenho olha para a esquerda: espelha quando nada para a direita.
	swim.tween_callback(func(): duck.flip_h = true)
	swim.tween_property(duck, "position:x", start.x + DUCK_SWIM_DISTANCE, DUCK_SWIM_SECONDS)
	swim.tween_callback(func(): duck.flip_h = false)
	swim.tween_property(duck, "position:x", start.x, DUCK_SWIM_SECONDS)


func _scatter_stones(spawn_stone: Callable) -> void:
	for cell in _shuffled_free_cells():
		if _stone_cells.size() >= ROCK_COUNT:
			break
		if _is_crowded(cell) or not _has_free_ring(cell):
			continue
		# Em rodízio, para os quatro desenhos aparecerem.
		spawn_stone.call(cell, ROCK_TEXTURES[_stone_cells.size() % ROCK_TEXTURES.size()])
		_stone_cells.append(cell)


func _scatter_bushes(entities: Node2D) -> void:
	var added := 0
	for cell in _shuffled_free_cells():
		if added >= BUSH_COUNT:
			break
		if _is_crowded(cell):
			continue
		var texture: Texture2D = BUSH_TEXTURES[added % BUSH_TEXTURES.size()]  # rodízio entre os tipos
		var item := _make_sprite(_make_frames(texture, BUSH_FRAME_SIZE, 8.0))
		# A origem do nó fica na base do desenho, para o y_sort ordenar corretamente.
		var base := texture.get_image().get_region(Rect2i(Vector2i.ZERO, BUSH_FRAME_SIZE)).get_used_rect().end.y - 6
		item.offset = Vector2(0, BUSH_FRAME_SIZE.y / 2.0 - base)
		item.position = _world.cell_to_center(cell) + Vector2(randf_range(-14, 14), randf_range(0, 24))
		item.flip_h = randf() < 0.5
		entities.add_child(item)
		item.frame = randi() % item.sprite_frames.get_frame_count("default")
		_land[cell] = item
		added += 1


func _shuffled_free_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var center := _world.get_center_cell()
	for x in World.MAP_SIZE.x:
		for y in World.MAP_SIZE.y:
			var cell := Vector2i(x, y)
			if _world.is_cell_free(cell) and Vector2(cell - center).length() >= START_CLEARING_RADIUS:
				cells.append(cell)
	cells.shuffle()
	return cells


## Há uma pedra ou arbusto perto demais.
func _is_crowded(cell: Vector2i) -> bool:
	return (_land.keys() + _stone_cells).any(
			func(other: Vector2i): return Vector2(cell - other).length() < LAND_SPACING)


## As 8 células vizinhas estão livres. Uma pedra só entra assim: isolada, ela sempre pode ser
## contornada e nunca tampa o acesso a uma árvore, ao ouro ou à casa.
func _has_free_ring(cell: Vector2i) -> bool:
	for x in range(-1, 2):
		for y in range(-1, 2):
			if not _world.is_cell_free(cell + Vector2i(x, y)):
				return false
	return true


## Animação "default" a partir de uma faixa de frames. Com `fps` 0 a imagem fica parada.
func _make_frames(texture: Texture2D, frame_size: Vector2i, fps: float) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	SpriteSheets.add_animation(frames, "default", texture, frame_size, fps)
	return frames


func _make_sprite(frames: SpriteFrames) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.autoplay = "default"
	return sprite
