# Quadro de tarefas (quem está fazendo o quê)

Cada IA escreve uma linha antes de começar e muda o estado quando terminar.
Estados: `fazendo`, `PR aberto`, `feito`. Não pegue uma tarefa ou arquivos que outra IA está usando.

| Quem | Tarefa | Arquivos principais | Estado |
|---|---|---|---|
| Claude | Modelo novo do protagonista com esqueleto próprio | `modelos/heroi.glb`, `aventura/heroi.gd`, `aventura/reencaixe.gd` | feito |
| Codex | Arinar, janelas, feira e encaixe do herói | `aventura/arinar.gd`, `aventura/heroi.gd`, arte e testes | feito (PR #1 juntado) |
| Claude | Prólogo da lore (lanternas, chamas, Carrasco, cripta, partida, abertura nova) | `aventura/prologo.gd`, `aventura/cripta.gd`, `aventura/carrasco.gd`, `data/missoes.json` | feito |
| Claude | Estrada do Leste (primeira área do Ato 1) | `aventura/estrada_leste.gd`, `ferramentas/aventura/estrada_*.py`, `aventura/arinar.gd` (AREA) | feito (falta a lore da área) |
| Codex | Lanterna de ritual 3D | `modelos/lanterna_ritual.gltf` | feito (PR #2 integrado) |
| Codex | Festa, câmera do rio e ADM | `aventura/prologo.gd`, `aventura/hud.gd`, `aventura/guilda.gd`, lanterna | feito (PR #3 integrado) |
| Codex | Visual da Estrada do Leste | `aventura/estrada_leste.gd`, `aventura/detalhes_estrada.gd` | feito (PR #4 integrado) |
| Codex | Preparativos da festa | prologo.gd, missoes.gd, estado.gd, arinar.gd, hud.gd, dia_noite.gd, missoes.json e teste do prólogo | feito |
| Codex | Conversas por horário | arinar.gd, guilda.gd e falas | feito |
| Codex | Parry e magia do Abissal | esqueleto.gd e efeitos | feito |
| Codex | Quarto do Thalion | guilda.gd, quarto.gd, guia.gd e testes | feito |
| Codex | Reconstrução do mezanino | quarto.gd, guilda.gd e teste do quarto | feito |
| Codex | Sótão da Guilda | quarto.gd, guilda.gd e testes | feito |
| Codex | Sombras e Parede dos Nomes | project.godot, estado.gd, arinar.gd, prologo.gd e testes | feito |
| Codex | Voo da abertura | abertura.gd, arinar.gd e teste da abertura | feito |
| Claude | Capa nova da tela inicial (Arinar de longe + mergulho até a Guilda) | `aventura/inicio.gd`, `teste/teste_inicio_abertura.gd`, `teste/_foto_capa.gd` | feito |
| Codex | Capa no APK | inicio.gd, abertura.gd e teste da capa | feito |
| Codex | Kit inicial da Mirtes | heroi.gd, GLBs e teste de encaixes | feito |
| Codex | Visual do kit inicial | heroi.gd e validar_encaixes.gd | feito |
| Codex | Zoom por pinça | camera.gd, controles.gd, teclado_mouse.gd, guilda.gd e teste | feito |
| Codex | Espada clássica | heroi.gd e validar_encaixes.gd | feito |
| Codex | Noite em Chamas | prologo.gd, ruínas, áudio e teste da missão | feito |
| Codex | Meteoros de Arinar | prólogo, missões, ruínas e teste | feito |
| Codex | Guia das lanternas | estado.gd, arinar.gd, prologo.gd e teste | feito |
| Codex | Espadas e círculos | magia_sombria.gd, abismo.gd, esqueleto.gd, carrasco.gd e teste | feito |
| Codex | Vídeo dos meteoros | meteoros.gd, prologo.gd, vídeo e teste | feito |
| Codex | Idiomas em prévia | tradução, configuração e testes | em revisão |
| Codex | Clareira e revisão de idiomas | inicio.gd e catálogo | em revisão |
| Codex | Interação no PC | teclado, HUD e teste | feito |
| Codex | Guia no PC e distância | teclado, HUD, Arinar e Guilda | feito |
| Claude | Otimização de emergência (texturas comprimidas, gráficos Médio/Leve mais leves, partículas e inimigos longe) | `aventura/graficos.gd`, `aventura/arinar.gd`, `project.godot`, `.gitignore`, `.import` das texturas 3D | feito |
