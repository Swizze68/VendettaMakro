; ============================================================================
; VENDETTA - Makro-Tool
; ----------------------------------------------------------------------------
; Aufbau dieser Datei:
;   1. Einstellungen, Farben, Zustand
;   2. Oberfläche (Kopf, Tabs, Seiten: Clicker, Makro, Einstellungen,
;      Tasten, Klickpunkte, Start), Mini-Icon, Programmstart
;   3. Funktionen, nach Themen sortiert:
;      Oberflächen-Bausteine · Allgemeine Helfer · Hotkeys · Status-Anzeige
;      Start/Stopp · Auto-Clicker · Makro (Liste, Wiedergabe, Aufnahme)
;      Tasten-Reihe · Klickpunkte · Instanzen-Tabelle · Scrollbar/Größe
;      Spielfenster · Eingaben senden · Auto-Pause · Presets/Sitzung
;      Verschlüsselter Speicher · Mini-Icon · Rappelz Erweckung
; ============================================================================
#Requires AutoHotkey v2.0
#SingleInstance Force
#Include *i OCR.ahk                  ; Windows-Texterkennung (github.com/Descolada/OCR) – fuer die Erweckung
#Include RappelzErweckung_Lib.ahk    ; Rappelz Erweckung (Klasse "Erweckung")
#Include RappelzHintergrund.ahk      ; Hintergrund-Modus (Klasse "ErwHg") und -Test (Klasse "ErwBg")
;@Ahk2Exe-SetMainIcon Vendetta.ico
;@Ahk2Exe-SetName Vendetta
;@Ahk2Exe-SetDescription Vendetta
;@Ahk2Exe-SetVersion 1.6.3

; Versionsnummer dieser Ausgabe. Beim Veroeffentlichen auf GitHub (Tag "v1.2.3")
; setzt der Build automatisch die passende Nummer ein.
APPVERSION := "1.6.3"
UPDATE_REPO := "Swizze68/VendettaMakro"
UPDATES_PAUSED := false   ; true = keine Update-Prüfung auf GitHub
SendMode "Event"
SetKeyDelay -1, -1
SetMouseDelay -1
SetWinDelay -1
CoordMode "Mouse", "Screen"
DllCall("winmm\timeBeginPeriod", "UInt", 1)
OnExit(ExitHandler)

; --- Als Administrator neu starten (noetig, damit Eingaben im Spiel ankommen) ---
if !A_IsAdmin {
    try Run '*RunAs "' (A_IsCompiled ? A_ScriptFullPath : A_AhkPath '" "' A_ScriptFullPath) '"'
    ExitApp
}

if !A_IsCompiled && FileExist(A_ScriptDir "\Vendetta.ico")
    try TraySetIcon(A_ScriptDir "\Vendetta.ico")

; ============================================================================
; Farben (Dark Mode)
; ============================================================================
CBG := "0E131B"
CPANEL := "141B26"
CPANEL2 := "1E2836"
CACC := "22B8CF"
CSEL := "0E6F80"
CBORD := "1F2938"
CEDIT := "0F151E"
CROW := "18212E"
CREDTXT := "FF6B70"
CGREEN := "2ECC71"
CYELLOW := "F1C40F"
COFF := "4E5A6C"
CRED := "B8323A"
CTXT := "E8EEF6"
CFIELD := "1E2836"
CSWON := "0E5563"
CRUNBG := "3A1E2A"
CKEYTXT := "A9B6C8"
CMUTED := "8D9AAD"

; ============================================================================
; Zustand
; ============================================================================
class Slot {
    __New(n) {
        this.n := n
        this.name := "Instanz " n
        this.preset := ""
        this.prevWin := 0
        this.prevX := 0
        this.prevY := 0
        this.hwnd := 0
        this.msgHwnd := 0
        this.active := (n = 1)
        this.steps := []
        this.running := false
        this.held := Map()
        this.heldM := Map()
        this.bgX := 0
        this.bgY := 0
        this.bgHas := false
        this.curStep := 0
        this.curDelay := 0
        this.tasks := 0
        this.rows := NewRows()
        this.seqOn := false
        this.sglOn := false
        this.sglKey := ""
        this.sglDelay := "500"
        this.rounds := "0"
        this.pts := NewPts()
        this.ptOn := false
        this.ptRounds := "0"
        this.presetKeys := ""
        this.presetPts := ""
        this.presetMacro := ""
        this.startKey := ""
        this.stopKey := ""
        this.boundStart := ""
        this.boundStop := ""
    }
}
slots := [Slot(1), Slot(2), Slot(3)]
curSlot := 1
steps := slots[1].steps
recording := false
clicking := false
curPage := 0
clickCount := 0
cps := 0
syncing := false
ih := ""
downKeys := Map()
mDown := Map()
lastX := 0
lastY := 0
lastEvT := 0
mouseNames := Map("LButton", "Left", "RButton", "Right", "MButton", "Middle")
sel := Map()
groups := Map()
tg := Map()
pages := [[], [], [], [], [], [], [], [], []]
navBtns := []
typeT := 0
chatOn := false
typeVks := []
skipSet := Map()
enterPrev := false
lastTyped := ""
testUntil := 0
recLast := 0
recCount := 0
bannerSt := -1
store := Map()
store.CaseSense := "Off"
sessionTxt := ""
storeReady := false
storePath := ""
listOff := 0
MAXROWS := 14
BASEROWS := 8
visRows := 8
WINH := 756
curProfile := ""
profNames := []
layoutReady := false
sbCtl := ""
frBorder := ""
frInner := ""
bottomCtrls := []
profCtrls := []
updTag := ""
updUrl := ""
updReq := ""
updWay := "api"
updWhy := ""
updManual := false
updT0 := 0
markers := []
ptShowOn := false
pointPick := 0
mini := ""
miniX := ""
miniY := ""
miniSt := -1
swapBusy := false
loadingSession := false
winItems := []
winAlias := Map()
winProc := Map()
mg := ""
mRows := []
totalClicks := 0
totalKeys := 0
winList := [0]

types := ["Taste", "Linksklick", "Rechtsklick", "Mittelklick", "Mausbewegung", "Nur warten",
          "Taste runter", "Taste hoch", "Maus runter", "Maus hoch"]

; ============================================================================
; GUI-Grundgeruest
; ============================================================================
try DllCall(DllCall("GetProcAddress", "Ptr", DllCall("LoadLibrary", "Str", "uxtheme", "Ptr"), "Ptr", 135, "Ptr"), "Int", 2)   ; dunkle Menues
try DllCall(DllCall("GetProcAddress", "Ptr", DllCall("LoadLibrary", "Str", "uxtheme", "Ptr"), "Ptr", 136, "Ptr"))
g := Gui("+0x2000000 +Resize -MaximizeBox +MinSize1160x756 +MaxSize1160x1020", "Vendetta")   ; WS_CLIPCHILDREN: weniger Flackern
g.BackColor := CBG
g.SetFont("s10 c" CTXT, "Segoe UI")
g.MarginX := 0
g.MarginY := 0

; --- Kopfzeile ---
logoPath := A_ScriptDir "\Vendetta.png"
if A_IsCompiled {
    logoPath := A_Temp "\Vendetta_logo.png"
    try FileInstall "Vendetta.png", logoPath, 1
}
headB64 := "
(Join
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
)"
headPath := A_Temp "\Vendetta_head2.png"
swOnB64 := "
(Join
iVBORw0KGgoAAAANSUhEUgAAACwAAAAWCAIAAAA0B+mdAAAEdklEQVR42qWWSYxUVRSG/3PvfUO919V09VBd3cwgiRppCJggBBXQ
qAkbWBAicUhMTDS6cuHOha41hrhQEqNs3BgWamJMxAFCM4gYkCkoEQdouu3udFHDm9+9x0V1yxAkWHW3793zvnP+/51zqLJ0BDce
IaA1RyEA8nzyfBCh48NRyEETxlDBg7Jg9I1P1S0EHARUKKhHtsiRNWL+QioWQQRu//OtFDhomvGr+uyp/PgxrlXJLwIMno1L1ytB
xEGg1m2wd+wSi5cB4DyDNu1lLogEkWbODQNQSkrLYhL51SvZZ59m3+8n1wWJFsccBBGi0Nr5rL19J+c54ghEbQshiWKtgyz3BZUs
JQjVNG/kuqCU73vacbP9X6UfvQ8pIQSY1awKzab99HP2jme4VgUAKduuvySqxskSV+1aNry53LPQdwXhapQenqp98ufUuXqj14mt
J7dCivSD3XALAGRX31BLBeeFl7lRBxGE6IAAM2G8fXDe3ofu3VIpVQqOp2RByrJrr+0t7lw00EzSI9ONQpaK+1dy7Zo+f4acguya
VybLcl59jfwidN4hQTWMtw12f7j+Pk/JvOU7IgDM0GBHiseHehtJcmiq7gvC8hX62GFEoeAwUA+uk4uXIYk6ISAgzvQii95Zu4IB
zayIBBEBBAiCIjIMzfzmquVrup1GM1ADZbVxE0ehAJFYtWYuDjqxQiOKnl9SnmdbmlneztSCwIAgeume4SRNKM/FyGpyXEGeJ+Yv
5DzrsClpY3zWmyu9fMdsJBEDG8o9A4rSOJaDQ9RTEuT55Bfb7QfXtci07pW0wHcJEP+dT0udsutUbJUkqSh4VOwWnfSDm9qTMWS0
uDtNiUgYA2NAAJHgKOSw2YklATCghJiJ0/EgZICZ7/AmgJkomQhCy5ImirjZEBwEPD5GlgJzJxxKinpuDo1NEmD4DtZhBo5PTE9E
ieMWzNQkX6sKGK3P/vxvG2/7GJDvFT4+dynJtSCY20XjOVvsOf2rtGzYtj5/hqNQUMHTx4+a8TE4TiccDPi+f76ZvHHwR0FERLkx
PCcMM2vDhlkJ2v3D6QMT1Z5SKa/X8tED5Liyq38+N2pIU7X+YcQd9CsiBjzbGv39cq3eeHTxsCUl0azniag1V989cvKtny709PVj
YDD/fF9+bJQ8X3b1lMl2zMULVOqTD6xCGLb/v5BgIs91D/5x5dtfLtmEkmt7lgIw2Qy/++2v1785uvfilVJ/vxheoE+eSPfuIccF
M1WWjoAIbJBr+8VXrMee4iBAls6i/F8aZta5SJJ6dSau1wYUVTxXEP0dxpNJLn2/VK5w34A+dSJ5723kGaSag2iNGWOQJuqJrda2
HaK/jDzjLL9lD7tbDmOEzpGlaRynScKA7bhOsUi+r5tB/vWX2Rf7QARpgc2tm1VrDxP9ZbVxk1y5mgaHyCu0OVOYmZnYEDMATmIz
Pa0vnMtHD5ixy7Or623Wu9khI5GlHIXkuNRTomI3iABuC6V1iwHiZoOvVTkKyXXhuNA3FfgfgaEj3l6+l/oAAAAASUVORK5CYII=
)"
swOffB64 := "
(Join
iVBORw0KGgoAAAANSUhEUgAAACwAAAAWCAIAAAA0B+mdAAADWElEQVR42q2W2W8bRwyHecy1K9m1GwWWHRfp9VIEKYogQP7/x740
CJqmLdAjhnskteU0lazd2Zkh+yDLEnzVlcyHfdidmf3IIX8kDj/5Ei6ZqgAgIiIS3IWpiqoC6JUHmkurFRF9qJ11bAwRzd8DAOCq
EKJaSk5d7LooIoh4LYSqOF/Vdd9aC4gqIiIAQESIqKo6Y/n/ZhCNMT5UJedmOmnbZpnDLMeg7m3WdQ8Rc84lZ2a2zgFASqnkzIaZ
zWocZ7tUmbm/sWWsOx2/hzmHWSLo170+qHYxhqra/+zzweB+qCoAjLE9GY1+OzyYTMbO+ZXjMafRqqoBYDJ+P4sH97d3VNV53+9v
AWgX485w98nTZ8Phng+BiJm5qqp79wZ7D/ZT1707GRlj1s5Ttc6JSE4JEbm/vYOIGxtbzNx1cWc4fPL0GTPn1MncYxEppRDR7oP9
2DYnozvgAFVrXYwNAJCqOBestTmnEMKjx1+JaikFic5zZ1asIpK67otHjzc/2Mw5XcjwFYyIQ6hUhQDAeQ+IKaX9jx7WdV1yvvIH
swIxxjz8+NOS853Ih3UeAAmRmFlFmGgwuF9KucFFRCylbH84mN3o+pnBxERMiETEUoq1NlTVZSW5KDsi3nvvvNyIe0tDIloI4lwr
b7UTEUAVFO7ISFVEChGmLrZNQ0Q3ywAidTHG2P7nylvdiIiIkOqs/DjnPDo+Ima43kVVNYbfnRy3bXsexdXvArFIUS0EAKnrAMBY
d/D65y5GIr7eRRSRX3/5iYjXaGeL01JKqkqI1HVtztk6NxmPX774xlqHSCqyHJJZ8woh/PDq29HxkfP+Tvp7bKdniqmqoOp9xczH
R2+b6enO7p71HvSs8RCRtQ4RX718/uP334W6R0iwXmkQ0XQ66WJcyHbOiZidc8Tm6K83b/44REBrLRuDiG3bvP3z9xfPvz48eF3V
fWJec9hBoi62p5PxrB5xebLq9TeDDyIltk1K0TkXQgWIsW1jjMYYH2okWpOAiGJsx//8vWBahlDVqqqrqkdEolJSKiUrADOzMYiE
gCvfwrwBlWY6bZrTaycrRGyaaYytD5Wzjoxhaxcf54/VcjDnklIX26aUfCGW5sou1UwnDSARry8G5xAiRVUBrhie/wXC4eDpOi5U
PwAAAABJRU5ErkJggg==
)"
swOnPath := A_Temp "\Vendetta_sw_on_c.png"
swOffPath := A_Temp "\Vendetta_sw_off_c.png"
try WriteB64File(swOnB64, swOnPath)
try WriteB64File(swOffB64, swOffPath)
try WriteB64File(headB64, headPath)
centerB64 := "
(Join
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
KZGrIwGBZ1lAzNKlcKQJCQKEMhFIEBxAmSkpLRvVk5BkRkbGho0bnU4nFsspKytTqVRdu3SpkZNz8tQpvHQEVwgUCsXFS5cUcnnX
rl099/rK4ggc61YFAoG01NQnhgw5cfJkbm7ugUOH1m/ceD0vjyKIlJSURg0bdnvkka7dunXt1q1T5841q1f3eDyFhYW//PLLN1Om
TJsxw2QyEQQx8bPPPvzoI4/b7XS5PB6Px+2+m5mwCqZJpVLpcyNGnLtwQaNW85KMTpdr4vjxj/bqdeXixXETJuDAhSAIu93+xNCh
TzzxhNfjOXj2woY9B3x+P8RHjjjAHz9CgEMolI5GGI8KdSpReMVnBeWp6I4G4Fh0raDI7fGqZLKcnJwePXrM+/lnvU6HyQrLV658
acSIzKysCZ9+euz4cXwdcbAtl8snTZ7crm3bNm3a2O56WXsiUTOsn+1wOm02m0gkksvlt27dmvHjjwsXL1YqFI0aNWrcqBFmJ2NR
/kOHDtkdDrPFIg7F/C6X6/Llyy67HWe5fxO1mOM4nU436euv9x84oNfpsNHCTJwunTs/MXQo6/f/uWJFSWmpUa9ncOlaLh/2xBMM
TQcY5lZZucvrjR9AoFg1iIRdBYGFEHgNGPQdvBOBeDt7lLWABIQQAgKSJNmiQb3qGWkAwhSjceWqVSC0PrWkpCQzM7NN69ZpaWkc
x23ZulWpUPCOg6bp/QcP9u3dW6VSMcy9p3FjUWO7wzFo6NCz586pVCqWZfFWTISQz+/Pz88/cPDg4SNHDh85cvDw4YuXLmH1V5VC
wRPwxWLxwUOHWJbt26dPkqut76BjaTQal69c+d6//qXVaNhQuQwna/Nmz66ek3Pr1q2Px40L+P2QIAiCcLndXR966PXXXgsEAla7
Y+lfO3MLivCeJ94pBH1E7DSeoDtVAQ0/tr6NontaEQ11jv+6zGK9WVwKIfS43S2aN+/Qvn1w7xnHSSSSpcuW2e12j8fz6ssvt23d
2hXa34eNxOUrV8a8/75EIgkNEdxLI4yt+qjXXz97/rzBYOArOfj+w8hICT1SU1J0Wq1IJCIgZARkFo7j9Hr91GnTvp8+3WAw3HNK
HOa2XL16dfxnnwmlCvAq8zdff71l8+YIobXr1+dfvy6VyYIS7iz79FNP4dzNz7AOtzsh7z52EAMlVJqKsRChlVzhMCJkOSoOI9JT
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
)"
centerPath := A_Temp "\Vendetta_center_c.png"
try WriteB64File(centerB64, centerPath)
if FileExist(headPath)
    try g.Add("Picture", "x14 y2 w30 h40", headPath)
Lbl(0, 52, 4, 122, "VENDETTA", CACC, 36).SetFont("s17 bold")
; Versionsnummer (anklicken = jetzt nach Updates suchen)
lbVersion := Btn(0, 178, 16, 70, 20, "v" APPVERSION, (*) => CheckUpdate(true), CBG, CMUTED)
lbVersion.SetFont("s8")
lbVersion.Opt("+Left")
; erscheint nur, wenn auf GitHub eine neuere Version liegt
btnUpdate := Btn(0, 880, 8, 268, 30, "", DoUpdate, CSEL, "FFFFFF")
btnUpdate.SetFont("s9 bold")
btnUpdate.Visible := false

; --- Tabs ---
tabDefs := [["⌂  START", 9], ["TASTEN && KLICKS", 5], ["MAKRO && CLICKER", 2], ["INSTANZEN", 8], ["EINSTELLUNGEN", 4]]
for i, td in tabDefs {
    t := Btn(0, 12 + (i - 1) * 156, 52, 152, 32, td[1], ShowPage.Bind(td[2]), CBG, CMUTED)
    t.SetFont("s9 bold")
    t.pg := td[2]
    t.line := g.Add("Text", Format("x{} y84 w152 h3 Background{}", 12 + (i - 1) * 156, CBG))
    navBtns.Push(t)
}
sepTop := g.Add("Text", Format("x0 y87 w1160 h1 Background{}", CPANEL2))   ; auf der Startseite hoeher (keine Reiter)
lbEditing := Btn(0, 880, 54, 268, 30, "", InstMenu, CFIELD, CTXT)
lbEditing.Opt("+Left")

; ============================================================================
; Seite 2: MAKRO & CLICKER (links Makro, rechts Auto-Clicker) - in Karten gegliedert
; ============================================================================
stepType := "Taste"
Card(page, x, y, w, h, title) {
    Reg(page, g.Add("Text", Format("x{} y{} w{} h{} Background{}", x, y, w, h, CROW)))
    t := Lbl(page, x + 10, y + 6, w - 20, title, CMUTED, 18, CROW)
    t.SetFont("s8 bold")
}

; --- links: Makro ---
Frame(2, 12, 96, 654, 410)
Lbl(2, 26, 104, 66, "MAKRO", "FFFFFF", 26).SetFont("s10 bold")
lbRec := Lbl(2, 96, 102, 556, "", CMUTED, 28, CPANEL2)
lbRec.SetFont("s9 bold")
lv := g.Add("ListView", Format("x24 y138 w412 h324 -Multi -E0x200 Background{} c{}", CROW, CTXT),
            ["#", "Aktion", "Detail", "Halten", "Warten"])
lv.ModifyCol(1, 34), lv.ModifyCol(2, 104), lv.ModifyCol(3, 136), lv.ModifyCol(4, 62), lv.ModifyCol(5, 66)
lv.OnEvent("ItemSelect", OnSelect)
DarkCtl(lv, "DarkMode_Explorer")
try {
    hdr := SendMessage(0x101F, 0, 0, lv.Hwnd)
    DllCall("uxtheme\SetWindowTheme", "Ptr", hdr, "Str", "DarkMode_ItemsView", "Ptr", 0)
}
Reg(2, lv)
Btn(2, 24, 470, 70, 28, "▲ Hoch", (*) => MoveStep(-1))
Btn(2, 98, 470, 82, 28, "▼ Runter", (*) => MoveStep(1))
Btn(2, 326, 470, 110, 28, "Alles löschen", ClearAll, , CREDTXT)

Card(2, 446, 138, 208, 128, "AUFNAHME  ·  ABSPIELEN")
btnRec := Btn(2, 454, 160, 192, 30, "●  Aufnahme  (F3)", ToggleRec, CPANEL2)
btnRec.SetFont("s10 bold")
btnRun := Btn(2, 454, 194, 192, 30, "►  Abspielen  (F1)", ToggleRun)
btnRun.SetFont("s10 bold")
Lbl(2, 454, 232, 96, "Wiederholen", , 24, CROW)
edLoops := Edt(2, 552, 233, 40, "0")
Lbl(2, 598, 232, 48, "0 = ∞", CMUTED, 24, CROW)

Card(2, 446, 274, 208, 224, "SCHRITT BEARBEITEN")
Lbl(2, 454, 296, 50, "Aktion", CMUTED, 26, CROW)
stepTypeBtn := Btn(2, 506, 296, 140, 26, "  Taste", StepTypeMenu, CFIELD)
stepTypeBtn.Opt("+Left")
Btn(2, 628, 296, 18, 26, "▾", StepTypeMenu, CFIELD, CMUTED)
Lbl(2, 454, 328, 50, "Detail", CMUTED, 26, CROW)
edDetail := Edt(2, 506, 330, 84, "", false, false)
Btn(2, 594, 328, 52, 26, "Taste", PickStepKey)
Lbl(2, 454, 360, 50, "Halten", CMUTED, 26, CROW)
edHold := Edt(2, 506, 362, 44, "50")
Lbl(2, 554, 360, 48, "Warten", CMUTED, 26, CROW)
edDelay := Edt(2, 602, 362, 44, "300")
Btn(2, 454, 396, 94, 28, "＋ Neu", AddStep)
Btn(2, 552, 396, 94, 28, "✓ Ändern", UpdateStep)
Btn(2, 454, 430, 192, 28, "Schritt löschen", DeleteStep, , CREDTXT)
Toggle(2, "recmove", "Mausbewegung aufnehmen", 454, 464, 192, 26)

; --- rechts: Auto-Clicker ---
Frame(2, 674, 96, 474, 410)
Lbl(2, 688, 104, 90, "CLICKER", "FFFFFF", 26).SetFont("s10 bold")
btnClk := Btn(2, 996, 102, 140, 28, "▶  Clicker starten", ClickerBtnToggle, CSEL, "FFFFFF")

Card(2, 684, 138, 454, 166, "AUSLÖSER  ·  AKTION")
Lbl(2, 694, 160, 70, "Taste", , 26, CROW)
edClickKey := Edt(2, 766, 162, 52, "F6", true)
Btn(2, 822, 160, 64, 26, "Wählen", ChooseClickKey)
Choice(2, "cmode", ["Halten", "Umschalten"], 894, 160, 116, 26, "Umschalten", 4)
Lbl(2, 694, 194, 70, "Aktion", , 26, CROW)
Choice(2, "cact", ["Taste", "Maus"], 766, 194, 60, 26, "Maus", 4)
edAct := Edt(2, 894, 196, 52, "w")
Btn(2, 950, 194, 64, 26, "Wählen", ChooseActKey)
Lbl(2, 694, 228, 70, "Maustaste", , 26, CROW)
Choice(2, "cbtn", ["Links", "Mitte", "Rechts"], 766, 228, 76, 26, "Links", 4)
Lbl(2, 694, 262, 70, "Position", , 26, CROW)
g.SetFont("s9 c" CTXT)
Choice(2, "cpos", ["Aktuelle Mausposition", "Feste Position"], 766, 262, 146, 26, "Aktuelle Mausposition", 4)
groups["cpos"][2].Move(916, , 104)
groups["cpos"][2].OnEvent("Click", FixedPosClicked)
g.SetFont("s10 c" CTXT)
btnPickPos := Btn(2, 1024, 262, 38, 26, "⌖", PickFixedPos)
edPos := Edt(2, 1066, 264, 66, "0,0")

Card(2, 684, 312, 454, 186, "GESCHWINDIGKEIT")
Lbl(2, 694, 334, 72, "Klicks/s", , 26, CROW)
edCps := Edt(2, 766, 336, 52, "10")
Lbl(2, 830, 334, 62, "Intervall", , 26, CROW)
edMs := Edt(2, 894, 336, 60, "100")
edCps.OnEvent("Change", CpsChanged)
edMs.OnEvent("Change", MsChanged)
Lbl(2, 966, 334, 50, "Halten", , 26, CROW)
edCHold := Edt(2, 1018, 336, 44, "5")
Lbl(2, 1066, 334, 30, "ms", CMUTED, 26, CROW)
for i, n in [1, 5, 10, 20, 50, 100, 200]
    Btn(2, 694 + (i - 1) * 63, 368, 59, 26, n "/s", SetCps.Bind(n))
Toggle(2, "var", "Variation ±20 %", 694, 400, 214, 26)
Toggle(2, "unl", "Unbegrenzt (max. Tempo)", 912, 400, 218, 26)
lbBig := Lbl(2, 694, 434, 436, "", CTXT, 56, CPANEL2)
lbBig.SetFont("s18 bold")
lbBig.Opt("+Center")

; ============================================================================
; Seite 4: Einstellungen (Allgemein | Eingabe + Fenster | Auto-Pause)
; ============================================================================
Frame(4, 92, 96, 320, 340, "ALLGEMEIN")
Frame(4, 420, 96, 320, 340, "EINGABE  ·  FENSTER")
Frame(4, 748, 96, 320, 340, "AUTO-PAUSE")

Lbl(4, 104, 134, 126, "Makro abspielen")
edRunKey := Edt(4, 234, 135, 60, "F1", true)
Btn(4, 300, 132, 100, 28, "Wählen", ChooseRunKey)
Lbl(4, 104, 170, 126, "Aufnahme")
edRecKey := Edt(4, 234, 171, 60, "F3", true)
Btn(4, 300, 168, 100, 28, "Wählen", ChooseRecKey)
Lbl(4, 104, 206, 126, "Not-Aus")
edNotKey := Edt(4, 234, 207, 60, "F12", true)
Btn(4, 300, 204, 100, 28, "Wählen", ChooseNotKey)

Lbl(4, 104, 246, 296, "ZEITSTEUERUNG", CMUTED, 20)
Lbl(4, 104, 270, 130, "Erster Klick nach")
edFirstDelay := Edt(4, 238, 271, 48, "2")
Lbl(4, 292, 270, 40, "sec", CMUTED)
Lbl(4, 104, 302, 130, "Stopp nach")
edStopMin := Edt(4, 238, 303, 48, "")
Lbl(4, 292, 302, 40, "min", CMUTED)
Lbl(4, 104, 334, 130, "Start um (HH:MM)")
edStartAt := Edt(4, 238, 335, 62, "")
btnTop := Btn(4, 104, 372, 296, 26, "☐ Immer im Vordergrund", ToggleTop, CPANEL2)
Toggle(4, "minimize", "Beim Start zum Icon verkleinern", 104, 404, 296, 26, true)

g.SetFont("s9 c" CTXT)
Lbl(4, 432, 134, 296, "Eingabe-Modus (bei gebundenem Fenster)", CMUTED, 20)
Choice(4, "inmode", ["Normal", "Hintergrund", "Kurz aktivieren"], 432, 156, 96, 28, "Hintergrund", 4)
Lbl(4, 432, 198, 30, "Art", CMUTED, 24)
Choice(4, "msgsend", ["Post", "Send"], 464, 196, 48, 26, "Post", 4)
Lbl(4, 572, 198, 30, "Ziel", CMUTED, 24)
Choice(4, "msgtarget", ["Fenster", "Element"], 604, 196, 58, 26, "Element", 4)
g.SetFont("s10 c" CTXT)
Lbl(4, 432, 236, 112, "Klick-Delay (ms)", CMUTED, 24)
edBgDelay := Edt(4, 546, 237, 50, "30")
Toggle(4, "keepact", "Aktiv halten", 604, 234, 124, 28, true)
Lbl(4, 432, 278, 296, "FENSTER ZUORDNEN", CMUTED, 20)
edGameExe := Edt(4, 432, 302, 196, "", false, false)
Btn(4, 634, 300, 94, 28, "Von Inst.", GameExeFromSlot)
Toggle(4, "autowin", "Automatisch zuordnen", 432, 338, 296, 28, false)
Btn(4, 432, 374, 150, 28, "Jetzt zuordnen", AutoNow)
Lbl(4, 432, 408, 296, "Prüft alle 2,5 s auf neue Fenster.", CMUTED, 20)

Toggle(4, "apause", "Auto-Pause aktiv", 760, 134, 296, 28, true)
Lbl(4, 760, 172, 296, "Auslöser", CMUTED, 20)
g.SetFont("s9 c" CTXT)
Choice(4, "pmode", ["Tippen", "Chat (Enter)", "Beides"], 760, 194, 96, 28, "Beides", 4)
g.SetFont("s10 c" CTXT)
Lbl(4, 760, 238, 120, "Weiter nach (ms)")
edPauseMs := Edt(4, 886, 239, 70, "2000")
Lbl(4, 760, 272, 90, "Ausnahmen")
edExc := Edt(4, 854, 273, 202, "", false, false)
Btn(4, 760, 312, 170, 28, "Erkennung testen", TestTyping)
Lbl(4, 760, 354, 296, "Tippen: pausiert bei jeder Taste", CMUTED, 20)
Lbl(4, 760, 374, 296, "Chat (Enter): Enter = Pause", CMUTED, 20)
Lbl(4, 760, 394, 296, "Beides: beides kombiniert", CMUTED, 20)

; ============================================================================
; Seite 5: TASTEN & KLICKS (links Tasten, Mitte Maske, rechts Klickpunkte) - pro Instanz
; ============================================================================
rowKey := []
rowDelay := []
rowUnit := []
rowHold := []
rowFor := []
ptX := []
ptY := []
ptDelay := []
ptUnit := []
ptCnt := []
ptBtn := []

; --- links: Tasten ---
Frame(5, 12, 96, 470, 410)
Lbl(5, 26, 104, 70, "TASTEN", "FFFFFF", 24).SetFont("s10 bold")
btnSeq := Btn(5, 96, 104, 230, 24, "☐ der Reihe nach (1→…→12)", SeqToggle)
Lbl(5, 336, 104, 56, "Runden", CMUTED, 24)
edRounds := Edt(5, 394, 106, 74, "0", false, false)
edRounds.OnEvent("Change", SglChange.Bind("rounds"))
g.SetFont("s9 c" CTXT)
for hd in [[26, "#"], [48, "Taste"], [176, "Delay nach"], [258, "Einh."], [322, "Halten (ms)"], [410, "∞"]]
    Lbl(5, hd[1], 134, 90, hd[2], CMUTED, 18)
