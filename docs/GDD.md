# Game Design Document (GDD)

> Documento vivo: atualize sempre que uma mecânica for definida ou alterada.
> Itens marcados com **[A definir]** ainda precisam de decisão da equipe.

## 1. Visão geral

| | |
|---|---|
| **Gênero** | Tower defense + construção de reino / gestão de recursos |
| **Perspectiva** | 2D top-down |
| **Engine** | Godot 4.7 |
| **Plataforma alvo** | PC (Windows); build web para o itch.io **[A definir]** |
| **Referências** | *Kingdoms and Castles*, *Northgard* |
| **Objetivo do projeto** | Apresentação e competição na FETIN |

### Conceito

O jogador comanda um pequeno reino que começa com **uma casa e dois aldeões**. Coletando recursos e construindo novas estruturas, ele expande o território enquanto se prepara para ataques de inimigos. Unidades militares protegem o reino e permitem conquistar novas áreas.

## 2. Loop principal

```
Coletar recursos ──► Construir / Recrutar ──► Expandir território
        ▲                                            │
        └──────── Defender-se dos inimigos ◄─────────┘
```

## 3. Recursos

| Recurso | Uso principal | Fonte | Asset |
|---|---|---|---|
| Comida | Manter a população **[A definir]** | Ovelhas (abatidas por aldeões) | `Terrain/Resources/Meat` |
| Ouro | Treinar tropas **[A definir]** | Veios de minério (minerados por aldeões) | `Terrain/Resources/Gold` |
| Pedra | Construir o quartel | Pedras da grama (mineradas por aldeões) | `Terrain/Decorations/Rocks` |
| Madeira | Construções | Árvores (4 tipos, sorteados no mapa; cada uma deixa o toco do seu tipo) | `Terrain/Resources/Wood` |

Valores iniciais provisórios (em `scripts/autoload/game_state.gd`): **50 madeira**; comida, ouro e pedra começam em zero e precisam ser coletados.

## 4. População

- Cada **casa** construída gera **2 aldeões** (Pawns).
- O jogo começa com 1 casa → 2 aldeões.
- Sem tarefa, o aldeão passeia: anda até um ponto perto de casa, para (idle) e repete.
- O HUD mostra os aldeões **disponíveis / no total**. Aldeão ocupado com uma tarefa não está disponível.
- **Coleta de madeira:** clicar numa árvore manda o aldeão disponível com o caminho mais curto até ela. Ele corta (2 de madeira por machadada) até encher a **mochila (13)** ou a árvore acabar, leva a madeira até a **porta da casa** com a animação de carregar, entrega (só então o estoque sobe) e volta à árvore enquanto houver madeira. Ao acabar vira toco e ele volta a ficar disponível. **O toco volta a ser árvore** depois de um tempo sorteado conforme o tipo: **90 a 150 s** nas grandes (Tree1/2) e **30 a 60 s** nas pequenas (Tree3/4), diferente a cada árvore e a cada corte; a muda cresce com uma pequena animação e a madeira é sorteada de novo. Enquanto é toco, a célula continua ocupada. Só um aldeão por árvore (reservada durante todas as viagens).
- Consumo de comida pela população **[A definir]**.
- **Madeira por árvore (sorteada, e sorteada de novo a cada rebrota):** árvores grandes (Tree1 e Tree2) dão **14 a 25** e exigem **2 viagens**; árvores pequenas (Tree3 e Tree4) dão **5 a 12** e exigem **1 viagem**. Uma casa custa 20, então uma árvore grande rende cerca de uma casa. As viagens vêm da mochila (13) contra a madeira da árvore; os valores ficam em `data/trees/*.tres` (`wood_min`/`wood_max`) e `BACKPACK_CAPACITY` em `pawn.gd`.
- **Floresta inicial:** o mapa começa com **50 árvores** espalhadas aleatoriamente (4 tipos), com uma clareira de 6 células em volta da casa inicial.
- **Arrancar o toco:** clicar num **toco** manda um aldeão arrancá-lo (3 machadadas). A árvore **some do jogo de vez**, a célula fica livre para construir e o aldeão recebe **2 a 5 de madeira** (entregue na casa como o resto). Serve para abrir espaço.
- **Toco reservado não cresce:** assim que o jogador dá a ordem, a contagem de crescimento do toco **pausa** até o aldeão terminar. Se mesmo assim a árvore voltar a ser adulta antes de ele chegar, ele **corta a árvore primeiro** (se a muda ainda está crescendo, espera) e depois arranca o toco.
- **Construção por aldeões:** ao confirmar uma casa, o custo é pago, o terreno é reservado e o aldeão livre mais próximo vai até a obra e martela por **8 s**. O terreno vira um **canteiro de obras** (terra, estacas e corda); quando o aldeão chega a casa é erguida de baixo para cima, com poeira e barra de progresso. Os **2 novos aldeões só nascem quando a obra termina**. Sem aldeão livre (ou sem caminho até a obra) a construção é recusada com um aviso, sem gastar madeira.
- **Veios de ouro:** 2 veios de 3 a 4 minérios encostados (6 a 8 no mapa), longe da casa inicial (o veio nasce a 10 células ou mais) e uns dos outros, sem árvores em volta. São bem mais raros que as árvores e **não renascem**: o minério esgotado some e libera a célula.
- **Mineração:** clicar num minério (o cursor vira picareta) manda o aldeão livre mais próximo. A quantidade de ouro é sorteada pelo tamanho do minério, com mochila de **30**: pequeno **20 a 30** (1 viagem), médio **40 a 60** (2 viagens), grande **70 a 90** (3 viagens). Ele tira 4 por golpe e entrega na casa.
- **Pedra:** as 30 pedras da grama são mineradas como o ouro (picareta), cada uma com **10 a 30** de pedra e mochila de **20**. Quando acaba, a pedra some e a célula fica livre.
- **Rebanhos:** 3 rebanhos de 3 a 4 ovelhas, a 7 células ou mais da casa (centro do rebanho), em pastos sem árvores. As ovelhas **andam em bando**: o grupo se desloca pelo pasto a cada 7 a 12 s e cada ovelha fica a até 2 células do centro dele, parando para comer grama. De tempos em tempos (12 a 30 s) uma ovelha **dá uma corrida** de 2 a 4 células, levantando poeira. Não dá para construir em cima delas, mas os aldeões passam. **Reprodução:** se há pelo menos **duas ovelhas adultas juntas** (até 3 células) no mesmo rebanho e falta alguma, nasce uma a cada 45 a 90 s; ela aparece pequena e cresce. O rebanho **nunca passa da quantidade com que começou**. Um rebanho que fique com uma ovelha ou nenhuma não se recupera.
- **Caça:** clicar numa ovelha (o cursor vira faca) manda o aldeão livre mais próximo. Ela para, ele a abate com 3 golpes (a cada um ela pisca em vermelho, achata, recua e solta lã), a carne fica no chão e ele a leva para casa com mochila de **15**. Cada ovelha dá **12 a 30** de comida (sorteado): 1 ou 2 viagens.
- **Planejado:** a mochila já existe (capacidade fixa em `pawn.gd`); falta a madeira que não couber cair no mapa como item (`Terrain/Resources/Wood/Wood Resource`) e fica esperando até um aldeão buscá-la. Hoje a madeira vai direto para o estoque.

