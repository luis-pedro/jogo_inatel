# Arquitetura e convenções

## Decisões técnicas

| Decisão | Motivo |
|---|---|
| **Godot 4.7**, GDScript | Versão que a equipe já usa. |
| Renderer **Compatibility** (OpenGL) | Jogo 2D não precisa do Forward+; roda em PCs mais fracos (ex.: máquinas da feira) e permite exportar para web (itch.io). |
| Filtro de textura **Nearest** | Mantém o pixel art nítido. |
| Viewport 1280×720, stretch `canvas_items` / `expand` | Escala para qualquer resolução sem distorcer. |

## Organização de pastas

- `assets/` — arte e áudio. Não renomear os arquivos do Tiny Swords (facilita atualizar o pack).
- `assets/custom/` — arte feita pela equipe (ex.: canteiro de obras).
- `tools/` — scripts auxiliares fora do jogo (ex.: `make_construction_site.py` gera `house_construction_site.png`, o canteiro da casa).
- `scenes/<funcionalidade>/` — cada cena junto do que for exclusivo dela. Ex.: `scenes/buildings/house/house.tscn`.
- `scripts/` — scripts compartilhados ou que não pertencem a uma cena específica.
- `scripts/autoload/` — singletons globais.

Scripts ligados a uma única cena podem ficar na mesma pasta da cena (`house.tscn` + `house.gd`).

## Sistemas principais

| Sistema | Arquivos | Descrição |
|---|---|---|
| Câmera | `scripts/camera/game_camera.gd` | Pan, zoom e limites do mapa. |
| Mapa | `scripts/world/world.gd` | Ilha de grama (TileMapLayer montado por código), conversão célula↔mundo (grade de 64 px), células bloqueadas (prédios, árvores, pedras) e **pathfinding** com `AStarGrid2D`. |
| Cenário | `scripts/world/scenery.gd` | Criado por código, depois dos recursos. Sorteia as células das pedras da grama (só onde as 8 vizinhas estão livres) e pede a `main.gd` que crie cada `StoneRock`. Água (espuma, pedras, patinho) fica num nó antes do `Ground`; arbustos e pedras da grama vão para `Entities`. `BuildManager.cells_claimed` remove os arbustos que estiverem sob uma construção. |
| Nuvens | `scripts/world/clouds.gd` | Sprites que andam em `_process` e voltam ao começo ao passar da borda. Quantidade, opacidade e velocidade nas constantes. |
| Treino de tropas | `scripts/buildings/trainer.gd`, `scripts/units/unit_data.gd`, `data/units/*.tres` | Componente (nó filho `Trainer`) adicionado ao prédio cujo `BuildingData.trains` não é vazio. Chama um `Pawn` (`assign_enlist`), que some pela porta; ao fim do treino emite `trained` e `main.gd` cria a tropa. Contagem em `GameState.start_recruit`/`finish_recruit`. |
| Guerreiro | `scripts/units/warrior.gd` | Estados IDLE, GUARD e WALK. Ronda a porta do quartel até receber uma ordem (`command_move`); depois fica no destino. A seleção (vários) e a formação do grupo são controladas por `main.gd`. Grupos `units` e `soldiers`. |
| Vida | `scripts/core/health.gd` | Componente (nó filho) com a vida e a barra; emite `died`. |
| Combate | `scripts/units/warrior.gd`, `enemy_warrior.gd` | Estado ATTACK (`command_attack`, `take_damage`). O inimigo herda o guerreiro, usa o grupo `enemies` e ataca, persegue e volta ao posto conforme o território (`_decide`). As posições de ataque em volta dele são escolhidas em `main.gd`. |
| Construção | `scripts/buildings/build_manager.gd`, `building.gd`, `building_data.gd` | Fantasma na grade, validação, custo e criação. Cada tipo de prédio é um `BuildingData` em `data/buildings/*.tres` (inclui `build_time`). |
| Aldeões | `scripts/units/pawn.gd` | Máquina de estados IDLE ⇄ WALK (passeio), TO_SOURCE → GATHER → TO_HOME (coletar), UPROOT (arrancar toco) e TO_SITE → BUILD (obra). A tabela `JOBS` define, por recurso, mochila, quanto tira por golpe e animações. |
| Coletáveis (base) | `scripts/resources/gatherable.gd` | `Gatherable` (`Area2D` na camada `collectibles`): célula, `worker`, `resource_type`, `can_harvest()`/`harvest()`, `blocks_movement()`, `react_to_hit()` (efeito no quadro do impacto), posição de trabalho (`get_work_position`) e remoção do mapa (sinal `removed`). Um recurso novo herda dela e ganha uma linha em `Pawn.JOBS`. |
| Minério de ouro | `scripts/resources/gold_ore.gd`, `gold_data.gd`, `data/gold/gold1..6.tres` | Finito, some ao esgotar. `GoldData` define sprite (com brilho), faixa de ouro e tamanho. Os veios são criados em `main.gd` (`_spawn_gold`). |
| Pedra | `scripts/resources/stone_rock.gd`, `scenes/resources/stone_rock.tscn` | Recurso finito (`Gatherable`) nas pedras da grama; bloqueia a célula até acabar. |
| Rebanho | `scripts/resources/flock.gd` | `Flock` move o centro do grupo (`Sheep.follow`) e repõe ovelhas (`has_parents`, `roll_respawn_time`, `grow_in`), até o tamanho inicial. Um por rebanho, criado em `main.gd`. |
| Ovelha | `scripts/resources/sheep.gd` | Anda entre células do pasto (`World.occupy_cell`/`release_cell`: impede construir, não bloqueia o caminho). Reservada, para; após `HITS_TO_KILL` golpes vira carne (`Stage.MEAT`), que é coletada e some. Fica a até `FLOCK_RADIUS` do `herd_cell`. |
| Árvore | `scripts/resources/wood_tree.gd` | Árvore (`Area2D` na camada `collectibles`) com estágios `GROWN → STUMP → SAPLING → GROWN` (ou `REMOVED` ao ser arrancada com `uproot()`, que faz `queue_free()` e emite `removed` para o mapa liberar a célula). A rebrota após `roll_regrow_time()` é contada em `_process` e **pausa enquanto há um `worker` reservado**; só o toco usa `_process`. |
| Tipos de árvore | `scripts/resources/tree_data.gd`, `data/trees/tree1..4.tres` | `TreeData`: sprites da árvore e do toco, tamanho de frame, altura da base de cada um, área clicável, faixa de madeira (`wood_min`/`wood_max`) e de tempo de rebrota (`regrow_time_min`/`regrow_time_max`). A `WoodTree` lê esses dados; `main.gd` sorteia um tipo por árvore. Para um tipo novo, duplique um `.tres` e adicione a `TREE_TYPES`. |
| Sprites | `scripts/core/sprite_sheets.gd` | `SpriteSheets.add_animation()` fatia faixas horizontais de frames em `SpriteFrames`. |
| Interface | `scripts/ui/hud.gd`, `option_card.gd` | Recursos, população, menu de construção (B) e de treino. Os cartões pintam de vermelho o que falta. |
| Menus | `scripts/ui/menu.gd` | Menu inicial (como jogar, créditos) e pausa, criados por código. Só a pausa pausa a árvore; é o único nó com `PROCESS_MODE_ALWAYS`. Trata também o F11. |
| Fundo do menu | `scripts/ui/title_demo.gd` | O jogo rodando sozinho atrás do menu (controles desligados em `main.gd`). "Jogar" recarrega a cena. |

