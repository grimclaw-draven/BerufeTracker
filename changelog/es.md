# Changelog

## 1.8.5

- Ruta: las recetas que una guía escribe de forma distinta al juego (p. ej. «Hombreras de lana de doble costura») muestran ahora el nombre del juego, y al hacer clic se vuelve a abrir la ventana de profesión

## 1.8.4

- Mapa del mundo y minimapa: ahora solo se muestran Herboristería y Minería, Desuello ya no aparece en el mapa; al hacer clic en una zona de desuello de la ruta solo se abre el mapa
- Filtro «Profesiones aprendidas (mejor personaje)»: la nota indica ahora que primero cuenta tu personaje actual y el mejor solo si el tuyo no tiene la profesión

## 1.8.3

- Ruta: con varios personajes seleccionados (p. ej. «Todos los personajes (profesiones aprendidas)»), la habilidad y los pasos son ahora los del personaje con el que juegas si tiene la profesión, en lugar de los del personaje con más habilidad; las profesiones que solo tiene otro personaje siguen mostrando la ruta de ese personaje

## 1.8.2

- Mapa del mundo: cuando varios minerales comparten un punto de aparición, el color más útil se dibuja ahora encima (el cobre naranja ya no queda oculto bajo el estaño rojo)

## 1.8.1

- Actualizado para WoW Forever 1.60.2 (también figura para 1.60.2 en CurseForge)
- Banco: lo que se saca para otro personaje ya no se ofrece una y otra vez; lo sacado completa las pilas existentes en las bolsas en lugar de crear nuevas
- Correo: las barras y otros productos intermedios ahora también se sugieren a personajes que no pueden fabricarlos (p. ej. barras de cobre para un personaje sin Minería)
- Minería: al hacer clic en una barra de la ruta o de la lista de materiales se abre la fundición
- «Ruta calculada más barata»: los materiales sobrantes que ninguna ruta necesita se usan para algunas fabricaciones extra cuando compensa («Intento con existencias»); la descripción muestra la probabilidad de un punto de habilidad y los valores
- Las pociones de sanación descoloridas no las enseña el instructor: marcadas como «Falta la receta», la descripción y un clic muestran quién las enseña

## 1.8.0

- Pestaña Personajes agrupada por facción: tu facción arriba («cuentan»), luego la otra con su propio encabezado; personajes por nivel y después los bancos de hermandad de cada facción
- Cada personaje tiene un fondo del color de su facción y el estandarte de facción (bancos de hermandad: un tabardo)
- Los menús de selección (guía, filtro) usan el marco del juego y el fondo de la ventana, con filas alternas

## 1.7.1

- Correo: el destinatario se pone ahora con el nombre completo, apellido incluido, para que la carta llegue
- El asunto ya no se vacía al volver a hacer clic
- El envío automático ahora es opcional («Enviar correo automáticamente» en la pestaña Opciones, desactivado por defecto); si no, «Adjuntar para …» solo adjunta y lo envías con «Enviar»

## 1.7.0

- Ayuda en el banco y el buzón (pestaña Opciones, desactivada por defecto): en el banco, una ventana muestra lo que este personaje necesita para sus profesiones y lo que tus otros personajes necesitan de tu banco; «Sacar todo lo necesario» lo pasa a tus bolsas
- En el buzón: lo que tus otros personajes aún necesitan y a ti te sobra en las bolsas; un clic lo adjunta y lo envía («Enviar a …»), todo de una vez o un solo material; lo enviado cuenta enseguida para el destinatario
- Al sacar o enviar, el botón pasa a ser «Detener»

## 1.6.0

- Nueva pestaña «Opciones»: filtro, «Solo pendientes», qué existencias cuentan, excluir profesiones de recolección, resaltado y sonido; la cabecera de ruta y materiales es más compacta
- Puedes elegir qué materiales cuentan como disponibles: todos los personajes de la facción, solo el personaje actual (bolsas, banco, correo) o solo sus bolsas
- Las rutas calculadas se actualizan unos segundos después de despojar, subir un punto o aprender una receta, en segundo plano sin tirones (esperando durante el combate); botón «Recalcular rutas» en la ruta
- El coste de compra está ahora fijo abajo en ruta y materiales
- Mayús+clic en un material lo busca en la casa de subastas o lo enlaza en el chat, como en las bolsas
- Las rutas calculadas usan mejor tus existencias: los materiales que se agotarían de todos modos ya no cuentan como gratis, así se eligen recetas más baratas
- Las recetas de instructor solo se sugieren desde la habilidad con la que WoW Forever las enseña (p. ej. Poción de curación desde 110); también las secciones de guías adoptadas lo respetan
- Corregido: una receta que se aprende justo por debajo de tu habilidad se sugería como si el patrón fuera gratis
- Corregido: la ruta combinada del mapa no se actualizaba tras aprender nuevos puntos de recolección
- Los botones de selección ahora siempre se ven resaltados

## 1.5.1

