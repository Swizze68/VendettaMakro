; ============================================================================
; RAPPELZ ERWECKUNG - Bibliothek (AutoHotkey v2)
; ----------------------------------------------------------------------------
; Enthält die komplette Logik als eine Klasse "Erweckung", OHNE Hotkeys und
; ohne eigene Startlogik. Dadurch kann sie in jedes Skript (z.B. Vendetta)
; per #Include eingebaut werden, ohne dort etwas zu stören.
;
; Einbinden:
;   #Include *i OCR.ahk                ; https://github.com/Descolada/OCR
;                                      ; (*i: Skript startet auch ohne, nur die
;                                      ;  Erweckung meldet dann, dass OCR fehlt)
;   #Include RappelzErweckung_Lib.ahk
;   Erweckung.Init(A_ScriptDir "\RappelzErweckung.ini")   ; einmal beim Start
;
; Bedienen (z.B. aus Hotkeys oder GUI-Buttons):
;   Erweckung.StartCalibration()   Kalibrierung starten
;   Erweckung.CalTake()            Punkt unter der Maus übernehmen
;   Erweckung.Toggle(delayMs?)     Start / Stopp (optional mit Startverzögerung)
;   Erweckung.BindHotkeys()        Tasten aus [Tasten] der .ini registrieren
;   Erweckung.Stop()               Notaus (stoppt auch Kalibrierung)
;   Erweckung.Test()               Stats einmal lesen, Ergebnis anzeigen
;   Erweckung.OpenSettings()       .ini im Editor öffnen
;
; Zustand abfragen:  Erweckung.Running, Erweckung.CalActive
;
; Rückmeldungen umleiten (optional, z.B. in eine Vendetta-Statuszeile):
;   Erweckung.OnStatus := (msg) => MeineStatusAnzeige(msg)       ; "" = leeren
;   Erweckung.OnDone   := (found, msg) => MeineFertigMeldung(found, msg)
;   Erweckung.OnTest   := (text, detail, ok) => ...
; Ohne diese Callbacks werden ToolTip/MsgBox benutzt.
;
; Voraussetzung im Hauptskript: CoordMode "Mouse", "Screen" (setzt Init()
; nicht selbst, um das Hauptskript nicht zu verändern – die Bibliothek nutzt
; intern aber immer Bildschirm-Koordinaten).
; ============================================================================

class Erweckung {
    static IniPath   := ""
    static LogDir    := ""
    static Running   := false
    static StopReq   := false
    static CalActive := false
    static CalList   := []
    static CalIdx    := 0
    static CalCorner := ""
    static OnStatus  := ""
    static OnDone    := ""
    static OnTest    := ""
    static OnBefore  := ""      ; vor Start/Test per Taste; false = abbrechen (z.B. Eingaben erst speichern)
    static OnStart   := ""      ; übernimmt den Start (Hintergrund-Modus), wenn es true zurückgibt
    static Dev       := ""      ; Ersatz für Maus und Bildschirm während eines Hintergrund-Laufs ("" = echte Maus)
    static StartDelay := 0
    static CalNote   := ""
    static HoverAt   := ""       ; Punkt, über dem der Tooltip erscheint (während eines Laufs)
    static GameHwnd  := 0        ; Spielfenster des laufenden Durchgangs
    static ClickOff  := 0        ; zuletzt erfolgreicher Versatz beim Klicken
    static HoverOff  := 0        ; zuletzt erfolgreiche Anfahrt aufs Item
    static LastRect  := ""
    static LastAnchor := ""
    static AreaBox   := false    ; Vendetta: der Lesebereich (Kasten) legt den Stat-Bereich fest -> beim Kalibrieren keine Ecken

    ; ------------------------------------------------------------------ Setup
    static OnLog := ""                  ; Zeile fürs Log-Feld
    static OnThrow := ""                ; jeder gewertete Wurf (Nummer, Ergebnis, Lesungen), nur zur Anzeige
    static OnFail := ""                 ; Fehler, die hier abgefangen werden (Fehler, Wo), z. B. für ein Fehlerprotokoll
    static HoverCnt := 0, TipMs := 0    ; Anfahrten und Zeit bis zum Tooltip beim laufenden Wurf
    static ClickT := 0, HoverTs := []   ; Ende des letzten Klicks und Beginn jeder Anfahrt danach (ms seit dem Klick)
    static Tempo := Map()               ; gelernte Wartezeit bis zur Anfahrt, je Art (siehe LeadPlan)

    static Init(iniPath, logDir := "") {
        this.IniPath := iniPath
        SplitPath(iniPath, , &dir)
        this.LogDir := logDir != "" ? logDir : dir "\logs"
        if !FileExist(this.IniPath)
            this.CreateDefaultIni()
        this.Migrate()
    }

    ; ältere .ini anpassen: 3 Anläufe waren zu wenig, das Skill-Log gibt es nicht mehr
    static Migrate() {
        try {
            if (this.Ini("Allgemein", "Stand", "1") != "1")
                return
            for k in ["MaxUnveraendert", "MaxUnlesbar"]
                if (this.Ini("Allgemein", k, "3") = "3")
                    IniWrite(8, this.IniPath, "Allgemein", k)
            if (this.Ini("Allgemein", "SkillLog", "-") != "-")
                IniDelete(this.IniPath, "Allgemein", "SkillLog")
            IniWrite(2, this.IniPath, "Allgemein", "Stand")
        }
    }

    static OpenSettings() {
        Run('notepad.exe "' this.IniPath '"')
    }

    static OpenLogs() {
        DirCreate(this.LogDir)
        Run(this.LogDir)
    }

    ; ------------------------------------------------------------------ Anzeige
    static Status(msg) {
        if this.OnStatus
            this.OnStatus.Call(msg)
        else
            this.ShowTip(msg)
    }

    ; kleiner Hinweis oben links auf dem Bildschirm (auch im Spiel sichtbar)
    static ShowTip(msg) {
        CoordMode("ToolTip", "Screen")
        if (msg = "")
            ToolTip(, , , 19)
        else
            ToolTip(msg, 10, 10, 19)
    }

    ; OCR-Klasse aus OCR.ahk holen (dynamisch, damit das Skript auch ohne startet)
    static OcrLib() {
        try return %"OCR"%
        throw Error("OCR.ahk fehlt.`nBitte von github.com/Descolada/OCR (Ordner Lib) herunterladen,`n"
            . "neben " A_ScriptName " legen und neu starten.")
    }

    ; Tasten aus [Tasten] registrieren (Punkt-Taste nur während der Kalibrierung aktiv)
    static BindHotkeys() {
        keys := Map("Kalibrieren", "F8", "StartStopp", "F10", "Test", "F11", "Punkt", "F9")
        for name, def in keys
            keys[name] := Trim(this.Ini("Tasten", name, def))
        try Hotkey(keys["Kalibrieren"], (*) => this.StartCalibration())
        try Hotkey(keys["StartStopp"], (*) => (this.Running || this.Before()) ? this.Toggle() : 0)
        try Hotkey(keys["Test"], (*) => (this.Running || this.Before()) ? this.Test() : 0)
        HotIf((*) => this.CalActive)
        try Hotkey(keys["Punkt"], (*) => this.CalTake())
        HotIf()
        return keys
    }

    static Unlimited() {
        return this.Ini("Allgemein", "Unbegrenzt", "0") = "1"
    }

    static Before() {
        return this.OnBefore ? this.OnBefore.Call() : true
    }

    static ClearStatusLater(ms) {
        SetTimer(() => this.Status(""), -ms)
    }

    ; ------------------------------------------------------------------ Standard-INI
    static CreateDefaultIni() {
        txt := "
(
[Allgemein]
; Wie oft maximal erweckt wird
MaxVersuche=100
; 1 = ohne Obergrenze rollen (MaxVersuche wird dann ignoriert)
Unbegrenzt=0
; Wartezeit in ms nach dem Ablauf, bevor die Stats das erste Mal gelesen werden
WartenVorLesen=300
; 1 = nach dem Erwecken so lange scannen, bis sich die Werte geändert haben
AufAenderungWarten=1
; so lange (ms) maximal auf neue Werte warten
MaxWartezeit=4000
; 1 = kommt der neue Wurf immer erst nach dem ersten Hinfahren, die passende Wartezeit selbst lernen
TempoLernen=1
; Abbruch, wenn sich die Werte so oft hintereinander NICHT ändern (Steine leer / Fenster zu)
MaxUnveraendert=8
; Abbruch, wenn so oft hintereinander gar keine Stats lesbar sind
MaxUnlesbar=8

[Tasten]
; Hotkeys (AutoHotkey-Schreibweise: F8, ^F8 = Strg+F8, +F8 = Shift+F8)
; Änderungen gelten nach einem Neustart.
Kalibrieren=F8
Punkt=F9
StartStopp=F10
Test=F11

[OCR]
; Sprache der Windows-Texterkennung, z.B. de-DE oder en-US (leer = automatisch)
Sprache=
; Vergrößerung für bessere Erkennung (1 bis 5)
Skalierung=3
; 1 = in Graustufen umwandeln
Graustufen=1
; 1 = Farben umkehren (manchmal besser bei hellem Text auf dunklem Grund)
Invertieren=0

[Ablauf]
; Ein Schritt pro Zeile: Schritt1, Schritt2, ... (ohne Lücke durchnummerieren)
; drag VON NACH   = ziehen (z.B. Stein auf Item)
; click PUNKT     = Linksklick       rclick PUNKT = Rechtsklick
; dclick PUNKT    = Doppelklick      hover PUNKT  = Maus nur hinbewegen
; key TASTE       = Taste drücken (z.B. key Enter)
; wait MS         = warten in Millisekunden
; Punktnamen sind frei wählbar und werden beim Kalibrieren eingemessen.
; Vorlage Enhance-Fenster: Fenster offen, Item im Target-Feld, Steine in Materials.
; Nach dem Klick auf Enhance fährt die Maus aufs Target-Item, damit der Tooltip
; mit den Stats erscheint – der wird dann ausgelesen.
Schritt1=click enhance_button
Schritt2=wait 1200
Schritt3=hover target_item
Schritt4=wait 400

[Ziele]
; Modus: alle = jedes Ziel muss passen / mindestens = mindestens MindestTreffer Ziele
Modus=alle
MindestTreffer=2
; Format:  Name|Alias|Alias >= Wert     (auch <= oder =)
; optional mit Abschnitt davor:  Awakened: Strength >= 30
; Name deutsch oder englisch (Krit. Kraft, Critical Power, ...). "!" davor = Pflichtziel.
; Slots >= 4 = mindestens 4 leere Slots
Ziel1=Critical Power|Kritische Kraft >= 15
; Art: Awakened = Erweckung (Krit. Kraft 15+, keine Slots)
;      Identification = Identifikation (Krit. Kraft höchstens 11, bis 4 Slots)
Abschnitt=Awakened
; Ziel nur in einem Abschnitt prüfen:  Identification: P. Def >= 120

[Punkte]

[Bereich]
; auto    = großen Bereich rund um die Maus lesen (Tooltip wird selbst gefunden)
; manuell = nur den beim Kalibrieren eingemessenen Bereich "Stats" lesen
Modus=auto
; Größe des Suchbereichs um die Maus (Pixel)
AutoBreite=1000
AutoHoehe=800
)"
        SplitPath(this.IniPath, , &dir)
        if (dir != "")
            DirCreate(dir)
        FileAppend(StrReplace(txt, "`n", "`r`n"), this.IniPath, "UTF-16")
    }

    ; ------------------------------------------------------------------ Einstellungen lesen
    static Ini(section, key, def := "") {
        return IniRead(this.IniPath, section, key, def)
    }

    ; durchnummerierte Einträge lesen (Schritt1, Schritt2, ...)
    static GetList(section, prefix) {
        arr := []
        i := 1
        loop {
            v := Trim(this.Ini(section, prefix i))
            if (v = "")
                break
            arr.Push(v)
            i++
        }
        return arr
    }

    ; durchnummerierte Einträge ersetzen
    static SetList(section, prefix, arr) {
        for i, v in this.GetList(section, prefix)
            IniDelete(this.IniPath, section, prefix i)
        for i, v in arr
            IniWrite(v, this.IniPath, section, prefix i)
    }

    static ReadSteps() {
        steps := []
        i := 1
        loop {
            v := Trim(this.Ini("Ablauf", "Schritt" i))
            if (v = "")
                break
            steps.Push(StrSplit(RegExReplace(v, "\s+", " "), " "))
            i++
        }
        if !steps.Length
            throw Error("Kein Ablauf in [Ablauf] eingetragen.")
        return steps
    }

    static ReadTargets() {
        targets := []
        i := 1
        loop {
            v := Trim(this.Ini("Ziele", "Ziel" i))
            if (v = "")
                break
            p := this.SplitLine(v)
            if !IsObject(p)
                throw Error("Ziel" i " ist ungültig: " v)
            namePart := p.name, sect := ""
            ; "!" davor = Pflichtziel (muss auch bei "mindestens" immer passen)
            must := SubStr(LTrim(namePart), 1, 1) = "!"
            if must
                namePart := LTrim(namePart, " !")
            if (!RegExMatch(namePart, "i)^\s*skill\s") && RegExMatch(namePart, "^\s*([^:|]+?)\s*:\s*(.+)$", &ms))
                sect := ms[1], namePart := ms[2]
            names := []
            for n in StrSplit(namePart, "|")
                if (Trim(n) != "")
                    names.Push(Trim(n))
            ; bekannter Stat -> alle deutschen und englischen Schreibweisen mitsuchen
            stat := ""
            for n in names
                if IsObject(stat := this.StatOf(n))
                    break
            if IsObject(stat)
                names.Push(stat.names*)
            skills := this.SkillNames(namePart)
            if IsObject(skills)
                names := ["Skill " skills[1]], stat := ""
            tg := {names: names, op: p.op, val: p.val, max: p.max, sect: sect, must: must, stat: stat, skills: skills, grp: p.grp, part: p.part}
            if (!IsObject(skills) && IsObject(this.Weapon) && this.Art() = "Waffe")
                this.WpnTarget(tg, namePart)
            targets.Push(tg)
            i++
        }
        if !targets.Length
            throw Error("Keine Ziele in [Ziele] eingetragen.")
        this.WpnTwins(targets)
        return targets
    }

    static StepPoints(st) {
        a := st[1]
        if (a = "drag" && st.Length >= 3)
            return [st[2], st[3]]
        if ((a = "click" || a = "rclick" || a = "dclick" || a = "hover") && st.Length >= 2)
            return [st[2]]
        return []
    }

    static GetPoint(name) {
        p := StrSplit(this.Ini("Punkte", name), ",")
        if (p.Length < 2)
            throw Error("Punkt '" name "' fehlt – bitte kalibrieren.")
        p := [Integer(p[1]), Integer(p[2])]
        return IsObject(this.Dev) ? this.Dev.Point(p) : p
    }

    ; ------------------------------------------------------------------ Kalibrierung
    ; Liste der Punkte/Bereiche, die noch nicht eingemessen sind
    static Missing() {
        miss := []
        try steps := this.ReadSteps()
        catch
            return miss
        for st in steps
            for n in this.StepPoints(st) {
                if (StrSplit(this.Ini("Punkte", n), ",").Length < 2) {
                    dup := false
                    for x in miss
                        if (x = n)
                            dup := true
                    if !dup
                        miss.Push(n)
                }
            }
        if (!this.AutoArea() && StrSplit(this.Ini("Bereich", "Stats"), ",").Length < 4)
            miss.Push("Stat-Bereich")
        return miss
    }

    ; true = Tooltip-Bereich automatisch um die Maus suchen
    static AutoArea() {
        return this.Ini("Bereich", "Modus", "auto") != "manuell"
    }

    ; Punkt, über dem der Tooltip erscheint (letzter hover-Schritt)
    static HoverPoint() {
        name := ""
        try {
            for st in this.ReadSteps()
                if (st[1] = "hover" && st.Length >= 2)
                    name := st[2]
        }
        return name
    }

    ; wenn etwas fehlt: Kalibrierung starten und true zurückgeben
    static NeedCalibration() {
        miss := this.Missing()
        if !miss.Length
            return false
        list := ""
        for n in miss
            list .= (list = "" ? "" : ", ") n
        this.StartCalibration("NOCH NICHT KALIBRIERT (" list ") – Kalibrierung gestartet:`n")
        return true
    }

    static StartCalibration(note := "") {
        if this.Running {
            this.Status("Erst die Erweckung stoppen.")
            return
        }
        try steps := this.ReadSteps()
        catch as err {
            MsgBox(err.Message, "Rappelz Erweckung")
            return
        }
        list := []
        for st in steps
            for n in this.StepPoints(st) {
                dup := false
                for x in list
                    if (x = n)
                        dup := true
                if !dup
                    list.Push(n)
            }
        if (!this.AutoArea() && !this.AreaBox)
            list.Push("__oben_links", "__unten_rechts")
        this.CalList := list
        this.CalNote := note
        this.CalIdx := 1
        this.CalActive := true
        this.CalShow()
    }

    static CalShow() {
        n := this.CalList[this.CalIdx]
        pos := "  (" this.CalIdx "/" this.CalList.Length ")"
        if (n = "__oben_links")
            msg := "STAT-BEREICH: Tooltip sichtbar machen,`nMaus auf die OBERE LINKE Ecke der Stat-Zeilen"
        else if (n = "__unten_rechts")
            msg := "STAT-BEREICH: Maus auf die UNTERE RECHTE Ecke der Stat-Zeilen"
        else
            msg := "Maus auf '" n "' legen"
        this.Status(this.CalNote msg pos "`nÜbernehmen = " this.Ini("Tasten", "Punkt", "F9") "  ·  Abbrechen = Not-Aus")
    }

    ; merkt sich zum Punkt, wo das Spielfenster gerade liegt (der Hintergrund-Modus rechnet im Fenster)
    static SaveCalWindow(p) {
        try {
            h := this.RootAt(p)
            if (!h || this.IsOwnWindow(h))
                return
            WinGetClientPos(&x, &y, &w, &ht, "ahk_id " h)
            IniWrite(x "," y "," w "," ht "," WinGetClass("ahk_id " h), this.IniPath, "Punkte", "Fenster")
        }
    }

    static CalTake() {
        if !this.CalActive
            return
        CoordMode("Mouse", "Screen")
        MouseGetPos(&x, &y)
        n := this.CalList[this.CalIdx]
        if (n = "__oben_links") {
            this.CalCorner := [x, y]
        } else if (n = "__unten_rechts") {
            c := this.CalCorner
            IniWrite(Min(c[1], x) "," Min(c[2], y) "," Abs(x - c[1]) "," Abs(y - c[2]),
                this.IniPath, "Bereich", "Stats")
        } else {
            IniWrite(x "," y, this.IniPath, "Punkte", n)
            this.SaveCalWindow([x, y])
        }
        SoundBeep(1500, 60)
        this.CalIdx++
        this.CalNote := ""
        if (this.CalIdx > this.CalList.Length) {
            this.CalActive := false
            this.Status("Kalibrierung gespeichert – teste jetzt das Auslesen ...")
            SetTimer(() => this.TestAfterCalibration(), -300)
        } else {
            this.CalShow()
        }
    }

    ; fährt selbst aufs Item (Tooltip erscheint) und testet das Auslesen
    static TestAfterCalibration() {
        hp := this.HoverPoint()
        if (hp != "") {
            try {
                this.Hover(this.GetPoint(hp))
                Sleep(700)
            }
        }
        this.Status("")
        this.Test()
    }

    ; ------------------------------------------------------------------ Stats (DE/EN)
    ; Alle bekannten Rappelz-Stats. en = Name im englischen Tooltip, de = deutscher Name,
    ; more = weitere Schreibweisen, val = Richtwert bzw. [Identifikation, Erweckung] ("" = unbekannt).
    ; Ein Ziel darf jede dieser Schreibweisen benutzen, gesucht wird immer nach allen.
    static Stats() {
        static list := ""
        if IsObject(list)
            return list
        list := []
        add(cat, en, de, val, more*) {
            names := [en, de]
            names.Push(more*)
            folded := []
            for n in names
                folded.Push(this.Fold(n))
            list.Push({cat: cat, en: en, de: de, val: IsObject(val) ? val[1] : val, aval: IsObject(val) ? val[2] : "", names: names, folded: folded})
        }
        c := "Slots"
        add(c, "Slots", "Leere Slots", [4, ""], "Slot", "Empty Slots", "Freie Slots", "Empty")
        c := "Kritisch / Critical"
        add(c, "Critical Power", "Krit. Trefferstärke", [8, 15], "Crit Power", "Crit. Power", "Krit. Kraft", "Kritische Stärke", "Krit. Stärke", "Kritische Kraft")
        add(c, "Critical Rate", "Krit. Trefferrate", [5, 4], "Crit Rate", "Crit. Rate", "Krit. Rate", "Kritische Trefferrate", "Kritische Rate", "Krit. Chance")
        c := "Attribute / Attributes"
        add(c, "Strength", "Stärke", [28, 30], "STR")
        add(c, "Vitality", "Vitalität", [28, 30], "VIT")
        add(c, "Dexterity", "Geschicklichkeit", [28, 30], "DEX")
        add(c, "Agility", "Gewandtheit", [28, 30], "AGI", "Beweglichkeit")
        add(c, "Int.", "Intelligenz", [28, 30], "Intelligence", "INT")
        add(c, "Wisdom", "Willenskraft", [28, 30], "WIS", "Weisheit")
        add(c, "Luck", "Glück", "", "LUK")
        c := "Angriff / Attack"
        add(c, "P. Atk", "P. Ang.", [250, ""], "Physical Attack", "Phys. Atk", "Phys. Angriff", "Physischer Angriff", "P. Angriff")
        add(c, "M. Atk", "M. Ang.", [160, ""], "Magic Attack", "Mag. Atk", "Mag. Angriff", "Magischer Angriff", "M. Angriff")
        add(c, "P. Ignore", "P. Abw. ign.", [480, ""], "Physical Ignore", "Phys. Ignorieren", "P. Ignorieren", "P. Abw ignorieren")
        add(c, "M. Ignore", "M. Abw. ign.", "", "Magic Ignore", "Mag. Ignorieren", "M. Ignorieren", "M. Abw ignorieren")
        c := "Genauigkeit / Accuracy"
        add(c, "Accuracy", "Genauigkeit", [200, 40], "Acc")
        add(c, "M. Acc", "M. Genauigkeit", [190, 40], "M. Accuracy", "Magic Accuracy", "Mag. Genauigkeit", "M. Gen.")
        c := "Verteidigung / Defense"
        add(c, "P. Def", "P. Abwehr", [130, ""], "Physical Defense", "Phys. Def", "P. Vert", "Phys. Verteidigung", "P. Verteidigung", "P. Abw.")
        add(c, "M. Def", "M. Abwehr", [95, ""], "Magic Defense", "Mag. Def", "M. Vert", "Mag. Verteidigung", "M. Verteidigung", "M. Abw.")
        add(c, "Evasion", "Reflex", "", "Eva", "Ausweichrate", "Ausweichen")
        add(c, "Magic Resist", "M. Resistenz", ["", 12], "M. Res", "M. Resist", "Magic Resistance", "M. Resistenz", "Magieresistenz")
        add(c, "Block Rate", "Block Chance", "", "Block Chance", "Blockchance", "Blockrate", "Block Per", "Bbck Per")
        add(c, "Block Def", "Block P. Abwehr", "", "Block Defense", "Block Power", "Blockverteidigung", "Bbck Def")
        c := "Tempo / Speed"
        add(c, "Atk Spd", "Ang. Geschw.", [8, 12], "Attack Speed", "Atk Speed", "Angriffsgeschwindigkeit", "ASPD", "Angriffstempo", "Ang. Ges.")
        add(c, "Cast Spd", "Zaubergeschw.", [8, ""], "Casting Speed", "Cast Speed", "Zaubergeschwindigkeit", "CSPD", "Zaubertempo", "Zauber Ges")
        add(c, "Mov Spd", "Geschwindigkeit", ["", 10], "Move Speed", "Movement Speed", "Mov Speed", "Bewegungstempo", "Laufgeschwindigkeit", "Bewegungsgeschwindigkeit", "Lauftempo", "Bewegungs Ges")
        add(c, "Cooldown", "Abklingzeit", "", "Cooldown Reduction", "Cool Down", "Abklingzeitverkürzung")
        c := "Leben & Mana / HP & MP"
        add(c, "MAX HP", "Max. LP", "", "HP Max", "Maximale LP", "Leben", "HP")
        add(c, "MAX MP", "Max. Mana", "", "MP Max", "Maximale MP", "Mana", "MP")
        add(c, "HP Regen", "LP-Regeneration", "", "HP Recovery", "HP Regeneration", "HP Recov", "HP Recw")
        add(c, "MP Regen", "MP-Regeneration", "", "MP Recovery", "MP Recov", "MP Recw")
        c := "Sonstiges / Other"
        add(c, "Max Weight", "Traglast", "", "Weight Limit", "Carry Weight")
        return list
    }

    ; Zeile für den Zielwerte-Editor, immer in beiden Sprachen
    static StatTarget(s, op, val) {
        return (s.en = "Slots" ? "Slots" : s.en "|" s.de) " " op " " val
    }

    ; Stat zu einer beliebigen deutschen/englischen Schreibweise ("" = unbekannt)
    static StatOf(name) {
        static idx := ""
        if !IsObject(idx) {
            idx := Map()
            for s in this.Stats()
                for n in s.names
                    idx[this.Key(n)] := s
        }
        k := this.Key(name)
        return idx.Has(k) ? idx[k] : ""
    }

