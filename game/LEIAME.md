# Shinobi World · M1 + rodada 1 (movimento e duelo de treino)

Motor: Godot 4.3 stable (ver VERSAO_GODOT.txt). Renderizador GL Compatibility.

## Jogar a versão pronta (Windows)
Descompacte `ShinobiWorld_Windows_x86_64.zip` e abra `ShinobiWorld.exe` (o `ShinobiWorld.pck` precisa ficar na mesma pasta).
Na primeira vez aparece o criador; depois de “Entrar na Academia” o jogo abre direto no pátio com o mesmo estudante.
O progresso fica em `%APPDATA%\Godot\app_userdata\Shinobi World\personagens\`.

## Abrir o projeto
Godot 4.3 ou mais novo: Importar → `game/project.godot` → Editar → F5. A cena inicial é `scenes/boot.tscn`.

## Teclas
- Criador: clique nas opções; arraste a prévia ou use ← → para girar; “Entrar na Academia” grava e entra (a natureza de chakra é sorteada aqui, uma vez).
- Pátio: WASD andar (4 m/s) · Shift correr (8 m/s) · Espaço pular · Ctrl ou C esquivar (com A/D para o lado, sem direção para trás)
- Câmera: mouse (clique prende o mouse, Esc solta) · Q e ← → também giram
- E (ou F) interagir com o quadro, o pergaminho e o rival · F8 duas vezes apaga o progresso e volta ao criador

## Duelo de treino (rodada 1)
- Vá até o rival de casaco vermelho, à esquerda do caminho, e aperte E.
- J ou clique esquerdo: soco · K ou clique direito: chute (logo depois do soco, encadeia) · R ou 1: técnica de treino da sua natureza.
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
- `test_process`: joga num processo e confere em outros dois processos novos.
- `screenshots`: registro visual (precisa de janela/GPU).

## Onde está cada coisa
- `scripts/student_avatar.gd`: aparência do estudante (cabelo, pele, roupa, animação). Usado pela prévia e pelo jogador.
- `scripts/character_creator.gd`: criador com prévia giratória e rosto em destaque.
- `scripts/boot.gd`: abre o criador até a aparência ser confirmada.
- `scripts/game_state.gd` (autoload): ficha, migração da versão 1, gravação protegida (.tmp validado + .bak) e a única transição que paga recompensa.
- `data/appearance.json`, `data/missions.json`, `data/progression.json`: opções e regras com IDs estáveis.
- `scripts/player.gd`: locomoção, salto, esquiva e investidas. `scripts/player_combat.gd`: vida, chakra, golpes e técnicas.
- `scripts/rival.gd`: rival de treino e seus avisos. `scripts/training_duel.gd`: início, fim, revanche e interface do duelo. `scripts/jutsu_effects.gd`: efeitos provisórios.
- `data/jutsus.json`: naturezas e técnicas por natureza. `data/combat.json`: números do combate.
- `scripts/main.gd`: pátio, colisões trimesh (Courtyard, Academy, Fence, Garden, Noticeboard), limites e quadro.
