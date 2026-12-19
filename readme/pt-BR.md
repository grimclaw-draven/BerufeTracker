# BerufeTracker

[English](../README.md) · [Deutsch](de.md) · [Français](fr.md) · [Español](es.md) · [Português](pt-BR.md) · [Italiano](it.md) · [Русский](ru.md) · [한국어](ko.md) · [简体中文](zh-CN.md) · [繁體中文](zh-TW.md)

Quanto Minério de Cobre, Tecido de Linho e Botão-da-paz você ainda precisa para levar suas profissões a 300? O BerufeTracker faz a conta: para cada profissão, até os materiais básicos e somando todos os seus personagens e bancos.

Para **WoW Forever**, no idioma do seu cliente de jogo: inglês, alemão, francês, espanhol, português, italiano, russo, coreano e chinês (simplificado e tradicional).

## Recursos

**Materiais**
- Necessidade total de todas as profissões, decomposta até os materiais básicos. Uma Barra de Bronze, por exemplo, conta como Barras de Cobre e de Estanho, e estas por sua vez como minério.
- O que você tem nas bolsas, no banco e na caixa de correio de todos os seus personagens da sua facção atual é descontado. Se o [BagBrother/Bagnon](https://www.curseforge.com/wow/addons/bagnon) estiver instalado, os personagens que o BerufeTracker ainda não conhece também são incluídos. Na aba Configurações você pode contar em vez disso só o personagem atual (bolsas, banco, correio) ou só as bolsas dele.
- Filtros: "Personagem atual" (padrão) mostra só as profissões do personagem conectado. "Todos os personagens (profissões aprendidas)" soma todos os personagens da sua facção com suas próprias profissões e perícia. "Profissões aprendidas (melhor personagem)" conta cada profissão aprendida uma vez, com o personagem atual ou, se ele não a tiver, com o melhor, "Todas as profissões (também não aprendidas)" cada profissão uma vez, as não aprendidas a partir de 1, ou escolha um único personagem. A rota mostra só as profissões da seleção; para um personagem, as profissões ainda não aprendidas mostram só o primeiro instrutor. As profissões de coleta podem ser deixadas de fora. O filtro e "Só pendentes" ficam na aba Configurações.
- Ao passar o mouse, aparecem a necessidade por profissão, o preço e o custo de compra, como o estoque está distribuído entre seus personagens e onde conseguir o material: pontos de coleta com zonas, monstros com níveis e os vendedores mais próximos da sua facção. Shift+clique pesquisa o material na casa de leilões ou o insere no chat, como nas bolsas.
- A varredura da Casa de Leilões mostra quanto custaria comprar tudo em vez de coletar você mesmo. Materiais e Rota mostram o mesmo custo de compra, incluindo instrutores e receitas.

**Rota**
- A rota passo a passo de cada profissão, com quanto ainda falta.
- Escolha seu guia: Metabot, RankedBoost, Wowhead, wowtbc.gg, GoldGoblin ou wow-professions, por profissão ou para todas de uma vez.
- **Caminho calculado mais barato:** um guia próprio, independente dos outros guias. Para cada ponto de perícia ele escolhe a mais barata de todas as receitas da profissão (dados de jogo do Forever), pela cor da receita e pela chance de subir, com preços da casa de leilões, vendedores, instrutores e receitas. Receitas conhecidas e materiais que você já tem contam como grátis; itens de vendedor com estoque limitado só contam se estiverem na casa de leilões; receitas com recarga ficam de fora. **Caminho mais barato dos guias** faz o mesmo com os passos dos outros guias. **Caminho calculado mais rápido** escolhe as receitas com o menor tempo de fabricação e também considera recargas de materiais como o tecido lunar. Seus caminhos próprios nunca são mais caros do que qualquer um dos outros guias e são recalculados ao abrir a janela, alguns segundos depois de saquear ou subir um ponto (em segundo plano, sem travar) ou com "Recalcular rotas". As receitas só são sugeridas a partir da perícia em que o instrutor as ensina no WoW Forever.
- Cada guia mostra o tempo de fabricação e o custo a partir da sua perícia atual; os menus de guias comparam o custo de todos os guias.
- As receitas que faltam são marcadas junto com onde encontrá-las.
- As visitas ao instrutor aparecem no ponto certo da rota, com o instrutor mais próximo que ensina o próximo nível.

**Pontos de referência**
- Clique esquerdo em um instrutor ou material define um ponto de referência até o instrutor ou vendedor mais próximo; cada clique seguinte passa para o próximo da lista. Um clique em uma etapa ou material fabricável abre a janela de profissão com a receita e a quantidade; se faltar a receita, leva você ao vendedor ou instrutor.
- Uma barra com uma seta de direção e uma descrição mostra o destino. Clicar nela abre o mapa no destino.
- O mapa também mostra um rótulo. Quando você compartilha o marcador do mapa no bate-papo, a descrição é enviada junto.
- O ponto de referência desaparece assim que você fala com o PNJ.

**No jogo**
- As dicas de itens (bolsas, banco, Casa de Leilões, saque) mostram quanto você ainda precisa com o filtro atual.
- Os veios de minério e as ervas no mundo mostram o que você ainda precisa deles e quantas vezes, aproximadamente, ainda deve coletá-los: até ficarem cinza e para suas profissões.
- **Destacar coletáveis** (aba Configurações ou `/berufe glitzern`): ervas, veios e feras esfoláveis próximos brilham, forte se você precisa do material ou coletar ainda dá pontos, senão cinza. Ligado automaticamente se o personagem tiver Herborismo, Mineração ou Esfolamento (o jogo só revela o objeto mais próximo, até cerca de 15 m). Separadamente, **Som** (ao lado ou `/berufe glitzern ton`) toca um aviso baixo assim que houver algo coletável por perto. Funciona junto com PÄNIK Gildentools; desligue minério e ervas lá, senão os dois brilham.
- **Áreas de coleta** (aba Rota, em Herborismo, Mineração, Esfolamento e Pesca): os melhores mapas para sua perícia atual por densidade e proximidade, cada um com a faixa de perícia em que compensa, para saber quando mudar. Clique: abre o mapa com os pontos de surgimento e a rota (também no minimapa); clique direito mostra ou oculta pontos e rotas (a seleção é mantida). Pontos e rota valem para Herborismo e Mineração; em Esfolamento e Pesca o clique só abre o mapa. Ervas, minério e feras pelos dados do WoW Forever do QuestieDB; pesca pela perícia mínima do Classic por zona. No mapa-múndi, ao passar sobre uma zona aparece abaixo do nome a faixa de perícia das profissões de coleta que seu personagem aprendeu. Um painel no canto inferior esquerdo do mapa-múndi liga ou desliga profissões (ervas como quadrados, minério como losangos, cada uma com sua cor de rota), materiais individuais e cores de perícia. Locais de ervas e minério ausentes dos dados são aprendidos ao coletar.
- Os inimigos mostram quais materiais de que você precisa eles deixam cair, além de tecido de humanoides e couro de feras (esfolamento) do nível deles.
- Armas e armaduras mostram quais materiais de encantamento o desencantamento rende aproximadamente, se você precisar deles.
- A janela de profissão do jogo emoldura a receita que sua rota recomenda em seguida; ao passar o mouse você vê qual guia a recomenda, os materiais necessários e quais personagens os têm. Uma aba do BerufeTracker na lateral da janela de profissões (ao lado dos ícones de profissão e da aba do ATT) encaixa a janela do BerufeTracker ao lado com a rota dessa profissão; outro clique a solta.
- **Banco e correio** (aba Configurações, "Ajuda no banco e na caixa de correio", desligado por padrão): no banco, "Retirar do banco" lista o que este personagem ainda precisa para as profissões e, para cada outro personagem, o que ele precisa e você tem sobrando no banco; "Retirar tudo o que é necessário" coloca nas bolsas. Na caixa de correio, "Correio para seus personagens" lista o que seus outros personagens ainda precisam e você tem sobrando nas bolsas; "Anexar para …" preenche o destinatário com o nome completo e anexa, tudo de uma vez ou um único material; você envia com "Enviar" (com "Enviar correio automaticamente", "Enviar para …" envia na hora). O que foi enviado conta na hora para o destinatário. Enquanto roda, o botão vira "Parar".

**Janela**
- Aba Personagens: nível, guilda, ouro, profissões e materiais de cada personagem; agrupados por facção (a sua no topo, depois a outra), em cada uma os personagens por nível e depois os bancos de guilda, com cor e estandarte da facção. Você escolhe qual estoque conta.
- A janela pode ser redimensionada; as profissões expandidas são lembradas por personagem.

## Uso

- `/berufe` ou o botão do minimapa abre a janela.
- Para os preços, abra a Casa de Leilões e clique em "Escanear preços" (ou `/berufe scan`).
- `/berufe skill <profissão> <valor>` define uma perícia manualmente se ela não for detectada. Sem valor, a detecção automática volta a valer.
- Cada personagem precisa entrar no jogo uma vez com o addon para que suas profissões sejam conhecidas. O banco é registrado assim que você o abre uma vez.

## Limitações

- Os nomes de itens, instrutores, vendedores e pontos de coleta vêm do jogo e do QuestieDB. Para italiano, e para as poucas receitas sem item fabricado (como encantamentos), os nomes aparecem em inglês.
- As distâncias são em linha reta e só valem no mesmo continente.
- Nem toda receita tem um local conhecido.
- Os dados de vendedores e locais vêm do QuestieDB e podem conter erros pontuais.

## Fontes e agradecimentos

- **Rotas:** [Metabot](https://metabot.gg/en/wow-forever/professions), [RankedBoost](https://rankedboost.com/world-of-warcraft/forever/), [Wowhead](https://www.wowhead.com/forever/profession-leveling-guides), [wowtbc.gg](https://wowtbc.gg/warcraftforever/), [GoldGoblin](https://classic.goldgoblin.net/berufe/) e [wow-professions](https://www.wow-professions.com/forever/). As rotas foram condensadas para o addon. Você encontra os guias completos com todas as explicações nos respectivos sites; o link aparece na seleção de guia do addon.
- **Instrutores, vendedores e locais** foram gerados a partir do QuestieDB (GPLv3). Obrigado à equipe do Questie e a todos os colaboradores. O BerufeTracker não é um projeto da equipe do Questie.
- As **chances e quantidades de saque** dos inimigos vêm do [banco de dados cMaNGOS Classic](https://github.com/cmangos/classic-db) (GPLv3). São valores do Classic 1.12 e podem ser diferentes no WoW Forever.
- **Receitas, cores de perícia e reagentes** do "Caminho calculado mais barato" vêm dos dados de jogo do WoW Forever via [wago.tools](https://wago.tools); custos de instrutores e estoque de vendedores do banco de dados cMaNGOS Classic.

## Licença

GPLv3, veja `LICENSE.md`.