    static Key(n) {
        return RegExReplace(StrLower(n), "[^\p{L}\p{N}]")
    }

    ; ---- zwei Arten: "Awakened" (Erweckung) und "Identification" (Identifikation, mit Slots)
    static Sects() {
        out := []
        for n in StrSplit(this.Ini("Ziele", "Abschnitt", "Awakened|Identification"), "|")
            if (Trim(n) != "")
                out.Push(Trim(n))
        return out
    }

    static Art() {
        s := this.Sects()
        return (s.Length = 1 && InStr(s[1], "Awak")) ? "Awakened" : IsObject(this.Weapon) ? "Waffe" : "Identification"
    }

    ; "Waffe" liest denselben Abschnitt wie die Identifikation, wertet aber mit den Bereichen der Waffe
    static SetArt(art) {
        IniWrite(art = "Waffe" ? "Identification" : art, this.IniPath, "Ziele", "Abschnitt")
        name := art = "Waffe" && IsObject(this.Weapon) ? this.Weapon.name : ""
        if (this.Ini("Ziele", "Waffe") != name)
            IniWrite(name, this.IniPath, "Ziele", "Waffe")
    }

    static ArtName(art) {
        return art = "Awakened" ? "Erweckung / Awakened"
            : art = "Waffe" ? "Waffe / Weapon (" (IsObject(this.Weapon) ? this.Weapon.name : "?") ")" : "Identifikation / Identification"
    }

    ; ------------------------------------------------------------------ Waffen-Modus (Höllen-Waffen Lv 195)
    ; Die Bereiche kommen aus Vendetta (SetWeapon), der Einzel-Bot kennt sie nicht und arbeitet wie bisher.
    ; {name, slots, rows: [{grp, part, en, de, min, max, info}]}, "" = kein Waffen-Modus
    static Weapon := ""

    ; ids = Map(Effekt-Nummer -> [[Schlüssel, Wert], …]): manche Clients zeigen hinter dem Effekt "[ID:700132]"
    static SetWeapon(name, slots := 4, rows := "", ids := "") {
        this.Weapon := ""
        if (name = "")
            return
        sets := Map()
        for r in rows {
            r.info := this.WpnName(r.en)
            if (r.grp = "Effekt")
                sets[r.part] := (sets.Has(r.part) ? sets[r.part] "|" : "") r.info.key
        }
        this.Weapon := {name: name, slots: slots, rows: rows, ids: IsObject(ids) ? ids : Map(), sets: sets}
        for r in rows {
            r.goal := {names: [], stat: "", grp: r.grp, part: r.part, op: ">=", val: r.min, max: ""}
            this.WpnTarget(r.goal, r.en)
        }
    }

    ; Name einer Tabellenzeile zerlegen: "M. Atk (2. Zeile)", "Int. %", "Strength, Int.", "All Stats"
    static WpnName(name) {
        second := InStr(name, "(2.") > 0, pct := InStr(name, "%") > 0
        core := Trim(RegExReplace(name, "\(2\.[^)]*\)|%")), stats := [], key := ""
        for p in StrSplit(core, ",", " ") {
            s := this.StatOf(p)
            stats.Push(s)
            key .= (key = "" ? "" : "+") (IsObject(s) ? s.en : p)
        }
        return {key: key (pct ? " %" : ""), stats: stats, pct: pct, second: second, all: RegExMatch(core, "i)^al+e?\s") > 0, core: core}
    }

    ; Ziel um das ergänzen, was für die Waffe gilt (t.wpn): eigener Bereich, Bereiche der Geschwister (gleicher Stat, andere Zeile)
    static WpnTarget(t, namePart) {
        if (IsObject(t.stat) && t.stat.en = "Slots")
            return
        en := Trim(StrSplit(namePart, "|")[1]), w := this.WpnName(en)
        own := "", sibs := [], spans := [], main := "", eff := false, rest := false
        for r in this.Weapon.rows {
            if (r.info.key != w.key)
                continue
            spans.Push([r.min, r.max])
            eff := eff || r.grp = "Effekt", rest := rest || r.grp != "Effekt"
            if (r.info.second = w.second && r.grp = t.grp && (t.part = "" || r.part = t.part) && !IsObject(own))
                own := [r.min, r.max]
            else
                sibs.Push([r.min, r.max])
            if (!r.info.second && r.grp = "")
                main := [r.min, r.max]
        }
        has2 := false
        for r in this.Weapon.rows
            has2 := has2 || (r.info.key = w.key && r.info.second)
        if !IsObject(own) && spans.Length
            own := spans[1].Clone()
        t.wpn := {key: w.key, stats: w.stats, pct: w.pct, second: w.second, all: w.all, own: own, sibs: sibs, spans: spans,
            main: has2 ? main : "", nth: 0, mixed: eff && rest}
        twin := (pc) => this.HasRow("Effekt", w.key, pc)
        t.wpn.pair := t.grp = "Effekt" && twin(!w.pct)          ; "Int. +48" und "Int. +8%" im selben Effekt
        t.label := en
        if (w.stats.Length = 1 && IsObject(w.stats[1]))
            t.stat := w.stats[1], t.names := w.stats[1].names
        else
            t.stat := "", t.names := w.all ? [en, "All Stats", "Alle Attribute"]
                : InStr(w.core, "Perf") ? ["Perf. Block", "Perfect Block", "Perf. Blockrate", "Perfekter Block"] : [en]
    }

    ; steht derselbe Stat im Effekt auch mit bzw. ohne Prozent?
    static HasRow(grp, key, pct) {
        want := RegExReplace(key, " %$") (pct ? " %" : "")
        for r in this.Weapon.rows
            if (r.grp = grp && r.info.key = want)
                return true
        return false
    }

    ; derselbe Stat in zwei Gruppen verlangt (Krit. Trefferrate im Effekt und bei LP/MP/Krit.): dann müssen es zwei Zeilen
    ; sein. Der Effekt steht im Tooltip immer zuerst.
    static WpnTwins(targets) {
        for a in targets
            for b in targets
                if (a.HasOwnProp("wpn") && b.HasOwnProp("wpn") && a.grp = "Effekt" && b.grp != "Effekt" && a.wpn.key = b.wpn.key)
                    a.wpn.nth := 1, b.wpn.nth := 2
    }

    ; Attribute, die vor der Zahl stehen ("Strength, Int. +18" nennt zwei) -> Map(en -> 1)
    static Attrs(prefix) {
        static words := "", memo := Map()
        if memo.Has(prefix)
            return memo[prefix]
        if !IsObject(words) {
            words := []
            for s in this.Stats()
                if InStr(s.cat, "Attribut")
                    for n in s.names
                        words.Push({en: s.en, w: this.Fold(n)})
            words.Push({en: "Int.", w: "lnt"})
        }
        out := Map(), pos := 1
        while RegExMatch(prefix, "\p{L}{3,}", &m, pos) {
            pos := m.Pos + m.Len, f := this.Fold(m[0])
            for x in words
                if (f = x.w || (StrLen(x.w) >= 5 && Abs(StrLen(f) - StrLen(x.w)) <= 1 && this.Dist(f, x.w) <= 1)) {
                    out[x.en] := 1
                    break
                }
        }
        if (memo.Count > 3000)
            memo.Clear()
        return memo[prefix] := out
    }

    ; Position hinter dem Namen, 0 = andere Zeile. Wie StatPos, kennt aber auch Zeilen mit mehreren Stats.
    static WpnPos(line, t) {
        pre := this.LinePrefix(line), at := this.Attrs(pre), w := t.wpn
        if w.all
            return (at.Count >= 3 || at.Has("Wisdom") || RegExMatch(pre, "i)^\W*al+e?\s+(stat|att?r)")) ? StrLen(pre) + 1 : 0
        if (w.stats.Length > 1) {
            for s in w.stats
                if !(IsObject(s) && at.Has(s.en))
                    return 0
            return at.Count = w.stats.Length ? StrLen(pre) + 1 : 0
        }
        return at.Count > 1 ? 0 : this.StatPos(line, t)
    }

    static InSpan(v, r) => v >= r[1] - 0.05 && v <= r[2] + 0.05

    static InSpans(v, list) {
        for r in list
            if this.InSpan(v, r)
                return true
        return false
    }

    ; Deutungen einer Zahl auf die behalten, die in einen dieser Bereiche passen (passt keine, bleibt alles)
    static Narrow(num, list) {
        ok := []
        for v in num.vals
            if this.InSpans(v, list)
                ok.Push(v)
        if (!ok.Length || ok.Length = num.vals.Length)
            return num
        show := ""
        for v in ok
            show .= (show = "" ? "" : " oder ") "+" Format("{:g}", v)
        return {vals: ok, clean: false, show: show (ok.Length > 1 ? "?" : "")}
    }

    ; erfüllt der Wert das Ziel? Werte, die klar zu einer anderen Zeile desselben Stats gehören, zählen nicht
    ; (Stärke 100-120 aus dem einen Effekt ist nicht die Stärke 40-48 aus dem anderen).
    static WpnFits(v, t) {
        w := t.wpn
        return this.Fits(v, t) && (!IsObject(w.own) || this.InSpan(v, w.own) || !this.InSpans(v, w.sibs))
    }

    ; Ein Waffen-Ziel in einer Lesung, Rückgabe wie Judge.
    ; Reihenfolge im Tooltip (an allen Bildern gleich): Effekt, Angriff, Zusatz, Abwehr …, Krit. Trefferstärke
    static JudgeWpn(text, t, all := "") {
        static rank := Map("none", 0, "miss", 1, "unsure", 2, "hit", 3)
        w := t.wpn, cur := "", list := [], best := {state: "none", clean: false, show: "?"}
        if (t.grp = "Effekt" && IsObject(ef := this.EffAt(text, all))) {
            ; Nummer gelesen: der Effekt steht damit samt allen Werten fest
            if (!ef.vals.Has(w.key) || (t.part != "" && this.Weapon.sets.Has(t.part) && this.Weapon.sets[t.part] != ef.sig))
                return {state: "miss", clean: true, show: "anderer Effekt"}
            v := ef.vals[w.key]
            return {state: this.Fits(v, t) ? "hit" : "miss", clean: true, show: "+" Format("{:g}", v) (w.pct ? "%" : "")}
        }
        atk := this.AtkAt(text), plain := 0
        for i, line in StrSplit(text, "`n", "`r") {
            if (SubStr(line, 1, 1) = "§") {
                cur := SubStr(line, 2)
                continue
            }
            if (InStr(cur, "Awak") || this.IsEmptySlot(line))
                continue
            if !(p := this.WpnPos(line, t)) {
                if IsObject(n := this.WpnPart(line, t))
                    list.Push({at: i, num: n})
                continue
            }
            rest := this.NumFix(SubStr(line, p)), pct := InStr(rest, "%") > 0
            if !pct
                plain++
            if (pct != w.pct) {
                ; "Int. +8%" liest die Texterkennung oft nur als "Int." oder "Int. +06": im Effekt (über dem Angriff) ist das
                ; die Prozentzeile -> unlesbar statt „nicht da“
                if (w.pct && t.grp = "Effekt" && atk && i < atk && (!w.pair || plain > 1)) {
                    n := this.ParseNumber(rest, true)                          ; "+06" gibt es nicht
                    list.Push({at: i, num: !RegExMatch(rest, "^\W*0\d") && this.InSpans(n.vals.Length ? n.vals[1] : -1, [w.own]) ? {vals: [n.vals[1]], clean: false, show: n.show}
                        : {vals: [], clean: false, show: "unlesbar"}})
                }
                continue
            }
            if (!w.pct && w.pair && plain > 1)          ; die zweite Zeile ist die mit Prozent
                continue
            num := this.Narrow(this.ParseNumber(rest, w.pct), w.spans)
            ; "+11" = 11 aus dem Effekt oder 1.1 (Punkt nicht gelesen) aus LP/MP/Krit.? Der Effekt steht immer über dem Angriff.
            if (num.vals.Length > 1 && w.mixed && atk)
                num := this.Narrow(num, (i < atk) = (t.grp = "Effekt") ? [w.own] : w.sibs)
            list.Push({at: i, num: num})
        }
        if IsObject(w.main) {
            ; Angriff steht bis zu zweimal da: die Grundzeile zuerst, die Zusatzzeile mit viel kleinerem Wert danach.
            ; "+1165" ohne gelesenen Punkt könnte auch 116,5 sein -> die Reihenfolge entscheidet.
            mi := 0
            for k, x in list
                for v in x.num.vals
                    if (!mi && this.InSpan(v, w.main))
                        mi := k
            if !mi                                      ; Grundzeile ohne lesbare Zahl?
                for k, x in list
                    if (!mi && !x.num.vals.Length)
                        mi := k
            rows := []
            for k, x in list
                if (w.second ? k > mi : k = mi || !mi)
                    rows.Push({at: x.at, num: this.Narrow(x.num, [w.own])})
            list := rows
        } else if (w.nth = 1 && list.Length > 1)
            list := [list[1]]
        else if (w.nth = 2 && list.Length)
            list.RemoveAt(1)
        for x in list {
            n := x.num, yes := 0, alien := n.vals.Length > 0
            for v in n.vals
                yes += this.WpnFits(v, t), alien := alien && IsObject(w.own) && !this.InSpan(v, w.own) && this.InSpans(v, w.sibs)
            st := alien ? "miss" : !n.vals.Length ? "unsure" : yes = n.vals.Length ? "hit" : yes ? "unsure" : "miss"
            if (rank[st] > rank[best.state])
                best := {state: st, clean: n.clean, show: n.show (w.pct && n.vals.Length && !InStr(n.show, "%") ? "%" : "")}
        }
        return best
    }

    ; Effekt dieser Lesung: {id, vals: Map(Schlüssel -> Wert), sig}, sonst "". Der Reihe nach: Nummer dahinter ("[ID:700132]"),
    ; Nummer aus den anderen Lesungen (all) desselben Tooltips, wenn sie sich einig sind, und zuletzt die gelesenen Werte,
    ; wenn sie nur zu einem Effekt passen (jeder Effekt hat feste Werte: "Int. +48" gibt es beim 1H Stab nur mit 8 %).
    static EffAt(text, all := "") {
        static last := "", res := ""
        key := this.Weapon.name "|" text
        if (all is Array)
            for x in all
                key .= "|" x
        if (key == last)
            return res
        last := key, got := this.EffRead(text), res := this.EffIn(text, got)
        if (!IsObject(res) && all is Array) {
            one := "", more := false
            for x in all
                if IsObject(e := this.EffIn(x, this.EffRead(x)))
                    more := more || (IsObject(one) && one.id != e.id), one := e
            if more
                return res
            if (IsObject(one) && this.EffFits(got, one.id))
                return res := one
        }
        if !IsObject(res) {
            hit := ""
            for id in this.Weapon.ids
                if this.EffFits(got, id, true) {
                    if (hit != "")
                        return res
                    hit := id
                }
            if (hit != "")
                res := this.EffOf(hit)
        }
        return res
    }

    static EffOf(id) {
        vals := Map(), sig := ""
        for p in this.Weapon.ids[id]
            vals[p[1]] := p[2], sig .= (sig = "" ? "" : "|") p[1]
        return {id: id, vals: vals, sig: sig}
    }

    static EffIn(text, got) {
        pos := 1
        while RegExMatch(text, "(?<!\d)(7\d{5})(?!\d)", &m, pos) {
            pos := m.Pos + m.Len
            if (this.Weapon.ids.Has(m[1]) && this.EffFits(got, m[1]))
                return this.EffOf(m[1])
        }
        return ""
    }

    ; Passt der Effekt zu den gelesenen Werten? Nein, wenn bei einem Stat nur andere Werte dastehen.
    ; sure = mindestens ein Wert muss genau passen und keiner widersprechen; ein Stat, den der Effekt nicht hat, zählt als Widerspruch
    static EffFits(got, id, sure := false) {
        yes := 0, no := 0, has := Map()
        for p in this.Weapon.ids[id] {
            has[p[1]] := 1
            if !got.Has(p[1])
                continue
            same := false
            for v in got[p[1]]
                same := same || Abs(v - p[2]) < 0.11
            yes += same, no += !same
        }
        if sure
            for k in got
                no += !has.Has(k)
        return sure ? yes && !no : yes || !no
    }

    ; gelesene Werte der Effekt-Stats über dem Angriff: Map(Schlüssel -> [Deutungen])
    static EffRead(text) {
        static last := "", got := ""
        if (text == last)
            return got
        last := text, got := Map(), seen := Map(), atk := this.AtkAt(text)
        for r in this.Weapon.rows {
            if (r.grp != "Effekt" || seen.Has(r.info.key))
                continue
            seen[r.info.key] := 1
            for i, line in StrSplit(text, "`n", "`r") {
                if (atk && i >= atk)
                    break
                if (SubStr(line, 1, 1) = "§" || !(q := this.WpnPos(line, r.goal)))
                    continue
                rest := this.NumFix(SubStr(line, q))
                if ((InStr(rest, "%") > 0) != r.info.pct)
                    continue
                for v in this.ParseNumber(rest, r.info.pct).vals
                    got.Has(r.info.key) ? got[r.info.key].Push(v) : got[r.info.key] := [v]
            }
        }
        return got
    }

    ; Nummer der Zeile mit dem Angriff (Grundwert), 0 = nicht gelesen
    static AtkAt(text) {
        static last := "", res := 0, forWpn := ""
        if (text == last && forWpn = this.Weapon.name)
            return res
        last := text, forWpn := this.Weapon.name, res := 0
        for i, line in StrSplit(text, "`n", "`r")
            for r in this.Weapon.rows
                if (!res && r.grp = "" && InStr(r.en, "Atk") && !InStr(line, "%") && (p := this.WpnPos(line, r.goal)))
                    for v in this.ParseNumber(this.NumFix(SubStr(line, p)), false).vals
                        if this.InSpan(v, [r.min, r.max])
                            res := i
        return res
    }

    ; Nur der Anfang des Namens ist lesbar ("Critical +24.3", "P. +748.5"). Passt der Wert bei dieser Waffe zu genau einem
    ; der Stats, die so anfangen, ist es der -> Zahl, sonst "".
    static WpnPart(line, t) {
        w := t.wpn
        if (!IsObject(w.own) || !IsObject(t.stat) || w.second)
            return ""
        if !RegExMatch(line, "^\W*(\p{L}{4,})\b.*?([+-]?\s?\d.*)$", &m)
            if !RegExMatch(line, "^\W*([PMpm])\.\s*([+-]\s?\d.*)$", &m)
                return ""
        if (!this.Starts(m[1], t.names) || this.Attrs(this.LinePrefix(line)).Count)
            return ""
        rest := this.NumFix(m[2])
        if ((InStr(rest, "%") > 0) != w.pct)
            return ""
        num := this.Narrow(this.ParseNumber(rest, w.pct), [w.own])
        if (!num.vals.Length || !this.InSpans(num.vals[1], [w.own]))
            return ""
        raw := this.ParseNumber(rest, w.pct).vals
        for r in this.Weapon.rows {
            if (r.info.key = w.key)
                continue
            if this.WpnPos(line, r.goal)                 ; die Zeile nennt deutlich einen anderen Stat
                return ""
            if (r.info.pct = w.pct && this.Starts(m[1], r.goal.names))
                for v in raw
                    if this.InSpan(v, [r.min, r.max])
                        return ""
        }
        return {vals: num.vals, clean: false, show: RTrim(num.show, "?") "?"}
    }

    ; fängt einer dieser Namen mit dem Wort an? Wie SameStart, bei langen Wörtern mit zwei Lesefehlern ("Crittal")
    static Starts(word, names) {
        for n in names {
            if this.SameStart(word, n)
                return true
            if (StrLen(word) >= 7 && RegExMatch(n, "^\s*(\p{L}{7,})[\s.]+\p{L}{3,}", &x) && this.Dist(this.Fold(word), this.Fold(x[1])) <= 2)
                return true
        }
        return false
    }

    ; häufige Lesefehler in Zahlen: "%" als "0/0", "º/o" oder "'0", "0" als "ü", ".5" am Ende als "s"
    static NumFix(rest) {
        rest := RegExReplace(rest, "(\d)\s?[0oO°º]\/[0oO]", "$1%")
        rest := RegExReplace(rest, "(\d)'[0oO](?=\s|$)", "$1%")
        rest := RegExReplace(rest, "(?<=\d)[oOöÖüÜ](?=[\d.,]|\s|$)", "0")
        return RegExReplace(rest, "(\d)s\s*$", "$1S")
    }

    ; größter Wert, den dieses Ziel bei der Waffe erreichen kann, sonst Meldung ("" = erreichbar)
    static WpnImpossible(t) {
        slot := this.IsSlotTarget(t), r := slot ? [0, this.Weapon.slots] : t.HasOwnProp("wpn") ? t.wpn.own : ""
        if (!IsObject(r) || t.op = "<=")
            return ""
        n := slot ? "Slots" : t.label
        if (t.val > r[2] + 0.0001)
            return n " kann bei " this.Weapon.name " höchstens " Format("{:g}", r[2]) " sein, verlangt ist " Format("{:g}", t.val) "."
        if (t.op = "bis" && t.max < r[1] - 0.0001)
            return n " ist bei " this.Weapon.name " mindestens " Format("{:g}", r[1]) ", verlangt ist höchstens " Format("{:g}", t.max) "."
        return ""
    }

    ; ------------------------------------------------------------------ Gruppen („eine davon“)
    static Grp(t) => t.HasOwnProp("grp") ? t.grp : ""

    ; Ziele zu Einheiten zusammenfassen: [{grp, must, parts: [[Nummern der Ziele]]}]. Ohne Gruppe ist jedes Ziel eine Einheit.
    static Units(targets) {
        out := [], idx := Map()
        for i, t in targets {
            gr := this.Grp(t)
            if (gr = "") {
                out.Push({grp: "", must: t.must, parts: [[i]]})
                continue
            }
            if !idx.Has(gr)
                idx[gr] := {grp: gr, must: false, parts: [], nums: Map()}, out.Push(idx[gr])
            u := idx[gr], u.must := u.must || t.must
            if (t.part != "" && u.nums.Has(t.part))
                u.nums[t.part].Push(i)
            else {
                u.parts.Push([i])
                if (t.part != "")
                    u.nums[t.part] := u.parts[u.parts.Length]
            }
        }
        return out
    }

    ; Zustand einer Einheit aus den Zuständen ihrer Ziele; win = Teil, der es entschieden hat
    static UnitState(u, states, &win := "") {
        best := "miss", win := ""
        for p in u.parts {
            hit := 0, opn := 0
            for i in p
                hit += states[i] = "hit", opn += states[i] = "unsure"
            st := hit = p.Length ? "hit" : hit + opn = p.Length ? "unsure" : "miss"
            if (win = "" || (st = "hit" && best != "hit") || (st = "unsure" && best = "miss"))
                best := st, win := A_Index
        }
        return best
    }

    ; "Critical Power ab 20", "eins von: M. Ignore ab 480, Cast Spd ab 10" – für Startzeile und Übersicht
    static GoalList(targets) {
        out := []
        for u in this.Units(targets) {
            txt := ""
            for p in u.parts {
                one := ""
                for i in p
                    one .= (one = "" ? "" : " + ") this.GoalShort(targets[i])
                txt .= (txt = "" ? "" : " oder ") one
            }
            out.Push(u.parts.Length > 1 ? "(" txt ")" : txt)
        }
        return out
    }

    ; Richtwert des Stats für diese Art
    static StatVal(s, art) {
        return art = "Awakened" ? s.aval : s.val
    }

    ; feste Obergrenze in diesem Abschnitt ("" = keine), gilt immer
    static HardMax(s, sect) {
        if !IsObject(s)
            return ""
        if (s.en = "Slots")
            return InStr(sect, "Awak") ? 0 : 4
        if (s.en = "Critical Power" && InStr(sect, "Ident"))
            return 11
        return ""
    }

    ; [kleinster, größter] Wert bei der Identifikation, aus RandomItemOptionResource (Gruppen 100, 101, 103, 259/260),
    ; an 1143 gelesenen Werten geprüft. "" = unbekannt. Andere Item-Arten können andere Bereiche haben:
    ; dafür lässt sich die Prüfung in der .ini mit [Ziele] Grenzen=0 abschalten.
    static StatRange(s, sect, always := false) {
        static r := Map("Critical Power", [3, 11], "Critical Rate", [3, 9], "P. Atk", [233, 322], "M. Atk", [133, 211],
            "P. Ignore", [470, 510], "M. Ignore", [360, 400], "Accuracy", [110, 300], "M. Acc", [110, 300],
            "Atk Spd", [5, 10], "Cast Spd", [5, 10], "Strength", [23, 32], "Vitality", [23, 32], "Dexterity", [23, 32],
            "Agility", [23, 32], "Int.", [23, 32], "Wisdom", [23, 32], "P. Def", [97.3, 143.5], "M. Def", [69.8, 102.9],
            "MAX HP", [900, 1000], "MAX MP", [500, 600], "HP Regen", [120, 150], "MP Regen", [100, 130], "Magic Resist", [140, 178],
            "Evasion", [140, 178], "Block Rate", [11, 19], "Block Def", [145, 201])
        if (!IsObject(s) || !InStr(sect, "Ident") || !r.Has(s.en) || (!always && this.Ini("Ziele", "Grenzen", "1") = "0"))
            return ""
        return r[s.en]
    }