Loop 12 {
    i := A_Index
    ry := 154 + (i - 1) * 26
    Lbl(5, 26, ry, 20, i ".", CMUTED, 22)
    ek := Edt(5, 48, ry, 124, "", false, false)
    ek.OnEvent("Change", RowChange.Bind(i, "key"))
    ed := Edt(5, 176, ry, 78, "", false, false)
    ed.OnEvent("Change", RowChange.Bind(i, "delay"))
    ut := Btn(5, 258, ry, 58, 22, "ms", UnitToggle.Bind(i))
    eh := Edt(5, 320, ry, 80, "", false, false)
    eh.OnEvent("Change", RowChange.Bind(i, "hold"))
    ft := Btn(5, 408, ry, 22, 22, "", ForeverToggle.Bind(i))
    Lbl(5, 436, ry, 18, "∞", CMUTED, 22)
    rowKey.Push(ek)
    rowDelay.Push(ed)
    rowUnit.Push(ut)
    rowHold.Push(eh)
    rowFor.Push(ft)
}
Reg(5, g.Add("Text", Format("x22 y470 w450 h30 Background{}", CROW)))
Lbl(5, 30, 474, 86, "EINZELTASTE", "FFFFFF", 22, CROW).SetFont("s9 bold")
btnSgl := Btn(5, 118, 473, 66, 24, "☐ Aktiv", SglToggle)
Lbl(5, 190, 474, 40, "Taste", CMUTED, 22, CROW)
edSglKey := Edt(5, 230, 475, 64, "", false, false)
edSglKey.OnEvent("Change", SglChange.Bind("key"))
Lbl(5, 300, 474, 46, "Delay", CMUTED, 22, CROW)
edSglDelay := Edt(5, 346, 475, 56, "500", false, false)
edSglDelay.OnEvent("Change", SglChange.Bind("delay"))
Btn(5, 408, 473, 58, 24, "? Liste", ShowKeyList)
g.SetFont("s10 c" CTXT)

; --- Mitte: Maske ---
if FileExist(centerPath)
    try Reg(5, g.Add("Picture", "x492 y188 w176 h226", centerPath))

; --- rechts: Klickpunkte ---
Frame(5, 678, 96, 470, 410)
Lbl(5, 692, 104, 120, "KLICKPUNKTE", "FFFFFF", 24).SetFont("s10 bold")
btnPtShow := Btn(5, 958, 104, 178, 24, "☐ Auf Bildschirm zeigen", PtShowToggle)
btnPtOn := Btn(5, 692, 132, 230, 24, "☐ der Reihe nach (1→…→10)", PtOnToggle)
Lbl(5, 1000, 132, 56, "Runden", CMUTED, 24)
edPtRounds := Edt(5, 1058, 134, 78, "0", false, false)
edPtRounds.OnEvent("Change", PtRoundsChange)
g.SetFont("s9 c" CTXT)
for hd in [[692, "#"], [714, "Setzen"], [798, "X"], [858, "Y"], [918, "Delay"], [984, "Einh."], [1044, "Anz."], [1084, "Klick"]]
    Lbl(5, hd[1], 162, 70, hd[2], CMUTED, 18)
Loop 10 {
    i := A_Index
    ry := 182 + (i - 1) * 28
    Lbl(5, 692, ry, 20, i ".", CMUTED, 24)
    Btn(5, 714, ry, 78, 24, "⌖ Setzen", PtSet.Bind(i), "11414A", "BFF3FA")
    ex := Edt(5, 798, ry + 1, 54, "", false, false)
    ex.OnEvent("Change", PtChange.Bind(i, "x"))
    ey := Edt(5, 858, ry + 1, 54, "", false, false)
    ey.OnEvent("Change", PtChange.Bind(i, "y"))
    ed := Edt(5, 918, ry + 1, 60, "", false, false)
    ed.OnEvent("Change", PtChange.Bind(i, "delay"))
    ut := Btn(5, 984, ry, 54, 24, "ms", PtUnitToggle.Bind(i))
    ec := Edt(5, 1044, ry + 1, 34, "1", false, false)
    ec.OnEvent("Change", PtChange.Bind(i, "cnt"))
    bt := Btn(5, 1084, ry, 52, 24, "Links", PtBtnToggle.Bind(i))
    ptX.Push(ex)
    ptY.Push(ey)
    ptDelay.Push(ed)
    ptUnit.Push(ut)
    ptCnt.Push(ec)
    ptBtn.Push(bt)
}
Lbl(5, 692, 474, 444, "⌖ Setzen → im Spiel auf den Punkt klicken · Koordinaten relativ zum Fenster", CMUTED, 22)
g.SetFont("s10 c" CTXT)

; ============================================================================
; Seite 9: START (Startseite mit Kacheln)
; ============================================================================
icKeysB64 := "
(Join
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
)"
icKeys := A_Temp "\Vendetta_ic_keys.png"
try WriteB64File(icKeysB64, icKeys)
icMacroB64 := "
(Join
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
)"
icMacro := A_Temp "\Vendetta_ic_macro.png"
try WriteB64File(icMacroB64, icMacro)
icClickerB64 := "
(Join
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
N17Ypl8AAAAASUVORK5CYII=
)"
icClicker := A_Temp "\Vendetta_ic_clicker.png"
try WriteB64File(icClickerB64, icClicker)
icInstB64 := "
(Join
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
QmCC
)"
icInst := A_Temp "\Vendetta_ic_inst.png"
try WriteB64File(icInstB64, icInst)
icProfileB64 := "
(Join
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
)"
icProfile := A_Temp "\Vendetta_ic_profile.png"
try WriteB64File(icProfileB64, icProfile)
icSettingsB64 := "
(Join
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
)"
icSettings := A_Temp "\Vendetta_ic_settings.png"
try WriteB64File(icSettingsB64, icSettings)

Frame(9, 12, 56, 1136, 58)
Lbl(9, 28, 63, 520, "Willkommen bei Vendetta", "FFFFFF", 26).SetFont("s13 bold")
Lbl(9, 28, 88, 520, "Wähle aus, was du einstellen oder starten möchtest.", CMUTED, 20)
lbHome := Lbl(9, 560, 72, 572, "", CTXT, 26)
lbHome.Opt("+Right")

Tile(x, y, icon, title, desc, cb) {
    Reg(9, g.Add("Text", Format("x{} y{} w369 h164 Background{}", x, y, CBORD)))
    Btn(9, x + 1, y + 1, 367, 162, "", cb, CPANEL)
    if FileExist(icon) {
        try {
            pic := Reg(9, g.Add("Picture", Format("x{} y{} w64 h64", x + 152, y + 24), icon))
            pic.OnEvent("Click", cb)
        }
    }
    t := Btn(9, x + 2, y + 100, 365, 26, title, cb, CPANEL, "FFFFFF")
    t.SetFont("s11 bold")
    Btn(9, x + 2, y + 126, 365, 22, desc, cb, CPANEL, CMUTED)
}
Tile(12, 122, icKeys, "Tasten && Klicks", "Tasten und Klickpunkte im Takt drücken", (*) => ShowPage(5))
Tile(395, 122, icMacro, "Makro-Recorder", "Abläufe aufnehmen und abspielen", (*) => ShowPage(2))
Tile(778, 122, icClicker, "Auto-Clicker", "Schnell klicken mit eigener Taste", (*) => ShowPage(2))
Tile(12, 300, icInst, "Instanzen", "Mehrere Spielfenster gleichzeitig steuern", (*) => ShowPage(8))
Tile(395, 300, icProfile, "Profile", "Einstellungen speichern und laden", ProfileMenu)
Tile(778, 300, icSettings, "Einstellungen", "Tasten, Eingabe-Modus und Auto-Pause", (*) => ShowPage(4))
Tile(12, 478, icMacro, "Rappelz Erweckung", "Stats automatisch erwecken bis zum Zielwert", (*) => ShowPage(10))

; ============================================================================
; Seite 10: RAPPELZ ERWECKUNG (Logik steckt in RappelzErweckung_Lib.ahk)
; ============================================================================
pages.Push([])
Frame(10, 12, 96, 560, 236, "ABLAUF")
Lbl(10, 28, 126, 528, "Ein Schritt pro Zeile:", CMUTED, 20)
Lbl(10, 28, 146, 528, "drag VON NACH · click P · rclick P · dclick P · hover P · key TASTE · wait MS", CMUTED, 20)
edErwSteps := Reg(10, g.Add("Edit", Format("x28 y172 w528 h84 Multi WantReturn -Wrap VScroll -E0x200 c{} Background{}", CTXT, CEDIT)))
DarkCtl(edErwSteps, "DarkMode_Explorer")
Btn(10, 28, 262, 170, 28, "💾  Speichern", (*) => ErwSave())
Btn(10, 206, 262, 170, 28, "↺  Neu laden", ErwLoadUI)
Btn(10, 384, 262, 172, 28, "⚙  .ini öffnen", (*) => Erweckung.OpenSettings())
Btn(10, 28, 296, 528, 28, "📋  Vorlage: Enhance-Fenster (Enhance klicken + Tooltip lesen)", ErwTemplate)

Frame(10, 12, 344, 560, 328, "LOG")
Btn(10, 382, 352, 84, 24, "Kopieren", ErwLogCopy)
Btn(10, 472, 352, 84, 24, "Leeren", ErwLogClear, , CREDTXT)
edErwLog := Reg(10, g.Add("Edit", Format("x28 y384 w528 h276 Multi ReadOnly VScroll -E0x200 c{} Background{}", CTXT, CEDIT)))
edErwLog.SetFont("s9")
DarkCtl(edErwLog, "DarkMode_Explorer")
DllCall("SendMessage", "ptr", edErwLog.Hwnd, "uint", 0xC5, "ptr", 0x7FFFFFFE, "ptr", 0)      ; keine Längenbegrenzung

Frame(10, 588, 96, 560, 296)
Lbl(10, 602, 101, 90, "ZIELWERTE", "FFFFFF", 22).SetFont("s10 bold")
Choice(10, "erwart", ["Erweckung (Awakened)", "Identifikation (4 Slots)"], 700, 100, 214, 24, "Identifikation (4 Slots)", 4)
groups["erwart"][1].OnEvent("Click", (*) => ErwArtSwitch("Awakened"))
groups["erwart"][2].OnEvent("Click", (*) => ErwArtSwitch("Identification"))
erwArt := "Identification"
lbErwHint := Lbl(10, 604, 126, 452, "", CMUTED, 20)
btnErwView := Btn(10, 1056, 125, 76, 21, "✎ Text", ErwViewToggle, CPANEL2, CMUTED)
btnErwStat := Btn(10, 604, 150, 226, 28, "", ErwStatMenu, CFIELD)
btnErwStat.Opt("+Left")
Btn(10, 830, 150, 18, 28, "▾", ErwStatMenu, CFIELD, CMUTED)
Lbl(10, 854, 150, 28, "Min", CMUTED, 28)
edErwVal := Edt(10, 882, 153, 46, "")
Lbl(10, 936, 150, 30, "Max", CMUTED, 28)
edErwHi := Edt(10, 966, 153, 46, "")
Btn(10, 1020, 150, 112, 28, "＋ Hinzufügen", ErwAddTarget)
erwText := false, erwRows := []
lvErw := Reg(10, g.Add("ListView", Format("x604 y184 w528 h96 -Multi -Hdr -E0x200 +LV0x10000 Background{} c{}", CROW, CTXT), ["", "Stat", "Bereich"]))
lvErw.ModifyCol(1, 28), lvErw.ModifyCol(2, 350), lvErw.ModifyCol(3, 124)
DarkCtl(lvErw, "DarkMode_Explorer")
lvErw.OnEvent("Click", ErwRowClick)
lvErw.OnEvent("DoubleClick", ErwRowDouble)
lvErw.OnEvent("ContextMenu", ErwRowMenu)
lvErw.OnNotify(-12, ErwRowDraw)
lvErw.OnNotify(-155, ErwRowKey)
edErwTargets := Reg(10, g.Add("Edit", Format("x604 y184 w528 h96 Multi WantReturn -Wrap VScroll -E0x200 c{} Background{}", CTXT, CEDIT)))
DarkCtl(edErwTargets, "DarkMode_Explorer")
Btn(10, 604, 285, 92, 28, "✎ Ändern", ErwChangeTarget)
Btn(10, 702, 285, 104, 28, "✖ Entfernen", ErwRemoveRow, , CREDTXT)
Btn(10, 812, 285, 112, 28, "↶ Rückgängig", ErwUndoClick)
Btn(10, 930, 285, 70, 28, "Leeren", ErwClearTargets, , CREDTXT)
btnErwRg := Btn(10, 1006, 285, 126, 28, "☰ Min/Max", ErwRanges)
erwRg := ""
ErwSetStat(Erweckung.StatOf("Critical Power"))
Lbl(10, 604, 318, 70, "Treffer", CMUTED, 28)
Choice(10, "erwmode", ["alle", "mindestens"], 676, 318, 110, 28, "alle", 6)
edErwMin := Edt(10, 912, 321, 44, "2")
Lbl(10, 962, 318, 120, "Ziele", CMUTED, 28)
Lbl(10, 604, 352, 100, "Max. Versuche", CMUTED, 28)
edErwMax := Edt(10, 706, 355, 64, "100")
Toggle(10, "erwinf", "∞  Unbegrenzt", 778, 352, 128, 28)
Lbl(10, 922, 352, 116, "Warten vor Lesen", CMUTED, 28)
edErwWait := Edt(10, 1040, 355, 56, "600")
; jede Eingabe merkt sich die Seite selbst (kurz nach dem Tippen)
for c in [edErwSteps, edErwTargets, edErwMin, edErwMax, edErwWait]
    c.OnEvent("Change", ErwTouch)
for c in groups["erwmode"]
    c.OnEvent("Click", ErwTouch)
tg["erwinf"].OnEvent("Click", ErwInfClick)
Lbl(10, 1102, 352, 30, "ms", CMUTED, 28)

Frame(10, 588, 404, 560, 268, "STEUERUNG")
Btn(10, 604, 440, 260, 34, "⌖  Kalibrieren", ErwAction.Bind("cal"))
Btn(10, 872, 440, 260, 34, "✓  Punkt übernehmen", (*) => Erweckung.CalTake())
Btn(10, 604, 482, 170, 34, "🔍  Test (Stats lesen)", ErwAction.Bind("test"))
Btn(10, 783, 482, 170, 34, "◐  Hintergrund-Test", ErwBgTest)
Btn(10, 962, 482, 170, 34, "📂  Log-Ordner", (*) => Erweckung.OpenLogs())
btnErwRun := Btn(10, 604, 524, 349, 40, "▶  ERWECKUNG STARTEN", ErwAction.Bind("run"), CACC)
Toggle(10, "erwbg", "Im Hintergrund", 962, 524, 170, 40)
tg["erwbg"].OnEvent("Click", ErwBgClick)
btnErwRun.SetFont("s11 bold")
lbErwKeys := Lbl(10, 604, 572, 528, "", CMUTED, 22)
lbErwStatus := Reg(10, g.Add("Text", Format("x604 y598 w528 h66 c{} Background{}", CTXT, CBG), "Bereit"))

; ============================================================================
; Seite 8: Start (Instanzen-Tabelle + Presets)
; ============================================================================
n0 := pages[8].Length
Frame(8, 12, 96, 1136, 190, "INSTANZEN")
frBorder := pages[8][n0 + 1]
frInner := pages[8][n0 + 2]
Btn(8, 180, 100, 96, 26, "＋ Instanz", AddSlot)
Btn(8, 282, 100, 96, 26, "－ Instanz", RemoveSlot)
Btn(8, 560, 100, 32, 26, "▲", ScrollRows.Bind(-1), CPANEL2)
Btn(8, 596, 100, 32, 26, "▼", ScrollRows.Bind(1), CPANEL2)
lbRowsInfo := Lbl(8, 636, 100, 180, "", CMUTED, 26)
Btn(8, 850, 100, 130, 26, "↻ Aktualisieren", RefreshWindows)
Btn(8, 986, 100, 150, 26, "⚙ Auto-Zuordnen", AutoNow)
g.SetFont("s9 c" CTXT)
for hd in [[30, "Name ✎", 86], [120, "an", 44], [168, "Fenster", 200], [440, "Tasten", 128], [572, "Klicks", 128], [704, "Makro", 128], [836, "Stand", 130], [1024, "Start", 50], [1078, "Stopp", 50]]
    Lbl(8, hd[1], 132, hd[3], hd[2], CMUTED, 18)
g.SetFont("s10 c" CTXT)
mRows := []
Loop MAXROWS {
    i := A_Index
    y := 156 + (i - 1) * 44
    r := Map()
    bg := Reg(8, g.Add("Text", Format("x20 y{} w1110 h38 Background{}", y - 4, CROW)))
    mk := Reg(8, g.Add("Text", Format("x24 y{} w3 h24 Background{}", y + 3, CROW)))
    r["mark"] := mk
    ed := Edt(8, 30, y + 3, 86, "", false, false)
    ed.OnEvent("Change", RowCall.Bind(MultiRename, i))
    ed.OnEvent("Focus", RowCall.Bind(SelectSlot, i))
    r["name"] := ed
    r["act"] := Reg(8, g.Add("Picture", Format("x120 y{} w44 h22", y + 4), swOffPath))
    r["act"].OnEvent("Click", RowCall.Bind(MultiToggle, i))
    r["actOn"] := -1
    r["win"] := Btn(8, 168, y + 1, 226, 28, "", RowCall.Bind(PickWinMenu, i), CFIELD)
    r["win"].Opt("+Left")
    r["win"].OnEvent("ContextMenu", RowCall.Bind(WinCtxSlot, i))
    a1 := Btn(8, 376, y + 1, 18, 28, "▾", RowCall.Bind(PickWinMenu, i), CFIELD, CMUTED)
    kl := Btn(8, 398, y + 1, 38, 28, "⌖", RowCall.Bind(MultiPick, i))
    r["keys"] := Btn(8, 440, y + 1, 128, 28, "", RowCall.Bind(PickPresetMenu, i, "keys"), CFIELD)
    r["keys"].Opt("+Left")
    a2 := Btn(8, 550, y + 1, 18, 28, "▾", RowCall.Bind(PickPresetMenu, i, "keys"), CFIELD, CMUTED)
    r["pts"] := Btn(8, 572, y + 1, 128, 28, "", RowCall.Bind(PickPresetMenu, i, "points"), CFIELD)
    r["pts"].Opt("+Left")
    a3 := Btn(8, 682, y + 1, 18, 28, "▾", RowCall.Bind(PickPresetMenu, i, "points"), CFIELD, CMUTED)
    r["mac"] := Btn(8, 704, y + 1, 128, 28, "", RowCall.Bind(PickPresetMenu, i, "macro"), CFIELD)
    r["mac"].Opt("+Left")
    a4 := Btn(8, 814, y + 1, 18, 28, "▾", RowCall.Bind(PickPresetMenu, i, "macro"), CFIELD, CMUTED)
    r["dot"] := Lbl(8, 836, y + 2, 16, "●", COFF, 26, CROW)
    r["dot"].SetFont("s13")
    r["st"] := Lbl(8, 854, y + 3, 116, "Gestoppt", CMUTED, 24, CROW)
    r["go"] := Btn(8, 972, y + 1, 48, 28, "▶", RowCall.Bind(MultiGoStop, i))
    r["sk"] := Btn(8, 1024, y + 1, 50, 28, "—", RowCall.Bind(MultiKeyStart, i), CEDIT, CKEYTXT)
    r["xk"] := Btn(8, 1078, y + 1, 50, 28, "—", RowCall.Bind(MultiKeyStop, i), CEDIT, CKEYTXT)
    r["state"] := ""
    r["all"] := [bg, mk, ed, r["act"], r["win"], a1, kl, r["keys"], a2, r["pts"], a3, r["mac"], a4, r["dot"], r["st"], r["go"], r["sk"], r["xk"]]
    for c in r["all"]
        c.rowN := i
    mRows.Push(r)
}
sbCtl := g.Add("Custom", "ClassScrollBar +0x1 x1134 y152 w12 h122")
DarkCtl(sbCtl, "DarkMode_Explorer")
Reg(8, sbCtl)

; ============================================================================
; Untere Leiste (immer sichtbar, schlank)
; ============================================================================
; --- Gespeicherte Presets (Liste direkt im Fenster, ueber der Statuszeile) ---
profBox := g.Add("Text", Format("x12 y514 w1136 h160 Background{}", CBORD))
profIn := g.Add("Text", Format("x14 y516 w1132 h156 Background{}", CBG))
lbProf := Lbl(0, 26, 522, 300, "GESPEICHERTE PRESETS", CMUTED, 20)
lbProf.SetFont("s9 bold")
lbProfHint := Lbl(0, 540, 522, 594, "", CMUTED, 20)
lbProfHint.Opt("+Right")
lbProfHint.SetFont("s8")
lbPresets := g.Add("ListBox", Format("x26 y546 w1108 h80 +0x100 -E0x200 Background{} c{}", CROW, CTXT))
lbPresets.SetFont("s10")
DarkCtl(lbPresets, "DarkMode_Explorer")
lbPresets.OnEvent("DoubleClick", ProfileLoadSel)
g.SetFont("s10 c" CTXT)
pb1 := Btn(0, 26, 634, 112, 30, "📂  Laden", ProfileLoadSel)
pb2 := Btn(0, 144, 634, 124, 30, "💾  Speichern", ProfileSave)
pb3 := Btn(0, 274, 634, 96, 30, "＋  Neu", ProfileSaveAs)
pb4 := Btn(0, 376, 634, 138, 30, "✎  Umbenennen", ProfileRename)
pb5 := Btn(0, 520, 634, 112, 30, "🗑  Löschen", ProfileDelete, CRUNBG, CREDTXT)

; --- Statuszeile + START/STOP ---
sepLine := g.Add("Text", Format("x12 y682 w1136 h1 Background{}", CPANEL2))
lbStatus := Lbl(0, 16, 692, 860, "Bereit", CTXT, 28)
lbCount := Lbl(0, 16, 728, 250, "", CMUTED, 20)
lbMs := Lbl(0, 270, 728, 190, "", CMUTED, 20)
lbCps := Lbl(0, 462, 728, 80, "", CMUTED, 20)
lbKeys := Lbl(0, 546, 728, 330, "", CMUTED, 20)
btnClick := Btn(0, 888, 690, 128, 52, "START", StartCurrent, CACC)
btnClick.SetFont("s11 bold")
btnStop := Btn(0, 1024, 690, 124, 52, "■  STOP", StopAll, , CREDTXT)
btnStop.SetFont("s11 bold")
profCtrls := [profBox, profIn, lbProf, lbProfHint, lbPresets, pb1, pb2, pb3, pb4, pb5]   ; nur auf MAKRO & CLICKER sichtbar
bottomCtrls := [profBox, profIn, lbProf, lbProfHint, lbPresets, pb1, pb2, pb3, pb4, pb5, sepLine, lbStatus, lbMs, lbCps, lbCount, lbKeys, btnClick, btnStop]