Para adicionar um prédio novo: inclua o `.tres` em `buildings` no `hud.tscn` e duplique `data/buildings/house.tres`, troque `display_name`, `textures` (uma por orientação), `door_directions`, `footprint`, `cost`, `build_time` e `construction_site_texture` (o canteiro; pode reaproveitar o da casa).

## Camadas

**Ordem de desenho** (em `main.tscn`, de baixo para cima):

| Nó | Conteúdo |
|---|---|
| `Water` | Fundo de água (`z_index = -10`). |
| `World/Scenery` | Espuma, pedras e patinho na água, sob a ilha. |
| `World/Ground` | Chão (TileMapLayer). Nunca se sobrepõe. |
| `Entities` (y-sort) | Tudo que fica em pé no chão e pode se sobrepor: prédios, aldeões, inimigos, árvores, minas. **Precisam estar no mesmo nó** para o y-sort funcionar. |
| `Clouds` | Nuvens, criadas por código logo antes do `Overlay`. |
| `Overlay` | Fantasma de construção, seleção, efeitos. Desenhado acima de tudo no mundo. |
| `Hud` (CanvasLayer) | Interface, sempre por cima. |

Para achar um tipo de objeto sem depender da hierarquia, use **grupos** (`PhysicsLayers.GROUP_UNITS`, `GROUP_BUILDINGS`...): `get_tree().get_nodes_in_group(PhysicsLayers.GROUP_UNITS)`.

