# Primeiro duelo no pátio

Tomada contínua de 6 segundos a 24 quadros por segundo. O estudante veste verde e usa a V02 de cabelo azul. O rival veste vermelho e usa o esqueleto StudentRig de 13 ossos ajustado à nova proporção.

## Arquivos para Godot 4.3

- `game/assets/characters/estudante_v02_duelo.glb` e `game/assets/characters/rival_vermelho_duelo.glb` contêm as malhas, as texturas e as animações de cada ator.
- Em `game/assets/animations/primeiro_duelo/`, as pastas `estudante` e `rival` contêm os mesmos oito clipes de cada ator como recursos Animation separados. Adicione-os à biblioteca do AnimationPlayer do respectivo modelo, mantendo o caminho relativo ao Skeleton3D usado na importação do GLB.
- [troca_duelo.json](troca_duelo.json) contém os valores de tempo sem arredondamento. Todos os clipes tocam uma vez. A tabela indica quando iniciar cada clipe na tomada. A última coluna conta segundos **desde o início do próprio clipe**.

| Estudante V02 | Início na tomada (s) | Duração (s) | Eventos locais (s) |
|---|---:|---:|---|
| Duelo_TrackApproach | 0,000 | 0,750 | Acompanha a aproximação |
| Duelo_DiagonalPlant | 0,750 | 0,667 | Saída 0,083 · apoio externo 0,625 |
| Duelo_PlantCounter | 1,417 | 0,458 | Contato 0,250 · emenda 0,417 |
| Duelo_KickToBlock | 1,875 | 0,625 | Chute encontra o bloqueio 0,333 |
| Duelo_DeflectedRecoil | 2,500 | 0,708 | Perna desviada 0,167 · apoio 0,500 |
| Duelo_RetreatSeal | 3,208 | 0,792 | Selo formado 0,583 |
| Duelo_KatonRelease | 4,000 | 1,125 | Pés firmes 0,083 · saída do projétil 0,583 |
| Duelo_TurnPursuit | 5,125 | 0,875 | Olhar 0,125 · passo 0,458 |

| Rival vermelho | Início na tomada (s) | Duração (s) | Eventos locais (s) |
|---|---:|---:|---|
| Duelo_BurstApproach | 0,000 | 0,625 | Ombro anuncia o golpe 0,583 |
| Duelo_TelegraphOverrun | 0,625 | 0,792 | Extensão 0,458 · passo extra 0,708 |
| Duelo_CounterImpact | 1,417 | 0,500 | Reação ao soco 0,250 |
| Duelo_CatchKick | 1,917 | 0,583 | Contato do bloqueio 0,292 |
| Duelo_ParryPress | 2,500 | 1,083 | Empurrão 0,167 · avanço 0,500 |
| Duelo_ReadKaton | 3,583 | 0,958 | Acompanha o selo |
| Duelo_EvadeFire | 4,542 | 0,792 | Saída lateral 0,125 · fora da linha 0,417 |
| Duelo_Reorient | 5,333 | 0,667 | Reorientação para a perseguição |

## Deslocamento e Katon

Os clipes articulam o corpo no lugar. Para reproduzir a tomada, aplique a cada ator a entrada de `transformacoes_xyz_yaw_graus` correspondente ao quadro. Cada entrada traz X, Y e Z em metros e rotação em graus ao redor de +Y. A frente do modelo é +Z. Há uma amostra a cada 1/24 s e uma pose final em 6,000 s. Durante o jogo, o controlador pode assumir o salto e a trajetória. Aplique a elevação externa uma única vez.

No quadro 108, a chama começa a aparecer junto aos lábios. No quadro 110 (4,583 s), solte a bola de fogo do osso `Head`, no ponto local `(0, 0.051126, 0.123)` m. Transforme esse ponto pela pose atual do osso e pelo transform global do esqueleto. A direção fica fixada no disparo, visando a posição do rival naquele instante a 1,05 m acima do chão. A bola percorre 4,5 m/s e passa pela linha que o rival acaba de desocupar.
