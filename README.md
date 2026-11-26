# DruidGod

Addon de mejoras para druidas en WoW Forever, hermano de HunterGod y MageGod, con la misma ventana de opciones en naranja de druida (#FF7C0A). Comandos: `/druidgod` y `/druida`. Hace esto:

- **Recordatorios de Marca de lo salvaje y Espinas** en una fila sobre el personaje, al estilo de la de HunterGod: en gris cuando te falta y en color, con lo que le queda, en sus últimos minutos. En Forever la Marca dura una hora (en Classic eran 30 min) y Espinas 10 min. Regalo de lo salvaje cuenta como Marca. Con un clic te lo lanzas a ti (botón seguro encima del icono, solo fuera de combate).
- **Aviso de rastreo de recolección** en la misma fila: con Herboristería o Minería y sin Buscar hierbas ni Buscar minerales puestos, en el mundo abierto (ni en mazmorras, bandas o campos de batalla, ni en vuelo) y fuera de combate. Sale el último que llevaste (o el primero que sepas) y un clic lo pone. `Gathering.lua` es el mismo archivo en toda la familia. `/druida recoleccion` lo quita o lo pone.
- **Barra de escudos**, la de MageGod: el druida no tiene escudos propios en Forever, así que es para las pociones de protección (Fuego, Escarcha, Naturaleza, Sombras, Arcano y Sagrado, 2 min, cada una de su color, reconocidas solo por ID) y los escudos que te pongan otros, como el Palabra de poder: escudo de un sacerdote, que se reconoce fuera de combate. Reconoce los escudos de todas las clases (los del mago, Shadow Ward y Sacrifice del brujo), cada uno con su color. El juego solo da el total de todos los escudos. Está en `Shield.lua`.
- **Reactivos bajos** (`Reagents.lua`, el archivo común de la familia), en la lista junto al chat, debajo del aviso de comida: las semillas del Renacer de tu mejor rango y las bayas o la raíz de espina salvaje de Regalo de lo salvaje. Solo de los hechizos que conoces, y nada con el talento de legado Reagent Economy. Un vendedor que vende el que te falta lo dice en el chat. Los rangos de un mismo hechizo comparten nombre, así que en las cadenas de rangos (Renacer, Regalo de lo salvaje) cada rango se mira por su ID.
- **Forma de pelea** en la misma fila: en combate tras 2 s en forma humanoide (una cura rápida no cuenta), o con un enemigo seleccionado antes de tirar, el icono de tu forma en gris; un clic la toma, fuera de combate. La forma es la que elijas o, en automático, en la que pasaste más tiempo de tu última pelea (se mide cada 0,25 s en combate). Un sanador que pelea en forma humanoide no recibe el aviso.
- **Listo otra vez** (`Pulse.lua`, el de RogueGod con la lista del druida): el icono grande cuando vuelve Enervar, Renacer, Rapidez de la Naturaleza, Tranquilidad, Pielcorteza, Regeneración frenética, Clamor desafiante o Diligencia (Azote, Enfurecer, Furia del tigre, Carga feral y Arreglo rápido también, quitados por defecto). Solo los que conoces; `isActive` es público en combate y la global no cuenta.
- **Tus efectos en el objetivo** (`Debuffs.lua`): un `AuraContainer` en "target" con `HARMFUL|PLAYER` (si el juego no lo acepta, `HARMFUL`) y una fila de iconos de 28 con borde negro y los segundos (`SetDurationText`) y las acumulaciones de Lacerar (`SetApplicationCount`). Fuego lunar, Enjambre de insectos, Destripar, Arañazo, el sangrado de Lanzarse (Lanzarse al desgarre), Lacerar, Fuego feérico, Clamor desmoralizador, Enredaderas e Hibernar; solo los que conoces y dejas puestos. Cada botón del contenedor se viste como el siguiente icono de la fila; si el juego no los usa en orden, puede quedar algún hueco. Va en un sitio fijo que mueves tú, como el de RogueGod: lo que dibuja el juego no se puede mover en combate. Al cambiar de objetivo, `UpdateAllAuras`.
- **Interrupción** (`Interrupt.lua`), solo en oso: si el objetivo lanza algo y tienes Azote (cuerpo a cuerpo) o Carga feral (8 a 25 yd) listos, usables y a tiro, su icono con borde rojo y "¡Interrumpe!" junto a la placa del objetivo. Que lanza se sabe por columnas que la documentación de Forever marca como `NeverSecret` (`isTradeskill`): `UnitCastingInfo` y `UnitChannelInfo` no dan nada si no lanza. Si no se puede interrumpir lo dice `notInterruptible`, que puede ser secreto: entonces avisa igual.
- **Bufos de grupo** (`GroupBuffs.lua`, común): en grupo y fuera de combate, un icono más en la fila con cuántos no tienen tu Marca (Regalo de lo salvaje cuenta); un clic se la lanza al primero que esté a tiro (`unit1` del botón seguro).
- **Equipo y bolsas** (`Repair.lua`, común): en la lista junto al chat, fuera de combate, el equipo por debajo del 25 % y las bolsas con 2 huecos o menos (los dos se cambian en las opciones). Un vendedor que repara lo dice en el chat.
- **Aviso de comida** junto al chat cuando no llevas Bien alimentado (en Forever da +5 % de exp por muerte), como el de MageGod: con un clic se abre la lista de comida de exp de tus bolsas y con otro te la comes.
- **Tu maná en forma de oso o felino**: el juego enseña entonces la ira o la energía. Una barra fina con tu maná y una marca blanca donde te llega para volver a tomar esa forma; se pone roja mientras no te llega. En Forever cada forma cuesta el 55 % del maná base. El coste sale de `C_Spell.GetSpellPowerCost` y se guarda por si el juego lo esconde en combate. Si el maná es secreto, la barra y su número los rellena el juego, y la marca roja va por una curva (`UnitPowerPercent`).
- **La regla de los 5 segundos**, la de MageGod, debajo de la anterior: cambiar de forma también gasta maná y la reinicia.
- **El tick de energía** en forma felina: una barra fina hasta el siguiente tick, que en Classic llega cada 2 segundos. Se lee de las subidas de energía que caen en ese ritmo. Falta comprobar en el juego que Forever lo mantiene: `/druida energia` escribe cada subida en el chat.
- **Procs dibujados a tu alrededor**, con `AuraContainer` como los de HunterGod y los rayos de MageGod:
  - Conjuro libre (Clearcasting, 16870): hojas subiendo a los lados. En Forever Augurio de claridad ya no es talento: se aprende en el instructor a nivel 20 y es pasivo, con 10 s de reutilización interna.
  - Eclipse (talento de Equilibrio 408248; bufo 408255, también se vigila el 441260): una luna sobre la cabeza, con sus cargas (`SetApplicationCount`).
  - Gracia de la naturaleza (16886): rayos dorados a los pies; dura 3 s y no lleva cuenta atrás.
  - Disposición (Poised, pasivo de nivel 32 1328829; bufo 1328827): zarpazos a los pies. En felino, con la energía llena y fuera de combate; dura hasta la siguiente habilidad, sin cuenta atrás.
  - Rapidez de la Naturaleza (talento de Restauración 17116; el bufo tiene el mismo ID): un remolino verde a la cintura, hasta el siguiente hechizo de naturaleza.
  - Enervar (29166, nivel 40): chispas azules que suben, con sus 20 s. Sale con el tuyo, con el de otro druida o con Estado onírico (Dreamstate) al lanzárselo a otro.
  - Cada proc solo sale (y su muestra en "Mover avisos") si conoces lo que lo da: el talento o el hechizo de la tabla `EFFECTS` (`source`). Los que duran hasta que los usas (`endless`) no llevan cuenta atrás, y un aura suya sin final no se toma por pasivo. El aura del propio talento nunca cuenta como proc.
  - Sin bufo en ti, así que no se pueden animar: Fuego estelar mejorado (aturde al objetivo), Floración (cura al objetivo), Frenesí sangriento, Reacción natural y Furor (dan ira, puntos de combo o energía al momento).
  Las texturas salen de `tools/make_procs.py`.
- **Barra de golpe**: la de HunterGod con una sola barra, la de cuerpo a cuerpo, y el icono de la forma (o del arma en forma humanoide). Puede ocultar la del juego (CVar `showSwingTimer`).
- **Distancia al objetivo**, la de MageGod adaptada. En forma humanoide: rojo cuerpo a cuerpo, verde a tiro del hechizo principal (Cólera, Fuego lunar, Fuego estelar, Enredaderas o Fuego feérico) y azul en sus últimas 5 yardas. En oso o felino: verde al alcance, naranja a distancia de Carga feral (8 a 25 yd, si la conoces) y amarillo si tienes que acercarte. Carga feral (oso) es el 16979, entrenable a nivel 20 en Forever. La de felino viene con el talento y se busca por su nombre.
- **Aviso de agro** en grupo, nunca en forma de oso.
- **Precio de reiniciar talentos**: `Respec.lua`, idéntico al de WarlockGod y PriestGod. La clase sale del nombre del addon (DruidGod: DRUID) y el color de `ns.ACCENT`, que define Init.lua.

## Qué cambia Forever en el druida

Sacado de los datos de talentos de Wowhead (`nether.wowhead.com/forever/data/talents-classic?dv=34`, enlazado desde `/forever/talent-calc/druid`) y de los textos de `nether.wowhead.com/forever/tooltip/spell/<id>`:

- Augurio de claridad es entrenable a nivel 20, pasivo.
- Revive: resurrección fuera de combate desde el nivel 12.
- Furor: al volver a felino recuperas la energía que tenías, más 10 por segundo fuera de oso. Talento nuevo Shifting Power: convierte maná en 40 de energía.
- Equilibrio: Eclipse (como en SoD, pero solo Cólera → Fuego estelar, hasta 4 cargas, 15 s), Nature's Splendor, Dreamstate.
- Feral: Lacerate, Primal Bite, Predatory Discipline, Natural Reaction y Rend and Tear.
- Restauración: Wild Growth, Bloom y Living Spirit.

## Carpetas

- `DruidGod/`: el addon tal como se instala en `_forever_\Interface\AddOns`. En este PC esa carpeta es una unión (junction) a esta, así que los cambios llegan al juego sin copiar nada: con `/reload` basta, salvo una carpeta nueva, que pide reiniciar el juego.
- `tools/`: `test_addon.py` (pruebas con lupa), `make_procs.py` (las texturas de los procs; necesita pillow), `build_zip.py` (el zip) y `publish.py` (la subida a CurseForge). El logo y el icono los dibuja `ClassGods/make_logos.py`.
- `curseforge/`: el logo, la descripción de la página y las notas de cada versión.
- `release/`: los zips, que no van al repositorio.

## Probar

`python -I tools/test_addon.py DruidGod enUS` y lo mismo con `esES`.

## Sacar una versión nueva

El proyecto de CurseForge es el 1832595 (`## X-Curse-Project-ID` del TOC) y el repositorio, github.com/alaz-gtn/DruidGod; la clave de CurseForge va en su secreto `CF_API_KEY`.

1. Cambia `## Version:` en `DruidGod/DruidGod.toc` y añade su entrada en `curseforge/changelog.md`.
2. Pasa las pruebas en los dos idiomas.
3. Haz commit, crea la etiqueta `v<versión>` y súbela (`git push origin main v<versión>`). GitHub Actions (`.github/workflows/release.yml`) prueba el addon y lo sube a CurseForge con su nota de cambios (`tools/publish.py`). Para ver el zip sin subirlo: `python -I tools/build_zip.py` o `python -I tools/publish.py --dry-run`.

La descripción de la página de CurseForge (`curseforge/description.md`) no la sube `publish.py`: se pega a mano.

## En el juego

- `/druida bufos`: lo que el addon ve de tus bufos y tu comida.
- `/druida procs`: prueba los procs y dice qué IDs vigila cada uno.
- `/druida rango`: qué dice cada comprobación de distancia (y Carga feral, en forma).
- `/druida energia`: cada subida de energía en el chat.
- `/druida golpes` y `/druidgod swinglog`: prueba la barra de golpe y escribe cada PLAYER_SWING.