- «Solo pendientes» ahora oculta por completo las profesiones con habilidad 300
- Las recetas que faltan muestran dónde conseguirlas: vendedor más cercano, misión y quién la da, o enemigos y zonas donde caen
- Clic en una receta que falta: punto de ruta al vendedor o, si no hay, a quien da la misión o a un enemigo que la suelta; cada clic siguiente pasa al siguiente
- Muchas más recetas de vendedor de WoW Forever tienen precio y se tienen en cuenta en las rutas calculadas, cuyas recomendaciones pueden cambiar
- Recetas y componentes actualizados con los datos de juego actuales de WoW Forever; también ubicaciones, vendedores y zonas de recolección
- Si no se conoce el lugar exacto, se muestran el nombre y, si está disponible, la zona, sin punto de ruta

## 1.5.0

- Zonas de recolección: bajo Herboristería, Minería, Desuello y Pesca la ruta muestra los mejores mapas para tu habilidad actual por densidad y cercanía, con el rango en que compensan y coloreados por dificultad. Clic abre el mapa, clic derecho lo oculta todo
- Mapa del mundo: puntos de aparición y ruta para tus profesiones de recolección en cada mapa de zona y en el minimapa; hierbas como cuadrados, mineral como rombos
- Panel en el mapa (botón abajo a la izquierda): activar Herboristería y Minería, ruta conjunta para ambas, materiales sueltos con icono y colores de habilidad (gris a rojo)
- Al pasar sobre una zona en el mapa del mundo se muestra el rango de habilidad de tus profesiones de recolección
- Los lugares que faltan en los datos se aprenden al recolectar
- Pesca: rango de habilidad por zona y recomendación de la zona más exigente donde aún pescas con seguridad
- Instructores: muchos instructores que faltaban añadidos (otros títulos, instructores de WoW Forever); enseñan un rango más que en Classic, como se vio en el juego
- Clic en un instructor o material: punto de ruta y mapa al más cercano, cada clic siguiente pasa al siguiente («instructor 1 de 18»)
- Pestaña de BerufeTracker en la ventana de profesiones (junto a la de ATT): acopla la ruta de la profesión abierta al lado
- Brillo y sonido solo para profesiones de recolección aprendidas; se reconocen cadáveres desollables con botín; compatible con la pausa de PNJ de PÄNIK
- Descripción de enemigos: «Desuello» en el color de habilidad para esa bestia; las bestias no desollables ya no muestran cuero
- La descripción de hierbas y mineral muestra la probabilidad actual de un punto de habilidad
- La barra de punto de ruta está ahora junto al minimapa
- Clic en un paso de la ruta o un material fabricable: se abre la ventana de profesión con la receta seleccionada y la cantidad (como máximo lo que puedes fabricar ahora); si falta la receta: punto de ruta al vendedor o instructor
- Las descripciones de pasos y materiales fabricables muestran la probabilidad actual de un punto de habilidad
- Clic derecho en el botón del minimapa, del mapa o en una zona de recolección: mostrar u ocultar puntos y rutas; tu selección se mantiene

## 1.4.0

- «Resaltar recolectables» (antes «Resaltar mineral/hierbas») se activa automáticamente si el personaje tiene Herboristería, Minería o Desuello, con un efecto brillante mucho mayor: resplandor pulsante, rayo de luz y estrellas que giran alrededor del objeto
- Desuello: las bestias desollables también brillan (beige claro), en gris si tu habilidad no alcanza
- Nueva opción «Sonido» al lado (o /berufe glitzern ton): un aviso suave en cuanto hay algo recolectable cerca, una vez por objeto; con o sin brillo
- Funciona junto con PÄNIK Gildentools en lugar de quedarse desactivado; desactiva allí mineral y hierbas, si no brillan ambos
- La descripción de hierbas y mineral termina con una línea vacía para separar las líneas de otros addons

## 1.3.2

- Botón del minimapa: descripción emergente con una breve explicación y qué hacen hacer clic y arrastrar
- El botón del minimapa usa LibDBIcon si otro addon incluye la biblioteca; los recolectores de botones (p. ej. Leatrix Plus) lo muestran con su propia descripción
- La lista de addons muestra el número de versión en lugar de "@project-version@"

## 1.3.1

- Nueva opción «Resaltar mineral/hierbas» (pestaña Materiales o /berufe glitzern): las hierbas y filones cercanos brillan, intenso si necesitas el material o recolectar aún da puntos; se queda desactivada mientras PÄNIK Gildentools u otro addon ya lo haga
- Las rutas calculadas usan primero los materiales que ya tienes mientras aún den puntos (p. ej. Antídoto antes que Venda de lana, Pargo antes que Bagre); la ruta más rápida solo si no cuesta tiempo extra
- Las recetas solo cuentan como aprendidas para el personaje de la ruta si tiene la profesión; si no, cuentan las de tus otros personajes
- Descripción de hierbas y mineral: cuántas veces aproximadamente debes recolectar aún, hasta gris y para tus profesiones
- Descripción: «Falta» aparece en rojo

