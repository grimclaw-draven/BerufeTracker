# Changelog

## 1.8.5

- Route: Rezepte, die ein Guide anders schreibt als das Spiel (z. B. „Doppeltgenähte Wollschultern“), tragen jetzt den Namen aus dem Spiel, und ein Klick darauf öffnet wieder das Berufsfenster

## 1.8.4

- Weltkarte und Minimap: Es werden nur noch Kräuterkunde und Bergbau angezeigt, Kürschnerei ist von der Karte entfernt; ein Klick auf ein Kürschner-Gebiet in der Route öffnet nur die Karte
- Filter „Gelernte Berufe (bester Charakter)“: Der Hinweis sagt jetzt, dass dein aktueller Charakter zuerst zählt und der beste nur, wenn deiner den Beruf nicht hat

## 1.8.3

- Route: Bei mehreren Charakteren (z. B. „Alle Charaktere (gelernte Berufe)“) zählen jetzt Skill und Schritte des eingeloggten Charakters, wenn er den Beruf hat, statt des Charakters mit dem höchsten Skill; Berufe, die nur ein anderer Charakter hat, zeigen weiter dessen Route

## 1.8.2

- Weltkarte: Teilen sich mehrere Erzarten eine Fundstelle, liegt jetzt die nützlichste Farbe oben (oranges Kupfer wird nicht mehr von rotem Zinn verdeckt)

## 1.8.1

- Für WoW Forever 1.60.2 aktualisiert (auf CurseForge auch für 1.60.2 eingetragen)
- Bank: Für einen anderen Charakter Entnommenes wird nicht mehr immer wieder angeboten; Entnommenes füllt vorhandene Stapel in den Taschen auf, statt neue anzulegen
- Post: Barren und andere Zwischenprodukte werden jetzt auch Charakteren vorgeschlagen, die sie nicht selbst herstellen können (z. B. Kupferbarren für einen Charakter ohne Bergbau)
- Bergbau: Klick auf einen Barren in der Route oder Materialliste öffnet das Verhütten
- „Günstigster berechneter Weg“: Übriges Material, das kein Weg mehr braucht, wird für ein paar zusätzliche Herstellungen genutzt, wenn es sich lohnt („Versuch mit Vorrat“); der Tooltip zeigt die Chance auf einen Skillpunkt und die Werte
- Verfärbte Heiltränke lehrt nicht der Lehrer: markiert als „Rezept fehlt“, Tooltip und Klick zeigen, wer sie lehrt

## 1.8.0

- Tab Charaktere nach Fraktion gruppiert: eigene Fraktion oben („zählt mit“), darunter die andere mit eigener Überschrift; Charaktere nach Stufe, danach die Gildenbanken je Fraktion
- Jeder Charakter mit Hintergrund in Fraktionsfarbe und Fraktionsbanner (Gildenbanken: Wappenrock)
- Auswahlmenüs (Guide, Filter) mit dem Rahmen des Spiels und dem Fensterhintergrund, Zeilen abwechselnd abgesetzt

## 1.7.1

- Post: Der Empfänger wird jetzt mit vollem Namen samt Nachnamen eingetragen, damit der Brief ankommt
- Der Betreff wird beim erneuten Klick nicht mehr leer
- Automatisch abschicken ist jetzt optional („Post automatisch abschicken“ im Tab Einstellungen, standardmäßig aus); sonst hängt „Für … anhängen“ nur an und du schickst mit „Senden“ ab

## 1.7.0

- Hilfe an Bank und Briefkasten (Tab Einstellungen, standardmäßig aus): An der Bank zeigt ein Fenster, was dieser Charakter für seine Berufe braucht und was deine anderen Charaktere aus deiner Bank brauchen; „Alles Benötigte entnehmen“ legt es in die Taschen
- Am Briefkasten: was deine anderen Charaktere noch brauchen und du in den Taschen übrig hast; ein Klick hängt es an und schickt es ab („An … senden“), alles auf einmal oder ein einzelnes Material; Verschicktes zählt sofort beim Empfänger
- Beim Entnehmen und Senden wird der Knopf zu „Stopp“

## 1.6.0

