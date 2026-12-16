extends Node
## Estado global da partida: recursos do reino e população.
## Registrado como autoload "GameState" (Project Settings > Globals).

signal resources_changed(resources: Dictionary)
signal population_changed(population: int)
signal villagers_changed
signal soldiers_changed

## Cada casa construída gera esta quantidade de aldeões.
const VILLAGERS_PER_HOUSE := 2

## Recursos iniciais: só madeira para começar; comida, ouro e pedra o jogador precisa coletar.
const STARTING_RESOURCES := {
	"food": 0,
	"gold": 0,
	"wood": 50,
	"stone": 0,
}

var resources: Dictionary = {}
var houses: int = 0
var population: int = 0
## Aldeões ocupados com uma tarefa (ex.: cortando árvore).
var busy_villagers: int = 0
## Guerreiros treinados. Não contam como aldeões: não coletam nem constroem.
var soldiers: int = 0
## Aldeões a caminho do quartel para virar guerreiros.
var recruits: int = 0


func _ready() -> void:
	reset()


## Reinicia o estado para o começo de uma nova partida: 1 casa, 2 aldeões.
func reset() -> void:
	resources = STARTING_RESOURCES.duplicate()
	houses = 0
	population = 0
	busy_villagers = 0
	soldiers = 0
	recruits = 0
	soldiers_changed.emit()
	add_house()
	resources_changed.emit(resources)


func add_house() -> void:
	houses += 1
	population += VILLAGERS_PER_HOUSE
	population_changed.emit(population)
	villagers_changed.emit()


func remove_soldier() -> void:
	soldiers = maxi(soldiers - 1, 0)
	soldiers_changed.emit()


func add_soldier() -> void:
	soldiers += 1
	soldiers_changed.emit()


## Quantos aldeões podem ser mandados ao quartel agora. Sempre sobra um: sem nenhum aldeão não
## haveria como coletar nem construir casas, e a partida travaria.
func recruitable_villagers() -> int:
	return maxi(mini(available_villagers(), population - recruits - 1), 0)


## Reserva um aldeão para virar guerreiro. Retorna false se não dá.
func start_recruit() -> bool:
	if recruitable_villagers() <= 0:
		return false
	recruits += 1
	reserve_villager()
	return true


## O aldeão entrou no quartel: deixa de existir como aldeão.
func finish_recruit() -> void:
	recruits -= 1
	busy_villagers -= 1
	population -= 1
	population_changed.emit(population)
	villagers_changed.emit()


func add_resource(type: String, amount: int) -> void:
	assert(resources.has(type), "Recurso desconhecido: %s" % type)
	resources[type] += amount
	resources_changed.emit(resources)


func can_afford(cost: Dictionary) -> bool:
	for type in cost:
		if resources.get(type, 0) < cost[type]:
			return false
	return true


## Desconta o custo se houver recursos suficientes. Retorna se conseguiu pagar.
func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for type in cost:
		resources[type] -= cost[type]
	resources_changed.emit(resources)
	return true


func available_villagers() -> int:
	return population - busy_villagers


## Reserva um aldeão para uma tarefa. Retorna false se não há nenhum disponível.
func reserve_villager() -> bool:
	if available_villagers() <= 0:
		return false
	busy_villagers += 1
	villagers_changed.emit()
	return true


func release_villager() -> void:
	busy_villagers = maxi(busy_villagers - 1, 0)
	villagers_changed.emit()
