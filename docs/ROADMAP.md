<!-- Registro no repositório: plano enviado por Amom em 10/12/2026 (versão "da Academia à guerra entre aldeias", que substitui a versão "do pátio ao torneio de Kage" do mesmo dia). Não havia docs/ROADMAP.md anterior; docs/JOGO.md continua sendo a fonte das regras e docs/INTEGRACAO.md a dos modelos. O estado de cada rodada fica na seção "Estado das entregas", no fim. -->

# Shinobi World — da Academia à guerra entre aldeias

Plano de desenvolvimento de 10/12/2026. Amom decide as regras e aprova a sensação de jogar. Claude Code implementa e integra no Godot. Codex 2 produz a arte e os modelos. O coordenador revisa as entregas e atualiza este plano quando uma decisão muda.

## Visão da campanha

O jogo completo acontece em temporadas de vários dias. Cada jogador evolui em sua aldeia, escolhe técnicas e pode disputar o cargo de Kage. Cada aldeia elege seu próprio Kage em um torneio por habilidade. Na guerra final, operações de esquadrão em horários diferentes alteram um mapa compartilhado até uma aldeia vencer. Uma derrota elimina o jogador daquela batalha; ele pode voltar em uma operação posterior. O histórico permite saber qual missão e quais jogadores contribuíram para o resultado.

**Prioridade de produção.** O trabalho atual é o núcleo solo. Antes de iniciar qualquer protótipo de guerra, Amom testa a movimentação, a coreografia, os cinco jutsus, a missão D, a graduação e uma missão C com combate. O checklist após a etapa 3 registra essa decisão. A produção de temporadas, eleições e mapas de guerra entra nas etapas seguintes.

## Ordem de trabalho para o Claude Code

**Execute agora a rodada 1, Movimento + Duelo de Treino Solo.** Entregue primeiro uma luta completa com Katon e use-a para implementar as outras quatro naturezas nesta rodada. As etapas posteriores orientam as próximas versões. No checkout atual, compare a versão de trabalho com a entrega que contém o criador, os GLBs e a missão. Registre este plano em docs/ROADMAP.md, conciliando com eventual documento já existente. Use docs/JOGO.md para as regras e docs/INTEGRACAO.md para os modelos. Ao devolver a rodada, registre o que passou, o que Amom ainda precisa experimentar e qual é o próximo marco.

### Rodada 1A · Controle do estudante

**Experiência desejada.** Sair do ponto inicial, acelerar entre os postes, saltar uma marca no chão, soltar Shift perto do quadro, frear e aceitar a missão com E. Repetir o percurso carregando o pergaminho. Deve dar vontade de correr, mas ainda ser fácil parar onde se quer interagir.

| Ajuste | Versão recebida | Primeiro ajuste para jogar |
|---|---|---|
| WASD · andar | 2,6 m/s | 4,0 m/s |
| Shift + WASD · correr | 5,2 m/s | 8,0 m/s |
| Aceleração no chão | 16 m/s² | Experimentar 32 m/s² e frenagem de 40 m/s². De 8 m/s até parar, isso dá cerca de 0,8 m em linha reta. |
| Espaço · pular | Sem ação de salto | Salto simples. Começar com ápice de 1,1 m acima da decolagem e cerca de 0,60 s entre decolagem e pouso no mesmo nível. |

Esses números são hipóteses para a primeira versão. No pátio de 14 × 11 m, a 8 m/s o jogador percorre 8 m em um segundo depois de acelerar. Se parecer rápido demais perto do quadro, testar primeiro a frenagem e a área de interação. Se o problema for a travessia inteira, ajustar a velocidade. Alterar uma variável por vez na comparação.