## Quartel e guerreiros

- **Menu de construção (B):** abre embaixo da tela um cartão por construção, com o nome, a imagem e o custo (quantidade e ícone do recurso). A quantidade que falta aparece em **vermelho**. Clicar num cartão começa a posicionar; depois de colocar a obra, o modo de construção termina (para outra, abra o menu de novo). Só a **casa** pode ser girada com R.
- **Quartel:** 3×2 células, **50 madeira e 30 pedra**, erguido por um aldeão em 12 s. Não gera aldeões.
- **Treinar:** clicar no quartel pronto abre o menu dele. Um guerreiro custa **30 comida, 20 ouro e 1 aldeão**: o aldeão livre mais próximo anda até a porta, entra e, após 8 s, sai como guerreiro. Até 5 na fila.
- **Último aldeão:** pelo menos um aldeão sempre fica no reino, senão não haveria como coletar nem construir.
- **Guerreiro:** não coleta nem constrói. Recém-treinado, faz ronda perto do quartel.
- **Comandar:** clicar num guerreiro o seleciona (moldura nos cantos) e clicar em outros os soma à seleção, ou arrastar com o botão direito um retângulo em volta de vários (**Planejado:** um ícone na tela indicando isso); clicar num lugar do mapa faz os selecionados caminharem até lá, lado a lado, e ficarem. Obstáculos são contornados; clicar em cima de um leva ao espaço livre ao lado. Clicar num selecionado o tira da seleção; clique direito ou Esc soltam todos. Com guerreiros selecionados, as ações dos aldeões (coletar, treinar, construir) ficam desligadas.

## Combate

- **Atacar:** com guerreiros selecionados, clicar num inimigo faz cada um ir para um lado dele e golpear. Sobre um inimigo o cursor vira uma **espada**. O guerreiro mira onde o inimigo está agora: se ele andar, vai atrás, e se os dois se encontrarem no caminho a luta começa ali. Mandar para outro lugar encerra o ataque.
- **Alcance do guerreiro:** sem ordem para cumprir, vai sozinho atrás do inimigo que entrar a cerca de 3 células do posto dele (o lugar para onde foi mandado ou a porta do quartel) e depois volta. Enquanto está indo para onde você mandou, não se distrai.
- **Recuperação:** o guerreiro que passa 6 s sem lutar nem apanhar recupera 1 de vida por segundo (de quase morto a cheio em ~100 s). Mandar andar ou atacar interrompe a cura, que só recomeça 6 s depois de ele chegar, com cruzes verdes subindo a cada 2 s (sem o círculo do healer). O inimigo não se cura. **Planejado:** healer (Monk).
- **Revide:** quem está parado e apanha devolve o golpe, se o agressor estiver ao alcance.
- **Vida:** guerreiro 100, golpe 12 por segundo. A barra aparece depois do primeiro dano. Quem zera tomba, levanta poeira e some.
- **Inimigo de teste (temporário):** um guerreiro vermelho (180 de vida, golpe 11: um guerreiro sozinho perde, dois vencem) que guarda um posto longe da vila. Ataca o guerreiro que entrar no território dele (5 células em volta do posto), persegue quem recuar enquanto estiver no território (um pouco mais devagar que o guerreiro) e depois volta. Ignora os aldeões. Em build de debug, **F2** cria outro onde está o mouse.

