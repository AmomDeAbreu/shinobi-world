# Shinobi World

Kit inicial do RPG ninja de Amom. Abra esta pasta como a raiz do repositório `shinobi-world`. O primeiro marco de programação é jogar uma missão de estudante no pátio da Academia.

## Criar os dois projetos

| Tela | Preenchimento |
| --- | --- |
| Codex · Criar projeto | Em **Nome do projeto**, escreva **Shinobi World — Arte 3D**. Em **Pastas de origem**, adicione a pasta descompactada **Shinobi-World**, se ela estiver disponível no computador. Use o conteúdo de **AGENTS.md** nas instruções do projeto. |
| Claude · Novo projeto | Em **Nome**, escreva **Shinobi World — Desenvolvimento**. Em **No que você quer trabalhar?**, cole o texto abaixo. Em **Contexto**, anexe **CLAUDE.md**, **docs/JOGO.md** e **docs/INTEGRACAO.md**. Para programar, abra a raiz do mesmo repositório no Claude Code. |

**Texto para o campo do Claude**

> Desenvolver em Godot 4 e GDScript um RPG ninja 3D em terceira pessoa para PC. O jogador cria um personagem chibi, sorteia sua origem e começa na Academia. Você cuida da programação, dos controles, das missões, da progressão, da persistência, da interface funcional e, depois, do multiplayer. O Codex entrega os modelos, animações e recursos visuais. Comece pelo marco M1 do arquivo docs/JOGO.md. Use os modelos e os nomes reais do contrato em docs/INTEGRACAO.md.

O contexto de um projeto do Claude ajuda nas conversas. Para editar os arquivos do jogo, o Claude Code precisa ter acesso ao checkout. No Codespaces, use a pasta do repositório. Se usar cópias locais diferentes, faça commit e sincronize a mesma alteração antes de passar a tarefa.

## Conversas

| Conversa | Como usar |
| --- | --- |
| Codex · 01 Direção de arte e integração | Esta conversa pode cumprir o papel. Aqui Amom decide a referência, aprova a aparência, escolhe prioridades e encaminha os pedidos de arte que vierem do Claude. |
| Codex · 02 Produção 3D | Produz personagens, roupas, cenários, objetos, animações e efeitos em lotes pequenos. Recebe um pedido com uso em jogo, entrega arquivos e prévia. Abra quando começar a próxima encomenda. |
| Claude · 01 Desenvolvimento | Implementa uma funcionalidade por vez e devolve o que foi testado e os pedidos de arte. |

Esses nomes são papéis de conversas que você cria nos projetos. Fazer a passagem pelo Git permite manter só uma conversa trabalhando em cada arquivo por vez.

## Primeira mensagem para o Claude Code

> Leia CLAUDE.md, docs/JOGO.md e docs/INTEGRACAO.md. Implemente M1 em game/, criando o project.godot e uma cena principal. Quero andar em terceira pessoa com o estudante no pátio da Academia, alternar os dois cabelos, escolher cores e confirmar a criação. Sorteie uma vez clã, aldeia, natureza e potencial hereditário. No nível 1, aceite no quadro a missão D “O pergaminho perdido”, encontre o pergaminho, entregue-o, receba XP e um ponto, aprenda Fluxo de Chakra e faça o exame prático de Genin. Siga os critérios de aceite do M1. Use os GLBs existentes e colisões simples. Execute os testes que seu ambiente permitir e diga como abrir a cena e jogar. Devolva eventuais pedidos de arte com o caminho do asset e o motivo.

## Primeira mensagem para a produção 3D, depois de experimentar M1

> Leia AGENTS.md e docs/INTEGRACAO.md. Use o estudante e o pátio já aprovados como referência de escala. Produza a bandana de Genin, modular para o osso Head, e uma prévia aplicada nos dois cabelos. Use um símbolo geométrico original e verifique a leitura pela câmera de terceira pessoa. Entregue a fonte .blend, o .glb e atualize o contrato. A faixa será equipada ao concluir o exame.

## O que já dá para abrir

- **art/source/** contém os quatro modelos editáveis em Blender.
- **game/assets/** contém os quatro arquivos GLB para o motor.
- **docs/PREVIA.jpg** mostra o estudante, sua variação de cabelo e a arena de treino, renderizados a partir dos arquivos 3D.
- **docs/JOGO.md** contém as regras autorais propostas, o primeiro marco e o roteiro de expansão.
- **docs/INTEGRACAO.md** especifica caminhos, escala, nomes, animações e colocação dos objetos.

Esta entrega é o ponto de partida da arte. A cena executável, a interface de criação, o controle do personagem e as missões entram com a implementação de M1 pelo Claude.
