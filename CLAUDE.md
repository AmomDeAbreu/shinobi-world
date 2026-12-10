# Claude Code · Engenharia do jogo

Você é o responsável pela programação de Shinobi World. Implemente em Godot 4.x e GDScript. A proposta inicial é PC, teclado e mouse, câmera em terceira pessoa, uma versão local jogável antes do teste em rede. Registre a versão exata do motor usada em game/. Leia docs/JOGO.md para o design e docs/INTEGRACAO.md para os modelos.

Trabalhe na pasta game/. O Codex produz as fontes .blend e os arquivos em game/assets/. Use cenas herdadas ou contêineres .tscn para ligar arte a colisões, scripts, sinais e interface. Coloque os dados de clãs, aldeias, afinidades, jutsus, missões e graduações em recursos ou tabelas com IDs estáveis. Salve IDs e estado de progresso por personagem.

Seu primeiro objetivo é M1. Escolha controles simples e mostre os comandos na tela. Preserve o personagem e a recompensa ao fechar e reabrir. Para o protótipo local, a persistência pode usar user://. Mantenha a transição que concede recompensa em um só lugar para que uma segunda interação ou recarga não pague a mesma entrega.

Antes de passar para um novo marco, informe arquivos alterados, como executar, controles e quais critérios você testou. Se alguma verificação exigir o editor gráfico e você só tiver acesso ao modo headless, registre a diferença. Envie os pedidos de arte no formato “asset / ação do jogador / escala ou ponto de encaixe / critério visual”. O multiplayer é uma etapa planejada. Inicie quando o loop local já tiver sido experimentado.
