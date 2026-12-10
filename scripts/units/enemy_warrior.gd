extends "res://scripts/units/warrior.gd"
## Inimigo de teste (temporário): um guerreiro vermelho que guarda um território. Ataca o guerreiro
## que entrar no alcance, persegue enquanto ele estiver lá dentro e depois volta para o posto.
## Ignora os aldeões.

const ENEMY_HEALTH := 120
const ENEMY_DAMAGE := 8
## Raio do território (px), contado a partir do posto, e não de onde ele está: assim não dá para
## arrastá-lo pelo mapa inteiro.
const SIGHT_RANGE := 320.0
## Menor que o `MARCH_SPEED` do guerreiro, para dar para fugir.
const CHASE_SPEED := 95.0
const REPATH_INTERVAL := 0.3  # segundos entre recalcular o caminho até quem foge

var _repath := 0.0
var _chasing := false


func _init() -> void:
	_color_folder = "Red Units"
	_attack_damage = ENEMY_DAMAGE


func _join_groups() -> void:
	add_to_group(PhysicsLayers.GROUP_ENEMIES)


func _create_health() -> void:
	_health.setup(ENEMY_HEALTH, HealthScript.ENEMY_COLOR)


func _enter() -> void:
	_holding = true
	_start_idle()


func _physics_process(delta: float) -> void:
	_repath -= delta
	_decide()
	super(delta)


## Escolhe entre atacar, perseguir e voltar para o posto.
func _decide() -> void:
	if not _is_threat(_target):
		_target = _find_threat()
	if _target == null:
		# `_chasing` ou parado longe do posto: começa a voltar.
		if position != _post and (_chasing or _state != State.WALK):
			_chasing = false
			_go_to(_post, PATROL_SPEED)
	elif _in_range(_target):
		if _state != State.ATTACK:
			_chasing = true
			_start_attack(_target)
	elif _state != State.WALK or not _chasing or _repath <= 0.0:
		_chasing = true
		_repath = REPATH_INTERVAL
		_go_to(_target.position, CHASE_SPEED)


func _go_to(point: Vector2, speed: float) -> void:
	var path := _world.find_path(position, point)
	if path.is_empty():
		_start_idle()
	else:
		_walk(path, speed)


## Vivo e dentro do território (ou encostado nele, batendo).
func _is_threat(other: Variant) -> bool:
	return is_instance_valid(other) and not other.is_dead() \
			and (_post.distance_to(other.position) <= SIGHT_RANGE or _in_range(other))


## O guerreiro mais próximo dentro do território, ou `null`.
func _find_threat() -> Node2D:
	var best: Node2D = null
	for node in get_tree().get_nodes_in_group(PhysicsLayers.GROUP_SOLDIERS):
		if _is_threat(node) and (best == null
				or position.distance_squared_to(node.position) < position.distance_squared_to(best.position)):
			best = node
	return best