    ; ------------------------------------------------------------------ Bereiche (Min bis Max)
    ; Zielzeile zerlegen: {name, op, val, max}, "" = ungültig.
    ; Außer >=, <= und = geht auch ein Bereich: "Critical Power = 9-10" (op "bis", val = Min, max = Max)
    ; "[Abwehr] P. Def >= 500": von den Zeilen einer Gruppe reicht eine. "[Effekt:2] …": Zeilen mit derselben Nummer
    ; gehören zusammen (alle nötig), von den Nummern reicht eine. Rückgabe dafür: grp und part ("" = ohne Gruppe).
    static SplitLine(v) {
        grp := "", part := ""
        if RegExMatch(v, "^(\s*!?\s*)\[([^\]:]+)(?::(\d+))?\]\s*(.+)$", &g)
            grp := Trim(g[2]), part := g[3], v := g[1] g[4]
        if RegExMatch(v, "^(.+?)\s*(>=|<=|=)\s*([-+]?\d+(?:[.,]\d+)?)\s*$", &m)
            return {name: m[1], op: m[2], val: Number(StrReplace(m[3], ",", ".")), max: "", grp: grp, part: part}
        if !RegExMatch(v, "^([^<>=]+?)(?:\s*=\s*|\s+)(\d+(?:[.,]\d+)?)\s*(?:-|–|—|bis)\s*(\d+(?:[.,]\d+)?)\s*$", &m)
            return ""
        lo := Number(StrReplace(m[2], ",", ".")), hi := Number(StrReplace(m[3], ",", "."))
        return hi < lo ? "" : {name: m[1], op: "bis", val: lo, max: hi, grp: grp, part: part}
    }

    ; erfüllt der Wert das Ziel?
    static Fits(v, t) {
        return (t.op = ">=") ? (v >= t.val) : (t.op = "<=") ? (v <= t.val)
            : (t.op = "bis") ? (v >= t.val - 0.0001 && v <= t.max + 0.0001) : (Abs(v - t.val) < 0.0001)
    }

    ; "9 bis 10" bzw. ">= 9" für Meldung und Log
    static GoalText(t) {
        return t.op = "bis" ? Format("{:g} bis {:g}", t.val, t.max) : t.op " " t.val
    }

    ; der eine Stat, den diese Namen meinen ("" = keiner oder mehrere zur Auswahl)
    static OneStat(names) {
        one := ""
        for n in names {
            s := this.StatOf(n)
            if !IsObject(s)
                continue
            if (IsObject(one) && one.en != s.en)
                return ""
            one := s
        }
        return one
    }

    ; Min und Max eines Stats laut Spieldateien ("" = unbekannt), nur Identifikation.
    ; Unabhängig von [Ziele] Grenzen: das sind nur Vorschläge und die Anzeige, keine Wertung.
    static Span(s, art) {
        static other := Map("Mov Spd", [10, 20], "Slots", [2, 4])
        ; P. Def und M. Def hängen vom Item ab (97 bis 143 beim einen, 1230 bis 1796 beim anderen)
        if (!IsObject(s) || art = "Awakened" || s.en = "P. Def" || s.en = "M. Def")
            return ""
        r := this.StatRange(s, "Identification", true)
        return IsObject(r) ? r : other.Has(s.en) ? other[s.en] : ""
    }

    ; Vorschlag [Min, Max] beim Auswählen eines Stats ("" = offen)
    static Suggest(s, art) {
        if (s.en = "Slots")
            return [4, 4]
        if (art != "Awakened" && (s.en = "P. Def" || s.en = "M. Def"))
            return ["", ""]
        r := this.Span(s, art)
        return IsObject(r) ? r : [this.StatVal(s, art), ""]
    }

    ; Zielzeile aus Min und Max. Reicht Max bis zum möglichen Höchstwert, genügt "mindestens Min".
    static RangeTarget(s, lo, hi, art) {
        r := this.Span(s, art)
        if (hi = "" || (lo != "" && IsObject(r) && hi >= r[2]))
            return this.StatTarget(s, ">=", Format("{:g}", lo))
        if (lo = "")
            return this.StatTarget(s, "<=", Format("{:g}", hi))
        return this.StatTarget(s, "=", Format("{:g}", lo) (lo = hi ? "" : "-" Format("{:g}", hi)))
    }

    ; [Min, Max] einer zerlegten Zielzeile ("" = offen), Gegenstück zu RangeTarget
    static LineRange(p, s, art) {
        r := this.Span(s, art)
        if (p.op = "bis")
            return [p.val, p.max]
        if (p.op = "=")
            return [p.val, p.val]
        if (p.op = "<=")
            return [IsObject(r) && r[1] <= p.val ? r[1] : "", p.val]
        return [p.val, IsObject(r) && r[2] >= p.val ? r[2] : ""]
    }

    ; Nachschlageliste für das Fenster "Min/Max-Werte": [{title, rows: [{en, de, min, max}]}].
    ; Die Bereiche des zweiten Blocks sind nicht an Logs geprüft
    ; und werden beim Auswerten nicht benutzt.
    static RangeList() {
        own := [], other := []
        for s in this.Stats()
            if IsObject(r := this.StatRange(s, "Identification", true))
                own.Push({en: s.en, de: s.de, min: r[1], max: r[2]})
        own.Push({en: "Slots", de: "Leere Slots", min: 2, max: 4}, {en: "Skill", de: "genau ein Skill", min: 1, max: 1})
        for r in [["P. Def", 470, 510], ["M. Def", 360, 400], ["Mov Spd", 10, 20]]
            other.Push({en: r[1], de: this.StatOf(r[1]).de, min: r[2], max: r[3]})
        return [{title: "Geprüft", rows: own}, {title: "Andere Items (nicht geprüft)", rows: other}]
    }

    ; größter möglicher Wert eines Ziels ("" = unbekannt). P. Def und M. Def hängen vom Item ab.
    static StatMax(s, sect) {
        mx := this.HardMax(s, sect)
        if (mx != "" || !IsObject(s) || s.en = "P. Def" || s.en = "M. Def")
            return mx
        rg := this.StatRange(s, sect)
        return IsObject(rg) ? rg[2] : ""
    }

    ; Warum dieses Ziel nie erreicht werden kann ("" = erreichbar)
    static Impossible(t) {
        if IsObject(t.skills) {
            for s in (t.sect != "" ? [t.sect] : this.Sects())
                if !InStr(s, "Awak")
                    return ""
            return "Skills gibt es nur bei der Identifikation, nicht bei der Erweckung."
        }
        if (IsObject(this.Weapon) && this.Art() = "Waffe")
            return this.WpnImpossible(t)
        if (t.op = "<=" || !IsObject(t.stat))
            return ""
        sects := t.sect != "" ? [t.sect] : this.Sects()
        msg := ""
        for s in sects {
            mx := this.StatMax(t.stat, s), rg := this.StatRange(t.stat, s)
            ; Bereich liegt ganz unter dem kleinsten möglichen Wert (P./M. Def hängen vom Item ab)
            if (t.op = "bis" && mx != "" && IsObject(rg) && t.max < rg[1]) {
                msg := t.stat.de " ist mindestens " Format("{:g}", rg[1]) ", verlangt ist höchstens " Format("{:g}", t.max) "."
                    . " (Anderes Item? In der .ini unter [Ziele] Grenzen=0 setzen.)"
                continue
            }
            if (mx = "" || t.val <= mx)
                return ""
            msg := (t.stat.en = "Slots" && !mx) ? "Bei der Erweckung (Awakened Bonus) gibt es keine Slots."
                : t.stat.de " kann höchstens " mx " sein, verlangt ist " t.val "."
                . (this.HardMax(t.stat, s) = "" ? " (Anderes Item? In der .ini unter [Ziele] Grenzen=0 setzen.)" : "")
        }
        return msg
    }

    ; Meldung, wenn die Ziele zusammen unerreichbar sind (der Bot würde ewig rollen)
    static CheckTargets(targets) {
        msg := "", possible := 0, optional := 0, must := false, bad := []
        for t in targets {
            m := this.Impossible(t)
            bad.Push(m = "" ? "hit" : "miss")
            if (m != "")
                msg .= (msg = "" ? "" : "`n") m
        }
        for u in this.Units(targets) {
            ok := this.UnitState(u, bad) = "hit"
            if u.must
                must := must || !ok
            else
                optional++, possible += ok
        }
        need := this.Ini("Ziele", "Modus", "alle") = "mindestens"
            ? Min(optional, Integer(this.Ini("Ziele", "MindestTreffer", "1"))) : optional
        return (must || possible < need) ? msg : ""
    }

    ; gespeicherte Ziel-Sätze:  Name=Modus[@Art];;Mindesttreffer;;Ziel;;Ziel
    static ParseSet(name, v) {
        f := StrSplit(v, ";;")
        if (f.Length < 3)
            return ""
        head := StrSplit(f[1], "@"), min := f[2]
        f.RemoveAt(1, 2)
        return {name: name, mode: head[1], art: head.Length > 1 ? head[2] : "", min: min, targets: f}
    }

    static WriteSet(section, key, mode, art, min, targets) {
        v := mode "@" art ";;" min
        for t in targets
            v .= ";;" t
        IniWrite(v, this.IniPath, section, key)
    }

    ; zuletzt benutzte Ziele je Art in [Arten], damit jede Art ihre eigenen behält
    static SaveArtTargets(art, mode, min, targets) {
        this.WriteSet("Arten", art, mode, art, min, targets)
    }

    static ArtTargets(art) {
        s := this.ParseSet("", IniRead(this.IniPath, "Arten", art, ""))
        if (IsObject(s) && s.targets.Length)
            return s
        ; noch nichts gespeichert -> Startwerte dieser Art
        cp := this.StatOf("Critical Power")
        return {mode: "alle", min: 2, targets: art = "Awakened" ? [this.StatTarget(cp, ">=", 15)]
            : [this.StatTarget(cp, ">=", 8), this.StatTarget(this.StatOf("Slots"), ">=", 4)]}
    }

    ; ------------------------------------------------------------------ Skills
    ; Skill unten im Tooltip ("Slayer:" / "+1 Phase Blades"), nur bei der Identifikation.
    ; Welche Skills je Klasse möglich sind, stammt aus den Spieldateien (RandomItemOption 290-304,
    ; ItemEffect, Skill, String). Ein Ziel darf aber auch einen Skill nennen, der hier fehlt.
    static Classes() {
        static list := [
            {id: "BE", en: "Berserker", de: "Berserker", race: "Gaia"},
            {id: "MA", en: "Marksman", de: "Meisterschütze", race: "Gaia"},
            {id: "MG", en: "Magus", de: "Erzdruide", race: "Gaia"},
            {id: "WK", en: "War Kahuna", de: "Seher", race: "Gaia"},
            {id: "BM", en: "Beast Master", de: "Bestienmeister", race: "Gaia"},
            {id: "TE", en: "Templar", de: "Templer", race: "Deva"},
            {id: "ME", en: "Mercenary", de: "Kreuzritter", race: "Deva"},
            {id: "CA", en: "Cardinal", de: "Erzbischof", race: "Deva"},
            {id: "OR", en: "Oracle", de: "Hohepriester", race: "Deva"},
            {id: "MB", en: "Master Breeder", de: "Kreaturenmeister", race: "Deva"},
            {id: "SL", en: "Slayer", de: "Schattenklinge", race: "Asura"},
            {id: "DE", en: "Deadeye", de: "Schattenjäger", race: "Asura"},
            {id: "VM", en: "Void Mage", de: "Lich", race: "Asura"},
            {id: "CO", en: "Corruptor", de: "Hexenmeister", race: "Asura"},
            {id: "OV", en: "Overlord", de: "Okkultist", race: "Asura"}]
        return list
    }

    ; alle Skills: {name (englisch), de, classes, master, fold, foldDe}
    static Skills() {
        static list := ""
        if IsObject(list)
            return list
        list := []
        for line in StrSplit(this.SkillTable(), "`n", "`r") {
            f := StrSplit(line, "|")
            if (f.Length = 4)
                list.Push({name: f[3], de: f[4], classes: StrSplit(f[1], ","), master: f[2] = "1",
                    fold: this.FoldSkill(f[3]), foldDe: this.FoldSkill(f[4])})
        }
        return list
    }

    ; Skills einer Klasse, alphabetisch: erst die der Vorklassen, dann die der Meisterklasse
    static ClassSkills(id) {
        static cache := Map()
        if cache.Has(id)
            return cache[id]
        out := []
        for m in [false, true] {
            names := "", map1 := Map()
            for s in this.Skills()
                if (s.master = m && this.HasClass(s, id))
                    names .= s.name "`n", map1[s.name] := s
            for n in StrSplit(Sort(RTrim(names, "`n")), "`n")
                if (n != "")
                    out.Push(map1[n])
        }
        return cache[id] := out
    }

    static HasClass(s, id) {
        for c in s.classes
            if (c = id)
                return true
        return false
    }

    ; Skills, die neben den genannten auf demselben Item vorkommen können: alle Skills der
    ; Klassen, die eines der Ziele haben. Unbekannter Skill -> alle.
    static SkillPool(names) {
        static cache := Map()
        key := ""
        for n in names
            key .= n "|"
        if cache.Has(key)
            return cache[key]
        ids := Map()
        for n in names {
            known := false
            for s in this.Skills()
                if (s.name = n) {
                    known := true
                    for c in s.classes
                        ids[c] := true
                }
            if !known
                return cache[key] := this.Skills()
        }
        out := []
        for s in this.Skills()
            for c in s.classes
                if ids.Has(c) {
                    out.Push(s)
                    break
                }
        return cache[key] := out
    }

