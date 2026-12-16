extends CanvasLayer
## Menu inicial (com "como jogar" e créditos) e menu de pausa, por cima do mapa. Só a pausa para o
## jogo: atrás do menu inicial ele roda sozinho (ver `title_demo.gd`).

## A tela inicial ou a pausa abriu: quem joga larga o que estava fazendo.
signal opened
## Voltou para o jogo.
signal closed

enum Screen { NONE, TITLE, PAUSE, HELP, CREDITS }

const PANEL_COLOR := Color(0.36, 0.23, 0.14, 0.96)
const PANEL_BORDER := Color(0.2, 0.12, 0.07)
const TEXT_COLOR := Color(0.25, 0.16, 0.1)
const LIGHT_TEXT := Color(0.97, 0.91, 0.76)
const SHADE := Color(0.05, 0.08, 0.1, 0.5)
## Na tela inicial o fundo quase não escurece, para o jogo aparecer.
const TITLE_SHADE := Color(0.05, 0.08, 0.1, 0.15)
## Mostrada no canto da tela inicial. Aumentar a cada entrega.
const VERSION := "Primeira versão  •  v1.0"
const BUTTON_SIZE := Vector2(360, 64)

const GOAL := "Cresça o seu reino: colete recursos, construa casas e um quartel, treine guerreiros\ne derrote o inimigo vermelho que vive longe da vila."
## [quem ou o quê, nome]
const CREDITS := [
	["Desenvolvimento", "Luis Pedro Costa e Bacchioo"],
	["Arte", "Tiny Swords, por Pixel Frog"],
	["Motor", "Godot Engine"],
	["Projeto", "FETIN, Inatel"],
]
## [o que fazer, como]
const CONTROLS := [
	["Coletar", "Clique numa árvore, pedra, minério de ouro ou ovelha"],
	["Construir", "Selecione o botão B para construir e R para rotacionar"],
	["Guerreiros", "Construa o quartel e clique nele para treinar (custa comida, ouro e 1 aldeão).\n"
			+ "Clique num guerreiro para selecioná-lo, ou arraste com o botão direito para pegar vários."],
	["Mover e atacar", "Com guerreiros selecionados, clique no chão ou no inimigo"],
	["Câmera", "Arraste com o botão esquerdo, ou WASD / setas; a rodinha dá zoom"],
	["Pausar", "Esc ou P"],
	["Tela cheia", "Selecione F11"],
]

## Vale entre recarregamentos da cena: "Reiniciar" volta direto para o jogo, sem a tela inicial.
static var skip_title := false

var _screen := Screen.NONE
var _shade := ColorRect.new()
var _pages := {}  # Screen -> Control
var _pause_button: Button
var _version: Label


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

	_pause_button = _button("Pausa (Esc)", open_pause, Vector2(150, 40), 18)
	_pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_pause_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(_pause_button)

	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)

	_version = _label(VERSION, 22, LIGHT_TEXT)
	_version.add_theme_color_override("font_outline_color", PANEL_BORDER)
	_version.add_theme_constant_override("outline_size", 10)
	_version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_version)

	_create_title()
	_create_pause()
	_create_help()
	_create_credits()
	_show(Screen.NONE if skip_title else Screen.TITLE)
	skip_title = false


func is_open() -> bool:
	return _screen != Screen.NONE


## Menu inicial ou uma das telas abertas a partir dele.
func is_title() -> bool:
	return _screen in [Screen.TITLE, Screen.HELP, Screen.CREDITS]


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
		if _screen == Screen.HELP or _screen == Screen.CREDITS:
			_show(Screen.TITLE)
		elif _screen == Screen.PAUSE:
			_show(Screen.NONE)
		get_viewport().set_input_as_handled()


func _show(screen: Screen) -> void:
	var was_open := is_open()
	_screen = screen
	_shade.visible = is_open()
	_shade.color = SHADE if screen in [Screen.PAUSE, Screen.HELP, Screen.CREDITS] else TITLE_SHADE
	_pause_button.visible = not is_open()
	_version.visible = screen == Screen.TITLE
	for page in _pages:
		_pages[page].visible = page == screen
	get_tree().paused = screen == Screen.PAUSE
	if is_open() and not was_open:
		opened.emit()
	elif was_open and not is_open():
		closed.emit()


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
	var column := _create_page(Screen.TITLE, false)
	column.add_theme_constant_override("separation", 12)
	var title := _label(str(ProjectSettings.get_setting("application/config/name")).to_upper(), 130,
			Color.WHITE)
	title.add_theme_color_override("font_outline_color", PANEL_BORDER)
	title.add_theme_constant_override("outline_size", 28)
	column.add_child(title)
	var space := Control.new()
	space.custom_minimum_size.y = 48
	column.add_child(space)
	# "Jogar" recarrega a cena, para a partida começar do zero e não da vila de demonstração.
	var buttons := [_button("Jogar", _restart.bind(false)),
			_button("Como jogar", _show.bind(Screen.HELP)),
			_button("Créditos", _show.bind(Screen.CREDITS))]
	# No navegador não existe "sair": é só fechar a aba.
	if not OS.has_feature("web"):
		buttons.append(_button("Sair", get_tree().quit))
	for button: Button in buttons:
		_paint(button, PANEL_COLOR, PANEL_BORDER, LIGHT_TEXT)  # o marrom dos painéis
		column.add_child(button)


func _create_pause() -> void:
	var column := _create_page(Screen.PAUSE)
	column.add_child(_label("Jogo pausado", 40, LIGHT_TEXT))
	column.add_child(_button("Continuar", _show.bind(Screen.NONE)))
	column.add_child(_button("Reiniciar", _restart.bind(false)))
	column.add_child(_button("Menu principal", _restart.bind(true)))


func _create_help() -> void:
	var column := _create_page(Screen.HELP)
	column.add_child(_label("Como jogar", 40, LIGHT_TEXT))
	column.add_child(_label(GOAL, 22, LIGHT_TEXT))
	column.add_child(_table(CONTROLS))
	column.add_child(_button("Voltar", _show.bind(Screen.TITLE)))


func _create_credits() -> void:
	var column := _create_page(Screen.CREDITS)
	column.add_child(_label("Créditos", 40, LIGHT_TEXT))
	column.add_child(_table(CREDITS))
	column.add_child(_button("Voltar", _show.bind(Screen.TITLE)))


## Duas colunas: a primeira em destaque.
func _table(rows: Array) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 32)
	grid.add_theme_constant_override("v_separation", 8)
	for row in rows:
		for column_index in 2:
			var label := _label(row[column_index], 22,
					Color(1.0, 0.82, 0.4) if column_index == 0 else LIGHT_TEXT)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			grid.add_child(label)
	return grid


## Conteúdo em coluna no meio da tela, com ou sem o painel de madeira em volta.
func _create_page(screen: Screen, framed := true) -> VBoxContainer:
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
	panel.add_theme_stylebox_override("panel", style if framed else StyleBoxEmpty.new())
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
	_paint(button, Color(0.91, 0.83, 0.65), PANEL_BORDER, TEXT_COLOR)
	button.pressed.connect(action)
	return button


## Cores do botão: um pouco mais claro com o mouse em cima e mais escuro apertado.
func _paint(button: Button, fill: Color, border: Color, text_color: Color) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, text_color)
	for state in [["normal", fill], ["hover", fill.lightened(0.15)], ["pressed", fill.darkened(0.12)]]:
		var style := StyleBoxFlat.new()
		style.bg_color = state[1]
		style.border_color = border
		style.set_border_width_all(4)
		style.set_corner_radius_all(6)
		button.add_theme_stylebox_override(state[0], style)