1. **Implementar os comandos.** Usar o registro de ações existente, conferir player.gd, student_avatar.gd, player.tscn e o HUD. Expor os parâmetros do controlador para ajuste. Tratar o vetor horizontal como um todo para que diagonais e mudanças de direção não deem vantagem de velocidade. Preservar o movimento relativo à câmera.
2. **Separar física, pose e entrada.** Registrar Espaço como salto de borda de pressionamento. Saltar parado, andando e correndo. Preservar o impulso horizontal de saída e permitir corrigir a trajetória no ar. Novo impulso só depois de aterrissar e pressionar de novo. Para o arco inicial, velocidade vertical aproximada de 7,33 m/s e gravidade de 24,4 m/s² no personagem. Medir o resultado no motor e ajustar. Manter criador e menus livres de comandos de jogo.
3. **Ligar o visual disponível.** Shift com deslocamento usa SprintNinja quando o clipe constar no GLB integrado. Usar a animação de deslocamento atual como alternativa temporária. Para o salto, usar um clipe aéreo compatível se disponível ou pose provisória identificada no retorno. O estudo novo do estudante ainda é estático. A física pode ser entregue no personagem animado atual e receber a arte aprovada posteriormente.
4. **Testar a sensação e o percurso.** Medir velocidade estabilizada nos eixos e na diagonal, altura e tempo de um salto em terreno plano. Testar Espaço segurado, segundo toque no ar, pouso nas lajotas, colisão lateral e sob beiral, câmera perto do prédio e corrida em direção à cerca. Conferir que o jogador continua dentro do pátio, alcança a área de interação e consegue parar e apertar E. Se houver saída ou travamento, corrigir o caso reproduzido.
5. **Proteger o jogo existente.** Rodar os testes do pacote atual e acrescentar as verificações de salto e velocidade que faltam. Conferir criador, penteados e save antigo. Completar a missão, receber 100 XP e 1 ponto uma vez, fechar, reabrir e tentar outra entrega. Atualizar os controles na tela e no LEIAME.
6. **Entregar.** Projeto atualizado, ZIP portátil Windows com .exe e .pck se externo, vídeo curto pela câmera normal mostrando andar → correr → saltar → pousar → frear no quadro, valores medidos e plataformas em que executou. Distinguir exportar o Windows de abrir o executável. O aceite de sensação é de Amom após jogar.

**Se o movimento ainda incomodar**, Amom pode devolver apenas “demora a arrancar”, “passo do quadro”, “o salto flutua” ou “a câmera perde o chão”. A resposta orienta respectivamente aceleração, frenagem, arco vertical ou câmera. É mais barato corrigir nessa etapa do que redimensionar mapas depois.

### Rodada 1B · Primeiro duelo na Academia

Disponibilize um rival de treino no pátio. Entrar e sair do treino deve preservar a missão D, a aparência e o saldo. Comece com um duelo completo com Katon. O rival sinaliza um ataque próximo ou à distância; o jogador pode aproximar-se, saltar, esquivar lateralmente, contra-atacar com soco e chute ou lançar um jutsu. Mostre vida, chakra e recarga. Valide vitória, derrota e revanche por controles normais. Preserve E para interação e confira conflitos com a câmera e os menus.

### Rodada 1C · Um jutsu funcional para cada natureza

| Natureza | Técnica de treino proposta | Diferença observável |
|---|---|---|
| Fogo · Katon | Bola de fogo | Projétil de médio alcance que pode errar um alvo em movimento. |
| Vento · Fūton | Rajada | Empurra o rival próximo e abre distância. |
| Raio · Raiton | Investida elétrica | Encurta a distância em linha reta e deixa uma breve recuperação ao errar. |
| Terra · Doton | Muralha | Cria cobertura temporária que bloqueia o projétil do rival. |
| Água · Suiton | Onda rasteira | Reduz brevemente a mobilidade do alvo e permite aproximação. |