; ============================================================================
; Mini-Icon (ersetzt das grosse Fenster, solange etwas laeuft)
; ============================================================================
faceB64a := "
(Join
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
)"
faceB64b := "
(Join
iVBORw0KGgoAAAANSUhEUgAAAGgAAACACAYAAADnCyxOAAA/wklEQVR42u19eXxU1dn/9znnLrNlMlkggYQgq4AiqBWL4sJbN9zR
F6XWUrXVVltxrVpb92q12traultcalG7uCKiqFgFWZRNyy5bICQhZJ2Zu57l98eEGDDBBEH99fX5fOYzuZk7d8493/vsz3kO8A19
Q9/QN/QNfUNfDdH/4fHqbwDau2OhvQyK/r8MEO3m518GB+mvE2j0Ff8OfcHjPQmO3sXn+qsCjL7ka1M3/qYunEfdBETv4n+6i+d3
BeCvNUDUBVA6eqcOjjs4V1O76eg6QNR+IqkjIHb+W+/inM5A3ONg0ZcATGeT3slL5z7X7c6vrGQAgKqq3HFNTe69rq5r4+/R49MJ
Ky3VKCvLHSeTGqmUbge3Bkh3ApjqBmh7DCjaw8B0JoK2/806AORTMCorGaqqCDU1hLo6gucRGiYTrs4Qtm0j1NcTGhpy12xqyr37
futvnNHB0J4HbDs3STkggMJCjaIijeLi3PE9CY3C+zT69FFt4LUH7lPQ1E7cpTrhvj0KFO0ljtn51Q4YzaBBaGpiaGkhLFzIUFdH
2HIRw9UZwqpVDA0NhNpahpaxhKOaaGxzMzktLaSDkaQyAakDWkin0wQAXiZDAKAzA3YYDyXWagCIJBI5lszL0+yjpAYAlrA0WUt0
LJnUs/LzNRb3U7BfzYEyaJBCcbHGlCmqDbShQxVSKdUJWOpzxOIXAon2INfsAhQwaM3Q1MSwYgVDTQ1h03iGUzdwrFnDUFvLcOCB
7NBNm5gORpLov4251dVMZwaQKqlhOuxH2smQt62OoSIk7RQSXCcHTIkgoAzbj3egaGMOnFpDIxrTFItpYDOoLl/Z8bhm+XWKqhKa
jISOltYqvr5M8cLlKpZM6lnrRkqUzFFtgE2dKjF8uNoJLNUOoJ2B2iMgGXsBHNYOnE+BeeEFngOlF0cmw2BU8bFbtrB03b5cDkgw
Z7nkDT1HMLduHdeb8phOxpj2GlkQFLJSt4ZUxGZGsU2hTDLNPYIZ5gDykgS0QCtvRw7iEQ0vD2gEyG7R4L4mSRpZQ1tFlqKmbbo2
Wqgss1lTwlDpaqaobL2KOANkI+rUkHiNivXqJY2PIio5YKN8s6BAwrIUUimJRx5R2HiCRIVWIKhWoGgnoFQHwFB3QaIvCM72Y7YT
OJ8CM2sWx/jxHAsXcqwYyg8tftcIy8u5sybGZWGUu+Z6rms4V6bBCw3GJRQPbZvprMmU3cxCrblmxBBEKWYS0yzNdBAhBD4hEiEd
BAQAImJ85l4MT2iyLA3L0vB8TZan4VnajGrV4nmaZJ5CECqrwJIkA2VJkiwVqEZWJimdURRKGUVE8IwrY+VZadb1kwsOlgLLl0uM
Hi3buGr0aAmCbAVKA5AdcNNucdLuAtSZnuGAZmhs4pg1i2PpeI7DZxoYNoyPWsiNdJQbwlpuuIChwh6GbzDew80aAddc+bYRasXz
4iEPdci1iPKQKaZFyKOMMa0VE0QMoUGaKQaDkw5DAs8BIwXf6V4CcINrSKHJNDWEpcGEJmLKkFJDKeXZTJFhSiOTVWSYkpRSrp0Q
pJqUZUQFi8SEzepk4zZLMMMSUUSE4XGRcA2RGpEWby5fLjFunMDUqRJnnSVyoo9kK/eoXYi9LoNEuwkOdtIzvJVrOCorOWbM4Dj4
YBPzS41R5TlgQtFkum6D6RXmmz3crOFbphlktZkXD3mQFmYYs3gEzNCS8RCOAWYzwRi3peDaMJjUioE0MzRnWigGLQjgpHluPOoz
AAHMkJokNAypIQ1NgAaREsQUKFCGZgqhUIIbkpSSxG1pgoRnhNIUJEhI4dpSWF5U8DiFET8MG01bsOqmMD4iEealUuGH6bTAli0C
c44VOH6uyHFTG0iyi7ppjwPUMThz5xp4fbSB/f5hji0rM5qIzEywj+nUV1peYb6ZUsLylGflEcyAhBkq27RDboYqMIXShm1xQ0AY
BrO51sQl05yHmmtoDq2ZoQWTxJnWkoFsAgcZQhAMA5KIIET7+9Fccy0MaEhoaNkKkFSauAKXipQlOYQURIoUSWlqAaWkEXAhEApm
IDRBQgQ6YIyHnjJCuzASRLgZNGW9kDcFQZwnwySPhQtakiFOVyFmzhQYP150ApLqgpO7WwDtyhjg0JrjhRdMHHusgRdfNEcljzFb
pGNmCrUtG7dZsR5Fluc22VEVsXwEtu3DCpmyDIIZglsGwVRMGxQoU3NmkMG5FjAIxG0S5oBkPJFncfOowvyezCDW2+TJAq6TSmsy
tOaFTPckran97WiCblC0VRNJTaSFgvokkDVSabXBcdOrs0FLZcZz0l4QCo1QGiQ4SAoFwWQgNGOh1Dw0FEJBIrDICnxbB2aAwE8w
3/YSflS2BE1uEMRLpZ9IJsNFBQUBwjDEG28InHWWQEGBaAVIdmDp7XGAdjYIeBs4c+caGD7cxIvM/BbbZrXss9nK1nA7n5TtJuO2
jSDiZyM2N7ORQJLNOdlkWBYnWGGoLNLKihim3S9mJQYnY6nRqVivCpN6xUnHE1BFEag8TsQ4wIlah0H0uTexw93rT4+k1kprrV0N
R4LCDDO3bhGqtirQ9fOa07ULtqYbW4TvgYyAwALwMJBk+CaYLyXzpSF8q8XzvaTp5YXktZhRPxaafrKP7y8iChGPB3jjDYGLLgpB
JHYh7j4XJNpN0bbdIODYWGlgSoWJgU9b32JHWs1lpp01fDvZUh9JmzpiBzzKDYoEZEaYcKKAEQHIBqfIyLxY0allBRVDbdavp5Z9
okznG1rbjIiIvvxMiNYaoVLS03BayKjeBGP9ew3Ohhmb6qqblMqSNjwZuj4sw7VgeDL0PD8KN8pjrpP1PcPnfnGZ6y+uqPARhiEW
Lw4xfnzYKu464qQ9DlA7cMDR2GjgqadM9OpljbKPsJqK19kZ3TuSbKmPpAvtqN0oYkyzqNZBTDMjqrWIjcjPK/5+357Dhpl6WL4K
+9qM7K8CjK6GwIWUygE11BjR5W9sc5b9s3LrhoyUGWLaVRyO9KSbSEUcv9HyXGQcw+d+jyGGt2hJfx+fxAJcUBmib4UASAIQn2PZ
7TZAHekdAy+8YKKiwhrr+1Z1bamd1nXRvKgRTTM7akdFTDlBnIHHuKLEBUPKB5yStI8oEN4wm1GEfV1R2QV3CaVUhpublilz7r2r
Ni9am/EbScusikazce26IUWyTtb3EsnebkEzeQv89wJUVweYPDloFXXd5iL6Qtzzh5SFnlX2gQdW2nW6XyRZuz7WnGfGbGHEFYK4
re3Ehfv1Hnxqwjo+P/D2Nzkz8F9AWmu4xLauMBOvX71w7Zwmz21RWmelncxGvW2OFxpOHvVwe5XU+LN69/ZRXR3gsNHh7nARdYN7
2hsGbdwzqqos0pi/KpJpjMQiedEY0zxOoUwoIfKeOXrY8f3dlvEMsP4/Y5gukZBSNUXz3j/9g1V/dYBmcqxsEPMy+enQaSnRTs9k
0l20ZImPhga/Ay5SXQGIddMPynFSUxPD0vEc80uNdJQbTn3EivEiy/fI9gMV0TqInb1fed9+bstpnOi/EhwAMDhnKTcz+rcHDjmE
ScS4qSIRRCNej0JLOSkz09Jiju3fn+PUUznmzs1FWT6bnNwlsW6DA02YNYvjlIV8VHkuQuAV5psy5VoRLm2u/ahmRvTcosRRHIjg
v5wMzvgwCsZwibgr/GiAwPbcZjufw3LC0GxOJg188AHHxx8z6B0CyZ2l9bsN0I5mtgbDpk0M69axsMd67sIzUmnDjAS+xUIV4QaL
xEDxuJsdup1ztNb/1SBFfW/gKfv0KueWHeGujkRC0/JNbqqwh5FdoQwMG8Zxzjm8NTNMnaT0uw1QxynqykqGCy5gxwwbxp14nCsR
GNJuMIPQsEKmLDBunzSgpCwCWdx2of9SEbedLM6MU0sS+zGICOfKDi1YvvKsVLrZdEgZo9YWcaxaxbBwIWutqejyhHRTB2lCVRVh
1SrWsraIO6uVUVBcYAQEk/uwOCebSWGPTSUGmIzx9lbPfzMREXqpcJBJLBJyy7Z9siJSmH5+nqHinIc91nOsW5fLHGt0Sw+xbvlB
GoSPP24TbyrOue86RtTgRmgHppBkCUV2HxL923NNRxyktYbWGowxEFHb8dfFjCYicM7bxvZ5lJBhRXnEzOfStwIdWCotTSkcQ4nA
cDbHOYYN49hyEWutpeiyiDO6aSTkagdOqmLO+/VcF3AuRcYgD6ZiMLllmAkDsTwZlINRpzc/b/58zJk7F5WVlaiprYVlmujRsyd6
9+qFgw86CKMPPRTRaPRL54JFixfjgw8/xKrVq1FbW4umpiakUimUl5fjkIMPxtijj0ZhYWHHYo4QOaJnqmSjG24zGDM5U2aWArPQ
YNxPRPmhm9ay+efFGVrYzq6LbgeS7m7FJ2v3MrFxo4nCQuvQ2bOjDdER0QbdHI+0+EkyvKTFjBSIp0YXJ/v9vjxxscnIbH9BpRSe
njoVjz/5JLZs2QLG2GeeTCKCUgq2beOE447D9845ByNHjNhrnEVE2LJlC5557jm89PLLqKmt7XBc24lzjvGnn47LL70UxcXFn/l8
nrJeu2Tp2neUFo2WsJpgGs3ab077SZEpreqX/bDHKg+ZjI8zxgcAiU6c1t3lIE2omkuoq2M6GElu3Treo9g2ENdcBFEjUNJgEuaw
mFnAoY322NfU1uKnl16KZcuXg4hAROjZsyf2GzoUsXgclmWBiOAHAZoaG7Fq1Sq8+PLLeHnaNHx71Chc/4tfYPCgQXsUHNd18cc/
/QlTn3kGnu8jPz8fI0eORHl5OSzLgm2a8HwfQgisXr0aGzZuRBAE+Oe//oUZr7+O22+7Dccfe+wO1ywlWUYaJg/IDJkwuOMZ4Jrr
+giT/aoY1tYyOE5OVdBnuKjbIu6zxSE1NYREgkR/m+lNeSy0iUGluTQZN1xlaNs0RqQSpYx9mjjbsGEDzpk0CQ0NDbAsC4eOGoWK
igpordHY2AitFPLy8lBaWop9Bw3CsGHDUFhYiOrqarw3ezbeevttnDlhAi6/7DL86IIL9gg3LV++HJddeSVMy8LPfvpTHHnEERg4
cCDCIMB/li3D8hUrsG3bNmQdB0IIDBkyBGPGjEF1dTVmz5mDdDqNy6+8EnfecQdOO+WUtuvmKdXTkLB8xgyplKFiFudgTIFzZ7PJ
MXYs4dEy1h1HlboQ4uEADGht4JFHLMRikaElJdHmWCxue3l5FKqkEEGKW5GUFrrwHweXn9mf5AgiQjqdxoSJE7Fh48YdRB3nvFPx
xhnDwEGDcNwxx+Dkk05Cv379sGnTJjz+xBNwPQ+33XwzOOe7Dc606dPx4ksv4Yfnn4/DDzsMNbW1eOmll/D6zJlYvmIFhBC562u9
w2O9fXw7Gzx/e+opHHzQQQCATCiyZ6/cdn+NL2uIWGOg3CbN482ebaSLrIZMGeDOOuAAD0L4KCgIW0Wc7CCR12WAtusfA1qbuBk2
elbZQ3r50WajMWHDypPk5VuMUqFlpuxAFr1ycN8f9GSqL4jw82uvxSvTpu1wkztbRbviCK01Dhs9Ghf+8Ic4bPRo1NTWYsuWLTjo
wAN3C5wVK1eitrYWY48+GmvXrcP9DzyAGW+8ASllpzpq+0MFAIyxz4y5pKQEr02bhlg0ilBKdeWmzMNztqXXKS4bLZ81OcxsThVm
WoKm4kwRrXXmDxnigTEfffuGAMKdotufMRSMLltwTU0EpICjmkg1N7MgKGTMF4ykYppFGQ8Vtw1uRFSYAuNYunQppr36KgCgV2kp
xhx+OCoqKlBaWgrHcVBXV4e169Zh27Zt2Lx5M2q3bm2biPYTNHfePMydNw+jRo3CDb/8JQ4cOXK3uWfI4MHo27cvbr39djz73HOd
AsMYQ1nv3ujXrx9KevbEwIED0au0FEIIZLJZrF+/HnPnz8eKFSuwdetWPPX00/jJhReCEdHBqbzCOdtaNoIxjjhjMdHCVFOEedvq
mM4fSaivIrSWinVgyendL1xsaSFcbdChszexhugIKnVrqNEIWUzHmc88ziTnvexIzKBcAu7hRx/Ftw4+GD+75BJ8+9BDOxRpYRhi
+YoV+Pe77+KVV19Fc3Mz0un0Z4ACgAULFmD8mWfi+uuuw/e++93d0kXLV67EZVdcgc1VVR2bypaFkpIS9OzRA2MOPxxHH3UUBg0c
CNM0Oxz/xspKPPzoo3jiiSfwowsugME5FZk6RlpzQxss9F1umIyFhs1QkSKxahtDtIGQyeSMri6oId4FEzunh664giObNcq3bTMa
m8g2k7ZtQ0SU9KOSIjFSLDYsGe0xLmWOcrJZak6ncetNN6G8rKxzL5kxlJSU4NBRo3DC8ccj6zhYsXJlp0+2Ugrv/PvfcBwHh40e
3a0Q0r/ffRc/vOgiNDY1dfh5LBpFfiqFI8eMwWWXXooTjjsOxcXFbWKtI8rPz8d3xo7FsP32w7p167DPPvtAGGbT81ua1kDD08zw
yZE+uPJFoIN434yo2bpVgDGBZ4dK3HLLzom7LgO0UxZVM5y13EAQGGVNg810ZqtFzI0oYUYkj0Q5VIwzFTutV6r/iAjbLxqJ0MgD
DujW0x2PxXDEmDE4cdw4rFmzBlWdPOVEhMVLloAxhlGHHNKla3/08cf40Y9/jDAM0fkKlR647ZZb8IPvf79TZ7Qz6lNejv79+kED
aJKo+2ddZhUp5SnAJ6192HYg4unQyGbDbc3NAs3NEgcfrLoCUNfTDTU1hIYGEjXbGCpCQjyfEAlI6ywDJ5KSs0LLiHLG6IuYwn0r
KvDklCm46YYbYFlWp+dNeeKJXU54e0Pj2b//fYdzaSeuOO2UUzDtpZdwxOGHf7HwEIB8popIEpOaMyk4iYhBWnoEt4ByKzDOADxv
j0SzO7b0DgO0U0haeKSDCEHlkRaKaS1YyuCxPeVIfvfsszH1r39FaUlJ2/969+6NgQMHQkqJww87DKZpdila8J2xYxGPx1FUWIij
jzyyzUw3TRM33XAD7vrNbxCL7ZmhM6ltcMEM7TGbfIZAUtjCmHbd3DweuJ51J7PNurXCs6kpty7HdQi+R2DEchwkCMSpxGQFezIo
s/9+++GZv/0Ng1qjCFu2bMGQfffFwvnzcd+993b5Ot/5n//B3Nmzcflll+G9OXMgwhDRaBSPPPQQvnv22Xs8hMTBSXObYHBCxCDk
SUJPQVrk1jKhYTJ1tWin69Hs1uWGXiZDukSQjiVzKwu4QVpzZmjBoBTtjmho/9qZepWW4q+PP46hQ4bkHM1XX8UTTz3V7UlbuHAh
brrlFkgpEY/H8fhjj2H0oYd2ezyfRxGOaIHJrO1OX271RRyBm0+6LENjm5t3XCH4BdcH7XgR/yQC5gBuAWmVIRkxSPmcwEBSSiKC
0VWEqrZswXuzZ2PV6tUQQuQGYxgYOHAghu+/P/YbOrRNFKVSKUx59FGcfc45qNy0CQ8+/DD+98wz0btXr65GRfGLX/2qLRD72MMP
Y+SIETuIwdraWsydPx+ffPIJmpqb275X0acPRhxwAL510EG7tOi2k6lVNI+TuU0p0sQpajByPEmw20311RmC6FrhDutyLC6n2D5d
arh9bSgPSXNBMEBmpqmH47q7vIEt1dX42WWX4Zjjj8fv7r0X69evRzQSQX4yicbGRrz04os4a+JEHHbkkfj1HXdgw4YNAICCggL8
5dFH2yysufPnd/mprq2pQU1NDQDg7jvvbHN2XdfF01On4rQzzsCR//M/ePSxx7BmzRrkJRLITybR3NiIf/zznzh30iSccPLJmD5j
xi5Ne2IM9fX10CDSBEKritRRn0q36yDs/RV2yCm8FBB4ZEMTYxySgyKRCL0x4zWcftppHX5v0eLFuOTSS2FZFn575504+cQTEYYh
1q5di6rqahx44IHoUVyMvhUVWLhoEZ5/8UWceOqpOOnEE3HN1VejvKwMv73zTlz0k58gCAIEQbBLSw8AgiBAxnEgpcS53/sejj/u
OIRhiKenTsWfH3gAffv2xQ++/30cccQRkEJg5apVCIWAZZq44PzzUVRUhNWrV+MP992HK666Chs2bMBPL764Q/G3cuVK1LekgVgf
QAiSnIj7jG0vndFhP3LcpdSdwtFuADQZGFtFWJA7CqM+MRgEL8ytzTEVODPxn2XLcMLxxyMS2bGgZ/Pmzbjk0ktRVFSEx//yF2yq
rMTFP/sZ5s6bB8/zdohzERH2HTwYRx99NMafdhr+/q9/4YSTTsLtt92GcccfjzPHj2+LRGzatAkDBgzo1IL7+D//QUlJCfr364df
XHstPlm7Flf+/OdoaW7GLTfdhGw2i2nTp+M3d92FxqYmGManUyKEwH777YdJ3/se7r/vPtxx553445/+hB7FxZjwv//7md+a+uyz
+Pm11wLrmgl2Bw+2k6E2SFpaaE9x0KcXamoiLSTt+C0TMHOWCwAcfdRRuOPOO3HbLbe0PWWe7+PSyy9HEAR45MEH8cgjj+BvzzzT
9nlHAdSVq1Zh1erV0Fpj2NChAIDLr7wSmVtvxYU/+hEcx0FeXh4WfPBBpwCtWr0almWhrKwMN/zyl6javBkTJk6E4zjYb9gwXHPt
tVDtjIGdo+ycc6xcuRLX33AD/vXCC3jwz3/GylWrcOvtt+OAAw7AvoMHt537wYcfwjCMHQDeARzPI0QS3Tfb97SJecSYMVi3fj0e
euQRoHXib/31r7Fi5UpcdOGFeGXaNDw9dWqXLKTt5yxfsQLZbBYAcNuvf43ioiIM2XdfaK2xfsOGTq+1es0aFBcVgVrHdffvfgfH
cQAAy5Yvh1Sqy5bawkWLMPnKK/GL665DEIb42eTJuXyW1li9Zg0uv+oq/PhHP9rjrVuMvVFw8Zvbb8e5kyZh1jvvgBsGFi5cCM45
vnv22Zhw9tmd5oQ6E1NaayilcunoVmuvfRiHc95hgLW6uhrNAwagV6u1tz2CEI1Gkc1muzUGAJg9ezZ+fuWVOPSQQ7Dggw8w/n//
F6NGjcLMt97CzTfcgJ49e8LvJI64NwH6/DsIAWlK3Rbl3bgRlmWhdutWVFdXt5nQb775Jv7x3HPIZjJYtmIFVq5cidqtW7GxNZ2c
yWQQi8Vg2zbyk0n0798ffSsqsHXbNkyfPh1rPvkEV0yeDNu2c2t5whBz583LTXwHADU0NqKqqqqN2yb/7Gd49733YHCOyydPxoAB
A7BhwwZUV1dj3fr1uXRCJgPDNBGLRmFbFgYPHozS0lIM7N8fAwcOxOIlS9q4uaa2Fm/PmoWSnj2xYeNGiF2AQ5GIplhCw8Ue6Uj1
2WTdfbBgVEW2J+uYr5MsopMmdAFgFWhTFb4xos9FUx9+oCQvHkc0FsN9f/oThJRtCj2dTsO2bRw5ZgyOPvpoHDpqFIqLipCXTLY9
pYHvI51OY+lHH2He/Pl47fXXUV1Tg4ht4+qrrsL3zzmn7an/6KOP8MMf/xiLPvgAUojPcPLPr7sO5WVluHzy5E/TFh9+iOt/9Sts
3rwZ8Xgcx3znOzhyzBgccsghyE8mEYvHc2PRGp7nIZPJYPGSJXjn3//GjNdfR3NLCyzLQmlpKaj1ITj91FMxcsQIvP3OO7ju+l+G
P9ni37/eCaoUl422ijRmudNcIMyWINaSKTdNpztZ1W6IuPuA5I80kPMnTNvVEhEQYzpgUhuSNBHT50yciGuuuw49e/bEk48/jsGD
B4OIEPg+ln70EabPmIEZr7+Ot2bNglIKlmV9GtbXGo7joL6hAYZhQCmFiooKXH7ppfjeOecgL5HYQSQtWrIESimIMOzQP/F8Hws+
+GAHI2TUt76F6a+8gtdmzMALL76Il195Ba9Mm4YwDBGLxVBYUJDjSK2RTqfR2NTUVtQy+tvfxvjTT8fRRx6JZDIJDcDJZvHW22/j
qaefxnXXXIOskwUh1x+IM1MDQpNr6xpTocg092KnkUik7eIUjWooqQGuPZ9rrqFBElpr/P4Pf8BFF16Ib48aldMdrWzPOcdBBx6I
gw48EL+87jqsWbMGc+bOxYoVK1BTWwvHcRCGIcrLy1FRUYFBgwbh26NG7WApfSaJ98EHEELA831EIx3X6f9n2TJkHQexdnV2lmni
tFNOwfjTTkNjUxPmzZuHZcuXY9Xq1XBdF0JKMCJEIhEMHTIEw/ffH4eNHo1kMtmm67bnrCKRCE468UQcNno0brv9dlx5zTUAhyYN
TVJqV4YaiADRqMZ2+XZPQuPypi6pEONzdM9OK8CeByVKcn1vvDxtZD0tTWjGckvdZ7zxOr579tnYf7/9dql8iQiDBw/G4HaT391C
e6kUFnzwAbRSHRoIbdEp38dHH32Eb3cQd1NKIT+ZxPHHHYfjjztux7HsVDTSvjahIyooKMBvbr8df/nr0+BjTtMgUtAqdwnb01bU
01SZ0LOG8R27b+0BMzsHVI8eGratI4mEplpDk9OSa7MihSaSSoPLQ75z3Nb99ttvt62/7gQnFy9ejHQ6DRDt0rQlIrw3Z063rq07
AKcrZNs2zpk0yUsrHZKEhmCaVEIhzTW2GrvV+I91y5RIpTTl5WlEYxp2RENpRRRXkIaGlpqZVogvid56++22KqHPC2LOfPPNLgU6
9wRJbmVrs14gIqR8mylYvjaTSlE0qslI5FqfFd7X5X5yrMtmdmlp7v19gGINmoxIrjkRS2symCLSakMg6r6MhSZKKbzcWs7FOf/c
xN3GjRuxes2aLwUgl7FmrrXigVRcSG14QhOPaEQbda6H3fPb9bnek5GEtm6FRmmxQqWpTd9XpPIUUVyF0tNcS1Xv+dldyek9RdOm
T0d9fX2bf2XZdofn5cXjbWLumeeew5exKsLRlBYgCSJFjBQppUgGimoNHUkkNGxbt7bo7NIyfNaFLrm5JqxlZRpFRZqsJZqiMc1S
BcoJtTK0o0hZUpiWnFPv1Emt9ypCQRDgj/fd1yXvv7CoqO34ub//HZWbNmEvL5HAJ25YS6QVGUxB+YoSWpER0VRUrCgvT7cZB7T7
OqjjToHJpEZxsY4lkzrSo0RRU7MmqRRxW3JiioRWq1rctKfh7M05+PODD6KqdXUEEaFnjx7QnXBtYSrVBpaUEjfecstebXQtlVIL
mtxaTSRFIJVpRyQppUzfV6is1ca6YoXCQt2qLrqkh7qug1IpjXsSelZ+vmZb61RDYaBge9pjWpFUkjjJxlD5GeINe2sC3p87F48+
9hjisRjuv+8+DOjfHxV9+3ZaR8c5hxAC9/z2tygrK8O8efPw5wce2GtLMiUo+CTrpSGkgqkksko5YVKxVKAixT0UWUtyDW3Lyra3
hv7cvj3d1EH3aSzup8hIaErnKZNIQmnla6GEkAoaIg1q2hs3X1tbi8lXXIF4PI6nn3wSxxxzDLbW1SHRqmc6oj59+gAAhg0diuf/
/neMHDEC9z/wAKbPmLFXAHKUdtdnfIdMkobPlMdDSVKpWr9Asfw6FWuVQkgm95iRsCO6kYiG/aqOltYqakkr5gfKNCLSsAzJSUkB
KTcLVrM3lO+ll18OwzByBSRDh8JzXYRhiP79+nXKEUVFReCco7KyEvn5+Xjq8cdxzDHHtMXi9jS1EK/zJAIBksSVJMWUSUxa6ayi
qoSe1bevwj0J3c5J1XvOiqNWZzWV0vRxXk7pxVOKyJUUaEnMFERSTnn/w5p169d/YVG/vbAeAP793ntYtnw5HnnoIQxtTd5tq69H
NptFMpns3LtPpcAYQ31DQ1vt9R9/9zsM6N8fU558sg38d959d48ANGPJR9UaWhrMFKFS0jRMyQosSYWeYqlahVmzNHo/0q1mSqwL
nLO9nX5OuQ0apIzSYkV1aWURk6bSyjBCKbiWGlymi3rX3/fIo0FT0+5Jukwmg9/ecw9OP/NM3HXPPW15mEnnnosD9t8f7dqwQEqJ
vhUVnV6rd+/en+EuzjluuuEGvPvuu+CGgXdnz8aPL74Y5/7gB1i7bt1u66ff/+EPWCutGoKQRDrHQYYpKQgVtSRVtFcvhZIShR49
Wpul71kRl7vY0KEKxcU6XrxORXqUqK3EZDprSo/b0lBaElNim1Ded048Kf3dc7+PjZWVXb7BdCaDPz/4IMYeeyymPPEEjj/uONxy
443QWiPjODvEytqb0u4uqohc192hkd92Gr7//igsKoJSCkcdcQTuvOMOLFu+HKedcQZuvvVWbNmyZYeGgbsi3/fxyxtvRGVNbbAu
XlCrQUIoX5qICZNcafq+om1ptZMF11E/bf1FHVXdZsn17avY1jplpbPKJCYpCCVJJaVhCk+KYPjhY+qKexTj9DPPxJQnn4TneZ1e
eN78+fjFr36Fw488Evc/8ABSqRTuv+8+3HPXXW3luIl4HEP23XdHE7qgALFYbJcKf/rrr0NIiT7l5Z/hoqLCwrbwz/jTTsO0l17C
oaNG4ZnnnsOx48bhwp/8BK/PnAnP8zrkKiElXp42DaeMH49Xp0/H+Rdf0lTt+1liXBgwBHEl01lTcjAZregnyVqise++qtWC67KI
M7rZ3y4nQ2fFNCspUSyZlGyrK5mRkIK04EEgtebik0BvOvecc4ZedsUV+O3dd+P+Bx7AkWPGYJ++fXM3pxRWrlyJRYsXI5vNQmuN
gQMH4gff/z7OHD9+hyWORIRTTzkFW6qr0b9fP/xn2TKEYYgDR47EhDPPxN+eeQb7Dh6MH11wASzLagu6znjjDfzmzjsxeNAgHHzw
wW067dBRo6CUwrHHHLNDkq+sd29MefRRvDd7Nh6bMgWzZ8/Ge++9B8YYDhg+HMOGDkV+MgkQYe3atVjwwQdtBY7jTjgB+X361Xlb
1weCCWlJLT0lpUkR2SCETG6tU/OH9ckZCDcnVFeA6Upd1s6N/AxAG3j+BQuJhH1Qr17RrfX1MdsoSyBoTsoMpZjJUox0wVnlxcMu
yafvHXvccay+vh7RaBQG50hnMm0XTyaTKC8rwxFHHIFjv/MdDN9//11GnIUQME0TE7/3PSxesgTjTzsNv/zFLzD5iivw/ty5SOXn
o6ysDKZpoqamBjW1tehVWoqnnngCz7/wAh56+GFIpTD73XfRo6gISmvwTgKoRIRNmzfj1ddew8JFi7B8+fI2g2W7YRGJROD7PqA1
nnv2WWzss++Mm1fXziGSjYobjVxTM8JMs9/TTCdbWpwVtbUuHMfDRRdtb0smOuit3e18EHZsskAape9r9OqljI8iKmLa0kox2eRY
MoZQBEwIJrl4p655648LitxTTzkl/vgTT8C2bcycMQNnTZzYVoVz60034cRx4yBbU+Kflw4wDANaa9x+2214Zdo0LFy0CD++5BL8
+Y9/xMy33sLUZ5/F8hUrcrmmQYNw1oQJOGfiRNz9u9/hw0WLcP5556F3797oUVSU6yKyCx2jtUZ5WVmuSocIzS0tOOGkk9DQ0ACt
NR556CE88eSTmDtvHgYNGoShw/aTU6vdTQZIkMXDUBiCRCCAUklelYqu76XQDwqZTHsDoUtcZHRZtG1/DR2qYBg6XvyRagJUIyuX
zHCkzy1helwAgahzdLaZ+NaJZ53Vb8rjj6O5uRnTX3sNV1x2GSZfcQWICHfcdRcOPfRQFLSGY7pK/fv1w2WXXgoiwrXXX49xp5yC
CWeeiV9edx2GDBkCRoR169dj3vz5OPPss6GVwvRXXvlMIWV36Fc33oiGhgYQEcafdhp69+qF9+fOBRFh4tlnI6t0el5dY4MkhAi5
MMkTWVuLVKJOUlNvaVaslRg0RIEx1U7/dCknxLqtg1IpjSlT1Kx1IyXPDpIklLSMqDAFCYFQaMbCEFxUaaOyb0UFDjvsMGitMeXx
x3HsMcdgzJgxAICtW7fi6muu2e2+B2s++QRvvf02mpqa8Ohf/oLvn3ceDjrkEIz81rcwYeJE/O7ee1FVVYUt1dV4+ZVXdhucp6dO
xRszZ+ai43l5uPqqq/DoY4+BiBCPx3HaqaeikfHqjNCe1CxkOhSegCBispExyTOunN+nj8IT+6h2EYQut2bunhW3fbl4nz4KJXNU
tFetYkJKRkySLQUzkGsGrlU4rzlbKaTUEydMyOVkKivxxptv4tc339zWh2fO++/jD3/6U7cnrbm5GZf87Ge5jOpO1llHPRRuuvVW
vPnWW93+nSVLl+L23/ym7fiaq6+GFALTpk8HAJx26qmIx+OoEmwLOELOAiF4KMxYXNhuniAhJEvVKixerND7EdVuty+9typLNaid
w7quWEUcJe1oWrhCChMkOJNCcha8VZOp8TSyxxxzTFvh4EOPPIKSkhJc+tOftl3w0ccew6x33unGYvMWfP/88ztMHXSWNt9egrX0
o4+6/Dtbqqvx00svbatDGHP44fjfM87AlKeeaiu8PG/SJEil5LStzWu1RCiZDk0RDZlQgrBNMiFkvG5f2c5BVd3RP92PxbXXQ0/s
oxYMqJc848rGbZawvKjwGA8DgVCTDGscJ9tA5mbOGC784Q8BACtWrMB7s2fj/B/8oK0ZhVIKV197bacZz7a2ZZxj9Sef4PvnnYfV
q1d3eO4lF1+Mhx54oMMMq+u6+OFFF+HV11773AKVlnQal1x6aVuIKC8vD7+5/XY0NTfjuWefBQCcfNJJ6FtRgRZNDXO3peuIVGjo
SOgRD11PiogRExGnt+SFy3ObRB18cLf1T3f7ZrcvZMy1hSkosA8sL49urWZxO8ETxKJ50vXzGVQBs3jq98P3OWqMKU7wgwDHnnAC
tm7dihEjRuC5v/0N6zdswOlnnpkzVVsn4YrJk9G/f3/U1NRgW309PM/D+g0b4Louli1fjrq6uk4ra44YMwaPPPggiAiPP/kk7rr7
7k4BTyaT2G/YMCQSCfQpL88FVRlDXl4elNZ47C9/2YFD777rLpxy0km497778Mijj4IATJ82Dfv07Ys1ylh09tL1LxBko9JGI/PD
Fh1BS8AS6WQ6kl05ynbxaJmPm+G3M6/l55nXu++obg+cvj9cwbKUWVUmKbtO2gV5otmRIm7KUGgrkDoMnt/StHZUeUzYlmX89OKL
cdMtt2Dp0qV4Y+ZMHHfssbj+uutw4803Y3tfn1tvv71t+Ul3qLysDPfcdVfb986bNAmLlyzBzDff7LABRTqdxrwuLgA784wzcOrJ
J2NbfT3++vTT0FrjxBNPxD59+0JrjVW+3ACBQHI7sIQKNeMhDFuQL2VskCPx/kKF3o0KuKjb+md3Vzfk/KGhQxX23VfFi9ep2ACI
plhaWAqhx3goIQMoFsyrb9naRKwaACaceWZbYPOW225DQ2MjJp51Fk49+WR8XnfGXVEikcCf/vhH5Ofn73CNO2+/HQMHDvxC0enh
+++Pm264AUop3HjzzXAcB6Zp4rKf/SwnNqVyp25u+IQpFhgkA4/80EsaYcQPwygiwty8WeKQQ3K7dFGHu5/swbq4HXc9zFkkU6fK
WVVVIk4kWBUEj1NomTpgJALJDd8j7a7XxortrS+vuvJKAEB9QwN+fs01EFLi9l//GmPGjOmyud1+gW8sFsNjDz/ctsC4PcViMTz1
+OO5BhPdXBSstcbIESPw4P33w7Ys/PnBB9vKvM6eMAEVrQ9aAzM2rGpym8C1L0MZWJG8wAopbDRtYXhczB8+XOKJfXIbE366fdpe
2eCp47DP+3NNWJY9qqos0mCmozYy8aaQ5bGYyrMCMz/UfmpsaWqfO8ril0Q5twFg0gUXYMGC3DK974wdi/v++EcYnGPO++9jxcqV
nbaMqa2tRdWWLUjE48hLJuFksygsLERRYSF06zntV+n5vg/f98E5R3V1NaKxGJxsFq7nobi4GD2KizsEzLZtjDzgAAwfPhwA8PBj
j+F3v/89iAjJvDy8MWMGUvn5UErhTRH55y8+XjMX2mziQjabBWazTgeZTCyT7VlU5CxascKDYXitO6B0ObyzJ9YHtYq5RoU/pOSC
CcvkkNVR0Zhni0geD9DiBNJiviG4P2drc21Dn8JPyiD2A4BbbroJp40fn1u+WFWFC3/yE9x95504bPRoHDZ6dOfJsNdfx8aNG/Hh
okXYvHlzWx1Ce2A65DaloFqBKCoqQnlZGQYMGIAfnn/+58b+fnvPPVizdi1s20YQBLjqyiuRahWlGbD6+9dWLYfmnjR9H2HMF406
9Hv2CBNeRuS3tAiMGyfQ0KBA1G3zeneNBOwk5hRGvCCxJSES7r4ik2kK7fJU2GyGAQsM3zK0RyF3793cOPOO8rwBFiHSr29fXPrT
n+J3996LbDaLn19xBX5yySW4fPJkHH7YYZ3++AnHH49xJ5wAIoLjOFBaI5vJoLqmBs3NzR0WjkQiERQVFaFHcTEs20bEtmGaJqSU
uwSnrq4O199wA4464ggQY5g7dy4OPuggnNW6LlVIqd8KzJmbHacZMD0r1D4iCHQ8GrCG5jCRssJZa9dKfPihwuTJHW3bib2xC2QH
Yg58e6PZsR99FKkCohknFbVJJMiXCWXppPKRb5ss/88j+x57oAqOMXiul893zz0XS5YuxXXXXIOzJ0zAnb/9LVpaWnD5ZZehb9++
HSba9jb5vo8nnnoKixYtwtVXX42IbWPcySfDNE289K9/tbXy3Axj+cTFG6b6ihokQzOzzRbNdTotzWwh5WcL3aXu/B49fASB37rr
SXvTWmEvbJHW2T5C230iEwUF9kFDh0a2trREk1Qaaw7TCRaoPEuzpAplftywC54ZUfq93iT3JSJsqqrC6ePHg3GON19/HfnJJD5Z
uxaPTZkCxhgmnXsuhg4Z8qX00m5qbsazzz2HFStX4swzzsBRRxwBAPjRj3+M92bPxk2/+hW+O3FiLswkdcPF65oe+6TF26JItLAA
LUZMtYROKuMZbjZp1Lgr1gzzIMo8TGoKW/exE93Z8WRP7ALZfps0Axsrje1cVF1barfkefGIcmJkUoIcngxMkeQK+SPz83v/sX/+
BQlGBQDw4ssv47rrr8fEs87KpbdbTeTm5mbMeucd9OrVa5ctxzwp9bR6Ny1JS62gGZHORSc0EdOkNLHvpCKJnrbJdxU6emvWLHzr
oIPaOAQAXp85E5ddcQWOPeYY/OkPf8hxmFTBlLR+5tH1NcuYQovU1MxJpxUL0n5+aTbhmU4b91RWBh0YB522vtyTG93ukou+FR5q
11oN0WRcx5pMGbeMSEL5YZIHMskMln9ieY/+v+hpT7IZRYgIV11zDV6dPh3PPP30Du1ZdkXr16/HylWrkNejp7qBl6xrkSrQWkvd
evOcQEozzqCN22JuX161MVJeVoZhw4Z1WdQdf9JJ0Fpj+ssvIx6PQyqlXvXYK7csq14AA81MBGkfskWZlM43Epk0s50e1lZ38doR
HhpiPiYjaN27rrPIgd6LjupOfhFB4oQTJMaNEx8excNEflnQBMOPuL4fyWrP8sglDkdqZF/ZUlf5UoZeDZQKtifu+vfrh+t/9SsE
QdClAfTr1w9SKVx+1VUggqu1drSGQxoOEWWVIgekHE3k3HDjjWrxkiUY0A2n9Xf33ov6+no8+Oc/Ix6PQ2mNjxVfcPuy6iWklENa
OESWY0cNN6KZ1ywRxAuyQUrrEGO2ChwyV7YGRlUnDfu+tK2iO9zT7tC6OrsxmYxknFQ04vI4RUWCQpmQ0EmSOslI5v/ugIqjRhvy
aMPgtHbdOkw4+2ycf955O0S6P49WbayUlzSxhc2h8jQxoYkUoAABRrnOGuZtVmb4uOFD87p6zf8sW4YJEyfixhtuwHfPOgsAsFmy
NRct3/J8jS+2KaVbiAUtnCJpFeeZtDSzBS53Uo2296E53+9kz7rd4p7dSzd0ykWkMH68wJw5Yn46HSbLywPeFASxPO1JW7mKlKvg
OsJkWUksc+3yLXOWwVqgtcaA/v3xmzvuwCOPPYb1rc2T0KVWlGWaFHcV8Rz3SDgktcOYcrRmjiI4+w4apLqz7uimW2/FKSefjHNa
+8g1KV1/3dq6V7f5YSMDsrDNrJJ5jh8jNyq4FyXTN40N4YdH8RDjxgmcfrrYU9yzJzqN6B02FiconH66wLhx4kOeE3WNbhhEBff8
GLlKcgeh55Aps0LK9PVrav+9SdJarTWOP/ZY/OiCC/DrO+7ocjxOKw1w5ZLSjmZwNNOOZszRGg4j7TCpXeqG//HcP/4BKQR+feut
0Fojq3TLjZsz/1jRnK2TGlnSZtZW0olHLTciuNdsxfx4QTYojccD1NQIzJwpUFEhWzcT7FYF6Z7WQR1xkQRIoaJCYuZMgZoaURpf
EyQy2m/e0uhHBPcSqYhjS8shz8xKyGyd6zVesqr2xXqJrQAwuTUI2dXsp6vheaHOaq1dJbXLoBwG5WjOHAXlamg3qyjTlWs1Njbi
wYcewv333QfLNOFJ5T/bIl6bXdNUxRWyxJElyjqKmW5gK9fJ+l5c2H7+hp7BrGw2xJw5O+/hrTqu0P1qevV8ChKR3C7qZmWzYb7d
M4iX9/edrO/5jZani40sQTpkGBkpdaba8Rvu2pJ5vlnpBiLCPb/9Lf7y+OMIPqdhrNYanwTYnFU6owGXM+ZIzVypmcu0drUmV4M5
b7X4n4RSfu7E3Hn33bj2mmtQVlaGQGn/uSy99PDq6uXMYJnA0hmlzayy8xyZNJ2Y0J7hcz+vqD5Y0JIMMedYgUmTQhA6A2e3nTn2
BQBBh1Hu7VbdpEkh5hwrFvjvBflVoR83kp4ro670lKs4OUzyLHFkpUbm7Zqmzb+uzvw9o3RjQSqFyydPxtNTp+5yAEIp/Vaz9wkj
7TIiF5AecekRpKc0XKbhMqbdN7Y1V/kgf5fGxurVsG07179OKvVhaLx3/8pNy6XSGYEgS9LMUoQcP1RurKreayLTT+TXBYsKCgKc
rkIcP1cglZKtEWvV3cKQvcVBnRsMIIWClMQFlSHGjRMfquIgL7Ut4D03+7FAeirPcJRtOEqLLGdGxrB1+u0tmU3/TMvXfKX9Q0eN
gus4aNmpKGSnzJtakc7WE8EFwVWaXBLkkiYXIA8gV2m42/ygxVfa29VSyTfefBO/+sUvEEqplij276uXrp8tuU5LxjIEmVVcZgMm
nTzlu82RhJdoIL+sd+/cft0zZwqMHi1aA6Jqd3I+X1Y7sp04iSQqKiQ+/jjE6SpcnEwGedlBfnMs6cW2ZVw/VC6DldVCZn1HZ6UO
M39avfU/Lzl43pfKv+jCCzG/NS3RiYyDxUyPaXIRhh4096Ap9wqFB2gPII/DcDhjnRoKGzZswHfGjoVpmvhYmu9d9vGWd3yl01Ky
DBmUUWYyI0PTjfC429LgeYky7edHVwdvel6IN95or3d2ZU7rr6odme5kcwjZ+nhKaA288ALhwAOprPdWbF4dpeZIgpIWo5aYAct1
iKUNEONaK1/f8/HmpamD9zH/h6szjjvmGNZZLE4DMLl2heaeYVMogkCCG6q1ITZxaC4UBBlKEnU+Qfvssw+UUqgh6z+/XFP1dhDq
FmmpLIFnFUduj+5oxHHdwEv0Iy9/Q89gfrQ2wJw5ApMm7WwUqD0l2vYkB+1C1LUzGt54Q7zpeWGvkho/kdF+S2Pay2vw3YDZDuWJ
rCaWYZynpSnTN3y0cf5aMzEzFFJ17jGT5px5ZCoHWrnEuQsIDxAeae35pD3iyhEkXZbTDZ36PvWG/dGPP6p8tiaTbRSWSJNr5sCh
hBNIOE7W9+JmgZfa1t9f4L8XYMWxISZNClGQ2nkD9T0Kzp624nZhNJDEWWe1WXapvMF+YmDUSxcKNy8rnCAayzLILNNmJjCstK90
ywWL107faOe9LmRnIGkYjHsQcH1wT4I8KVpfII8McqG5xwPTZZ2IOK01mg17+QVLq/62Rel6powMYyyjDJGJk3QCR7muT27cSHr5
VaG/oOXNEMsmhDi9UqDgM0bBHtU9e60lZsf+ESQKUjlTdMWKcD5/L8jf0DOIS+m3JD0vr8F3fTIcpWU2JoMsGZTxXZme9OGal7cm
Uq92BBIjpqMmc4lpVynhgrQHpnIv0p4MlEdMu8yAS+qzclJrDZ+ZVffVZP9WGTr1QsgMYyxDjpWVdjIbUiTrIuPEjaSX7OP7H6ri
AKefHuKCyhAVFaLVGd1V+dTX0kjoyGBob9mJ9uZ3alt/P0HkpV3hJi3mKGk4mkUzKhQZZhhpRzktZ85e/XxLqsfL20HKZLOtkQbN
Jwzsl5KKuyZTnoXQs42Yaxsx10LoRSOGKxV3BxfmKwM6urNYCw1z80NNdO/zG2sqmc8ySpsZRToT2MhGeZhzRFvBWbSkv4/TVYiP
Pw5RUSF34YzqPQnO3uAgvYtQkNzB/F42IWwDaWDUa/GkGzeEo3zTkbbOKi2zKjQyCqzl5Fn/eQ6lpf8SUspEPJ6rNCViw2NIKVO5
khmuDMmTFvOkxTxFtusL5SlTucNT+cSgYu3A0SqR/8Gd2/RtU9es2qh0mGEmyyRsP6uMeDZP+a6rmNsGzrutvs7HH4et5rT89H72
jt75MkRcR3ppO0gSfSvEDiBtGezneXGvOb+X6yLjRL3QUUY8K22dVcLPBr7bcvS0D572SkvvUVq724sbi4ASy1Oe8JTnR/NdPxN6
fib0PB54wlOerUz3x4MLS0hroxUcaZWUzLh8zda7X15XWaXNREbaPOsbIhtSJBuXWTcNy0nEmtxUo+0tercgwKT8oJ2vIzvJjO4V
cPZK19/PMb9V7piACg1cUAlMmYD5+/0DY8vKdBORShvFynWF9PKU2cPlRpBKGEoHvNlx2Oh3l77x7yNHbClxnIu9dHqw7/r9pSXd
qJ+voNN6e4d3aAZQHgk0szKg77bcCrCavIKCJw5768O3a0xTwhDKIiZjFJF2S1o05cVCP98N82pLg2TYI1ygkiEmqZwj+llfR30Z
4OxOPghfMH/UfutPBq05KisNvPiigcMPNxCJmN9ammekzSbTIWUo5hvKNHhgMN4zazMdz+1/MKS8p/3C8D7HNjve2CvW1l3/cv3a
LABYTVENAEEqd15Jo80WjB99RRzwpwDP3f3awsY20eEVqMbehiShJBNSxszaME4kUlqHs6qqBCZMCDF3bkec01ldwf+XAHUGUrst
qDXHxkoDM2ZwHHecgQ8+4GPLyozmZNJw1sS4LIxyt3I918V5DK6zw3iHDss3W5Y3h1uKihUqazVFYzq3t4RDqCgh7Th0dGmxPWv5
ujDXa/XTrodUlOv1EBvMRCyblWZdP7lgsxQ4tEZgzsG5rOhndc6XCs6XBVBXQGLQ4HjhBQNLx3OcspBjxVA+tv8Snt5QzmW/KuZl
MqQzAz7dJAkAGYlcr+5EngaWIJLIHXuZDAEjoTPpXMeidt/Z/j1KrNXR9b2UWbFZzh8+XGL5conRoyWmTs35bKmUbI2vfSWcs7d1
UFesvHbZxtYdK7XWOLhSYcZChS0Hy1lDbQ5zPsPakwgHrmdjm2sIAJx2G1PEksnWVtFxzMotMcRYrQlYA8R3PHf7+bPyuca/h2n0
eF+hR3+F/HyF9eslEgmFiy6SubTBDsHPverrfB04qKO9wXfFTQyVlQwLFzJs2sTQMJlw3oacxVlf3/0xNzQQCgt1uy5Lua5TUxIK
kUc0hg9XGD26tdCD1GciIXvZ1/m6APR5INGOe7dqBt36/8pKhqqq3E6UALZv19ZtyrWiRFsP1qFDc6s0csDs5Fjv0lLTX8WEfZUg
YSeQdt7HNfe5Bn3Bcet2v9xRS5aO/JuvDJyvCqCOQNqZo9pXsHYE5N6KwHcEypdmEHydANoVSJ29dwcg2sVk6s+JeHTet/UrnqSv
I1C7+ntPB3d3Jcb012Fyvi4gdeV4d8euuwjUVw7M1w2gPQ3EFwXtawHO1xGgLzIu2gOTrP8bJuK/aZwa39A39A19Q9/QN/QNfUPf
0Df0Df1fo/8HY47dk0C+lN4AAAAASUVORK5CYII=
)"
faceB64c := "
(Join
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
gAAAAABJRU5ErkJggg==
)"
faceB64d := "
(Join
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
ynBYUQAAAABJRU5ErkJggg==
)"
faceB64e := "
(Join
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
YII=
)"
facePaths := [A_Temp "\Vendetta_mini0.png", A_Temp "\Vendetta_mini1.png", A_Temp "\Vendetta_mini2.png", A_Temp "\Vendetta_mini3.png", A_Temp "\Vendetta_mini4.png"]
try WriteB64File(faceB64a, facePaths[1])
try WriteB64File(faceB64b, facePaths[2])
try WriteB64File(faceB64c, facePaths[3])
try WriteB64File(faceB64d, facePaths[4])
try WriteB64File(faceB64e, facePaths[5])
mini := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000", "VendettaMini")   ; WS_EX_LAYERED: weiche Transparenz
mini.MarginX := 0
mini.MarginY := 0
MINIW := 104
DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")   ; GDI+ dauerhaft geladen lassen
MINIH := 128
mini.OnEvent("ContextMenu", MiniMenu)
OnMessage(0x201, MiniDown)