**Camadas de física 2D** (nomeadas em Project Settings > Layer Names; constantes em `scripts/core/physics_layers.gd`):

| # | Nome | Para quê |
|---|---|---|
| 1 | `units` | Pawn, guerreiro, arqueiro... |
| 2 | `enemies` | Inimigos |
| 3 | `buildings` | Construções |
| 4 | `collectibles` | Árvores, ouro, carne |
| 5 | `terrain` | Água, penhascos |
| 6 | `projectiles` | Flechas |

*Layer* = o que o objeto **é**; *mask* = o que ele **enxerga**. Ex.: uma flecha inimiga tem `collision_layer = PROJECTILES` e `collision_mask = UNITS | BUILDINGS`.

## Tela

Tela cheia por padrão (`window/size/mode = Fullscreen`), **F11** alterna para janela. Resolução base 1920×1080 com stretch `canvas_items`/`expand`: em telas Full HD o pixel art fica 1:1, e em outras resoluções a imagem escala mantendo a proporção.

## Autoloads

| Nome | Arquivo | Responsabilidade |
|---|---|---|
| `GameState` | `scripts/autoload/game_state.gd` | Recursos (comida, ouro, madeira), casas e população. Emite `resources_changed` e `population_changed`. |

**Aldeões disponíveis:** `GameState.population` é o total e `busy_villagers` os ocupados; `available_villagers()` é a diferença. Quem começa uma tarefa chama `reserve_villager()` e quem termina chama `release_villager()`. O sinal `villagers_changed` atualiza o HUD.

**Ordens sobre árvores:** `main.gd` acha o alvo pela física (camada `collectibles`) e manda o aldeão mais próximo. Árvore adulta ou minério → meta `GATHER`; toco → meta `UPROOT` (`Pawn.Goal`). O aldeão reserva a árvore (`worker`) na hora da ordem. Se ao chegar a árvore está adulta, corta primeiro (estado `GATHER`); se é muda, espera (`WAIT_GROWTH`); depois, se a meta era arrancar, vai ao toco. Árvore arrancada: `_tree = null` no aldeão, `World.unblock_cell()` no mapa.

**Obras:** `BuildManager.try_place` valida, bloqueia o terreno, procura o aldeão livre mais próximo (`Pawn.find_nearest_available`, preferindo a frente, depois os lados) e só então paga e cria o `Building` em obra. O aldeão (estados `TO_SITE` → `BUILD`) chama `advance_construction(delta)`; ao terminar, o `Building` emite `construction_finished`, o `BuildManager` chama `GameState.add_house()` e emite `building_completed`, e `main.gd` cria os aldeões. Se ninguém chega, o terreno é liberado e nada é cobrado.

**Pathfinding de quem está bloqueado:** `World.find_path_to_any` parte da célula livre mais próxima se o aldeão estiver dentro de uma área bloqueada (ex.: obra marcada em cima dele).

**Entrega de recursos:** o aldeão guarda `_carried` (e `_carried_type`) e só chama `GameState.add_resource` ao chegar na porta da casa. Se não houver caminho até a porta, entrega onde está (a carga nunca se perde nem o aldeão fica preso na tarefa).

**Clique vs. arrasto:** o botão esquerdo também move a câmera e o direito também desenha o retângulo de seleção, então `main.gd` só trata como clique se o mouse não se afastar mais de 8 px de onde apertou. O `BuildManager` marca seus cliques como tratados (`set_input_as_handled`) para não virarem seleção.

Exemplo de uso:

```gdscript
const HOUSE_COST := {"wood": 20}

func try_build_house() -> void:
	if GameState.spend(HOUSE_COST):
		GameState.add_house()
```

## Convenções de código

Segue o [guia de estilo oficial do GDScript](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html):

| Elemento | Padrão | Exemplo |
|---|---|---|
| Arquivos e pastas | `snake_case` | `game_state.gd`, `main.tscn` |
| Classes (`class_name`) e nós | `PascalCase` | `Building`, `Camera2D` |
| Funções e variáveis | `snake_case` | `add_resource()` |
| Constantes | `CONSTANT_CASE` | `VILLAGERS_PER_HOUSE` |
| Sinais | `snake_case`, no passado | `resources_changed` |
| Funções/variáveis privadas | prefixo `_` | `_update_hud()` |

- Indentação com **tabs**.
- Use **tipagem estática** (`var x: int`, `-> void`).
- Código e identificadores em **inglês**; comentários e documentação em **português**.
- Prefira **sinais** para comunicar "para cima" (filho → pai) e chamadas diretas "para baixo".
