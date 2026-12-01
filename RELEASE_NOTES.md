## Neu in 1.3.0

**Rappelz Erweckung – Hover und Tooltip deutlich zuverlässiger**

- Wird der Tooltip nicht gelesen, probiert der Bot verschiedene Leseeinstellungen und Anfahrten, statt nach kurzer Zeit abzubrechen. Auch ohne erkannte Überschrift werden die Werte gefunden.
- Klicks werden kurz gehalten, und der Bot wartet, bis der Tooltip den Enhance-Knopf nicht mehr verdeckt.
- Verklickt oder Klick verschluckt: bis zu 8 neue Anläufe, leicht versetzt (vorher 3). Anläufe zählen nicht als Versuch.
- Liegt ein anderes Fenster über dem Spiel, wartet der Bot, statt dort hineinzuklicken.
- Alter und neuer Wurf werden über die Zahlen verglichen und nicht mehr verwechselt.

**Entfernt:** Das Skill-Log gibt es nicht mehr, es wird nichts mehr mitgezählt. Eine vorhandene `Skill_Log.txt` kann gelöscht werden.