Organize os catálogos por natureza em dados. Sorteie a natureza uma vez na confirmação da ficha. Para fichas anteriores, complete o campo ausente uma única vez e preserve o progresso. No treino, empreste a técnica básica correspondente à natureza e mostre “Técnica de treino”. Ao sair, a técnica emprestada não vira técnica aprendida. Cada uso consome chakra e respeita a recarga. Fora do treino, o XP libera o aprendizado e os pontos pagam a compra. Técnicas universais, elementais e de kekkei genkai disputam o mesmo saldo. A afinidade principal facilita aprender sua natureza; as regras de afinidades secundárias serão balanceadas em fase posterior. O ponto ganho pelo pergaminho continua disponível para Fluxo de Chakra.

**Arte em paralelo.** A V02 do estudante é um estudo estático sem esqueleto. Use o estudante animado atual para implementar. Integre os clipes do Codex 2 à medida que chegarem e sincronize contatos e efeitos com os tempos reais fornecidos. O controlador move o personagem. O Lote 1 de arte cobre locomoção, salto, esquiva, combo, reações e Katon. O Lote 2 cobre as outras naturezas. Use animações temporárias onde necessário e identifique-as na devolutiva. Registre os pedidos pendentes para o artista.

**Aceite da rodada inteira.** Mostre um duelo real pela câmera do jogador, com esquiva, contra-ataque e técnica. Teste uma ficha por natureza, falta de chakra, recarga, bloqueio da muralha, recuperação após erro, vitória, derrota e revanche. Reabra um save antigo, confira natureza e saldo e tente entregar o pergaminho de novo. Entregue o projeto e o ZIP portátil para Windows e indique onde o executável foi efetivamente testado. Os primeiros valores de velocidade, pulo e custo são propostas para Amom experimentar.

## Linha de base e prioridades

A entrega mais recente contém criador com aparência, estudante animado, pátio, câmera e missão D. O relatório registra 148 verificações no pacote Linux segundo a devolutiva. A missão chega a 100 XP, 1 ponto, nível 2 e desbloqueio de Fluxo de Chakra. Aprender a técnica, usá-la no exame e persistir a promoção a Genin são os próximos passos de progressão. A rodada de movimento atende à experiência relatada por Amom e precede essas funcionalidades.

A direção visual é a dos humanos do AoTTG2 aplicada ao universo de Naruto. Usar o print original de jogo como referência principal de proporção, traço e sombreamento. O estudo do novo estudante segue em acabamento. A corrida ninja anterior foi criada em outro modelo animado; sua compatibilidade com o rig novo precisa ser conferida.

## Roadmap por entregas jogáveis

A ordem abaixo é de desenvolvimento. Dentro de uma temporada jogada, a escolha do Kage antecede as batalhas decisivas. A duração de cada etapa de produção depende do teste jogável anterior.

| Ordem | Marco | O que Amom consegue fazer ao concluir | Prioridade da etapa |
|---|---|---|---|
| 1 | M1 + primeiro duelo de M2 | Andar, correr, pular, esquivar, trocar golpes e usar a técnica da natureza em treino solo | Controle e combate agora. Animações em paralelo. |
| 2 | M1 · Origem e Genin | Criar o estudante, receber origem, comprar o primeiro jutsu e passar no exame | Regras da ficha, save e feedback visual do exame. |
| 3 | M2 · Combate solo | Vencer um rival que reage e cumprir a primeira missão C | Controle, tempo de resposta e leitura de golpes. |
| 4 | M2 · Especialização | Escolher como gastar um orçamento limitado e experimentar duas construções viáveis | Equilíbrio entre universal, afinidade e linhagem. |
| 5 | Piloto de campanha solo | Jogar três operações encadeadas em 20–30 minutos, com duas aldeias e esquadrões controlados pelo jogo | Validar se uma decisão anterior muda uma batalha posterior. |
| 6 | M3 · Dupla online | Repetir uma missão com dois clientes e reconectar | Sincronizar combate, progresso individual e resultado coletivo. |
| 7 | M4 · Carreira e mundo | Percorrer D a S, chegar a Jōnin e escolher Sensei ou ANBU | Criar locais que sirvam às missões e às duas carreiras. |
| 8 | M5 · Liderança e títulos | Disputar o cargo de Kage da própria aldeia e até três vagas temporárias de Sannin por servidor | Testar eleição por habilidade, poderes e sucessão. |
| 9 | Temporada completa | Evoluir por vários dias e contribuir para a guerra em janelas diferentes | Equilibrar oportunidades, encerrar a guerra e iniciar a temporada seguinte. |

