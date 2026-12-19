# BerufeTracker

[English](../README.md) · [Deutsch](de.md) · [Français](fr.md) · [Español](es.md) · [Português](pt-BR.md) · [Italiano](it.md) · [Русский](ru.md) · [한국어](ko.md) · [简体中文](zh-CN.md) · [繁體中文](zh-TW.md)

Wie viel Kupfererz, Leinenstoff und Friedensblume brauchst du noch, um deine Berufe auf 300 zu bringen? BerufeTracker rechnet es aus: für alle Berufe, bis hinunter zu den Grundmaterialien und über alle deine Charaktere und Banken hinweg.

Für **WoW Forever**, in der Sprache deines Spiel-Clients: Englisch, Deutsch, Französisch, Spanisch, Portugiesisch, Italienisch, Russisch, Koreanisch und Chinesisch (vereinfacht und traditionell).

## Funktionen

**Materialien**
- Gesamtbedarf aller Berufe, aufgelöst bis zu den Grundmaterialien. Ein Bronzebarren zählt zum Beispiel als Kupfer- und Zinnbarren und diese wiederum als Erz.
- Gegengerechnet wird, was du in Taschen, Bank und Post aller Charaktere deiner aktuellen Fraktion hast. Wenn [BagBrother/Bagnon](https://www.curseforge.com/wow/addons/bagnon) installiert ist, kommen auch Charaktere dazu, die BerufeTracker noch nicht kennt. Im Tab Einstellungen lässt sich stattdessen nur der aktuelle Charakter (Taschen, Bank, Post) oder nur dessen Taschen zählen.
- Filter: „Aktueller Charakter“ (Standard) zeigt nur die Berufe des eingeloggten Charakters. „Alle Charaktere (gelernte Berufe)“ zählt jeden Charakter deiner Fraktion mit seinen eigenen Berufen und seinem Skill zusammen. „Gelernte Berufe (bester Charakter)“ zählt jeden gelernten Beruf einmal, mit dem aktuellen Charakter, sonst mit dem besten, der ihn hat, „Alle Berufe (auch ungelernte)“ jeden Beruf einmal, ungelernte ab Skill 1, oder du wählst einen einzelnen Charakter. Die Route zeigt nur die Berufe der Auswahl; bei einem Charakter stehen noch nicht gelernte Berufe nur mit ihrem ersten Lehrer da. Sammelberufe lassen sich ausschließen. Filter und „Nur Offenes“ stehen im Tab Einstellungen.
- Beim Drüberfahren siehst du den Bedarf je Beruf, Preis und Kaufkosten, die Verteilung auf deine Charaktere und woher du das Material bekommst: Vorkommen mit Zonen, Gegner mit Stufen und die nächsten Händler deiner Fraktion. Umschalt+Klick sucht das Material im Auktionshaus oder fügt es in den Chat ein, wie in den Taschen.
- Mit dem Auktionshaus-Scan siehst du, was es kosten würde, alles zu kaufen statt selbst zu farmen. Materialien und Route zeigen dieselben Kaufkosten, inklusive Lehrer und Rezepte.

**Route**
- Die Schritt-für-Schritt-Route jedes Berufs mit dem Stand, wie viel davon noch offen ist.
- Guides sind wählbar: Metabot, RankedBoost, Wowhead, wowtbc.gg, GoldGoblin und wow-professions, je Beruf oder für alle gemeinsam.
- **Günstigster berechneter Weg:** eigener Guide, unabhängig von den anderen Guides. Er wählt für jeden Skillpunkt das billigste aller Rezepte des Berufs (Forever-Spieldaten), nach Rezeptfarbe und Chance auf einen Skillpunkt, mit Auktionshaus-, Händler-, Lehrer- und Rezeptpreisen. Gelernte Rezepte und vorhandene Materialien zählen gratis; Händlerware mit begrenztem Vorrat zählt nur, wenn sie im Auktionshaus zu haben ist; Rezepte mit Abklingzeit bleiben außen vor. **Günstigster Guide-Weg** macht dasselbe mit den Schritten der anderen Guides. **Schnellster berechneter Weg** wählt die Rezepte mit der kürzesten Herstellzeit und rechnet auch Abklingzeiten von Materialien wie Mondstoff ein. Die eigenen Wege sind nie teurer als einer der anderen Guides und werden beim Öffnen des Fensters, ein paar Sekunden nach dem Looten oder einem Skillpunkt (im Hintergrund, ohne Ruckeln) oder mit „Wege neu berechnen“ neu berechnet. Rezepte werden erst ab dem Skill vorgeschlagen, ab dem der Lehrer in WoW Forever sie lehrt.
- Jeder Guide zeigt Herstellzeit und Kosten ab deinem aktuellen Skill; die Guide-Menüs vergleichen die Kosten aller Guides.
- Fehlende Rezepte sind mit Fundort markiert.
- Lehrer-Besuche erscheinen an der richtigen Stelle der Route, mit dem nächstgelegenen Lehrer, der dir die nächste Stufe beibringt.

**Wegpunkte**
- Linksklick auf einen Lehrer oder ein Material setzt einen Wegpunkt zum nächsten Lehrer oder Händler; jeder weitere Klick springt zum nächsten aus der Liste. Klick auf einen Routen-Schritt oder ein herstellbares Material öffnet das Berufsfenster mit Rezept und Menge; fehlt das Rezept, führt er dich zum Rezepthändler bzw. Lehrer.
- Eine Leiste mit Richtungspfeil und Beschreibung zeigt das Ziel. Ein Klick darauf öffnet die Karte beim Ziel.
- Auch auf der Karte steht eine Beschriftung. Wenn du die Kartenmarkierung im Chat teilst, wird die Beschreibung mitgeschickt.
- Der Wegpunkt verschwindet, sobald du mit dem NPC sprichst.

**Im Spiel**
- Item-Tooltips (Taschen, Bank, Auktionshaus, Beute) zeigen, wie viel du nach deinem aktuellen Filter noch brauchst.
- Erzadern und Kräuter in der Welt zeigen, was du daraus noch brauchst und wie oft du ungefähr noch sammeln solltest: bis sie grau werden und für deine Berufe.
- **Sammelbares hervorheben** (Tab Einstellungen oder `/berufe glitzern`): Kräuter, Erzadern und häutbare Tiere in der Nähe leuchten, hell, wenn du das Material brauchst oder Sammeln noch Skillpunkte bringt, sonst grau. Automatisch an, wenn der Charakter Kräuterkunde, Bergbau oder Kürschnerei hat (das Spiel zeigt nur das nächste Objekt bis ca. 15 m). Getrennt davon spielt **Ton** (daneben oder `/berufe glitzern ton`) einen leisen Hinweiston, sobald etwas Sammelbares in der Nähe ist. Läuft zusammen mit PÄNIK Gildentools; dort Erz und Kräuter ausschalten, sonst leuchten beide.
- **Sammelgebiete** (Tab Route, unter Kräuterkunde, Bergbau, Kürschnerei und Angeln): die besten Karten für deinen aktuellen Skill nach Dichte und Nähe, jeweils mit dem Skill-Bereich, in dem sie sich lohnen, damit du siehst, wann ein Wechsel ansteht. Klick: öffnet die Karte mit passenden Fundpunkten und Rundweg (auch auf der Minimap); Rechtsklick blendet Fundpunkte und Rundwege ein oder aus (die Auswahl bleibt). Fundpunkte und Rundweg gibt es für Kräuterkunde und Bergbau; bei Kürschnerei und Angeln öffnet der Klick nur die Karte. Kräuter, Erze und Tiere aus den WoW-Forever-Daten von QuestieDB; Angeln nach Classic-Mindestskill je Gebiet. Auf der Weltkarte steht beim Überfahren einer Zone unter ihrem Namen der Skill-Bereich der Sammelberufe, die dein Charakter gelernt hat. Ein Feld unten links auf der Weltkarte schaltet Berufe (Kräuter als Quadrate, Erze als Rauten, je eigene Wegfarbe), einzelne Materialien und Skill-Farben ein oder aus. Fehlen Kräuter- oder Erzstellen in den Daten, lernt BerufeTracker sie beim Sammeln dazu.
- Gegner zeigen, welche deiner benötigten Materialien sie fallen lassen, dazu Stoff von Humanoiden und Leder von Wildtieren (Kürschnern) ihrer Stufe.
- Waffen und Rüstung zeigen, welches Verzauberungsmaterial Entzaubern ungefähr ergibt, wenn du es brauchst.
- Das Berufsfenster des Spiels umrahmt das Rezept, das deine Route als Nächstes empfiehlt; beim Drüberfahren siehst du, welcher Guide es empfiehlt, die benötigten Materialien und welche Charaktere sie haben. Ein BerufeTracker-Reiter an der Seite des Berufsfensters (neben den Berufssymbolen und dem ATT-Reiter) dockt das BerufeTracker-Fenster mit der Route dieses Berufs direkt daneben an; ein weiterer Klick löst es wieder.
- **Bank und Post** (Tab Einstellungen, „Hilfe an Bank und Briefkasten“, standardmäßig aus): An der Bank listet „Aus der Bank holen“, was dieser Charakter für seine Berufe noch braucht und, je anderem Charakter, was er braucht und du in deiner Bank übrig hast; „Alles Benötigte entnehmen“ legt es in die Taschen. Am Briefkasten listet „Post an deine Charaktere“, was deine anderen Charaktere noch brauchen und du in den Taschen übrig hast; „Für … anhängen“ trägt den Empfänger mit vollem Namen ein und hängt es an, alles auf einmal oder ein einzelnes Material; abschicken mit „Senden“ (mit „Post automatisch abschicken“ schickt „An … senden“ es gleich ab). Verschicktes zählt sofort beim Empfänger. Während es läuft, wird der Knopf zu „Stopp“.

**Fenster**
- Tab Charaktere: Stufe, Gilde, Gold, Berufe und Materialien jedes Charakters; nach Fraktion gruppiert (eigene oben, dann die andere), je Fraktion die Charaktere nach Stufe und danach ihre Gildenbanken, mit Fraktionsfarbe und Banner. Du wählst, wessen Bestand mitzählt.
- Das Fenster lässt sich in der Größe ändern; aufgeklappte Berufe merkt es sich je Charakter.

## Bedienung

- `/berufe` oder der Minimap-Button öffnen das Fenster.
- Für die Preise öffnest du das Auktionshaus und klickst auf „Preise scannen“ (oder `/berufe scan`).
- `/berufe skill <Beruf> <Wert>` setzt einen Skill von Hand, falls er nicht erkannt wird. Ohne Wert gilt wieder die automatische Erkennung.
- Jeder Charakter muss sich einmal mit dem Addon einloggen, damit seine Berufe bekannt sind. Seine Bank wird erfasst, sobald du sie einmal öffnest.

## Grenzen

- Namen von Items, Lehrern, Händlern und Vorkommen kommen aus dem Spiel und aus der QuestieDB. Bei Italienisch und bei den wenigen Rezepten ohne hergestelltes Item (etwa Verzauberungen) stehen sie auf Englisch.
- Entfernungen sind Luftlinie und gelten nur auf demselben Kontinent.
- Nicht für jedes Rezept ist ein Fundort bekannt.
- Händler- und Fundortdaten stammen aus der QuestieDB. Sie können einzelne Fehler enthalten.

## Quellen und Dank

- **Routen:** [Metabot](https://metabot.gg/en/wow-forever/professions), [RankedBoost](https://rankedboost.com/world-of-warcraft/forever/), [Wowhead](https://www.wowhead.com/forever/profession-leveling-guides), [wowtbc.gg](https://wowtbc.gg/warcraftforever/), [GoldGoblin](https://classic.goldgoblin.net/berufe/) und [wow-professions](https://www.wow-professions.com/forever/). Die Routen wurden für das Addon zusammengefasst. Die vollständigen Guides mit allen Erklärungen findest du auf den jeweiligen Seiten, der Link steht im Addon bei der Guide-Auswahl.
- **Lehrer, Händler und Fundorte** wurden aus der QuestieDB (GPLv3) erzeugt. Danke an das Questie-Team und alle Mitwirkenden. BerufeTracker ist kein Projekt des Questie-Teams.
- **Beutechancen und Mengen** der Gegner stammen aus der [cMaNGOS-Classic-Datenbank](https://github.com/cmangos/classic-db) (GPLv3). Es sind Werte aus Classic 1.12, in WoW Forever können sie abweichen.
- **Rezepte, Farbgrenzen und Reagenzien** für den „Günstigsten berechneten Weg“ stammen aus den Spieldaten von WoW Forever über [wago.tools](https://wago.tools); Lehrerkosten und Händlervorrat aus der cMaNGOS-Classic-Datenbank.

## Lizenz

GPLv3, siehe `LICENSE.md`.
