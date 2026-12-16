class_name Hud
extends CanvasLayer
## Interface: painel de recursos e população (canto inferior direito), mensagens, menu de construção (tecla B) e menu de treino
## (aberto ao clicar num quartel).

signal build_requested(data: BuildingData)
## Um menu abriu: quem estiver posicionando uma construção deve desistir.
signal menu_opened

const OptionCard := preload("res://scripts/ui/option_card.gd")
const TrainerScript := preload("res://scripts/buildings/trainer.gd")
const MESSAGE_SECONDS := 2.0

## Linhas do painel do canto, de cima para baixo: tipo do ícone e o que aparece ao parar o mouse.
const STATS := {
	"wood": "Madeira",
	"stone": "Pedra",
	"food": "Comida",
	"gold": "Ouro",
	"villager": "Aldeões: livres / total",
	"warrior": "Guerreiros",
}
const STAT_ICON_SIZE := Vector2(40, 40)
const STAT_TEXT_COLOR := Color(0.98, 0.93, 0.8)

## Dica enquanto há guerreiros selecionados.
const SELECTION_HINT := "Guerreiros: %d   |   Clique no mapa: mover   |   Clique em outro ou arraste com o direito: somar   |   Clique direito / Esc: soltar"

## Construções que aparecem no menu, na ordem.
@export var buildings: Array[BuildingData] = []

var _is_placing := false
var _selected_count := 0
var _message_tween: Tween
var _build_menu: PanelContainer
var _train_menu: PanelContainer
var _train_row: HBoxContainer
var _train_title: Label
var _train_status: Label
var _train_card: OptionCard
var _trainer: TrainerScript
var _stat_labels: Dictionary = {}  # tipo (ver `STATS`) -> Label

@onready var _build_button: Button = %BuildButton
@onready var _hint: Label = %HintLabel
@onready var _message: Label = %MessageLabel


func _ready() -> void:
	_style_build_button()
	_build_button.pressed.connect(toggle_build_menu)
	_create_build_menu()
	_create_train_menu()
	_create_stats_panel()
	GameState.resources_changed.connect(_update_resources)
	GameState.villagers_changed.connect(_update_population)
	GameState.villagers_changed.connect(_refresh_cards)
	GameState.soldiers_changed.connect(_update_population)
	_update_resources(GameState.resources)
	_update_population()
	_message.modulate.a = 0.0
	set_placing(false, false)


func _process(_delta: float) -> void:
	if not _train_menu.visible:
		return
	var parts: PackedStringArray = []
	if _trainer.queued > 0:
		parts.append("Treinando %d%% (%d dentro)" % [int(_trainer.progress * 100.0), _trainer.queued])
	if _trainer.incoming > 0:
		parts.append("%d a caminho" % _trainer.incoming)
	_train_status.text = "Quartel vazio" if parts.is_empty() else "   |   ".join(parts)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel_build") and (_build_menu.visible or _train_menu.visible):
		close_menus()
		get_viewport().set_input_as_handled()


func toggle_build_menu() -> void:
	if _selected_count > 0:
		show_message("Solte os guerreiros (Esc) para construir.")
		return
	var open := not _build_menu.visible
	close_menus()
	if open:
		menu_opened.emit()
		_build_menu.visible = true


func open_train_menu(trainer: TrainerScript) -> void:
	close_menus()
	menu_opened.emit()
	# O cartão depende do que o prédio treina: recria a cada abertura.
	if _train_card != null:
		_train_card.queue_free()
	_trainer = trainer
	_train_title.text = trainer.title
	# Além dos recursos, cada guerreiro "custa" um aldeão.
	var cost: Dictionary = trainer.unit.cost.duplicate()
	cost["villager"] = 1
	_train_card = _add_card(_train_row, trainer.unit.display_name, trainer.unit.portrait, cost)
	_train_card.pressed.connect(_on_train_pressed)
	_train_menu.visible = true


func close_menus() -> void:
	_build_menu.visible = false
	_train_menu.visible = false


func set_placing(is_placing: bool, can_rotate: bool) -> void:
	_is_placing = is_placing
	_hint.visible = is_placing or _selected_count > 0
	_hint.text = SELECTION_HINT % _selected_count
	if is_placing:
		_hint.text = ("R: girar   |   " if can_rotate else "") \
				+ "Clique esquerdo: construir   |   Clique direito / Esc: cancelar"
		close_menus()


## Com guerreiros selecionados mostra os comandos e trava a construção (que é coisa de aldeão).
func set_selection(count: int) -> void:
	_selected_count = count
	_build_button.disabled = count > 0
	# Durante a construção a dica dela tem prioridade.
	if not _is_placing:
		_hint.visible = count > 0
		_hint.text = SELECTION_HINT % count


## Mostra um aviso rápido na tela, que some sozinho.
func show_message(text: String) -> void:
	_message.text = text
	if _message_tween:
		_message_tween.kill()
	_message.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(MESSAGE_SECONDS)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.5)