### 2 · Fechar a primeira sessão da Academia

- **Ficha.** Sortear aldeia, clã elegível e uma das cinco naturezas ao confirmar a criação. Separar a chance de potencial de kekkei genkai do aprendizado de uma técnica. Começar com uma amostra pequena de aldeias e clãs no mesmo pátio. Sortear uma vez e salvar. Para fichas antigas, preencher somente os campos que faltam e preservar missão, aparência e saldo.
- **Primeira escolha.** A entrega do pergaminho libera Fluxo de Chakra no nível 2. Mostrar que a técnica está disponível, seu custo de 1 ponto de demonstração e o efeito esperado. Ao comprar, marcar como aprendida e debitar uma vez.
- **Exame.** Levar a técnica até o círculo de treino, ativá-la e receber graduação Genin. Usar luz no círculo e indicação de graduação desde o primeiro teste. A bandana 3D entra quando estiver pronta e servir nos dois penteados.
- **Aceite.** Terminar com ficha nova pelos controles normais. Fechar e voltar antes da compra, depois da compra e após o exame. Origem, jutsu, saldo e graduação devem continuar coerentes. Uma missão D basta apenas no protótipo; os requisitos da carreira serão balanceados mais tarde.

### 3 · Levar o duelo já validado para a primeira missão C

- Usar uma área de treino e um rival. Reutilizar o combo, a esquiva, a reação ao acerto e os jutsus validados no treino. Definir gasto de chakra, recuperação, tempo entre usos, derrota e reinício. Testar perseguição e esquiva com as velocidades aprovadas na rodada 1.
- Construir uma missão C curta com objetivo, encontro e retorno ao quadro. Um rival controlado pelo jogo já permite que Amom complete a missão sozinho.
- Codex 2 prioriza poses de preparação, ataque, impacto e recuperação. Um efeito simples precisa indicar alcance e direção. Se o jogador não entender por que foi atingido, revisar o sinal visual e o tempo do golpe antes de criar mais técnicas.
- **Aceite.** Amom reconhece a preparação do rival, consegue sair do alcance, contra-atacar, perder e tentar novamente. A missão concede a recompensa prevista uma vez.

#### Playtest obrigatório antes da guerra

Claude entrega a versão identificada e as evidências técnicas. Codex 2 entrega os clipes e seus tempos de contato. Amom joga pela câmera normal e registra cada linha como **aprovada** ou **precisa de ajuste**, anotando o momento em que algo falhou. O estado desta revisão é **aguardando playtest**.

| O que validar | Experiência que precisa funcionar |
|---|---|
| Movimento e câmera | Correr, pular, pousar e frear no quadro. Durante a luta, mudar de direção, acompanhar o rival perto de uma parede e esquivar lateralmente. |
| Coreografia e acertos | O rival anuncia o ataque com uma pose legível. Amom consegue esquivar, responder com soco e encadear chute. Um golpe fora de alcance erra; um golpe em contato gera uma reação e o dano correspondente. Conferir o instante de liberação do jutsu no vídeo em velocidade normal e, se houver divergência, quadro a quadro. |
| Cinco naturezas | Em cinco fichas de treino, acertar e errar o projétil de fogo, criar espaço com vento, recuperar-se de uma investida de raio que errou, barrar um disparo com terra e alcançar um alvo retardado por água. Conferir gasto de chakra, recarga e devolução da técnica emprestada. |
| Missão D e graduação | Aceitar o pergaminho, coletar, entregar, gastar o ponto em Fluxo de Chakra e fazer o exame Genin. Reabrir nas etapas de coleta e após a promoção; o objetivo, o saldo, a graduação e a recompensa única precisam permanecer corretos. |
| Missão C e revanche | Sair do quadro com objetivo claro, enfrentar um rival dentro da missão, perder, tentar de novo, vencer e voltar para receber a recompensa uma vez. Reabrir o jogo e conferir a conclusão. |

