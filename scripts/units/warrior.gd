extends Node2D
## Guerreiro: um aldeão que passou pelo quartel. Não coleta nem constrói: é o jogador que o
## posiciona (clica nele e depois no mapa). Enquanto não recebe ordem, faz uma ronda curta perto do
## quartel; depois de uma ordem, fica onde foi mandado. O ataque entra junto com os inimigos.

enum State { IDLE, GUARD, WALK }

const IDLE_TEXTURE := preload("res://assets/Units/Blue Units/Warrior/Warrior_Idle.png")
const RUN_TEXTURE := preload("res://assets/Units/Blue Units/Warrior/Warrior_Run.png")
const GUARD_TEXTURE := preload("res://assets/Units/Blue Units/Warrior/Warrior_Guard.png")
const FRAME_SIZE := Vector2i(192, 192)
## Altura (px, a partir do topo do frame) onde ficam os pés.
const FEET_Y := 132

const PATROL_SPEED := 65.0
## Velocidade quando o jogador manda ir a um lugar.
const MARCH_SPEED := 110.0
## Moldura de seleção e área clicável, relativas aos pés.
const SELECTION_TEXTURE := preload("res://assets/UI Elements/UI Elements/Cursors/Cursor_04.png")
const SELECTION_RECT := Rect2(-48, -82, 96, 96)
const CLICK_RECT := Rect2(-32, -76, 64, 84)
## Distância (px) que a ronda se afasta do posto.
const PATROL_RADIUS := 200.0
const IDLE_TIME := Vector2(2.0, 5.0)  # segundos (mín., máx.)
const GUARD_TIME := 1.6
const GUARD_CHANCE := 0.25
const TARGET_ATTEMPTS := 8
## Caminhos mais longos que isto (em células) são uma volta grande demais para uma ronda.
const MAX_PATROL_STEPS := 8

var _state := State.IDLE
var _timer := 0.0
## Ponto que ele guarda: a porta do quartel ou o lugar para onde o jogador o mandou.
var _post := Vector2.ZERO
var _world: World
var _path := PackedVector2Array()
var _path_index := 0
## Já recebeu uma ordem: não sai mais do lugar sozinho.
var _holding := false
var _speed := PATROL_SPEED
var _selected := false

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


## Chamar antes de entrar na árvore da cena.
func setup(post: Vector2, world: World) -> void:
	_post = post
	_world = world


func _ready() -> void:
	add_to_group(PhysicsLayers.GROUP_UNITS)
	add_to_group(PhysicsLayers.GROUP_SOLDIERS)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	SpriteSheets.add_animation(frames, "idle", IDLE_TEXTURE, FRAME_SIZE, 8.0)
	SpriteSheets.add_animation(frames, "run", RUN_TEXTURE, FRAME_SIZE, 10.0)
	SpriteSheets.add_animation(frames, "guard", GUARD_TEXTURE, FRAME_SIZE, 8.0, false)
	_sprite.sprite_frames = frames
	# Origem do nó nos pés, para o y_sort ordenar corretamente.
	_sprite.offset = Vector2(0, FRAME_SIZE.y / 2.0 - FEET_Y)
	_walk_out()


func get_click_rect() -> Rect2:
	return Rect2(position + CLICK_RECT.position, CLICK_RECT.size)


func set_selected(selected: bool) -> void:
	_selected = selected
	queue_redraw()


## Ordem do jogador: andar até o ponto (ou o espaço livre mais próximo, se houver algo ali) e ficar.
## Devolve o destino, ou `null` se não der para chegar.
func command_move(target: Vector2) -> Variant:
	var destination := _world.nearest_free_point(target)
	var path := _world.find_path(position, destination)
	if path.is_empty():
		return null
	_post = destination
	_holding = true
	_walk(path, MARCH_SPEED)
	return destination


## Desenhado antes dos filhos, ou seja, atrás do sprite.
func _draw() -> void:
	if _selected:
		draw_texture_rect(SELECTION_TEXTURE, SELECTION_RECT, false)


## Aparece na porta do quartel e anda até o posto.
func _walk_out() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4)
	_walk(PackedVector2Array([_post]), PATROL_SPEED)


func _walk(path: PackedVector2Array, speed: float) -> void:
	_path = path
	_path_index = 0
	_speed = speed
	_state = State.WALK
	_sprite.play("run")


func _physics_process(delta: float) -> void:
	match _state:
		State.IDLE:
			_timer -= delta
			if _timer <= 0.0:
				if randf() < GUARD_CHANCE:
					_start_guard()
				else:
					_try_patrol()
		State.GUARD:
			_timer -= delta
			if _timer <= 0.0:
				_start_idle()
		State.WALK:
			_follow_path(delta)


func _start_idle() -> void:
	_state = State.IDLE
	_timer = randf_range(IDLE_TIME.x, IDLE_TIME.y)
	_sprite.play("idle")


func _start_guard() -> void:
	_state = State.GUARD
	_timer = GUARD_TIME
	_sprite.play("guard")


func _try_patrol() -> void:
	if _holding:
		_start_idle()
		return
	for i in TARGET_ATTEMPTS:
		var target := _post + Vector2.from_angle(randf() * TAU) * randf_range(40.0, PATROL_RADIUS)
		if not _world.is_point_walkable(target):
			continue
		var path := _world.find_path(position, target)
		if not path.is_empty() and path.size() <= MAX_PATROL_STEPS:
			_walk(path, PATROL_SPEED)
			return
	_start_idle()


func _follow_path(delta: float) -> void:
	var waypoint := _path[_path_index]
	if absf(waypoint.x - position.x) > 1.0:
		_sprite.flip_h = waypoint.x < position.x
	position = position.move_toward(waypoint, _speed * delta)
	if position == waypoint:
		_path_index += 1
		if _path_index >= _path.size():
			_start_idle()