; ============================================================================
; Start
; ============================================================================
g.OnEvent("Close", (*) => ExitApp())
DarkTitle(g.Hwnd)
ErwInit()
ShowPage(9)

BindClickerHK("", "F6")
BindHK("", "F1", ToggleRun)
BindHK("", "F3", ToggleRec)
BindHK("", "F12", NotAus)
Hotkey "F2", CapturePos
BuildTypeVks()
InitPresets()
RefreshWindows()
LoadSession()
SelectSlot(1)
UpdateProfileField()
UpdateInfo()

; Erst jetzt anzeigen: alles ist fertig aufgebaut, nichts flackert mehr
CaptureLayout()
g.OnEvent("Size", OnResize)
OnMessage(0x20A, OnWheel)
OnMessage(0x115, OnVScroll)
; Fenster verdeckt anzeigen, fertig zeichnen lassen, dann auf einen Schlag sichtbar machen
ShowMainSmooth("w1160 h756")
; falls Windows das Fenster maximiert startet (z. B. Verknuepfung "Maximiert"): auf Normalgroesse zuruecksetzen
try {
    if WinGetMinMax("ahk_id " g.Hwnd) != 0
        WinRestore("ahk_id " g.Hwnd)
}
g.Show("w1160 h756")
DarkTitle(g.Hwnd)          ; nach dem Anzeigen nochmal (Titelleiste ohne Icon/Text)
Relayout()
DllCall("SendMessage", "Ptr", g.Hwnd, "UInt", 0x127, "Ptr", 0x30001, "Ptr", 0)   ; Fokusrahmen aus

SetTimer(UpdateInfo, 100)
SetTimer(CpsTick, 1000)
SetTimer(AutoTick, 2500)
SetTimer(CheckUpdate, -4000)                 ; kurz nach dem Start nach Updates schauen
SetTimer(CheckUpdate, 3 * 3600 * 1000)       ; und danach alle 3 Stunden

; ============================================================================
; Oberflächen-Bausteine
; ============================================================================
Reg(page, c) {
    if page > 0
        pages[page].Push(c)
    return c
}

Lbl(page, x, y, w, txt, fg := "", h := 22, bg := "") {
    fg := fg = "" ? CTXT : fg
    bg := bg = "" ? CBG : bg
    c := g.Add("Text", Format("x{} y{} w{} h{} +0x200 c{} Background{}", x, y, w, h, fg, bg), txt)
    return Reg(page, c)
}

Btn(page, x, y, w, h, txt, cb, bg := "", fg := "") {
    bg := bg = "" ? CPANEL2 : bg
    fg := fg = "" ? CTXT : fg
    c := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x100 Center c{} Background{}", x, y, w, h, fg, bg), txt)
    c.OnEvent("Click", cb)
    return Reg(page, c)
}

Edt(page, x, y, w, val, ro := false, center := true) {
    opt := Format("x{} y{} w{} -E0x200 c{} Background{}", x, y, w, CTXT, CEDIT)
    if ro
        opt .= " ReadOnly"
    if center
        opt .= " Center"
    c := g.Add("Edit", opt, val)
    DarkCtl(c)
    return Reg(page, c)
}

Choice(page, name, items, x, y, w, h, def, gap := 6) {
    sel[name] := def
    groups[name] := []
    for i, it in items {
        c := Btn(page, x + (i - 1) * (w + gap), y, w, h, it, ChoiceClick.Bind(name, it), it = def ? CSEL : CPANEL2)
        c.val := it
        groups[name].Push(c)
    }
}

ChoiceClick(name, val, *) {
    sel[name] := val
    for c in groups[name]
        SetColor(c, c.val = val ? CSEL : CPANEL2)
}

Toggle(page, name, txt, x, y, w, h, def := false) {
    sel[name] := def
    c := Btn(page, x, y, w, h, (def ? "☑ " : "☐ ") txt, ToggleClick.Bind(name, txt), def ? CSEL : CPANEL2)
    c.lbl := txt
    tg[name] := c
    return c
}

ToggleClick(name, txt, *) {
    sel[name] := !sel[name]
    tg[name].Text := (sel[name] ? "☑ " : "☐ ") txt
    SetColor(tg[name], sel[name] ? CSEL : CPANEL2)
}

SetToggle(name, on) {
    if !tg.Has(name)
        return
    sel[name] := on
    tg[name].Text := (on ? "☑ " : "☐ ") tg[name].lbl
    SetColor(tg[name], on ? CSEL : CPANEL2)
}

SetColor(c, bg, fg := "") {
    c.Opt("+Background" bg)
    if fg != ""
        c.SetFont("c" fg)
    c.Redraw()
    ; sofort neu zeichnen erzwingen (sonst bleibt z.B. der rote Tab-Balken stehen)
    DllCall("RedrawWindow", "Ptr", c.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x105)
}

DarkCtl(c, theme := "DarkMode_CFD") {
    try DllCall("uxtheme\SetWindowTheme", "Ptr", c.Hwnd, "Str", theme, "Ptr", 0)
}

DarkTitle(hwnd) {
    cap := Integer("0x" SubStr(CBG, 5, 2) SubStr(CBG, 3, 2) SubStr(CBG, 1, 2))   ; BGR
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 35, "UInt*", &cap, "Int", 4)
    v := 1
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 20, "Int*", &v, "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 19, "Int*", &v, "Int", 4)
    ; Titelleiste ohne Icon und ohne Text (steht schon gross in der Kopfzeile);
    ; der Fenstername bleibt fuer Taskleiste und Alt+Tab erhalten
    opt := Buffer(8, 0)
    NumPut("UInt", 3, "UInt", 3, opt)        ; WTNCA_NODRAWCAPTION | WTNCA_NODRAWICON
    try DllCall("uxtheme\SetWindowThemeAttribute", "Ptr", hwnd, "Int", 1, "Ptr", opt, "UInt", 8)
}

SetTxt(c, txt) {
    if c.Text != txt
        c.Text := txt
}

SetInfo(txt) {
    SetTxt(lbStatus, txt)
}

Frame(page, x, y, w, h, title := "") {
    Reg(page, g.Add("Text", Format("x{} y{} w{} h{} Background{}", x, y, w, h, CBORD)))
    Reg(page, g.Add("Text", Format("x{} y{} w{} h{} Background{}", x + 2, y + 2, w - 4, h - 4, CBG)))
    if title != ""
        Lbl(page, x + 14, y + 8, w - 28, title, "FFFFFF", 22).SetFont("s10 bold")
}

ShowPage(n, *) {
    global curPage
    static busy := false
    if busy
        return
    busy := true
    curPage := n
    ; Zeichnen aus: alle Umschaltungen passieren unsichtbar, danach wird EIN fertiges Bild gezeigt
    ; (sonst baut sich die Seite Control fuer Control auf und wirkt verpixelt)
    shown := DllCall("IsWindowVisible", "Ptr", g.Hwnd)
    if shown
        DllCall("SendMessage", "Ptr", g.Hwnd, "UInt", 0xB, "Ptr", 0, "Ptr", 0)
    ; erst die alte Seite verstecken, dann die neue zeigen
    for i, arr in pages {
        if i = n
            continue
        for c in arr
            c.Visible := false
    }
    if n <= pages.Length
        for c in pages[n] {
            c.Visible := !c.HasOwnProp("rowN") || c.rowN <= visRows
        }
    showNav := (n != 9)          ; auf der Startseite keine Reiter, dort wird ueber die Kacheln gewaehlt
    for b in navBtns {
        on := (b.pg = n)
        b.Visible := showNav
        b.line.Visible := showNav
        if showNav {
            b.Opt("+Background" CBG)
            b.SetFont("c" (on ? "FFFFFF" : CMUTED))
            b.line.Opt("+Background" (on ? CACC : CBG))
        }
    }
    if IsSet(lbEditing) && IsObject(lbEditing)
        lbEditing.Visible := showNav
    if IsSet(sepTop) && IsObject(sepTop)
        sepTop.Move(, showNav ? 87 : 48)      ; Startseite: schmale Kopfzeile nur mit Logo
    if IsSet(profCtrls) && IsObject(profCtrls)
        for c in profCtrls
            c.Visible := (n = 2)      ; Preset-Liste nur bei MAKRO & CLICKER
    if n = 8
        try MultiRefresh()
    ErwAutoSave()          ; noch nicht gespeicherte Eingaben der Erweckung sichern
    if n = 10
        try ErwLoadUI()
    if shown {
        DllCall("SendMessage", "Ptr", g.Hwnd, "UInt", 0xB, "Ptr", 1, "Ptr", 0)
        DllCall("RedrawWindow", "Ptr", g.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x185)
    }
    busy := false
}

ToggleTop(*) {
    static on := false
    on := !on
    g.Opt(on ? "+AlwaysOnTop" : "-AlwaysOnTop")
    btnTop.Text := (on ? "☑ " : "☐ ") "Immer im Vordergrund"
    SetColor(btnTop, on ? CSEL : CPANEL2)
}

ShowMainSmooth(opts := "") {
    h := g.Hwnd
    on := 1
    off := 0
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", h, "UInt", 3, "Int*", &on, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", h, "UInt", 13, "Int*", &on, "UInt", 4)
    g.Show(opts)
    DllCall("RedrawWindow", "Ptr", h, "Ptr", 0, "Ptr", 0, "UInt", 0x185)
    Sleep 120
    DllCall("RedrawWindow", "Ptr", h, "Ptr", 0, "Ptr", 0, "UInt", 0x181)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", h, "UInt", 13, "Int*", &off, "UInt", 4)
}

WriteB64File(b64, path) {
    n := 0
    DllCall("crypt32\CryptStringToBinaryW", "Str", b64, "UInt", 0, "UInt", 1, "Ptr", 0, "UInt*", &n, "Ptr", 0, "Ptr", 0)
    if !n
        return
    buf := Buffer(n)
    DllCall("crypt32\CryptStringToBinaryW", "Str", b64, "UInt", 0, "UInt", 1, "Ptr", buf, "UInt*", &n, "Ptr", 0, "Ptr", 0)
    f := FileOpen(path, "w")
    f.RawWrite(buf, n)
    f.Close()
}

; ============================================================================
; Allgemeine Helfer
; ============================================================================
Num(v, d) => IsInteger(v) ? Integer(v) : d

NumF(v, d) {
    return (v != "" && IsNumber(v)) ? v + 0 : d
}

QPC() {
    static freq := 0
    if !freq
        DllCall("QueryPerformanceFrequency", "Int64*", &freq)
    c := 0
    DllCall("QueryPerformanceCounter", "Int64*", &c)
    return c * 1000 / freq
}

CleanName(v) {
    return RegExReplace(Trim(v), '[\\/:*?"<>|]', "")
}

ParsePos(d, &x, &y) {
    x := ""
    y := ""
    if d = ""
        return false
    p := StrSplit(d, ",")
    if p.Length >= 2 && IsInteger(Trim(p[1])) && IsInteger(Trim(p[2])) {
        x := Integer(Trim(p[1]))
        y := Integer(Trim(p[2]))
        return true
    }
    return false
}

; ============================================================================
; Hotkeys und Tastenwahl
; ============================================================================
BindHK(old, new, cb) {
    if old != ""
        try Hotkey "$" old, "Off"
    if new != ""
        try Hotkey "$" new, cb, "On"
}

BindClickerHK(old, new) {
    if old != "" {
        try Hotkey "$" old, "Off"
        try Hotkey "$" old " Up", "Off"
    }
    if new != "" {
        try Hotkey "$" new, ClickerDown, "On"
        try Hotkey "$" new " Up", ClickerUp, "On"
    }
}

WaitKey() {
    Suspend true
    h := InputHook("V")
    h.KeyOpt("{All}", "E")
    h.Start()
    h.Wait(8)
    h.Stop()
    Suspend false
    return h.EndKey
}

ChooseInto(ed) {
    old := ed.Value
    ed.Value := "Taste drücken …"
    k := WaitKey()
    ed.Value := (k = "" || k = "Escape") ? old : k
    return old
}

ChooseClickKey(*) {
    old := ChooseInto(edClickKey)
    BindClickerHK(old, edClickKey.Value)
}

ChooseRunKey(*) {
    old := ChooseInto(edRunKey)
    BindHK(old, edRunKey.Value, ToggleRun)
    btnRun.Text := "►  Abspielen  (" edRunKey.Value ")"
}

ChooseRecKey(*) {
    old := ChooseInto(edRecKey)
    BindHK(old, edRecKey.Value, ToggleRec)
    btnRec.Text := "●  Aufnahme  (" edRecKey.Value ")"
}

ChooseActKey(*) {
    ChooseInto(edAct)
    ChoiceClick("cact", "Taste")
}

ChooseNotKey(*) {
    old := ChooseInto(edNotKey)
    BindHK(old, edNotKey.Value, NotAus)
}

; "Feste Position" gewaehlt, aber noch keine Stelle gesetzt -> direkt auswaehlen lassen
FixedPosClicked(*) {
    if !ValidPos(edPos.Value)
        SetTimer(PickFixedPos, -1)
}

ValidPos(v) {
    p := StrSplit(v, ",")
    if p.Length < 2 || !IsInteger(Trim(p[1])) || !IsInteger(Trim(p[2]))
        return false
    return !(Integer(Trim(p[1])) = 0 && Integer(Trim(p[2])) = 0)
}

; Stelle fuer den Auto-Clicker festlegen: hinklicken oder mit der Maus draufzeigen und F2 druecken
PickFixedPos(*) {
    static busy := false
    if busy || clicking || recording
        return
    busy := true
    ChoiceClick("cpos", "Feste Position")
    SetColor(btnPickPos, CSEL)
    SetInfo("Klicke jetzt auf die Stelle im Spiel (oder zeigen + F2) · Esc = abbrechen · 15 s")
    KeyWait "LButton"
    got := false
    t0 := A_TickCount
    while A_TickCount - t0 < 15000 {
        if GetKeyState("Escape", "P")
            break
        if GetKeyState("LButton", "P") || GetKeyState("F2", "P") {
            got := true
            break
        }
        Sleep 15
    }
    if got {
        MouseGetPos &x, &y, &win
        KeyWait "LButton"
        KeyWait "F2"
        if win = g.Hwnd {
            SetInfo("Das war Vendetta selbst – ⌖ nochmal drücken und ins Spiel klicken")
        } else {
            edPos.Value := x "," y
            SetInfo("Feste Position gesetzt: " x ", " y)
        }
    } else
        SetInfo("Keine Position gewählt")
    SetColor(btnPickPos, CPANEL2)
    busy := false
}

CapturePos(*) {
    MouseGetPos &x, &y
    fc := ""
    try fc := g.FocusedCtrl
    if fc = edPos || (fc != edDetail && sel["cpos"] = "Feste Position")
        edPos.Value := x "," y
    else
        edDetail.Value := x "," y
}

PickStepKey(*) {
    SetInfo("Drücke jetzt die Taste für den Schritt (Esc = abbrechen) …")
    k := WaitKey()
    if k = "" || k = "Escape" {
        SetInfo("Abgebrochen")
        return
    }
    SetStepType("Taste")
    edDetail.Value := k
    SetInfo("Taste übernommen: " k "  ·  mit 'Hinzufügen' als Schritt anlegen")
}

NotAus(*) {
    StopAll()
    RestoreMain()
    SoundBeep 800, 120
    SetInfo("NOT-AUS ausgelöst - alles gestoppt")
}

; ============================================================================
; Status-Anzeige
; ============================================================================
UpdateInfo() {
    global bannerSt, miniSt
    anyRun := AnyRunning()
    st := recording ? 1 : anyRun ? 2 : 0
    if st != bannerSt {
        bannerSt := st
        SetColor(lbRec, st = 1 ? CRED : st = 2 ? CSWON : CPANEL2, st = 0 ? CMUTED : "FFFFFF")
    }
    sl := SelSlot()
    runTxt := ""
    boundN := 0
    runN := 0
    for sx in slots {
        if sx.hwnd
            boundN++
        if sx.running {
            runN++
            if sx.steps.Length
                runTxt .= "   " sx.name ": " sx.curStep "/" sx.steps.Length
            else
                runTxt .= "   " sx.name ": läuft"
        }
    }
    pre := sl.preset != "" ? sl.preset : "-"
    if recording
        SetTxt(lbRec, "  ●  AUFNAHME (" sl.name ")  ·  " recCount " Aktionen  ·  " Round(QPC() - lastEvT) " ms seit der letzten")
    else if anyRun
        SetTxt(lbRec, "  ►  MAKRO LÄUFT  ·" runTxt)
    else {
        total := 0
        for sp in steps
            total += sp["delay"]
        SetTxt(lbRec, "  " sl.name "  ·  Preset: " pre "  ·  " steps.Length " Schritte  ·  " Round(total / 1000, 1) " s")
    }

    if recording
        SetTxt(lbMs, "  " Round(QPC() - lastEvT) " ms seit letzter Aktion")
    else if sl.running
        SetTxt(lbMs, "  Schritt " sl.curStep "/" sl.steps.Length "  ·  " sl.curDelay " ms")
    else
        SetTxt(lbMs, "  Intervall: " Round(IntervalMs(), 1) " ms")
    SetTxt(lbCps, "  CPS: " cps)
    SetTxt(lbKeys, "Clicker: " edClickKey.Value "  ·  Makro: " edRunKey.Value "  ·  Aufnahme: " edRecKey.Value "  ·  Not-Aus: " edNotKey.Value)
    SetTxt(lbCount, "Klicks: " totalClicks "   ·   Tasten: " totalKeys)
    macroTxt := runN ? runN "x AN" : "aus"
    winTxt := "alle"
    if boundN
        winTxt := boundN "x " sel["inmode"]
    SetTxt(lbBig, Round(IntervalMs(), 1) " ms   ·   " cps " CPS")
    SetTxt(lbHome, slots.Length " Instanzen  ·  " runN " laufen  ·  " boundN " Fenster gebunden  ·  Profil: " (curProfile = "" ? "—" : curProfile) "   ")
    SetTxt(btnClick, curPage = 10 ? (Erweckung.Running ? "■  ERWECKUNG" : "▶  ERWECKEN") : curPage = 5 ? "▶  START" : curPage = 2 ? "START MAKRO" : "START ALLE")
    SetTxt(btnClk, clicking ? "■  Clicker stoppen" : "▶  Clicker starten")
    if mRows.Length
        MultiUpdate()
    ; Mini-Icon: weiss = aus, tuerkiser Schein = laeuft, blaues Auge = Instanz 2, gelbes Auge = Instanz 3
    mst := 0
    if anyRun || clicking || recording {
        blueOn := (slots.Length >= 2 && slots[2].running) || (clicking && curSlot = 2)
        yellowOn := (slots.Length >= 3 && slots[3].running) || (clicking && curSlot = 3)
        mst := 1 + (blueOn ? 1 : 0) + (yellowOn ? 2 : 0)
    }
    if IsObject(mini) && mst != miniSt {
        miniSt := mst
        SetMiniImage(mst)
    }
}

CpsTick() {
    global clickCount, cps
    cps := clickCount
    clickCount := 0
}

; ============================================================================
; Start / Stopp und Aufgaben
; ============================================================================
StartCurrent(*) {
    if curPage = 10 {
        ErwAction("run")
        return
    }
    if clicking || AnyRunning() || recording
        return
    at := Trim(edStartAt.Value)
    if RegExMatch(at, "^(\d{1,2}):(\d{2})$", &m) {
        hh := Format("{:02}", Integer(m[1]))
        target := A_Year A_Mon A_MDay hh m[2] "00"
        if target <= A_Now
            target := DateAdd(target, 1, "Days")
        secs := DateDiff(target, A_Now, "Seconds")
        SetInfo("Start um " at " (in " Round(secs / 60) " min)")
        SetTimer(DoStartCurrent, -Max(secs * 1000, 1))
        return
    }
    secs := Num(edFirstDelay.Value, 2)
    SetInfo("Start in " secs " s …")
    SetTimer(DoStartCurrent, -Max(secs * 1000, 1))
}

DoStartCurrent() {
    if !AnyRunning()
        StartSlots(curPage = 5 ? "kp" : curPage = 2 ? "macro" : "all")
}

StopAll(*) {
    global clicking
    SetTimer(DoStartCurrent, 0)
    SetTimer(StartClicker, 0)
    SetTimer(StopAll, 0)
    clicking := false
    for sl in slots
        sl.running := false
    if recording
        StopRecording()
    try Erweckung.Stop()
    SetInfo("Gestoppt")
}

ArmStop() {
    mins := Num(edStopMin.Value, 0)
    if mins > 0
        SetTimer(StopAll, -mins * 60000)
}

ExitHandler(*) {
    DllCall("winmm\timeEndPeriod", "UInt", 1)
    try ErwAutoSave()
    try SaveSession()
}

TaskCount(sl, mode) {
    n := 0
    if (mode = "all" || mode = "macro") && sl.steps.Length > 0
        n++
    if (mode = "all" || mode = "keys" || mode = "kp") && sl.seqOn && SeqHasKeys(sl)
        n++
    if (mode = "all" || mode = "keys" || mode = "kp") && sl.sglOn && sl.sglKey != ""
        n++
    if (mode = "all" || mode = "points" || mode = "kp") && sl.ptOn && PtsHaveData(sl)
        n++
    return n
}

LaunchTasks(sl, mode) {
    if sl.tasks > 0
        return 0
    n := TaskCount(sl, mode)
    if !n
        return 0
    sl.running := true
    if (mode = "all" || mode = "macro") && sl.steps.Length > 0 {
        sl.tasks++
        SetTimer(RunMacro.Bind(sl), -1)
    }
    if (mode = "all" || mode = "keys" || mode = "kp") && sl.seqOn && SeqHasKeys(sl) {
        sl.tasks++
        SetTimer(SeqLoop.Bind(sl), -1)
    }
    if (mode = "all" || mode = "keys" || mode = "kp") && sl.sglOn && sl.sglKey != "" {
        sl.tasks++
        SetTimer(SingleLoop.Bind(sl), -1)
    }
    if (mode = "all" || mode = "points" || mode = "kp") && sl.ptOn && PtsHaveData(sl) {
        sl.tasks++
        SetTimer(PointLoop.Bind(sl), -1)
    }
    return n
}

