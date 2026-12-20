# Changelog

## 1.8.5

- Rota: receitas que um guia escreve de forma diferente do jogo (p. ex. “Ombreiras de Lã com Costura Dupla”) agora mostram o nome do jogo, e clicar nelas volta a abrir a janela de profissão

## 1.8.4

- Mapa-múndi e minimapa: agora só aparecem Herborismo e Mineração, Esfolamento saiu do mapa; clicar em uma área de esfolamento da rota apenas abre o mapa
- Filtro “Profissões aprendidas (melhor personagem)”: a nota agora diz que seu personagem atual conta primeiro e o melhor só se o seu não tiver a profissão

## 1.8.3

- Rota: com vários personagens selecionados (p. ex. “Todos os personagens (profissões aprendidas)”), a habilidade e os passos agora são os do personagem com que você está jogando, se ele tiver a profissão, em vez dos do personagem com a maior habilidade; profissões que só outro personagem tem continuam mostrando a rota desse personagem

## 1.8.2

- Mapa-múndi: quando vários minérios compartilham um ponto de surgimento, a cor mais útil agora fica por cima (o cobre laranja não fica mais escondido sob o estanho vermelho)

## 1.8.1

- Atualizado para WoW Forever 1.60.2 (também listado para 1.60.2 no CurseForge)
- Banco: o que foi retirado para outro personagem não é mais oferecido repetidamente; os itens retirados completam pilhas existentes nas bolsas em vez de criar novas
- Correio: barras e outros produtos intermediários agora também são sugeridos a personagens que não podem fabricá-los (p. ex. barras de cobre para um personagem sem Mineração)
- Mineração: clicar em uma barra na rota ou na lista de materiais abre a fundição
- "Caminho calculado mais barato": materiais restantes que nenhuma rota usa mais são aproveitados em algumas fabricações extras quando vale a pena ("Tentativa com estoque"); a dica mostra a chance de um ponto de perícia e os valores
- As poções de cura descoloridas não são ensinadas pelo instrutor: marcadas como "Falta a receita", a dica e um clique mostram quem as ensina

## 1.8.0

- Aba Personagens agrupada por facção: sua facção no topo ("contam"), depois a outra com título próprio; personagens por nível e depois os bancos de guilda de cada facção
- Cada personagem tem fundo na cor da facção e o estandarte da facção (bancos de guilda: um tabardo)
- Os menus de seleção (guia, filtro) usam a moldura do jogo e o fundo da janela, com linhas alternadas

## 1.7.1

- Correio: o destinatário agora é preenchido com o nome completo, incluindo o sobrenome, para a carta chegar
- O assunto não fica mais vazio ao clicar de novo
- O envio automático agora é opcional ("Enviar correio automaticamente" na aba Configurações, desligado por padrão); senão "Anexar para …" só anexa e você envia com "Enviar"

## 1.7.0

- Ajuda no banco e na caixa de correio (aba Configurações, desligada por padrão): no banco, uma janela lista o que este personagem precisa para as profissões e o que seus outros personagens precisam do seu banco; "Retirar tudo o que é necessário" coloca nas bolsas
- Na caixa de correio: o que seus outros personagens ainda precisam e você tem sobrando nas bolsas; um clique anexa e envia ("Enviar para …"), tudo de uma vez ou um único material; o que foi enviado conta na hora para o destinatário
- Ao retirar ou enviar, o botão vira "Parar"

## 1.6.0

- Nova aba "Configurações": filtro, "Só pendentes", qual estoque conta, excluir profissões de coleta, destaque e som; o cabeçalho de rota e materiais ficou mais enxuto
- Escolha quais materiais contam como disponíveis: todos os personagens da facção, só o personagem atual (bolsas, banco, correio) ou só as bolsas dele
- As rotas calculadas se atualizam alguns segundos depois de saquear, subir um ponto ou aprender uma receita, em segundo plano sem travar (aguardando durante o combate); botão "Recalcular rotas" na rota
- O custo de compra agora fica fixo embaixo em rota e materiais
- Shift+clique em um material pesquisa-o na casa de leilões ou o insere no chat, como nas bolsas
- As rotas calculadas usam melhor o seu estoque: materiais que acabariam de qualquer forma não contam mais como grátis, assim receitas mais baratas são escolhidas
- Receitas de instrutor só são sugeridas a partir da perícia em que o WoW Forever as ensina (ex.: Poção de Cura a partir de 110); seções de guias adotadas também respeitam isso
- Corrigido: uma receita aprendível logo abaixo da sua perícia era sugerida como se o molde fosse grátis
- Corrigido: a rota combinada no mapa não era atualizada após novos pontos de coleta aprendidos
- Os botões de seleção agora sempre aparecem destacados

## 1.5.1

