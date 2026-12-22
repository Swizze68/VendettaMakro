## Neu in 2.5.12

- Rappelz Erweckung, **kein unnötiges Neuanfahren bei der Erweckung**: Das Spiel zeigt den neuen Wurf erst einige Zeit nach dem Klick. Bisher fuhr der Bot zu früh aufs Item, sah noch den alten Tooltip und musste bei jedem Wurf neu anfahren. Jetzt merkt er das in den ersten drei Würfen und lernt die passende Wartezeit selbst. Bringt es nichts, bleibt alles wie eingetragen. Wie viel Zeit das spart, hängt vom Spiel ab: Kommt das Ergebnis erst rund 3 Sekunden nach dem Klick, wird es kaum schneller, kommt es früher, bis zu etwa 2 Sekunden je Wurf (im Nachbau gemessen). Abschalten: `TempoLernen=0` unter `[Allgemein]` in der `RappelzErweckung.ini`.
- **Weniger unnötige Halte bei Skills**: Eine einzige schlechte Lesung („Requisition“ statt „Magical Requisition“) hielt den Bot an, obwohl die anderen Lesungen klar einen anderen Skill zeigten. Jetzt rollt er dann weiter.
- **Treffer sicherer erkannt**: Steht ein Stat mehrmals im Tooltip (z. B. Critical Power +17 +13 +16), galt ein Treffer als „UNKLAR“, wenn eine Lesung eine der Zeilen verpasst hatte. Zeigen zwei Lesungen alle Zeilen vollständig, ist es jetzt ein Treffer.
- Hängt das Spiel und klickt der Bot deshalb ein zweites Mal, konnte er danach um einen Wurf hinterherhinken und einen Treffer erst nach dem nächsten Klick sehen. Er wartet jetzt ab und sieht nochmal hin.
- Das Protokoll je Lauf zeigt die Zeit bis zum Tooltip und am Ende die Würfe und das Tempo.

## Neu in 2.5.11

- Rappelz Erweckung, neue Auswahl **Waffe (Lv 195)** neben „Erweckung“ und „Identifikation“, für die Höllen-Waffen. Das Fenster **Wunsch-Stats** zeigt je Waffentyp (14 Typen) alle Stats, die bei der Identifikation möglich sind, mit ihrem Bereich. Stat anhaken, Min und Max eintragen, fertig. Dazu lässt sich einstellen, wie viele Soul-Slots die Waffe mindestens haben muss.
- Die Stats stehen in Gruppen, so wie das Spiel sie würfelt. Von „Zusatz“, „Abwehr“ oder „LP/MP/Krit.“ steht immer nur eine Zeile im Tooltip. Hakst du dort mehrere an, reicht eine davon. Beim „Effekt“ gehören die Zeilen mit „+“ zur Zeile darüber.
- Rechts unten im Fenster steht in Klartext, wonach der Bot sucht. Änderungen gelten sofort, und jeder Waffentyp behält seine eigenen Wunsch-Stats.
- Die Effekt-Zeile mit Prozent („Int. +8%“) ist für die Texterkennung schwer zu lesen. Der Bot erkennt den Effekt deshalb auch an seiner Nummer („[ID:700132]“) oder an den übrigen Werten.
- Leere Slots unter „[ Next Level Effect]“ zählen jetzt auch, wenn die Überschrift sauber gelesen wurde. Vorher meldete der Bot bei solchen Waffen 0 Slots.

## Neu in 2.5.10