StartSlots(mode) {
    if recording || clicking
        return
    first := !AnyRunning()
    started := 0
    for sl in slots {
        if sl.active && !sl.running && LaunchTasks(sl, mode)
            started++
    }
    if !started {
        SetInfo("Nichts zu starten (Instanz AN + Makro, Tasten-Reihe oder Einzeltaste nötig)")
        return
    }
    if first {
        StartTypePoll()
        ArmStop()
        SetColor(btnRun, CRUNBG, CREDTXT)
        ToMini()
    }
    suffix := started > 1 ? "en" : ""
    SetInfo("Läuft (" started " Instanz" suffix ") - Stop mit " edRunKey.Value)
}

TaskDone(sl) {
    sl.tasks--
    if sl.tasks > 0
        return
    sl.tasks := 0
    sl.running := false
    ReleaseAll(sl)
    if !AnyRunning() {
        StopTypePoll()
        SetColor(btnRun, CPANEL2, CTXT)
        SetInfo("Bereit")
    }
}

StartSlot(i) {
    if clicking || recording
        return
    sl := slots[i]
    if sl.running
        return
    first := !AnyRunning()
    if !LaunchTasks(sl, "all") {
        SetInfo(sl.name ": nichts zu starten (Makro, Tasten-Reihe oder Einzeltaste)")
        return
    }
    if first {
        StartTypePoll()
        ArmStop()
        SetColor(btnRun, CRUNBG, CREDTXT)
        ToMini()
    }
    SetInfo(sl.name " gestartet")
}

AnyRunning() {
    for sl in slots {
        if sl.running
            return true
    }
    return false
}

SelSlot() {
    return slots[curSlot]
}

SetSteps(arr) {
    global steps
    steps := arr
    slots[curSlot].steps := arr
}

SelectSlot(i, *) {
    global steps, curSlot
    if recording {
        SetInfo("Während der Aufnahme kann die Instanz nicht gewechselt werden")
        return
    }
    if i < 1 || i > slots.Length
        return
    curSlot := i
    steps := slots[i].steps
    Refresh()
    RowsToUI()
    PtsToUI()
    SyncWinDD()
    UpdateHeader()
    SetInfo(slots[i].name " wird bearbeitet (oben rechts oder in der Tabelle wechseln)")
}

; ============================================================================
; Auto-Clicker
; ============================================================================
IntervalMs() {
    v := edMs.Value
    return (IsNumber(v) && v > 0) ? v + 0 : 100
}

CpsChanged(*) {
    global syncing
    if syncing
        return
    v := edCps.Value
    if IsNumber(v) && v > 0 {
        syncing := true
        edMs.Value := Round(1000 / v, 2)
        syncing := false
    }
}

MsChanged(*) {
    global syncing
    if syncing
        return
    v := edMs.Value
    if IsNumber(v) && v > 0 {
        syncing := true
        edCps.Value := Round(1000 / v, 2)
        syncing := false
    }
}

SetCps(n, *) {
    edCps.Value := n
    CpsChanged()
}

ClickerDown(*) {
    global clicking
    if recording || AnyRunning()
        return
    if sel["cmode"] = "Umschalten" {
        if clicking
            clicking := false
        else
            SetTimer(StartClicker, -1)
    } else if !clicking
        SetTimer(StartClicker, -1)
}

ClickerUp(*) {
    global clicking
    if sel["cmode"] = "Halten"
        clicking := false
}

StartClicker() {
    global clicking, clickCount, totalKeys, totalClicks
    if clicking || recording || AnyRunning()
        return
    sl := SelSlot()
    act := sel["cact"]
    key := Trim(edAct.Value)
    if act = "Taste" && key = "" {
        SetInfo("Keine Aktionstaste gewählt")
        return
    }
    btn := sel["cbtn"] = "Links" ? "Left" : sel["cbtn"] = "Mitte" ? "Middle" : "Right"
    interval := IntervalMs()
    unl := sel["unl"]
    vari := sel["var"]
    hold := unl ? 0 : Num(edCHold.Value, 5)
    hold := Min(hold, Floor(interval / 2))

    fixed := sel["cpos"] = "Feste Position"
    px := 0, py := 0
    if fixed && !ValidPos(edPos.Value) {
        SetInfo("Feste Position ist noch nicht gesetzt – rechts auf ⌖ drücken und ins Spiel klicken")
        return
    }
    if fixed {
        p := StrSplit(edPos.Value, ",")
        if p.Length >= 2 && IsInteger(Trim(p[1])) && IsInteger(Trim(p[2])) {
            px := Integer(Trim(p[1]))
            py := Integer(Trim(p[2]))
        } else
            fixed := false
    }

    if !fixed && (BgOn(sl) || SwapOn(sl)) {
        MouseGetPos &px, &py   ; im Hintergrund-Modus Klickposition beim Start merken
        fixed := true
    }

    clicking := true
    StartTypePoll()
    ArmStop()
    ToMini()
    SetInfo("Clicker läuft - Stop mit " edClickKey.Value)
    SetColor(btnClick, CSEL)

    while clicking {
        if IsPaused(sl) {
            SetInfo("Pausiert - " PauseReason(sl) " …")
            while clicking && IsPaused(sl)
                Sleep 20
            SetInfo("Clicker läuft - Stop mit " edClickKey.Value)
            continue
        }
        t0 := QPC()
        swap := SwapOn(sl)
        if swap
            SwapBegin(sl)
        if act = "Taste" {
            if hold > 0 {
                KeySend(sl, key, "down")
                Sleep hold
                KeySend(sl, key, "up")
            } else
                KeySend(sl, key, "tap")
        } else {
            cxp := fixed ? px : ""
            cyp := fixed ? py : ""
            if hold > 0 {
                MouseSend(sl, btn, "down", cxp, cyp)
                Sleep hold
                MouseSend(sl, btn, "up", cxp, cyp)
            } else
                MouseSend(sl, btn, "tap", cxp, cyp)
        }
        if swap
            SwapEnd(sl)
        clickCount++
        if act = "Taste"
            totalKeys++
        else
            totalClicks++

        if unl {
            Sleep -1
        } else {
            iv := vari ? interval * (1 + Random(-20, 20) / 100) : interval
            nextT := t0 + iv
            while clicking {
                rem := nextT - QPC()
                if rem <= 0 || IsPaused(sl)
                    break
                Sleep(rem > 2 ? 1 : -1)
            }
        }
    }
    StopTypePoll()
    SetColor(btnClick, CACC)
    SetInfo("Bereit")
}

; ============================================================================
; Makro: Schrittliste
; ============================================================================
ReadForm() {
    return Map(
        "type", stepType,
        "detail", Trim(edDetail.Value),
        "hold", Num(edHold.Value, 50),
        "delay", Num(edDelay.Value, 300)
    )
}

Refresh(sel := 0) {
    lv.Opt("-Redraw")
    lv.Delete()
    for i, s in steps
        lv.Add(, i, s["type"], s["detail"], s["hold"], s["delay"])
    lv.Opt("+Redraw")
    if sel > 0 && sel <= steps.Length
        lv.Modify(sel, "Select Focus Vis")
}

OnSelect(ctrl, item, selected) {
    if !selected
        return
    s := steps[item]
    SetStepType(s["type"])
    edDetail.Value := s["detail"]
    edHold.Value := s["hold"]
    edDelay.Value := s["delay"]
}

AddStep(*) {
    steps.Push(ReadForm())
    Refresh(steps.Length)
}

UpdateStep(*) {
    r := lv.GetNext()
    if !r
        return
    steps[r] := ReadForm()
    Refresh(r)
}

DeleteStep(*) {
    r := lv.GetNext()
    if !r
        return
    steps.RemoveAt(r)
    Refresh(Min(r, steps.Length))
}

MoveStep(dir) {
    r := lv.GetNext()
    n := r + dir
    if !r || n < 1 || n > steps.Length
        return
    tmp := steps[r], steps[r] := steps[n], steps[n] := tmp
    Refresh(n)
}

ClearAll(*) {
    SetSteps([])
    Refresh()
}

; ============================================================================
; Makro: Wiedergabe
; ============================================================================
ToggleRun(*) {
    if recording || clicking
        return
    if AnyRunning() {
        for sl in slots
            sl.running := false
        return
    }
    StartSlots("all")
}

RunMacro(sl) {
    loops := Num(edLoops.Value, 0)
    n := 0
    while sl.running {
        n++
        for i, st in sl.steps {
            if !sl.running
                break
            sl.curStep := i
            sl.curDelay := st["delay"]
            PauseGate(sl)
            if !sl.running
                break
            DoStep(sl, st)
        }
        if loops > 0 && n >= loops
            break
    }
    TaskDone(sl)
}

ReleaseAll(sl) {
    sw := SwapOn(sl) && (sl.held.Count || sl.heldM.Count)
    if sw
        SwapBegin(sl)
    for k in sl.held
        KeySend(sl, k, "up")
    sl.held.Clear()
    for b in sl.heldM
        MouseSend(sl, b, "up")
    sl.heldM.Clear()
    if sw
        SwapEnd(sl)
}

WaitMs(sl, ms) {
    if ms <= 0
        return
    target := QPC() + ms
    while sl.running {
        if IsPaused(sl) {
            t1 := QPC()
            PauseGate(sl)
            target += QPC() - t1
        }
        rem := target - QPC()
        if rem <= 0
            break
        Sleep(rem > 2 ? 1 : -1)
    }
}

DoStep(sl, s) {
    global totalClicks, totalKeys
    t := s["type"], d := s["detail"], h := s["hold"]
    swap := SwapOn(sl) && t != "Nur warten" && t != "Mausbewegung"
    if swap
        SwapBegin(sl)
    switch t {
        case "Taste":
            totalKeys++
            if d != "" {
                KeySend(sl, d, "down")
                sl.held[d] := 1
                WaitMs(sl, h)
                if sl.held.Has(d) {
                    KeySend(sl, d, "up")
                    sl.held.Delete(d)
                }
            }
        case "Linksklick", "Rechtsklick", "Mittelklick":
            btn := t = "Linksklick" ? "Left" : t = "Rechtsklick" ? "Right" : "Middle"
            totalClicks++
            ParsePos(d, &x, &y)
            MouseSend(sl, btn, "down", x, y)
            sl.heldM[btn] := 1
            WaitMs(sl, h)
            if sl.heldM.Has(btn) {
                MouseSend(sl, btn, "up", x, y)
                sl.heldM.Delete(btn)
            }
        case "Mausbewegung":
            if ParsePos(d, &x, &y) {
                if BgOn(sl) {
                    sl.bgX := x
                    sl.bgY := y
                    sl.bgHas := true
                } else
                    MouseMove x, y, 0
            }
        case "Taste runter":
            totalKeys++
            if d != "" {
                KeySend(sl, d, "down")
                sl.held[d] := 1
            }
        case "Taste hoch":
            if d != "" {
                KeySend(sl, d, "up")
                if sl.held.Has(d)
                    sl.held.Delete(d)
            }
        case "Maus runter", "Maus hoch":
            p := StrSplit(d, " ", , 2)
            btn := p.Length >= 1 && p[1] != "" ? p[1] : "Left"
            x := ""
            y := ""
            if p.Length >= 2
                ParsePos(p[2], &x, &y)
            if t = "Maus runter" {
                totalClicks++
                MouseSend(sl, btn, "down", x, y)
                sl.heldM[btn] := 1
            } else {
                MouseSend(sl, btn, "up", x, y)
                if sl.heldM.Has(btn)
                    sl.heldM.Delete(btn)
            }
    }
    if swap
        SwapEnd(sl)
    WaitMs(sl, s["delay"])
}

; ============================================================================
; Makro: Aufnahme
; ============================================================================
ToggleRec(*) {
    if AnyRunning() || clicking
        return
    if recording
        StopRecording()
    else
        StartRecording()
}

IgnoreKey(name) {
    return name = "F2" || name = edRunKey.Value || name = edRecKey.Value || name = edClickKey.Value || name = edNotKey.Value || SlotKeyName(name)
}

AddEv(typ, detail) {
    global lastEvT, recLast, recCount
    t := QPC()
    ; Wartezeit des vorherigen Schritts jetzt nachtragen
    if recLast > 0 && recLast <= steps.Length {
        d := Round(t - lastEvT)
        steps[recLast]["delay"] := d
        lv.Modify(recLast, "Col5", d)
    }
    lastEvT := t
    steps.Push(Map("type", typ, "detail", detail, "hold", 0, "delay", 0))
    recLast := steps.Length
    recCount++
    lv.Add(, recLast, typ, detail, 0, 0)
    lv.Modify(recLast, "Vis")
}

StartRecording() {
    global recording, ih, downKeys, mDown, lastX, lastY, lastEvT, recLast, recCount
    recording := true
    recLast := 0
    recCount := 0
    downKeys := Map()
    mDown := Map()
    lastEvT := QPC()
    MouseGetPos &lastX, &lastY

    ih := InputHook("V L0")
    ih.KeyOpt("{All}", "N")
    ih.OnKeyDown := RecKeyDown
    ih.OnKeyUp := RecKeyUp
    ih.Start()

    for b in ["LButton", "RButton", "MButton"] {
        Hotkey "~" b, RecMouseDown, "On"
        Hotkey "~" b " Up", RecMouseUp, "On"
    }
    if sel["recmove"]
        SetTimer RecMove, 40
    SetInfo("AUFNAHME läuft - Stop mit " edRecKey.Value)
    SetColor(btnRec, CRED)
}

StopRecording() {
    global recording, recLast
    try ih.Stop()
    SetTimer RecMove, 0
    for b in ["LButton", "RButton", "MButton"] {
        try Hotkey "~" b, "Off"
        try Hotkey "~" b " Up", "Off"
    }

    ; noch gedrueckte Tasten sauber loslassen
    for k in downKeys
        AddEv("Taste hoch", k)
    MouseGetPos &x, &y
    for b in mDown
        AddEv("Maus hoch", b " " x "," y)
    downKeys.Clear()
    mDown.Clear()

    if recLast > 0 && recLast <= steps.Length {
        steps[recLast]["delay"] := 300
        lv.Modify(recLast, "Col5", 300)
    }
    recording := false
    SetColor(btnRec, CPANEL2)
    SetInfo("Aufnahme beendet (" recCount " Aktionen)")
}

RecKeyDown(hookObj, vk, sc) {
    name := GetKeyName(Format("vk{:02X}sc{:03X}", vk, sc))
    if name = "" || IgnoreKey(name) || downKeys.Has(name)
        return
    downKeys[name] := 1
    AddEv("Taste runter", name)
}

RecKeyUp(hookObj, vk, sc) {
    name := GetKeyName(Format("vk{:02X}sc{:03X}", vk, sc))
    if !downKeys.Has(name)
        return
    downKeys.Delete(name)
    AddEv("Taste hoch", name)
}

RecMouseDown(hk) {
    MouseGetPos &x, &y, &win
    if win = g.Hwnd
        return
    btn := mouseNames[StrReplace(StrReplace(hk, "~"), " Up")]
    mDown[btn] := 1
    AddEv("Maus runter", btn " " x "," y)
}

RecMouseUp(hk) {
    btn := mouseNames[StrReplace(StrReplace(hk, "~"), " Up")]
    if !mDown.Has(btn)
        return
    MouseGetPos &x, &y
    mDown.Delete(btn)
    AddEv("Maus hoch", btn " " x "," y)
}

RecMove() {
    global lastX, lastY
    MouseGetPos &x, &y
    if x != lastX || y != lastY {
        lastX := x
        lastY := y
        AddEv("Mausbewegung", x "," y)
    }
}

; ============================================================================
; Tasten-Reihe und Einzeltaste
; ============================================================================
NewRows() {
    arr := []
    Loop 12
        arr.Push(Map("key", "", "delay", "", "unit", "ms", "hold", "", "forever", false))
    return arr
}

RowsToUI() {
    sl := SelSlot()
    for i, r in sl.rows {
        rowKey[i].Value := r["key"]
        rowDelay[i].Value := r["delay"]
        rowUnit[i].Text := r["unit"]
        rowHold[i].Value := r["hold"]
        SetForeverTile(i, r["forever"])
    }
    btnSeq.Text := (sl.seqOn ? "☑ " : "☐ ") "der Reihe nach (1→…→12)"
    SetColor(btnSeq, sl.seqOn ? CSEL : CPANEL2)
    btnSgl.Text := (sl.sglOn ? "☑ " : "☐ ") "Aktiv"
    SetColor(btnSgl, sl.sglOn ? CSEL : CPANEL2)
    edSglKey.Value := sl.sglKey
    edSglDelay.Value := sl.sglDelay
    edRounds.Value := sl.rounds
}

SetForeverTile(i, on) {
    rowFor[i].Text := on ? "x" : ""
    SetColor(rowFor[i], on ? CSEL : CPANEL2)
}

RowChange(i, field, ctrl, *) {
    slots[curSlot].rows[i][field] := Trim(ctrl.Value)
}

UnitToggle(i, *) {
    r := slots[curSlot].rows[i]
    r["unit"] := r["unit"] = "ms" ? "sec" : "ms"
    rowUnit[i].Text := r["unit"]
}

ForeverToggle(i, *) {
    r := slots[curSlot].rows[i]
    r["forever"] := !r["forever"]
    SetForeverTile(i, r["forever"])
}

SeqToggle(*) {
    sl := SelSlot()
    sl.seqOn := !sl.seqOn
    btnSeq.Text := (sl.seqOn ? "☑ " : "☐ ") "der Reihe nach (1→…→12)"
    SetColor(btnSeq, sl.seqOn ? CSEL : CPANEL2)
}

SglToggle(*) {
    sl := SelSlot()
    sl.sglOn := !sl.sglOn
    btnSgl.Text := (sl.sglOn ? "☑ " : "☐ ") "Aktiv"
    SetColor(btnSgl, sl.sglOn ? CSEL : CPANEL2)
}

SglChange(field, ctrl, *) {
    sl := SelSlot()
    v := Trim(ctrl.Value)
    if field = "key"
        sl.sglKey := v
    else if field = "delay"
        sl.sglDelay := v
    else
        sl.rounds := v
}

ShowKeyList(*) {
    MsgBox("Buchstaben / Zahlen:  a b c ... z   0 1 2 ... 9`n"
        . "Funktionstasten:  F1 ... F12`n"
        . "Sondertasten:  Space  Enter  Tab  Escape  Backspace  Delete`n"
        . "Pfeile:  Up  Down  Left  Right`n"
        . "Ziffernblock:  Numpad0 ... Numpad9`n"
        . "Modifier:  LShift  LCtrl  LAlt  RShift  RCtrl  RAlt`n`n"
        . "Einfach so eintragen, z. B.  1   oder   F5   oder   Space", "Tastenliste", "Iconi")
}

SeqHasKeys(sl) {
    for r in sl.rows {
        if r["key"] != ""
            return true
    }
    return false
}

SeqLoop(sl) {
    global totalKeys
    for r in sl.rows {
        key := r["key"]
        if key != "" && r["forever"] {
            KeySend(sl, key, "down")
            sl.held[key] := 1
        }
    }
    n := 0
    while sl.running {
        anyKey := false
        for i, r in sl.rows {
            if !sl.running
                break
            key := r["key"]
            if key = "" || r["forever"]
                continue
            anyKey := true
            PauseGate(sl)
            if !sl.running
                break
            sl.curStep := i
            totalKeys++
            hold := NumF(r["hold"], 0)
            if hold > 0 {
                KeySend(sl, key, "down")
                sl.held[key] := 1
                WaitMs(sl, hold)
                if sl.held.Has(key) {
                    KeySend(sl, key, "up")
                    sl.held.Delete(key)
                }
            } else
                KeySend(sl, key, "tap")
            d := NumF(r["delay"], 0) * (r["unit"] = "sec" ? 1000 : 1)
            WaitMs(sl, Max(d, 10))
        }
        n++
        rounds := Num(sl.rounds, 0)
        if rounds > 0 && n >= rounds
            break
        if !anyKey
            WaitMs(sl, 100)
    }
    TaskDone(sl)
}

SingleLoop(sl) {
    global totalKeys
    while sl.running {
        PauseGate(sl)
        if !sl.running
            break
        key := Trim(sl.sglKey)
        if key != "" {
            totalKeys++
            KeySend(sl, key, "tap")
        }
        WaitMs(sl, Max(NumF(sl.sglDelay, 500), 10))
    }
    TaskDone(sl)
}

; ============================================================================
; Klickpunkte
; ============================================================================
NewPts() {
    arr := []
    Loop 10
        arr.Push(Map("x", "", "y", "", "delay", "", "unit", "ms", "cnt", "1", "btn", "Links"))
    return arr
}

PtValid(pt) {
    return IsInteger(pt["x"]) && IsInteger(pt["y"])
}

PtsHaveData(sl) {
    for pt in sl.pts {
        if PtValid(pt)
            return true
    }
    return false
}

PtsToUI() {
    sl := SelSlot()
    for i, pt in sl.pts {
        ptX[i].Value := pt["x"]
        ptY[i].Value := pt["y"]
        ptDelay[i].Value := pt["delay"]
        ptUnit[i].Text := pt["unit"]
        ptCnt[i].Value := pt["cnt"]
        ptBtn[i].Text := pt["btn"]
    }
    btnPtOn.Text := (sl.ptOn ? "☑ " : "☐ ") "der Reihe nach (1→…→10)"
    SetColor(btnPtOn, sl.ptOn ? CSEL : CPANEL2)
    edPtRounds.Value := sl.ptRounds
}

PtChange(i, field, ctrl, *) {
    slots[curSlot].pts[i][field] := Trim(ctrl.Value)
}

PtUnitToggle(i, *) {
    pt := slots[curSlot].pts[i]
    pt["unit"] := pt["unit"] = "ms" ? "sec" : "ms"
    ptUnit[i].Text := pt["unit"]
}

PtBtnToggle(i, *) {
    pt := slots[curSlot].pts[i]
    pt["btn"] := pt["btn"] = "Links" ? "Rechts" : pt["btn"] = "Rechts" ? "Mitte" : "Links"
    ptBtn[i].Text := pt["btn"]
}

PtOnToggle(*) {
    sl := SelSlot()
    sl.ptOn := !sl.ptOn
    btnPtOn.Text := (sl.ptOn ? "☑ " : "☐ ") "der Reihe nach (1→…→10)"
    SetColor(btnPtOn, sl.ptOn ? CSEL : CPANEL2)
}

PtRoundsChange(ctrl, *) {
    SelSlot().ptRounds := Trim(ctrl.Value)
}

PtSet(i, *) {
    global pointPick
    pointPick := i
    SetInfo("Klicke im Spiel auf den Zielpunkt " i " (der Klick wird abgefangen, 15 s) …")
    Hotkey "$*LButton", PointPicked, "On"
    SetTimer(PointPickTimeout, -15000)
}

PointPicked(*) {
    global pointPick
    try Hotkey "$*LButton", "Off"
    SetTimer(PointPickTimeout, 0)
    i := pointPick
    pointPick := 0
    if !i
        return
    MouseGetPos &mx, &my
    sl := SelSlot()
    x := mx
    y := my
    where := " (Bildschirm)"
    if sl.hwnd && WinExist("ahk_id " sl.hwnd) {
        buf := Buffer(8, 0)
        DllCall("ClientToScreen", "Ptr", sl.hwnd, "Ptr", buf)
        x := mx - NumGet(buf, 0, "Int")
        y := my - NumGet(buf, 4, "Int")
        where := " (relativ zum Fenster)"
    }
    ptX[i].Value := x
    ptY[i].Value := y
    SetInfo("Punkt " i " gesetzt: " x ", " y where)
}

PointPickTimeout() {
    global pointPick
    try Hotkey "$*LButton", "Off"
    pointPick := 0
    SetInfo("Punkt setzen abgebrochen")
}

PtScreen(sl, pt, &sx, &sy) {
    sx := Integer(pt["x"])
    sy := Integer(pt["y"])
    if sl.hwnd && WinExist("ahk_id " sl.hwnd) {
        buf := Buffer(8, 0)
        DllCall("ClientToScreen", "Ptr", sl.hwnd, "Ptr", buf)
        sx += NumGet(buf, 0, "Int")
        sy += NumGet(buf, 4, "Int")
    }
}

PointLoop(sl) {
    global totalClicks
    n := 0
    while sl.running {
        anyPt := false
        for i, pt in sl.pts {
            if !sl.running
                break
            if !PtValid(pt)
                continue
            anyPt := true
            PauseGate(sl)
            if !sl.running
                break
            sl.curStep := i
            PtScreen(sl, pt, &sx, &sy)
            cnt := Max(Num(pt["cnt"], 1), 1)
            btn := pt["btn"] = "Rechts" ? "Right" : pt["btn"] = "Mitte" ? "Middle" : "Left"
            Loop cnt {
                if !sl.running
                    break
                totalClicks++
                swap := SwapOn(sl)
                if swap
                    SwapBegin(sl)
                MouseSend(sl, btn, "tap", sx, sy)
                if swap
                    SwapEnd(sl)
                WaitMs(sl, 30)
            }
            d := NumF(pt["delay"], 0) * (pt["unit"] = "sec" ? 1000 : 1)
            WaitMs(sl, Max(d, 10))
        }
        n++
        rounds := Num(sl.ptRounds, 0)
        if rounds > 0 && n >= rounds
            break
        if !anyPt
            WaitMs(sl, 100)
    }
    TaskDone(sl)
}

PtShowToggle(*) {
    global ptShowOn
    ptShowOn := !ptShowOn
    btnPtShow.Text := (ptShowOn ? "☑ " : "☐ ") "Auf Bildschirm zeigen"
    SetColor(btnPtShow, ptShowOn ? CSEL : CPANEL2)
    if ptShowOn {
        UpdateMarkers()
        SetTimer(UpdateMarkers, 400)
    } else {
        SetTimer(UpdateMarkers, 0)
        for m in markers
            m.Hide()
    }
}

UpdateMarkers() {
    if !ptShowOn
        return
    if !markers.Length {
        Loop 10 {
            m := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20", "Vendetta Punkt " A_Index)
            m.BackColor := CACC
            m.MarginX := 0
            m.MarginY := 0
            m.SetFont("s9 bold cFFFFFF", "Segoe UI")
            m.Add("Text", "x0 y0 w24 h24 Center +0x200 BackgroundTrans", A_Index)
            markers.Push(m)
        }
    }
    sl := SelSlot()
    ox := 0
    oy := 0
    if sl.hwnd && WinExist("ahk_id " sl.hwnd) {
        buf := Buffer(8, 0)
        DllCall("ClientToScreen", "Ptr", sl.hwnd, "Ptr", buf)
        ox := NumGet(buf, 0, "Int")
        oy := NumGet(buf, 4, "Int")
    }
    for i, pt in sl.pts {
        m := markers[i]
        if !PtValid(pt) {
            m.Hide()
            continue
        }
        px := ox + Integer(pt["x"]) - 12
        py := oy + Integer(pt["y"]) - 12
        m.Show("x" px " y" py " w24 h24 NA")
    }
}

; ============================================================================
; Instanzen-Tabelle (START-Tab)
; ============================================================================
RowCall(fn, r, args*) {
    idx := listOff + r
    if idx < 1 || idx > slots.Length
        return
    fn(idx, args*)
}

MultiRefresh() {
    global listOff
    UpdateHeader()
    if !mRows.Length
        return
    listOff := Max(0, Min(listOff, slots.Length - visRows))
    vis := (curPage = 8)
    for r, row in mRows {
        idx := listOff + r
        if idx > slots.Length || r > visRows {
            for c in row["all"]
                c.Visible := false
            continue
        }
        for c in row["all"]
            c.Visible := vis
        sl := slots[idx]
        SetTxt(row["win"], "  " ShortText(WinLabel(sl.hwnd), 26))
        SetTxt(row["keys"], "  " ShortText(sl.presetKeys = "" ? "—" : sl.presetKeys, 12))
        SetTxt(row["pts"], "  " ShortText(sl.presetPts = "" ? "—" : sl.presetPts, 12))
        SetTxt(row["mac"], "  " ShortText(sl.presetMacro = "" ? "—" : sl.presetMacro, 12))
        if row["name"].Value != sl.name
            row["name"].Value := sl.name
        SetColor(row["mark"], idx = curSlot ? CACC : CROW)
        SetTxt(row["sk"], sl.startKey = "" ? "—" : sl.startKey)
        SetTxt(row["xk"], sl.stopKey = "" ? "—" : sl.stopKey)
        if row["actOn"] != sl.active {
            row["actOn"] := sl.active
            try row["act"].Value := "*w44 *h22 " (sl.active ? swOnPath : swOffPath)
        }
        row["state"] := ""
    }
    last := Min(listOff + visRows, slots.Length)
    SetTxt(lbRowsInfo, (listOff + 1) "–" last " von " slots.Length)
    UpdateScrollbar()
    MultiUpdate()
    ; Schalter zuletzt neu zeichnen: der Zeilen-Hintergrund liegt darunter und
    ; wuerde sie sonst beim Neuzeichnen verdecken (Schalter "verschwindet")
    SetTimer(RepaintSwitches, -40)
}

RepaintSwitches() {
    if curPage != 8
        return
    for r, row in mRows
        if r <= visRows && listOff + r <= slots.Length
            DllCall("RedrawWindow", "Ptr", row["act"].Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x101)
}

MultiUpdate() {
    for r, row in mRows {
        idx := listOff + r
        if idx > slots.Length || r > visRows
            continue
        sl := slots[idx]
        if sl.running {
            if IsPaused(sl) {
                st := "p"
                txt := "Pausiert"
            } else {
                st := "r"
                txt := sl.steps.Length ? "Läuft " sl.curStep "/" sl.steps.Length : "Läuft"
            }
        } else {
            st := "s"
            txt := sl.steps.Length ? "Bereit · " sl.steps.Length " Schritte" : "Gestoppt"
        }
        SetTxt(row["st"], txt)
        if st != row["state"] {
            row["state"] := st
            row["dot"].SetFont("c" (st = "r" ? CGREEN : st = "p" ? CYELLOW : COFF))
            row["st"].SetFont("c" (st = "s" ? CMUTED : CTXT))
            SetTxt(row["go"], st = "s" ? "▶" : "■")
            SetColor(row["go"], st = "s" ? CPANEL2 : CRUNBG, st = "s" ? CTXT : CREDTXT)
            DllCall("RedrawWindow", "Ptr", row["dot"].Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x105)
            DllCall("RedrawWindow", "Ptr", row["st"].Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x105)
        }
    }
}

MultiRename(i, ctrl, *) {
    nn := Trim(ctrl.Value)
    if nn = ""
        return
    sl := slots[i]
    sl.name := SubStr(nn, 1, 24)
    SaveSession()
}

MultiToggle(i, *) {
    ToggleSlotActive(i)
}

ToggleSlotActive(i, *) {
    sl := slots[i]
    sl.active := !sl.active
    MultiRefresh()
    SaveSession()
}

MultiWin(i, idx) {
    slots[i].hwnd := (idx > 1 && idx <= winList.Length) ? winList[idx] : 0
    slots[i].msgHwnd := 0
    if slots[i].hwnd
        EnsureBgMode()
    MultiRefresh()
    SetInfo(slots[i].name ": Fenster " (slots[i].hwnd ? "gebunden" : "gelöst"))
}

MultiPick(i, *) {
    PickWindowFor(i)
}

PickWinMenu(i, *) {
    m := Menu()
    for k, label in winItems
        m.Add(label, MenuWinPicked.Bind(i, k))
    try m.Check(winItems[WinIndexOf(slots[i].hwnd)])
    m.Add()
    m.Add("↻ Liste aktualisieren", (*) => RefreshWindows())
    m.Show()
}

MenuWinPicked(i, k, *) {
    MultiWin(i, k)
}

WinIndexOf(hw) {
    for k, w in winList {
        if hw && w = hw
            return k
    }
    return 1
}

WinLabel(hw) {
    if !hw
        return "kein Fenster"
    k := WinIndexOf(hw)
    if k > 1 && k <= winItems.Length
        return winItems[k]
    return WinExist("ahk_id " hw) ? "Fenster" : "Fenster weg"
}

ShortText(t, n) {
    return StrLen(t) > n ? SubStr(t, 1, n - 1) "…" : t
}

