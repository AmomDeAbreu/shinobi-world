# Shinobi World · rodada 2 (duelo animado, menu e exame Genin)

Motor: Godot 4.3 stable (ver VERSAO_GODOT.txt). Renderizador GL Compatibility.

## Jogar a versão pronta (Windows)
Descompacte `ShinobiWorld_Windows_x86_64.zip` e abra `ShinobiWorld.exe` (o `ShinobiWorld.pck` precisa ficar na mesma pasta).
O jogo abre no menu: Singleplayer → Novo jogo (criador de personagem → pátio) ou Continuar (pátio com a ficha salva).
O progresso fica em `%APPDATA%\Godot\app_userdata\Shinobi World\personagens\`.

## Abrir o projeto
Godot 4.3 ou mais novo: Importar → `game/project.godot` → Editar → F5. A cena inicial é `scenes/main_menu.tscn`.

## Teclas
- Menu: ↑ ↓ ou Tab escolhem, Enter confirma, Esc volta; mouse também funciona. Novo jogo com ficha existente pede confirmação (a anterior fica em `.bak` e `.novo_jogo.bak`).
- Criador: clique nas opções; arraste a prévia ou use ← → para girar; “Entrar na Academia” grava e entra (a natureza de chakra é sorteada aqui, uma vez).
- Pátio: WASD andar (4 m/s) · Shift correr (8 m/s) · Espaço pular · Ctrl ou C esquivar (com A/D para o lado, sem direção para trás)
- Câmera: mouse (clique prende o mouse, Esc solta) · Q e ← → também giram
- E (ou F) interagir com o quadro, o pergaminho e o rival · F8 duas vezes apaga o progresso e volta ao criador

## Academia até Genin (rodada 2)
- Ao entrar no pátio pela primeira vez, a ficha mostra a origem sorteada uma vez: aldeia, clã, natureza e potencial de linhagem (`data/origins.json`, valores de demonstração).
- Pegue a missão no quadro, ache o pergaminho e entregue: 100 XP, nível 2 e 1 ponto, uma vez só.
- Aparece o cartão “Técnica disponível: Fluxo de Chakra” com custo e efeito. **T** compra (debita 1 ponto uma vez).
- O círculo de treino à direita da entrada acende em azul quando você tem a técnica. Entre nele e aperte **R ou 1** (fora do duelo): “GENIN!” e a graduação fica dourada no HUD. Tudo é gravado.

## Duelo de treino
- Vá até o rival de casaco vermelho, à esquerda do caminho, e aperte E. Os dois entram em guarda (CombatGuard).
- J ou clique esquerdo: soco (Duelo_PlantCounter, contato 0,25 s, rival recua 0,30 m e reage) · K ou clique direito: chute (Duelo_KickToBlock, contato 0,333 s, recuo de 1,4 m). K apertado durante o soco emenda o chute aos 0,417 s. Depois do contato, Ctrl/C cancela o golpe com esquiva.
- Ao apanhar, o estudante toca Duelo_DeflectedRecoil com clarão e pequeno empurrão e volta ao controle em 0,35 s.
- R ou 1: técnica de treino da sua natureza. Katon: selo e sopro do pacote (a bola sai da boca 0,83 s depois do botão) e queimadura de 2 de dano a cada 0,5 s por 2 s.
- O rival avisa antes de atacar: círculo vermelho + “!” = golpe de perto (esquive para o lado ou saia do círculo); “!” violeta + linha no chão = disparo (pule, esquive ou saia da linha).
- Depois de errar o golpe ele fica “Aberto!”: acerte nessa hora para um contra-ataque (×1,5). Esquivar no último instante também libera o contra-ataque.
- X sai do treino. Ao vencer ou perder, E junto ao rival pede revanche.
- F6 (fora do duelo): treina com outra natureza para testar; a ficha não muda.
- O duelo não grava nada: missão, aparência, XP e pontos ficam como estavam. A técnica é só emprestada.
- Valores ajustáveis: `data/combat.json` (vida, chakra, golpes, rival) e `data/jutsus.json` (técnicas). Velocidade e salto: propriedades de `scenes/player.tscn` / `scripts/player.gd`.

## Testes
    tests/rodar_testes.sh godot .                 # Linux/macOS, projeto
    tests\rodar_testes.bat C:\...\Godot_v4.3-stable_win64_console.exe
- `test_m1`: percurso completo com o teclado no cenário real (lajotas, postes, quadro, prédio, cerca).
- `test_duel`: velocidade, frenagem e salto medidos; saltos contra colisões; duelo, esquiva, contra-ataque, chakra, recarga; as cinco naturezas; vitória, derrota, revanche; sorteio da natureza e fichas antigas.
- `test_kit`: modelos importados, Idle/Run, pés no chão, +Z, cabelo único, materiais por personagem,
  criador, ficha nova, ficha antiga (versão 1), falha de gravação e backup.
- `test_academy`: menu, ficha nova até Genin com os controles, recargas antes/depois da compra e após o exame, fichas antigas que já entregaram o pergaminho, idempotência e falhas de gravação.
- `test_process`: joga num processo e confere em outros dois processos novos (também após virar Genin).
- `screenshots`: registro visual do criador, do pátio e do duelo pela câmera normal (precisa de janela/GPU ou xvfb).

## Onde está cada coisa
- `scripts/student_avatar.gd`: aparência do estudante (V02 com cores V03; cabelo, pele, roupa, animação). Usado pela prévia, pelo jogador e pelo rival. `scripts/anim_retarget.gd`: converte Idle/Run e demais clipes do rival para o esqueleto da V02.
- `scripts/character_creator.gd`: criador com prévia giratória e rosto em destaque.
- `scripts/main_menu.gd`: menu Singleplayer. `scripts/boot.gd`: roteador (criador até a aparência ser confirmada, senão pátio). `scripts/genin_exam.gd`: círculo do exame. `data/origins.json`: aldeias, clãs e linhagens.
- `scripts/game_state.gd` (autoload): ficha, migração da versão 1, gravação protegida (.tmp validado + .bak) e a única transição que paga recompensa.
- `data/appearance.json`, `data/missions.json`, `data/progression.json`: opções e regras com IDs estáveis.
- `scripts/player.gd`: locomoção, salto, esquiva e investidas. `scripts/player_combat.gd`: vida, chakra, golpes e técnicas.
- `scripts/rival.gd`: rival de treino e seus avisos. `scripts/training_duel.gd`: início, fim, revanche e interface do duelo. `scripts/jutsu_effects.gd`: efeitos provisórios.
- `data/jutsus.json`: naturezas e técnicas por natureza. `data/combat.json`: números do combate.
- `scripts/main.gd`: pátio, colisões trimesh (Courtyard, Academy, Fence, Garden, Noticeboard), limites e quadro.