- "Só pendentes" agora oculta por completo as profissões com perícia 300
- Receitas que faltam mostram onde obtê-las: vendedor mais próximo, missão e quem a oferece, ou inimigos e áreas onde elas caem
- Clique em uma receita que falta: ponto de rota até o vendedor ou, se não houver, até quem oferece a missão ou um inimigo que a deixa cair; cada clique seguinte vai ao próximo
- Muito mais receitas de vendedores do WoW Forever têm preço e são consideradas nos caminhos calculados, cujas recomendações podem mudar
- Receitas e reagentes atualizados com os dados de jogo atuais do WoW Forever; locais, vendedores e áreas de coleta também
- Se o local exato não for conhecido, aparecem o nome e, se disponível, a área, sem ponto de rota

## 1.5.0

- Áreas de coleta: em Herborismo, Mineração, Esfolamento e Pesca a rota mostra os melhores mapas para sua perícia atual por densidade e proximidade, com a faixa em que compensam e coloridos pela dificuldade. Clique abre o mapa, clique direito oculta tudo
- Mapa-múndi: pontos de surgimento e rota para suas profissões de coleta em cada mapa de zona e no minimapa; ervas como quadrados, minério como losangos
- Painel no mapa (botão no canto inferior esquerdo): ligar Herborismo e Mineração, rota conjunta para ambas, materiais individuais com ícone e cores de perícia (cinza a vermelho)
- Ao passar sobre uma zona no mapa-múndi aparece a faixa de perícia das suas profissões de coleta
- Locais que faltam nos dados são aprendidos ao coletar
- Pesca: faixa de perícia por zona e recomendação da zona mais exigente onde você ainda pesca com segurança
- Instrutores: muitos instrutores que faltavam adicionados (outros títulos, instrutores do WoW Forever); ensinam um nível acima do Classic, como visto no jogo
- Clique em um instrutor ou material: ponto de rota e mapa no mais próximo, cada clique seguinte vai ao próximo ("instrutor 1 de 18")
- Aba do BerufeTracker na janela de profissões (ao lado da aba do ATT): encaixa a rota da profissão aberta ao lado
- Brilho e som só para profissões de coleta aprendidas; cadáveres esfoláveis com saque são reconhecidos; funciona com a pausa de PNJ do PÄNIK
- Dica de inimigos: "Esfolamento" na cor de perícia para essa fera; feras não esfoláveis não mostram mais couro
- A dica de ervas e minério mostra a chance atual de um ponto de perícia
- A barra de ponto de rota agora fica ao lado do minimapa
- Clique em uma etapa da rota ou material fabricável: a janela de profissão abre com a receita selecionada e a quantidade preenchida (no máximo o que você pode fabricar agora); receita faltando: ponto de rota ao vendedor ou instrutor
- As dicas de etapas e materiais fabricáveis mostram a chance atual de um ponto de perícia
- Clique direito no botão do minimapa, do mapa ou em uma área de coleta: mostrar ou ocultar pontos e rotas; sua seleção é mantida

## 1.4.0

- "Destacar coletáveis" (antes "Destacar minério/ervas") liga automaticamente se o personagem tiver Herborismo, Mineração ou Esfolamento, com um efeito de brilho bem maior: brilho pulsante, feixe de luz e estrelas girando ao redor do objeto
- Esfolamento: feras esfoláveis também brilham (bege claro), em cinza se sua perícia não for suficiente
- Nova opção "Som" ao lado (ou /berufe glitzern ton): um aviso baixo assim que houver algo coletável por perto, uma vez por objeto; com ou sem brilho
- Funciona junto com PÄNIK Gildentools em vez de ficar desligado; desligue minério e ervas lá, senão os dois brilham
- A dica de ervas e minério termina com uma linha vazia, separando as linhas de outros addons

## 1.3.2

- Botão do minimapa: dica com uma breve descrição e o que clicar e arrastar fazem
- O botão do minimapa usa LibDBIcon quando outro addon traz a biblioteca; coletores de botões (ex.: Leatrix Plus) o mostram com sua própria dica
- A lista de addons mostra o número da versão em vez de "@project-version@"

## 1.3.1

- Nova opção "Destacar minério/ervas" (aba Materiais ou /berufe glitzern): ervas e veios próximos brilham, forte se você precisa do material ou se coletar ainda rende pontos; fica desligada enquanto PÄNIK Gildentools ou outro addon já fizer isso
- Os caminhos calculados usam primeiro os materiais que você já tem enquanto ainda rendem pontos (ex.: Antídoto antes de Atadura de lã, Pargo antes de Bagre); o caminho mais rápido só se não custar tempo extra
- Receitas só contam como aprendidas para o personagem da rota se ele tiver a profissão; senão contam as dos seus outros personagens
- Dica de ervas e minério: quantas vezes, aproximadamente, ainda coletar, até cinza e para suas profissões
- Dica: "Falta" aparece em vermelho