- Neuer Tab „Einstellungen“: Filter, „Nur Offenes“, welcher Bestand zählt, Sammelberufe ausschließen, Hervorheben und Ton; die Kopfzeile von Route und Materialien ist schlanker
- Wählbar, welches Material als vorhanden zählt: alle Charaktere der Fraktion, nur der aktuelle Charakter (Taschen, Bank, Post) oder nur dessen Taschen
- Berechnete Wege aktualisieren sich ein paar Sekunden nach dem Looten, einem Skillpunkt oder einem neuen Rezept, im Hintergrund ohne Ruckeln (im Kampf wird gewartet); Knopf „Wege neu berechnen“ in der Route
- Kaufkosten stehen jetzt fest unten in Route und Materialien
- Umschalt+Klick auf ein Material sucht es im Auktionshaus oder fügt es in den Chat ein, wie in den Taschen
- Berechnete Wege nutzen den Bestand sinnvoller: Material, das ohnehin aufgebraucht würde, zählt nicht mehr als gratis, dadurch werden günstigere Rezepte gewählt
- Lehrer-Rezepte werden erst ab dem Skill vorgeschlagen, ab dem WoW Forever sie lehrt (z. B. Einfache Schlammpackung ab 90, Heiltrank ab 110); auch übernommene Guide-Abschnitte halten sich daran
- Behoben: Ein Rezept, das knapp unter dem eigenen Skill lernbar ist (z. B. Rote Wolltasche bei 91), wurde vorgeschlagen, als wäre das Muster gratis
- Behoben: Der gemeinsame Rundweg auf der Karte blieb nach neu gelernten Fundstellen alt
- Auswahlknöpfe sehen jetzt immer hervorgehoben aus

## 1.5.1

- „Nur Offenes“ blendet Berufe mit Skill 300 jetzt ganz aus
- Fehlende Rezepte zeigen, wo es sie gibt: nächster Händler, Quest mit Questgeber oder Gegner und Gebiete, in denen sie droppen
- Klick auf ein fehlendes Rezept: Wegpunkt zum Händler, sonst zum Questgeber oder zu einem Gegner, der es droppt; jeder weitere Klick springt zum nächsten („Questgeber 1 von 2“)
- Viele weitere Händlerrezepte von WoW Forever haben einen Preis und werden jetzt in den berechneten Wegen berücksichtigt, deren Empfehlungen sich dadurch ändern können
- Rezepte und Reagenzien auf dem aktuellen Stand der Spieldaten von WoW Forever; auch Fundorte, Händler und Sammelgebiete sind aktualisiert
- Ist kein genauer Ort bekannt, stehen Name und, falls vorhanden, Gebiet ohne Wegpunkt da

## 1.5.0

- Sammelgebiete: Unter Kräuterkunde, Bergbau, Kürschnerei und Angeln zeigt die Route die besten Karten für deinen aktuellen Skill nach Dichte und Nähe, mit dem Skill-Bereich, in dem sie sich lohnen, und eingefärbt nach Schwierigkeit. Klick öffnet die Karte, Rechtsklick blendet alles wieder aus
- Weltkarte: Fundpunkte und Rundweg für deine Sammelberufe auf jeder Zonenkarte und auf der Minimap; Kräuter als Quadrate, Erze als Rauten
- Auswahlfeld auf der Weltkarte (Knopf unten links): Kräuterkunde und Bergbau ein/aus, gemeinsamer Rundweg für beide, einzelne Materialien mit Symbol und Skill-Farben (grau bis rot)
- Beim Überfahren einer Zone auf der Weltkarte steht der Skill-Bereich deiner Sammelberufe dort
- Fundstellen, die in den Daten fehlen, lernt BerufeTracker beim Sammeln dazu
- Angeln: Skill-Bereich je Gebiet und Empfehlung des anspruchsvollsten Gebiets, in dem du noch zuverlässig fängst
- Lehrer: viele fehlende Lehrer ergänzt (andere Titel, Lehrer von WoW Forever); Lehrer lehren einen Rang mehr als in Classic, wie im Spiel beobachtet
- Klick auf einen Lehrer oder ein Material: Wegpunkt und Karte beim nächsten, jeder weitere Klick springt zum nächsten („Lehrer 1 von 18“)
- BerufeTracker-Reiter am Berufsfenster (neben dem ATT-Reiter): dockt die Route des offenen Berufs daneben an
- Leuchten und Ton nur für Sammelberufe, die der Charakter gelernt hat; häutbare Leichen mit Beute werden erkannt; läuft zusammen mit der NPC-Pause von PÄNIK
- Gegner-Tooltip: „Kürschnern“ in der Skill-Farbe für dieses Tier; nicht häutbare Tiere zeigen kein Leder mehr
- Tooltip von Kräutern und Erz zeigt die aktuelle Chance auf einen Skillpunkt
- Wegpunkt-Leiste steht jetzt neben der Minimap
- Klick auf einen Routen-Schritt oder ein herstellbares Material: Das Berufsfenster öffnet sich mit ausgewähltem Rezept und eingetragener Menge (höchstens so viel, wie du gerade herstellen kannst); fehlt das Rezept: Wegpunkt zum Rezepthändler bzw. Lehrer
- Tooltips von Routen-Schritten und herstellbaren Materialien zeigen die aktuelle Chance auf einen Skillpunkt beim Herstellen
- Rechtsklick auf den Minimap-Button, den Kartenknopf oder ein Sammelgebiet blendet Fundpunkte und Rundwege ein oder aus; deine Auswahl bleibt erhalten