PickPresetMenu(i, part, *) {
    m := Menu()
    names := PresetNames()
    if !names.Length {
        m.Add("(noch keine Presets)", (*) => 0)
        m.Disable("(noch keine Presets)")
    }
    cur := part = "keys" ? slots[i].presetKeys : part = "points" ? slots[i].presetPts : slots[i].presetMacro
    for nm in names {
        m.Add(nm, MenuPresetPicked.Bind(i, part, nm))
        if nm = cur
            m.Check(nm)
    }
    m.Show()
}

MenuPresetPicked(i, part, nm, *) {
    LoadPreset(nm, i, true, part)
    MultiRefresh()
}

MultiGoStop(i, *) {
    if slots[i].running
        slots[i].running := false
    else
        StartSlot(i)
    MultiUpdate()
}

MultiKeyBtn(i, which, ctrl, *) {
    ctrl.Text := "…"
    k := WaitKey()
    sl := slots[i]
    cur := which = "start" ? sl.startKey : sl.stopKey
    if k = "Escape"
        newk := ""
    else if k = ""
        newk := cur
    else
        newk := k
    if which = "start"
        sl.startKey := newk
    else
        sl.stopKey := newk
    ctrl.Text := newk = "" ? "—" : newk
    BindSlotKey(i, which)
    SaveSession()
}

MultiKeyStart(i, ctrl, *) {
    MultiKeyBtn(i, "start", ctrl)
}

MultiKeyStop(i, ctrl, *) {
    MultiKeyBtn(i, "stop", ctrl)
}

BindSlotKey(i, which) {
    sl := slots[i]
    if which = "start" {
        if sl.boundStart != ""
            try Hotkey "$" sl.boundStart, "Off"
        sl.boundStart := sl.startKey
        if sl.startKey != ""
            try Hotkey "$" sl.startKey, SlotStartKey.Bind(sl), "On"
    } else {
        if sl.boundStop != ""
            try Hotkey "$" sl.boundStop, "Off"
        sl.boundStop := sl.stopKey
        if sl.stopKey != ""
            try Hotkey "$" sl.stopKey, SlotStopKey.Bind(sl), "On"
    }
}

SlotStartKey(sl, *) {
    StartSlot(sl.n)
}

SlotStopKey(sl, *) {
    sl.running := false
}

SlotKeyName(name) {
    for sl in slots {
        if (sl.startKey != "" && sl.startKey = name) || (sl.stopKey != "" && sl.stopKey = name)
            return true
    }
    return false
}

AddSlot(*) {
    global listOff
    if slots.Length >= 50 {
        SetInfo("Maximal 50 Instanzen")
        return
    }
    sl := Slot(slots.Length + 1)
    slots.Push(sl)
    listOff := Max(0, slots.Length - visRows)
    MultiRefresh()
    SaveSession()
    SetInfo(sl.name " hinzugefügt")
}

RemoveSlot(*) {
    global curSlot, listOff
    if slots.Length <= 1 {
        SetInfo("Mindestens eine Instanz bleibt bestehen")
        return
    }
    sl := slots[curSlot]
    if sl.running {
        SetInfo("Erst " sl.name " stoppen")
        return
    }
    if MsgBox("Instanz '" sl.name "' entfernen?", "Vendetta", "YesNo Icon?") != "Yes"
        return
    sl.startKey := ""
    sl.stopKey := ""
    BindSlotKey(sl.n, "start")
    BindSlotKey(sl.n, "stop")
    slots.RemoveAt(curSlot)
    for k, sx in slots
        sx.n := k
    curSlot := Min(curSlot, slots.Length)
    listOff := Max(0, Min(listOff, slots.Length - visRows))
    SelectSlot(curSlot)
    SaveSession()
    SetInfo(sl.name " entfernt")
}

ScrollRows(d, *) {
    global listOff
    nl := Max(0, Min(listOff + d, slots.Length - visRows))
    if nl = listOff
        return
    listOff := nl
    MultiRefresh()
}

SyncWinDD() {
    MultiRefresh()
}

; ============================================================================
; Fenster: Scrollbar, Mausrad, Größe
; ============================================================================
CaptureLayout() {
    global layoutReady
    for c in bottomCtrls {
        c.GetPos(, &y)
        c.baseY := y
    }
    layoutReady := true
}

OnResize(guiObj, minMax, w, h) {
    if minMax = -1 || !layoutReady
        return
    ; erst anpassen, wenn das Ziehen kurz ruht (keine Zwischenstaende, keine Reste)
    SetTimer(Relayout, -40)
}

Relayout() {
    global visRows
    static lastCh := -1
    g.GetClientPos(, , , &ch)          ; echte Hoehe in denselben Einheiten wie Move()
    if ch = lastCh
        return
    lastCh := ch
    extra := Max(0, ch - WINH)
    nv := Max(BASEROWS, Min(MAXROWS, BASEROWS + Floor(extra / 44)))
    delta := (nv - 3) * 44
    DllCall("SendMessage", "Ptr", g.Hwnd, "UInt", 0xB, "Ptr", 0, "Ptr", 0)   ; Zeichnen kurz aus
    frBorder.Move(, , , 190 + delta)
    frInner.Move(, , , 186 + delta)
    sbCtl.Move(, , , nv * 44 - 14)
    for c in bottomCtrls
        c.Move(, c.baseY + extra)
    if nv != visRows {
        visRows := nv
        MultiRefresh()
    }
    DllCall("SendMessage", "Ptr", g.Hwnd, "UInt", 0xB, "Ptr", 1, "Ptr", 0)   ; Zeichnen wieder an
    DllCall("RedrawWindow", "Ptr", g.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x185)
    SetTimer(RepaintSwitches, -40)
}

UpdateScrollbar() {
    if !IsObject(sbCtl)
        return
    si := Buffer(28, 0)
    NumPut("UInt", 28, "UInt", 0xF, "Int", 0, "Int", Max(slots.Length - 1, 0), "UInt", visRows, "Int", listOff, si)
    DllCall("SetScrollInfo", "Ptr", sbCtl.Hwnd, "Int", 2, "Ptr", si, "Int", 1)
}

OnVScroll(wParam, lParam, msg, hwnd) {
    global listOff
    if !IsObject(sbCtl) || lParam != sbCtl.Hwnd
        return
    code := wParam & 0xFFFF
    maxOff := Max(0, slots.Length - visRows)
    nl := listOff
    switch code {
        case 0: nl -= 1
        case 1: nl += 1
        case 2: nl -= visRows
        case 3: nl += visRows
        case 4, 5: nl := (wParam >> 16) & 0xFFFF
        case 6: nl := 0
        case 7: nl := maxOff
        default: return 0
    }
    nl := Max(0, Min(nl, maxOff))
    if nl != listOff {
        listOff := nl
        MultiRefresh()
    } else
        UpdateScrollbar()
    return 0
}

OnWheel(wParam, lParam, msg, hwnd) {
    if curPage != 8 || slots.Length <= visRows
        return
    MouseGetPos(, , &win)
    if win != g.Hwnd
        return
    pt := Buffer(8, 0)
    DllCall("GetCursorPos", "Ptr", pt)
    DllCall("ScreenToClient", "Ptr", g.Hwnd, "Ptr", pt)
    cy := NumGet(pt, 4, "Int") / (A_ScreenDPI / 96)
    if cy < 96 || cy > 96 + 190 + (visRows - 3) * 44
        return
    d := (wParam >> 16) & 0xFFFF
    if d > 0x7FFF
        d -= 0x10000
    ScrollRows(d > 0 ? -1 : 1)
    return 0
}

; ============================================================================
; Spielfenster finden und binden
; ============================================================================
RefreshWindows(*) {
    global winList, winItems, winProc
    winList := [0]
    winProc := Map()
    cnt := Map()
    ents := []
    for hwnd in WinGetList() {
        try {
            title := WinGetTitle(hwnd)
            if title = "" || hwnd = g.Hwnd
                continue
            if IsObject(mg) && hwnd = mg.Hwnd
                continue
            if !(WinGetStyle(hwnd) & 0x10000000)
                continue
            if WinGetExStyle(hwnd) & 0x80
                continue
            pr := WinGetProcessName(hwnd)
            ents.Push([hwnd, pr])
            cnt[pr] := cnt.Has(pr) ? cnt[pr] + 1 : 1
        }
    }
    items := ["— Kein Fenster (überall aktiv) —"]
    for e in ents {
        hw := e[1]
        pr := e[2]
        winProc[hw] := pr
        if winAlias.Has(hw)
            lbl := winAlias[hw] " (" pr ")"
        else if cnt[pr] > 1
            lbl := pr "  ·  " Format("0x{:X}", hw)
        else
            lbl := pr
        items.Push(lbl)
        winList.Push(hw)
    }
    winItems := items
    MultiRefresh()
    n := items.Length - 1
    SetInfo("Fensterliste aktualisiert (" n ") - Rechtsklick auf das Fensterfeld: umbenennen")
}

WinCtxSlot(i, *) {
    hw := slots[i].hwnd
    idx := 0
    for k, w in winList {
        if w = hw && hw
            idx := k
    }
    if !idx {
        SetInfo("Erst ein Fenster wählen, dann Rechtsklick zum Umbenennen")
        return
    }
    m := Menu()
    m.Add("Umbenennen …", (*) => RenameWindowEntry(idx))
    m.Add("Name zurücksetzen", (*) => ResetWindowEntry(idx))
    m.Show()
}

RenameWindowEntry(idx) {
    if idx < 2 || idx > winList.Length
        return
    hw := winList[idx]
    cur := winAlias.Has(hw) ? winAlias[hw] : (winProc.Has(hw) ? winProc[hw] : "")
    r := InputBox("Neuer Name für dieses Fenster:", "Fenster umbenennen", "w340 h130", cur)
    if r.Result != "OK"
        return
    nn := Trim(r.Value)
    if nn = ""
        return
    winAlias[hw] := SubStr(nn, 1, 30)
    RefreshWindows()
}

ResetWindowEntry(idx) {
    if idx < 2 || idx > winList.Length
        return
    hw := winList[idx]
    if winAlias.Has(hw)
        winAlias.Delete(hw)
    RefreshWindows()
}

PickWindowFor(i) {
    SetInfo("Klicke jetzt in das Spielfenster (15 s) …")
    if !KeyWait("LButton", "D T15") {
        SetInfo("Keine Auswahl getroffen")
        return
    }
    MouseGetPos &mx, &my, &win, &ctl, 2
    KeyWait "LButton"
    if !win || win = g.Hwnd || (IsObject(mg) && win = mg.Hwnd) {
        SetInfo("Das war Vendetta selbst - nochmal und ins Spielfenster klicken")
        return
    }
    sl := slots[i]
    sl.hwnd := win
    sl.msgHwnd := (ctl && ctl != win) ? ctl : win
    EnsureBgMode()
    RefreshWindows()
    SetInfo(sl.name " gebunden: Fenster 0x" Format("{:X}", win) ", Element 0x" Format("{:X}", sl.msgHwnd))
}

GameWindows(exe) {
    arr := []
    want := StrLower(exe)
    for hwnd in WinGetList() {
        try {
            if hwnd = g.Hwnd || (IsObject(mg) && hwnd = mg.Hwnd)
                continue
            if WinGetTitle(hwnd) = ""
                continue
            if !(WinGetStyle(hwnd) & 0x10000000)
                continue
            if WinGetExStyle(hwnd) & 0x80
                continue
            if StrLower(WinGetProcessName(hwnd)) = want
                arr.Push(hwnd)
        }
    }
    if arr.Length > 1 {
        Loop arr.Length - 1 {
            i := A_Index + 1
            v := arr[i]
            j := i - 1
            while j >= 1 && arr[j] > v {
                arr[j + 1] := arr[j]
                j--
            }
            arr[j + 1] := v
        }
    }
    return arr
}

AutoAssign(force := false) {
    exe := Trim(edGameExe.Value)
    if exe = "" {
        if force
            SetInfo("Erst unter Automatik das Spiel-Programm (Exe) eintragen")
        return
    }
    wins := GameWindows(exe)
    used := Map()
    if !force {
        for sl in slots {
            if sl.hwnd && WinExist("ahk_id " sl.hwnd)
                used[sl.hwnd] := 1
        }
    }
    changed := 0
    k := 1
    for sl in slots {
        if !force && sl.hwnd && WinExist("ahk_id " sl.hwnd)
            continue
        while k <= wins.Length && used.Has(wins[k])
            k++
        if k > wins.Length
            break
        sl.hwnd := wins[k]
        sl.msgHwnd := 0
        used[wins[k]] := 1
        changed++
        k++
    }
    if changed {
        EnsureBgMode()
        RefreshWindows()
        SetInfo(changed " Fenster automatisch zugeordnet")
    } else if force
        SetInfo("Keine passenden Fenster von " exe " gefunden")
}

AutoNow(*) {
    if Trim(edGameExe.Value) = "" {
        sl := SelSlot()
        if sl.hwnd {
            try edGameExe.Value := WinGetProcessName("ahk_id " sl.hwnd)
        }
    }
    AutoAssign(true)
}

AutoTick() {
    if sel["autowin"] && Trim(edGameExe.Value) != ""
        AutoAssign(false)
}

GameExeFromSlot(*) {
    sl := SelSlot()
    if !sl.hwnd || !WinExist("ahk_id " sl.hwnd) {
        SetInfo("Erst ein Fenster an diese Instanz binden")
        return
    }
    try edGameExe.Value := WinGetProcessName("ahk_id " sl.hwnd)
    SetInfo("Spiel-Programm: " edGameExe.Value)
}

EnsureBgMode() {
    if sel["inmode"] = "Normal" {
        ChoiceClick("inmode", "Hintergrund")
        SetInfo("Eingabe-Modus auf Hintergrund gestellt - du kannst nebenher arbeiten")
        SaveSession()
    }
}

; ============================================================================
; Eingaben senden (normal / Hintergrund / kurz aktivieren)
; ============================================================================
BgOn(sl) {
    return sl.hwnd && sel["inmode"] = "Hintergrund" && WinExist("ahk_id " sl.hwnd)
}

SwapOn(sl) {
    return sl.hwnd && sel["inmode"] = "Kurz aktivieren" && WinExist("ahk_id " sl.hwnd)
}

SwapBegin(sl) {
    global swapBusy
    while swapBusy
        Sleep 5
    swapBusy := true
    sl.prevWin := WinExist("A")
    MouseGetPos &mx, &my
    sl.prevX := mx
    sl.prevY := my
    ForceActivate(sl.hwnd)
}

SwapEnd(sl) {
    global swapBusy
    MouseMove sl.prevX, sl.prevY, 0
    pw := sl.prevWin
    if pw && pw != sl.hwnd && WinExist("ahk_id " pw)
        ForceActivate(pw)
    swapBusy := false
}

ForceActivate(hwnd) {
    if WinActive("ahk_id " hwnd)
        return
    try {
        WinActivate "ahk_id " hwnd
        WinWaitActive "ahk_id " hwnd, , 0.4
    }
}

KeySend(sl, key, mode) {
    if BgOn(sl) {
        BgKey(sl, key, mode)
        return
    }
    spec := mode = "tap" ? "{" key "}" : "{" key " " mode "}"
    Send spec
}

MouseSend(sl, btn, mode, x := "", y := "") {
    if BgOn(sl) {
        BgMouse(sl, btn, mode, x, y)
        return
    }
    if x != ""
        MouseMove x, y, 0
    suffix := mode = "down" ? " Down" : mode = "up" ? " Up" : ""
    Click btn suffix
}

FakeFocus(h) {
    DllCall("PostMessage", "Ptr", h, "UInt", 0x86, "Ptr", 1, "Ptr", 0)   ; WM_NCACTIVATE
    DllCall("PostMessage", "Ptr", h, "UInt", 0x06, "Ptr", 1, "Ptr", 0)   ; WM_ACTIVATE
    DllCall("PostMessage", "Ptr", h, "UInt", 0x07, "Ptr", 0, "Ptr", 0)   ; WM_SETFOCUS
}

TargetHwnd(sl) {
    if sel["msgtarget"] = "Element" && sl.msgHwnd && DllCall("IsWindow", "Ptr", sl.msgHwnd)
        return sl.msgHwnd
    return sl.hwnd
}

BgMsg(h, msg, w, l) {
    if sel["msgsend"] = "Send" {
        res := 0
        DllCall("SendMessageTimeout", "Ptr", h, "UInt", msg, "Ptr", w, "Ptr", l, "UInt", 2, "UInt", 500, "UPtr*", &res)
    } else
        DllCall("PostMessage", "Ptr", h, "UInt", msg, "Ptr", w, "Ptr", l)
}

BgKey(sl, key, mode) {
    h := TargetHwnd(sl)
    vk := GetKeyVK(key)
    if !vk
        return
    sc := GetKeySC(key)
    ext := RegExMatch(key, "i)^(Up|Down|Left|Right|Insert|Delete|Home|End|PgUp|PgDn|RCtrl|RAlt|NumpadDiv|NumpadEnter|RWin|LWin|AppsKey)$") ? 1 : 0
    lpDown := 1 | (sc << 16) | (ext << 24)
    lpUp := lpDown | 0xC0000000
    ch := ""
    if StrLen(key) = 1
        ch := key
    else if key = "Space"
        ch := " "
    FakeFocus(sl.hwnd)
    if mode = "down" || mode = "tap" {
        BgMsg(h, 0x100, vk, lpDown)
        if ch != ""
            BgMsg(h, 0x102, Ord(ch), lpDown)
    }
    if mode = "tap"
        Sleep Max(Num(edBgDelay.Value, 30), 1)
    if mode = "up" || mode = "tap"
        BgMsg(h, 0x101, vk, lpUp)
}

BgMouse(sl, btn, mode, x := "", y := "") {
    if x = "" {
        if sl.bgHas {
            x := sl.bgX
            y := sl.bgY
        } else
            MouseGetPos &x, &y
    } else {
        sl.bgX := x
        sl.bgY := y
        sl.bgHas := true
    }
    h := TargetHwnd(sl)
    pt := Buffer(8, 0)
    DllCall("ClientToScreen", "Ptr", h, "Ptr", pt)
    rx := x - NumGet(pt, 0, "Int")
    ry := y - NumGet(pt, 4, "Int")
    lp := ((ry & 0xFFFF) << 16) | (rx & 0xFFFF)
    dn := 0x201
    upm := 0x202
    mk := 1
    if btn = "Right" {
        dn := 0x204
        upm := 0x205
        mk := 2
    } else if btn = "Middle" {
        dn := 0x207
        upm := 0x208
        mk := 16
    }
    FakeFocus(sl.hwnd)
    BgMsg(h, 0x20, h, (0x200 << 16) | 1)          ; WM_SETCURSOR
    BgMsg(h, 0x200, 0, lp)                         ; WM_MOUSEMOVE
    if mode = "down" || mode = "tap" {
        BgMsg(h, 0x21, sl.hwnd, (dn << 16) | 1)    ; WM_MOUSEACTIVATE
        BgMsg(h, dn, mk, lp)
    }
    if mode = "tap"
        Sleep Max(Num(edBgDelay.Value, 30), 1)
    if mode = "up" || mode = "tap"
        BgMsg(h, upm, 0, lp)
}

KeepActive() {
    if !sel["keepact"] || sel["inmode"] != "Hintergrund"
        return
    for sl in slots {
        if !sl.hwnd || !BgOn(sl)
            continue
        if sl.running || (clicking && sl.n = curSlot) {
            FakeFocus(sl.hwnd)
            h := TargetHwnd(sl)
            if h != sl.hwnd
                FakeFocus(h)
        }
    }
}

; ============================================================================
; Auto-Pause beim Tippen
; ============================================================================
BuildTypeVks() {
    global typeVks
    typeVks := []
    for r in [[0x08, 0x09], [0x0D, 0x0D], [0x20, 0x20], [0x2E, 0x2E], [0x30, 0x39], [0x41, 0x5A],
              [0x60, 0x6F], [0xBA, 0xC0], [0xDB, 0xDF], [0xE2, 0xE2]]
        Loop r[2] - r[1] + 1
            typeVks.Push(r[1] + A_Index - 1)
}

RebuildSkip() {
    global skipSet
    skipSet := Map()
    names := [edRunKey.Value, edRecKey.Value, edClickKey.Value, edNotKey.Value, "F2"]
    for sx in slots {
        names.Push(sx.startKey)
        names.Push(sx.stopKey)
    }
    for n in StrSplit(Trim(edExc.Value), [" ", ",", ";"], " ")
        if n != ""
            names.Push(n)
    for n in names {
        vk := GetKeyVK(n)
        if vk
            skipSet[vk] := 1
    }
}

StartTypePoll() {
    global typeT, chatOn, enterPrev
    typeT := 0
    chatOn := false
    enterPrev := GetKeyState("Enter", "P")
    RebuildSkip()
    SetTimer(PollTyping, 15)
    SetTimer(KeepActive, 250)
}

StopTypePoll() {
    SetTimer(PollTyping, 0)
    SetTimer(KeepActive, 0)
}

PollTyping() {
    global typeT, chatOn, enterPrev, lastTyped
    now := QPC()
    mode := sel["pmode"]
    if mode != "Tippen" {
        e := GetKeyState("Enter", "P") || GetKeyState("NumpadEnter", "P")
        if e && !enterPrev {
            chatOn := !chatOn          ; 1. Enter = Chat auf, Makro pausiert / 2. Enter = abgeschickt, Makro laeuft sofort weiter
            typeT := chatOn ? now : 0
            lastTyped := "Enter"
        }
        enterPrev := e
        if chatOn && GetKeyState("Escape", "P") {
            chatOn := false
            typeT := 0
        }
    }
    if mode = "Chat (Enter)" && !chatOn
        return
    for vk in typeVks {
        if skipSet.Has(vk)
            continue
        if vk = 0x0D && mode != "Tippen"   ; Enter wird im Chat-Modus separat behandelt
            continue
        if GetKeyState(Format("vk{:X}", vk), "P") {
            typeT := now
            lastTyped := GetKeyName(Format("vk{:X}", vk))
            return
        }
    }
}

IsPaused(sl) {
    global chatOn
    if sl.hwnd {
        if !WinExist("ahk_id " sl.hwnd)
            return true
        mode := sel["inmode"]
        if mode = "Normal" && !WinActive("ahk_id " sl.hwnd)
            return true
        if mode = "Hintergrund" && !WinActive("ahk_id " sl.hwnd)
            return false   ; du arbeitest woanders: Makro laeuft im Hintergrund weiter
    }
    if !sel["apause"]
        return false
    mode := sel["pmode"]
    if mode != "Tippen" {
        if chatOn && QPC() - typeT > 30000   ; Sicherheit: nach 30 s ohne Eingabe weiter
            chatOn := false
        if chatOn
            return true
        if mode = "Chat (Enter)"
            return false
    }
    return QPC() - typeT < Num(edPauseMs.Value, 2000)
}

PauseReason(sl) {
    if sl.hwnd && !WinExist("ahk_id " sl.hwnd)
        return "Fenster nicht gefunden"
    if sl.hwnd && sel["inmode"] = "Normal" && !WinActive("ahk_id " sl.hwnd)
        return "Fenster nicht aktiv - Modus Hintergrund wählen"
    return "du tippst"
}

PauseGate(sl) {
    if !IsPaused(sl)
        return
    keys := []
    btns := []
    for k in sl.held
        keys.Push(k)
    for b in sl.heldM
        btns.Push(b)
    ReleaseAll(sl)
    SetInfo(sl.name " pausiert - " PauseReason(sl) " …")
    while sl.running && IsPaused(sl)
        Sleep 20
    if sl.running {
        sw := SwapOn(sl) && (keys.Length || btns.Length)
        if sw
            SwapBegin(sl)
        for k in keys {
            KeySend(sl, k, "down")
            sl.held[k] := 1
        }
        for b in btns {
            MouseSend(sl, b, "down")
            sl.heldM[b] := 1
        }
        if sw
            SwapEnd(sl)
    }
}

TestTyping(*) {
    global testUntil
    if clicking || AnyRunning() || recording
        return
    testUntil := A_TickCount + 10000
    StartTypePoll()
    SetTimer(TestTick, 100)
}

TestTick() {
    if clicking || AnyRunning() {
        SetTimer(TestTick, 0)
        return
    }
    left := Ceil((testUntil - A_TickCount) / 1000)
    if left <= 0 {
        SetTimer(TestTick, 0)
        StopTypePoll()
        SetInfo("Bereit")
        return
    }
    if IsPaused(SelSlot())
        SetInfo("Erkannt: " lastTyped "  -> würde pausieren")
    else
        SetInfo("Test: tippe etwas … (" left " s)")
}

; ============================================================================
; Presets und Sitzung
; ============================================================================
InitPresets() {
    global storePath, storeReady
    dir := A_AppData "\Vendetta"
    try DirCreate dir
    storePath := dir "\vendetta.dat"
    StoreLoad()
    storeReady := true
    RefreshPresets()
}

RefreshPresets(selectName := "") {
    global curProfile
    if selectName != ""
        curProfile := selectName
    if curProfile != "" && !store.Has(curProfile)
        curProfile := ""
    UpdateProfileField()
    MultiRefresh()
}

PresetNames() {
    list := ""
    for nm in store
        list .= nm "`n"
    list := Sort(Trim(list, "`n"), "D`n")
    return list = "" ? [] : StrSplit(list, "`n")
}

PresetEdits() {
    return Map("clickkey", edClickKey, "act", edAct, "cps", edCps, "ms", edMs, "chold", edCHold,
               "pos", edPos, "loops", edLoops, "runkey", edRunKey, "reckey", edRecKey,
               "pausems", edPauseMs, "exc", edExc, "firstdelay", edFirstDelay, "stopmin", edStopMin)
}

WritePreset(name) {
    out := "VENDETTA-PRESET 1`n"
    for n in ["cmode", "cact", "cbtn", "cpos", "pmode"]
        out .= "c:" n "=" sel[n] "`n"
    for n in ["var", "unl", "recmove", "apause"]
        out .= "t:" n "=" (sel[n] ? 1 : 0) "`n"
    for n, ctrl in PresetEdits()
        out .= "e:" n "=" ctrl.Value "`n"
    cs := SelSlot()
    out .= "seqon=" (cs.seqOn ? 1 : 0) "`n"
    out .= "sgl=" (cs.sglOn ? 1 : 0) "`t" cs.sglKey "`t" cs.sglDelay "`n"
    out .= "rounds=" cs.rounds "`n"
    for ri, rr in cs.rows
        out .= "row=" ri "`t" rr["key"] "`t" rr["delay"] "`t" rr["unit"] "`t" rr["hold"] "`t" (rr["forever"] ? 1 : 0) "`n"
    out .= "pton=" (cs.ptOn ? 1 : 0) "`n"
    out .= "ptrounds=" cs.ptRounds "`n"
    for qi, qr in cs.pts
        out .= "pt=" qi "`t" qr["x"] "`t" qr["y"] "`t" qr["delay"] "`t" qr["unit"] "`t" qr["cnt"] "`t" qr["btn"] "`n"
    for st in steps
        out .= "step=" st["type"] "`t" st["detail"] "`t" st["hold"] "`t" st["delay"] "`n"
    store[name] := out
    StoreSave()
}

ProfileRename(*) {
    global curProfile
    old := SelProfileName()
    if old = "" || !store.Has(old) {
        SetInfo("Erst ein Profil wählen")
        return
    }
    r := InputBox("Neuer Name für das Profil:", "Profil umbenennen", "w320 h130", old)
    if r.Result != "OK"
        return
    nn := CleanName(r.Value)
    if nn = "" || nn = old
        return
    if store.Has(nn) {
        SetInfo("Diesen Namen gibt es schon")
        return
    }
    store[nn] := store[old]
    store.Delete(old)
    for sx in slots {
        if sx.preset = old
            sx.preset := nn
        if sx.presetKeys = old
            sx.presetKeys := nn
        if sx.presetPts = old
            sx.presetPts := nn
        if sx.presetMacro = old
            sx.presetMacro := nn
    }
    StoreSave()
    if curProfile = old
        curProfile := nn
    RefreshPresets()
    SaveSession()
    SetInfo("Umbenannt: " old " → " nn)
}

LoadPreset(name, slotIdx := 0, onlyMacro := false, part := "all") {
    if name = "" || !store.Has(name)
        return
    if slotIdx = 0
        slotIdx := curSlot
    target := slots[slotIdx]
    if target.running || clicking || recording || (!onlyMacro && AnyRunning()) {
        SetInfo("Preset laden geht nicht, solange etwas läuft")
        return
    }
    oldClick := edClickKey.Value
    oldRun := edRunKey.Value
    oldRec := edRecKey.Value
    edits := PresetEdits()
    newSteps := []
    rowsIn := Map()
    newSeqOn := false
    newSglOn := false
    newSglKey := ""
    newSglDelay := "500"
    newRounds := "0"
    ptsIn := Map()
    newPtOn := false
    newPtRounds := "0"
    for line in StrSplit(store[name], "`n", "`r") {
        pos := InStr(line, "=")
        if !pos
            continue
        k := SubStr(line, 1, pos - 1)
        v := SubStr(line, pos + 1)
        if k = "step" {
            p := StrSplit(v, "`t")
            if p.Length >= 4
                newSteps.Push(Map("type", p[1], "detail", p[2], "hold", Num(p[3], 50), "delay", Num(p[4], 300)))
        } else if k = "row" {
            p := StrSplit(v, "`t")
            if p.Length >= 6 && IsInteger(p[1]) && p[1] >= 1 && p[1] <= 12
                rowsIn[Integer(p[1])] := Map("key", p[2], "delay", p[3], "unit", p[4], "hold", p[5], "forever", p[6] = "1")
        } else if k = "seqon" {
            newSeqOn := (v = "1")
        } else if k = "sgl" {
            p := StrSplit(v, "`t")
            if p.Length >= 3 {
                newSglOn := (p[1] = "1")
                newSglKey := p[2]
                newSglDelay := p[3]
            }
        } else if k = "rounds" {
            newRounds := v
        } else if k = "pton" {
            newPtOn := (v = "1")
        } else if k = "ptrounds" {
            newPtRounds := v
        } else if k = "pt" {
            p := StrSplit(v, "`t")
            if p.Length >= 7 && IsInteger(p[1]) && p[1] >= 1 && p[1] <= 10
                ptsIn[Integer(p[1])] := Map("x", p[2], "y", p[3], "delay", p[4], "unit", p[5], "cnt", p[6], "btn", p[7])
        } else if onlyMacro {
            continue
        } else if SubStr(k, 1, 2) = "c:" {
            n := SubStr(k, 3)
            if groups.Has(n) && n != "inmode" && n != "msgsend" && n != "msgtarget" {
                for c in groups[n] {
                    if c.val = v {
                        ChoiceClick(n, v)
                        break
                    }
                }
            }
        } else if SubStr(k, 1, 2) = "t:" {
            SetToggle(SubStr(k, 3), v = "1")
        } else if SubStr(k, 1, 2) = "e:" {
            n := SubStr(k, 3)
            if edits.Has(n)
                edits[n].Value := v
        }
    }
    if part = "all" || part = "macro" {
        target.steps := newSteps
        target.presetMacro := name
    }
    if part = "all" || part = "keys" {
        target.rows := NewRows()
        for ri, rm in rowsIn
            target.rows[ri] := rm
        target.seqOn := newSeqOn
        target.sglOn := newSglOn
        target.sglKey := newSglKey
        target.sglDelay := newSglDelay
        target.rounds := newRounds
        target.presetKeys := name
    }
    if part = "all" || part = "points" {
        target.pts := NewPts()
        for ri, rm in ptsIn
            target.pts[ri] := rm
        target.ptOn := newPtOn
        target.ptRounds := newPtRounds
        target.presetPts := name
    }
    if part = "all"
        target.preset := name
    if slotIdx = curSlot {
        if part = "all" || part = "macro" {
            SetSteps(newSteps)
            Refresh()
        }
        if part = "all" || part = "keys"
            RowsToUI()
        if part = "all" || part = "points"
            PtsToUI()
    }

    if !onlyMacro {
        if edClickKey.Value = ""
            edClickKey.Value := oldClick
        if edRunKey.Value = ""
            edRunKey.Value := oldRun
        if edRecKey.Value = ""
            edRecKey.Value := oldRec
        if edClickKey.Value != oldClick
            BindClickerHK(oldClick, edClickKey.Value)
        if edRunKey.Value != oldRun {
            BindHK(oldRun, edRunKey.Value, ToggleRun)
            btnRun.Text := "►  Abspielen  (" edRunKey.Value ")"
        }
        if edRecKey.Value != oldRec {
            BindHK(oldRec, edRecKey.Value, ToggleRec)
            btnRec.Text := "●  Aufnahme  (" edRecKey.Value ")"
        }
    }
    SaveSession()
    SetInfo(target.name ": Preset geladen - " name)
}