    ; Klassen|Meisterskill (1/0)|englisch|deutsch - neue Skills hier ergänzen
    static SkillTable() {
        return "
        (LTrim
            BE|0|Barbarian Rage|Barbarenwut
            BE|0|Blasting Rock Cut|Felsensprenger
            BE|0|Earth Shaker|Erdrüttler
            BE|0|Energy Bomb|Bombensphäre
            BE,MA|0|Energy Charge|Energieaufladung
            BE,MA|0|Energy Mastery|Sphärenmeisterung
            BE|0|Essence of Fire|Feueressenz
            BE|0|Essence of Invulnerability|Heldenessenz
            BE|0|Essence of Thunder|Donneressenz
            BE|0|Hellfire Flame|Höllenfeuer
            BE|0|Log Split|Holzspalter
            BE,MA|0|Provocation|Provokation
            BE|0|Shuddering Flame|Schaudernde Flamme
            BE|0|Spinning Blow|Rotierender Hieb
            BE|0|Spiracle Cannon|Sphärenschuss
            BE,MA|0|Spiracle Charge|Sphärenaufladung
            BE,MA|0|Spiracle of Vitality|Sphäre der Gesundheit
            BE|0|Storming Serial Cut|Stürmender Kettenangriff
            BE|0|Thunderbolt Wind Cut|Sturmklingen
            BE,BM|0|Wave Cut|Wellenschnitt
            BE|0|Whirlwind Assault|Wirbelsturm
            BE|0|Wind Cut|Windhieb
            BE|1|Armor of Protection|Rüstung des Schutzes
            BE|1|Berserker Rage|Wut des Berserkers
            BE|1|Blind Fury|Verb. Axt aus Licht und Schatten
            BE,MA|1|Blood Rush|Verb. Sphäre des Djinni
            BE|1|Fatal Charge|Fatale Sphäre
            BE|1|Final Defense|Göttliche Einheit: Schutz
            BE|1|Shield Barrier|Einheitliche Verteidigung
            BE|1|Sphere of the Berserk|Sphäre des Berserkers
            BE|1|Zephyr Strike|Windschlitzer
            MA|0|Arrow of Delay|Verzögerungspfeil
            MA|0|Double Shot|Doppelschuss
            MA|0|Essence of Steel|Stählerne Essenz
            MA|0|Fire Pillar Shot|Feuersäulenschuss
            MA|0|Freezing Arrow|Frostpfeil
            MA|0|Heat Shot|Hitzeschuss
            MA|0|Icicle Snare|Eiszapfenfalle
            MA|0|Lightning Fury|Blitzwut
            MA|0|Loading Restrain|Hinderungspfeil
            MA|0|Mysterious Energy|Mysteriöse Energie
            MA|0|Penetrating Shot|Durchdringender Schuss
            MA|0|Poison Arrow|Giftpfeil
            MA|0|Resonance Shockwave|Schockschuss
            MA|0|Snare of Corrosion|Zersetzungsfalle
            MA|0|Snare of Lightning|Blitzfesseln
            MA|0|Spiracle Shock Shot|Schocksphäre
            MA|0|Steel Cage|Stahlkäfig
            MA|0|Trap of Flame|Flammenfalle
            MA|0|Vision of Prey|Vision des Opfers
            MA|1|Archer Training|Meisterschützen-Ausbildung
            MA|1|Effortless Skill|Sphärenzirkulation
            MA|1|Frozen Armor|Frostrüstung
            MA|1|Natural Leader|Verb. Segen des Schützen
            MA|1|Prey Upon the Weak|Tödlicher Schuss
            MA|1|Rebound|Instinkt der Sphären
            MA|1|Spiracle of Agility|Sphäre der Beweglichkeit
            MA|1|Spiracle of Dexterity|Sphäre der Geschicklichkeit
            MA|1|Strategic Agility|Akrobatik
            MA|1|Tireless|Verb. Meister der Sphären
            MA|1|Victory Cheer|Mana-Regeneration
            MG,WK|0|Chainsickle Wind|Kettensichel
            MG,WK|0|Crystalizing Water Spheres|Kristallisierte Wassersphären
            MG|0|Curse of Yak|Fluch des Yaks
            MG,WK|0|Dark Water Seal|Höllensiegel
            MG,WK|0|Enchant Weapon: Earth|Waffenzauber: Erde
            MG,WK|0|Enchant Weapon: Fire|Waffenzauber: Feuer
            MG,WK|0|Enchant Weapon: Lightning|Waffenzauber: Blitz
            MG,WK|0|Enchant Weapon: Water|Waffenzauber: Wasser
            MG|0|Essence of Life|Lebensessenz
            MG|0|Eternal Pillar of Fire|Unaufhörliche Feuersäule
            MG|0|Explosion of Petrifaction|Versteinernde Explosion
            MG,WK|0|Fireshield|Feuerschild
            MG,WK|0|Force of Sacred Fire|Kraft des Feuers
            MG|0|Gale of Reflection|Stürmischer Spiegel
            MG,WK|0|Huge Rock Fall|Großer Steinschlag
            MG|0|Poison Healing|Giftheilung
            MG,WK|0|Recklessness of Earth|Wagemut der Erde
            MG,WK|0|Recklessness of Fire|Wagemut des Feuers
            MG,WK|0|Recklessness of Thunder|Wagemut des Donners
            MG,WK|0|Recklessness of Water|Wagemut des Wassers
            MG|0|Reflection of the Soul|Spiegelung der Seele
            MG,WK|0|Restoring Purified Water|Heiliges Wasser
            MG|0|Resurrection Sorcery|Auferstehung
            MG,WK|0|Rock Energy|Energie des Felsens
            MG|0|Root of Mother Nature|Wurzel von Mutter Natur
            MG,WK|0|Scorching Flame|Sengende Flamme
            MG,WK|0|Shackle of the Ground|Erdfessel
            MG|0|Spear of Flame|Flammenspeer
            MG,WK|0|Speed of the Wind|Geschwindigkeit des Windes
            MG|0|Spirit of Restoration|Geist der Wiederherstellung
            MG,WK|0|Support of Gust|Unterstützende Böe
            MG|0|Tears of Gaia|Gaias Tränen
            MG|0|Vacuum Shockwave|Vakuum-Schockwelle
            MG|0|Yak Advent|Ankunft des Yaks
            MG|1|Ancestral Vessel|Unterstützung des Schutzgeistes
            MG|1|Angelic Mist|Geist der Erlösung
            MG|1|Apostle of Nature|Apostel der Natur
            MG,WK|1|Arcane Swell|Zirkel der Magie
            MG|1|Bleak Squall|Stürmische Kettensichel
            MG|1|Breath of Life|Magischer Atem
            MG|1|Cyclone Lord's Blessing|Segen des Sturmgottes
            MG|1|Earth and Fire|Verb. Naturgewalt und Feuersturm
            MG|1|Earthly Presence|Abyss der Versiegelung
            MG|1|Elemental Devotion|Verb. Heilende Böe
            MG|1|Flamemonger|Verhängnis der sorglosen Magie
            MG|1|Focused Gust|Konzentrierte Böe
            MG|1|Heavenly Power|Verb. Energie des Engels
            MG|1|Mental Link|Telepathische Kommunikation
            MG|1|Ponder|Druidische Studien
            MG|1|Spiritual Attunement|Magische Zeremonie
            MG|1|Tidal Trance|Himmlische Waffenverzauberung
            MG|1|Versatility|Natürliche Kampfmagie
            WK|0|Gravity Amplification|Gravitationsverstärkung
            WK|0|Huge Volcanic Eruption|Großer Vulkanausbruch
            WK|0|Rain of the Spirits|Ätherregen
            WK|0|Thunderstorm Slayer|Wind des Verstümmelns
            WK|1|Beast's Wrath|Magische Schikane
            WK|1|Blessing of Purified Water|Segen des heiligen Wassers
            WK|1|Endless Luck|Fortunas Lächeln
            WK|1|Exhilaration|Geübte Ruhe
            WK|1|Expert Combatant|Verb. Durchschlagskraft
            WK|1|Leviathan's Torrent|Reinigender Schlag
            WK|1|Lucid Dream|Klartraum
            WK|1|Merciless|Eruption des Glücks
            WK|1|Nature's Rage|Wut der Natur
            WK|1|Prismatic Soul|Smaragd-Abyss
            WK|1|Swift Enchanter|Verb. Nervenkitzel
            WK|1|Symbiosis|Harmonie der Magie
            WK|1|Thicket Armor|Harmonie der Natur
            WK|1|War Palisade|Verb. Energie des Schutzes
            BM|0|Anger of Spirit|Wütende Seele
            BM|0|Anger of the Wild|Wut der Wildnis
            BM|0|Beast Disguise|Bestiengestalt
            BM|0|Beast Shockwave|Bestiale Schockwelle
            BM|0|Creature Breeding|Kreaturen Züchten
            BM,MB|0|Creature HP Expansion|Kreaturen HP Erweiterung
            BM,MB|0|Creature MP Expansion|Kreaturen MP Erweiterung
            BM,MB|0|Creature Regeneration|Kreaturen-Regeneration
            BM,MB,OV|0|Creature Taming|Kreatur Bändigen
            BM|0|Harmony of Life|Harmonie des Lebens
            BM|0|Paragon of Anger|Inbegriff der Wut
            BM|0|Pass Damage|Schadensweiterleitung
            BM|0|Seal of Gaia|Gaias Siegel
            BM|0|Soothe Creature|Kreatur Beruhigen
            BM|0|Threat of Spirit|Bedrohung des Geistes
            BM|0|Unity of Agility|Einheit der Gewandtheit
            BM|0|Unity of Dexterity|Einheit der Geschicklichkeit
            BM|0|Unity of Force|Einheit der Kraft
            BM|0|Unity of the Beast|Einheit der Bestie
            BM|0|Unity of Vitality|Einheit der Gesundheit
            BM|1|Aspect of the Beast|Bestialische Energie
            BM|1|Deep Connection|Verb. Verbotene Harmonie des Lebens
            BM|1|Determination|Verb. Sinnesschärfe des Beschwörers
            BM|1|Domestication|Krone des Lords: Bestienmeister
            BM|1|Feral Regeneration|Bestienmeister: Essenz des Lebens
            BM|1|Field of Clovers|Glück der Kreaturen
            BM|1|Frightful Howl|Bestialisches Heulen
            BM|1|Girl Bears Four Leaf Clover|Spielzeug des Bärenmädchens
            BM|1|Overrun|Geschwindigkeit der Bestie
            BM|1|Pack Runner|Verb. Segen der Bestie
            BM|1|Rend and Tear|Instinkte der Bestie
            BM|1|Sanguine Bond|Einwandfreie Gesundheit
            BM|1|Savage Frenzy|Wildes Biest
            BM|1|Spirit Link|Stärke der Wildnis
            BM,MB,OV|1|Summon Mastery|Meister der Unendlichkeit
            TE,ME|0|Active Guard|Aktive Deckung
            TE,ME|0|Blessing|Wohltat
            TE,ME|0|Defense Breaker|Panzerbrecher
            TE|0|Deflecting Shield|Ablenkender Schild
            TE,ME|0|Divine Cluster|Göttlicher Cluster
            TE,ME|0|Divine Cross|Göttliches Kreuz
            TE,ME|0|Divine Flare|Göttliche Fackel
            TE,ME|0|Divine Smash|Heiliger Schlag
            TE|0|Hate Aura|Aura des Hasses
            TE|0|Heaven's Madness|Kreuzzug
            TE|0|Holy Aura|Heilige Ausstrahlung
            TE|0|Holy Cross|Heiliges Kreuz
            TE|0|Judgment of Heaven|Urteil des Himmels
            TE,ME|0|Mental Breaker|Geistbrecher
            TE,ME|0|Offense Breaker|Kraftbrecher
            TE|0|Physical Breaker|Physischer Brecher
            TE,ME|0|Restrain|Zurückhalten
            TE|0|Shield Blow|Schildhieb
            TE|0|Shield Charge|Schildsturm
            TE|0|Shield of Revenge|Schild der Rache
            TE|0|Shield Smash|Schildschlag
            TE|0|Shield Strike|Schildangriff
            TE|0|Soul Breaker|Seelenbrecher
            TE|0|Spell Intercept|Bann Abfangen
            TE,ME|0|Stun Mace|Schockschlag
            TE,ME|0|Stun Mace Perfection|Schockschlag-Perfektion
            TE|1|Crusade|Verteidigungsstellung
            TE|1|Devout Fury|Runenmacht
            TE|1|Frenzied Charging|Meister des Schilds
            TE|1|Glorious Wrath|Verb. Meisterhafter Angriff
            TE|1|Godly Protection|Heiliger Schutz
            TE|1|Mace Mastery|Meister des Streitkolbens
            TE|1|Master of Threatening|Meister der Bedrohung
            TE|1|Piety|Verb. Segen der Erlösung
            TE|1|Quick Mending|Heilende Energie
            TE|1|Righteous Purpose|Stoßgebet
            TE|1|Sacred Aegis|Totale Verteidigung
            TE|1|Salvation|Verb. Licht der Erlösung
            TE|1|Stalwart|Stärke der Meister
            TE|1|Sword Mastery|Meister des Schwerts
            TE|1|Thorned Shield|Dornenschild
            TE|1|Vigor|Vitalität der Meister
            TE|1|Zeal|Fester Glaube
            ME|0|Diamond Edges|Diamantkanten
            ME|0|Divine Crash|Göttlicher Zusammenstoß
            ME|0|Divine Flash|Göttlicher Blitz
            ME|0|Iron Blow|Eiserner Hieb
            ME|0|Judgment Buster|Vollstrecker
            ME|0|Judgment of the Goddess|Urteil der Göttin
            ME|0|Light Speed|Lichtgeschwindigkeit
            ME|0|Mighty Crash|Mächtiger Zusammenstoß
            ME|0|Two-handed Advantage|Zweihändiger Vorteil
            ME|0|Wild Stream|Wilder Strom
            ME|1|Desperate Deflection|Gebundener Glaube: Ultimation
            ME|1|Frantic Defense|Gebundener Glaube: Bestienrüstung
            ME|1|Guiding Light|Berührung des Lichts
            ME|1|Hawkeye|Auge des Falken
            ME|1|Invigorating Essence|Einheitlicher Glaube
            ME|1|Invincible Strength|Unbesiegbare Stärke
            ME|1|Killing Spree|Göttliche Offenbarung
            ME|1|Lust for Blood|Verb. Strahlender Aufprall
            ME|1|No Mercy|Verb. Gnadenstoß
            ME|1|Reckless Vivacity|Gebundener Glaube: Siegel
            ME|1|Remorselessness|Fatale Verpflichtung
            ME|1|Unstoppable Force|Verb. Unsterbliche Kraft
            CA,OR|0|Acid Spray|Säurenebel
            CA,OR|0|Acid Swamp|Säuresumpf
            CA,OR|0|Clear Poison|Giftbeseitigung
            CA|0|Cold Bolt|Frostblitz
            CA,OR|0|Demonstration_Rain of Ice|Demonstration_Eisregen
            CA|0|Divine Nova|Göttliche Nova
            CA,OR|0|Divine Shield|Göttlicher Schild
            CA,OR|0|Earth Spear|Erdlanze
            CA|0|Earthquake|Erdbeben
            CA,OR|0|Flash|Blitz
            CA,OR|0|Frost Spear|Eislanze
            CA,OR|0|Healing|Heilung
            CA,OR|0|Heaven's Spear|Lichtlanze
            CA,OR|0|Holy Blood|Heiliges Blut
            CA,OR|0|Intelligence of Priests|Priesterliche Intelligenz
            CA,OR|0|Rapid Healing|Schnelle Heilung
            CA,OR|0|Restoration|Wiederherstellung
            CA,OR|0|Resurrection|Wiederbelebung
            CA|0|Rock Pin|Felsnadel
            CA|0|Shining Armor|Strahlende Rüstung
            CA,OR|0|Shining Buster|Heilige Vernichtung
            CA,OR|0|Shining Cross|Leuchtendes Kreuz
            CA|0|Shining Weapon|Lichtwaffe
            CA,OR|0|Sins' Abstinence|Abstinenz der Sünde
            CA|0|Snowslide|Lawine
            CA,OR|0|Wisdom of Priests|Priesterliche Willenskraft
            CA|1|Binding Ward|Zeitgeist
            CA|1|Brisk Reprisal|Frostschlange
            CA|1|Endless Winter|Schneeschieber
            CA|1|Frigid Breeze|Verb. Kälteblitz
            CA|1|Guardian Force|Verb. Schutzwall
            CA|1|Inner Light|Inneres Licht
            CA|1|Magical Requisition|Magische Synchronisation
            CA|1|Mass Restoration|Kleine Massenwiederherstellung
            CA,OR,MB|1|Mighty Energy Beat|Großer Energieschlag
            CA|1|Rainbow Field|Regenbogen
            CA|1|Seraphic Remedy|Engel der Heilung
            CA|1|Sustained Restoration|Verb. Zorn des Erzbischofs
            CA|1|Vortex Magic|Dunkle Magie
            OR|0|Mass Bless Armor|Massen Rüstungssegen
            OR|0|Mass Bless Weapon|Massen Waffensegen
            OR|0|Mass Healing|Massenheilung
            OR|0|Mass HP Regeneration|Massen HP-Regeneration
            OR|0|Mass MP Regeneration|Massen MP-Regeneration
            OR|0|Miracle|Wunder
            OR|0|Touch of the Goddess|Berührung der Göttin
            OR|1|Angel's Deception|Täuschung des Engels
            OR|1|Dignity|Verb. Zorn Gottes
            OR|1|Divine Recovery|Energiestrom
            OR|1|Guardian Angel|Engel der Wiederbelebung
            OR|1|Heavenly Grace|Himmlischer Segen
            OR|1|Holy Protection|Göttliche Schildaura
            OR|1|Hymn of Focus|Massen-Katzensegen
            OR|1|Kismet|Verb. Würfelspiel
            OR|1|Mass Repentance|Zyklus des Kreises
            OR|1|Premonition|Verb. Zerstörerisches Licht
            OR|1|Rapture|Großer Manafluss
            OR|1|Spiritual Destruction|Weg des Heiligen
            MB|0|Agility Support|Unterstützung der Gewandtheit
            MB|0|Celestial Offering|Himmlische Hingabe
            MB|0|Celestial Sanctuary|Himmlische Zuflucht
            MB|0|Creature Healing|Kreaturenheilung
            MB|0|Creature Restoration|Kreaturen-Wiederherstellung
            MB|0|Creature Resurrection|Kreatur Wiederbeleben
            MB|0|Divine Claw|Heilige Klaue
            MB|0|Dual Summoning|Duale Herbeirufung
            MB|0|Elemental Resistance|Elementare Abwehr
            MB|0|Eternal Lifeguard|Ewiger Lebensretter
            MB|0|Inorganic Resistance|Anorganische Abwehr
            MB|0|Intelligence Boost|Intelligenzschub
            MB|0|Intelligence Support|Unterstützung der Intelligenz
            MB|0|Organic Resistance|Organische Abwehr
            MB|0|Spirit Resistance|Abwehr des Geistes
            MB|0|Strength Boost|Stärkeschub
            MB|0|Strength Support|Unterstützung der Stärke
            MB|0|Vitality Boost|Gesundheitsschub
            MB|0|Vitality Support|Unterstützung der Lebenskraft
            MB|0|Wisdom Boost|Willenskraftschub
            MB|1|Bestial Cry|Magische Peitsche
            MB|1|Breeder's Synergy|Krone des Lords: Kreaturenmeister
            MB|1|Critical Resonance|Magischer Sumpf
            MB|1|Defense Mastery|Meisterhafte Resistenz
            MB|1|Empowering Scent|Meisterhafte Unterstützung
            MB|1|Expert Caretaker|Aufputschen
            MB|1|Feral Aspect|Verb. Helfende Hand
            MB|1|Frozen Core|Verb. Tödlicher Eiszapfen
            MB|1|Healing Wave|Welle der Heilung
            MB|1|Mass Soothing|Vornehme Kreaturenheilung
            MB|1|Mind Mauler|Verzerrter Raum
            MB|1|Mortal Coil|Magie und Körper
            MB|1|Potency|Verb. Handelsgesetz
            MB|1|Primal Concentration|Zeit und Raum
            MB|1|Trait Mastery|Meisterhafte Verstärkung
            SL|0|Apocalypse|Apokalypse
            SL|0|Assassin Impact|Attentäter-Einschlag
            SL|0|Blinding Dust|Blendender Staub
            SL|0|Bloody Blade|Blutige Klinge
            SL|0|Charge Stab|Angriffsstoß
            SL|0|Cloak of Shadow|Schleichen
            SL,DE|0|Concentration|Konzentration
            SL|0|Crimson Turbulence|Blutige Unruhe
            SL,DE|0|Dark Spiralarrow|Dunkler Spiralpfeil
            SL|0|Dark Strike|Dunkler Schlag
            SL|0|Deadly Dancing|Tödlicher Tanz
            SL|0|Distortion of Rage|Verzerrung des Zorns
            SL,DE|0|Drain Arrow|Entzugspfeil
            SL|0|Fatal Wave|Fatale Welle
            SL|0|Head Breaker|Kopfnuss
            SL,DE|0|Oblivion|Ignorieren
            SL,DE|0|Quick Pace|Laufschritt
            SL|0|React|Kreuzabwehr
            SL|0|Shadow Crash|Schatteneinschlag
            SL|0|Shadow Rush|Schattenstoß
            SL|0|Shadow Stab|Schattendolch
            SL|0|Shadow Wound|Schattenwunde
            SL,DE|0|Sleeping Dust|Schlafpuder
            SL|0|Sonic Blade|Schallklinge
            SL|0|Sonic Cross|Schallkreuz
            SL|0|Sudden Rush|Abrupter Ansturm
            SL|1|After Image|Kontern
            SL|1|Dark Binding|Verb. Assassinensturm
            SL|1|Death's Respite|Tödlicher Aufschub
            SL|1|Debilitating Blows|Schwäche aufdecken
            SL|1|Dusk Gaze|Dunkler Blick
            SL|1|Gloom Aura|Düstere Aura
            SL|1|Hellstorm|Dunkle Apokalypse
            SL|1|Pact With Darkness|Teufelspakt
            SL|1|Phase Blades|Dimensions-Klingen
            SL|1|Poison Mastery|Giftmeisterung
            SL|1|Shadowforged Plating|Schattengeschmiedete Panzerung
            SL|1|Short Fuse|Verb. Rauchbombe
            SL|1|Surefooted|Sicherer Stand
            SL|1|Surge of Adrenaline|Segen der Sura
            SL|1|Twilight Strike|Schattenhieb
            SL|1|Unshakable|Herrschaft des Terrors
            DE|0|Agile Style|Wendiger Stil
            DE|0|Blinding Shot|Greller Schuss
            DE|0|Bolt of Destruction|Vernichtender Blitz
            DE|0|Burning Style|Brennender Stil
            DE|0|Cascade of Darkness|Kaskade der Dunkelheit
            DE|0|Cry of Arrows|Schreiender Pfeil
            DE|0|Cursed Arrow|Verfluchter Pfeil
            DE|0|Defect Aiming|Zielpunktschaden
            DE|0|Dual Shot|Dualer Schuss
            DE|0|Dusk Style|Dämmerstil
            DE|0|Hail of the Underworld|Schuss der Unterwelt
            DE|0|Hunter Impact|Jäger-Einschlag
            DE|0|Masterful Poison Shot|Meisterhafter Giftschuss
            DE|0|Piercing Arrow|Durchschlagspfeil
            DE|0|Poison Shot|Giftschuss
            DE|0|Provoke Shot|Provozierender Schuss
            DE|0|Rapid Fire|Schnellfeuer
            DE|0|Spiral Arrow|Spiralpfeil
            DE|0|Stun Shaft|Schockwelle
            DE|0|Subtle Enmity|Heikle Feindschaft
            DE|0|Thrust Arrow|Stoßpfeil
            DE|0|Thunderbolt Arrow|Blitzpfeil
            DE|0|Vengeance Shot|Vergeltungsschuss
            DE|1|Attunement of the Damned|Verb. Meisterhafte Zirkulation
            DE|1|Bodkin Arrows|Falkenauge
            DE|1|Booming Voice|Verb. Gerissenheit
            DE|1|Combat Prowess|Harmonie des Kampfes
            DE|1|Deep Focus|Konzentration des Falken
            DE|1|Feline Haste|Verteidigungsstil: Hyäne
            DE|1|Frost Arrows|Verlangsamungspfeil
            DE|1|Iron Will|Fester Wille
            DE|1|Lightning Reflexes|Verbesserter Vermeidungsexperte
            DE|1|Stopping Power|Instinkte des Jagdhund
            DE|1|Unpredictable|Verb. Unberechenbarkeit
            DE|1|Veteran Senses|Zeit des Veteranen
            DE|1|Wild Instinct|Instinkt der Wildnis
            DE|1|Wolf's Guile|Verteidigungsstil: Hund
            VM,CO|0|Corpse HP Drain|Nekromatischer Entzug
            VM,CO|0|Corpse MP Drain|Leichen-Kraftentzug
            VM,CO|0|Corruption|Verderbnis
            VM,CO|0|Dark Might|Dunkle Macht
            VM|0|Dark Spiral|Dunkle Spirale
            VM,CO|0|Darkness Arrow|Finsterer Pfeil
            VM,CO|0|Darkness Saver|Sichere Dunkelheit
            VM|0|Dispel Magic|Magie Bannen
            VM,CO|0|Fire Arrow|Feuerpfeil
            VM|0|Fire Blast|Feurige Explosion
            VM,CO|0|Fire Field|Feuerfeld
            VM,CO|0|Fire Storm|Feuersturm
            VM,CO|0|Fireball|Feuerball
            VM,CO|0|Flame Burn|Verbrennung
            VM|0|Haste of Conjuror|Eile des Zauberers
            VM|0|Heaven's Breaker|Himmelsbrecher
            VM|0|Heed of the Conjuror|Obacht des Zauberers
            VM,CO|0|Life Leech|Lebenssauger
            VM,CO|0|Life Transfer|Lebenskrafttransfer
            VM,CO|0|Lightning|Blitzschlag
            VM,CO|0|Lightning Bolt|Lichtblitz
            VM,CO|0|Lightning Field|Blitzfeld
            VM,CO|0|Magic Skin|Magische Haut
            VM|0|Meteor Shower|Meteorsturm
            VM,CO|0|Neutralize Magic|Magie-Neutralisator
            VM,CO|0|Nightmare|Alptraum
            VM,CO|0|Skill Cool Time Reduce|Skill Abkühlphase Verringern
            VM,CO|0|Speedy Spell|Schneller Zauber
            VM|0|Spell Breaker|Bannbrecher
            VM,CO|0|Spirit of Fire|Geist des Feuers
            VM,CO|0|Splash Thunder|Donnerschwall
            VM|0|Thunder Slayer|Donnerschlächter
            VM,CO|0|Weakness Skin|Schwächliche Haut
            VM,CO|0|Wind Weapon|Windwaffe
            VM,CO|0|Windy Shackle|Windfesseln
            VM|1|Abyssal Grip|Schattententakel
            VM|1|Apostle of Darkness|Apostel der Dunkelheit
            VM|1|Crystal Aura|Aura des Manakristalls
            VM|1|Dark Renewal|Manakristall
            VM|1|Grim Attrition|Weisheit der Salamander
            VM,CO|1|Inferno Fire Arrow|Mächtiger Feuerpfeil
            VM,CO|1|Maelstrom Bolt|Mächtiger Lichtblitz
            VM|1|Sadism|Vampirismus
            VM|1|Sharp Tongue|Geduld der Geschändeten
            VM|1|Shock Therapy|Verb. Kugelblitz
            VM|1|Suppression|Verb. Fluch der Sura
            VM|1|Tempest|Geistesblitz
            VM|1|Temporal Mastery|Verb. Zeitreise
            VM|1|Time Lapse|Zeitsprung
            CO|0|Corpse Mine|Leichengrube
            CO|0|Explosion Trap|Explosionsfalle
            CO|0|Fear Trap|Schreckensfalle
            CO|0|Fog of Horror|Horrornebel
            CO|0|Lightning Trap|Blitzfalle
            CO|0|Mana Burn|Manabrand
            CO|0|Mind Crisis|Gedankenkrise
            CO|0|Petrified Stench|Versteinernder Gestank
            CO|0|Shadow Atrophia|Schattenschwund
            CO|0|Shield of Nightmare|Alptraumschild
            CO|0|Steadfast Shadowflame|Beständige Schattenflamme
            CO|0|Stench of Armistice|Leichenexplosion
            CO|0|Stench of Frailty|Gestank der Schwäche
            CO|0|Strength of Darkness|Stärke der Dunkelheit
            CO|0|Wide Windy Shackles|Flächen-Windfesseln
            CO|1|Enhanced Soul Absorbing|Verb. Seelensauger
            CO|1|Epidemic|Epidemie
            CO|1|Hunger for Blood|Verb. Schädelklopfer
            CO|1|Occultism|Dunkle Injektion
            CO|1|Scent of Death|Sicherer Tod
            CO|1|Shadoweaving|Schwarze Magie
            CO|1|Stroke of Genius|Kettenreaktion
            CO|1|Undying Terror|Unsterblicher Terror
            CO|1|Vampirism|Okkultismus
            CO|1|Void Swarm|Dunkler Schwarm
            OV|0|Asuran Haste|Sagenhafte Geschwindigkeit
            OV|0|Aura of Halisha|Halishas Aura
            OV|0|Blood Aura|Blutige Aura
            OV|0|Blood of the Underworld|Blut der Unterwelt
            OV|0|Bloody Arrow|Blutiger Pfeil
            OV|0|Combat Support|Kampf-Unterstützung
            OV|0|Creature HP Extract|Kreaturen HP Entzug
            OV|0|Creature Intimidate|Kreaturen Einschüchtern
            OV|0|Creature Life Transfer|Kreaturen Lebenskrafttransfer
            OV|0|Creature MP Extract|Kreaturen MP Entzug
            OV|0|Creature Soul Transfer|Kreaturen-Seelentransfer
            OV|0|Creature Stability|Kreaturen-Stabilität
            OV|0|Dirk Tornado|Sturmdolch
            OV|0|Double Impact|Doppelter Einschlag
            OV|0|Evasive Resilience|Ausdauer der Asura
            OV|0|Lion's Claw|Löwenkralle
            OV|0|Magic Support|Magische Unterstützung
            OV|0|Might of the Underworld|Macht der Unterwelt
            OV|0|Power Support|Kraft-Unterstützung
            OV|0|Seal of Halisha|Siegel der Halisha
            OV|0|Spirit Aura|Spirituelle Aura
            OV|0|Spirit Support|Geistige Unterstützung
            OV|1|Aura of Inspiration|Aura des Lords
            OV|1|Blood Synergy|Krone der Stärke: Okkultist
            OV|1|Dirk Hurricane|Klingentornado
            OV|1|Electric Synergy|Krone der Intelligenz: Okkultist
            OV|1|Fervor Aura|Affektion des Lords
            OV|1|Hopelessness|Verb. Manaexplosion
            OV|1|Mastermind|Selbstkontrolle: Intelligenz
            OV|1|Order of Alacrity|Meister des Kampfes
            OV|1|Rapid Miracles|Verb. Wundersame Erholung
            OV|1|Raze|Verb. Feuerbombe
            OV|1|Swift Impact|Schneller Doppelter Einschlag
            OV|1|Unholy Synergy|Krone des Lords: Okkultist
        )"
    }

    static FoldSkill(s) {
        return StrReplace(this.Fold(RegExReplace(s, "0N", "ow")), "vv", "w")
    }

    ; nächster Skill zu einem Text: rel = Abweichung 0..1, gap = Abstand zum zweitbesten.
    ; Erst die englischen Namen; die deutschen (deutscher Client) nur, wenn sie klar besser passen.
    static NearestSkill(text, extra := "", pool := "") {
        f := this.FoldSkill(text)
        if (f = "")
            return {name: "", rel: 9, gap: 0}
        lists := [IsObject(pool) ? pool : this.Skills()]
        if IsObject(extra)
            lists.Push(extra)
        en := this.NearestOf(f, lists, "fold")
        if (en.rel <= 0.12 && this.SkillFits(en))
            return en
        de := this.NearestOf(f, lists, "foldDe")
        return this.SkillFits(de) && (!this.SkillFits(en) || de.rel < en.rel - 0.1) ? de : en
    }

    static NearestOf(f, lists, prop) {
        best := "", r1 := 9, r2 := 9
        for lst in lists
            for s in lst {
                if (s.name = best || !s.HasOwnProp(prop))
                    continue
                r := this.Dist(f, s.%prop%) / Max(StrLen(f), StrLen(s.%prop%), 1)
                if (r < r1)
                    r2 := r1, r1 := r, best := s.name
                else if (r < r2)
                    r2 := r
            }
        return {name: best, rel: r1, gap: r2 - r1}
    }

    ; nah genug dran - und nicht genau zwischen zwei Skills
    static SkillFits(n) {
        return n.name != "" && n.gap > 0.001 && (n.rel <= 0.28 || (n.rel <= 0.42 && n.gap >= 0.15))
    }

    ; "Phase Blade" / "Dimensions-Klingen" -> "Phase Blades"; unbekannte Namen bleiben, wie sie sind
    static SkillName(text) {
        static idx := "", seen := Map()
        if !IsObject(idx) {
            idx := Map()
            for s in this.Skills()
                idx[this.Key(s.name)] := s.name
            for s in this.Skills()
                if !idx.Has(this.Key(s.de))
                    idx[this.Key(s.de)] := s.name
        }
        k := this.Key(text)
        if idx.Has(k)
            return idx[k]
        if seen.Has(text)
            return seen[text]
        n := this.NearestSkill(text)
        return seen[text] := (n.rel <= 0.12 && n.gap > 0.001) ? n.name : Trim(text)
    }

    ; Text der Skill-Zeilen einer Lesung ("+1 Phase Blades", auch "11 ...", "Tl ...", "0 1 ...")
    static SkillLines(text) {
        out := [], cur := ""
        for line in StrSplit(text, "`n", "`r") {
            if (SubStr(line, 1, 1) = "§") {
                cur := SubStr(line, 2)
                continue
            }
            if (cur != "" && !InStr(cur, "Ident"))
                continue
            if RegExMatch(line, "^[^\p{L}]*(?:[+1](?:[^\p{L}\d]*[1lI])?|Tl|EI|El|T1|0\s?1)[^\p{L}\d]*\s+(\p{L}.{2,})$", &m)
                out.Push(m[1])
        }
        return out
    }

    ; ein Item hat einen Skill -> alle Lesungen stimmen ab, welcher es ist
    static JudgeSkill(texts, t) {
        extra := []
        for n in t.skills
            extra.Push({name: n, fold: this.FoldSkill(n), alt: this.SkillDeFold(n)})
        votes := Map(), unknown := "", maybe := false, pool := this.SkillPool(t.skills), known := Map(), odd := [], doubt := []
        for text in texts
            for s in this.SkillLines(text) {
                n := this.NearestSkill(s, extra, pool)
                if this.SkillFits(n) {
                    ; Gegenprobe mit den Skills aller Klassen: "Premonition" (Oracle) passte unter den
                    ; Skills der Ziel-Klassen am ehesten zu "Grim Attrition" und galt als Treffer
                    ; (genau gelesene Namen brauchen keine Gegenprobe)
                    a := n.rel > 0 ? this.NearestAll(s, extra) : n
                    if (a.name = n.name || !this.SkillFits(a) || a.rel > n.rel)
                        votes[n.name] := votes.Get(n.name, 0) + 1
                    else if (a.rel <= n.rel - 0.1)
                        votes[a.name] := votes.Get(a.name, 0) + 1      ; klar ein anderer Skill
                    else {
                        unknown := s                                   ; liegt zwischen zwei Skills
                        maybe := maybe || this.IsTargetName(n.name, extra) || this.IsTargetName(a.name, extra)
                    }
                } else {
                    unknown := s, odd.Push(s)
                    ; könnte das verstümmelte Ziel sein? Nicht, wenn es klar ein anderer Skill ist
                    if (this.LikeTarget(this.FoldSkill(s), extra) && !this.OtherSkill(s, extra))
                        doubt.Push(s)
                }
            }
        ; Zweifelhafte Lesungen ("Exhilaratm", "Requisition") halten nicht an, wenn eine andere Lesung denselben Skill
        ; klar zeigt ("Exhilaration", "Magical Requisition") und auch sie ihm am ähnlichsten sind, nicht dem Ziel
        if (doubt.Length && !maybe && !votes.Count) {
            for s in odd {
                a := this.NearestAll(s, extra)
                if (a.rel <= 0.2 && this.SkillFits(a) && !this.IsTargetName(a.name, extra) && this.TargetRel(this.FoldSkill(s), extra) >= a.rel + 0.3)
                    known[a.name] := 1, unknown := a.name
            }
            for s in doubt
                maybe := maybe || known.Count != 1 || !known.Has(this.NearestAll(s, extra).name)
        }
        mine := 0, other := 0, top := "", topN := 0
        for name, c in votes {
            own := false
            for x in extra
                own := own || x.name = name
            if own
                mine += c
            else
                other := Max(other, c)
            if (c > topN)
                topN := c, top := name
        }
        if !votes.Count {
            ; gar keine Skill-Zeile zu sehen oder unleserlich
            if (unknown = "")
                return {state: texts.Length >= 2 ? "miss" : "unsure", show: "keiner"}
            return {state: maybe ? "unsure" : "miss", show: unknown (known.Count = 1 && !maybe ? "" : "?")}
        }
        return {state: !mine ? "miss" : mine > other ? "hit" : "unsure", show: top}
    }

    ; deutscher Name eines Skills, zusammengefaltet ("" = Skill nicht in der Liste)
    static SkillDeFold(name) {
        for s in this.Skills()
            if (s.name = name)
                return s.foldDe
        return ""
    }