## 1.4.0

- „Sammelbares hervorheben“ (früher „Erze/Kräuter hervorheben“) ist automatisch an, wenn der Charakter Kräuterkunde, Bergbau oder Kürschnerei hat, mit deutlich größerem Glitzereffekt: pulsierender Schein, Lichtstrahl und funkelnde Sterne, die um das Objekt kreisen
- Kürschnerei: häutbare Tiere leuchten ebenfalls (hellbeige), grau, wenn dein Skill nicht reicht
- Neue Option „Ton“ daneben (oder /berufe glitzern ton): ein leiser Hinweiston, sobald etwas Sammelbares in der Nähe ist, einmal je Objekt; mit oder ohne Leuchten
- Läuft zusammen mit PÄNIK Gildentools, statt auszubleiben; dort Erz und Kräuter ausschalten, sonst leuchten beide
- Tooltip von Kräutern und Erz endet mit einer Leerzeile, damit die Zeilen anderer Addons darunter abgesetzt sind

## 1.3.2

- Minimap-Button: Tooltip mit kurzer Beschreibung und was Klicken und Ziehen bewirken
- Der Minimap-Button nutzt LibDBIcon, wenn ein anderes Addon die Bibliothek mitbringt; Minimap-Sammler (z. B. Leatrix Plus) zeigen ihn dann mit eigenem Tooltip
- Die Addon-Liste zeigt die Versionsnummer statt „@project-version@“

## 1.3.1

- Neue Option „Erze/Kräuter hervorheben“ (Tab Materialien oder /berufe glitzern): Kräuter und Erzadern in der Nähe leuchten, hell, wenn du das Material brauchst oder Sammeln noch Skillpunkte bringt; bleibt aus, solange PÄNIK Gildentools oder ein anderes Addon das schon macht
- Die berechneten Wege verbrauchen vorhandenes Material zuerst, solange es noch Skillpunkte bringt (z. B. Gegengift vor Wollverband, Matschschnapper vor Wels); der schnellste Weg nur, wenn es keine zusätzliche Zeit kostet
- Rezepte zählen nur beim Charakter der Route als gelernt, wenn er den Beruf hat; sonst zählen die Rezepte deiner anderen Charaktere
- Tooltip von Kräutern und Erz: wie oft du ungefähr noch sammeln solltest, bis grau und für deine Berufe
- Tooltip: „Fehlt noch“ ist rot

## 1.3.0

- Neuer eigener Guide „Schnellster berechneter Weg“: die Rezepte mit der kürzesten Herstellzeit, inklusive Abklingzeiten von Materialien wie Mondstoff
- Herstellzeit und Kosten ab jetzt unter jedem Beruf, für jeden Guide
- „Günstigster Guide-Weg“ wird jetzt wie „Günstigster berechneter Weg“ Skillpunkt für Skillpunkt berechnet; keiner der beiden ist je teurer als einer der anderen Guides
- Die eigenen Wege rechnen die Chance auf einen Skillpunkt für jeden Punkt ein und nutzen deine Materialien nur, solange sie reichen
- Kein Ruckeln mehr nach dem Herstellen: die eigenen Wege werden beim Öffnen des Fensters im Hintergrund berechnet
- Neuer Standardfilter „Aktueller Charakter“; Filter umbenannt in „Alle Charaktere (gelernte Berufe)“, „Gelernte Berufe (bester Charakter)“ und „Alle Berufe (auch ungelernte)“. Die Route zeigt nur die Berufe der Auswahl, ungelernte nur mit ihrem ersten Lehrer
- Materialien und Route zeigen dieselben Kaufkosten, inklusive Lehrer, Rezepte und einer Schätzung für Materialien ohne Preis
- Berufsfenster des Spiels: das Rezept, das deine Route als Nächstes empfiehlt, hat einen feinen Rahmen und einen getönten Hintergrund; beim Drüberfahren siehst du, welcher Guide es empfiehlt, die Materialien und welche Charaktere sie haben
- Kräuter und Erz: der Tooltip zeigt, ob Sammeln noch Skillpunkte bringt
- Tab Charaktere: Stufe, Gilde, Gold, Berufe und Materialien jedes Charakters; Gildenbanken stehen bei den Charakteren ihrer Gilde
- Goldbeträge mit Münzsymbolen
- Fenster: Mindestgröße, klarere Einrückung; aufgeklappte Berufe werden je Charakter gemerkt
- Behoben: Taschen, Skills und Rezepte eines Charakters konnten beim Ausloggen verloren gehen