SaveSession() {
    global sessionTxt
    if loadingSession || !storeReady
        return
    out := "env=slotcount`t" slots.Length "`n"
    for sl in slots
        out .= "slot" sl.n "=" sl.name "`t" (sl.active ? 1 : 0) "`t" sl.preset "`t" sl.presetKeys "`t" sl.presetPts "`t" sl.startKey "`t" sl.stopKey "`t" sl.presetMacro "`n"
    out .= "env=inmode`t" sel["inmode"] "`n"
    out .= "env=msgsend`t" sel["msgsend"] "`n"
    out .= "env=msgtarget`t" sel["msgtarget"] "`n"
    out .= "env=keepact`t" (sel["keepact"] ? 1 : 0) "`n"
    out .= "env=minimize`t" (sel["minimize"] ? 1 : 0) "`n"
    out .= "env=profile`t" curProfile "`n"
    out .= "env=autowin`t" (sel["autowin"] ? 1 : 0) "`n"
    out .= "env=gameexe`t" edGameExe.Value "`n"
    out .= "env=bgdelay`t" edBgDelay.Value "`n"
    if out != sessionTxt {
        sessionTxt := out
        StoreSave()
    }
}

LoadSession() {
    global loadingSession
    if sessionTxt = ""
        return
    loadingSession := true
    for line in StrSplit(sessionTxt, "`n", "`r") {
        if RegExMatch(line, "^env=(\w+)`t(.*)$", &e) {
            ek := e[1]
            ev := e[2]
            if ek = "slotcount" {
                want := IsInteger(ev) ? Max(1, Min(Integer(ev), 50)) : slots.Length
                while slots.Length > want
                    slots.Pop()
                while slots.Length < want
                    slots.Push(Slot(slots.Length + 1))
            } else if ek = "keepact"
                SetToggle("keepact", ev = "1")
            else if ek = "minimize"
                SetToggle("minimize", ev = "1")
            else if ek = "profile"
                curProfile := store.Has(ev) ? ev : ""
            else if ek = "autowin"
                SetToggle("autowin", ev = "1")
            else if ek = "gameexe"
                edGameExe.Value := ev
            else if ek = "bgdelay"
                edBgDelay.Value := ev
            else if groups.Has(ek) {
                for c in groups[ek] {
                    if c.val = ev {
                        ChoiceClick(ek, ev)
                        break
                    }
                }
            }
            continue
        }
        if !RegExMatch(line, "^slot(\d+)=(.*)$", &m)
            continue
        i := Integer(m[1])
        if i < 1 || i > 50
            continue
        while slots.Length < i
            slots.Push(Slot(slots.Length + 1))
        p := StrSplit(m[2], "`t")
        sl := slots[i]
        if p.Length >= 1 && p[1] != ""
            sl.name := p[1]
        if p.Length >= 2
            sl.active := (p[2] = "1")
        if p.Length >= 3 && p[3] != "" && store.Has(p[3])
            LoadPreset(p[3], i, true)
        if p.Length >= 4 && p[4] != "" && store.Has(p[4])
            LoadPreset(p[4], i, true, "keys")
        if p.Length >= 5 && p[5] != "" && store.Has(p[5])
            LoadPreset(p[5], i, true, "points")
        if p.Length >= 6 {
            sl.startKey := p[6]
            BindSlotKey(i, "start")
        }
        if p.Length >= 7 {
            sl.stopKey := p[7]
            BindSlotKey(i, "stop")
        }
        if p.Length >= 8 {
            if p[8] != "" && store.Has(p[8])
                LoadPreset(p[8], i, true, "macro")
        } else if p.Length >= 4 && p[4] != "" && store.Has(p[4])
            LoadPreset(p[4], i, true, "macro")     ; alte Sitzung: Makro hing am Tasten-Preset
    }
    loadingSession := false
}

; ============================================================================
; Verschlüsselter Speicher
; ============================================================================
DpapiBlob(ptr, size) {
    b := Buffer(A_PtrSize * 2, 0)
    NumPut("UInt", size, b, 0)
    NumPut("Ptr", ptr, b, A_PtrSize)
    return b
}

DpapiCall(fnName, ptr, size) {
    es := "Vendetta-Makro-Store-v1"
    eSize := StrPut(es, "UTF-8")
    eBuf := Buffer(eSize)
    StrPut(es, eBuf, "UTF-8")
    inBlob := DpapiBlob(ptr, size)
    eBlob := DpapiBlob(eBuf.Ptr, eSize - 1)
    outBlob := Buffer(A_PtrSize * 2, 0)
    ok := DllCall("crypt32\" fnName, "Ptr", inBlob, "Ptr", 0, "Ptr", eBlob, "Ptr", 0, "Ptr", 0, "UInt", 1, "Ptr", outBlob)
    if !ok
        return ""
    cb := NumGet(outBlob, 0, "UInt")
    pd := NumGet(outBlob, A_PtrSize, "Ptr")
    res := Buffer(cb)
    DllCall("RtlMoveMemory", "Ptr", res, "Ptr", pd, "UPtr", cb)
    DllCall("LocalFree", "Ptr", pd)
    return res
}

StoreLoad() {
    global sessionTxt
    store.Clear()
    sessionTxt := ""
    if storePath = "" || !FileExist(storePath)
        return
    try {
        f := FileOpen(storePath, "r")
        n := f.Length
        raw := Buffer(Max(n, 1))
        f.RawRead(raw, n)
        f.Close()
    } catch
        return
    dec := DpapiCall("CryptUnprotectData", raw.Ptr, n)
    if !IsObject(dec)
        return
    txt := StrGet(dec, dec.Size, "UTF-8")
    kind := ""
    cur := ""
    body := ""
    for line in StrSplit(txt, "`n", "`r") {
        if RegExMatch(line, "^##PRESET`t(.+)$", &m) {
            kind := "p"
            cur := m[1]
            body := ""
        } else if line = "##SESSION" {
            kind := "s"
            body := ""
        } else if line = "##END" {
            if kind = "p"
                store[cur] := body
            else if kind = "s"
                sessionTxt := body
            kind := ""
        } else if kind != ""
            body .= line "`n"
    }
}

StoreSave() {
    if storePath = ""
        return
    out := "VENDETTA-STORE 1`n"
    for nm, body in store {
        if body != "" && SubStr(body, -1) != "`n"
            body .= "`n"
        out .= "##PRESET`t" nm "`n" body "##END`n"
    }
    st := sessionTxt
    if st != "" && SubStr(st, -1) != "`n"
        st .= "`n"
    out .= "##SESSION`n" st "##END`n"
    size := StrPut(out, "UTF-8")
    buf := Buffer(size)
    StrPut(out, buf, "UTF-8")
    enc := DpapiCall("CryptProtectData", buf.Ptr, size - 1)
    if !IsObject(enc)
        return
    try FileSetAttrib "-H", storePath
    try {
        f := FileOpen(storePath, "w")
        f.RawWrite(enc, enc.Size)
        f.Close()
    }
    try FileSetAttrib "+H", storePath
}

; ============================================================================
; Mini-Icon
; ============================================================================
ToMini() {
    global miniX, miniY
    if !IsObject(mini) || !sel["minimize"]
        return
    if miniX = "" {
        WinGetPos &x, &y, , , "ahk_id " g.Hwnd
        if x < -10000 {
            x := A_ScreenWidth - 140
            y := A_ScreenHeight - 200
        }
        miniX := x + 20
        miniY := y + 20
    }
    mini.Show("x" miniX " y" miniY " w" MINIW " h" MINIH " NA")
    MiniDraw(miniSt < 0 ? 0 : miniSt)
    g.Hide()
    if IsObject(mg)
        mg.Hide()
}

RestoreMain(*) {
    if IsObject(mini)
        mini.Hide()
    try WinRestore "ahk_id " g.Hwnd
    ShowMainSmooth()
}

MiniDown(wParam, lParam, msg, hwnd) {
    global miniX, miniY
    if !IsObject(mini)
        return
    if hwnd != mini.Hwnd
        return
    MouseGetPos &sx, &sy
    WinGetPos &wx, &wy, , , "ahk_id " mini.Hwnd
    moved := false
    while GetKeyState("LButton", "P") {
        MouseGetPos &mx, &my
        if Abs(mx - sx) > 5 || Abs(my - sy) > 5
            moved := true
        if moved
            mini.Move(wx + mx - sx, wy + my - sy)
        Sleep 10
    }
    if moved {
        WinGetPos &miniX, &miniY, , , "ahk_id " mini.Hwnd
    } else
        RestoreMain()
    return 0
}

MiniMenu(*) {
    m := Menu()
    m.Add("Fenster öffnen", RestoreMain)
    m.Add("NOT-AUS", NotAus)
    m.Add("Alles stoppen", StopAll)
    m.Add()
    m.Add("Vendetta beenden", (*) => ExitApp())
    m.Show()
}

SetMiniImage(st) {
    MiniDraw(st)
}

; Zeichnet das Mini-Icon mit echter Transparenz (nur Maske, Augen und Schimmer sichtbar)
MiniDraw(st) {
    static tok := 0
    if !IsObject(mini) || !DllCall("IsWindowVisible", "Ptr", mini.Hwnd)
        return
    path := facePaths[st + 1]
    if !FileExist(path)
        return
    if !tok {
        si := Buffer(24, 0)
        NumPut("UInt", 1, si)
        DllCall("gdiplus\GdiplusStartup", "UPtr*", &tok, "Ptr", si, "Ptr", 0)
    }
    pBmp := 0
    DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", path, "Ptr*", &pBmp)
    if !pBmp
        return
    w := 0, h := 0, hbm := 0
    DllCall("gdiplus\GdipGetImageWidth", "Ptr", pBmp, "UInt*", &w)
    DllCall("gdiplus\GdipGetImageHeight", "Ptr", pBmp, "UInt*", &h)
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBmp, "Ptr*", &hbm, "UInt", 0)
    hdc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
    obm := DllCall("SelectObject", "Ptr", hdc, "Ptr", hbm, "Ptr")
    WinGetPos &wx, &wy, , , "ahk_id " mini.Hwnd
    pt := Buffer(8), sz := Buffer(8), src := Buffer(8, 0), bl := Buffer(4)
    NumPut("Int", wx, "Int", wy, pt)
    NumPut("Int", w, "Int", h, sz)
    NumPut("UChar", 0, "UChar", 0, "UChar", 255, "UChar", 1, bl)      ; AC_SRC_OVER, Deckkraft 255, AC_SRC_ALPHA
    DllCall("UpdateLayeredWindow", "Ptr", mini.Hwnd, "Ptr", 0, "Ptr", pt, "Ptr", sz, "Ptr", hdc, "Ptr", src, "UInt", 0, "Ptr", bl, "UInt", 2)
    DllCall("SelectObject", "Ptr", hdc, "Ptr", obm)
    DllCall("DeleteDC", "Ptr", hdc)
    DllCall("DeleteObject", "Ptr", hbm)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
}

; ============================================================================
; Profil (Presets) unten in der Steuerleiste + Kopfzeile (Instanzen, Fenster)
; ============================================================================
UpdateProfileField() {
    global profNames
    if !IsSet(lbPresets) || !IsObject(lbPresets)
        return
    profNames := PresetNames()
    items := []
    pick := 0
    for k, nm in profNames {
        items.Push((nm = curProfile ? "▶  " : "     ") nm)
        if nm = curProfile
            pick := k
    }
    lbPresets.Delete()
    if items.Length
        lbPresets.Add(items)
    if pick
        lbPresets.Choose(pick)
    SetTxt(lbProfHint, (curProfile = "" ? "Kein Preset geladen" : "Geladen: " curProfile)
        . "   ·   gilt für die gewählte Instanz   ·   Doppelklick = laden")
}

; in der Liste markiertes Preset (sonst das geladene)
SelProfileName() {
    if IsSet(lbPresets) && IsObject(lbPresets) {
        i := lbPresets.Value
        if i && IsSet(profNames) && i <= profNames.Length
            return profNames[i]
    }
    return curProfile
}

ProfileLoadSel(*) {
    nm := SelProfileName()
    if nm = "" || !store.Has(nm) {
        SetInfo("Erst ein Preset in der Liste anklicken")
        return
    }
    ProfilePicked(nm)
    SetInfo("Preset geladen: " nm)
}

ProfileMenu(*) {
    m := Menu()
    names := PresetNames()
    if !names.Length {
        m.Add("(noch keine Presets)", (*) => 0)
        m.Disable("(noch keine Presets)")
    }
    for nm in names {
        m.Add(nm, ProfilePicked.Bind(nm))
        if nm = curProfile
            m.Check(nm)
    }
    m.Add()
    m.Add("＋ Aktuellen Stand als neues Preset …", ProfileSaveAs)
    m.Show()
}

ProfilePicked(nm, *) {
    global curProfile
    LoadPreset(nm)
    curProfile := nm
    UpdateProfileField()
    SaveSession()
}

ProfileSave(*) {
    global curProfile
    nm := SelProfileName()
    if nm = "" {
        ProfileSaveAs()
        return
    }
    if nm != curProfile {
        if MsgBox("Preset '" nm "' mit dem aktuellen Stand überschreiben?", "Vendetta", "YesNo Icon?") != "Yes"
            return
    }
    WritePreset(nm)
    curProfile := nm
    UpdateProfileField()
    SaveSession()
    SetInfo("Preset gespeichert: " nm)
}

ProfileSaveAs(*) {
    r := InputBox("Name für das neue Profil:", "Profil speichern", "w320 h130")
    if r.Result != "OK"
        return
    name := CleanName(r.Value)
    if name = ""
        return
    if store.Has(name) {
        if MsgBox("Das Profil gibt es schon. Überschreiben?", "Vendetta", "YesNo Icon?") != "Yes"
            return
    }
    WritePreset(name)
    RefreshPresets(name)
    SaveSession()
    SetInfo("Profil gespeichert: " name)
}

ProfileDelete(*) {
    global curProfile
    name := SelProfileName()
    if name = "" {
        SetInfo("Erst ein Profil wählen")
        return
    }
    if MsgBox("Profil '" name "' wirklich löschen?", "Vendetta", "YesNo Icon?") != "Yes"
        return
    if store.Has(name)
        store.Delete(name)
    StoreSave()
    if curProfile = name
        curProfile := ""
    RefreshPresets()
    SaveSession()
    SetInfo("Profil gelöscht: " name)
}

UpdateHeader() {
    if !IsSet(lbEditing) || !IsObject(lbEditing)
        return
    SetTxt(lbEditing, "   Instanz:  " ShortText(SelSlot().name, 16) "   ▾")
}

; Auswahl, welche Instanz gerade bearbeitet wird (Makro, Tasten, Klickpunkte)
InstMenu(*) {
    m := Menu()
    for k, sl in slots {
        lbl := k ".  " sl.name
        if sl.presetMacro != ""
            lbl .= "    (Makro: " sl.presetMacro ")"
        m.Add(lbl, InstMenuPick.Bind(k))
        if k = curSlot
            m.Check(lbl)
    }
    m.Add()
    m.Add("Instanzen verwalten …", (*) => ShowPage(8))
    m.Show()
}

InstMenuPick(k, *) {
    SelectSlot(k)
    MultiRefresh()
}

ClickerBtnToggle(*) {
    global clicking
    if clicking {
        clicking := false
        return
    }
    if recording || AnyRunning()
        return
    secs := Num(edFirstDelay.Value, 2)
    SetInfo("Clicker startet in " secs " s …")
    SetTimer(StartClicker, -Max(secs * 1000, 1))
}

StepTypeMenu(*) {
    m := Menu()
    for t in types {
        m.Add(t, SetStepType.Bind(t))
        if t = stepType
            m.Check(t)
    }
    m.Show()
}

SetStepType(t, *) {
    global stepType
    stepType := t
    SetTxt(stepTypeBtn, "  " t)
}

; ============================================================================
; Updates ueber GitHub (Releases von UPDATE_REPO)
; ============================================================================

; fragt GitHub im Hintergrund nach der neuesten Version (blockiert die Oberflaeche nicht)
CheckUpdate(manual := false, *) {
    global updReq, updManual, updT0, updWay, updWhy
    if UPDATES_PAUSED {
        if (manual = true)
            SetInfo("Updates sind zurzeit pausiert")
        return
    }
    if IsObject(updReq)
        return
    updManual := (manual = true)
    updWay := "api", updWhy := ""
    try {
        updReq := ComObject("WinHttp.WinHttpRequest.5.1")
        updReq.Open("GET", "https://api.github.com/repos/" UPDATE_REPO "/releases/latest", true)
        updReq.SetRequestHeader("User-Agent", "Vendetta-Updater")
        updReq.SetRequestHeader("Accept", "application/vnd.github+json")
        updReq.Send()
    } catch {
        updReq := ""
        if updManual
            SetInfo("Update-Prüfung nicht möglich (keine Verbindung)")
        return
    }
    if updManual
        SetInfo("Suche nach Updates …")
    updT0 := A_TickCount
    SetTimer(UpdatePoll, 200)
}

UpdatePoll() {
    global updReq
    done := false, failed := false
    try done := updReq.WaitForResponse(0)
    catch
        failed := true
    if failed {
        SetTimer(UpdatePoll, 0)
        updReq := ""
        UpdateFallback("keine Verbindung")
        return
    }
    if !done {
        if A_TickCount - updT0 > 15000 {
            SetTimer(UpdatePoll, 0)
            try updReq.Abort()
            updReq := ""
            UpdateFallback("keine Antwort")
        }
        return
    }
    SetTimer(UpdatePoll, 0)
    status := 0, txt := "", loc := "", left := ""
    try status := updReq.Status
    try txt := updReq.ResponseText
    try loc := updReq.GetResponseHeader("Location")
    try left := updReq.GetResponseHeader("X-RateLimit-Remaining")
    updReq := ""
    if updWay = "web" {
        ; Weiterleitung auf .../releases/tag/vX.Y.Z -> daraus die Version nehmen
        if RegExMatch(loc, "/releases/tag/(v?\d+(?:\.\d+)+)$", &m)
            UpdateFound('"tag_name":"' m[1] '","browser_download_url":"https://github.com/' UPDATE_REPO '/releases/download/' m[1] '/Vendetta.exe"', updManual)
        else if updManual
            SetInfo("Update-Prüfung fehlgeschlagen (" updWhy "; Web " status ")")
        return
    }
    if status = 200 {
        UpdateFound(txt, updManual)
        return
    }
    if status = 404 {
        if updManual
            SetInfo("Noch keine Version auf GitHub veröffentlicht")
        return
    }
    why := status
    if left = "0"
        why .= ", Abfragelimit erreicht"
    else if RegExMatch(txt, '"message"\s*:\s*"([^"]{1,60})', &m)
        why .= ", " RegExReplace(m[1], "\d+\.\d+\.\d+\.\d+", "IP")
    UpdateFallback(why)
}

; zweiter Weg ohne GitHub-API (die lehnt manchmal ab, z. B. 403): die Release-Seite leitet
; auf die neueste Version weiter, mehr wird nicht gebraucht
UpdateFallback(why) {
    global updReq, updT0, updWay, updWhy
    if updWay = "web" {
        if updManual
            SetInfo("Update-Prüfung fehlgeschlagen (" updWhy "; Web " why ")")
        return
    }
    updWay := "web", updWhy := why
    try {
        updReq := ComObject("WinHttp.WinHttpRequest.5.1")
        updReq.Open("HEAD", "https://github.com/" UPDATE_REPO "/releases/latest", true)
        updReq.Option[6] := false            ; Weiterleitung nicht folgen, nur lesen
        updReq.SetRequestHeader("User-Agent", "Vendetta-Updater")
        updReq.Send()
    } catch {
        updReq := ""
        if updManual
            SetInfo("Update-Prüfung fehlgeschlagen (" why ")")
        return
    }
    updT0 := A_TickCount
    SetTimer(UpdatePoll, 200)
}

UpdateFound(txt, manual) {
    global updTag, updUrl
    if !RegExMatch(txt, '"tag_name"\s*:\s*"([^"]+)"', &m)
        return
    tag := m[1]
    if VerNewer(tag, APPVERSION) <= 0 {
        if manual
            SetInfo("Du hast die neueste Version (v" APPVERSION ")")
        return
    }
    if !RegExMatch(txt, 'i)"browser_download_url"\s*:\s*"([^"]+?/Vendetta\.exe)"', &m2)
        return
    updTag := tag
    updUrl := m2[1]
    SetTxt(btnUpdate, "⬆  Neues Update verfügbar (" tag ")")
    btnUpdate.Visible := true
    SetInfo("Neues Update verfügbar: " tag " – oben rechts anklicken")
}

; >0 wenn a neuer als b ist ("v1.2.10" > "1.2.9")
VerNewer(a, b) {
    pa := StrSplit(RegExReplace(a, "^[vV]"), ".")
    pb := StrSplit(RegExReplace(b, "^[vV]"), ".")
    Loop Max(pa.Length, pb.Length) {
        x := A_Index <= pa.Length && IsInteger(pa[A_Index]) ? Integer(pa[A_Index]) : 0
        y := A_Index <= pb.Length && IsInteger(pb[A_Index]) ? Integer(pb[A_Index]) : 0
        if x != y
            return x > y ? 1 : -1
    }
    return 0
}

; neue Exe laden, sich selbst ersetzen und neu starten (Presets liegen in AppData und bleiben)
DoUpdate(*) {
    if UPDATES_PAUSED || updUrl = ""
        return
    if !A_IsCompiled {
        Run "https://github.com/" UPDATE_REPO "/releases/latest"
        return
    }
    if MsgBox("Version " updTag " herunterladen und Vendetta neu starten?`n`nLaufende Makros werden dabei gestoppt.", "Vendetta Update", "YesNo Iconi") != "Yes"
        return
    try StopAll()
    SetTxt(btnUpdate, "Lade Update …")
    tmp := A_Temp "\Vendetta_update.exe"
    try FileDelete tmp
    ok := false
    try {
        Download("*0 " updUrl, tmp)
        f := FileOpen(tmp, "r")
        ok := f.Length > 300000 && f.RawRead(hdr := Buffer(2), 2) = 2 && StrGet(hdr, 2, "CP0") = "MZ"
        f.Close()
    }
    if !ok {
        SetTxt(btnUpdate, "⬆  Neues Update verfügbar (" updTag ")")
        SetInfo("Update-Download fehlgeschlagen – später nochmal versuchen")
        try FileDelete tmp
        return
    }
    exe := A_ScriptFullPath
    bat := A_Temp "\Vendetta_update.cmd"
    pid := ProcessExist()
    cmd := "@echo off`r`n"
        . "set n=0`r`n"
        . ":wait`r`n"
        . 'tasklist /FI "PID eq ' pid '" 2>nul | find "' pid '" >nul && (timeout /t 1 /nobreak >nul & goto wait)' "`r`n"
        . ":copy`r`n"
        . 'copy /y "' tmp '" "' exe '" >nul && goto ok' "`r`n"
        . "set /a n+=1`r`n"
        . "if %n% geq 20 goto start`r`n"
        . "timeout /t 1 /nobreak >nul`r`n"
        . "goto copy`r`n"
        . ":ok`r`n"
        . 'del "' tmp '" >nul 2>&1' "`r`n"
        . ":start`r`n"
        . 'start "" "' exe '"' "`r`n"
        . '(goto) 2>nul & del "%~f0"' "`r`n"
    try FileDelete bat
    FileAppend cmd, bat, "CP0"
    Run(A_ComSpec ' /c "' bat '"', A_Temp, "Hide")
    ExitApp
}

; ============================================================================
; Rappelz Erweckung (Seite 10) – Anbindung an die Klasse aus RappelzErweckung_Lib.ahk
; ============================================================================
ErwInit() {
    Erweckung.Init(A_ScriptDir "\RappelzErweckung.ini", A_ScriptDir "\Erweckung_Logs")
    Erweckung.OnStatus := ErwStatus
    Erweckung.OnDone := ErwDone
    Erweckung.OnLog := ErwLog
    Erweckung.OnBefore := ErwFlush
    Erweckung.OnStart := (d) => ErwHg.Start(d)
    ; frühere Version wertete beide Abschnitte zusammen aus -> auf Identifikation festlegen
    if Erweckung.Sects().Length != 1
        Erweckung.SetArt("Identification")
    ErwLoadUI()
    k := Erweckung.BindHotkeys()
    SetTxt(lbErwKeys, "Tasten:  " k["Kalibrieren"] " Kalibrieren  ·  " k["Punkt"] " Punkt  ·  "
        . k["StartStopp"] " Start/Stopp  ·  " k["Test"] " Test  ·  Not-Aus wie eingestellt")
    ErwBindRanges(k)
}

; Taste für die Min/Max-Liste ([Tasten] MinMax in der .ini, sonst F7). Gilt nur, solange Vendetta
; vorne ist und die Seite "Rappelz Erweckung" zeigt; überall sonst bleibt die Taste unberührt.
ErwBindRanges(used) {
    key := Trim(Erweckung.Ini("Tasten", "MinMax", "F7"))
    for name, u in used
        if (u = key)
            key := ""           ; schon für Kalibrieren/Punkt/Start/Test vergeben
    if key = ""
        return
    HotIf(ErwRangesKeyOk)
    try {
        Hotkey(key, ErwRangesKey.Bind(LTrim(key, "^!+#<>*~$")))
        SetTxt(btnErwRg, "☰ Min/Max (" key ")")
    }
    HotIf()
}

; gedrückt halten = einmal (sonst flackert die Liste durch die Tastenwiederholung)
ErwRangesKey(name, *) {
    ErwRanges()
    try KeyWait(name, "T5")
}

ErwRangesKeyOk(*) {
    hw := WinExist("A")
    return (hw = g.Hwnd && curPage = 10) || (IsObject(erwRg) && hw = erwRg.Hwnd)
}

ErwLoadUI(*) {
    global erwArt := Erweckung.Art(), erwSaved
    ErwShowArt()
    txt := ""
    for v in Erweckung.GetList("Ablauf", "Schritt")
        txt .= v "`r`n"
    edErwSteps.Value := txt
    ErwSetLines(ErwLoadLines())
    ErwShowView()
    ChoiceClick("erwmode", Erweckung.Ini("Ziele", "Modus", "alle") = "mindestens" ? "mindestens" : "alle")
    edErwMin.Value := Erweckung.Ini("Ziele", "MindestTreffer", "2")
    edErwMax.Value := Erweckung.Ini("Allgemein", "MaxVersuche", "100")
    edErwWait.Value := Erweckung.Ini("Allgemein", "WartenVorLesen", "600")
    SetToggle("erwinf", Erweckung.Unlimited())
    SetToggle("erwbg", ErwHg.On())
    ErwShowInf()
    SetTimer(ErwAutoSave, 0)
    erwSaved := ErwSnap()
}

; alle Felder der Seite als ein Text – Vergleich mit dem zuletzt geladenen/gespeicherten Stand
ErwSnap() {
    return edErwSteps.Value "|" edErwTargets.Value "|" edErwMin.Value "|" edErwMax.Value "|" edErwWait.Value "|" sel["erwmode"] "|" (sel["erwinf"] ? 1 : 0)
}

ErwIsDirty() {
    return IsSet(erwSaved) && ErwSnap() !== erwSaved
}

; Unbegrenzt an/aus: gilt sofort, auch während eines Laufs
ErwBgClick(*) {
    IniWrite(sel["erwbg"] ? 1 : 0, Erweckung.IniPath, "Hintergrund", "Ein")
    SetInfo(sel["erwbg"] ? "Im Hintergrund: rollt ohne deine Maus. Das Spiel darf verdeckt sein, aber nicht minimiert."
        : "Hintergrund aus: gerollt wird wieder mit der echten Maus")
}

ErwInfClick(*) {
    ErwShowInf()
    IniWrite(sel["erwinf"] ? 1 : 0, Erweckung.IniPath, "Allgemein", "Unbegrenzt")
    ErwAutoSave()
    SetInfo(sel["erwinf"] ? "Unbegrenzt: rollt bis zum Treffer, bis die Steine leer sind oder du stoppst"
        : "Unbegrenzt aus  ·  Max. Versuche: " Erweckung.Ini("Allgemein", "MaxVersuche"))
}

; bei "Unbegrenzt" ist die Zahl ohne Wirkung -> ausgegraut, bleibt aber gemerkt
ErwShowInf() {
    edErwMax.Opt(sel["erwinf"] ? "+ReadOnly" : "-ReadOnly")
    edErwMax.SetFont("c" (sel["erwinf"] ? COFF : CTXT))
}

; Eingabe geändert -> 0,4 s nach dem letzten Tippen speichern
ErwTouch(*) {
    SetTimer(ErwAutoSave, -400)
}

; speichert still; unfertige Zeilen (z. B. gerade beim Tippen) werden noch nicht übernommen
ErwAutoSave() {
    if !ErwIsDirty()
        return
    if ErwSave(true, true)
        SetInfo("Automatisch gespeichert  ·  Max. Versuche: " (Erweckung.Unlimited() ? "unbegrenzt" : Erweckung.Ini("Allgemein", "MaxVersuche")))
}

; vor Start/Test per Taste: offene Eingaben speichern, bei Fehlern melden und nicht starten
ErwFlush() {
    ErwRangesHide()
    return (!ErwIsDirty() || ErwSave(true)) && !ErwNoTarget()
}

; Zahl aus einem Feld ("1.000" und "1 000" = 1000); ungültig -> gespeicherten Wert behalten
ErwSaveNum(ed, section, key, min) {
    n := RegExReplace(ed.Value, "[.\s]")
    if IsInteger(n) && n >= min && n <= 999999
        && Erweckung.Ini(section, key) != Integer(n)
        IniWrite(Integer(n), Erweckung.IniPath, section, key)
}

; speichert die Seite in die .ini; silent = nur bei Fehlern melden, quiet = auch dann nicht
ErwSave(silent := false, quiet := false) {
    global erwSaved
    SetTimer(ErwAutoSave, 0)
    ; Zahlen und Modus immer sichern, auch wenn unten gerade eine Zeile unfertig ist
    IniWrite(sel["erwmode"], Erweckung.IniPath, "Ziele", "Modus")
    IniWrite(sel["erwinf"] ? 1 : 0, Erweckung.IniPath, "Allgemein", "Unbegrenzt")
    ErwSaveNum(edErwMin, "Ziele", "MindestTreffer", 1)
    ErwSaveNum(edErwMax, "Allgemein", "MaxVersuche", 1)
    ErwSaveNum(edErwWait, "Allgemein", "WartenVorLesen", 0)
    stepsArr := []
    for line in StrSplit(edErwSteps.Value, "`n", "`r") {
        line := Trim(RegExReplace(line, "\s+", " "))
        if (line = "" || SubStr(line, 1, 1) = ";")
            continue
        a := StrSplit(line, " ")
        act := StrLower(a[1])
        need := Map("drag", 3, "click", 2, "rclick", 2, "dclick", 2, "hover", 2, "key", 2, "wait", 2)
        if !need.Has(act) || a.Length < need[act] || (act = "wait" && !IsInteger(a[2])) {
            if !quiet
                MsgBox("Ablauf: Zeile ist ungültig:`n`n" line, "Rappelz Erweckung", "Icon!")
            return false
        }
        stepsArr.Push(line)
    }
    tgtArr := [], allArr := ErwTargetLines()
    for line in allArr {
        if !IsObject(Erweckung.SplitLine(ErwBare(line))) {
            if !quiet
                MsgBox("Zielwerte: Zeile ist ungültig:`n`n" line "`n`nBeispiel:  Strength|Stärke = 23-32", "Rappelz Erweckung", "Icon!")
            return false
        }
        if !ErwIsOff(line)
            tgtArr.Push(line)
    }
    if !stepsArr.Length || !allArr.Length {
        if !quiet
            MsgBox("Bitte mindestens einen Schritt und ein Ziel eintragen.", "Rappelz Erweckung", "Icon!")
        return false
    }
    Erweckung.SetList("Ablauf", "Schritt", stepsArr)
    Erweckung.SetList("Ziele", "Ziel", tgtArr)
    Erweckung.SetList("Ziele", "Liste", allArr)      ; samt ausgeschalteten Zeilen
    Erweckung.SetArt(erwArt)
    erwSaved := ErwSnap()
    if !silent
        SetInfo("Erweckung: Einstellungen gespeichert")
    return true
}