- Rappelz Erweckung: Falscher Treffer bei „Slots“ behoben. Die Klassenzeile „Overlord:“ wird oft als „(Yerbrd:“ gelesen und zählte dann als leerer Slot – ein Item mit 2 oder 3 Slots galt so als 4-Slot-Item und der Bot hielt an. Diese Zeilen zählen nicht mehr, und Slots werden nur noch gezählt, wenn sie lückenlos unten im Tooltip stehen.

## Neu in 2.5.9

- Code aufgeräumt: eine unbenutzte Funktion entfernt, doppelten Code für Bildschirmausschnitte und PNG-Bilder zusammengelegt, überflüssige Variablen entfernt. An der Bedienung ändert sich nichts.

## Neu in 2.5.8

- Neuer Schalter **Debug-Modus** (Einstellungen, neben „Fehlerprotokoll öffnen“): Die Rappelz Erweckung speichert dann bei jedem Wurf das gelesene Bild im Ordner `Erweckung_Logs\Debug` und schreibt eine Zeile in `debug.txt` (Uhrzeit, Wurf, Ergebnis, gelesener Bereich, Mausposition, Zeit bis zum Tooltip). Auch „Test (Stats lesen)“ speichert ein Bild.
- Es bleiben nur die neuesten 300 Bilder. Ist `debug.txt` größer als 2 MB, wird sie zu `debug_alt.txt`. Nur zur Fehlersuche einschalten, das Speichern kostet etwas Zeit.
- Programmfehler stehen wie bisher immer in `Vendetta_Fehler.txt`.

## Neu in 2.5.7

- Rappelz Erweckung, neuer Schalter **Lesebereich** (neben „Punkt übernehmen“): Er zeigt einen Kasten, den du dorthin ziehst, wo der Tooltip erscheint. Gelesen wird dann nur, was im Kasten steht. Leiste oben ziehen = verschieben, Rand oder Ecke ziehen = Größe ändern, ✕ oder nochmal den Schalter = aus. Lage und Größe bleiben gespeichert.
- Der Kasten nimmt dem Spiel nie den Fokus. Innen ist er offen, Maus und Klicks gehen dort ins Spiel. Während die Erweckung rollt, lässt er auch an Rand und Leiste alle Klicks durch. Er gilt auch im Hintergrund-Modus. Solange er an ist, fragt „Kalibrieren“ keine Ecken mehr ab.
- Ist der Lesebereich aus, bleibt alles wie bisher: Der Tooltip wird rund um die Maus gesucht.
- Rappelz Erweckung, Waffen: Unter den Werten stehen „[ Next Level Effect]“, die Seelenkraft und die Seelensteine (z. B. „Strength +70 / Strength +2%“). Wurde die Überschrift ohne „[“ gelesen, zählten diese Zeilen mit. Das gab Stopps wie „WERT UNKLAR … Strength: unlesbar“ und hätte auch einen falschen Treffer melden können. Ab „Next Level Effect“ zählen jetzt nur noch die leeren Slots.

## Neu in 2.5.6

- Rappelz Erweckung, Min/Max-Liste der Höllen-Waffen (**Shift+F7**): Die Armbrust (Lycan's Crossbow) stand mit den Werten des 1H Schwerts in der Tabelle. Sie hat dieselben Werte wie der Bogen und zeigt jetzt auch diese, z. B. P. Atk 797 – 1813,5 statt 398,5 – 906,8, dazu die Abschnitte Reflex und M. Abwehr.

## Neu in 2.5.5

- Rappelz Erweckung: Die Min/Max-Liste der Höllen-Waffen (**Shift+F7**) ist jetzt eine Tabelle wie das F7-Fenster, und zwar **je Waffentyp**. Oben wählst du den Typ: 1H oder 2H Stab, 1H oder 2H Schwert, Dolch, Axt, Kolben, Speer, Bogen, Armbrust, Schild oder Spiegel. Darunter stehen nur die Werte dieses Typs.
- Die Abschnitte zeigen, was zusammen gewürfelt wird: Von jeder Überschrift mit „eine davon“ steht höchstens eine Zeile im Tooltip. Ein Effekt kommt immer als Ganzes, die Zeilen mit „+“ gehören zur Zeile darüber.
- Werte mit ✓ sind an echten Tooltips geprüft (Mark's Stick, Mirror of Janua, Poison Dagger, Gladius, Lartis's Bow). Typen ohne Tooltip sind als „vermutet“ markiert.
- Die Tabelle ist in Vendetta eingebaut, eine eigene Datei braucht es nicht mehr. Ist eine der beiden Min/Max-Listen schon offen, erscheint die andere daneben statt darüber. Unten in jeder Liste führt ein Knopf zur anderen.

## Neu in 2.5.3

- Rappelz Erweckung, Skill als Ziel: Der Bot meldete manchmal einen Treffer, obwohl ein ganz anderer Skill im Tooltip stand – z. B. „TREFFER: Grim Attrition“ bei „Oracle: +1 Premonition“. Er hat nur mit den Skills der Klassen deines Ziels verglichen. Jetzt prüft er jeden möglichen Treffer gegen die Skills aller Klassen und rollt weiter, wenn ein anderer Skill klar besser passt.
- Rappelz Erweckung: zweite Min/Max-Liste für die Höllen-Waffen (Lv 195). Aufruf mit **Shift+F7** auf der Seite „Rappelz Erweckung“ oder über den neuen Knopf unten im Min/Max-Fenster (F7). Nochmal drücken oder Esc schließt sie.
- Die Liste kommt aus der Datei `Min_Max_Liste_Hoellenwaffen.txt` im Ordner von Vendetta und wird bei jedem Öffnen neu gelesen. Fehlt die Datei, steht ein Hinweis in der Statuszeile.
- Die Taste lässt sich in der `RappelzErweckung.ini` unter `[Tasten] MinMaxHoelle` ändern. Wie F7 gilt sie nur, solange Vendetta die Erweckungs-Seite zeigt (oder eine der Listen vorne ist), und während eines Laufs bleibt die Liste zu.

## Neu in 2.5.2

- Rappelz Erweckung, Skill als Ziel: Der Bot hielt manchmal mit „Skill unklar“ an, obwohl im Tooltip klar ein anderer Skill stand – z. B. „Lawine“ (gelesen als „Lavvine“) bei Ziel Corpse Mine oder nur der Anfang eines langen Namens, der im Tooltip umbricht („Massen …“, „Kleine …“). Solche Skills erkennt er jetzt und rollt weiter.
- Umgekehrt hält er jetzt sicher an, wenn nur ein Stück des deutschen Namens deines Ziels zu lesen ist (z. B. „Leichen…“ für Corpse Mine), statt das Item wegzurollen.

## Neu in 2.5.1

- Rappelz Erweckung: Das Mini-Icon mit rotem Schein kam bisher nur beim Start über den Knopf „ERWECKUNG STARTEN“. Jetzt verkleinert sich Vendetta auch beim Start mit der Start/Stopp-Taste der Erweckung (F10) zur Maske.
- Die Maske ist beim Start gleich rot (vorher kurz weiß).

## Neu in 2.4.0

- Mini-Icon jetzt auch bei der Rappelz Erweckung: Beim Start verschwindet das Fenster und nur die Maske bleibt, wie beim Makro (Einstellung „Beim Start zum Icon verkleinern“).
- Läuft die Erweckung, leuchtet die Maske rot statt türkis. Laufen Makro oder Clicker gleichzeitig, ist der Schein links türkis und rechts rot. Die Augen für Instanz 2 und 3 bleiben wie gewohnt.

## Neu in 2.3.1

- Beim Start ohne Administratorrechte startet sich Vendetta selbst neu. Dabei landete jedes Mal ein unnötiger Eintrag („slots“) im Fehlerprotokoll. Behoben.

## Neu in 2.3.0

**Fehlerprotokoll**

- Läuft in Vendetta etwas schief, steht der Fehler mit Uhrzeit, Version, Seite und dem, was gerade lief, in `Vendetta_Fehler.txt` im Programmordner.
- Es erscheint kein Fehlerfenster mehr über dem Spiel: Vendetta läuft weiter, unten steht ein Hinweis, beim ersten Fehler kommt eine Windows-Benachrichtigung.
- Auch Fehler, die die Erweckung selbst abfängt (Lauf, Test, Hintergrund), werden notiert. Derselbe Fehler wird nur ab und zu mitgezählt, damit die Datei klein bleibt.
- Einstellungen: Knopf „Fehlerprotokoll öffnen“.

## Außerdem seit Version 2.0.0

**Rappelz Erweckung**

- Bei der Erweckung (Awakened Bonuses) zählen gleiche Stats zusammen: Wisdom +32 und Wisdom +38 ergeben 70, Min und Max gelten für die Summe. Im Log steht „Wisdom=+70 (+32 +38)“, die Chancen-Anzeige rechnet ebenso.
- Hat ein Item beides, steht links das Item mit [Awakened Bonuses] und rechts [Effect of Identification]. Jede Art liest nur ihre eigene Spalte von oben nach unten, Texte aus Fenstern daneben (z. B. Chat) werden nicht mehr mitgelesen.
- Ist eine Zeile nicht sicher gelesen, hält der Bot an, statt ein gutes Item wegzurollen. Eine nur halb gelesene Zeile wird nicht mehr doppelt gezählt.
- Die Haken-Spalte (✓ / ✗) in der Zielliste ist weg: Jede Zeile ist ein Ziel. Kommt ein Stat ein zweites Mal dazu, ersetzt er die alte Zeile. Früher ausgeschaltete Zeilen fallen beim Update weg.
- Kommt ein Treffer erst nach „keine Änderung“ an, steht er jetzt auch im Log und unter „Bester Wurf“.

**Tasten-Test im Hintergrund** (Einstellungen)

- Schickt eine Taste im Hintergrund an das Spiel der gewählten Instanz und prüft am Spielbild, ob sie angekommen ist. Am besten eine Taste, die ein Fenster öffnet (z. B. Inventar). Sie wird zweimal gedrückt, damit es wieder zugeht.
- Kommt sie mit deiner Einstellung nicht an, probiert der Test die anderen Arten durch (Post/Send, Aktiv halten) und bietet an, die passende zu übernehmen.
- Kann Vendetta das Spielbild nicht lesen, fragt der Test nach, ob sich im Spiel etwas getan hat.
