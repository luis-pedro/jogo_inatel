extends Button
## Cartão de uma opção de menu (construção ou tropa): nome em cima, imagem no meio e o custo
## embaixo. O recurso que estiver faltando aparece em vermelho.

const NAMES := {"food": "comida", "gold": "ouro", "wood": "madeira", "stone": "pedra", "villager": "aldeão"}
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
	costs.add_theme_constant_override("separation", 14)
	costs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(costs)
	for type in cost:
		var label := _label("%d %s" % [cost[type], NAMES.get(type, type)], 18)
		_cost_labels[type] = label
		costs.add_child(label)


## Pinta de vermelho o que o jogador não tem o suficiente.
func refresh(resources: Dictionary) -> void:
	for type in _cost_labels:
		var missing: bool = resources.get(type, 0) < _cost[type]
		_cost_labels[type].add_theme_color_override("font_color", MISSING_COLOR if missing else TEXT_COLOR)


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
