# Pedidos de arte do Claude

Formato: asset / ação do jogador / escala ou ponto de encaixe / critério visual.

1. **assets/characters/hair_topknot.glb** / girar a prévia no criador ou correr de costas com o coque / encaixe no osso Head, transformação identidade, repouso em (0, 0.81, 0) / visto de trás, a casca do cabelo cobre toda a cabeça: hoje aparece uma faixa de pele entre a franja de trás e o coque (confirmado também na pose de repouso, sem animação). Captura: capturas/3_criador_coque_girado.png.
2. **assets/environments/academy_court.glb** / olhar além da cerca / pátio 14 × 11 m / um fundo simples (muro, árvores ou colinas) em volta do pátio; hoje a câmera vê o vazio marrom do céu além da borda.

## Rodada 1 · movimento e duelo (10/12/2026)

O jogo já funciona com poses provisórias; cada clipe entra no lugar da pose de mesmo papel em `scripts/student_avatar.gd` (POSES). Os tempos abaixo são os do jogo hoje: se o clipe tiver outro tempo de contato, informe e o jogo segue o clipe.

3. **student.glb · SprintNinja** / Shift + WASD a 8 m/s / no mesmo rig (Hips…Foot_R), em loop, deslocamento no lugar / passada que não escorrega a 8 m/s (hoje Run de 5,2 m/s acelerado ×1,54).
4. **student.glb · Jump_Start, Jump_Air, Jump_Land** / Espaço parado, andando e correndo / ápice 1,1 m, 0,6 s no ar; a física move a cápsula, o clipe não sobe a raiz / pernas recolhidas no ar e contato no pouso legível pela câmera normal.
5. **student.glb · Dodge_L, Dodge_R, Dodge_Back** / Ctrl ou C com A, D ou sem direção / 3,2 m em 0,26 s, sem mover a raiz / corpo baixo e inclinado para o lado da esquiva.
6. **student.glb · Punch, Kick** / J e K (ou clique esquerdo e direito) / contato do soco aos 0,12 s, do chute aos 0,20 s; alcance 1,55 m e 1,85 m / braço e perna estendidos na direção +Z no quadro de contato; o chute deve poder começar a partir do fim do soco (encadeado).
7. **student.glb · Hit_React, Knockdown** / receber golpe e perder o duelo / reação 0,3 s, queda ao fim da vida / leitura clara de onde veio o golpe.
8. **student.glb · Rival_Melee_Windup, Rival_Ranged_Windup** (podem ser clipes do próprio estudante) / rival anuncia golpe de perto (0,7 s) ou disparo (0,8 s) / mesmo rig / a pose de preparo precisa diferenciar os dois avisos à distância de 4–6 m.
9. **Efeito Katon · bola de fogo** / R ou 1 com natureza Fogo / esfera de raio 0,38 m a 0,75 m do chão, 13 m/s, alcance 14 m / direção legível e impacto ao acertar ou bater em parede.
10. **Lote 2 · efeitos Fūton (cone 4,2 m, 80°), Raiton (rastro de 7 m em 0,3 s), Doton (muralha 2,6 × 1,7 × 0,5 m, sobe em 0,22 s), Suiton (onda rasteira 2,6 m de largura até 8 m)** / técnica de treino de cada natureza / encaixe no chão em Y = 0, frente +Z / forma que mostre alcance e direção.
