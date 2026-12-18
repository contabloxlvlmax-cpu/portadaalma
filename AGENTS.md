# Soulgate Aventura — regras para agentes de IA

Este arquivo vale para qualquer agente que mexer neste repositório (Claude, Codex/ChatGPT, Jules/Gemini, outros).
Leia inteiro antes de começar. A história completa do projeto está em `CONTEXTO.txt` (longo; leia a parte que
tiver a ver com a sua tarefa e as últimas seções).

## O que é
- RPG de ação 3D para celular Android (tela ~2400x1080, toque), feito em **Godot 4.7.1** com **GDScript**.
- Cena principal: `aventura/inicio.tscn` → abertura (lore) → Guilda → vila de Arinar.
- O dono do projeto não programa. Ele testa no celular com o comando `atualizar` no Termux, que faz
  `git fetch` + `reset --hard` na branch `main`. **Tudo o que entra na `main` vai direto para o celular dele.**

## Onde fica cada coisa
| Pasta / arquivo | O que tem |
|---|---|
| `aventura/` | Cenas e scripts do jogo: `heroi.gd` (herói), `inimigo.gd`, `arinar.gd` (vila), `guilda.gd`, `salao.gd`, `missoes.gd`, `hud.gd`, `controles.gd` (botões de toque), `camada_corpo.gd` (olhar/inclinar/IK), `reencaixe.gd` (converte animações para o esqueleto do herói) |
| `aventura/modelos/anim/*.glb` | Bibliotecas de animação por classe ("av/av_parado", "av/av_golpe_a"...) |
| `modelos/` | Modelos 3D. `heroi.glb` = protagonista (esqueleto Mixamo próprio). `guardiao.glb` = inimigos Guerreiro |
| `data/*.json` | Dados: `classes.json`, `missoes.json`, itens etc. Prefira mudar dados aqui a mudar código |
| `scripts/` | Autoloads e sistemas gerais (`estado.gd` = save, `itens.gd`, `efeitos.gd` = sons, `graficos.gd`) |
| `teste/` | Testes automáticos (`teste_*.tscn`) e ajudantes de foto (`_estudio_heroi.tscn`, `_foto_anim.tscn`) |
| `ferramentas/` | Scripts de Blender/Python que geram modelos e sons. Não rodam no jogo |

## Regras
1. **Português do Brasil** em nomes, comentários, textos do jogo e mensagens de commit.
2. **Nunca** coloque tokens, senhas ou chaves em arquivos ou commits.
3. Trabalhe numa **branch própria** (`codex/<tarefa>`, `jules/<tarefa>`, `claude/<tarefa>`) e abra um **pull request**.
   Não faça push direto na `main`, a não ser que o dono peça.
4. **Pull requests pequenos**, uma tarefa por vez. Antes de começar, veja `TAREFAS.md`: se outra IA está mexendo
   nos mesmos arquivos, escolha outra coisa ou espere.
5. Ao terminar, **acrescente uma seção curta no fim do `CONTEXTO.txt`** dizendo o que mudou, quais arquivos e
   como testar. Atualize sua linha em `TAREFAS.md`.
6. Não apague nem renomeie arquivos `.glb`, ossos de esqueleto, nomes de animação ("av/...") ou chaves do save
   (`scripts/estado.gd`) sem necessidade: outras partes dependem deles. Saves antigos têm que continuar abrindo.
7. Não mexa na pasta `.godot/` nem em arquivos `.import` (o Godot gera sozinho).
8. Pense no celular: nada pesado por quadro, poucos objetos novos, sem shaders caros. Todo controle novo precisa
   de botão de toque (`aventura/controles.gd`) e, se der, tecla (`aventura/teclado_mouse.gd`).
9. Mudanças que o dono pode não gostar (visual, sons, falas, história) têm que ser fáceis de desfazer.
10. A história (lore) está decidida e copiada em `LORE.md`. Não invente personagens, nomes ou eventos novos da
    história principal; missões pequenas e falas de figurantes podem.

## Como testar
Precisa do Godot 4.7.1. Depois de adicionar arquivos novos (modelos, sons, imagens), importe uma vez:
```
godot --headless --path . --import
```
Testes (cada um termina imprimindo `TESTE OK` ou mostra o erro):
```
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 640x360 res://teste/teste_luta.tscn
```
Os principais: `teste_luta`, `teste_prologo`, `teste_treino`, `teste_missoes`, `teste_arinar`, `teste_inicio_abertura`.
Sem tela (sem xvfb) use `--headless` no lugar de `--rendering-driver opengl3`. Para ver o resultado,
`teste/_estudio_heroi.tscn` tira fotos do herói em poses (variáveis `SHOTS` e `POSES`; veja o topo do script).
Se você não conseguir rodar o Godot no seu ambiente, diga isso no pull request.

## Lore
A história do jogo está em `LORE.md`. Leia antes de escrever falas, missões ou áreas novas, e não contradiga o que está lá.

## Fotos de teste
Tire fotos com `--rendering-driver vulkan` (igual ao celular). No `opengl3` o chão sai quase branco, mas é só no teste.

## Texturas 3D (17/12/2026)
Os `.import` das texturas 3D vão no git (VRAM comprimida + mipmaps). Textura 3D nova: copie o `.import` de uma textura vizinha (troque só os caminhos) ou use compress/mode=2, mipmaps/generate=true, detect_3d/compress_to=0. Sem isso o celular fica lento.
