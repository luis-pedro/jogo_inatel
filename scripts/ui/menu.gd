extends CanvasLayer
## Menu inicial, pausa e "como jogar", por cima do mapa. Enquanto uma dessas telas está aberta a
## árvore da cena fica pausada; este nó é o único que continua rodando.

## A tela inicial ou a pausa abriu: quem joga larga o que estava fazendo.
signal opened
## Voltou para o jogo.
signal closed

enum Screen { NONE, TITLE, PAUSE, HELP }

const PANEL_COLOR := Color(0.36, 0.23, 0.14, 0.96)
const PANEL_BORDER := Color(0.2, 0.12, 0.07)
const TEXT_COLOR := Color(0.25, 0.16, 0.1)
const LIGHT_TEXT := Color(0.97, 0.91, 0.76)
const SHADE := Color(0.05, 0.08, 0.1, 0.5)
const BUTTON_SIZE := Vector2(360, 64)

const GOAL := "Cresça o seu reino: colete recursos, construa casas e um quartel, treine guerreiros\ne derrote o inimigo vermelho que vive longe da vila."
## [o que fazer, como]
const CONTROLS := [
	["Coletar", "Clique numa árvore, pedra, veio de ouro ou ovelha"],
	["Construir", "B ou o botão Construir; clique no mapa para posicionar (R gira a casa)"],
	["Treinar", "Clique no quartel pronto"],
	["Selecionar", "Clique no guerreiro, ou arraste com o botão direito para pegar vários"],
	["Mover e atacar", "Com guerreiros selecionados, clique no chão ou no inimigo"],
	["Soltar", "Clique direito ou Esc"],
	["Câmera", "Arraste com o botão esquerdo, ou WASD / setas; a rodinha dá zoom"],
	["Pausar", "Esc ou P"],
	["Tela cheia", "F11"],
]

## Vale entre recarregamentos da cena: "Reiniciar" volta direto para o jogo, sem a tela inicial.
static var skip_title := false

var _screen := Screen.NONE
## Para onde o "Voltar" do "como jogar" leva.
var _help_from := Screen.TITLE
var _shade := ColorRect.new()
var _pages := {}  # Screen -> Control
var _pause_button: Button


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

	_pause_button = _button("Pausa (Esc)", open_pause, Vector2(150, 40), 18)
	_pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_pause_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(_pause_button)

	_shade.color = SHADE
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)

	_create_title()
	_create_pause()
	_create_help()
	_show(Screen.NONE if skip_title else Screen.TITLE)
	skip_title = false


func is_open() -> bool:
	return _screen != Screen.NONE


## Pausa no meio da partida (e não a tela inicial).
func is_paused() -> bool:
	return _screen == Screen.PAUSE


func open_pause() -> void:
	if _screen == Screen.NONE:
		_show(Screen.PAUSE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		_toggle_fullscreen()
		return
	if not is_open():
		return
	var pause_key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P
	if event.is_action_pressed("cancel_build") or pause_key:
		if _screen == Screen.HELP:
			_show(_help_from)
		elif _screen == Screen.PAUSE:
			_show(Screen.NONE)
		get_viewport().set_input_as_handled()


func _show(screen: Screen) -> void:
	var was_open := is_open()
	_screen = screen
	_shade.visible = is_open()
	_pause_button.visible = not is_open()
	for page in _pages:
		_pages[page].visible = page == screen
	get_tree().paused = is_open()
	if is_open() and not was_open:
		opened.emit()
	elif was_open and not is_open():
		closed.emit()


func _open_help() -> void:
	_help_from = _screen
	_show(Screen.HELP)


func _restart(to_title: bool) -> void:
	skip_title = not to_title
	get_tree().paused = false
	get_tree().reload_current_scene()


func _toggle_fullscreen() -> void:
	var is_fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if is_fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN
	)


func _create_title() -> void:
	var column := _create_page(Screen.TITLE)
	column.add_child(_label(ProjectSettings.get_setting("application/config/name"), 56, LIGHT_TEXT))
	column.add_child(_button("Jogar", _show.bind(Screen.NONE)))
	column.add_child(_button("Como jogar", _open_help))
	column.add_child(_button("Tela cheia (F11)", _toggle_fullscreen))
	# No navegador não existe "sair": é só fechar a aba.
	if not OS.has_feature("web"):
		column.add_child(_button("Sair", get_tree().quit))


func _create_pause() -> void:
	var column := _create_page(Screen.PAUSE)
	column.add_child(_label("Jogo pausado", 40, LIGHT_TEXT))
	column.add_child(_button("Continuar", _show.bind(Screen.NONE)))
	column.add_child(_button("Como jogar", _open_help))
	column.add_child(_button("Tela cheia (F11)", _toggle_fullscreen))
	column.add_child(_button("Reiniciar", _restart.bind(false)))
	column.add_child(_button("Menu principal", _restart.bind(true)))


func _create_help() -> void:
	var column := _create_page(Screen.HELP)
	column.add_child(_label("Como jogar", 40, LIGHT_TEXT))
	column.add_child(_label(GOAL, 22, LIGHT_TEXT))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 32)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for row in CONTROLS:
		for column_index in 2:
			var label := _label(row[column_index], 22,
					Color(1.0, 0.82, 0.4) if column_index == 0 else LIGHT_TEXT)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			grid.add_child(label)
	column.add_child(_button("Voltar", func(): _show(_help_from)))


## Painel de madeira no meio da tela, com o conteúdo em coluna.
func _create_page(screen: Screen) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_pages[screen] = center

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = PANEL_BORDER
	style.set_border_width_all(6)
	style.set_corner_radius_all(16)
	style.set_content_margin_all(32)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	return column


func _label(content: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = content
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, action: Callable, size := BUTTON_SIZE, font_size := 26) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = size
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE  # senão a barra de espaço "clica" de novo
	button.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, TEXT_COLOR)
	for state in [["normal", Color(0.91, 0.83, 0.65)], ["hover", Color(0.97, 0.91, 0.76)],
			["pressed", Color(0.82, 0.72, 0.52)]]:
		var style := StyleBoxFlat.new()
		style.bg_color = state[1]
		style.border_color = PANEL_BORDER
		style.set_border_width_all(4)
		style.set_corner_radius_all(8)
		button.add_theme_stylebox_override(state[0], style)
	button.pressed.connect(action)
	return button
