extends Node2D
## Guerreiro: um aldeão que passou pelo quartel. Não coleta nem constrói: é o jogador que o
## posiciona (clica nele e depois no mapa). Enquanto não recebe ordem, faz uma ronda curta perto do
## quartel; depois de uma ordem, fica onde foi mandado. Ataca o inimigo que o jogador indicar e,
## quando está sem ordem para cumprir, também o que entrar no alcance do posto (ver `_decide`).

signal died(unit: Node2D)

enum State { IDLE, GUARD, WALK, ATTACK }

const HealthScript := preload("res://scripts/core/health.gd")
const SPRITE_PATH := "res://assets/Units/%s/Warrior/Warrior_%s.png"
const MAX_HEALTH := 100
const DAMAGE := 12
## Distância máxima (px, entre os pés) para um golpe alcançar.
const ATTACK_RANGE := 90.0
const ATTACK_INTERVAL := 1.0  # segundos entre golpes
const HIT_DELAY := 0.25  # do começo da animação até a espada acertar
## Raio (px) em volta do posto em que o guerreiro vai sozinho atrás de um inimigo.
const SIGHT_RANGE := 200.0
## Recuperação: depois deste tempo parado, sem lutar nem apanhar, volta a ganhar vida, bem devagar
## (o healer vai ser o jeito rápido). Uma ordem do jogador interrompe.
const REGEN_DELAY := 6.0  # segundos
const REGEN_PER_SECOND := 1.0
## Cruzes subindo (o brilho do Monk sem o círculo, ver `tools/make_heal_effect.gd`), repetidas
## enquanto a vida está voltando.
const HEAL_TEXTURE := preload("res://assets/custom/heal_effect_no_ring.png")
const HEAL_EFFECT_INTERVAL := 2.0  # segundos entre um brilho e outro
const REPATH_INTERVAL := 0.3  # segundos entre recalcular o caminho até quem se move
## Quanto o alvo precisa ter andado (px) para valer um caminho novo.
const TARGET_MOVED := 16.0
const FRAME_SIZE := Vector2i(192, 192)
## O pack não tem animação de morte: o guerreiro tomba, levanta poeira e some.
const DUST_TEXTURE := preload("res://assets/Particle FX/Dust_01.png")
const DUST_FRAME_SIZE := Vector2i(64, 64)
const FALL_TIME := 0.35
const BODY_TIME := 0.8  # quanto o corpo fica caído antes de sumir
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
## Cor do sprite e força do golpe (o inimigo troca no `_init`).
var _color_folder := "Blue Units"
var _attack_damage := DAMAGE
var _health := HealthScript.new()
var _target: Node2D = null
var _cooldown := 0.0
var _hit_timer := 0.0
## O jogador mandou atacar `_target`: se ele se afastar, vai atrás.
var _ordered_attack := false
## Num ataque mandado: o lado do alvo que coube a este guerreiro, onde o alvo estava na hora da
## ordem e onde estava quando o caminho atual foi calculado.
var _attack_offset := Vector2.ZERO
var _ordered_from := Vector2.ZERO
var _aimed_at := Vector2.ZERO
## A caminho de onde o jogador mandou: não se distrai com inimigos até chegar.
var _marching := false
## Quem ele ataca por conta própria, de que distância e quão rápido vai atrás.
var _foes_group := PhysicsLayers.GROUP_ENEMIES
var _sight_range := SIGHT_RANGE
var _chase_speed := MARCH_SPEED
var _chasing := false
var _repath := 0.0
var _regen_per_second := REGEN_PER_SECOND
var _calm_time := 0.0  # há quanto tempo sem lutar
var _regen_pool := 0.0  # fração de ponto de vida já recuperada
var _heal_effect := AnimatedSprite2D.new()
var _heal_effect_time := 0.0
var _dead := false

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


## Chamar antes de entrar na árvore da cena.
func setup(post: Vector2, world: World) -> void:
	_post = post
	_world = world


func _ready() -> void:
	_join_groups()
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim in [["idle", "Idle", 8.0, true], ["run", "Run", 10.0, true],
			["guard", "Guard", 8.0, false], ["attack", "Attack1", 8.0, false]]:
		SpriteSheets.add_animation(frames, anim[0], load(SPRITE_PATH % [_color_folder, anim[1]]),
				FRAME_SIZE, anim[2], anim[3])
	_sprite.sprite_frames = frames
	# Origem do nó nos pés, para o y_sort ordenar corretamente.
	_sprite.offset = Vector2(0, FRAME_SIZE.y / 2.0 - FEET_Y)
	_sprite.animation_finished.connect(_on_animation_finished)
	_create_health()
	_health.died.connect(_die)
	add_child(_health)
	_create_heal_effect()
	_enter()


