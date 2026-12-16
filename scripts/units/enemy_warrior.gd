extends "res://scripts/units/warrior.gd"
## Inimigo de teste (temporário): um guerreiro vermelho que guarda um território. A inteligência é a
## mesma do guerreiro (`_decide`), com outro alvo, um alcance maior e uma corrida mais lenta.
## Ignora os aldeões.

const ENEMY_HEALTH := 180
const ENEMY_DAMAGE := 11
## Raio do território (px), contado a partir do posto, e não de onde ele está: assim não dá para
## arrastá-lo pelo mapa inteiro.
const ENEMY_SIGHT_RANGE := 320.0
## Menor que o `MARCH_SPEED` do guerreiro, para dar para fugir.
const CHASE_SPEED := 95.0


func _init() -> void:
	_color_folder = "Red Units"
	_attack_damage = ENEMY_DAMAGE
	_foes_group = PhysicsLayers.GROUP_SOLDIERS
	_sight_range = ENEMY_SIGHT_RANGE
	_chase_speed = CHASE_SPEED
	_regen_per_second = 0.0  # o inimigo não se cura


func _join_groups() -> void:
	add_to_group(PhysicsLayers.GROUP_ENEMIES)


func _create_health() -> void:
	_health.setup(ENEMY_HEALTH, HealthScript.ENEMY_COLOR)


func _enter() -> void:
	_holding = true
	_start_idle()
