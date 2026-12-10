# Contrato de integração · Lote 01

## Arquivos e escala

Os caminhos abaixo partem de game/, futura raiz do projeto Godot. As peças usam metros, eixo Y para cima nos GLBs e orientação frontal do estudante em +Z. Na pose de repouso, o pivô do estudante fica entre os pés. Ao alinhar rotação e movimento, use o eixo frontal visual. Deixe a escala do modelo em (1, 1, 1).

| Recurso em game/ | Conteúdo conferido no GLB | Uso |
| --- | --- | --- |
| assets/characters/student.glb | 15.418 triângulos, 13 ossos, 3 malhas, animações Idle e Run | Estudante modular. Altura de aproximadamente 1,57 m com franja. |
| assets/characters/hair_topknot.glb | 1.638 triângulos, malha rígida Hair_Topknot, pivô no osso Head | Segundo cabelo. Ocultar Hair_Swept e instanciar esta peça no encaixe de Head. |
| assets/environments/academy_court.glb | 7.556 triângulos, conjuntos Courtyard, Academy, Noticeboard, Fence e Garden | Pátio de 14 × 11 m, prédio exterior, caminho, árvores, cerca e quadro. |
| assets/props/mission_scroll.glb | 312 triângulos, malha MissionScroll com 0,28 m de comprimento | Coletável independente. Um marcador visual pode sinalizar o item à distância. |

Os quatro arquivos .blend correspondentes estão em art/source/, fora da pasta game/. Os GLBs levam materiais de cor sólida e podem ser usados diretamente. A prévia usa iluminação de estúdio. O mapa precisa de câmera, luz e ambiente próprios no motor.

## Personagem e customização

- O nó da armadura exportada é StudentRig. Identifique o Skeleton3D e o AnimationPlayer na cena importada. Os nomes das malhas são Body, Face e Hair_Swept. A malha Face inclui cabeça, olhos e detalhes faciais.
- A hierarquia tem Hips → Spine → Head, dois pares UpperArm_L/R e Forearm_L/R e duas cadeias Thigh_L/R → Shin_L/R → Foot_L/R. Cada peça do corpo usa pesos de skin para acompanhar o osso correspondente.
- Idle dura 1,25 s e Run aproximadamente 0,67 s. As pontas dos dois clipes coincidem. Marque-os para repetir na importação ou na configuração das animações. Run é uma corrida no lugar. O controlador movimenta a cápsula.
- Franja: mostrar Hair_Swept e ocultar ou retirar o coque. Coque: ocultar Hair_Swept e montar hair_topknot.glb como filho de um BoneAttachment3D associado a Head com transformação local identidade. A posição de repouso desse osso é (0, 0.81, 0) em relação à origem do modelo no glTF. O pivô do acessório já inclui a compensação; aplique uma vez o encaixe.
- Procure os materiais pelo nome da superfície. Skin está no corpo e no rosto. Para mudar a cor da pele, ajuste os dois. Jacket altera a roupa, Iris os olhos, Hair e Hair_Glint a franja. O coque tem Hair, Sash e Bronze; a sobrancelha da malha Face também usa Hair. Duplique os materiais por personagem antes de recolorir. Uma instância não deve alterar a cor das outras.
- As duas combinações da prévia mostram o mesmo rig com materiais recoloridos. Somente a geometria do cabelo é trocada.

## Posicionamento da missão

Coordenadas sugeridas do Godot em metros, na ordem X, Y, Z. A origem do mapa está no meio do pátio, ao nível da areia.

| Ponto | Posição | Uso no M1 |
| --- | --- | --- |
| Nascimento | (0, 0.08, 3.8) | Voltar o estudante para o prédio, que fica em Z negativo. |
| Interação no quadro | (3.30, 0.90, 1.05) | O quadro ocupa aproximadamente X de 2.24 a 4.36 e Z de 0.32 a 0.84. Uma Area3D diante dele aceita e entrega a missão. |
| Pergaminho | (−2.58, 0.04, −0.28) | Espaço aberto ao lado dos postes de treino. Instanciar o objeto uma vez enquanto faltar a coleta. |
| Círculo do exame | (1.40, 0.05, 2.65) | Mostrar após aprender Fluxo de Chakra. O espaço comporta um círculo de raio 0,75 m. |

Use um piso simples de 14 × 11 m com topo em Y = 0. Para colisões estáticas, o Claude pode gerar formas trimesh na cena de integração para Academy, Fence, Garden e Noticeboard ou montar formas simples equivalentes. Mantenha a entrada sul, o quadro e o caminho até o pergaminho alcançáveis. Um volume de retorno sob o pátio pode recolocar o estudante no ponto inicial. Separe a área de interação do volume sólido do quadro.

## Verificação da entrega

GLBs reimportados no Blender 4.3.2. Conferidos os nomes de malhas e materiais, o esqueleto, os pesos exportados, a presença de movimento nos dois clipes e a coincidência do primeiro e do último quadro. O coque foi encaixado e verificado em duas poses de Idle a partir das exportações. A inspeção no motor, a colisão, os controles, a troca de aparência na interface e o ciclo completo de missão são o aceite do Claude no M1.

Referência técnica: [importação de modelos 3D no Godot](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html).