**Decisão.** A miniguerra só começa após o aceite de Amom para o conjunto acima. Se a esquiva parece correta no código, mas o jogador vê dano antes do contato, Claude e Codex 2 corrigem esse trecho e repetem o teste afetado. O primeiro duelo com Katon já pode ser entregue para feedback enquanto as outras naturezas e a missão C são produzidas.

### 4 · Dar peso às escolhas do ninja

- Organizar as técnicas por pré-requisito de XP, custo de aprendizado em pontos e custo de uso em chakra. Registrar fogo, vento, raio, terra e água e tabelas de afinidade configuráveis. A própria natureza tem aprendizado facilitado; a afinidade difícil custa mais. A vantagem de dano é uma decisão separada.
- Fazer primeiro uma árvore universal/elemental e uma pequena árvore de linhagem. Ambas gastam **o mesmo saldo**. Exemplo de experimento: personagens no mesmo nível e com três pontos enfrentam o mesmo rival. Um investe em técnicas comuns, outro em uma técnica ocular. Custos definitivos ficam para depois da comparação.
- **Aceite.** A interface explica o que falta para aprender. Um ninja sem linhagem consegue vencer e tem escolhas úteis. Comprar em uma árvore reduz imediatamente o disponível na outra, inclusive depois de reabrir. Se uma escolha resolver qualquer encontro, ajustar custo, alcance, recarga ou contra-ataque.

### 5 · Miniguerra solo após o aceite das mecânicas

Usar duas aldeias, aliados e rivais controlados pelo jogo e uma sessão proposta de 20–30 minutos. Reaproveitar a movimentação, os encontros e o sistema de objetivos aprovados. Usar um mapa simples e três operações:

1. Escoltar um mensageiro. Se ele chegar, a aldeia descobre a rota de reforços inimiga; se falhar, os reforços seguem pela rota original.
2. Com a informação, decidir entre interceptar os reforços ou proteger o posto aliado. Registrar o efeito concreto da escolha.
3. Jogar a batalha decisiva com a rota, os aliados ou os reforços resultantes. Mostrar o vencedor e quais operações contribuíram.

**Aceite.** Amom joga duas vezes, toma decisões diferentes e reconhece na batalha final uma consequência de cada percurso. Se o resultado parecer igual, revisar a ligação entre missões antes de expandir a escala.

### 6 · Validar uma dupla antes de ampliar o mundo

- Reutilizar o pátio e uma missão já testada. Conectar dois clientes, tornar movimento, salto, técnicas e objetivos visíveis aos dois. O servidor decide sorteio, acertos, evolução da missão e crédito individual.
- Testar duas interações simultâneas, saída durante a missão e reconexão depois da recompensa. Definir quem recebe crédito pela participação. Preservar o modo local para as próximas sessões solo de Amom.
- **Aceite.** Os dois veem o mesmo resultado e cada participante elegível recebe uma recompensa. Desconectar e voltar preserva a ficha. Só depois compensa multiplicar missões que dependem dessas regras.

### 7 · Expandir carreira, missões e aldeias

