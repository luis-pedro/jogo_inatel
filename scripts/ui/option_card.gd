extends Button
## Cartão de uma opção de menu (construção ou tropa): nome em cima, imagem no meio e o custo
## embaixo (quantidade e ícone). A quantidade que estiver faltando aparece em vermelho.

## Ícone de cada tipo de custo e, quando o desenho está numa folha maior, o quadro onde ele fica.
## A parte transparente em volta é cortada, para todos ficarem do mesmo tamanho na tela.
const ICONS := {
	"food": [preload("res://assets/UI Elements/UI Elements/Icons/Icon_04.png"), Rect2i()],
	"gold": [preload("res://assets/UI Elements/UI Elements/Icons/Icon_03.png"), Rect2i()],
	"wood": [preload("res://assets/UI Elements/UI Elements/Icons/Icon_02.png"), Rect2i()],
	"stone": [preload("res://assets/Terrain/Decorations/Rocks/Rock2.png"), Rect2i()],
	"villager": [preload("res://assets/Units/Blue Units/Pawn/Pawn_Idle.png"), Rect2i(0, 0, 192, 192)],
	"build": [preload("res://assets/Terrain/Resources/Tools/Tool_01.png"), Rect2i()],
	"warrior": [preload("res://assets/Units/Blue Units/Warrior/Warrior_Idle.png"), Rect2i(0, 0, 192, 192)],
}
const ICON_SIZE := Vector2(34, 34)
const CARD_SIZE := Vector2(216, 230)
## Largura quando há três custos lado a lado.
const WIDE_CARD_WIDTH := 320.0
const TEXT_COLOR := Color(0.25, 0.16, 0.1)
const MISSING_COLOR := Color(0.82, 0.08, 0.08)

var _cost: Dictionary = {}
var _cost_labels: Dictionary = {}  # tipo de recurso -> Label


## Chamar logo depois de criar o cartão.
func setup(title: String, picture: Texture2D, cost: Dictionary) -> void:
	_cost = cost
	custom_minimum_size = CARD_SIZE
	if cost.size() > 2:
		custom_minimum_size.x = WIDE_CARD_WIDTH
	focus_mode = Control.FOCUS_NONE  # senão a barra de espaço "clica" de novo
	add_theme_stylebox_override("normal", _style(Color(0.91, 0.83, 0.65)))
	add_theme_stylebox_override("hover", _style(Color(0.97, 0.91, 0.76)))
	add_theme_stylebox_override("pressed", _style(Color(0.82, 0.72, 0.52)))

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)

	column.add_child(_label(title, 24))

	var image := TextureRect.new()
	image.texture = picture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(image)

	var costs := HBoxContainer.new()
	costs.alignment = BoxContainer.ALIGNMENT_CENTER
	costs.add_theme_constant_override("separation", 18)
	costs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(costs)
	for type in cost:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := _label(str(cost[type]), 22)
		_cost_labels[type] = label
		item.add_child(label)
		item.add_child(make_icon(type))
		costs.add_child(item)


## Pinta de vermelho o que o jogador não tem o suficiente.
func refresh(resources: Dictionary) -> void:
	for type in _cost_labels:
		var missing: bool = resources.get(type, 0) < _cost[type]
		_cost_labels[type].add_theme_color_override("font_color", MISSING_COLOR if missing else TEXT_COLOR)


## Ícone de um tipo de `ICONS`, sem a sobra transparente. O painel do HUD usa os mesmos.
static func make_icon(type: String, size := ICON_SIZE) -> TextureRect:
	var texture: Texture2D = ICONS[type][0]
	var frame: Rect2i = ICONS[type][1]
	if not frame.has_area():
		frame = Rect2i(Vector2i.ZERO, Vector2i(texture.get_size()))
	var used := texture.get_image().get_region(frame).get_used_rect()
	var cropped := AtlasTexture.new()
	cropped.atlas = texture
	cropped.region = Rect2(frame.position + used.position, used.size)

	var icon := TextureRect.new()
	icon.texture = cropped
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _label(content: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = content
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	return label


func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.36, 0.23, 0.14)
	style.set_border_width_all(4)
	style.set_corner_radius_all(8)
	return style