## 1.2.0

- Zwei eigene Guides: „Günstigster berechneter Weg“ (aus allen Rezepten des Berufs in den Forever-Spieldaten: je Skillpunkt das billigste Rezept nach Farbe und Chance) und „Günstigster Guide-Weg“ (aus den Schritten der anderen Guides)
- Kosten ab jetzt für jeden Guide in den Guide-Menüs und neben „Guide für alle:“, mit Lehrer- und Rezeptkosten; vorhandene Materialien zählen gratis
- Händlerware mit begrenztem Vorrat zählt nur, wenn sie im Auktionshaus ist; der Preisscan erfasst jetzt auch Rezept-Items
- Zwischenprodukte (Ballen, Barren …) werden im Auktionshaus gekauft, wenn das billiger ist als Herstellen
- Die Route folgt dem im Filter gewählten Charakter; zuerst die Hauptberufe, dann Erste Hilfe und Kochkunst, Angeln zuletzt
- Schritte mit langer Abklingzeit oder nur über eine Quest werden markiert
- Das Fenster lässt sich in der Größe ziehen
- Gegner-Tooltips zeigen, welche benötigten Materialien sie droppen, mit Chance und Menge (Daten: cMaNGOS)
- Entzaubern: Der Item-Tooltip zeigt die möglichen Ergebnisse mit Chance und Menge
- Handwerksmaterial, das keine Route braucht, zeigt „Für keine Route gebraucht“

## 1.1.1

- Bedarf an Erzadern und Kräutern erscheint jetzt zuverlässig, auch beim direkten Wechsel von einem Vorkommen zum nächsten
- Portugiesisch: Knopf „Escanear preços“ statt „Varrer preços“
- READMEs in allen Spielsprachen

## 1.1.0

- Alle Spielsprachen: Englisch, Deutsch, Französisch, Spanisch, Portugiesisch, Italienisch, Russisch, Koreanisch und Chinesisch (vereinfacht und traditionell)
- Namen von Items, Rezepten, Lehrern, Händlern und Vorkommen in der Sprache des Spiels
- Berufe, Items und Rezepte werden unabhängig von der Spielsprache erkannt

## 1.0.1

- Lehrer-Rang Lehrling (1-75) in der Route ergänzt
- Alle Ränge zeigen ihren Bereich, z. B. „Geselle (75-150)“
- Abgeschlossene Ränge nennen weiterhin ihren Lehrer
- Der aktuelle Rang bleibt farbig und bei „Nur Offenes“ sichtbar

## 1.0.0 – erste Veröffentlichung

- Materialbedarf aller Berufe 1–300, aufgelöst bis zu den Grundmaterialien, über alle Charaktere und Banken hinweg
- Filter „Alle Berufe“ zählt jeden Charakter mit seinen eigenen Berufen und seinem Skill zusammen; außerdem „Gelernte Berufe“, „Jeder Beruf einmal“ (auch ungelernte) und einzelne Charaktere; Sammelberufe ausschließbar
- Bedarf und Bestand zählen nur für Charaktere der aktuellen Fraktion
- Routen aus sechs Guides wählbar, mit Rezeptstatus und Lehrer-Besuchen
- Auktionshaus-Scan mit Kostenanzeige
- Bezugsquellen je Material: Vorkommen, Gegner, nächste Händler
- Wegpunkte zu Lehrern und Händlern mit Richtungspfeil, Kartenbeschriftung und Beschreibung im Chat-Link
- Bedarf in Item-Tooltips und an Erzadern und Kräutern in der Welt
- Berufe, Kategorien und Materialien alphabetisch sortiert