func _join_groups() -> void:
	add_to_group(PhysicsLayers.GROUP_UNITS)
	add_to_group(PhysicsLayers.GROUP_SOLDIERS)


func _create_health() -> void:
	_health.setup(MAX_HEALTH, HealthScript.ALLY_COLOR)


## O que faz ao aparecer.
func _enter() -> void:
	_walk_out()


func is_dead() -> bool:
	return _dead


func take_damage(amount: int, attacker: Node2D) -> void:
	if _dead:
		return
	_sprite.modulate = Color(1.0, 0.5, 0.5)
	create_tween().tween_property(_sprite, "modulate", Color.WHITE, 0.2)
	_calm_time = 0.0
	_health.damage(amount)
	# Quem está parado (ou só fazendo ronda) revida; quem cumpre uma ordem de andar segue caminho.
	var free := _state == State.IDLE or _state == State.GUARD or (_state == State.WALK and not _holding)
	if not _dead and free and _in_range(attacker):
		_start_attack(attacker)


## Ordem do jogador: atacar `target`, chegando pelo lado de `spot`. Se ele andar, o guerreiro vai
## atrás dele (ver `_follow_ordered_target`). Devolve se deu para chegar.
func command_attack(target: Node2D, spot: Vector2) -> bool:
	var path := _world.find_path(position, spot)
	if path.is_empty():
		return false
	_interrupt_regen()
	_post = spot
	_holding = true
	_target = target
	_ordered_attack = true
	_attack_offset = spot - target.position
	_ordered_from = target.position
	_aimed_at = target.position
	_marching = true
	_chasing = false
	_walk(path, MARCH_SPEED)
	return true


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
	_interrupt_regen()
	_post = destination
	_holding = true
	_target = null
	_ordered_attack = false
	_marching = true
	_chasing = false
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
	_hit_timer = 0.0
	_state = State.WALK
	_sprite.play("run")


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	_repath -= delta
	_decide()
	_regenerate(delta)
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
		State.ATTACK:
			_fight(delta)


func _regenerate(delta: float) -> void:
	if _state == State.ATTACK or _chasing or _marching or (_ordered_attack and _state == State.WALK):
		_calm_time = 0.0
		return
	_calm_time += delta
	if _calm_time < REGEN_DELAY or _health.current >= _health.max_health or _regen_per_second <= 0.0:
		_regen_pool = 0.0
		_heal_effect_time = 0.0  # o próximo começo de cura já mostra o brilho
		return
	_heal_effect_time -= delta
	if _heal_effect_time <= 0.0:
		_heal_effect_time = HEAL_EFFECT_INTERVAL
		play_heal_effect()
	_regen_pool += _regen_per_second * delta
	var points := int(_regen_pool)
	_regen_pool -= points
	_health.heal(points)


## Para a cura na hora: a contagem recomeça quando ele chegar.
func _interrupt_regen() -> void:
	_calm_time = 0.0
	_heal_effect.hide()


## Também serve para o healer, quando ele existir.
func play_heal_effect() -> void:
	_heal_effect.show()
	_heal_effect.frame = 0
	_heal_effect.play("heal")


func _create_heal_effect() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	SpriteSheets.add_animation(frames, "heal", HEAL_TEXTURE, FRAME_SIZE, 11.0, false)
	_heal_effect.sprite_frames = frames
	_heal_effect.offset = _sprite.offset
	_heal_effect.hide()
	_heal_effect.animation_finished.connect(_heal_effect.hide)
	add_child(_heal_effect)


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
			_marching = false
			if _can_hit(_target):
				_start_attack(_target)
			elif not _chase_ordered_target():
				_start_idle()


## Sem ordem para cumprir, escolhe entre atacar, perseguir e voltar para o posto.
func _decide() -> void:
	if _ordered_attack:
		if is_instance_valid(_target) and not _target.is_dead():
			_follow_ordered_target()
			return
		_ordered_attack = false
	if _marching:
		return
	if not _is_threat(_target):
		_target = _find_threat()
	if _target == null:
		if _chasing:
			_chasing = false
			_go_to(_post, PATROL_SPEED)
	elif _in_range(_target):
		if _state != State.ATTACK:
			_chasing = true
			_start_attack(_target)
	elif _state != State.WALK or not _chasing or _repath <= 0.0:
		_chasing = true
		_repath = REPATH_INTERVAL
		_go_to(_target.position, _chase_speed)