## Cenário

Espuma animada na beira da ilha, 18 pedras na água, um patinho de borracha nadando abaixo da ilha, 24 arbustos e 30 pedras espalhados pela grama. As **pedras da grama são um recurso** e, enquanto existem, **obstáculos**, como as árvores: os aldeões e as ovelhas contornam e não dá para construir em cima. Elas nascem isoladas, com as 8 células vizinhas livres, para nunca fechar um caminho. O resto é só enfeite; ao marcar uma obra, os arbustos do terreno somem. Nada disso é clicável.

**Nuvens:** 10 nuvens semitransparentes (os 8 formatos do pack) atravessam o mapa devagar, por cima de tudo, sem atrapalhar cliques.

## 5. Construções

Assets disponíveis em `assets/Buildings/<Cor> Buildings/`:

| Construção | Função | Custo |
|---|---|---|
| House (1–3) | +2 aldeões | 20 madeira + 10 pedra *(provisório)* |
| Castle | Centro do reino **[A definir]** | — |
| Barracks (Quartel) | Transforma aldeões em Warriors (Lancer **[A definir]**) | 50 madeira + 30 pedra *(provisório)* |
| Archery | Treina Archers **[A definir]** | **[A definir]** |
| Monastery | Treina Monks (cura) **[A definir]** | **[A definir]** |
| Tower | Defesa **[A definir]** | **[A definir]** |

## 6. Unidades

Assets disponíveis em `assets/Units/<Cor> Units/`:

| Unidade | Papel |
|---|---|
| Pawn | Aldeão: coleta e construção |
| Warrior | Combate corpo a corpo |
| Lancer | Combate corpo a corpo **[A definir]** |
| Archer | Ataque à distância |
| Monk | Suporte / cura **[A definir]** |

## 7. Inimigos

**[A definir]** — tipos, comportamento, ondas, de onde vêm. Possibilidade: usar outra cor de facção do Tiny Swords (ex.: Red ou Black) como inimigos.

## 8. Território e expansão

**[A definir]** — como o território é representado e conquistado.

## 9. Condições de vitória e derrota

**[A definir]**

## 10. Interface (HUD)

**Menus:** o jogo abre no **menu inicial** (Jogar, Como jogar, Créditos e Sair; sem "Sair" no navegador), com a versão no canto inferior direito. Atrás dele o próprio jogo roda sozinho como um vídeo: uma vila de demonstração com aldeões coletando e a câmera passeando. **Pausa** com Esc (quando não há nada para cancelar) ou o botão no canto: Continuar, Reiniciar e Menu principal. **Planejado:** novas tomadas quando o mapa melhorar.

**Controles (v1):** WASD/setas movem a câmera · arrastar com o botão esquerdo ou do meio move a câmera (o esquerdo só fora do modo de construção) · arrastar com o botão direito desenha um retângulo que seleciona guerreiros · roda do mouse dá zoom · **B** (ou botão) abre o menu de construção · **R** gira a casa (3 orientações) · clique no quartel abre o treino · clique em guerreiros os seleciona e o clique no mapa os move · clique esquerdo confirma / **clique numa árvore manda cortar** (o cursor vira um machado sobre árvores cortáveis) · clique direito/Esc cancela · **F11** alterna tela cheia/janela · **F1** (build de debug) dá +50 de cada recurso.

- Painel no canto inferior direito, um item por linha com ícone e quantidade: madeira, pedra, comida, ouro e, abaixo de um traço, aldeões (livres / total) e guerreiros. O nome aparece ao parar o mouse. Os avisos surgem logo acima.
- Botão **Construir (B)** no canto inferior esquerdo, com um martelo, no mesmo marrom dos painéis.
- Menu de construção.
- **[A definir]**

## 11. Histórico de decisões

| Data | Decisão |
|---|---|
| 2026-10-27 | Início do projeto. Godot 4.7, assets Tiny Swords, renderer Compatibility. |
| 2026-11-03 | Coleta de madeira: árvores no cenário de teste, tarefa de cortar e contador de aldeões disponíveis. |
| 2026-10-28 | v1: câmera 2D (a visão diagonal vem da arte 3/4 do Tiny Swords) e construção de casas em grade de 64 px. |