## 1.3.0

- Nueva guía propia «Ruta calculada más rápida»: las recetas con el menor tiempo de fabricación, incluidos los tiempos de reutilización de materiales como el paño lunar
- Tiempo de fabricación y coste desde ahora bajo cada profesión, para cada guía
- «Ruta más barata de las guías» se calcula ahora punto a punto como «Ruta calculada más barata»; ninguna de las dos es nunca más cara que una de las otras guías
- Las rutas propias tienen en cuenta la probabilidad de subir en cada punto y usan tus materiales solo mientras alcanzan
- Sin tirones tras fabricar: las rutas propias se calculan en segundo plano al abrir la ventana
- Nuevo filtro predeterminado «Personaje actual»; filtros renombrados a «Todos los personajes (profesiones aprendidas)», «Profesiones aprendidas (mejor personaje)» y «Todas las profesiones (también sin aprender)». La ruta muestra solo las profesiones de la selección, las no aprendidas solo con su primer instructor
- Materiales y Ruta muestran el mismo coste de compra, con instructores, recetas y una estimación para materiales sin precio
- Ventana de profesión del juego: la receta que tu ruta recomienda a continuación tiene un marco fino y un fondo tintado; al pasar el ratón ves qué guía la recomienda, los materiales y qué personajes los tienen
- Hierbas y mineral: la descripción indica si recolectar todavía da puntos de habilidad
- Pestaña Personajes: nivel, hermandad, oro, profesiones y materiales de cada personaje; los bancos de hermandad siguen a los personajes de su hermandad
- Cantidades de oro con iconos de monedas
- Ventana: tamaño mínimo, sangría más clara; las profesiones desplegadas se recuerdan por personaje
- Corregido: las bolsas, habilidades y recetas de un personaje podían perderse al desconectarse

## 1.2.0

- Dos guías propias: «Ruta calculada más barata» (a partir de todas las recetas de la profesión en los datos de juego de Forever: para cada punto de habilidad la receta más barata según color y probabilidad) y «Ruta más barata de las guías» (a partir de los pasos de las demás guías)
- Coste desde ahora para cada guía en los menús de guía y junto a «Guía para todas:», con costes de instructores y recetas; los materiales que ya tienes cuentan como gratis
- Los artículos de vendedor con existencias limitadas solo cuentan si están en la casa de subastas; el escaneo de precios también incluye las recetas
- Los productos intermedios (rollos, lingotes …) se compran en la casa de subastas cuando es más barato que fabricarlos
- La ruta sigue al personaje elegido en el filtro; primero las profesiones principales, luego Primeros auxilios y Cocina, Pesca al final
- Se marcan los pasos con un tiempo de reutilización largo o que solo se consiguen con una misión
- La ventana se puede redimensionar
- Las descripciones de los enemigos muestran qué materiales necesarios sueltan, con probabilidad y cantidad (datos: cMaNGOS)
- Desencantar: la descripción del objeto muestra los resultados posibles con probabilidad y cantidad
- Los materiales de artesanía que ninguna ruta necesita muestran «No lo necesita ninguna ruta»

## 1.1.1

- La necesidad en las vetas de mineral y las hierbas ahora se muestra de forma fiable, también al pasar directamente de un nodo al siguiente
- Portugués: botón «Escanear preços» en lugar de «Varrer preços»
- README en todos los idiomas del juego

## 1.1.0

- Todos los idiomas del juego: inglés, alemán, francés, español, portugués, italiano, ruso, coreano y chino (simplificado y tradicional)
- Nombres de objetos, recetas, instructores, vendedores y nodos en el idioma del juego
- Las profesiones, objetos y recetas se reconocen independientemente del idioma del juego

## 1.0.1

- Rango de instructor Aprendiz (1-75) añadido a la ruta
- Todos los rangos muestran su intervalo, p. ej. «Oficial (75-150)»
- Los rangos completados siguen indicando su instructor
- El rango actual sigue coloreado y visible con «Solo pendientes»

## 1.0.0 – primera versión

- Necesidad de materiales de todas las profesiones 1–300, desglosada hasta los materiales básicos, en todos los personajes y bancos
- El filtro «Todas las profesiones» suma cada personaje con sus propias profesiones y su habilidad; además «Profesiones aprendidas», «Cada profesión una vez» (incluidas las no aprendidas) y personajes individuales; las profesiones de recolección se pueden excluir
- La necesidad y las existencias solo cuentan para los personajes de la facción actual
- Rutas de seis guías a elegir, con estado de las recetas y visitas a instructores
- Escaneo de la casa de subastas con indicación de costes
- Fuentes por material: nodos, enemigos, vendedores más cercanos
- Puntos de ruta a instructores y vendedores con flecha de dirección, etiqueta en el mapa y descripción en el enlace del chat
- Necesidad en las descripciones emergentes de objetos y en las vetas de mineral y las hierbas del mundo
- Profesiones, categorías y materiales ordenados alfabéticamente