func _create_build_menu() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_build_menu = _create_panel(row)
	for data in buildings:
		var card := _add_card(row, data.display_name, data.textures[0], data.cost)
		card.pressed.connect(_on_build_pressed.bind(data))


func _create_train_menu() -> void:
	var column := VBoxContainer.new()
	_train_menu = _create_panel(column)
	_train_title = _create_panel_label(26)
	column.add_child(_train_title)
	_train_row = HBoxContainer.new()
	_train_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_train_row)
	_train_status = _create_panel_label(18)
	_train_status.custom_minimum_size.x = 340
	column.add_child(_train_status)


## Painel de madeira, centralizado na parte de baixo da tela.
func _create_panel(content: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _wood_style())
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.visible = false
	panel.add_child(content)
	_build_button.get_parent().add_child(panel)
	_build_button.get_parent().move_child(panel, 0)
	return panel


func _wood_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.36, 0.23, 0.14, 0.95)
	style.border_color = Color(0.2, 0.12, 0.07)
	style.set_border_width_all(4)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(14)
	return style


## Martelo, nome e tecla, no marrom dos painéis.
func _style_build_button() -> void:
	_build_button.text = "Construir (B)"
	_build_button.focus_mode = Control.FOCUS_NONE
	_build_button.icon = OptionCard.make_icon("build").texture
	_build_button.expand_icon = true
	_build_button.custom_minimum_size = Vector2(250, 66)
	_build_button.add_theme_constant_override("icon_max_width", 40)
	_build_button.add_theme_constant_override("h_separation", 12)
	_build_button.add_theme_font_size_override("font_size", 26)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		_build_button.add_theme_color_override(state, STAT_TEXT_COLOR)
	# Desligado (com guerreiros selecionados) fica apagado, mas ainda no mesmo estilo.
	_build_button.add_theme_color_override("font_disabled_color", Color(STAT_TEXT_COLOR, 0.4))
	_build_button.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.4))
	var fill: Color = _wood_style().bg_color
	for state in [["normal", fill], ["hover", fill.lightened(0.15)], ["pressed", fill.darkened(0.12)],
			["disabled", fill.darkened(0.3)]]:
		var style := _wood_style()
		style.bg_color = state[1]
		style.set_content_margin_all(10)
		_build_button.add_theme_stylebox_override(state[0], style)


## Painel do canto inferior direito: um item por linha, ícone e quantidade. Os avisos aparecem
## logo acima dele.
func _create_stats_panel() -> void:
	var corner := VBoxContainer.new()
	corner.size_flags_horizontal = Control.SIZE_SHRINK_END
	corner.size_flags_vertical = Control.SIZE_SHRINK_END
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Margin.add_child(corner)
	_message.reparent(corner)
	_message.size_flags_horizontal = Control.SIZE_SHRINK_END
	# Contorno escuro: sem ele o aviso some em cima da grama.
	_message.add_theme_color_override("font_outline_color", Color(0.15, 0.09, 0.05))
	_message.add_theme_constant_override("outline_size", 8)
	_message.add_theme_font_size_override("font_size", 22)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _wood_style())
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	corner.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	for type in STATS:
		if type == "villager":
			column.add_child(HSeparator.new())  # separa a população dos recursos
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.tooltip_text = STATS[type]
		var icon := OptionCard.make_icon(type, STAT_ICON_SIZE)
		row.add_child(icon)
		var label := Label.new()
		label.custom_minimum_size.x = 80  # o painel não muda de largura quando o número cresce
		label.add_theme_font_size_override("font_size", 28)
		label.add_theme_color_override("font_color", STAT_TEXT_COLOR)
		row.add_child(label)
		_stat_labels[type] = label
		column.add_child(row)


func _create_panel_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _add_card(row: Control, title: String, picture: Texture2D, cost: Dictionary) -> OptionCard:
	var card := OptionCard.new()
	card.setup(title, picture, cost)
	card.refresh(_stock())
	row.add_child(card)
	return card


func _on_build_pressed(data: BuildingData) -> void:
	if not GameState.can_afford(data.cost):
		show_message("Recursos insuficientes.")
		return
	build_requested.emit(data)


func _on_train_pressed() -> void:
	var problem := _trainer.enqueue()
	if not problem.is_empty():
		show_message(problem)


func _update_resources(resources: Dictionary) -> void:
	for type in resources:
		_stat_labels[type].text = str(resources[type])
	_refresh_cards()


## O que o jogador tem para gastar nos cartões: recursos e aldeões que podem virar guerreiros.
func _stock() -> Dictionary:
	var stock: Dictionary = GameState.resources.duplicate()
	stock["villager"] = GameState.recruitable_villagers()
	return stock


func _refresh_cards() -> void:
	var stock := _stock()
	for card in find_children("*", "Button", true, false):
		if card is OptionCard:
			card.refresh(stock)


func _update_population() -> void:
	_stat_labels["villager"].text = "%d / %d" % [GameState.available_villagers(), GameState.population]
	_stat_labels["warrior"].text = str(GameState.soldiers)
