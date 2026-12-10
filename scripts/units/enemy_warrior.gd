extends "res://scripts/units/warrior.gd"
## Inimigo de teste (temporário): um guerreiro vermelho que fica parado onde nasceu. Não procura
## briga; só revida quem o atacar e estiver ao alcance. Não persegue.

const ENEMY_HEALTH := 150
const ENEMY_DAMAGE := 8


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