1. Entregar em pares uma promoção e a missão que passa a justificá-la. Estudante faz D supervisionada; Genin acessa D/C; Chūnin chega a B; Jōnin chega a A; Sensei e ANBU chegam a S. Expor os requisitos antes de o jogador investir tempo.
2. Para Chūnin, testar prova de equipe e missão de coordenação; para Jōnin, prova de liderança e uma missão de múltiplas etapas. Quando o percurso solo depender de aliados, testar companheiros controlados pelo jogo como opção de design.
3. Depois de Jōnin, dar uma escolha que apareça na jogabilidade: Sensei orienta e protege um esquadrão; ANBU faz reconhecimento e resgate. Entregar uma missão própria de cada caminho antes de ampliar o catálogo.
4. Autorizar arte de uma região quando houver percurso, objetivo e encontros que a utilizem. Construir primeiro um trecho de aldeia usado em missão, depois seus interiores e conexões. Reutilizar estruturas e testar com a câmera de jogo. Expandir aldeias, NPCs e opções cosméticas conforme o conteúdo precise deles.
5. **Aceite.** Um personagem sai da Academia e alcança as especializações seguindo requisitos visíveis. Nenhuma promoção exige missão inacessível à graduação atual. Jogadores de ambos os caminhos podem se qualificar para eventos. Quantidades acumuladas e recompensas por rank são ajustadas com o tempo de jogo observado.

### 8A · Sannin Lendário

- Implementar evento coletivo com uma missão na qual o servidor inteiro possa contribuir. Separar participação da elegibilidade para o título. Exibir vagas, critérios de pontuação, desempate e duração antes da disputa.
- Selecionar até três vencedores por servidor, conceder poderes temporários e expirar o mandato mantendo a conquista no histórico. Comparar as oportunidades de pontuar para Sensei e ANBU. Ciclos de 14 dias, três tentativas e um ciclo de intervalo para vencedores são propostas abertas.
- **Aceite.** Simular empate na terceira vaga, menos de três elegíveis e mudança de ciclo com um titular desconectado. Conferir que nunca existam mais de três títulos ativos e que o poder expire mesmo se o jogador voltar depois.

### 8B · Um Kage por aldeia

- Cada aldeia conduz seu torneio por habilidade antes da guerra decisiva. O vencedor representa a aldeia e escolhe uma prioridade concreta entre frentes disponíveis. Se o titular estiver ausente, a operação segue uma prioridade padrão previamente visível.
- Prototipar percurso de mobilidade/controle de chakra, arena todos contra todos com objetivo e duelos. Divulgar critérios e desempates. Testar orçamento equivalente de técnicas no torneio para que a disputa premie habilidade. Pesos das provas, frequência e poderes do cargo seguem abertos.
- **Aceite final.** Simular inscrição, classificação, empate, final, posse e sucessão no torneio seguinte. Conferir que o ex-titular perde as permissões de Kage e mantém o histórico. Jogar o caminho completo desde a Academia com as mesmas regras de save e recompensa.

### 9 · Temporada de vários dias e guerra por operações

1. **Crescimento.** Abrir a Academia e distribuir objetivos em janelas acessíveis. As atividades principais concentram os maiores ganhos; treino extra amplia o repertório. Testar se alguém com sessões curtas continua útil na guerra.
2. **Rivalidade.** Missões de escolta, reconhecimento e interceptação criam vantagens compreensíveis para outras partidas. Um jogador pode acompanhar depois como sua contribuição afetou o mapa.
3. **Liderança.** Resolver os torneios por aldeia e publicar a prioridade de cada Kage. Senseis orientam e protegem os esquadrões. ANBU podem obter informação e abrir rotas.
4. **Guerra.** Oferecer mais de uma janela por frente, esquadrões com o mesmo número de vagas e oportunidades de pontuação comparáveis entre aldeias de populações diferentes. O mapa recebe cada resultado uma vez. Publicar a condição de vitória e o desempate antes do início.
5. **Legado.** Registrar aldeia vencedora, líderes, feitos e cosméticos. Reiniciar os poderes competitivos e as graduações para a próxima geração. Decidir com Amom se o jogador poderá manter a identidade do ninja ou sortear clã e natureza novamente. Testar a virada em fichas de temporada separadas da ficha local de treino.