    ; Abweichung vom nächsten Ziel 0..1 (0 = gleich), am englischen oder deutschen Namen
    static TargetRel(f, extra) {
        r := 9
        for x in extra
            for xf in [x.fold, x.alt]
                if (xf != "")
                    r := Min(r, this.Dist(f, xf) / Max(StrLen(xf), StrLen(f), 1))
        return r
    }

    ; Anfang oder Stück eines Ziels (Name umgebrochen oder abgeschnitten), auch mit einzelnen Lesefehlern
    static TargetStart(f, extra) {
        if (StrLen(f) < 4)
            return false
        for x in extra
            for xf in [x.fold, x.alt]
                if (xf != "" && (InStr(xf, f) || this.Dist(f, SubStr(xf, 1, StrLen(f))) <= StrLen(f) * 0.34))
                    return true
        return false
    }

    ; unbekannte Skill-Zeile, die das verstümmelte Ziel sein könnte (lieber anhalten als ein gutes Item wegrollen)
    static LikeTarget(f, extra) {
        return this.TargetRel(f, extra) <= 0.6 || this.TargetStart(f, extra)
    }

    ; Unbekannte Skill-Zeile, die klar ein anderer Skill ist: ganzer Name eines bekannten Skills, auch einer anderen
    ; Klasse ("Lavvine" = Lawine lag mit 0,6 genau an der Grenze zu "Corpse Mine" und hielt den Bot an), oder der Anfang
    ; eines umgebrochenen Namens ("Massen" von "Massen HP-Regeneration"), der nicht zum Ziel passt.
    static OtherSkill(s, extra) {
        static cache := Map()          ; dieselben Namen kommen ständig wieder
        f := this.FoldSkill(s)
        if (f = "")
            return false
        key := f
        for x in extra
            key .= "|" x.name
        if cache.Has(key)
            return cache[key]
        if (cache.Count > 5000)
            cache.Clear()
        return cache[key] := this.OtherSkillNow(s, f, extra)
    }

    ; nächster Skill aller Klassen (gemerkt, dieselben Namen kommen ständig wieder)
    static NearestAll(s, extra) {
        static cache := Map()
        key := this.FoldSkill(s)
        for x in extra
            key .= "|" x.name
        if cache.Has(key)
            return cache[key]
        if (cache.Count > 5000)
            cache.Clear()
        return cache[key] := this.NearestSkill(s, extra)
    }

    static OtherSkillNow(s, f, extra) {
        n := this.NearestAll(s, extra)              ; alle Skills, nicht nur die der Ziel-Klassen
        if (this.SkillFits(n) && !this.IsTargetName(n.name, extra) && n.rel <= 0.2 && this.TargetRel(f, extra) >= n.rel + 0.3)
            return true
        if (StrLen(f) < 5 || this.TargetStart(f, extra))
            return false
        tol := StrLen(f) * 0.15
        for x in this.Skills() {
            if this.IsTargetName(x.name, extra)
                continue
            for xf in [x.fold, x.foldDe]
                if (StrLen(xf) > StrLen(f) && this.Dist(f, SubStr(xf, 1, StrLen(f))) <= tol)
                    return true
        }
        return false
    }

    static IsTargetName(name, extra) {
        for x in extra
            if (x.name = name)
                return true
        return false
    }

    ; Zeile für den Zielwerte-Editor; mehrere Skills = einer davon reicht
    static SkillTarget(names) {
        out := ""
        for n in names
            out .= (out = "" ? "" : "|") n
        return "Skill " out " >= 1"
    }

    ; Skill-Namen einer Zielzeile bzw. eines Namensteils ("" = kein Skill-Ziel)
    static SkillNames(namePart) {
        if !RegExMatch(namePart, "i)^\s*!?\s*skill\s+(.+)$", &m)
            return ""
        out := []
        for n in StrSplit(m[1], "|")
            if (Trim(n) != "")
                out.Push(this.SkillName(RegExReplace(Trim(n), "i)^skill\s+")))
        return out.Length ? out : ""
    }

    ; Text vor der Zahl, zusammengefaltet
    static LinePrefix(line) {
        RegExMatch(line, "^(.*?)(?=\s*[+-]\s?\d|\s+\d|$)", &m)
        return RTrim(m[1], " +-")
    }

    ; Position hinter dem Stat-Namen, 0 = diese Zeile ist ein anderer Stat.
    ; Bekannte Stats: ganzes Wort, und kein anderer Stat darf besser passen
    ; ("M. Acc +54" zählt nicht als Accuracy, "Kritische Stärke" nicht als Stärke).
    static StatPos(line, t) {
        for n in t.names {
            ; "HP +945.5": von "MAX HP" liest die OCR oft nur "HP". Gilt nur direkt vor der Zahl ("HP Recov." ist ein anderer Stat).
            if (StrLen(n) <= 2 && IsObject(t.stat)) {
                if RegExMatch(line, "i)(?<!\p{L})" n "\s*(?=[+-]\s?\d|\s\d)", &m)
                    if this.OwnValue(SubStr(line, m.Pos + m.Len), t.stat)
                        return m.Pos + m.Len
                continue
            }
            if (p := this.FindName(line, n, IsObject(t.stat)))
                return (IsObject(t.stat) && this.BetterOther(line, t.stat)) ? 0 : p
        }
        return 0
    }

    ; Passt die Zahl hinter dem Kurznamen zu diesem Stat? Verschluckt die OCR "Recov.", steht bei HP Regen auch nur
    ; "HP +127.1" da, aber MAX HP ist 900 bis 1000. Mit Grenzen=0 (andere Items) zählt alles, was kein Regen-Wert ist.
    static OwnValue(rest, stat) {
        other := this.StatOf(SubStr(stat.en, 5) " Regen")
        r := this.StatRange(stat, "Identification", true), g := this.StatRange(other, "Identification", true)
        if IsObject(this.Weapon)
            for x in this.Weapon.rows {
                if (x.info.key = stat.en)
                    r := [x.min, x.max]
                if IsObject(other) && (x.info.key = other.en)
                    g := [x.min, x.max]
            }
        own := false, regen := false
        for v in this.ParseNumber(rest, false).vals {
            own := own || (IsObject(r) && v >= r[1] - 0.05 && v <= r[2] + 0.05)
            regen := regen || (IsObject(g) && v >= g[1] - 0.05 && v <= g[2] + 0.05)
        }
        return own || (!regen && RegExMatch(rest, "\d") && this.Ini("Ziele", "Grenzen", "1") = "0")
    }

    static BetterOther(line, stat) {
        f := this.Fold(this.LinePrefix(line))
        own := 99
        for a in stat.folded
            own := Min(own, this.Dist(f, a))
        if !own
            return false
        for s in this.Stats() {
            if (s = stat)
                continue
            for a in s.folded
                if (Abs(StrLen(a) - StrLen(f)) < Min(own, 3) && this.Dist(f, a) < Min(own, 3))
                    return true
        }
        return false
    }

