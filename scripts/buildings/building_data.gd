class_name BuildingData
extends Resource
## Descreve um tipo de construção. Novos prédios = novo .tres em data/buildings/.

@export var display_name: String
## Uma textura por orientação (a tecla R alterna entre elas).
@export var textures: Array[Texture2D] = []
## Lado da porta de cada orientação (mesma ordem de `textures`): (0,1)=baixo, (-1,0)=esquerda...
@export var door_directions: Array[Vector2i] = []
## Área ocupada no chão, em tiles. A parte do sprite acima dela (telhado) só é visual.
@export var footprint := Vector2i(2, 2)
## Custo em recursos, ex.: {"wood": 20}.
@export var cost: Dictionary = {}
## Segundos de trabalho de um aldeão para erguer o prédio.
@export var build_time := 8.0
## Canteiro mostrado no terreno antes de o aldeão chegar (esticado para a área ocupada).
@export var construction_site_texture: Texture2D
## Casas geram aldeões quando ficam prontas.
@export var is_house := false
## Tropa que o prédio treina (um `unit_data.gd`); vazio se não treina nada.
@export var trains: Resource