**Aceite.** Simular aldeias de tamanhos diferentes, jogadores em horários distintos, derrota seguida de retorno, repetição do mesmo resultado e virada com titulares desconectados. O mapa dá o mesmo vencedor a todos, o resultado final mostra as contribuições e o histórico pode ser consultado na temporada seguinte. Duração em dias, janelas, bônus e calendário de Sannin serão calibrados depois do piloto.

## Quando a arte entra

| Situação observada | Quem prioriza o quê |
|---|---|
| O jogador diz “demora para chegar”, “não consigo parar” ou “o salto flutua”. | Claude ajusta o controlador. Codex 2 pode continuar o acabamento em paralelo. |
| O modelo estático está próximo da referência, mas cabelo, gola ou bolsa somem à distância. | Codex 2 refina contraste e sombras e mostra antes/depois com a mesma luz e a câmera de jogo. Amom dá o aceite visual. |
| O novo estudante foi aprovado em frente, perfil e costas. | Codex 2 prepara rig, pesos, encaixe dos cabelos, Idle, deslocamento, SprintNinja e poses de salto/pouso. Claude integra a revisão em uma cópia testável e verifica o criador, a corrida e a missão antes de promover a versão. |
| O jogador vê o golpe, mas não entende quando esquivar. | Animação, efeito e janela de acerto entram na mesma rodada com os dois responsáveis. |
| Um mapa provisório funciona e será usado em várias missões aprovadas. | Codex 2 refina cenário e materiais. Claude valida a rota novamente com colisões e câmera reais. |
| O visual agrada, mas uma recompensa duplica, o save perde dados ou uma graduação trava. | Corrigir a falha antes de ampliar o conteúdo dependente dela. |

## Cadência de revisão

Claude entrega cada rodada com uma ação que Amom possa realizar, um registro curto do que foi testado e uma versão identificável. Codex 2 entrega fonte, GLB e prévia real quando houver revisão de arte. Amom devolve uma observação sobre sensação, legibilidade ou progressão. O coordenador transforma essa observação no próximo pedido e registra quais números passaram de hipótese para decisão.

As decisões urgentes são velocidade, frenagem, arco do salto e aprovação visual do estudante. As próximas são custo do primeiro jutsu, clareza do exame e leitura do combate. Percentuais de linhagem, histórico definitivo de missões e regras competitivas ganham valores quando houver encontros e jogadores suficientes para compará-los.

---

## Estado das entregas

### Rodada 2 · Duelo animado + Academia até Genin — entregue em 10/12/2026, aguardando playtest de Amom

Versão: `Shinobi-World_rodada2` (Godot 4.3 stable, GL Compatibility), sobre a rodada 1, com o pacote `primeiro_duelo_integracao` e a revisão de cores `cor_v03` do Codex.

**O que passou (524 verificações no motor).**
- Combate: V02 no jogador, na prévia e no criador; Idle/Run/SprintNinja e demais clipes do rival convertidos para o esqueleto da V02 (juntas coincidem, eixos locais diferem até 178°; pés, mãos e cabeça com desvio 0,000 m). Rival com o próprio GLB e clipes reais. Soco com contato em 0,250 s e emenda em 0,417 s (K durante o soco sempre sai), chute com contato em 0,333 s e recuo de 1,39 m, reação do rival (CounterImpact/HitReact) e do estudante ao apanhar (DeflectedRecoil, clarão, 0,35 s). Katon com selo e saída do osso Head no tempo do pacote; queimadura de 8 de dano em 2 s. Movimento igual à rodada 1 (4/8 m/s, salto 1,16 m, frenagem 0,73 m).
- Academia: menu Singleplayer (Novo jogo/Continuar com resumo, confirmação ao sobrescrever); origem (aldeia, clã, natureza, potencial de linhagem) sorteada uma vez; compra única de Fluxo de Chakra (T) após a entrega; exame Genin no círculo de luz (R/1 fora do duelo); recargas antes e depois da compra e após o exame; fichas antigas (v1 e rodada 1) que já entregaram o pergaminho chegam a Genin sem pagar de novo.
- Cores V03: mesmos clipes e durações da V02; a roupa padrão "Verde-petróleo e laranja" usa os tons da V03.

