extends Resource
## Descreve uma tropa que um prédio treina. Nova tropa = novo .tres em data/units/.
##
## Sem `class_name` de propósito: quem precisa do tipo usa `preload` deste arquivo, o que funciona
## mesmo com o editor aberto sem ter registrado a classe.

@export var display_name: String
## Cena criada ao fim do treino. Precisa ter `setup(posto: Vector2, world: World)`.
@export var scene: PackedScene
## Imagem mostrada no menu de treino.
@export var portrait: Texture2D
## Custo em recursos, ex.: {"food": 20, "gold": 10}.
@export var cost: Dictionary = {}
## Segundos de treino.
@export var train_time := 8.0
