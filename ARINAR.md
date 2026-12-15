# Soulgate Aventura • Arinar

Extraia o ZIP em uma pasta nova. No gerenciador da Godot 4.7, importe o arquivo project.godot dessa pasta. Aguarde a primeira importação terminar. Esta versão mantém o nome do projeto e o sistema de saves. Se você já joga no mesmo aparelho, faça uma cópia do save antes de testar alterações.

## Para ver a vila

(14/12: o botão **Visitar Arinar** saiu da tela inicial a pedido do dono; a cena aventura/passeio_arinar.tscn ficou só para o teste validar_arinar.) O passeio usa a vila da campanha, sem carregar o personagem, as missões ou os inimigos. O botão com o nome do lugar troca entre fonte, mercado, Guilda, Ponte Velha e vista panorâmica. O relógio alterna entre amanhecer, meio-dia, tarde, pôr do sol e noite. Oculte o painel para tirar fotos e toque na imagem para recuperá-lo. **Voltar** retorna ao título.

Experimente o mercado às 17h30 e a fonte às 22h. Para explorar a pé, use **Jogar**. No menu da campanha, experimente **Opções → Estilo → Desenho** para contornos leves e tons em faixas. O estilo Normal mantém as mudanças de cenário e luz. A opção Leve desativa sombras solares, brilho de pós-processamento, pétalas e vaga-lumes. Em **Opções → Shaders** dá para desligar brilho, pétalas, vaga-lumes, filtro Desenho e o sombreado de desenho do herói. O passeio usa as preferências de qualidade, sem o filtro Desenho da campanha.

## Projeto e atualização

Na campanha, salte e role com Thalion, depois levante o escudo. Os pesos da cintura são ajustados só na instância do herói. O modelo original permanece disponível. As treliças receberam fundo opaco, as varandas ganharam piso e apoios e os mastros da feira foram retirados.

A arte adicional inclui o mosaico, a fonte, a decoração das bancas, seis árvores com colisão de tronco e trajes de 13 moradores. O jogo verifica se esses arquivos estão presentes. Sem eles, usa os modelos e o piso originais, mantendo as correções de encaixe e das casas.

O ZIP completo já contém a arte. Para reconstruí-la a partir do código com Python, NumPy, Pillow e Godot, execute na diretório do projeto.

```
python ferramentas/aventura/trajes.py
python ferramentas/aventura/ladrilhos.py
python ferramentas/aventura/jardins.py
godot --headless -s ferramentas/aventura/gravar_jardins.gd
godot --headless --import
```

O comando atualizar do Termux recupera a versão da main. Para testar outra versão sem sobrescrever os arquivos, abra o ZIP em uma pasta separada.

## Verificação

Para verificar 104 poses, use `godot --headless -s res://teste/validar_encaixes.gd`. Com a Godot 4.7.2, rode `godot --headless --import` e depois `godot --headless -s res://teste/validar_arinar.gd`. O teste percorre cinco vistas, cinco horários e três perfis de qualidade. Verifica parâmetros, distância livre, grupos de efeitos e carregamento dos shaders. Confira também o console para erros de compilação.

A validação sem janela não comprova a aparência da imagem nem o desempenho no Android. Os testes de campanha existentes podem apagar saves de teste. Execute-os somente com um perfil isolado.