**Provisório.** Coque da V02 é o coque antigo escalado; o rosto pintado escurece a esclera em peles escuras; esquiva para frente/trás usa DodgeL; instantes de RivalMelee/RivalRanged e das técnicas das outras naturezas foram estimados; o Katon viaja a 13 m/s (na tomada, 4,5 m/s); bandana 3D ainda não existe (graduação só no HUD); origens são de demonstração.

**Próximo marco.** Shuriken e kunai no duelo, depois a primeira missão C (etapa 3).

### Rodada 1 · Movimento + Duelo de Treino Solo — entregue em 10/12/2026

Versão: `Shinobi-World_rodada1` (Godot 4.3 stable, GL Compatibility), sobre a entrega com criador, GLBs e missão D.

**O que passou (testes automáticos no motor, 283 verificações).**
- 1A Controle: andar 4,00 m/s e correr 8,00 m/s medidos nos eixos e na diagonal (sem vantagem na diagonal); 0 → 8 m/s em 0,25 s; frenagem de 8 m/s em 0,73 m; salto parado com ápice 1,16 m e 0,63 s no ar; Espaço segurado dá um salto só; sem segundo impulso no ar; salto correndo mantém 8 m/s e corrige a trajetória no ar; saltos contra cerca, entrada sul, prédio e quadro ficam no pátio sem travar; correr até o quadro, soltar Shift, parar e aceitar com E.
- 1B Duelo: rival no pátio (E para desafiar); aviso de golpe de perto (círculo vermelho + "!", 0,7 s) e de disparo ("!" violeta + linha de mira, 0,8 s); esquiva lateral evita o golpe; rival fica "Aberto!" e o soco vira contra-ataque (×1,5); soco encadeia chute; golpe fora de alcance erra; disparo acerta parado e passa por baixo de quem salta; vida, chakra, recarga na tela; vitória, derrota e revanche por E; X sai do treino.
- 1C Naturezas: sorteio da natureza na confirmação da ficha; ficha anterior recebe natureza uma única vez e mantém XP, pontos, aparência e missão; Katon acerta parado e erra quem sai da linha; Fūton empurra de 1,8 m para 7,1 m; Raiton avança 4,4 m e acerta, e ao errar deixa 0,75 s de recuperação parada; Doton bloqueia o disparo e some em 6 s; Suiton deixa o rival a 1,44 m/s (normal 3,2). Em cada ficha: gasto de chakra, recarga, recusa sem chakra e técnica devolvida (não aprendida) ao sair.
- Ficha e missão: duelos não gravam nada; pergaminho coletado continua coletado; a entrega paga 100 XP e 1 ponto uma vez.

**O que Amom ainda precisa experimentar.** Sensação de 4/8 m/s, frenagem e arco do salto; se o aviso de 0,7 s dá tempo de esquivar; se o contra-ataque é perceptível; alcance e custo de cada técnica (use F6 no pátio para treinar com as outras quatro naturezas sem mudar a ficha). Respostas curtas servem: "demora a arrancar", "passo do quadro", "o salto flutua", "a câmera perde o chão", "não vejo o golpe vindo".

**Provisório.** Golpes, esquiva, salto, reações e lançamento usam poses procedurais sobre Idle/Run do estudante atual; corrida rápida usa Run acelerado (SprintNinja não está no GLB). Efeitos das técnicas são formas simples. O vídeo da demonstração fica para a V02 animada, a pedido de Amom.

**Próximo marco.** Integrar a V02 animada do Codex 2 (Lote 1) no duelo e gravar a demonstração; depois a etapa 2, Fechar a primeira sessão da Academia (aldeia e clã, compra de Fluxo de Chakra, exame Genin).