## 1.3.0

- Novo guia próprio "Caminho calculado mais rápido": as receitas com o menor tempo de fabricação, incluindo recargas de materiais como o tecido lunar
- Tempo de fabricação e custo a partir de agora sob cada profissão, para cada guia
- "Caminho mais barato dos guias" agora é calculado ponto a ponto como o "Caminho calculado mais barato"; nenhum dos dois é mais caro do que um dos outros guias
- Os caminhos próprios consideram a chance de subir em cada ponto e usam seus materiais só enquanto eles durarem
- Sem travadas depois de fabricar: os caminhos próprios são calculados em segundo plano ao abrir a janela
- Novo filtro padrão "Personagem atual"; filtros renomeados para "Todos os personagens (profissões aprendidas)", "Profissões aprendidas (melhor personagem)" e "Todas as profissões (também não aprendidas)". A rota mostra só as profissões da seleção, as não aprendidas só com o primeiro instrutor
- Materiais e Rota mostram o mesmo custo de compra, incluindo instrutores, receitas e uma estimativa para materiais sem preço
- Janela de profissão do jogo: a receita que sua rota recomenda em seguida tem uma moldura fina e um fundo tingido; ao passar o mouse você vê qual guia a recomenda, os materiais e quais personagens os têm
- Ervas e minério: a dica mostra se coletar ainda rende pontos de perícia
- Aba Personagens: nível, guilda, ouro, profissões e materiais de cada personagem; os bancos de guilda seguem os personagens da guilda
- Valores em ouro com ícones de moedas
- Janela: tamanho mínimo, recuo mais claro; as profissões expandidas são lembradas por personagem
- Corrigido: bolsas, perícias e receitas de um personagem podiam se perder ao sair do jogo

## 1.2.0

- Dois guias próprios: "Caminho calculado mais barato" (a partir de todas as receitas da profissão nos dados de jogo do Forever: para cada ponto de perícia a receita mais barata por cor e chance) e "Caminho mais barato dos guias" (a partir dos passos dos outros guias)
- Custo a partir de agora para cada guia nos menus de guia e ao lado de "Guia para todas:", com custos de instrutores e receitas; materiais que você já tem contam como grátis
- Itens de vendedor com estoque limitado só contam se estiverem na casa de leilões; a varredura de preços agora inclui as receitas
- Produtos intermediários (tecidos, barras …) são comprados na casa de leilões quando isso é mais barato do que fabricar
- A rota segue o personagem escolhido no filtro; primeiro as profissões principais, depois Primeiros Socorros e Culinária, Pesca por último
- Passos com recarga longa ou que só se obtêm por missão são marcados
- A janela pode ser redimensionada
- As dicas dos inimigos mostram quais materiais necessários eles soltam, com chance e quantidade (dados: cMaNGOS)
- Desencantar: a dica do item mostra os resultados possíveis com chance e quantidade
- Materiais de artesanato que nenhuma rota usa mostram "Não é usado em nenhuma rota"

## 1.1.1

- A necessidade em veios de minério e ervas agora aparece de forma confiável, também ao passar diretamente de um nodo para o próximo
- Português: botão “Escanear preços” em vez de “Varrer preços”
- READMEs em todos os idiomas do jogo

## 1.1.0

- Todos os idiomas do jogo: inglês, alemão, francês, espanhol, português, italiano, russo, coreano e chinês (simplificado e tradicional)
- Nomes de itens, receitas, instrutores, vendedores e nodos no idioma do jogo
- Profissões, itens e receitas são reconhecidos independentemente do idioma do jogo

## 1.0.1

- Grau de instrutor Aprendiz (1-75) adicionado à rota
- Todos os graus mostram sua faixa, por exemplo “Artífice (75-150)”
- Graus concluídos continuam indicando seu instrutor
- O grau atual continua colorido e visível com “Só pendentes”

## 1.0.0 – primeiro lançamento

- Necessidade de materiais de todas as profissões 1–300, decomposta até os materiais básicos, em todos os personagens e bancos
- O filtro “Todas as profissões” soma cada personagem com suas próprias profissões e sua perícia; além disso “Profissões aprendidas”, “Cada profissão uma vez” (inclusive as não aprendidas) e personagens individuais; profissões de coleta podem ser excluídas
- Necessidade e estoque contam apenas para personagens da facção atual
- Rotas de seis guias à escolha, com status das receitas e visitas aos instrutores
- Varredura da Casa de Leilões com exibição de custos
- Fontes por material: nodos, inimigos, vendedores mais próximos
- Pontos de referência para instrutores e vendedores com seta de direção, rótulo no mapa e descrição no link do bate-papo
- Necessidade nas dicas de itens e em veios de minério e ervas no mundo
- Profissões, categorias e materiais em ordem alfabética