func _go_to(point: Vector2, speed: float) -> void:
	var path := _world.find_path(position, point)
	if path.is_empty():
		_start_idle()
	else:
		_walk(path, speed)


## Vivo e dentro do alcance do posto (ou encostado, batendo).
func _is_threat(other: Variant) -> bool:
	return is_instance_valid(other) and not other.is_dead() \
			and (_post.distance_to(other.position) <= _sight_range or _in_range(other))


## O adversário mais próximo dentro do alcance, ou `null`.
func _find_threat() -> Node2D:
	var best: Node2D = null
	for node in get_tree().get_nodes_in_group(_foes_group):
		if _is_threat(node) and (best == null
				or position.distance_squared_to(node.position) < position.distance_squared_to(best.position)):
			best = node
	return best


func _in_range(other: Node2D) -> bool:
	return position.distance_to(other.position) <= ATTACK_RANGE


## O alvo ainda existe, está vivo e ao alcance.
func _can_hit(target: Variant) -> bool:
	return is_instance_valid(target) and not target.is_dead() and _in_range(target)


func _start_attack(target: Node2D) -> void:
	_target = target
	_state = State.ATTACK
	_hit_timer = 0.0
	_sprite.play("idle")


func _fight(delta: float) -> void:
	if not _can_hit(_target):
		if not _chase_ordered_target():
			_target = null
			_start_idle()
		return
	_sprite.flip_h = _target.position.x < position.x
	if _hit_timer > 0.0:
		_hit_timer -= delta
		if _hit_timer <= 0.0:
			_target.take_damage(_attack_damage, self)
	if _cooldown <= 0.0:
		_cooldown = ATTACK_INTERVAL
		_hit_timer = HIT_DELAY
		_sprite.play("attack")


## A caminho de um ataque mandado: mira onde o inimigo está agora, não onde ele estava. Se ele já
## saiu do lugar e está ao alcance, luta ali mesmo em vez de seguir apanhando.
func _follow_ordered_target() -> void:
	if _state != State.WALK:
		return  # já está batendo; se o alvo sair do alcance, `_fight` manda atrás
	if _in_range(_target) and _target.position.distance_to(_ordered_from) > TARGET_MOVED:
		_marching = false
		_post = position
		_start_attack(_target)
	elif _repath <= 0.0 and _target.position.distance_to(_aimed_at) > TARGET_MOVED:
		_chase_ordered_target()


## Ataque mandado pelo jogador: calcula o caminho até onde o inimigo está.
func _chase_ordered_target() -> bool:
	if not _ordered_attack or not is_instance_valid(_target) or _target.is_dead():
		return false
	var goal := _world.nearest_free_point(_target.position + _attack_offset)
	var path := _world.find_path(position, goal)
	if path.is_empty():
		return false
	_post = goal
	_aimed_at = _target.position
	_repath = REPATH_INTERVAL
	_walk(path, MARCH_SPEED)
	return true


func _on_animation_finished() -> void:
	if _sprite.animation == &"attack":
		_sprite.play("idle")


## Sai dos grupos na hora (ninguém mais o alcança nem seleciona), tomba para trás e some.
func _die() -> void:
	_dead = true
	for group in get_groups():
		remove_from_group(group)
	set_selected(false)
	set_physics_process(false)
	died.emit(self)
	_health.hide()
	_heal_effect.hide()
	_sprite.play("idle")
	_sprite.pause()
	# Cai para o lado oposto ao que estava olhando.
	var side := 1.0 if _sprite.flip_h else -1.0
	var tween := create_tween()
	tween.tween_property(_sprite, "rotation", side * PI / 2.0, FALL_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Sobe um pouco ao deitar, para o corpo não afundar no chão.
	tween.parallel().tween_property(_sprite, "position:y", -22.0, FALL_TIME)
	tween.tween_callback(_spawn_death_dust.bind(side))
	tween.tween_interval(BODY_TIME)
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(queue_free)


## A poeira entra ao lado do corpo (e não como filha dele), para não sumir junto.
func _spawn_death_dust(side: float) -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	SpriteSheets.add_animation(frames, "dust", DUST_TEXTURE, DUST_FRAME_SIZE, 12.0, false)
	var puff := AnimatedSprite2D.new()
	puff.sprite_frames = frames
	puff.position = position + Vector2(side * 28.0, 1.0)  # 1 px abaixo: desenhada na frente
	puff.scale = Vector2(2.0, 2.0)
	puff.offset = Vector2(0, -10)
	puff.animation_finished.connect(puff.queue_free)
	get_parent().add_child(puff)
	puff.play("dust")