; Buttons auf Seite 10: vorher speichern, dann ausführen
ErwAction(what, *) {
    if (what = "run" && Erweckung.Running) {
        Erweckung.Stop()
        return
    }
    ErwRangesHide()
    if !ErwSave(true) || (what != "cal" && ErwNoTarget())
        return
    if (what = "cal")
        Erweckung.StartCalibration()
    else if (what = "test")
        Erweckung.Test()
    else if (what = "run")
        Erweckung.Start(3000)       ; 3 s Zeit, um ins Spiel zu wechseln
}

; Hintergrund-Test (RappelzHintergrund.ahk): prüft nur, klickt nie
ErwBgTest(*) {
    if Erweckung.Running || Erweckung.CalActive {
        SetInfo("Erst die Erweckung bzw. Kalibrierung beenden.")
        return
    }
    if !ErwSave(true)
        return
    ErwRangesHide()
    q := "Der Test prüft, ob das Erwecken im Hintergrund möglich wäre. Er klickt nie auf Enhance und verbraucht keine Steine.`n`n"
        . "Vorher bitte:`n"
        . "•  Spiel sichtbar lassen (nicht minimieren), Enhance-Fenster öffnen, Item einlegen`n"
        . "•  Maus vom Spiel wegnehmen und 1 bis 2 Minuten nichts anfassen`n`n"
        . "Was passiert:`n"
        . "1.  Vendetta legt kurz ein Fenster über das Spiel und versucht, es trotzdem zu lesen`n"
        . "2.  Vendetta versucht, den Tooltip ohne deine Maus zu öffnen`n"
        . "3.  Gegenprobe: Die Maus fährt einmal selbst aufs Item und wieder zurück`n`n"
        . "Protokoll und einige Bilder vom Bereich um das Item landen nur im Log-Ordner auf deinem PC.`n`nJetzt starten?"
    if MsgBox(q, "Rappelz Erweckung – Hintergrund-Test", "OKCancel Iconi") = "OK"
        SetTimer(() => ErwBg.Run(), -300)
}

; Vorlage: Fenster ist offen, Item + Steine liegen drin -> nur noch "Erwecken" klicken
ErwTemplate(*) {
    edErwSteps.Value := "click enhance_button`r`nwait 1200`r`nhover target_item`r`nwait 400`r`n"
    edErwWait.Value := "300"
    SetTxt(lbErwStatus, "Vorlage eingetragen → Speichern → Kalibrieren:`n"
        . "nur Enhance-Button und Target-Item – den Tooltip findet der Bot selbst.")
}

ErwStatus(msg) {
    ; Hinweis auch im Spiel sichtbar; im Hintergrund nur, wenn der Nutzer etwas tun soll (⏸)
    Erweckung.ShowTip(IsObject(Erweckung.Dev) && SubStr(msg, 1, 1) != "⏸" ? "" : msg)
    ErwLogPause(msg)
    if (msg != "") {
        SetTxt(lbErwStatus, msg)
        SetInfo("Erweckung: " StrReplace(msg, "`n", "  ·  "))
    }
    SetTxt(btnErwRun, Erweckung.Running ? "■  ERWECKUNG STOPPEN" : "▶  ERWECKUNG STARTEN")
}

ErwBeep(found) {
    loop found ? 4 : 2 {
        SoundBeep(found ? 1200 : 500, 200)
        Sleep(120)
    }
}

ErwDone(found, msg) {
    Erweckung.ShowTip("")
    SetTxt(lbErwStatus, msg)
    SetTxt(btnErwRun, "▶  ERWECKUNG STARTEN")
    SetInfo(found ? "Erweckung: ZIELWERTE ERREICHT!" : "Erweckung beendet")
    if ErwHg.TakeLast() {
        ; Hintergrund-Lauf: der Nutzer schaut gerade woanders hin -> Windows-Hinweis, Ton und Meldung ganz vorne
        try TrayTip(SubStr(StrReplace(msg, "`n`n", "`n"), 1, 220), found ? "Erweckung: TREFFER!" : "Erweckung beendet", found ? 1 : 2)
        SetTimer(ErwBeep.Bind(found), -10)
        MsgBox(msg, "Rappelz Erweckung (Hintergrund)", 0x40000 | (found ? 0x40 : 0x30))
        return
    }
    MsgBox(msg, "Rappelz Erweckung", found ? "Iconi" : "")
}

; --- Log-Feld: eine Zeile je Wurf. Wer gerade liest, markiert oder hochgescrollt hat, wird nicht weggerissen. ---
ErwLog(txt) {
    M(msg, w := 0, l := 0) => DllCall("SendMessage", "ptr", edErwLog.Hwnd, "uint", msg, "ptr", w, "ptr", l, "ptr")
    cut := M(0xE) > 400000
    if cut {                                          ; sehr lange Läufe: ältere Hälfte weglassen
        t := edErwLog.Value
        edErwLog.Value := "(ältere Zeilen entfernt, vollständig im Log-Ordner)`r`n" SubStr(t, InStr(t, "`n", , StrLen(t) // 2) + 1)
    }
    s := Buffer(4, 0), e := Buffer(4, 0)
    M(0xB0, s.Ptr, e.Ptr)                             ; Markierung merken
    a := NumGet(s, "uint"), z := NumGet(e, "uint"), top := M(0xCE), stay := !cut && (a != z || !ErwLogAtEnd())
    len := M(0xE), add := (len ? "`r`n" : "") txt
    M(0xB1, len, len)
    M(0xC2, 0, StrPtr(add))
    if stay {
        M(0xB1, a, z)
        M(0xB6, 0, top - M(0xCE))
    } else
        M(0x115, 7)                                   ; ans Ende
}

; steht das Log ganz unten?
ErwLogAtEnd() {
    si := Buffer(28, 0), NumPut("uint", 28, "uint", 7, si)
    if !DllCall("GetScrollInfo", "ptr", edErwLog.Hwnd, "int", 1, "ptr", si)
        return true
    return NumGet(si, 20, "int") + NumGet(si, 16, "uint") >= NumGet(si, 12, "int")
}

ErwLogClear(*) {
    edErwLog.Value := ""
    SetInfo("Log geleert (die Protokolle im Log-Ordner bleiben)")
}

ErwLogCopy(*) {
    if edErwLog.Value = "" {
        SetInfo("Das Log ist noch leer.")
        return
    }
    A_Clipboard := edErwLog.Value
    SetInfo("Log kopiert")
}

; Pausen (⏸) einmal ins Log schreiben
ErwLogPause(msg) {
    static last := ""
    if SubStr(msg, 1, 1) != "⏸"
        last := ""
    else if msg != last {
        last := msg
        ErwLog(StrReplace(msg, "`n", " "))
    }
}

; --- Art der Erweckung: jede Art behält ihre eigenen Ziele ---
ErwShowArt() {
    ChoiceClick("erwart", erwArt = "Awakened" ? "Erweckung (Awakened)" : "Identifikation (4 Slots)")
}

ErwArtSwitch(art) {
    global erwArt, erwUndo
    if Erweckung.Running {
        ErwShowArt()
        SetInfo("Erst die Erweckung stoppen.")
        return
    }
    if (art = erwArt)
        return
    SetTimer(ErwAutoSave, 0)
    lines := ErwTargetLines()
    if lines.Length
        Erweckung.SaveArtTargets(erwArt, sel["erwmode"], edErwMin.Value, lines)
    erwArt := art, erwUndo := ""
    ErwApplySet(Erweckung.ArtTargets(art))
    ErwShowArt()
    ErwSetStat(Erweckung.StatOf("Critical Power"))
    SetInfo(art = "Awakened" ? "Erweckung: nur [Awakened Bonus] wird gelesen, keine Slots"
        : "Identifikation: nur [Effect of Identification] wird gelesen, Critical Power 3 bis 11, bis 4 Slots")
}

; --- Zielwerte-Baukasten (Stats und Skills stehen in der Lib) ---
ErwSetStat(s, *) {
    global erwStat := s
    SetTxt(btnErwStat, "  " s.de "  ·  " s.en)
    r := Erweckung.Suggest(s, erwArt)
    edErwVal.Value := ErwPlain(r[1]), edErwHi.Value := ErwPlain(r[2])
    if !IsSet(lbStatus)
        return
    if IsObject(rg := Erweckung.Span(s, erwArt))
        SetInfo(s.de "  ·  " s.en ": möglich sind " ErwNum(rg[1]) " bis " ErwNum(rg[2]) (s.en = "Slots" ? "" : ".  So zählt jeder Wert, für bessere Min höher stellen."))
    else if r[1] = ""
        SetInfo("Für " s.de " ist kein Richtwert bekannt – bitte selbst einen Wert eintragen.")
}

; 97.3 -> "97,3"
ErwNum(v) => StrReplace(Format("{:g}", v), ".", ",")

; Nachschlagefenster mit Min und Max je Stat; nochmal klicken oder Esc schließt es
ErwRanges(*) {
    global erwRg
    if IsObject(erwRg) && DllCall("IsWindowVisible", "Ptr", erwRg.Hwnd) {
        erwRg.Hide()
        return
    }
    if Erweckung.Running {
        SetInfo("Die Min/Max-Liste gibt es erst nach dem Lauf – sie könnte sonst mitgelesen werden.")
        return
    }
    if !IsObject(erwRg)
        erwRg := ErwBuildRanges("+Owner" g.Hwnd)
    erwRg.Show("AutoSize")
}

ErwBuildRanges(opt) {
    w := Gui(opt " -MinimizeBox -MaximizeBox", "Vendetta Min/Max")
    w.BackColor := CBG
    w.SetFont("s10 c" CTXT, "Segoe UI")
    w.MarginX := 14, w.MarginY := 12
    w.Add("Text", Format("x14 y10 w500 h24 c{} Background{}", "FFFFFF", CBG), "MIN/MAX-WERTE").SetFont("s11 bold")
    list := Erweckung.RangeList(), n := 0
    for b in list
        n += b.rows.Length + 1
    ; eigene Kopfzeile: die der Liste ist im dunklen Design kaum lesbar
    w.SetFont("s9 bold")
    for h in [["  Stat", 14, 130, ""], ["  Deutsch", 144, 222, ""], ["Min  ", 366, 64, "Right"], ["Max  ", 430, 64, "Right"], ["", 494, 20, ""]]
        w.Add("Text", Format("x{} y40 w{} h24 +0x200 {} c{} Background{}", h[2], h[3], h[4], CMUTED, CFIELD), h[1])
    w.SetFont("s9 norm")
    lvR := w.Add("ListView", Format("x14 y64 w500 r{} -Multi -Hdr -E0x200 +LV0x10000 Background{} c{}", n, CROW, CTXT), ["Stat", "Deutsch", "Min", "Max"])
    DarkCtl(lvR, "DarkMode_Explorer")
    for b in list {
        lvR.Add(, "", "—  " b.title "  —")
        for r in b.rows
            lvR.Add(, r.en, r.de, ErwNum(r.min), ErwNum(r.max))
    }
    lvR.ModifyCol(1, 130), lvR.ModifyCol(2, 222), lvR.ModifyCol(3, "64 Right"), lvR.ModifyCol(4, "64 Right")
    w.Add("Text", Format("x14 y+10 w500 c{} Background{}", CMUTED, CBG),
        "Slots: 2 bis 4. Alle anderen Werte stammen aus den Spieldateien.`n"
        . "Für die Erweckung stehen dort keine Min/Max-Werte.")
    w.OnEvent("Escape", (*) => w.Hide())
    w.OnEvent("Close", (*) => w.Hide())
    DarkTitle(w.Hwnd)
    return w
}

; vor Lauf und Test ausblenden: die Texterkennung soll die Liste nicht mitlesen
ErwRangesHide() {
    if IsObject(erwRg)
        erwRg.Hide()
}

; Skill als Ziel (Klasse nur zur Anzeige)
ErwSetSkill(name, cls, *) {
    global erwStat := {skill: name, en: "", de: name}
    SetTxt(btnErwStat, "  Skill  ·  " name (cls = "" ? "" : "  (" cls ")"))
    edErwVal.Value := "", edErwHi.Value := ""
    SetInfo("Skill " name " gewählt – mit „Hinzufügen“ übernehmen. Mehrere Skills = einer davon reicht.")
}

ErwOtherSkill(*) {
    r := InputBox("Skill wie im Tooltip (englisch oder deutsch), ohne +1:", "Skill eingeben", "w340 h130")
    name := r.Result = "OK" ? Trim(RegExReplace(r.Value, "[=<>|!:;\[\]\r\n]")) : ""
    if StrLen(name) >= 3
        ErwSetSkill(Erweckung.SkillName(name), "")
}

; fügt den Skill an eine vorhandene Skill-Zeile an (oder-verknüpft), sonst neue Zeile
ErwAddSkill() {
    name := erwStat.skill, arr := ErwTargetLines(), done := false
    for i, l in arr {
        have := RegExMatch(l, "^(.+?)\s*(>=|<=|=)", &m) ? Erweckung.SkillNames(m[1]) : ""
        if !IsObject(have) || done
            continue
        done := true
        for h in have
            if (h = name) {
                SetInfo("Skill " name " steht schon in den Zielen.")
                return
            }
        have.Push(name)
        arr[i] := (SubStr(l, 1, 1) = "!" ? "!" : "") Erweckung.SkillTarget(have)
    }
    if !done
        arr.Push(Erweckung.SkillTarget([name]))
    ErwRemember()
    ErwSetLines(arr)
    if ErwSave(true)
        SetInfo(done ? "Skill ergänzt (einer davon reicht): " name : "Skill hinzugefügt: " name)
}

; Skills nach Volk und Klasse; je Klasse links die Skills der Vorklassen, rechts die der Meisterklasse
ErwSkillMenu() {
    sk := Menu(), race := ""
    for c in Erweckung.Classes() {
        if c.race != race {
            if race != ""
                sk.Add()
            race := c.race
        }
        cm := Menu(), n := 0, col := false
        for s in Erweckung.ClassSkills(c.id) {
            n++
            opt := ""
            if s.master && !col && n > 1
                opt := "BarBreak"
            col := col || s.master
            cm.Add(s.name "  ·  " s.de, ErwSetSkill.Bind(s.name, c.en), opt)
        }
        sk.Add(c.race ":  " c.en (c.de = c.en ? "" : "  ·  " c.de) "   (" n ")", cm)
    }
    sk.Add()
    sk.Add("Anderer Skill …  /  Other skill …", ErwOtherSkill)
    return sk
}

ErwStatMenu(*) {
    m := Menu(), subs := Map()
    for s in Erweckung.Stats() {
        if s.en = "Slots" && erwArt = "Awakened"
            continue        ; bei der Erweckung gibt es keine Slots
        if !subs.Has(s.cat) {
            subs[s.cat] := Menu()
            m.Add(StrReplace(s.cat, "&", "&&"), subs[s.cat])
        }
        r := Erweckung.Span(s, erwArt)
        subs[s.cat].Add(s.de "  ·  " s.en (IsObject(r) ? "`t" ErwNum(r[1]) " - " ErwNum(r[2]) : ""), ErwSetStat.Bind(s))
    }
    if erwArt = "Identification" {
        m.Add("Skills", ErwSkillMenu())
    }
    m.Show()
}

; --- Zielliste: jede Zeile lässt sich einzeln an- und ausschalten. Ausgeschaltete Zeilen beginnen mit "~" ---
; alle Zeilen des Zielwerte-Editors, auch ausgeschaltete (ohne Leerzeilen und Kommentare)
ErwTargetLines() {
    out := []
    for line in StrSplit(edErwTargets.Value, "`n", "`r")
        if (Trim(line) != "" && SubStr(Trim(line), 1, 1) != ";")
            out.Push(Trim(line))
    return out
}

ErwIsOff(l) => SubStr(l, 1, 1) = "~"
ErwOff(l) => ErwIsOff(l) ? l : "~ " l
ErwOn(l) => ErwIsOff(l) ? LTrim(SubStr(l, 2)) : l
ErwIsMust(l) => SubStr(ErwOn(l), 1, 1) = "!"
; Zeile ohne "~" und "!"
ErwBare(l) => LTrim(ErwOn(l), " !")

ErwSetLines(arr) {
    txt := ""
    for l in arr
        txt .= l "`r`n"
    edErwTargets.Value := txt
    ErwShowLines()
}

; Ziele aus der .ini. Wurden sie von außen geändert, gelten die dortigen Ziele, ausgeschaltete Zeilen bleiben erhalten.
ErwLoadLines() {
    act := Erweckung.GetList("Ziele", "Ziel"), all := Erweckung.GetList("Ziele", "Liste"), out := [], a := "", b := ""
    for l in act
        a .= l "`n"
    for l in all
        b .= ErwIsOff(l) ? "" : l "`n"
    if (a == b)
        return all
    for l in act
        out.Push(l)
    for l in all
        if ErwIsOff(l)
            out.Push(l)
    return out
}

; Stat einer Zielzeile ("" = unbekannt, Skill oder mehrere Stats zur Auswahl)
ErwLineStat(line) {
    p := Erweckung.SplitLine(ErwBare(line))
    if !IsObject(p) || InStr(p.name, ":")
        return ""
    return Erweckung.OneStat(StrSplit(p.name, "|", " "))
}

; [Name, Bereich] für die Liste. Ganze Zahlen ohne Nachkommastelle: die Liste soll nicht wie ein Tooltip aussehen,
; falls die Texterkennung sie neben dem Spiel mitliest.
ErwRowText(line) {
    p := Erweckung.SplitLine(ErwBare(line)), must := ErwIsMust(line) ? "!  " : ""
    if !IsObject(p)
        return [must ErwBare(line), "ungültig"]
    if IsObject(sk := Erweckung.SkillNames(p.name)) {
        txt := ""
        for n in sk
            txt .= (txt = "" ? "" : " / ") n
        return [must "Skill  ·  " txt, ""]
    }
    s := ErwLineStat(line)
    r := Erweckung.LineRange(p, s, erwArt)
    name := IsObject(s) ? s.en "  ·  " s.de : StrReplace(p.name, "|", " / ")
    if r[1] = "" || r[2] = ""
        return [must name, r[1] = "" ? "bis " ErwShort(r[2]) : "ab " ErwShort(r[1])]
    return [must name, r[1] = r[2] ? ErwShort(r[1]) : ErwShort(r[1]) " - " ErwShort(r[2])]
}

ErwShort(v) => ErwNum(v >= 20 ? Round(v) : v)

; Liste neu füllen (die Zeilen selbst stehen immer im Editor-Feld)
ErwShowLines() {
    global erwRows := ErwTargetLines()
    row := lvErw.GetNext()
    lvErw.Opt("-Redraw")
    lvErw.Delete()
    for l in erwRows {
        t := ErwRowText(l)
        lvErw.Add(, ErwIsOff(l) ? "✗" : "✓", t[1], t[2])
    }
    lvErw.Opt("+Redraw")
    if erwText && lvErw.Visible
        lvErw.Visible := false
    if row && erwRows.Length
        ErwSelectRow(Min(row, erwRows.Length))
}

ErwSelectRow(row) {
    lvErw.Modify(row, "Select Focus Vis")
}

; Liste oder Text
ErwShowView() {
    if curPage != 10
        return
    lvErw.Visible := !erwText, edErwTargets.Visible := erwText
    SetTxt(btnErwView, erwText ? "☰ Liste" : "✎ Text")
    SetTxt(lbErwHint, erwText ? "Zeile:  Name >= 8   oder   Name = 9-11   ·   ! davor = Pflicht, ~ davor = aus"
        : "Klick auf ✓ / ✗ = an / aus   ·   Zeile anklicken = Min/Max ändern")
}

ErwViewToggle(*) {
    global erwText := !erwText
    ErwShowLines()
    ErwShowView()
}

; ausgeschaltete Zeilen grau, die gewählte Zeile mit farbigem Balken
ErwRowDraw(c, lp) {
    stage := NumGet(lp, 24, "uint")
    if stage = 1
        return 0x20                 ; jede Zeile einzeln melden
    if stage = 0x10001 {
        i := NumGet(lp, 56, "uptr") + 1, on := SendMessage(0x102C, i - 1, 2, c)
        if on {
            NumPut("uint", NumGet(lp, 64, "uint") & ~1, lp, 64)      ; sonst übermalt Windows den Balken
            NumPut("uint", 0x806F0E, lp, 84)
        }
        if i <= erwRows.Length && ErwIsOff(erwRows[i])
            NumPut("uint", on ? 0xC8BCAE : 0x8A7969, lp, 80)
    }
    return 0
}

ErwRowKey(c, lp) {
    vk := NumGet(lp, 24, "ushort")
    if vk = 0x20
        SetTimer(() => ErwRowToggle(lvErw.GetNext()), -1)
    else if vk = 0x2E
        SetTimer(ErwRemoveRow, -1)
}

; Spalte unter dem Mauszeiger (0 = Haken)
ErwHitCol() {
    b := Buffer(24, 0)
    DllCall("GetCursorPos", "ptr", b), DllCall("ScreenToClient", "ptr", lvErw.Hwnd, "ptr", b)
    SendMessage(0x1039, 0, b, lvErw)
    return NumGet(b, 16, "int")
}

ErwRowClick(c, row) {
    if !row
        return
    if ErwHitCol() = 0
        ErwRowToggle(row)
    else
        ErwPickRow(row)
}

ErwRowDouble(c, row) {
    if row
        ErwRowToggle(row)
}

ErwRowMenu(c, row, *) {
    if row {
        ErwSelectRow(row)
        ErwBuildRowMenu(row).Show()
    }
}

ErwBuildRowMenu(row) {
    l := erwRows[row], m := Menu(), s := ErwLineStat(l)
    m.Add(ErwIsOff(l) ? "Einschalten  ✓" : "Ausschalten  ✗", (*) => ErwRowToggle(row))
    m.Add(ErwIsMust(l) ? "Nicht mehr Pflicht" : "Pflicht  (!)", (*) => ErwRowMust(row))
    if IsObject(s) && IsObject(r := Erweckung.Span(s, erwArt))
        m.Add("Ganzer Bereich  " ErwNum(r[1]) " - " ErwNum(r[2]), (*) => ErwRowFull(row))
    m.Add()
    m.Add("Entfernen", (*) => ErwRemoveRow())
    return m
}

; Zeile an oder aus. Je Stat ist immer nur eine Zeile an.
ErwRowToggle(row) {
    rows := ErwTargetLines()
    if row < 1 || row > rows.Length
        return
    ErwRemember()
    l := rows[row], on := ErwIsOff(l)
    rows[row] := on ? ErwOn(l) : ErwOff(l)
    n := on ? ErwOthersOff(rows, row) : 0
    ErwSetLines(rows)
    ErwSelectRow(row)
    t := ErwRowText(l)
    ErwCommit((on ? "✓  Wird gesucht: " : "✗  Aus: ") t[1] "   " t[2] (n ? "   (die andere Zeile dieses Stats ist jetzt aus)" : ""))
}

; schaltet andere Zeilen desselben Stats aus, Rückgabe = wie viele
ErwOthersOff(rows, keep) {
    s := ErwLineStat(rows[keep]), n := 0
    if IsObject(s)
        for i, l in rows
            if i != keep && !ErwIsOff(l) && IsObject(x := ErwLineStat(l)) && x.en = s.en
                rows[i] := ErwOff(l), n++
    return n
}

ErwRowMust(row) {
    rows := ErwTargetLines(), l := rows[row]
    ErwRemember()
    rows[row] := (ErwIsOff(l) ? "~ " : "") (ErwIsMust(l) ? "" : "!") ErwBare(l)
    ErwSetLines(rows)
    ErwSelectRow(row)
    ErwCommit(ErwIsMust(rows[row]) ? "Pflicht: muss auch bei „mindestens“ immer passen" : "Keine Pflicht mehr")
}

; Zeile wieder auf den ganzen möglichen Bereich stellen
ErwRowFull(row) {
    s := ErwLineStat(erwRows[row]), r := Erweckung.Span(s, erwArt)
    ErwChangeRow(row, s, r[1], r[2])
}

ErwChangeRow(row, s, lo, hi) {
    rows := ErwTargetLines(), l := rows[row]
    ErwRemember()
    rows[row] := (ErwIsOff(l) ? "~ " : "") (ErwIsMust(l) ? "!" : "") Erweckung.RangeTarget(s, lo, hi, erwArt)
    ; denselben Bereich gibt es schon in einer anderen Zeile -> die doppelte entfällt
    bare := ErwBare(rows[row]), i := rows.Length
    while i >= 1 {
        if i != row && ErwBare(rows[i]) = bare {
            rows.RemoveAt(i)
            if i < row
                row--
        }
        i--
    }
    if !ErwIsOff(l)
        ErwOthersOff(rows, row)
    ErwSetLines(rows)
    ErwSelectRow(row)
    ErwPickRow(row)
    t := ErwRowText(rows[row])
    ErwCommit("Geändert: " t[1] "   " t[2])
}

; angeklickte Zeile in die Felder holen
ErwPickRow(row) {
    l := erwRows[row], s := ErwLineStat(l), p := Erweckung.SplitLine(ErwBare(l))
    if !IsObject(s) || !IsObject(p) {
        SetInfo("Diese Zeile lässt sich unter „Text“ ändern.")
        return
    }
    ErwSetStat(s)
    r := Erweckung.LineRange(p, s, erwArt)
    edErwVal.Value := ErwPlain(r[1]), edErwHi.Value := ErwPlain(r[2])
}

; Zahl für ein Eingabefeld ("" bleibt leer)
ErwPlain(v) => v = "" ? "" : ErwNum(v)

; Min und Max aus den Feldern; leer = offen
ErwReadRange(&lo, &hi) {
    lo := StrReplace(Trim(edErwVal.Value), ",", "."), hi := StrReplace(Trim(edErwHi.Value), ",", ".")
    if (lo = "" && hi = "") || (lo != "" && !IsNumber(lo)) || (hi != "" && !IsNumber(hi)) {
        SetInfo("Bitte Min oder Max für " erwStat.de " eintragen.")
        edErwVal.Focus()
        return false
    }
    if lo != ""
        lo := Number(lo)
    if hi != ""
        hi := Number(hi)
    if lo != "" && hi != "" && lo > hi {
        SetInfo("Min ist größer als Max. Bitte eins davon ändern (Max leer = nach oben offen).")
        edErwVal.Focus()
        return false
    }
    return true
}

; neue Zeile; gibt es sie schon, wird sie nur eingeschaltet
ErwAddTarget(*) {
    if erwStat.HasOwnProp("skill") {
        ErwAddSkill()
        return
    }
    if !ErwReadRange(&lo, &hi)
        return
    line := Erweckung.RangeTarget(erwStat, lo, hi, erwArt)
    rows := ErwTargetLines(), hit := 0, must := false
    for i, l in rows {
        if (ErwBare(l) = line)
            hit := i
        must := must || (!ErwIsOff(l) && ErwIsMust(l) && IsObject(x := ErwLineStat(l)) && x.en = erwStat.en)
    }
    ErwRemember()
    if hit
        rows[hit] := ErwOn(rows[hit])
    else
        rows.Push((must ? "!" : "") line), hit := rows.Length
    n := ErwOthersOff(rows, hit)
    ErwSetLines(rows)
    ErwSelectRow(hit)
    t := ErwRowText(rows[hit])
    ErwCommit("Hinzugefügt: " t[1] "   " t[2] (n ? "   (die vorige Zeile dieses Stats ist jetzt aus)" : ""))
}

; Min/Max der angeklickten Zeile ändern
ErwChangeTarget(*) {
    if !(row := ErwNeedRow())
        return
    s := ErwLineStat(erwRows[row])
    if erwStat.HasOwnProp("skill") || !IsObject(s) || s.en != erwStat.en {
        SetInfo("Erst die Zeile anklicken, dann Min/Max eintragen und „Ändern“.")
        return
    }
    if ErwReadRange(&lo, &hi)
        ErwChangeRow(row, s, lo, hi)
}

ErwRemoveRow(*) {
    if !(row := ErwNeedRow())
        return
    rows := ErwTargetLines(), t := ErwRowText(rows[row])
    ErwRemember()
    rows.RemoveAt(row)
    ErwSetLines(rows)
    ErwCommit("Entfernt: " t[1] "   " t[2] "   (zurückholen mit „Rückgängig“)")
}

; angeklickte Zeile der Liste, 0 = keine
ErwNeedRow() {
    if erwText {
        SetInfo("Dafür oben rechts auf „Liste“ umschalten.")
        return 0
    }
    row := lvErw.GetNext()
    if !row || row > erwRows.Length {
        SetInfo("Erst eine Zeile in der Liste anklicken.")
        return 0
    }
    return row
}

; speichern und melden, auch wenn die Ziele zusammen unerreichbar sind
ErwCommit(msg) {
    if !ErwSave(true, true) {
        SetInfo(erwRows.Length ? "⚠  Nicht gespeichert: eine Zeile ist ungültig, bitte unter „Text“ prüfen." : "Keine Ziele mehr. Zum Starten mindestens eins hinzufügen.")
        return
    }
    if !ErwAnyOn() {
        SetInfo("⚠  Kein Ziel ist an. Zum Starten mindestens eine Zeile anhaken.")
        return
    }
    w := ""
    try w := Erweckung.CheckTargets(Erweckung.ReadTargets())
    SetInfo(w != "" ? "⚠  " StrReplace(w, "`n", "  ·  ") : msg (Erweckung.Running ? "   ·   gilt ab dem nächsten Start" : ""))
}

ErwAnyOn() {
    for l in ErwTargetLines()
        if !ErwIsOff(l)
            return true
    return false
}

; vor Start und Test: ohne eingeschaltetes Ziel gibt es nichts zu suchen
ErwNoTarget() {
    if ErwAnyOn()
        return false
    MsgBox("Es ist kein Ziel eingeschaltet.`n`nBitte in der Liste mindestens eine Zeile anhaken (✓).", "Rappelz Erweckung", "Icon!")
    return true
}

; Stand vor der letzten Änderung, für den Knopf „Rückgängig“
ErwRemember() {
    global erwUndo := {mode: sel["erwmode"], min: edErwMin.Value, targets: ErwTargetLines()}
}

ErwClearTargets(*) {
    if ErwTargetLines().Length       ; doppeltes Leeren darf den gemerkten Stand nicht überschreiben
        ErwRemember()
    ErwSetLines([])
    SetInfo("Ziele geleert – zurückholen mit „Rückgängig“")
}

; Ziele, Modus und Mindesttreffer auf einmal setzen
ErwApplySet(p) {
    ErwSetLines(p.targets)
    ChoiceClick("erwmode", p.mode = "mindestens" ? "mindestens" : "alle")
    edErwMin.Value := p.min
    return p.targets.Length && ErwSave(true)
}

; letzte Änderung zurücknehmen; nochmal klicken stellt sie wieder her
ErwUndoClick(*) {
    global erwUndo
    if !(IsSet(erwUndo) && IsObject(erwUndo)) {
        SetInfo("Es gibt nichts rückgängig zu machen.")
        return
    }
    back := erwUndo
    ErwRemember()
    ErwApplySet(back)
    SetInfo("Vorherige Ziele wiederhergestellt")
}