    ; ------------------------------------------------------------------ Texterkennung
    ; Bildschirmbereich [x, y, w, h], in dem der Tooltip gesucht wird
    static CaptureRect() {
        if IsObject(this.Dev)
            return this.Dev.CaptureRect()
        if this.AutoArea() {
            ; Bereich rund um die Maus, auf den sichtbaren Bildschirm begrenzt
            CoordMode("Mouse", "Screen")
            MouseGetPos(&mx, &my)
            bw := Integer(this.Ini("Bereich", "AutoBreite", "1000"))
            bh := Integer(this.Ini("Bereich", "AutoHoehe", "800"))
            vx := SysGet(76), vy := SysGet(77), vw := SysGet(78), vh := SysGet(79)
            x1 := Max(vx, mx - bw // 2), y1 := Max(vy, my - bh // 2)
            x2 := Min(vx + vw, mx + bw // 2), y2 := Min(vy + vh, my + bh // 2)
            return [x1, y1, x2 - x1, y2 - y1]
        }
        r := StrSplit(this.Ini("Bereich", "Stats"), ",")
        if (r.Length < 4)
            throw Error("Stat-Bereich fehlt – bitte kalibrieren.")
        return [Integer(r[1]), Integer(r[2]), Integer(r[3]), Integer(r[4])]
    }

    static OcrRect(r, scale, gray, inv) {
        if IsObject(this.Dev)
            return this.Dev.OcrRect(r, scale, gray, inv)
        opts := {scale: scale}
        if gray
            opts.grayscale := 1
        if inv
            opts.invertcolors := 1
        lang := Trim(this.Ini("OCR", "Sprache"))
        if (lang != "")
            opts.lang := lang
        return this.OcrLib().FromRect(r[1], r[2], r[3], r[4], opts)
    }

    ; Wie OcrRect, aber Farben vorher aufgehellt: rote und lila Schrift auf dunklem
    ; Grund ist für die OCR sonst zu kontrastarm und ganze Zeilen fehlen.
    static OcrBright(r, scale, mode := 7) {
        if IsObject(this.Dev)
            return this.Dev.OcrBright(r, scale, mode)
        hbm := this.ScreenBitmap(r)
        try return this.OcrBrightBitmap(hbm, r[3], r[4], scale, r[1], r[2], mode)
        finally DllCall("DeleteObject", "ptr", hbm)
    }

    static OcrBrightBitmap(hbm, w, h, scale, x := 0, y := 0, mode := 7) {
        static token := 0
        if !token {
            DllCall("LoadLibrary", "str", "gdiplus", "ptr")
            si := Buffer(24, 0), NumPut("uint", 1, si)
            DllCall("gdiplus\GdiplusStartup", "ptr*", &token, "ptr", si, "ptr", 0)
        }
        dw := Ceil(w * scale), dh := Ceil(h * scale)
        src := 0, dst := 0, g := 0, attr := 0, out := 0
        DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", hbm, "ptr", 0, "ptr*", &src)
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", dw, "int", dh, "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &dst)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", dst, "ptr*", &g)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", mode)
        ; jede Ausgabefarbe = 1.0*R + 0.5*G + 0.6*B
        cm := Buffer(100, 0)
        loop 3 {
            f := [1.0, 0.5, 0.6][A_Index], row := (A_Index - 1) * 20
            loop 3
                NumPut("float", f, cm, row + (A_Index - 1) * 4)
        }
        NumPut("float", 1.0, cm, 72), NumPut("float", 1.0, cm, 96)
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &attr)
        DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "ptr", attr, "int", 0, "int", 1, "ptr", cm, "ptr", 0, "int", 0)
        DllCall("gdiplus\GdipDrawImageRectRectI", "ptr", g, "ptr", src, "int", 0, "int", 0, "int", dw, "int", dh
            , "int", 0, "int", 0, "int", w, "int", h, "int", 2, "ptr", attr, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "ptr", dst, "ptr*", &out, "uint", 0xFF000000)
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", attr)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g)
        DllCall("gdiplus\GdipDisposeImage", "ptr", src)
        DllCall("gdiplus\GdipDisposeImage", "ptr", dst)
        if !out
            throw Error("Bild konnte nicht aufgehellt werden.")
        opts := {}
        lang := Trim(this.Ini("OCR", "Sprache"))
        if (lang != "")
            opts.lang := lang
        try {
            lib := this.OcrLib()
            return lib.NormalizeCoordinates(lib.FromBitmap(out, opts), scale, x, y)
        } finally DllCall("DeleteObject", "ptr", out)
    }

    ; Tooltip lesen. v = Lesart: Dasselbe Bild mit derselben Einstellung scheitert immer
    ; gleich, deshalb nimmt jede Wiederholung eine andere Vergrößerung/Aufhellung.
    ; ------------------------------------------------------------------ Debug-Modus ([Debug] Ein=1)
    ; Je Wurf ein Bild des gelesenen Bereichs + eine Zeile in Debug\debug.txt (im Log-Ordner), höchstens 300 Bilder.
    static DebugOn() => this.Ini("Debug", "Ein", "0") = "1"

    static DebugShot(no, tag, info := "") {
        if !this.DebugOn()
            return
        try {
            dir := this.LogDir "\Debug"
            DirCreate(dir)
            r := (tag = "nicht_lesbar" || !IsObject(this.LastAnchor)) ? this.LastRect : this.TooltipRect()
            if !IsObject(r)
                return
            name := FormatTime(, "yyyyMMdd_HHmmss") "_" Format("{:03}", A_MSec) "_w" Format("{:04}", no) "_" tag ".png"
            ok := false
            try {
                if IsObject(this.Dev)
                    ok := this.Dev.Shot(r, dir "\" name)
                else {
                    hbm := this.ScreenBitmap(r)
                    try ok := this.SavePng(hbm, dir "\" name)
                    finally DllCall("DeleteObject", "ptr", hbm)
                }
            }
            if IsObject(this.Dev) {
                mouse := "virtuell "
                try mouse .= this.Dev.VX "," this.Dev.VY
                where := "Hintergrund, im Fenster"
            } else {
                CoordMode("Mouse", "Screen")
                MouseGetPos(&mx, &my)
                mouse := mx "," my, where := this.AutoArea() ? "um die Maus" : "Lesebereich"
            }
            lf := dir "\debug.txt"
            if (FileExist(lf) && FileGetSize(lf) > 2097152)
                FileMove(lf, dir "\debug_alt.txt", 1)
            FileAppend(FormatTime(, "dd.MM. HH:mm:ss") "." Format("{:03}", A_MSec) "  " (no ? "Wurf " no : "Test") "  " tag
                . "  " (ok ? name : "(kein Bild)") "  Bereich " r[1] "," r[2] "," r[3] "," r[4] " (" where ")  Maus " mouse
                . (no ? "  Tooltip nach " this.TipMs " ms, " this.HoverCnt "x gehovert" : "")
                . (info != "" ? "  | " StrReplace(StrReplace(info, "`r"), "`n", " ") : "") "`n", lf, "UTF-8")
            this.DebugPrune(dir)
        } catch as err
            this.Fail(err, "Debug-Bild")
    }

    ; nur die neuesten Bilder behalten (Namen beginnen mit Datum und Uhrzeit)
    static DebugPrune(dir, keep := 300) {
        static n := 0
        if (Mod(++n, 10) != 1)
            return
        s := ""
        loop files dir "\*.png"
            s .= A_LoopFileName "`n"
        files := StrSplit(Sort(RTrim(s, "`n")), "`n")
        if (s = "" || files.Length <= keep)
            return
        loop files.Length - keep
            try FileDelete(dir "\" files[A_Index])
    }

    ; Bildschirmausschnitt als HBITMAP (Aufrufer löscht es)
    static ScreenBitmap(r) {
        sdc := DllCall("GetDC", "ptr", 0, "ptr")
        mdc := DllCall("CreateCompatibleDC", "ptr", sdc, "ptr")
        hbm := DllCall("CreateCompatibleBitmap", "ptr", sdc, "int", r[3], "int", r[4], "ptr")
        old := DllCall("SelectObject", "ptr", mdc, "ptr", hbm, "ptr")
        DllCall("BitBlt", "ptr", mdc, "int", 0, "int", 0, "int", r[3], "int", r[4], "ptr", sdc, "int", r[1], "int", r[2], "uint", 0x40CC0020)
        DllCall("SelectObject", "ptr", mdc, "ptr", old)
        DllCall("DeleteDC", "ptr", mdc)
        DllCall("ReleaseDC", "ptr", 0, "ptr", sdc)
        return hbm
    }

    static SavePng(hbm, file) {
        static tok := 0
        if !tok {
            DllCall("LoadLibrary", "str", "gdiplus", "ptr")
            si := Buffer(24, 0), NumPut("uint", 1, si)
            DllCall("gdiplus\GdiplusStartup", "ptr*", &tok, "ptr", si, "ptr", 0)
        }
        pb := 0
        DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", hbm, "ptr", 0, "ptr*", &pb)
        if !pb
            return false
        id := Buffer(16)
        DllCall("ole32\CLSIDFromString", "str", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "ptr", id)
        st := DllCall("gdiplus\GdipSaveImageToFile", "ptr", pb, "str", file, "ptr", id, "ptr", 0)
        DllCall("gdiplus\GdipDisposeImage", "ptr", pb)
        return st = 0
    }

    static ReadStats(v := 0) {
        auto := this.AutoArea()
        this.LastRect := this.CaptureRect()
        scale := Integer(this.Ini("OCR", auto ? "SkalierungAuto" : "Skalierung", auto ? "2" : "3"))
        gray := this.Ini("OCR", "Graustufen", "1") = "1"
        inv := this.Ini("OCR", "Invertieren", "0") = "1"
        ; [Art, Vergrößerung, Glättung bzw. Graustufen, Invertieren]
        plan := [["roh", scale, gray, inv], ["hell", 2.5, 7, 0], ["hell", 2.25, 3, 0], ["hell", 2.75, 7, 0]
            , ["hell", 1.5, 7, 0], ["hell", 2, 3, 0], ["roh", 2, 1, 1], ["hell", 3, 7, 0]]
        ; die ersten beiden gehören zusammen: normal, sonst gleich aufgehellt
        tries := v = 0 ? [plan[1], plan[2]] : [plan[Mod(v, plan.Length - 1) + 2]]
        keep := "", keepText := ""
        for p in tries {
            s := p[2]
            try s := Min(s, (this.OcrLib().MaxImageDimension - 10) / Max(this.LastRect[3], this.LastRect[4]))
            text := ""
            try text := this.SectionText(p[1] = "hell" ? this.OcrBright(this.LastRect, s, p[3]) : this.OcrRect(this.LastRect, s, p[3], p[4]), true)
            if (this.StatKey(text, []) != "")
                return text
            if (text != "" || !IsObject(keep))
                keep := this.LastAnchor, keepText := text
        }
        this.LastAnchor := keep
        return keepText
    }

    ; Ausschnitt um die zuletzt gefundenen Abschnitte (nur der Tooltip)
    static TooltipRect() {
        r := this.LastRect
        if !IsObject(this.LastAnchor) || !this.AutoArea()
            return r
        x1 := Max(r[1], this.LastAnchor.x - 60), y1 := Max(r[2], this.LastAnchor.y - 15)
        x2 := Min(r[1] + r[3], x1 + 480), y2 := Min(r[2] + r[4], y1 + 480)
        return (x2 - x1 < 80 || y2 - y1 < 80) ? r : [Integer(x1), Integer(y1), Integer(x2 - x1), Integer(y2 - y1)]
    }

    ; Ist der erste gelesene Text kein eindeutiger Treffer, wird derselbe Tooltip
    ; mit anderen OCR-Einstellungen nachgelesen. Ergebnis: alle Lesungen.
    ; "Kein Treffer" stützt sich damit möglichst nie auf nur eine Lesung.
    static ReadMore(text, targets) {
        texts := [text]
        this.ReadMoreInto(texts, targets)
        ; nur eine einzige Lesung gelungen und kein Treffer -> Tooltip ist wohl verschwunden:
        ; neu anfahren und nochmal, damit nichts ungesehen weggerollt wird
        loop 2 {
            if (texts.Length >= 2 || this.StopReq || !IsObject(this.HoverAt) || this.Evaluate(texts, targets).ok)
                break
            this.Hover(this.HoverAt, A_Index)
            this.Pause(250)
            this.ReadMoreInto(texts, targets)
        }
        this.AddBoxes(texts, targets)
        return texts
    }

    static ReadMoreInto(texts, targets) {
        for v in [[2.5, 2, 7], [2.75, 2, 7], [2.25, 2, 3], [3, 1, 0], [4, 0, 0]] {
            if (this.StopReq || this.Evaluate(texts, targets).ok)
                break
            ; Maus wurde verschoben -> zurück aufs Item, sonst ist der Tooltip weg
            if (IsObject(this.HoverAt) && !this.AtPoint(this.HoverAt)) {
                this.Hover(this.HoverAt)
                this.Pause(250)
            }
            rect := this.TooltipRect()
            anchor := this.LastAnchor
            scale := v[1]
            try scale := Min(scale, (this.OcrLib().MaxImageDimension - 10) / Max(rect[3], rect[4]))
            try {
                t := this.SectionText(v[2] = 2 ? this.OcrBright(rect, scale, v[3]) : this.OcrRect(rect, scale, v[2], v[3]), true)
                if (this.StatKey(t, targets) != "")
                    texts.Push(t)
            }
            this.LastAnchor := anchor
        }
    }

    ; Zeilen sauber untereinander (nach Bildschirmhöhe sortiert). Sind in [Ziele]
    ; Abschnitte gesetzt (Standard "Awakened|Identification"), nur die Zeilen unter
    ; diesen Überschriften bis zur nächsten "[...]"-Überschrift. Jeder Abschnitt
    ; beginnt im Ergebnis mit einer Markierungszeile "§Name".
    static SectionText(res, onScreen := false) {
        this.LastAnchor := ""
        sects := this.Sects()
        all := []
        for ln in res.Lines {
            try br := ln.BoundingRect
            catch
                continue
            if (onScreen && this.OwnText(br))
                continue
            all.Push({t: ln.Text, x: br.x, y: br.y, w: br.w, h: br.h})
        }
        ; nach y sortieren (Einfügesortierung, wenige Zeilen)
        loop all.Length - 1 {
            i := A_Index + 1, cur := all[i], j := i - 1
            while (j >= 1 && all[j].y > cur.y) {
                all[j + 1] := all[j], j--
            }
            all[j + 1] := cur
        }
        if !sects.Length {
            out := ""
            for l in this.MergeRows(all)
                out .= l.t "`n"
            return out
        }
        out := "", slotY := []
        for sect in sects {
            anchor := ""
            for l in all
                if this.IsSect(l.t, sect) {
                    anchor := l
                    break
                }
            if (!IsObject(anchor) && InStr(sect, "Ident"))
                anchor := this.GuessIdent(all)
            if !IsObject(anchor)
                continue       ; Abschnitt nicht zu sehen
            if (!IsObject(this.LastAnchor) || anchor.y < this.LastAnchor.y)
                this.LastAnchor := anchor
            out .= "§" sect "`n"
            rows := [], tail := false
            ; Überschrift komplett gelesen -> Spalte beginnt genau dort; sonst großzügig
            tol := RegExMatch(anchor.t, "i)^\W?(Ef|Awak|Erwa)") ? 20 : 120
            for l in all {
                if (l.y <= anchor.y + 2)
                    continue
                if (l.x < anchor.x - tol || l.x > anchor.x + anchor.w + 400)
                    continue   ; andere Spalte (z.B. Enhance-Fenster daneben)
                if (!tail && l.x <= anchor.x + 40 && this.IsTail(l.t)) {       ; vor der Prüfung auf Überschriften: "[ Next Level Effect]" ist auch eine
                    tail := true
                    continue
                }
                if (!RegExMatch(l.t, "\d{6}") && this.IsHeader(l.t, sects)) {          ; "[ID:701038]" allein in einer Zeile ist keine
                    if (l.x <= anchor.x + 40)
                        break      ; nächste Überschrift in derselben Spalte -> Abschnitt zu Ende
                    continue       ; Überschrift im Tooltip daneben
                }
                ; darunter stehen "[ Next Level Effect]" (oft ohne "[" gelesen), die Seelenkraft und die Seelensteine
                ; ("Strength +70 / Strength +2%"): ab da zählen nur noch leere Slots, die stehen ganz unten
                if tail {
                    if this.IsEmptySlot(l.t)
                        rows.Push(l)
                    continue
                }
                if this.NoBonus(l.t)
                    continue
                rows.Push(l)
            }
            rows := this.OwnColumn(rows, anchor)
            ys := []
            for l in this.MergeRows(rows) {
                out .= l.t "`n"
                if this.IsEmptySlot(l.t)
                    ys.Push(l.y + l.h / 2)
            }
            if (ys.Length > slotY.Length)
                slotY := ys
        }
        if (out != "")
            out .= "§Slots=" this.CountSlots(slotY) "`n"
        return out
    }

    ; Nur Zeilen, die unter der Überschrift beginnen, von oben nach unten. Hat ein Item beides, steht links das Item mit
    ; [Awakened Bonuses] und rechts daneben [Effect of Identification]; ohne den Filter zählten die Stats der anderen
    ; Spalte mit (Cast Spd +2 und +8 = 10), bei der Identifikation auch Text aus Fenstern rechts daneben.
    ; Ein Teil derselben Zeile, der knapp rechts daneben beginnt (Wert getrennt gelesen), gehört dazu.
    ; Leere Slots beginnen hinter dem Slot-Symbol etwas weiter rechts.
    static OwnColumn(rows, anchor) {
        keep := [], rest := []
        for l in rows
            (l.x <= anchor.x + 40 || (l.x <= anchor.x + 70 && this.IsEmptySlot(l.t)) ? keep : rest).Push(l)
        loop {
            more := false, i := rest.Length
            while (i >= 1) {
                r := rest[i]
                for k in keep
                    if (Abs((r.y + r.h / 2) - (k.y + k.h / 2)) <= Max(r.h, k.h) / 2 && r.x >= k.x && r.x - (k.x + k.w) <= 40) {
                        keep.Push(r), rest.RemoveAt(i), more := true
                        break
                    }
                i--
            }
            if !more
                break
        }
        out := []
        for l in rows
            for k in keep
                if (k = l) {
                    out.Push(l)
                    break
                }
        return out
    }

    ; leerer Slot unten im Tooltip: "(Empty)", auch verlesen ("(Ernpty)", "(Envty)").
    ; Nicht mit ":" am Ende: "Overlord:" wird oft als "(Yerbrd:" gelesen (zählte als Slot, falscher Treffer)
    static IsEmptySlot(t) {
        return RegExMatch(t, "i)^[^\p{L}\d(]*\(\S{2,6}[^\s:]$") || RegExMatch(t, "i)\bE(m|rn|n|nv)pty\b")
            || RegExMatch(t, "i)^[^\p{L}\d]{0,4}Leer[^\p{L}\d]{0,3}$")
    }

    ; Anzahl der Slots aus den Höhen; eine übersehene Zeile dazwischen wird am
    ; doppelten Abstand erkannt. Mehr als 4 gibt es nicht. Die Slots stehen lückenlos ganz unten:
    ; ergäben die Abstände mehr als 4, gehört die oberste Zeile nicht dazu (verlesener Text darüber).
    static CountSlots(ys) {
        loop {
            if (ys.Length < 2)
                return ys.Length
            pitch := 100000
            loop ys.Length - 1
                pitch := Min(pitch, ys[A_Index + 1] - ys[A_Index])
            if (ys.Length < 3 || pitch <= 5 || Round((ys[ys.Length] - ys[1]) / pitch) + 1 <= 4)
                break
            ys := ys.Clone(), ys.RemoveAt(1)
        }
        n := ys.Length
        if (ys.Length >= 3 && pitch > 5)
            n := Max(n, Round((ys[ys.Length] - ys[1]) / pitch) + 1)
        return Min(n, Max(4, ys.Length))
    }

    ; ------------------------------------------------------------------ Slot-Kästchen
    ; Jeder Slot hat unten im Tooltip ein quadratisches Kästchen mit grauem Rahmen, lückenlos gestapelt.
    ; Die werden direkt im Bild gezählt - unabhängig von Sprache und Texterkennung, die gleichlautende
    ; Zeilen untereinander ("(Empty)", "(Leer)") gern verschluckt.

    ; Bildausschnitt als Bildpunkte {bm, bits, w, h}: im Hintergrund aus dem Fenster, sonst vom Bildschirm
    static Pixels(r) {
        if IsObject(this.Dev)
            return this.Dev.Grab(r)
        sdc := DllCall("GetDC", "ptr", 0, "ptr"), mdc := DllCall("CreateCompatibleDC", "ptr", sdc, "ptr")
        bi := Buffer(40, 0)
        NumPut("uint", 40, "int", r[3], "int", -r[4], "ushort", 1, "ushort", 32, bi)
        bm := DllCall("CreateDIBSection", "ptr", mdc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        old := DllCall("SelectObject", "ptr", mdc, "ptr", bm, "ptr")
        DllCall("BitBlt", "ptr", mdc, "int", 0, "int", 0, "int", r[3], "int", r[4], "ptr", sdc, "int", r[1], "int", r[2], "uint", 0x40CC0020)
        DllCall("GdiFlush")
        DllCall("SelectObject", "ptr", mdc, "ptr", old), DllCall("DeleteDC", "ptr", mdc), DllCall("ReleaseDC", "ptr", 0, "ptr", sdc)
        return {bm: bm, bits: bits, w: r[3], h: r[4]}
    }

    static PixelBounds() {
        return IsObject(this.Dev) ? [0, 0, this.Dev.CW, this.Dev.CH] : [SysGet(76), SysGet(77), SysGet(78), SysGet(79)]
    }

    ; Anzahl leerer Slot-Kästchen im zuletzt gelesenen Tooltip; 0 = sicher keine, -1 = nicht feststellbar
    static SlotBoxes() {
        a := this.LastAnchor
        if (!IsObject(a) || !IsObject(this.LastRect))
            return -1
        b := this.PixelBounds()
        left := RegExMatch(a.t, "i)^\W?(Ef|Awak|Erwa)") ? 30 : 140      ; Überschrift nur halb gelesen -> weiter links suchen
        x1 := Integer(Max(b[1], a.x - left)), x2 := Integer(Min(b[1] + b[3], a.x + 160))
        y1 := Integer(Max(b[2], a.y)), y2 := Integer(Min(b[2] + b[4], a.y + 480))
        if (x2 - x1 < 60 || y2 - y1 < 40)
            return -1
        g := this.Pixels([x1, y1, x2 - x1, y2 - y1])
        try return this.CountBoxes(g, Integer(a.x - x1))
        finally DllCall("DeleteObject", "ptr", g.bm)
    }

    ; ax = linker Rand des Textes im Ausschnitt
    static CountBoxes(g, ax) {
        w := g.w, h := g.h, bits := g.bits, best := 0, part := false
        Lum(x, y) => ((c := NumGet(bits, (y * w + x) * 4, "uint")) >> 16 & 255) * 0.3 + (c >> 8 & 255) * 0.59 + (c & 255) * 0.11
        Gray(x, y) {
            c := NumGet(bits, (y * w + x) * 4, "uint"), r := c >> 16 & 255, n := c >> 8 & 255, b := c & 255
            return r >= 45 && r <= 125 && Abs(r - n) <= 12 && Abs(n - b) <= 12
        }
        x := 2
        while (x <= Min(ax + 34, w - 14)) {
            y := 2
            while (y < h - 13) {
                if (Gray(x, y) && Gray(x, y + 5) && Gray(x, y + 11)) {
                    ya := y, yb := y + 11
                    while (ya > 0 && Gray(x, ya - 1))
                        ya--
                    while (yb < h - 1 && Gray(x, yb + 1))
                        yb++
                    best := Max(best, this.BoxGrid(Lum, Gray, x, ya, yb, w))
                    ; angefangener Rahmen auf dunklem Grund (sehr lange Linien sind der Rand des Tooltips selbst)
                    part := part || (yb - ya < 130 && Lum(x - 2, (ya + yb) // 2) < 45)
                    y := yb + 1
                } else
                    y += 5
            }
            x++
        }
        ; Reste eines Rahmens, aber kein vollständiger Stapel (z. B. unten verdeckt): nicht feststellbar
        return best ? best : part ? -1 : this.NoBoxes(Lum, ax, w, h)
    }

    ; Ist die senkrechte graue Linie (x, ya..yb) der linke Rand eines Stapels quadratischer Kästchen?
    ; Rückgabe = Anzahl der leeren (dunklen) Kästchen, 0 = kein Stapel
    static BoxGrid(Lum, Gray, x, ya, yb, w) {
        len := yb - ya + 1
        ; links davon muss durchgehend dunkler Tooltip-Hintergrund sein (sonst ist es irgendein anderer Rahmen)
        ref := Lum(x - 2, ya), good := 0, all := 0, yy := 1
        if (ref > 45)
            return 0
        while (yy < yb) {
            all++, good += Abs(Lum(x - 2, yy) - ref) <= 14
            yy += 3
        }
        if (good < all * 0.92)
            return 0
        loop 37 {
            s := A_Index + 11                       ; Kantenlänge 12 bis 48 (im Spiel 20)
            n := Round(len / s)
            if (n < 1 || n > 8 || Abs(len - n * s) > 1 || x + s - 1 >= w)
                continue
            xr := x + s - 1, ok := true
            loop 5
                ok := ok && Gray(xr, Min(yb, ya + (len * A_Index) // 6))
            k := 0
            while (ok && k <= n) {
                yl := k = n ? yb : Min(yb, ya + k * s)
                loop 4
                    ok := ok && Gray(x + (s * A_Index) // 5, yl)
                k++
            }
            if !ok
                continue
            empty := 0
            loop n {
                y0 := ya + (A_Index - 1) * s, sum := 0
                for f in [[0.3, 0.3], [0.7, 0.3], [0.5, 0.5], [0.3, 0.7], [0.7, 0.7]]
                    sum += Lum(x + Integer(s * f[1]), Min(yb, y0 + Integer(s * f[2])))
                empty += sum / 5 < 45
            }
            return empty
        }
        return 0
    }

    ; Kein Kästchen gefunden: Ist das untere Ende des Tooltips zu sehen und steht direkt darüber Text?
    ; Dann hat das Item wirklich keine Slots (0). Sonst -1 = nicht feststellbar.
    static NoBoxes(Lum, ax, w, h) {
        cx := Max(0, ax - 2)
        ref := Lum(cx, 8), ye := 0, y := 8
        if (ref > 45)
            return -1
        while (y < h) {
            if (Abs(Lum(cx, y) - ref) > 12) {
                ye := y
                break
            }
            y++
        }
        if (ye < 30)
            return -1
        hit := 0
        loop 10
            hit += Abs(Lum(Min(w - 1, ax + A_Index * 13), ye) - ref) > 12
        if (hit < 9)
            return -1
        y := ye - 2
        while (y > 8) {
            x := ax
            while (x < Min(w, ax + 140)) {
                if (Lum(x, y) > 75)
                    return ye - y < 26 ? 0 : -1
                x += 2
            }
            y--
        }
        return -1
    }

    ; gezählte Kästchen zur ersten Lesung schreiben (nur wenn Slots ein Ziel sind)
    static AddBoxes(texts, targets) {
        need := false
        for t in targets
            need := need || this.IsSlotTarget(t)
        if (!need || !texts.Length || InStr(texts[1], "§Awak") || RegExMatch(texts[1], "§Kasten="))
            return
        n := -1
        loop 3 {
            try n := Max(n, this.SlotBoxes())
            if (n >= 1 || this.StopReq)
                break
            this.Pause(120)
        }
        if (n >= 0)
            texts[1] := RTrim(texts[1], "`n") "`n§Kasten=" n "`n"
    }

    ; Ziel "Slots >= 4" (leere Slots) statt eines Stat-Namens?
    static IsSlotTarget(t) {
        return IsObject(t.stat) && t.stat.en = "Slots"
    }

    ; Leere Slots beurteilen. Am sichersten sind die im Bild gezählten Kästchen (§Kasten). Ohne sie
    ; gilt: Die OCR übersieht Slots, erfindet aber keine -> die höchste Zahl aller Lesungen zählt.
    ; "Zu wenig" gilt dann nur, wenn zwei Lesungen sie bestätigen oder drei weit unter dem Ziel liegen
    ; (bei 65 echten 4-Slot-Würfen lag nie mehr als eine Lesung bei 2 oder weniger).
    static JudgeSlots(texts, t) {
        top := -1, agree := 0, box := -1, far := 0
        for text in texts {
            if RegExMatch(text, "§Kasten=(\d+)", &m)
                box := Max(box, Integer(m[1]))
            if RegExMatch(text, "§Slots=(\d+)", &m) {
                n := Integer(m[1])
                far += n <= t.val - 2
                if (n > top)
                    top := n, agree := 1
                else if (n = top)
                    agree++
            }
        }
        Cmp(v) => this.Fits(v, t)
        if (box >= 1 && box >= top)
            return {state: Cmp(box) ? "hit" : "miss", show: String(box)}
        if (top < 1)
            return {state: "unsure", show: box = 0 ? "keine (das Item zeigt keine Slots)" : "unlesbar"}
        ok := Cmp(top)
        sure := agree >= 2 || (t.op = ">=" && (ok || far >= 3))
        return {state: !sure ? "unsure" : ok ? "hit" : "miss", show: String(top)}
    }

    ; Überschrift "[Effect of Identification]" nicht gelesen? Dann an den Werten erkennen:
    ; Nur dort stehen mehrere bekannte Stats mit Nachkommastelle untereinander
    ; ("P. Def +117.8"). Oben im Tooltip sind es ganze Zahlen, Prozente oder Aufzählungen.
    static GuessIdent(all) {
        hits := []
        for l in all
            if (RegExMatch(l.t, "\d[.,]\d") && this.IsStatLine(l.t))
                hits.Push(l)
        for a in hits {
            same := 0
            for b in hits
                same += (Abs(a.x - b.x) < 25 && b.y >= a.y && b.y - a.y < 250)
            if (same < 2)
                continue
            ; direkt darüber weitere Stats, deren Komma nur nicht erkannt wurde ("P. Def +113B")?
            top := a, i := all.Length
            while (i >= 1) {
                l := all[i], i--
                if (l.y < top.y && top.y - l.y <= 26 && Abs(l.x - a.x) < 25) {
                    ; "+30" hat nie ein Komma gehabt (Enhance-/Erweckungs-Wert) -> dort ist Schluss
                    if (!this.IsStatLine(l.t) || !RegExMatch(l.t, "\d{3}|\d[BSg]\s*$|\d[.,]\d"))
                        break
                    top := l
                }
            }
            return {t: "[Effect of Identification]", x: a.x, y: top.y - 5, w: 150, h: a.h}
        }
        return ""
    }

    ; einzelner bekannter Stat mit Zahl (keine Aufzählung, kein Prozentwert)
    static IsStatLine(t) {
        if (!RegExMatch(t, "\d") || InStr(t, "%") || RegExMatch(t, "\p{L},\s"))
            return false
        for s in this.Stats()
            if (s.en != "Slots")
                for n in s.names
                    if (StrLen(n) <= 2 ? RegExMatch(t, "i)^\W*(?:\p{L}{2,3}\s)?" n "\s*[+]\s?\d") : this.FindName(t, n, true))
                        return true
        return false
    }

    ; Zahlen einer Lesung als Ziffernfolgen ("+117.8" -> 1178), Lesefehler angeglichen
    static Nums(text) {
        out := Map()
        for line in StrSplit(text, "`n", "`r") {
            if (SubStr(line, 1, 1) = "§" || this.IsEmptySlot(line))
                continue
            rest := SubStr(line, StrLen(this.LinePrefix(line)) + 1)
            rest := StrReplace(StrReplace(StrReplace(StrReplace(rest, "B", "8", true), "S", "5", true), "g", "9", true), "O", "0", true)
            d := RegExReplace(rest, "\D")
            if (StrLen(d) >= 2)
                out[d] := true
        }
        return out
    }

    ; Zeigen beide Lesungen denselben Wurf? Verglichen werden die Zahlen, nicht der Text:
    ; derselbe Tooltip wird je nach OCR-Einstellung verschieden geschrieben gelesen.
    static SameTip(a, b) {
        na := this.Nums(a), nb := this.Nums(b), common := 0, strong := 0, onlyA := 0, onlyB := 0
        if (!na.Count || !nb.Count)
            return false
        for d in na
            if nb.Has(d)
                common++, strong += (StrLen(d) >= 3)
            else
                onlyA += (StrLen(d) >= 3)
        for d in nb
            if !na.Has(d)
                onlyB += (StrLen(d) >= 3)
        small := Min(na.Count, nb.Count)
        if (small < 2)
            return common = small && na.Count = nb.Count
        ; Erweckung: wenige, oft runde Zahlen -> fast alle müssen übereinstimmen
        if InStr(a, "§Awak")
            return common * 4 >= small * 3
        ; mindestens eine lange Zahl (P. Def, M. Def ...) muss dabei sein: kurze wie "+7.8" gleichen sich zufällig
        ; haben beide eigene lange Zahlen, widersprechen sie sich -> dann müssen zwei übereinstimmen
        if (onlyA && onlyB)
            return strong >= 2
        return strong >= 2 || (common * 2 >= small && (strong ? common >= 2 : common >= 4))
    }

    ; stimmt die Lesung mit irgendeiner Lesung des vorigen Wurfs überein?
    static SameAny(text, list) {
        for t in list
            if this.SameTip(text, t)
                return true
        return false
    }

    ; Bruchstücke derselben Zeile ("Critical Power" + "+10.7") wieder verbinden
    static MergeRows(list) {
        rows := []
        for l in list {
            if rows.Length {
                p := rows[rows.Length]
                if (Abs((l.y + l.h / 2) - (p.y + p.h / 2)) < Min(l.h, p.h) * 0.6) {
                    left := l.x < p.x ? l : p, right := l.x < p.x ? p : l
                    gap := right.x - (left.x + left.w)
                    if (gap > -5 && gap < 60) {
                        rows[rows.Length] := {t: left.t " " right.t, x: left.x, y: Min(l.y, p.y),
                            w: right.x + right.w - left.x, h: Max(l.h, p.h)}
                        continue
                    }
                }
            }
            rows.Push(l)
        }
        return rows
    }

    ; gehört diese Zeile zur Überschrift des Abschnitts? (auch "[Eff«t of ..." erkennen)
    static IsSect(t, sect) {
        if this.FindName(t, sect)
            return true
        ; deutscher Client: "[Effekt der Identifizierung]" / "Erwachte Fähigkeiten:"
        if (this.FindName(t, sect = "Identification" ? "Identifizierung" : "Erwachte Fähigkeiten") && !RegExMatch(t, "\d"))
            return true
        return sect = "Identification" && RegExMatch(t, "i)^\W?E[ft]f\S{1,4}(\s|$)")
    }

    ; Überschriftszeile? ("[...]" oder einer der Abschnittsnamen)
    static IsHeader(t, sects) {
        if (SubStr(LTrim(t), 1, 1) = "[")
            return true
        ; immer beide Überschriften prüfen, auch wenn nur ein Abschnitt ausgewertet wird
        for sct in ["Awakened", "Identification", sects*]
            if this.IsSect(t, sct)
                return true
        return false
    }

    ; Unterer Teil des Tooltips: "[ Next Level Effect]" ("Next Level Effect]", "I [ Next Level EffectJ"),
    ; "Current Soul Power: 36%" ("Current Soul 3696"), deutsch "[Nächster Level Effekt]", "Aktuelle Seelenkraft"
    static IsTail(t) {
        return RegExMatch(t, "i)Level\W{0,3}Eff|Next\W{0,3}Lev|Current\W{0,3}Soul|Soul\W{0,3}Pow|Seelenkraft|N.chste[rn]?\W{0,3}(Level|Stufe)")
    }

    ; Zeilen, die nie Erweckung oder Identifikation sind: Grundwert mit Verbesserung ("P. Atk. 14203 (+10577)")
    ; und Seelensteine mit zwei Werten ("Critical Power +17.7 / Critical Rate +5.5")
    static NoBonus(t) {
        return RegExMatch(t, "\(\s*\+\s*\d[\d.,]*\s*\)\s*$") || RegExMatch(t, "\+.*/.*\+")
    }

    ; Text ohne Leerzeichen/Zeilenumbrüche – zum Vergleichen, ob sich etwas geändert hat
    static Norm(text) {
        return RegExReplace(text, "\s+")
    }

    ; nur die Zeilen, die nach Stats aussehen (Ziel-Name oder "+Zahl"),
    ; damit z.B. Chat-Zeilen die Änderungs-Erkennung nicht stören
    static StatKey(text, targets) {
        key := "", rows := 0, found := false
        for line in StrSplit(text, "`n", "`r") {
            if (SubStr(line, 1, 1) = "§")
                continue
            hit := RegExMatch(line, "[+-]\s?\d")
            for t in (this.IsEmptySlot(line) ? [] : targets)
                if this.StatPos(line, t)
                    hit := found := true
            if hit
                key .= this.Norm(line) "|", rows += !RegExMatch(line, "^\W*\d")
        }
        ; eine echte Lesung hat mehrere Stat-Zeilen; "+1 Skill" allein zählt nicht
        ; (die Erweckung kann aber aus einer einzigen Zeile bestehen)
        minRows := InStr(text, "§Awak") && !InStr(text, "§Ident") ? 1 : 2
        return (rows >= minRows || found) ? key : ""
    }

    ; Suchmuster für einen Stat-Namen, tolerant gegenüber Punkten/Leerzeichen
    ; ("Crit.Power" findet auch "Crit. Power", "Crit Power", "CritPower")
    static NameRegex(n) {
        static cache := Map()
        if cache.Has(n)
            return cache[n]
        chars := RegExReplace(n, "[^\p{L}\p{N}]")
        rx := ""
        loop parse chars
            rx .= (rx = "" ? "" : "[\s.:_\-]*") A_LoopField
        return cache[n] := "i)" rx
    }

    ; Sucht den Stat-Namen in der Zeile und gibt die Position dahinter zurück (0 = nein).
    ; Verzeiht typische Lesefehler: "Critical Pülver", "Critical Po,ver", "IVisdam".
    ; word = true: Name muss als ganzes Wort dastehen ("INT" nicht in "Interrupt")
    static FindName(line, name, word := false) {
        rx := this.NameRegex(name)
        if RegExMatch(line, word ? "i)(?<!\p{L})" SubStr(rx, 3) "(?!\p{L})" : rx, &m)
            return m.Pos + m.Len
        ; alles vor der Zahl ("P0'ver" darf selbst eine Ziffer enthalten)
        prefix := this.LinePrefix(line)
        want := this.Fold(name)
        if (StrLen(want) < 4)
            return 0
        maxDist := StrLen(want) >= 12 ? 2 : StrLen(want) >= 6 ? 1 : 0
        ; "P. Ignore" und "M. Ignore" unterscheiden sich nur im ersten Buchstaben
        initial := RegExMatch(name, "^\s*(\p{L})[\s.]", &mi) ? this.Fold(mi[1]) : ""
        pos := 1
        while RegExMatch(prefix, "\S+", &w, pos) {
            part := this.Fold(SubStr(prefix, w.Pos))
            if ((initial = "" || SubStr(part, 1, 1) = initial)
                && Abs(StrLen(part) - StrLen(want)) <= maxDist && this.Dist(part, want) <= maxDist)
                return StrLen(prefix) + 1
            pos := w.Pos + w.Len
        }
        return 0
    }

    ; Buchstaben zusammenfassen, die die OCR verwechselt (lv/,v/vv = w, o/ö/ü = a ...)
    static Fold(s) {
        s := StrLower(s)
        s := RegExReplace(s, "lv|vv|iv|[,;]\s?v", "w")
        s := RegExReplace(s, "[oöüóòäà0]", "a")
        return RegExReplace(s, "[^\p{L}]")
    }

    ; Anzahl abweichender Buchstaben (Levenshtein)
    static Dist(a, b) {
        la := StrLen(a), lb := StrLen(b), prev := []
        loop lb + 1
            prev.Push(A_Index - 1)
        loop la {
            i := A_Index, cur := [i]
            loop lb {
                cost := SubStr(a, i, 1) == SubStr(b, A_Index, 1) ? 0 : 1
                cur.Push(Min(prev[A_Index + 1] + 1, cur[A_Index] + 1, prev[A_Index] + cost))
            }
            prev := cur
        }
        return prev[lb + 1]
    }

    ; Zahl hinter dem Stat-Namen deuten. vals = alle möglichen Werte, clean = eindeutig.
    ; Typische Lesefehler: Punkt verschluckt ("+34" = +3.4), Plus als 1 ("16.2" = +6.2).
    ; Leeres vals = Zahl nicht lesbar. intOk = Abschnitt hat echte ganze Zahlen (Awakened).
    ; maxVal = feste Obergrenze, range = üblicher Bereich [min, max]
    static ParseNumber(rest, intOk, maxVal := "", range := "") {
        ; ".8" wird oft als B und ".5" als S gelesen ("+189B" = +189.8, "+119.g" = +119.9)
        guess := false
        if (!intOk && RegExMatch(rest, "(\d)([.,]?)([BSg])(?=\s|$)", &q) && (q[3] != "g" || q[2] != "")) {
            rest := SubStr(rest, 1, q.Pos) "." (q[3] = "B" ? 8 : q[3] = "S" ? 5 : 9) SubStr(rest, q.Pos + q.Len)
            guess := true
        }
        if !RegExMatch(rest, "^[\s.:•·*]*([+-]?)\s?(\d+)([.,]\d+)?(.*)$", &m)
            return {vals: [], clean: false, show: "unlesbar"}
        if !RegExMatch(m[4], "^\s*%?(\s+[^\d\s+].*)?\s*$")
            return {vals: [], clean: false, show: "unlesbar (" Trim(rest) ")"}
        sign := m[1] = "-" ? -1 : 1
        raws := [m[2]]
        ; das Plus wird manchmal als 1 oder 8 gelesen ("86,5" = +6.5)
        if (m[1] = "" && InStr("18", SubStr(m[2], 1, 1)) && StrLen(m[2]) > 1)
            raws.Push(SubStr(m[2], 2))
        vals := []
        for s in raws {
            vals.Push(sign * Number(s StrReplace(m[3], ",", ".")))
            if (m[3] = "" && !intOk && StrLen(s) > 1)
                vals.Push(sign * Number(SubStr(s, 1, -1) "." SubStr(s, -1)))
        }
        clean := m[1] != "" && vals.Length = 1 && !guess
        all := vals.Length
        ; unmögliche Deutungen streichen ("16.2" kann bei Maximum 11 nur +6.2 sein)
        if (maxVal != "") {
            ok := []
            for v in vals
                if (v <= maxVal)
                    ok.Push(v)
            if !ok.Length
                return {vals: [], clean: false, show: "unmöglich (" m[1] m[2] m[3] ")"}
            vals := ok
        }
        ; üblicher Bereich: nur aussortieren, wenn eine Deutung hineinpasst ("+11" = 11, nicht 1.1)
        if IsObject(range) {
            ok := []
            for v in vals
                if (v >= range[1] - 0.05 && v <= range[2] + 0.05)
                    ok.Push(v)
            if ok.Length
                vals := ok
        }
        show := m[1] m[2] m[3] (clean ? "" : "?")
        ; angezeigt wird, was es wirklich sein kann: "+94" bei Maximum 11 -> "+9.4"
        if (vals.Length < all) {
            show := ""
            for v in vals
                show .= (show = "" ? "" : " oder ") (v < 0 ? "" : "+") Format("{:g}", v)
            show .= vals.Length > 1 ? "?" : ""
        }
        return {vals: vals, clean: clean, show: show}
    }

    ; Ein Ziel in einer Lesung: state = hit / miss / unsure / none
    ; Bei der Erweckung ([Awakened Bonus]) kann ein Stat mehrmals vorkommen (Wisdom +32, Wisdom +38): dort zählt die Summe.
    ; all = alle Lesungen desselben Tooltips (für die Prüfung halb gelesener Namen)
    static Judge(text, t, all := "") {
        static rank := Map("none", 0, "miss", 1, "unsure", 2, "hit", 3)
        cur := "", best := {state: "none", clean: false, show: "?"}, sums := Map()
        for line in StrSplit(text, "`n", "`r") {
            if (SubStr(line, 1, 1) = "§") {
                cur := SubStr(line, 2)
                continue
            }
            if this.IsEmptySlot(line)
                continue
            if (t.sect != "" && (cur = "" || (!InStr(cur, t.sect) && !InStr(t.sect, cur))))
                continue
            if (p := this.StatPos(line, t)) {
                num := this.ParseNumber(SubStr(line, p), InStr(cur, "Awak"), this.HardMax(t.stat, cur), this.StatRange(t.stat, cur))
                if InStr(cur, "Awak") {                  ; Erweckung: erst sammeln, dann zusammenzählen
                    o := this.SumOf(sums, cur), o.full.Push(num), o.seq.Push(num.vals)
                    continue
                }
                yes := 0
                for v in num.vals
                    yes += this.Fits(v, t)
                st := !num.vals.Length ? "unsure" : yes = num.vals.Length ? "hit" : yes ? "unsure" : "miss"
                ; kommt der Stat in zwei Abschnitten vor, zählt der beste
                if (rank[st] > rank[best.state])
                    best := {state: st, clean: num.clean, show: num.show}
            } else if (InStr(cur, "Awak") && IsObject(pn := this.PartNum(line, t, IsObject(all) ? all : [text], cur)))
                o := this.SumOf(sums, cur), o.part.Push(pn), o.seq.Push(pn.num.vals)     ; nur der Anfang des Namens lesbar ("Critical +16")
        }
        for sct, s in sums {
            j := this.JudgeSum(s.full, t, s.part)
            j.seq := s.seq, j.parts := s.part.Length
            if (rank[j.state] > rank[best.state])
                best := j
        }
        return best
    }

    static SumOf(sums, sect) => sums.Has(sect) ? sums[sect] : (sums[sect] := {full: [], part: [], seq: []})

    ; Mehrere Zeilen eines Stats (+17 +13 +16): fehlt einer Lesung eine Zeile oder ist ein Name nur halb lesbar, reicht
    ; ihre Summe nicht - der Treffer galt dann als unklar. Zeigen mindestens zwei Lesungen dieselben Zeilen vollständig und
    ; reichen sie, zählen die Lesungen nicht mit, deren Zeilen in derselben Reihenfolge darin enthalten sind.
    ; Betrifft nur Lesungen, die ohnehin angehalten hätten: aus "unklar" kann nur ein Treffer werden, nie "weiter".
    static DropShort(js) {
        full := ""
        for a in js {
            if !(a.state = "hit" && a.clean && a.HasOwnProp("seq") && a.seq.Length > 1 && !a.parts)
                continue
            n := 0
            for b in js
                n += b.state = "hit" && b.HasOwnProp("seq") && !b.parts && b.seq.Length = a.seq.Length && this.SeqIn(b.seq, a.seq)
            if (n >= 2 && (!IsObject(full) || a.seq.Length > full.Length))
                full := a.seq
        }
        if IsObject(full)
            for a in js
                if (a.state != "hit" && a.HasOwnProp("seq") && this.SeqIn(a.seq, full))
                    a.state := "none", a.clean := false
    }

    ; Stehen die Zeilen a (je Zeile die möglichen Werte) in derselben Reihenfolge auch in b?
    static SeqIn(a, b) {
        k := 0
        for x in a {
            found := false
            while (!found && ++k <= b.Length)
                for v in x
                    for w in b[k]
                        found := found || v = w
            if !found
                return false
        }
        return true
    }

    ; Zeile, in der nur der Anfang des Namens zu lesen ist und die dieses Ziel sein könnte -> {word, num}, sonst "".
    ; Steht dieselbe Zahl in irgendeiner Lesung bei einem bekannten anderen Stat mit gleichem Anfang, ist es der.
    static PartNum(line, t, texts, cur) {
        if !RegExMatch(line, "^\W*(\p{L}{4,})\b.*?([+-]?\s?\d.*)$", &m)
            if !RegExMatch(line, "^\W*([PM])\.?\s*([+-]\s?\d.*)$", &m)
                return ""
        for n in t.names {
            if !this.SameStart(m[1], n)
                continue
            if this.OtherStat(texts, m[1], t, m[2])
                return ""
            num := this.ParseNumber(m[2], InStr(cur, "Awak"), this.HardMax(t.stat, cur), this.StatRange(t.stat, cur))
            return num.vals.Length ? {word: m[1], num: num} : ""
        }
        return ""
    }

    ; Summe der Zeilen eines Stats im Abschnitt Awakened, in EINER Lesung (so zählt keine Zeile doppelt).
    ; Eine Zeile kann mehrere Deutungen haben ("18" ohne Plus = 18 oder 8): geprüft werden alle möglichen Summen.
    ; Eine unlesbare Zeile kann nur dazukommen (Boni sind positiv). parts = Zeilen mit nur halb gelesenem Namen:
    ; reicht es ohne sie nicht, mit ihnen aber schon, ist es unklar (anhalten statt ein gutes Item wegzurollen).
    ; Anzeige "+70 (+32 +38)": vorne die Summe, damit sie auch als erste Zahl gelesen wird.
    static JudgeSum(nums, t, parts := "") {
        r := this.SumState(nums, t, &tot)
        if !(IsObject(parts) && parts.Length && (r.state = "miss" || r.state = "none"))
            return r
        n0 := tot.Length, all := tot.Clone()
        for p in parts {
            n := all.Length
            loop n {
                s := all[A_Index]
                for v in p.num.vals
                    if (all.Length < 256)
                        all.Push(Round(s + v, 4))
            }
        }
        loop all.Length - n0 {
            if !this.Fits(all[n0 + A_Index], t)
                continue
            words := ""
            for p in parts
                words .= (words = "" ? "" : " und ") p.word " " RTrim(p.num.show, "?")
            return {state: "unsure", clean: false, show: (nums.Length ? r.show " und " : "") words "?"}
        }
        return r
    }

    ; Wertung der vollständig gelesenen Zeilen; tot = alle möglichen Summen
    static SumState(nums, t, &tot) {
        tot := [0]
        if !nums.Length
            return {state: "none", clean: false, show: "?"}
        if (nums.Length = 1) {
            num := nums[1], yes := 0
            for v in num.vals
                yes += this.Fits(v, t)
            if num.vals.Length
                tot := num.vals.Clone()
            return {state: !num.vals.Length ? "unsure" : yes = num.vals.Length ? "hit" : yes ? "unsure" : "miss",
                clean: num.clean, show: num.show}
        }
        clean := true, blank := false, parts := ""
        for num in nums {
            if !num.vals.Length {
                blank := true, parts .= " +?"
                continue
            }
            parts .= " " (InStr("+-", SubStr(num.show, 1, 1)) ? "" : "+") num.show
            clean := clean && num.clean
            nxt := [], seen := Map()
            for s in tot
                for v in num.vals {
                    x := Round(s + v, 4), k := Format("{:g}", x)
                    if (!seen.Has(k) && nxt.Length < 64)
                        seen[k] := 1, nxt.Push(x)
                }
            tot := nxt
        }
        yes := 0, lo := "", hi := ""
        for s in tot
            yes += this.Fits(s, t), lo := lo = "" ? s : Min(lo, s), hi := hi = "" ? s : Max(hi, s)
        n := tot.Length
        state := blank ? (t.op = ">=" && yes = n ? "hit" : "unsure") : yes = n ? "hit" : yes ? "unsure" : "miss"
        sure := clean && !blank && n = 1
        show := "+" Format("{:g}", lo) (n = 1 ? "" : (n = 2 ? " oder +" : " bis +") Format("{:g}", hi)) (sure ? "" : "?") " (" Trim(parts) ")"
        return {state: state, clean: clean && !blank, show: show}
    }

    ; Nur der Anfang des Namens ist lesbar ("Critical +8.3", "Critical mver +8.3", "M. +158.5").
    ; Könnte das Ziel sein -> Wert prüfen und im Zweifel anhalten. Steht dieselbe Zahl in
    ; irgendeiner Lesung bei einem bekannten anderen Stat mit gleichem Anfang, ist es der.
    static JudgePartial(texts, t) {
        for text in texts {
            cur := ""
            for line in StrSplit(text, "`n", "`r") {
                if (SubStr(line, 1, 1) = "§") {
                    cur := SubStr(line, 2)
                    continue
                }
                if (t.sect != "" && (cur = "" || (!InStr(cur, t.sect) && !InStr(t.sect, cur))))
                    continue
                if !RegExMatch(line, "^\W*(\p{L}{4,})\b.*?([+-]?\s?\d.*)$", &m)
                    if !RegExMatch(line, "^\W*([PM])\.?\s*([+-]\s?\d.*)$", &m)
                        continue
                for n in t.names {
                    if !this.SameStart(m[1], n)
                        continue
                    if (this.StatPos(line, t) || this.OtherStat(texts, m[1], t, m[2]))
                        continue
                    if t.HasOwnProp("wpn") {          ; Waffe: nur Werte, die in den Bereich dieser Zeile passen
                        if (!IsObject(t.wpn.own) || (InStr(m[2], "%") > 0) != t.wpn.pct)
                            continue
                        num := this.Narrow(this.ParseNumber(this.NumFix(m[2]), false), [t.wpn.own])
                        for v in num.vals
                            if (this.InSpan(v, t.wpn.own) && this.Fits(v, t))
                                return {state: "unsure", show: m[1] " " RTrim(num.show, "?") "?"}
                        continue
                    }
                    num := this.ParseNumber(m[2], InStr(cur, "Awak"), this.HardMax(t.stat, cur), this.StatRange(t.stat, cur))
                    for v in num.vals
                        if this.Fits(v, t)
                            return {state: "unsure", show: m[1] " " RTrim(num.show, "?") "?"}
                }
            }
        }
        return ""
    }

    ; beginnt der (mehrteilige) Stat-Name mit diesem Wort bzw. Buchstaben?
    static SameStart(word, name) {
        if (StrLen(word) = 1)
            return RegExMatch(name, "i)^\s*" word "\.")
        return RegExMatch(name, "^\s*(\p{L}{4,})[\s.]+\p{L}{3,}", &w)
            && this.Dist(this.Fold(word), this.Fold(w[1])) <= 1
    }

    static OtherStat(texts, word, t, num) {
        digits := RegExReplace(num, "\D")
        for text in texts
            for line in StrSplit(text, "`n", "`r") {
                if (RegExReplace(SubStr(line, StrLen(this.LinePrefix(line)) + 1), "\D") != digits)
                    continue
                for s in this.Stats() {
                    if (s = t.stat)
                        continue
                    for n in s.names
                        if (this.SameStart(word, n) && this.StatPos(line, {names: s.names, stat: s}))
                            return true
                }
            }
        return false
    }

    ; texts: eine Lesung oder mehrere Lesungen desselben Tooltips.
    ; ok = Ziel sicher erreicht, unsure = nicht sicher entscheidbar -> nicht weiterrollen!
    static Evaluate(texts, targets) {
        if !(texts is Array)
            texts := [texts]
        hits := 0, open := 0, optional := 0, mustMiss := 0, mustOpen := 0, allNone := true, summary := "", detail := "", goals := [], states := []
        for t in targets {
            cnt := Map("hit", 0, "miss", 0, "unsure", 0, "none", 0)
            cln := Map("hit", 0, "miss", 0, "unsure", 0, "none", 0)
            show := "", cshow := "", blank := ""
            slot := IsObject(t.skills) ? this.JudgeSkill(texts, t) : this.IsSlotTarget(t) ? this.JudgeSlots(texts, t) : ""
            js := []
            if !IsObject(slot)
                for text in texts
                    js.Push(t.HasOwnProp("wpn") ? this.JudgeWpn(text, t, texts) : this.Judge(text, t, texts))
            this.DropShort(js)
            for j in js {
                ; Name da, Zahl unlesbar: zählt nur, wenn keine andere Lesung eine Zahl hat
                if (j.state = "unsure" && InStr(j.show, "unlesbar") = 1) {
                    blank := j.show
                    continue
                }
                cnt[j.state]++
                if j.clean {
                    cln[j.state]++
                    if !InStr("/" cshow "/", "/" j.show "/")
                        cshow .= (cshow = "" ? "" : "/") j.show
                } else if (j.state != "none" && !InStr("/" show "/", "/" j.show "/"))
                    show .= (show = "" ? "" : "/") j.show
            }
            if (blank != "" && !(cnt["hit"] + cnt["miss"] + cnt["unsure"]))
                cnt["unsure"]++, show := blank
            use := (cln["hit"] + cln["miss"]) ? cln : cnt     ; eindeutige Lesungen gehen vor
            state := (use["unsure"] || (use["hit"] && use["miss"])) ? "unsure"
                : use["hit"] ? "hit" : use["miss"] ? "miss" : "none"
            if IsObject(slot)
                state := slot.state, cshow := slot.show
            if (!IsObject(slot) && state = "none" && IsObject(pt := this.JudgePartial(texts, t)))
                state := pt.state, show := pt.show
            if (state != "none")
                allNone := false
            states.Push(state)
            shown := cshow != "" ? cshow : show != "" ? show : "?"
            goals.Push({t: t, state: state, show: shown, skip: false})
            if (IsObject(t.skills) && t.skills.Length > 1)
                shown .= " (" t.skills.Length " möglich)"
            label := (t.must ? "!" : "") (this.Grp(t) != "" ? t.grp ": " : "") (t.sect != "" ? t.sect ": " : "") (t.HasOwnProp("label") ? t.label : t.names[1])
            summary .= label "=" shown "  "
            detail .= label ": " (state = "none" ? "nicht gefunden" : shown)
                . "   (Ziel " this.GoalText(t) ")   " (state = "hit" ? "OK" : state = "unsure" ? "UNKLAR" : "--") "`n"
        }
        ; Gruppen („eine davon“) zählen wie ein Ziel
        units := this.Units(targets)
        for u in units {
            state := this.UnitState(u, states, &win)
            if u.must
                mustMiss += (state = "miss"), mustOpen += (state = "unsure")
            else
                optional++, hits += (state = "hit"), open += (state = "unsure")
            if (state != "miss")             ; Gruppe erfüllt oder offen: die übrigen Teile interessieren nicht mehr
                for k, p in u.parts
                    for i in p
                        goals[i].skip := k != win
        }
        need := (this.Ini("Ziele", "Modus", "alle") = "mindestens")
            ? Min(optional, Integer(this.Ini("Ziele", "MindestTreffer", "1"))) : optional
        ok := !mustMiss && !mustOpen && hits >= need
        return {ok: ok, unsure: !ok && !mustMiss && hits + open >= need, allNone: allNone,
            summary: Trim(summary), detail: detail, goals: goals, need: need}
    }

    ; ------------------------------------------------------------------ Log im Programm
    ; eine Zeile fürs Log-Feld (Callback OnLog), z. B. "[0019] Nur 3 Slots, brauche 4 | Tooltip nach 1066 ms, 2x gehovert"
    static Say(txt, no := 0) {
        if this.OnLog
            try this.OnLog.Call((no ? Format("[{:04}] ", no) : "") txt)
    }

    ; "Tooltip nach 1066 ms, 2x gehovert" (Zeit seit dem Klick auf Enhance)
    static TipInfo() {
        return " | Tooltip nach " this.TipMs " ms, " this.HoverCnt "x gehovert"
    }

    static GoalName(t) {
        if IsObject(t.skills)
            return "Skill"
        if t.HasOwnProp("label")
            return t.label
        return (t.sect != "" ? t.sect ": " : "") (IsObject(t.stat) ? t.stat.en : t.names[1])
    }

    ; "Critical Power 9 bis 11", "Slots ab 4" - für die Startzeile
    static GoalShort(t) {
        if IsObject(t.skills)
            return "Skill " this.List(t.skills, " / ")
        n := this.GoalName(t), v := Format("{:g}", t.val)
        return (t.must ? "!" : "") n (t.op = "bis" ? " " this.GoalText(t) : t.op = ">=" ? " ab " v : t.op = "<=" ? " bis " v : " genau " v)
    }

    static List(arr, sep) {
        out := ""
        for v in arr
            out .= (A_Index = 1 ? "" : sep) v
        return out
    }

    ; "brauche 4", "brauche 9 bis 11", ...
    static Need(t) {
        v := Format("{:g}", t.val)
        return t.op = "bis" ? "brauche " this.GoalText(t) : t.op = ">=" ? "brauche " v : t.op = "<=" ? "brauche höchstens " v : "brauche genau " v
    }

    ; Kurzer Grund, warum weitergerollt wird: was fehlt und (in Klammern) was schon passt
    static Reason(e, texts) {
        bad := [], good := [], twice := false
        for g in e.goals {
            t := g.t, n := this.GoalName(t), slots := this.IsSlotTarget(t)
            if (g.HasOwnProp("skip") && g.skip)
                continue
            if (g.state = "hit") {
                good.Push(IsObject(t.skills) ? "Skill " g.show : n " " g.show)
                continue
            }
            twice := twice || !slots
            if (g.state = "unsure")
                bad.Push(n " unklar (" g.show ")")
            else if IsObject(t.skills)
                bad.Push("Kein Wunsch-Skill gefunden (" t.skills.Length " geprüft): " this.List(t.skills, ", ") (g.show = "keiner" ? " (kein Skill im Tooltip)" : " (im Tooltip: " g.show ")"))
            else if slots
                bad.Push((t.op = ">=" ? "Nur " : "") g.show " Slots, " this.Need(t))
            else if (g.state = "none")
                bad.Push(n " fehlt")
            else if (g.show = "anderer Effekt")
                bad.Push(n " fehlt (anderer Effekt im Tooltip)")
            else
                bad.Push(n " " (t.op = ">=" ? "nur " : "") g.show ", " this.Need(t))
        }
        out := this.List(bad, "  ·  ")
        if (this.Ini("Ziele", "Modus", "alle") = "mindestens")
            out := "Nur " good.Length " von " e.need " nötigen Zielen: " out
        if !bad.Length
            return this.List(good, ", ")
        if good.Length
            out .= "  (passt: " this.List(good, ", ") ")"
        return out (twice && texts.Length >= 2 ? " [Zweitlesung bestätigt]" : "")
    }

    ; Zeile der Texterkennung, die in einem eigenen Fenster steht (Log, Zielliste ...)? Im Hintergrund-Modus
    ; wird nur das Spielfenster gelesen, dort kann das nicht vorkommen.
    static OwnText(br) {
        if IsObject(this.Dev)
            return false
        h := this.RootAt([Round(br.x + br.w / 2), Round(br.y + br.h / 2)])
        return h && this.IsOwnWindow(h)
    }

    ; ------------------------------------------------------------------ Maus
    ; Alle Bewegungen laufen hierüber. Die Maus des Nutzers wird nie gesperrt: geklickt wird fest
    ; auf Koordinaten, und war jemand an der Maus, wird das Item einfach neu angefahren.
    static Mv(x, y) {
        if IsObject(this.Dev)
            this.Dev.Mv(x, y)
        else
            MouseMove(x, y, 0)
    }

    static Tick() {
        return A_TickCount
    }

    static Pause(ms) {
        Sleep(ms)
    }

    static MousePos(&x, &y) {
        if IsObject(this.Dev) {
            x := this.Dev.VX, y := this.Dev.VY
            return
        }
        CoordMode("Mouse", "Screen")
        MouseGetPos(&x, &y)
    }

    ; steht die Maus (ungefähr) auf dem Punkt?
    static AtPoint(p, tol := 14) {
        this.MousePos(&x, &y)
        return Abs(x - p[1]) <= tol && Abs(y - p[2]) <= tol
    }

    static Button(p, btn, down) {
        if IsObject(this.Dev) {
            this.Dev.Button(p, btn, down)
            return
        }
        Click(p[1] " " p[2] " " btn " " (down ? "Down" : "Up"))
    }

    ; Klick wie von Hand: in Schritten auf den Knopf fahren, warten bis der Tooltip des Items
    ; weg ist (er verdeckt den Enhance-Knopf), Taste 50 ms halten. Ein Klick mit 0 ms geht im
    ; Spiel gelegentlich verloren.
    static ClickAt(p, btn := "Left", times := 1) {
        CoordMode("Mouse", "Screen")
        this.Mv(p[1] - 10, p[2] + 4)
        this.Pause(90)
        this.Mv(p[1] - 4, p[2] + 1)
        this.Pause(25)
        this.Mv(p[1], p[2])
        this.Pause(90)
        loop times {
            this.Button(p, btn, true)
            this.Pause(50)
            this.Button(p, btn, false)
            this.ClickT := this.Tick(), this.HoverTs := []
            this.Pause(times > 1 ? 60 : 30)
        }
    }

    ; Aufs Item fahren, in kleinen Schritten und mit Wackeln - ein Sprung löst im Spiel keinen
    ; Tooltip aus. Jede Wiederholung (n) kommt aus einer anderen Richtung und trifft eine etwas
    ; andere Stelle; vorher verlässt die Maus den Platz, damit der Tooltip neu aufgebaut wird.
    static Hover(p, n := 0) {
        static dirs := [[-40, 40], [-46, 4], [-34, -38], [2, -46], [-56, 20]]
        static offs := [[0, 0], [4, 3], [-4, -3], [5, -4], [-5, 4]]
        this.HoverCnt++, this.HoverTs.Push(this.Tick() - this.ClickT)
        CoordMode("Mouse", "Screen")
        k := Mod(n, dirs.Length) + 1
        dx := dirs[k][1], dy := dirs[k][2], x := p[1] + offs[k][1], y := p[2] + offs[k][2]
        this.Mv(x + dx, y + dy)
        this.Pause(n ? 160 : 60)
        loop 8 {
            f := 1 - A_Index / 8
            this.Mv(Round(x + dx * f), Round(y + dy * f))
            this.Pause(15)
        }
        this.Pause(70)
        for w in [[3, 2], [-2, 1], [0, 0]] {
            this.Mv(x + w[1], y + w[2])
            this.Pause(35)
        }
    }

    ; ------------------------------------------------------------------ Spielfenster
    ; oberstes Fenster an einem Punkt (0 = keins)
    static RootAt(p) {
        h := DllCall("WindowFromPoint", "int64", (p[2] << 32) | (p[1] & 0xFFFFFFFF), "ptr")
        return h ? DllCall("GetAncestor", "ptr", h, "uint", 2, "ptr") : 0
    }

    static ActiveRoot() {
        h := WinExist("A")
        return h ? DllCall("GetAncestor", "ptr", h, "uint", 2, "ptr") : 0
    }

    ; Beim Start gilt das Fenster unter den Punkten nur dann als Spiel, wenn es auch das aktive
    ; ist (oder Vendetta selbst aktiv ist) - sonst liegt vielleicht etwas anderes davor.
    static LooksLikeGame(h) {
        if (!h || this.IsOwnWindow(h))
            return false
        act := this.ActiveRoot()
        return !act || act = h || this.IsOwnWindow(act)
    }

    static IsOwnWindow(h) {
        try return WinGetPID("ahk_id " h) = ProcessExist()
        return false
    }

    static GameAlive() {
        return WinExist("ahk_id " this.GameHwnd) ? true : false
    }

    static GameToFront() {
        if !this.GameHwnd
            return
        try {
            if !WinActive("ahk_id " this.GameHwnd) {
                WinActivate("ahk_id " this.GameHwnd)
                this.Pause(200)
            }
        }
    }

    ; Liegt an allen Punkten wirklich das Spielfenster? Sonst nicht klicken, sondern warten:
    ; ein Klick in ein anderes Fenster ist die häufigste Art, sich zu "verklicken".
    ; Rückgabe "" = alles gut, sonst der Grund zum Anhalten.
    static WaitGame(points, timeout := 60000) {
        if IsObject(this.Dev)
            return this.Dev.Wait()
        t0 := this.Tick()
        loop {
            if this.StopReq
                return ""
            bad := ""
            for p in points {
                h := this.RootAt(p)
                if !this.GameHwnd {
                    if this.LooksLikeGame(h)
                        this.GameHwnd := h
                    else {
                        bad := this.IsOwnWindow(h) ? "Vendetta verdeckt das Spielfenster" : "Das Spielfenster ist nicht im Vordergrund"
                        break
                    }
                }
                if (h != this.GameHwnd) {
                    bad := "Das Spielfenster ist verdeckt"
                    break
                }
            }
            if (this.GameHwnd && !this.GameAlive())
                return "Das Spielfenster wurde geschlossen."
            if (bad = "") {
                this.GameToFront()
                return ""
            }
            if this.GameHwnd
                this.GameToFront()
            if (this.Tick() - t0 > timeout)
                return bad "."
            this.Status(bad " – warte ...")
            this.Pause(300)
        }
    }

    ; Punkte, die der Ablauf benutzt
    static UsedPoints(steps) {
        out := [], seen := Map()
        for st in steps
            for n in this.StepPoints(st)
                if !seen.Has(n) {
                    seen[n] := true
                    try out.Push(this.GetPoint(n))
                }
        return out
    }

    ; n = wievielter Anlauf in Folge ohne Änderung. Ab dem zweiten wird leicht versetzt geklickt:
    ; war der Punkt am Rand des Knopfs eingemessen, trifft eine der Stellen.
    ; lead > 0: Anfahrt aufs Item erst lead ms nach dem Klick (gelernt), statt der eingetragenen Wartezeiten davor und danach.
    static RunSteps(steps, n := 0, plan := "", lead := 0) {
        static offs := [[0, 0], [0, -3], [-5, -2], [5, -2], [0, 3], [-3, -5]]
        CoordMode("Mouse", "Screen")
        o := offs[Mod(this.ClickOff + n, offs.Length) + 1]
        if IsObject(this.Dev)
            this.Dev.Attempt(n)
        for i, st in steps {
            if this.StopReq
                return
            if (lead && i > plan.click) {
                if (i < plan.hover)
                    continue
                while (!this.StopReq && (rest := this.ClickT + lead - this.Tick()) > 0)
                    this.Pause(Min(rest, 100))
                if !this.StopReq
                    this.Hover(this.GetPoint(st[2]), this.HoverOff)
                this.Pause(230)
                return
            }
            a := st[1]
            if (a = "click" || a = "rclick" || a = "dclick") {
                p := this.GetPoint(st[2])
                this.ClickAt([p[1] + o[1], p[2] + o[2]], a = "rclick" ? "Right" : "Left", a = "dclick" ? 2 : 1)
            } else if (a = "hover") {
                this.Hover(this.GetPoint(st[2]), this.HoverOff + n)
            } else if (a = "drag") {
                p1 := this.GetPoint(st[2]), p2 := this.GetPoint(st[3])
                this.Mv(p1[1], p1[2])
                this.Pause(90)
                this.Button(p1, "Left", true)
                this.Pause(150)
                loop 10 {
                    this.Mv(Round(p1[1] + (p2[1] - p1[1]) * A_Index / 10), Round(p1[2] + (p2[2] - p1[2]) * A_Index / 10))
                    this.Pause(20)
                }
                this.Pause(150)
                this.Button(p2, "Left", false)
            } else if (a = "key") {
                Send("{" st[2] " down}")
                this.Pause(50)
                Send("{" st[2] " up}")
            } else if (a = "wait") {
                this.Pause(Integer(st[2]))
            } else {
                throw Error("Unbekannter Schritt: " a)
            }
        }
    }

    ; Tempo der Erweckung: Das Spiel zeigt den neuen Wurf erst einige Zeit nach dem Klick. Fährt die Maus vorher aufs Item, steht
    ; der alte Tooltip da und es muss neu angefahren werden (in den Logs bei jedem Wurf, ca. 2 s). Ist das bei zwei von drei
    ; Würfen so, wird die Wartezeit gelernt: lo = da war es noch zu früh, hi = da stand der neue Wurf, probiert wird dazwischen.
    ; Nie kürzer als im Ablauf eingetragen. Bringt es nichts, gilt wieder der Ablauf. Abschalten: [Allgemein] TempoLernen=0
    ; LeadPlan: nur für Abläufe „click, wait …, hover, wait …“ -> {click, hover, wait}, sonst ""
    static LeadPlan(steps) {
        p := {click: 0, hover: 0, wait: 0}
        for i, st in steps {
            if (st[1] = "click")
                p := {click: i, hover: 0, wait: 0}
            else if (st[1] = "hover" && p.click && !p.hover)
                p.hover := i
            else if (st[1] = "wait")
                p.wait += p.hover ? 0 : Integer(st[2])
            else
                p := {click: 0, hover: 0, wait: 0}
        }
        return p.click && p.hover ? p : ""
    }

    static LeadOf(art) => this.Tempo.Has(art) ? this.Tempo[art] : (this.Tempo[art] := {mode: "messen", last: [], norm: 0, lo: 0, hi: 0, lead: 0, oks: 0, every: 15, sum: 0, n: 0})

    ; Ergebnis eines Wurfs. used = benutzte Wartezeit (0 = Ablauf wie eingetragen), early = der alte Wurf war noch zu sehen
    ; oder es musste neu angefahren werden, ts = Beginn der Anfahrten, tip = Zeit bis zum neuen Tooltip
    static LeadLearn(s, used, early, ts, tip, least) {
        if (!ts.Length || ts[ts.Length] > 8000 || s.mode = "aus")       ; Pause im Lauf: sagt nichts über das Spiel
            return
        bad := ts[1], good := ts[ts.Length]
        if (s.mode = "messen") {
            s.last.Push({early: early && good > bad, bad: bad, good: good, tip: tip})
            if (s.last.Length > 3)
                s.last.RemoveAt(1)
            c := 0, sum := 0
            for x in s.last
                c += x.early, sum += x.tip
            if (s.last.Length < 3 || c < 2)
                return
            s.norm := sum / 3
            for x in s.last
                if x.early
                    s.lo := Max(s.lo, x.bad), s.hi := s.hi ? Min(s.hi, x.good) : x.good
            s.mode := "lernen"
        } else if used {
            s.sum += tip, s.n++
            if (s.n >= 12) {                       ; nicht schneller als der Ablauf? Dann lassen
                if (s.sum / s.n > s.norm - 50) {
                    s.mode := "aus", s.lead := 0
                    return
                }
                s.sum := 0, s.n := 0
            }
            if early {
                s.lo := Max(s.lo, bad), s.every := s.oks >= s.every ? Min(60, s.every * 2) : s.every, s.oks := 0
                if (s.hi < s.lo + 60)
                    s.hi := Max(s.lo + 120, Min(good, s.lo + 400))
            } else {
                s.hi := Min(s.hi, bad)
                if (++s.oks > s.every)             ; läuft: ab und zu etwas früher probieren
                    s.lo := Min(s.lo, s.hi) - 160, s.oks := s.every
            }
        }
        s.lo := Min(s.lo, s.hi)
        s.lead := Round(Max(least, s.hi - s.lo > 150 ? (s.lo + s.hi) / 2 : s.hi + 30))
    }

    ; Ausgangswerte vor dem ersten Klick, mehrfach gelesen: Wird der alte Tooltip nach dem Klick anders gelesen als vorher,
    ; gälte er als neuer Wurf und der Bot läge ab da immer einen Wurf zurück.
    static FirstRead(targets) {
        text := ""
        loop 4 {
            if this.StopReq
                break
            if IsObject(this.HoverAt) {
                this.Hover(this.HoverAt, A_Index - 1)
                this.Pause(300)
            }
            try text := this.ReadStats(A_Index - 1)
            if (this.StatKey(text, targets) != "")
                return this.ReadMore(text, targets)
        }
        return [text]
    }

    ; Zeigt mehr als die Hälfte der Lesungen noch den vorigen Wurf? (kam in 1070 echten Wurfpaaren nie vor)
    static MostOld(texts, prevTexts) {
        c := 0
        for t in texts
            c += this.SameAny(t, prevTexts)
        return c * 2 > texts.Length
    }

    ; Auf den neuen Tooltip warten: lesen, und solange nichts oder noch der alte Wurf zu sehen
    ; ist, neu anfahren und mit anderer Einstellung lesen. Klickt NIE auf Enhance.
    ; again = Zeitpunkt, ab dem beim alten Wurf neu angefahren wird (gelernt), 0 = nach 900 ms
    ; Rückgabe: {text, key, changed, hovers, rounds, old} (old = der alte Wurf war zu sehen, moved = Maus war weg, ts = Anfahrten)
    static ReadTip(prevTexts, targets, waitChg, maxWait, maxMiss, again := 0) {
        hovers := 0, rounds := 0, v := 0, staleRounds := 0, seen := false, moved := false
        text := this.ReadStats()
        loop {
            t0 := this.Tick(), last := t0, old := ""
            loop {
                key := this.StatKey(text, targets)
                stale := key != "" && waitChg && this.SameAny(text, prevTexts)
                if stale
                    old := text, seen := true
                if ((key != "" && !stale) || this.StopReq || this.Tick() - t0 >= maxWait)
                    break
                if (IsObject(this.HoverAt) && ((key != "" && again ? this.Tick() >= again : this.Tick() - last >= (key = "" ? 400 : 900)) || !this.AtPoint(this.HoverAt))) {
                    hovers++, again := 0, moved := moved || !this.AtPoint(this.HoverAt)
                    this.Hover(this.HoverAt, this.HoverOff + hovers)
                    this.Pause(230)
                    last := this.Tick()
                } else
                    this.Pause(120)
                if (key = "")
                    v++
                text := this.ReadStats(v)
            }
            if (key != "" || this.StopReq)
                break
            ; am Rundenende leer, zwischendurch war aber der alte Wurf zu sehen: Tooltip und OCR gehen also,
            ; es hat sich nur nichts geändert. Zur Sicherheit erst nach der zweiten solchen Runde, denn der
            ; Tooltip verschwindet auch genau dann, wenn der neue Wurf ankommt.
            if (old != "" && ++staleRounds >= 2) {
                text := old, key := this.StatKey(old, targets)
                break
            }
            rounds++
            if (rounds >= maxMiss)
                break
            this.Status("Tooltip nicht zu sehen – neuer Anlauf " rounds " / " maxMiss)
            if (this.WaitGame(IsObject(this.HoverAt) ? [this.HoverAt] : []) != "")
                break
        }
        return {text: text, key: key, changed: key != "" && !(waitChg && this.SameAny(text, prevTexts)), hovers: hovers, rounds: rounds, old: seen, moved: moved, ts: this.HoverTs.Clone()}
    }

    ; ------------------------------------------------------------------ Start / Stopp
    static Toggle(delayMs := 0) {
        if this.CalActive
            return
        if this.Running {
            this.StopReq := true
            this.Status("Stoppe nach diesem Schritt ...")
            return
        }
        this.Start(delayMs)
    }

    ; delayMs: Zeit, um vorher ins Spielfenster zu wechseln (z.B. beim Start per Button)
    static Start(delayMs := 0) {
        if this.Running || this.CalActive
            return
        if this.NeedCalibration()
            return
        try {
            msg := this.CheckTargets(this.ReadTargets())
            if (msg != "") {
                this.Status("Ziele unerreichbar – nicht gestartet.")
                this.ClearStatusLater(4000)
                MsgBox("Diese Ziele können nie erreicht werden, deshalb wurde nicht gestartet:`n`n" msg, "Rappelz Erweckung", "Icon!")
                return
            }
        }
        if (this.OnStart && this.OnStart.Call(delayMs))
            return
        this.Running := true
        this.StopReq := false
        this.StartDelay := delayMs
        SetTimer(() => this._Run(), -10)
    }

    static Stop() {
        if this.CalActive {
            this.CalActive := false
            this.Status("Kalibrierung abgebrochen.")
            this.ClearStatusLater(2500)
            return
        }
        this.StopReq := true
    }

    static _Run() {
        result := "", found := false, warn := false
        try {
            steps    := this.ReadSteps()
            targets  := this.ReadTargets()
            maxTries := Integer(this.Ini("Allgemein", "MaxVersuche", "100"))
            waitRead := Integer(this.Ini("Allgemein", "WartenVorLesen", "600"))
            maxMiss  := Integer(this.Ini("Allgemein", "MaxUnlesbar", "8"))
            waitChg  := this.Ini("Allgemein", "AufAenderungWarten", "1") = "1" || IsObject(this.Dev)
            maxWait  := Integer(this.Ini("Allgemein", "MaxWartezeit", "4000"))
            maxSame  := Integer(this.Ini("Allgemein", "MaxUnveraendert", "8"))
            same := 0
            prevTexts := []      ; alle Lesungen des vorigen Wurfs
            this.HoverAt := "", this.GameHwnd := 0, this.ClickOff := 0, this.HoverOff := 0, this.HoverTs := []
            plan := waitChg && this.Ini("Allgemein", "TempoLernen", "1") = "1" ? this.LeadPlan(steps) : ""
            if (this.LeadOf(this.Art()).mode = "aus")          ; neuer Lauf, neuer Versuch
                this.Tempo.Delete(this.Art())
            tempo := this.LeadOf(this.Art()), runT := 0, rolls := 0
            no := 0              ; gezählt werden Rolls; ein neuer Anlauf ohne Änderung zählt nicht mit
            hp := this.HoverPoint()
            if (hp != "")
                try this.HoverAt := this.GetPoint(hp)
            points := this.UsedPoints(steps)
            DirCreate(this.LogDir)
            logFile := this.LogDir "\run_" FormatTime(, "yyyyMMdd_HHmmss") ".txt"
            FileAppend("# " this.ArtName(this.Art()) "`n" (IsObject(this.Dev) ? "# " this.Dev.Info() "`n" : ""), logFile, "UTF-8")
            result := "Maximale Versuche (" maxTries ") erreicht."
            wanted := this.GoalList(targets)
            this.Say("Start " FormatTime(, "HH:mm:ss") "  ·  " this.ArtName(this.Art()) (IsObject(this.Dev) ? "  ·  im Hintergrund" : "") "  ·  gesucht: " this.List(wanted, ", "))

            ; Startverzögerung (in 100-ms-Schritten, damit Stopp sofort greift)
            endT := this.Tick() + this.StartDelay
            while (this.Tick() < endT && !this.StopReq) {
                this.Status("Start in " Ceil((endT - this.Tick()) / 1000) " s – Spielfenster aktivieren!")
                this.Pause(100)
            }
            ; Ausgangswerte merken, um nach dem Klick die Veränderung zu erkennen. Dafür erst aufs
            ; Item fahren - sonst gälte beim ersten Versuch auch der alte Wurf als neu.
            why := this.WaitGame(points)
            if (why = "" && waitChg && !this.StopReq) {
                prevTexts := IsObject(this.Dev) && this.Dev.FirstTexts.Length ? this.Dev.FirstTexts : this.FirstRead(targets)
            }

            loop {
                ; "Unbegrenzt" wird laufend gelesen, lässt sich also auch mitten im Lauf umschalten
                unlimited := this.Unlimited()
                if (!same && no >= maxTries && !unlimited)
                    break
                if this.StopReq {
                    result := "Gestoppt nach " no " Versuchen."
                    break
                }
                if !same
                    no++
                if (why = "")
                    why := this.WaitGame(points)
                if (why != "") {
                    warn := true
                    result := why "`nAngehalten nach " (no - 1) " Versuchen."
                    FileAppend("[" no "] " why "  -> angehalten`n", logFile, "UTF-8")
                    this.Say(StrReplace(why, "`n", " ") " Angehalten.", no)
                    break
                }
                this.Status("Erweckung " no " / " (unlimited ? "∞" : maxTries) (same ? "   (keine Änderung, Anlauf " same + 1 " / " maxSame ")" : ""))
                this.HoverCnt := 0, t0 := this.Tick()
                if !runT
                    runT := t0
                lead := IsObject(plan) && !same ? tempo.lead : 0
                this.RunSteps(steps, same, plan, lead)
                if this.StopReq {
                    result := "Gestoppt bei Versuch " no "."
                    break
                }
                if !lead
                    this.Pause(waitRead)
                ; Erst weiter, wenn wirklich Stats gelesen wurden (und bei waitChg neue).
                ; Eine leere Lesung zählt NIE als Änderung.
                r := this.ReadTip(prevTexts, targets, waitChg, same ? Min(maxWait, 3000) + 250 * same : maxWait + (lead ? 700 : 0), maxMiss
                    , lead ? Max(this.Tick() + 250, this.ClickT + tempo.hi + 30) : 0)
                texts := ""
                if (waitChg && r.changed) {
                    this.TipMs := this.Tick() - t0
                    texts := this.ReadMore(r.text, targets)
                    ; Sicherheitshalber: zeigen die Lesungen überwiegend noch den vorigen Wurf, war die erste nur verlesen.
                    ; Dann auf den neuen warten, statt ihn ungesehen wegzurollen
                    if (!this.StopReq && this.MostOld(texts, prevTexts)) {
                        h := r.hovers, r := this.ReadTip(prevTexts, targets, waitChg, maxWait, maxMiss)
                        r.hovers += h, r.old := true, texts := ""
                    }
                }
                ; Nach einem zweiten Klick: Kam der erste Wurf nur spät an, folgt jetzt noch einer. Abwarten und nochmal hinsehen,
                ; sonst läge der Bot ab hier immer einen Wurf zurück und sähe einen Treffer erst nach dem nächsten Klick.
                ; Ebenso, wenn der neue Wurf viel früher da ist als je zuvor: dann ist es wohl noch der vorige
                soon := tempo.lo && !same && !r.old && !r.hovers && r.ts.Length && r.ts[1] < tempo.lo - 250
                if (IsObject(texts) && (same || soon) && IsObject(this.HoverAt) && !this.StopReq) {
                    e := this.Evaluate(texts, targets)
                    if !(e.ok || e.unsure) {
                        while (!this.StopReq && this.Tick() < this.ClickT + Max(3500, tempo.hi + 200))
                            this.Pause(100)
                        this.Hover(this.HoverAt, this.HoverOff + 1)
                        this.Pause(230)
                        r2 := this.ReadTip(texts, targets, true, 700, 2)
                        if r2.changed {
                            texts := this.ReadMore(r2.text, targets), r2.old := true, r2.hovers += r.hovers + 1, r := r2
                            this.TipMs := this.Tick() - t0
                        } else if soon              ; das Spiel ist wirklich schneller geworden
                            tempo.lo := r.ts[1]
                    }
                }
                text := r.text, key := r.key
                if !IsObject(texts)
                    this.TipMs := this.Tick() - t0
                if (key = "") {
                    this.DebugShot(no, "nicht_lesbar")
                    FileAppend("[" no "] NICHT LESBAR nach " r.hovers " Anfahrten  -> angehalten`n", logFile, "UTF-8")
                    this.Say("Tooltip nicht lesbar, angehalten | nach " this.TipMs " ms, " this.HoverCnt "x gehovert", no)
                    if this.StopReq
                        result := "Gestoppt bei Versuch " no " (Werte nicht gelesen)."
                    else if (IsObject(this.Dev) && !this.Dev.Alive()) {
                        warn := true
                        result := "Das Spielfenster wurde geschlossen.`nAngehalten bei Versuch " no " – bitte das Item selbst ansehen."
                    } else {
                        warn := true
                        result := "Erweckungs-Stats nicht lesbar – angehalten, damit nichts verloren geht.`n"
                            . "Bitte das Item selbst ansehen.`n"
                            . "(Tooltip nicht sichtbar? Target-Punkt richtig? Test ausführen.)"
                    }
                    break
                }
                changed := r.changed
                if (waitChg && !changed) {
                    ; Verklickt, Klick verschluckt oder Spiel hängt kurz: nicht gleich aufgeben, sondern
                    ; leicht versetzt nochmal klicken. Der Wurf ist schon beurteilt, deshalb sofort weiter -
                    ; je kürzer der Abstand zur letzten Lesung, desto sicherer ist nichts Neues da.
                    same++
                    FileAppend("[" no "] keine Änderung, Anlauf " same " / " maxSame "`n", logFile, "UTF-8")
                    this.DebugShot(no, "keine_aenderung")
                    this.Say("Keine Änderung nach dem Klick, Anlauf " same " von " maxSame " | " this.TipMs " ms gewartet, " this.HoverCnt "x gehovert", no)
                    ; sicherheitshalber trotzdem prüfen: sieht es nach Treffer aus, wird ganz normal nachgelesen
                    e := this.Evaluate([text], targets)
                    if (e.ok || e.unsure) {
                        texts := this.ReadMore(text, targets), e := this.Evaluate(texts, targets)
                        if (e.ok || e.unsure) {
                            ; der Wurf kam nur spät an: wie jeden anderen ins Log und an die Anzeige (bester Wurf)
                            if this.OnThrow
                                try this.OnThrow.Call(no, e, texts)
                            this.DebugShot(no, e.ok ? "treffer" : "unklar", e.summary)
                            entry := "[" no "] " e.summary (e.ok ? "  -> TREFFER" : "  -> UNKLAR, angehalten") "   (nach „keine Änderung“ nachgelesen)`n"
                            for t in texts
                                entry .= "    " A_Index ": " StrReplace(StrReplace(t, "`r"), "`n", " | ") "`n"
                            FileAppend(entry, logFile, "UTF-8")
                            this.Say((e.ok ? "TREFFER: " : "UNKLAR, angehalten: ") this.Reason(e, texts) this.TipInfo(), no)
                            found := e.ok, warn := !e.ok
                            result := (e.ok ? "ZIELWERTE ERREICHT nach " no " Versuchen!" : "WERT UNKLAR bei Versuch " no " – angehalten, bitte selbst prüfen:") "`n`n" e.detail
                            break
                        }
                    }
                    prevTexts.Push(text)          ; auch diese Lesung ist ab jetzt "alt"
                    if (same < maxSame)
                        continue
                    warn := true
                    result := "Werte haben sich " same "x hintereinander nicht verändert – Abbruch.`n"
                        . "(Steine leer? Erweckungsfenster zu? Button-Punkt richtig?)"
                    if IsObject(this.Dev)
                        result .= this.Dev.FailHint()
                    break
                }
                ; hat es erst versetzt geklappt, dort weitermachen
                if (IsObject(plan) && !same && !r.moved && !this.StopReq) {
                    this.LeadLearn(tempo, lead, r.old || r.hovers > 0, r.ts, this.TipMs, plan.wait)
                    if (!lead != !tempo.lead)
                        this.Say(tempo.lead ? "Tempo: Das Item wird ab jetzt etwas später angefahren, die beste Wartezeit wird gelernt."
                            : "Tempo: Späteres Anfahren bringt hier nichts, es gilt wieder der Ablauf wie eingetragen.")
                }
                this.ClickOff += same, this.HoverOff += r.hovers, same := 0, rolls++

                if !IsObject(texts)
                    texts := this.ReadMore(text, targets)
                if IsObject(this.Dev)
                    this.Dev.Worked(texts, prevTexts)
                prevTexts := texts
                e := this.Evaluate(texts, targets)
                if this.OnThrow
                    try this.OnThrow.Call(no, e, texts)
                this.DebugShot(no, e.ok ? "treffer" : e.unsure ? "unklar" : "weiter", e.summary)
                entry := "[" no "] " e.summary (e.ok ? "  -> TREFFER" : e.unsure ? "  -> UNKLAR, angehalten" : "  -> weiter")
                    . "   (Tooltip nach " this.TipMs " ms" (r.hovers ? ", " r.hovers "x Neuanfahren" : "") (lead ? ", Vorlauf " lead : "") ")"
                    . "`n"
                for t in texts
                    entry .= "    " A_Index ": " StrReplace(StrReplace(t, "`r"), "`n", " | ") "`n"
                FileAppend(entry, logFile, "UTF-8")
                this.Say((e.ok ? "TREFFER: " : e.unsure ? "UNKLAR, angehalten: " : "") this.Reason(e, texts) this.TipInfo(), no)

                if e.ok {
                    found := true
                    result := "ZIELWERTE ERREICHT nach " no " Versuchen!`n`n" e.detail
                    break
                }
                if e.unsure {
                    warn := true
                    result := "WERT UNKLAR bei Versuch " no " – angehalten, bitte selbst prüfen:`n`n" e.detail
                        . "`nPasst der Wert nicht, einfach wieder starten."
                    break
                }
            }
        } catch as err {
            result := "Fehler: " err.Message
            this.Fail(err, "Erweckung-Lauf")
        }
        if (IsSet(logFile) && rolls)
            try FileAppend("# Ende " FormatTime(, "HH:mm:ss") "  " StrSplit(result, "`n", "`r")[1] "  " rolls " Würfe, "
                . Format("{:.1f}", (this.Tick() - runT) / 1000 / rolls) " s je Wurf" (tempo.lead ? ", Vorlauf gelernt: " tempo.lead " ms (" Round(tempo.lo) " bis " Round(tempo.hi) ")" : "") "`n", logFile, "UTF-8")
        if IsObject(this.Dev) {
            try this.Dev.End()
            this.Dev := ""
        }
        this.Running := false
        this.HoverAt := ""
        this.Say("Ende " FormatTime(, "HH:mm:ss") "  ·  " RTrim(StrSplit(result, "`n", "`r")[1]))
        this.Status("")
        if warn
            SoundBeep(500, 900)
        if found
            SoundBeep(1000, 600)
        if this.OnDone
            this.OnDone.Call(found, result)
        else
            MsgBox(result, "Rappelz Erweckung", found ? "Iconi" : "")
    }

    ; ------------------------------------------------------------------ Test
    static Test() {
        if this.Running || this.CalActive
            return
        if this.NeedCalibration()
            return
        try {
            targets := this.ReadTargets()
            this.StopReq := false
            text := ""
            loop 4
                if (this.StatKey(text := this.ReadStats(A_Index - 1), targets) != "")
                    break
            texts := this.ReadMore(text, targets)
            e := this.Evaluate(texts, targets)
            this.DebugShot(0, "test", e.summary)
            if this.OnTest {
                this.OnTest.Call(text, e.detail, e.ok)
                return
            }
            langs := ""
            try langs := this.OcrLib().GetAvailableLanguages()
            shown := ""
            for line in StrSplit(text, "`n", "`r")
                if (SubStr(line, 1, 1) = "§")
                    shown .= "[" SubStr(line, 2) "]`n"
                else if RegExMatch(line, "\d")
                    shown .= "   " line "`n"
            if (StrLen(shown) > 1500)
                shown := SubStr(shown, 1, 1500) "`n..."
            MsgBox("Gelesene Erweckungs-Stats:`n---------------`n" (shown = "" ? "(nichts gefunden – Tooltip sichtbar?)`n" : shown) "---------------`n`n" e.detail
                . "`nErgebnis: " (e.ok ? "ZIEL ERREICHT" : e.unsure ? "UNKLAR" : "nicht erreicht")
                . (langs != "" ? "`n`nVerfügbare OCR-Sprachen: " StrReplace(langs, "`n", ", ") : ""),
                "Rappelz Erweckung – Test")
        } catch as err {
            this.Fail(err, "Erweckung-Test")
            MsgBox("Fehler: " err.Message, "Rappelz Erweckung")
        }
    }

    ; abgefangenen Fehler weitermelden (darf selbst nie stören)
    static Fail(err, where) {
        if this.OnFail
            try this.OnFail.Call(err, where)
    }
}
