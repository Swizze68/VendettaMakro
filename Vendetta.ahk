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
;@Ahk2Exe-SetVersion 2.5.11

; Versionsnummer dieser Ausgabe. Beim Veroeffentlichen auf GitHub (Tag "v1.2.3")
; setzt der Build automatisch die passende Nummer ein.
APPVERSION := "2.5.11"
UPDATE_REPO := "Swizze68/VendettaMakro"
UPDATES_PAUSED := false   ; true = keine Update-Prüfung auf GitHub
SendMode "Event"
SetKeyDelay -1, -1
SetMouseDelay -1
SetWinDelay -1
CoordMode "Mouse", "Screen"
DllCall("winmm\timeBeginPeriod", "UInt", 1)
OnExit(ExitHandler)
OnError(ErrUnhandled)          ; Fehlerprotokoll Vendetta_Fehler.txt (siehe ErrLog)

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
CSIDE := "0A0E15"          ; Seitenleiste
CSIDEON := "14303A"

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
        this.bg := false            ; läuft gerade im Hintergrund
        this.sig := ""              ; gemerktes Spielfenster: Programm|Klasse|Titel
        this.hold := ""             ; beim Pausieren losgelassene Tasten
        this.note := ""             ; warum gerade gewartet wird
        this.tRebind := 0
        this.others := ""           ; Fenster, die beim Verlust des Spielfensters schon offen waren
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
hotMap := Map()           ; Knöpfe, die unter der Maus aufleuchten
tips := Map()             ; Hinweistexte
hotNow := 0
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
WINH := 716
SBW := 156                 ; Breite der Seitenleiste
HDY := 40                  ; um so viel rückt der Inhalt nach oben (die alte Kopfzeile ist weg)
ovSync := false
erwBest := ""              ; bester Wurf des Laufs: {no, score, text, last}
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
owRows := []                 ; Zeilen der Liste „Offene Fenster“
owTitles := Map()            ; von uns geänderte Titel: Fenster -> {name, orig, pid}
owHidden := Map()            ; von uns versteckte Fenster
owCtrls := ""
bgWhy := ""                 ; warum der letzte Start im Hintergrund nicht ging
ptShowOn := false
fixOrg := ""                ; feste Position: "x,y|Lage des Fensters"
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
g := Gui("+0x2000000 +Resize -MaximizeBox +MinSize1316x716 +MaxSize1316x980", "Vendetta")   ; WS_CLIPCHILDREN: weniger Flackern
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
Ulo1rCemKJlMxiG0bsMGHBNJJJLCwsKaNWq0atWKJMl6dev+sXw5L+7HcZxSoTh3/jxCqMejj+IS7701wh9+8smKlSsxmz5RpYh/
VIBIuUy2YeNGvV7fpXPnKi+1qmy0xuPxDH3qqfz8fEXIfOKu+gNNm0799lsAodvt/mjcOEz/wZvlGtSvP+7jjxmWJUny7LW89bsP
2l1OGA4b4wUQAiYUSkjDj0O2RtGqlonCiNDXHIvyCorsbg9FUW63u8cjj9SrWxdbV5xkLli0CGt3d+7Y8aURI8wWC59eMiyr0Wi+
/Oqr35cs4X3n3dsGhmGMKSlTvvtu9ty5Wo3mLl8WB8JarXbchAmbNm/W3aP3iV9Zq9VO/PLLs+fORRH5OYS+mDhRo1ZLJJIdO3ee
PXcOVyqxJN7QIUMMBgND0/5A4MzVvBKzGYRmT5IIIFDSomOCsmSUSUHCl4sKLRFXXG6+WVxKEESApnFU7w2N8SgUitNnzqzfuFGr
1TqcznfffrtRw4bCzAIhpFarP5s48dKVK2q1mrk72hUmXKWkpn47ZcqnEybgCnSl3MlKJaWD8uMQvvXuuydPndLcNciCu9v1+i+/
+uqXBQuENwNFUSaT6c3Ro7s+9JDd4WAYZuHixXjVGy6CVatWbcigQbjabXN5zl7NCwRoCCFi2aqQYmIUAZIi2aKoQZ0IXh7iUIgs
Yz5zNc/n91Mk6XK7nxw6NCsrC/eLsZGYN38+Xk2Tnp4+7qOPhMRGvPHGZDY/+8ILpaWlUomEvVN6GcdxLMdhNHzy6ad6vb5SOWO8
VRyzLirGBPaAFovl2RdeOH/hgl6no+9iMoWmaa1W++tvv3351VfCbjAOGNu0afPWG2847HatVrtz1679Bw4oFQqW40iCcLvdw59+
ukaNGpghZrbbS8zmSFZtvAAiDikmjv45USFqUAVNjTA3gmUhhIEAffZqrt3lJknS4/XWqlXrqSefxPtlcf554sSJLVu36vX68vLy
wYMGvfD88+UmE+84cGB16dKlt959lyQIsrIJQWzDw+uzQ3QbmVSaYjBM/uabT8aPNxgMlW5axjfcG6NHL/3116ZNmkQJGCaisxaX
lDzz3HMHDh1KSUmhKCp2a3mlKMFpxcFDhz78+GNchOY7gjgBnvrNNzqdjmZZlmXnL1jAS534/P6cnJznn3nG7XaTECKELubfKCyN
nNPCW53jtzBQxaJKoaBSmEoF97yGks9gw0sYV4a+JiKST4Vc1qFZk1S9Dp9lzZo1165bh5u5+FIWFxcPHjgQAMDQdOtWrXbs2IEH
GfgAUy6XX7h40Wqz9e3TB+/y5sXD8YYq/nITBCEWiSQSCVbMl0mlKpVKIpFcvnLlo3HjZs6erdVoKt8vRVFms/mdt9/+evLkhvXq
Pdy9+19bt1osFv4tJeyvSiRWm23VmjUswzRs2DA9LU0ilWLRavx+cGVMiBIkeHAcZzAYjh0/PvLll+0Oh1igjoudxYdjxw574gmz
2azX63ft3v3tlCm4yIt7/W+MHt3vscfsdrtYJHK4PSu27zl56QpOOEO1SH7TN5c44awaIIJQECIgVMTE9ezQnAKEEBLBHRAM07Ru
7QY1cjiEaJrOzs7Gowq4aYRFyJs2bdqiWTO7w5Genp6elrZ85UqhDihCSCaTHTx06GZBQeeOHVNTUyGEErFYKpXKZDKFXK5QKORy
uVQqDQQCZSZTUVFRWVmZ2Wzes2/fnHnz/vjzz0lff338+HGNRlPpPYprPh07dPh+yhSfx2Oz2TLS06tVq/bHn3+KxeJkCHa4rLJt
x44TJ04cPnIkEAh4fb7ysjKLxYIQUqlUWq1Wjh94lEcmk0qlUolEqVQuX7Hi1ddeM1sswmEvXARr07r1lG++wTcDRVEfjxuXl5cn
lUoBAIFAICMj49uvv8a/naQok8325/Y9RSWlMEh0EKYYAkAAEPo6fgsjrFSsNmQlBERCbgQBIG5nkIAgAUkQJIVIUiSWvPn0kJcH
9iUJAiEkk0qLbt3q9dhjeJAeQuh2u1s0b75h7Vq8LMlgMHzw8cfTZ8xISUkRBmi4x9+wQYMXR4xo2LAhQqi8vPzWrVu5+fk432NZ
1mQy3SwoKC0txVeTYVnceFSpVJhmUWlXKRAIaDWarZs3Z2Zm4j0lWGFi5qxZ73/8cTJyQbh+zK85wRwtDiERRWVmZtaoXl2n02Eb
JaIojUajUqnkMhkkiEuXLq1YvVpEUeLQWDpPCZBJpdu3bKlRo4bdbtfrdNt37Rr29NMymQwXSc0Wy/tjx3726admiwVCKKKoPSfP
jJ85v/B2SZAUw7GAZQHLIkyAYDnEsQBjpcIWBg8IKv4yPiE3In4rPKLXjhAHEUEz9MlLV83dO2emGBmG8fh89erWfXrYsKnff4/r
OUql8uixYytWrXrumWfMZrPT6Rw7ZszRo0dPnz2rkMv5U2RZVqvV5uXnj/3wQ3GoXMgvdsYXD4+BYCsNAJBAqFQoeGZ6Uvx6v//L
zz/PycnhZ3vwFOjLL720a8+e9Rs2RME0UTojFotlUikCQEinKygouJaby/I/DrFfhThEQACoVSosaxcVzUz5+us6depYrVZKJGJY
dtbs2ZiBxnGcPxDIzMx85umnMeMc+57CktIyi02gFIMipF0iSgaVBxAJOJVR3AgQnXxCJBCl4zgAIeIgJAHguNzComuFtzJTjJiR
5nS5Xn3lldVr12ImFcdxUql02owZfXr1kslkfr9fq9FMmzr1kV69aJoW6rCwLCuTyfCdwTeXhTVjoUuu6pIcLFL81RdfDBs2rLys
TNhwx6fy04wZ5eXlp06fxqXuymseMc8Ri8XYyMctAcOYUU8RRZWZTO+++eaIkSNNZWUAQrVKtW79+h07d+IZQIqibDbb6FGj6tSu
bbZYCAgpinK43Rfzb9B0AAIQtAQICQIIVEmRqZJeRsIwAoStRaKSZTCuJLx+unpWRvN6tfHQBMMw6Wlpbo9n67ZtCrkc9wVu3brl
8/v79emD1zRWz8nR6XSbt2yJEhUXJggo3uPOkj2RSFReXj5o4MAvJk602+1ROQWm2Gg0mo7t269dt87j9d7ZxpRE7znum8eH3aFd
u+nffx/w+bAat8/vf+W11+x2O54exnI2UyZPlkgkiOMQACRJ5hXdXrp5e6nJDMNOocICpTDhRPEZEhUv6aq4ZMmFnRNCCHEQIZoO
nLp01Wx3UCEpBafT+fwzzzSoXx9n+SzLajSaBQsX/rVtG04E7A7HqFGjRjz/vCk0Og3+1i0SZnOnTp1mTJsWSEB3wxSbunXrTp0y
xev1ckK60N/zljweT62aNX+eN08uk2FjI5VKP/r440uXL+OQkyQIl8v1yksv1axZM9hdg5Bl2Yt5N27eLgn5i1BDC6GIAmUF/qJC
aWMAUMXqQyBa1SzyV/It12sFhdcKikBoIQWmI7w+ahSuSfD59Lv/+ldhUZFUKuU4zmaxjB83rmOHDiaTqdII/44fIpHIarW2a9Pm
zyVL5DJZBSO/eKy7f79+P82Y4XI6gWAu6N7KUYtEIrfHI5FIfpwxIysz0+3x4Iz05wULFv36K6ZE4B32DRs2HPH88w6HAxP+KAhd
Hs+JS1ddHg9ECHFsRD0qKr+oyurOeM2t+MlnPK8RWZzA/XFfgK6emd6sXh1cNiFI0u/3N2nc+MDBg3hFEcdxErG4vLw8Ny/viSFD
EEI0w8hlssf79Tt06NCFS5eUSiUuEhN3/eD3uREEUV5e/kDTpst+/12lUsVOT8RyVVwuV6cOHdJTU1etWYP3pfIvdfdvC++kt1gs
WRkZs376qWuXLng5Z0pKyvYdO954+22ZTCYsXH45cWK7Nm1cuIeMEEmSebeKl27eVmYyQ4QQG/IXGApcyGYkKlCihIy6SgEhIFBh
SEAisj4R+pqAAEBIECzHSaXSDg800aiULMcRIf3YnGrVVq5ahY+BQ0guk505d+7mzZuDBg7kWNbv9yuVysf79WNo+tTp006n00/T
fp/Pn/TD4/V6fT6vL+LhDwQYmmYYxu/39+zR47fFi1NTU2malkgkpPBBEPxONJIkg8Uumczv97ft1KlmTs6JU6fsdrvP5/N6vV5v
+Jfg3+j1en1+fyD59xoIeD0euVz+WJ8+s2fObNWyJZ75STEad+/Z8/Szz+Iokt9J3LFDh8/Gj3cLQIwQ2nPyzIbd+wP+ABT6i7gE
iKT9haAOUaGRgESIJkOEaxL8sEaIaBkqSBBERlra+FEjHmnTEk+Y4OhSr9e/8tprS5Yu5TvRmGM3/Omn586c6fF6AzQtlUgUCsWJ
Eye27thx9OjRJLm1IooSSyQajUYqkaiUSrlCodFoDHq9Xq/HcoJ+v59hmObNmonFYk+oww4FqaCwq4IAwDMRPp8P62SnpaaazObb
t2/jYTqSJK1Wq9PpdLvdDqfT4XD4/X6L1VpaWppktNGwQYMO7dtnZWW1aN4cg4lj2RSjcffevcOGD6dpGo8y8FnP8mXLunTujMvq
OKRweDxf/fL78i3bEV91CH7BRYxg8NUqIFQwTZSAJL0MHiEU2jIJAUB4R3GYI4MgTj4BgnhXc4nJtPvYyXZNGihDatN4LfqH77+/
a/duzLjEHerU1NRFixcTBDH7xx+xPGwgEHjggQdatmiBqkLDD9D03Hnzbt68ef3mTYw2XL0I+P0utxsfsM1uDxL48EJpbP95DyiQ
6ArQNAYEZjaLRCKdTqfVaEQikVKhEEskfCREUVROTk5OTs7wp55q1rx5wJ+s3DMEgGYYq9UKIUQcl5qWtnv37qHDhuFtszi+wenx
yBde6Na1q9VqDYokAQAJorDMdCH3OuI4iBAXrjiFGtxI2ARHUUqUoMp1iOiaREyFKqogwb8VDiHIEYhALHs+9/qtcnPj2uoATWNH
6PV6a9Ws+a933317zJjUUM2H47imTZosWLjQ6/V++/XXKSkpDofD7XZXKdPDFd9Va9fu3btXaD2kEglJUWQokkjU4I76XQKrATFw
fT5fYWHhjRs38BAwrkcJJaekUukP06fXr1+/gjm+uOYNRyQajWbFihUvvfqqVCrt07v3pk2bKJEIAOD3+7Ozs//13ns8b4/jOAhA
gKb3nTiTX1QUFUIK+hdcLAEiob+IM/2daMBXUKFCAGdfKGwkBLr7WCUfIA6goPG4XlS0/eiJ6hlpEpEIGwksD/jsM89s3rJl1549
arUaIeRwOoc98cTD3btPmzHjxMmTc2fN6tqtm7m8HIbW3CbPMVm3atWlS5cuXrq0c/duhmGKbt3KvXbNG5IH4Qud4VpW5P0auZww
Yv8uDEWnBISkSIQQ0uv1tWvVSktNVSiVvXv2bNasWU61am63u0ppM8MwMpmMJMlPJ0z4ZsqUrMzM+XPnzp471+vzqcVigiDMFsvk
SZNycnIsIT4RAoAiiPPX8rYePOL1eCFCHJ7SjIwYUNx+N6jcPMSLISrta4BQJEHgwlTkvIYgkqiWlTHulRcebt0Sd/GDPW6l8vyF
C48NGIATKiwavWPbtt179ox+4w2JVDpp4sQRL7xAEoTD6SSTpjjjvABP5OHDKyktLSgs5AkZPp/PbDbfLi42mUxOl8tmtTIMU9EC
GIQIklQqlTqt1mAwaDSaFKPRaDBAgsDCJtnZ2SlGI+7EBgIBX1UWceHmp0ajMZtMYz/88LclS3r16jV/7twjhw8/OXx4itEIALDb
7b169Fi0YAFfL+EQIiA02x1Tf/1j1dadLMOEmxccF5y/QIIBzrDBAChIgI23VCfKQFYOCL5aKRwMj+11CWd4CBJSFIJw4CNdPxr5
jF6j5jHBMIzRaJw1e/Y7Y8akGI0IALPZ/Mzw4T//8suu7dv//cUXe/bsebxfv/Hjxj3YsqXdZgvQdJKwiCoCikQiTNwN2wBhAJnE
KyJBVIEiK6d4pJjvdCRvz7C7kcvlUonkr61bX3vzzZKSkvfeeeeDsWMBhN0eeeT69eu4PCUWiTauX1+/Xj2ev8lyHEUQW48c/2zW
L6Vl5ZDjuNB8dxgQHBeuYUePeFcSTsZLOys3EjjzhHz+Cfj/QQiLE0FzUm53pOh0DWpWx80YfOE8Hk+rBx+8cuXKuQsXZBKJWCK5
cPFiy2bNHu7Ro3/fvtWys2fNmbNw8WJ/IPBgixZGoxGHhJVe8agiAcdxgcgHzviiM8bEfwTJK04Vww86FBjx1Y6koMBxErFYq9EU
FBWN/fDD9z/8sEaNGvPmzHn15ZclEsn306evXLVKrVZDgjCZTJO++OKxvn35cRWW40QUlV94a87KdRdz80CYbi9IKEAs77UK4WRV
ACG4xfhdQ3GKVHzzIzTc4fH5LQ5no1o10o0GhBAREvQQi8XNmzVbuWqVz+8Xi8Vut9tssTzety9N0507d36sb99yk2nmrFmr166V
y2SNGjTQ6fWBQICJXJaUDD6Ej3tV44rKVJNxELiJo9Vqy8vKpk6bNvKVV65cufLRBx/8OH16g/r13W53QWHhu2PGBPsadnvfXr0m
jB+Pu+oYDRAAt8ezbNvu1Tv3MgEacjjDFDYQEOBCcSWIHsuutPxQFUDE73WFaVRhIxFO4YIYgpAw2R0Wh6NxzRpGnZZhWXxdfT5f
tWrVqmVnr1i1CjcGL12+3LhRo+bNmpWXl2dnZQ0ZOLBt27Znz579adasdRs3SiWSxo0b63U6hmUxjfH+35zJS67K5XKNVltaUjLj
hx9eGjVq1549L48cOW/27AGPPx6gabfbrdPpPho37tDhw2q12u/3q5TKn+fOTTEascwezixYjlu1a/+CNZvsDgdEiIuKGKLMAz/s
W7F5iAeOBICo1EiET12Qx4fcBR92QILgECoqN6vVysY1q4soCkdG2HE0a9bsZkHB8RMnFApFIBDIy88fMngwRVHYPjdq1OjpJ59s
0bz55StXfpo1a/nKlXQgUKNmzczMTMyYumPh9Dt4VLW/hTW2dTodRVEXLl78evLkd95779CRI08OHTpv1qxnhw+XSKUOp5NlWb1O
t3Xbts+/+EKlUiGE3B7PzBkzHurShe/E4u7a+bwbs5avyS8oDHYuuKhUU2AehFTbKpqHBEFlxUaisnQjGGmSJJ4Zx9FlWorxzWGD
hzzaFXsNPN6Jz75H7965+flajaa8vPyLiRPfe+cdLKaB0xCNRkMHAsdOnPh9yZItW7cihPr26dO1S5duXbtWzHyMhQKuWNxJGzu0
DLNKaLBYrZs2b/5r69ajx47Vq1v38X79hgwalJOT4/V68dg4DEWjAwYPPn7ihE6nKysvf/GFF6Z99x2PBhw65BUWTV64dPexkyxN
BzMLjgsmF6G6JMDM3nByEUOOqrD8kAQgEqcboUp2pF5A6AuBdgAJSAISBCQpRBDNGtQb/8oLzevXYVgWizFgafvDR44MGz4cn5lU
Kv1r48bq1avzI1wYFnK5XCqT3b59Oy83d9mff3p9vrHvvZednV2pSDEveIUpn8dzr+feLsW8pYh1hCBOUQJBAiGkkEraN6iTodfx
C/5gEluBpVLphYsXF//2W8cOHRo3alSvbl2JWOx0uXB2SggSrsnffjv+s8/S09PNZnO7tm3XrV5N0zSexgmS7j3e+Ws3zl2x3u/z
QoQqSTX55lbFycU9AETFRiLc3QiloPhrkgQEVigjSZGo84Mt3npqcKNa1QEAfBaakpY2adKkTydMyMrKMpnNj/Xps3jBAo/HI7zu
OC6T4IdMBhCy22yVjt9ACFVKpdvjwUmK0+2ZvGL96oPHCQJwHIqj5C381ASBNXJTddovnhnSqWlD3NfA8s2VziVjFq5KrWYCAZqm
vT4fVujlfwpTzM+dP//YgAE4BSMJYuXy5S2aNcMbQYOBpM+/fPue+avWlZnMkOMQyyBW0K0IpZoACToXcWsP8WZyqhJUJgIEECQT
ILInLkxBI4hVwW9yCBWUlJbb7E1r1+QDTIIgPG53p06dbty8efL0aYNef+bMmdq1az/YsqVwtAubVpxJul0uj9tdaSkB0183bdmS
YjRiKRZKLN519uK5/Jssw3D8H5ZlGYYVPDj8h+NYhuEQklBUvw5tamWm44QoPz8fz6JVLJiNSXJut9sfCNAME5udYn75v95///yF
C0ql0mQyfT91ar9+/axWK2Y88IHknD/XlFkskOOCLPtwqskCxEUryQmlziuc0Kp6DJGMkQDhxndFjoMgIBl0HBKp9NUh/V98vLdC
LsMmkeM4qURisVi6Pvqo1WolSNKo12/bskWj0dA0fcfZBJY6nzl79tz58wkIU1JSater79BnHLx6PYKSKpxwF8bOBAEBQASRpte1
Myrthdev5eaWl5fXr19/1g8/pKWl3Y14AcMwOp3uzxUrXhk1SqfTlZtMzw4f/sO0aZiezmGGHEGcupL7xfzFZy5fIwDH0QwKSQtG
OgskqETdrXmozEJUaiRgSFpEYCqiyxJC+0EQDMveuF0iEkvq5WRJxWKMiQBN6/X6Fs2arVm3jqKo0rIys9k8ZPDguxkGx/foQ507
t2/XbueuXYePHLmWly9Ly7T6mTBvIExO56JKOijU1FXIpRcO7D66b4/JbH7mqae+/uqr9PR0v99/x28M1yTMZvOLr7xC07TL7e7Q
rt2C+fNx3RNCiBOx83nXZyxbdeLiZcTLAoWOPIJDy7/z8Dfv3DwkAYiERgKESw6JHEf4OREv4vb5r94sFEsk9bKzxCIK83+8Xm/j
Jk0Iglizbl1qaurJU6fq16vXvFmzu1Qb8nq9NapXHzxokEgkOnLsWFq9hhZfQBh2RRNJgsEmBABBABFCSpnMV1KYodP+OH36mDFj
SIK4GzRgQKjV6g8++mj/gQMSiUSpVC6YPz8lJQW/LMtxFElaHc7ZK9ZtOXiEZRjAsoBjwwjmFYOCVNZoDbhgqlmV2kMVAVFBdwOE
6lKANxUwxJkXGAhecwJAAABBEi6v/0ZxSZ2c7NrVsjiEAEJYxrBj+/a3i4uPHT8ulUhOnz49cMAATLm7Y+OMIwmKovo+9phSobhU
XG72+ELtQS5MTxXAQgBqAABQyKQ11YpFs2d26tjRZDLdZU0MO4uNmzZ9PmmSSqXy+3wLf/65Q/v2mCyJ7aXL412+fc/KHbs9Hi9E
CIRDB144LJJuH7ErJXJsP7naw90BIpHjiDQVEaUqCIXAQAhACJ1er93prpmVkWHU88UfBECPRx/dvWdPcUlJucnk9ngG9Ot3l+oc
OL/1ejwPNGt+vvDWpeuFMDgOy6FY0QsU9BRB0iACUrFowpujWjZqYLFaMa0S3N1+UZfL9dobb9jtdrvd/sbrr7/y0ku4ux1MK7ze
ZVt3/bxmk8lixcUGYfoQfsNcZF0yjrOoQqqZhD5EpayZOBsUOCFZJrqCFqGMxyKWRQy7//SZ6UtXnLmWx9cEAoGARCKZMnmyQqGQ
yWRLli7dtWfP3e/DDDbVXC7E8RxUQRknwhqjKAlgAo95+Xx3JqAZVRTRajQ/zZp1/vx5hmGGDh787/Hj7XY7v7GMJMkjFy7/tnFr
udkSPavJxz0hf1FlZ5Hk/XOHCAivXgo2h8MyEiEohLsvEQqJ4W49Yrn9J0//9MeagpJSETaYJOl0Olu1arX4l18IgvAHApO+/tob
uVTtzk0FfhEOIaFLRgLiIQ9chIKFv1DQfvetE6yJcPjIkTnz5lEUVaN69clffYUXnwY1hAA4deXarxv+ul1eDhHOI0IdLCEUeFMh
yCkinQW6g1iy6hYi7qtHYQJEilTgiWPe4QkKq/x5sCx36Oz5dXsOOlxuiiRZjsMj+t27dRs7ZgzLMIcOH17866/qkGgjuGsBn+iw
PKrWiyJaiOG+0b14EATxzdSpdodDp9XOmTnTaDD4/X7sKBEAZ3KvT1+y8uCZcxzDoohAsrLQgcfEncYNd+oyEiIuEp7CC8pT/KKZ
PMFCG0TI6/Ut27Jj6V87nW4PicNsirJYrW+/+eYLzz1H0/SMH3+8ceOGpMJlaFUasItM2RFCHOI4xHEIRTKVgx+BuydtT41Gs3zF
im07dlAU9dWXX7Zr1w5TwnC3oqC49Mc/Vx84fQaxfJMixqYK7q7Y0CHaWdyRebjTGAJE7maJ0h+KdB+CA4iwzyhcfGXLLdaf12xY
unWny+PBFToIocfjmfLNNz179MjNzf1m6lRZ0ouyEr7ZiFpv0ACgcMYRlXSEqKoo2Bi7Yzhi/kdxcfE3U6Z43O5XX3pp6JAh5eXl
OJCkSNLudK3de+jI2Qscy0VEMHzLKhxIVhY63IWzuCNAVCmYiB9gCrpzIXtIAM5ksS3ZvO3ohSv8Rl68rOvrSZNq16q1dNkyzMu9
M8eBACAIosRiLQivSOenWQQuI+zRgksoAcc53e6rBbcCATreZFyy5kGpVP7w00/nzp/v1bPnxM8+wxVJnGTaXe4lf+1YtmW71+uN
qE/zPksQQFQYOsS9Rav8SC7trGoWGu/Jwt4HBBHfw4moy+s1O13VM9MzDHoU2naXk5PTqFGjZX/8cePGjScGD76z0VuEEETo4PlL
a3Yf8Pl8EAGAOMTFI5wJ3jMEEJdWFQp5+yYNlHI5GyJ9VdVZ7N2794OPP87Kypr9009GgyEQCGD+tN3tWbp154LVG81WG9/RjpGA
EdSghG4iOnRAiW/XfxgQwvJlLKsKha6vgGEVVdXGSEEAFJWW3y4318jMyDDo8NSXx+Np1KgRTdMLFy+uV7dumzZtqlqWwG1rrz+w
as+BYxcuAQRCniKeiEI0BQ8AALz+QP2cajUy0vhBtCoFkojj3nrnnUtXrsyfO7dbt264XwMBsLs9y/7auWDtRrPNDoXsSA6F21fC
lC161eK9DB3uDhBxMRH+pqAXGtXmEKInkpbIV7uLyk23ys3VszIyDbrgLFsg8OjDD58+c2bpH38Mf+opHExUgdKIkIgkbxSXLtu6
83ZZOURRVDOQ2EgESV8ur8+o07Zt0lBEklX61VgKZ+mff34/ffrYMWNefeklm9WKtew5jlu9a/+cFWsxGipKK4RUqCjyy71Gw10A
IqHjEPCzwz4CRWACxpmQ4c0IAuBWWfmtcnP1rPQ0vQ5AyLEsSZKtW7eeO28eQ9O9e/eumpFACCB08MLldbv2e/1+iECYS8InonE/
XYivjwBK0+vaP9BYKZNWiU5HkaTb43l+5MgHmjZdMH9+cM0rhCSEJ6/mzV+9/nrRbcixmOIQg4aYxhs/xZtMIPlPpJ13UJkQVjCj
qz3RPJ/g1yyLOO7Q6bMzl68tLC0XURQkCKfT2bBBg5/nzp3+448XLlzgBaGT9Bc+mj59JdfmdkEAOI6NVNLgAA7euUiJ1uDtGCyv
XLlZWFBcWiVXxTCMWqNZsmyZyWSa9t13DMMEAgEsNnXi8rUZS1eevZobnOQPB49suPgRN63gULKB5N9bqbxbTMRLOmIS0XAwxXEc
xx09d3HtnoNWh5MkCJKiysrK+vbtO3TIkAkTJ0aJDyUBC+T2+jg2pMsXNrycsKqGEBdRpQi9XYA4j8/vx7TepCfJxGKxxWKZ8eOP
kydNat6ihdPpJCkKAnDySu60pSsPnz3PMSximAheJEJRWXpEWsEJ2bOJGxb/XGEqeYhEYwLFqWrzNiM6EeXwZfJ4PEs2bf1983ab
y0USBCQIt8v17eTJly5d2r5jhzYJBetooiQS7HeIHoMULrRGYT21kJGAAEFQhXCS5TiNTvfjzJkd2rd/8aWXykpKsFL1qat5035f
fvjMOY5h4pQcogp38ZLMyhsWd+c7iHuDgIormEK99OhOR9ziRPCP2WZfuHbzks07bC6XiKJ8fr9arf5q0qTvpk1ze72Y8lqFYgQu
MAi46uH3BsLbscNWTbj6PJZ1UqF5kMtk586e3bd//+RJk9xOJ54IPXkld9rvyw+fPR+sj0VT4oS9q9gkM7m04j8ZQ1SMCYQiq9qC
yloYE6H5gtiOKMsCjoOIs9hDmHC6xBRlt9t79+zZvl2763l5Eomkim8ynm4j7605FN+w8dXMqiS6Mql0/4EDo0eNMhqNXp9PLBIV
lptmLV97+Oz5iFqtsCyGIhubKGYrRTJouGt8UPfMU8Q61yg1AQABRIADgBCKmnGAIwDBAS5CFRPxy79IYLHbFq7bTED4bJ9H5TKp
w+l8/1//whOXVShSIYA4BEHMxRXG6kGlA4E0SnL60LF6FTa7/aknnyQIwmqzScVii92xeue+Yxcu4vZNbMwUp+RQQZJZuW0G90EM
UUGAGafTwQmYrrzviAy2Q3urIeIsNtsfW3ccvXiFIAiAkMvtvqP6dTy2XPQyARDuaEQbiSozOv2BgFgksrpcv23atnTTVo/bw/Nj
I70kK2yvRKMhNsm814Hk3xlUViERjeyIRsQWUWwaDiJ0q7Ts5zUbjl68DCEkIkWBk30zghsufN5xNkoEzUbEbjuAqoQIzJwWkaTV
4fxt07ZF6zZZbPa4cVLCApTg7UWj4V4Hkn8bIBLBNklMRLE/OBawYYYVx7BHzpyf9tufJ65cw1slqoKJiOhB4Cwi07aYwciIdKOK
aKAIwupy/bpp26I1m6x2B4xo88ZdzR7hIBKWHO5RRfKfTTvvpmAV0fPlAMsFKQIsi1j2yJnz3//654lLV6uMCWH5AUQWSKLep0CJ
J9jyuIMWEUFYnK5fN25dtHaT1W4PStXzIvVcZFEuqgBVQcnhb0bD3+MykkxEo+7RsPuMsqtshI1l2aNnzn3/2x/HL10FAFQBE6Fr
jSICCBSnlxFBWA0VspJmKWIyh9vjXbpp66I1G212e3i1CYotTgvovsmUHO718f9TMUQyiWjsdtEoHbWw0mLwCvL0lqNnL0z79Y/j
l6vkO4T6y1zM8aOYOCNKDzbZehSOKI9evLJ8606b3UEAgFgGRecUFaIhhIl/IMn8B4PKqmIiKumKZuSy4ZFWjsV2Ytqvy46HfEdU
1TJWcR7FdRahtxTx/Agfx3txrtLMk+U4iBAE4Mj5S3OXr75VUgYR4mhaGDTc52j4R7KMSjEBKsMEH2OGMcEBjjt29sL3i5cdv3AZ
T1II95dgbWL+jCGEEorilwZEMSFQOPUIwQK/lJB3yXIVHwBGA4Dw2MUr0xYtPXb2AhcMGiJo/iiS+RKDBvSfRcPdtb/vvksOQASD
SsCmiR3uhjEXAgJ0q6SsoKSselZ6ZmoKT3oUiUS3i4udTifud+DxGKvDeeTMOZ/XDwVmCaGoWekwgPiqGlbnrJWT3bdbZ7xfLrYa
xiFEQgghPHr+0rTFS4+dvRBk56LwIIJgsCLWNggj3H+oAPWfsBDJFKyi6NogtgEWk7sHIwkWU1KPnTn3/cIlx3g7gRBGgCi06g6v
vEoz6CWUSGgbUJS0Z6i5FTwq3kJwHECofvVqOWlpcdtpLMcBhPwB+sCps9MWLTl25jyKqDSEAiCOTYyGBOXIv7MA9Z8DRJWKmIkw
EeqLRoQU+C7kuKNnzk1b+PuxcxexCEMgEEhNSUkxGvHEPr6dKYKQiMh4aIhKdoIpMRI2GzmOIEmCJOIqDVIkaXO5F67Z8PnM+cfP
XYiKGCJ7Ftx9joZ/xGVUQMOMpuYKWHdRvgNFuBUYmZpDgG6VlhWUlKanGNMMeookGZZFIduOOU4kSZy7fDX/ZiEEAIVF2iK1wSMZ
fUJu5YONG3Zq1VJEUTxjClsLEUlabPZFazb8snzN7bJyQYwSF9PoPkfDPwiIu8RExCHBKC0o/J+SsvJzV3P9fn/t6jlKuQxbcsgL
ppLE0dPnLlzNjTAMcfraUGCxgqPJWrXqicd6NalXhx/9Dk5qAFBSbv517cbf1mywO10EhlrcNk0og4iDhohWBfjPouHedTvvrCMa
GrXGcgwIIBjSZQg2RTkOEAReww4BBzgCQBSS0oUoQrgIIoRy86/PXWryBQLPD+pn0GpphmFZLoQ6KBWJYLDQFNnWCjdYQWj5Awyl
PyQAnJiiUg06kUjk9wd4eReO446fPb9wxdpDp886XW4IIceh6HWJggo9ishc4tqGv4vzcr9aiLuxE/yUvtB9oGhCFATA5/Ndy79h
dzp1anWKXof30nAcEokom9N1+Phpn98HAYxW/g2/FgThPaVB/f96Nar3faRril7Hcixen2qx2bbs3j936Yr9x04G/IGgG4qAQkRL
AsXioAI0/M3F6fvGQtyZnYAguJ0luCCUgxCGTAUEQW4bREHeBYQQWqy231auO38l94m+PTs82DzNaMCbL4w6jUQsilwaEG9NGcYc
AgAigAiAQM2c7Oy0NI7jRCTp9vkunr+4cdfejdt3m2x2GC6BCNanRtbcIlHCCWKXJNDwjz+o/8DvrBImwncwEb6XEQsJInhmkOc7
QoBtCIQMwxw/fTYv/0bLpo16d+3ctUObtJSUVIM+I8VYVlYe3ggUd2IThTaDAAg4BCFQKxUSiZjjuNulZWv+2rFu646bRbdplsXL
cIBwR2qYXQEi0lcAgDCSRUmj4R/Hxz/uMu7Ad/DZBe8+IkpVIILaFLriEACvz3e9oODkhYvlZovL7dFpNPk3Cy7n5uGbOuFFF0ay
CGk16n6PdmcZdvOuPb+tWb/urx0lZSYsGyiQEgZRrRmEYkeAULzK9P2FhiRkCf8zmBAqHwKBam5oGBCGZbbDKwIFE6PC3BEhBAmo
U6maNKhbZjJfupZXEbdAODREEAghtVLZqvkDt0vLrhcUBmiGH92J2YWJ+CZKRKYQi4n7GA3/aUAkgQl+zZEADfFhkUjKFM/N8V9H
GvmYS5+w0B6uScSleqNolg2IpmDFdrQrAOV/LpKgwH/2UVk8gW+iiJAChWi6KAQFFCwaoHhcXxRqSYdzv0rZRzwOQs+BBBFUmIhL
6416qfhQ+C9Aw30AiEoxAYRhZsgjcNgwoAhYVHg1EYp7BihxrR0K31gYSRWcViQ3LCrSROEs9/5Fw/0BiEowEVwFiK+rwFTwUODL
z7CiUbtYEKAEhiGcf/I/BeM9IfbFBZmnoNwZHTTcx2i4bwCRHCb4LAIG9S9R6FYOiUpWvO8cVYgPIDh+4XAID44KDgzFIEMIBWHg
if4J5vT/CUBUjIlwk0EYVQiaXShUv0Qx4WFs6QlU7DGQYGAo5mUTvjKKXv0ZWwm979FwnwEiESYEAri8d+A17IPFbBD6X7BiOaxK
/s3vTomPjwp0WwVfJYTCfY+G+w8QFU8Fhh054s8sHFtEnA2sFAsVCstFqoIkfM1ILCAUpzJRsWG4z9BwXwKiAkwIU0EYcTcjFHUf
J3eVUULxgHhYQUm/Wow9+C9Bw/0KiESYiAMLKLj68G5+XwQfAt3li/xXQuH+BkT8VDABLKKQcXe/9R4zBf+r0HB/A6JiUyG8rEJk
VKyTd2eHUaWXqvT172M0/DcAomJTUUEz4h5e93t1xvc3FP57AFGpqbj/L/p/AxTAP0fDv4eX9b/nyv43ouG/ykLEDR3+h4P/AeJ+
R8Z/Jw7+TwCiMg7c/47/Dh7/D7w4A9DuOi80AAAAAElFTkSuQmCC
)"
centerPath := A_Temp "\Vendetta_center_c.png"
try WriteB64File(centerB64, centerPath)
; --- Seitenleiste ---
Side(c) {
    c.side := true              ; rückt beim Einrücken des Inhalts nicht mit
    return c
}
Side(g.Add("Text", Format("x0 y0 w{} h1100 Background{}", SBW, CSIDE)))
if FileExist(headPath)
    try Side(g.Add("Picture", Format("x12 y12 w30 h40 Background{}", CSIDE), headPath))
Side(Lbl(0, 48, 12, 104, "VENDETTA", CACC, 26, CSIDE)).SetFont("s14 bold")
; Versionsnummer (anklicken = jetzt nach Updates suchen)
lbVersion := Side(Btn(0, 48, 36, 70, 18, "v" APPVERSION, (*) => CheckUpdate(true), CSIDE, CMUTED))
lbVersion.SetFont("s8")
lbVersion.Opt("+Left")
tabDefs := [["Übersicht", 9, 0xE80F], ["Tasten", 5, 0xE765], ["Makro", 2, 0xE768], ["Clicker", 3, 0xE962], ["Erweckung", 10, 0xE734], ["Instanzen", 8, 0xE80A], ["Einstellungen", 4, 0xE713]]
for i, td in tabDefs {
    y := 74 + (i - 1) * 42
    t := Side(Btn(0, 4, y, SBW - 4, 38, "             " td[1], ShowPage.Bind(td[2]), CSIDE, CKEYTXT))
    t.Opt("+Left")
    t.pg := td[2]
    t.ic := Side(Btn(0, 18, y, 24, 38, Chr(td[3]), ShowPage.Bind(td[2]), CSIDE, CKEYTXT))
    t.ic.SetFont("s11", "Segoe MDL2 Assets")
    Link(t, t.ic)
    t.line := Side(g.Add("Text", Format("x0 y{} w4 h38 Background{}", y, CSIDE)))
    navBtns.Push(t)
}
; --- Titelzeile ---
lbTitle := Lbl(0, 14, 52, 480, "", "FFFFFF", 34)
lbTitle.SetFont("s15 bold")
; erscheint nur, wenn auf GitHub eine neuere Version liegt
btnUpdate := Btn(0, 510, 54, 272, 30, "", DoUpdate, CSEL, "FFFFFF")
btnUpdate.SetFont("s9 bold")
btnUpdate.Visible := false
g.Add("Text", Format("x0 y87 w1160 h1 Background{}", CPANEL2))
lbEditing := Btn(0, 796, 54, 166, 30, "", InstMenu, CFIELD, CTXT)
lbEditing.Opt("+Left")
btnBg := Btn(0, 966, 54, 108, 30, "☐ Hintergrund", BgToggle, CPANEL2)
btnBgWin := Btn(0, 1078, 54, 70, 30, "Fenster ▾", BgWinMenu, CFIELD)
btnBg.SetFont("s9"), btnBgWin.SetFont("s9")

; ============================================================================
; Seite 2: MAKRO - in Karten gegliedert
; ============================================================================
stepType := "Taste"
Card(page, x, y, w, h, title) {
    Reg(page, g.Add("Text", Format("x{} y{} w{} h{} Background{}", x, y, w, h, CROW)))
    t := Lbl(page, x + 10, y + 6, w - 20, title, CMUTED, 18, CROW)
    t.SetFont("s8 bold")
}

; --- links: Makro ---
Frame(2, 12, 96, 1136, 410)
Lbl(2, 26, 104, 66, "MAKRO", "FFFFFF", 26).SetFont("s10 bold")
lbRec := Lbl(2, 96, 102, 1040, "", CMUTED, 28, CPANEL2)
lbRec.SetFont("s9 bold")
g.SetFont("s9 c" CTXT)
for hd in [["  #", 24, 44], ["  Aktion", 68, 200], ["  Detail", 268, 400], ["  Halten (ms)", 668, 120], ["  Warten (ms)", 788, 120]]
    Lbl(2, hd[2], 138, hd[3], hd[1], CMUTED, 24, CFIELD)
g.SetFont("s10 c" CTXT)
lv := g.Add("ListView", Format("x24 y162 w884 h300 -Multi -Hdr -E0x200 Background{} c{}", CROW, CTXT),
            ["#", "Aktion", "Detail", "Halten", "Warten"])
lv.ModifyCol(1, 44), lv.ModifyCol(2, 200), lv.ModifyCol(3, 400), lv.ModifyCol(4, 120), lv.ModifyCol(5, 100)
lv.OnEvent("ItemSelect", OnSelect)
lv.OnNotify(-12, LvDraw)
DarkCtl(lv, "DarkMode_Explorer")
Reg(2, lv)
Btn(2, 24, 470, 70, 28, "▲ Hoch", (*) => MoveStep(-1))
Btn(2, 98, 470, 82, 28, "▼ Runter", (*) => MoveStep(1))
Btn(2, 798, 470, 110, 28, "Alles löschen", ClearAll, , CREDTXT)

n0 := pages[2].Length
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
Link(stepTypeBtn, Btn(2, 628, 296, 18, 26, "▾", StepTypeMenu, CFIELD, CMUTED))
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
for i, c in pages[2]
    if i > n0 {
        c.GetPos(&cx)
        c.Move(cx + 484)
    }

; ============================================================================
; Seite 3: CLICKER
; ============================================================================
Frame(3, 12, 96, 1136, 410)
Lbl(3, 26, 104, 90, "CLICKER", "FFFFFF", 26).SetFont("s10 bold")
btnClk := Btn(3, 996, 102, 140, 28, "▶  Clicker starten", ClickerBtnToggle, CSEL, "FFFFFF")

n0 := pages[3].Length
Card(3, 684, 138, 552, 356, "AUSLÖSER  ·  AKTION")
Lbl(3, 694, 160, 70, "Taste", , 26, CROW)
edClickKey := Edt(3, 766, 162, 52, "F6", true)
Btn(3, 822, 160, 64, 26, "Wählen", ChooseClickKey)
Choice(3, "cmode", ["Halten", "Umschalten"], 894, 160, 116, 26, "Umschalten", 4)
Lbl(3, 694, 194, 70, "Aktion", , 26, CROW)
Choice(3, "cact", ["Taste", "Maus"], 766, 194, 60, 26, "Maus", 4)
edAct := Edt(3, 894, 196, 52, "w")
Btn(3, 950, 194, 64, 26, "Wählen", ChooseActKey)
Lbl(3, 694, 228, 70, "Maustaste", , 26, CROW)
Choice(3, "cbtn", ["Links", "Mitte", "Rechts"], 766, 228, 76, 26, "Links", 4)
Lbl(3, 694, 262, 70, "Position", , 26, CROW)
g.SetFont("s9 c" CTXT)
Choice(3, "cpos", ["Aktuelle Mausposition", "Feste Position"], 766, 262, 146, 26, "Aktuelle Mausposition", 4)
groups["cpos"][2].Move(916, , 104)
groups["cpos"][2].OnEvent("Click", FixedPosClicked)
g.SetFont("s10 c" CTXT)
btnPickPos := Btn(3, 1024, 262, 38, 26, "⌖", PickFixedPos)
edPos := Edt(3, 1066, 264, 66, "0,0")

Lbl(3, 694, 306, 530, "Halten:  klickt, solange du die Taste drückst.", CMUTED, 22, CROW)
Lbl(3, 694, 328, 530, "Umschalten:  einmal drücken startet, nochmal drücken stoppt.", CMUTED, 22, CROW)
Lbl(3, 694, 360, 530, "Feste Position:  ⌖ drücken und ins Spiel klicken.", CMUTED, 22, CROW)
Lbl(3, 694, 382, 530, "Im Hintergrund gilt die Stelle im Spielfenster, deine Maus bleibt frei.", CMUTED, 22, CROW)
for i, c in pages[3]
    if i > n0 {
        c.GetPos(&cx)
        c.Move(cx - 660)
    }
n0 := pages[3].Length
Card(3, 684, 312, 552, 356, "GESCHWINDIGKEIT")
Lbl(3, 694, 334, 72, "Klicks/s", , 26, CROW)
edCps := Edt(3, 766, 336, 52, "10")
Lbl(3, 830, 334, 62, "Intervall", , 26, CROW)
edMs := Edt(3, 894, 336, 60, "100")
edCps.OnEvent("Change", CpsChanged)
edMs.OnEvent("Change", MsChanged)
Lbl(3, 966, 334, 50, "Halten", , 26, CROW)
edCHold := Edt(3, 1018, 336, 44, "5")
Lbl(3, 1066, 334, 30, "ms", CMUTED, 26, CROW)
for i, n in [1, 5, 10, 20, 50, 100, 200]
    Btn(3, 694 + (i - 1) * 63, 368, 59, 26, n "/s", SetCps.Bind(n))
Toggle(3, "var", "Variation ±20 %", 694, 400, 214, 26)
Toggle(3, "unl", "Unbegrenzt (max. Tempo)", 912, 400, 218, 26)
lbBig := Lbl(3, 694, 440, 532, "", CTXT, 218, CPANEL2)
lbBig.SetFont("s26 bold")
lbBig.Opt("+Center")
for i, c in pages[3]
    if i > n0 {
        c.GetPos(&cx, &cy)
        c.Move(cx - 100, cy - 174)
    }

; ============================================================================
; Seite 4: Einstellungen (Allgemein | Eingabe + Fenster | Auto-Pause)
; ============================================================================
Frame(4, 92, 96, 320, 376, "ALLGEMEIN")
Frame(4, 420, 96, 320, 376, "EINGABE  ·  FENSTER")
Frame(4, 748, 96, 320, 376, "AUTO-PAUSE")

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
btnErrLog := Btn(4, 104, 438, 146, 26, "Fehlerprotokoll öffnen", ErrOpen)
Toggle(4, "debug", "Debug-Modus", 254, 438, 146, 26)
tg["debug"].OnEvent("Click", DebugClick)

g.SetFont("s9 c" CTXT)
Lbl(4, 432, 134, 296, "Eingabe-Modus", CMUTED, 20)
Choice(4, "inmode", ["Normal", "Hintergrund", "Kurz aktivieren"], 432, 156, 96, 28, "Normal", 4)
Lbl(4, 432, 198, 30, "Art", CMUTED, 24)
Choice(4, "msgsend", ["Post", "Send"], 464, 196, 48, 26, "Post", 4)
Lbl(4, 572, 198, 30, "Ziel", CMUTED, 24)
Choice(4, "msgtarget", ["Fenster", "Element"], 604, 196, 58, 26, "Element", 4)
g.SetFont("s10 c" CTXT)
Lbl(4, 432, 236, 112, "Klick-Delay (ms)", CMUTED, 24)
edBgDelay := Edt(4, 546, 237, 50, "50")
Toggle(4, "keepact", "Aktiv halten", 604, 234, 124, 28, true)
Lbl(4, 432, 278, 296, "FENSTER ZUORDNEN", CMUTED, 20)
edGameExe := Edt(4, 432, 302, 196, "", false, false)
Btn(4, 634, 300, 94, 28, "Von Inst.", GameExeFromSlot)
Toggle(4, "autowin", "Automatisch zuordnen", 432, 338, 296, 28, false)
Btn(4, 432, 374, 150, 28, "Jetzt zuordnen", AutoNow)
Lbl(4, 432, 408, 296, "Prüft alle 2,5 s auf neue Fenster.", CMUTED, 20)
Toggle(4, "mguard", "Klicks warten, wenn Maus im Spiel", 432, 434, 296, 28, true)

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

; Tasten-Test: schickt eine Taste im Hintergrund und vergleicht das Spielbild vorher und nachher (KeyTest)
Frame(4, 92, 482, 976, 146, "TASTEN-TEST IM HINTERGRUND")
Lbl(4, 104, 520, 50, "Taste")
edTestKey := Edt(4, 158, 521, 60, "", true)
Btn(4, 224, 518, 100, 28, "Wählen", ChooseTestKey)
btnKeyTest := Btn(4, 332, 518, 196, 28, "⌨  Taste testen", KeyTest)
Lbl(4, 548, 516, 508, "Schickt die Taste im Hintergrund an das Spiel der gewählten Instanz", CMUTED, 18)
Lbl(4, 548, 534, 508, "und vergleicht das Spielbild vorher und nachher.", CMUTED, 18)
Lbl(4, 104, 558, 952, "Am besten eine Taste, die im Spiel ein Fenster öffnet (z. B. Inventar). Sie wird zweimal gedrückt, damit es wieder zugeht.", CMUTED, 20)
lbKeyTest := Lbl(4, 104, 588, 952, "Noch nicht getestet.", CMUTED, 26)
ktBusy := false, ktStop := false, ktVar := ""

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
for hd in [[26, "#", 20], [48, "Taste", 124], [176, "Delay nach", 78], [258, "Einh.", 58], [320, "Halten (ms)", 84], [408, "∞", 22]]
    Lbl(5, hd[1], 134, hd[3], hd[2], CMUTED, 18)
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
for hd in [[692, "#", 20], [714, "Setzen", 78], [798, "X", 54], [858, "Y", 54], [918, "Delay", 60], [984, "Einh.", 54], [1044, "Anz.", 38], [1084, "Klick", 52]]
    Lbl(5, hd[1], 162, hd[3], hd[2], CMUTED, 18)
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

icErwB64 := "
(Join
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
)"
icErw := A_Temp "\Vendetta_ic_erw.png"
try WriteB64File(icErwB64, icErw)

; ============================================================================
; Seite 9: ÜBERSICHT (was läuft gerade)
; ============================================================================
; Karte mit Rahmen; die Fläche selbst ist anklickbar
OvCard(x, y, w, h, cb := "") {
    f := Reg(9, g.Add("Text", Format("x{} y{} w{} h{} Background{}", x, y, w, h, CBORD)))
    c := Btn(9, x + 1, y + 1, w - 2, h - 2, "", IsObject(cb) ? cb : (*) => 0, CPANEL)
    hotMap.Delete(c.Hwnd)                 ; sonst übermalt das Aufleuchten die Beschriftung
    return [f, c]
}

; --- Erweckung
OvCard(12, 100, 1136, 132, (*) => ShowPage(10))
if FileExist(icErw) {
    ovPic := Reg(9, g.Add("Picture", "x30 y118 w64 h64", icErw))
    ovPic.OnEvent("Click", (*) => ShowPage(10))
}
ovErwT := Lbl(9, 112, 110, 440, "Erweckung", "FFFFFF", 26, CPANEL)
ovErwT.SetFont("s12 bold")
ovErwR := Lbl(9, 560, 110, 410, "", CKEYTXT, 26, CPANEL)
ovErwR.Opt("+Right")
ovErwP := Reg(9, g.Add("Progress", Format("x112 y142 w858 h8 c{} Background{} Range0-1000", CACC, CBG), 0))
ovErwB := Lbl(9, 112, 156, 858, "", CTXT, 22, CPANEL)
ovErwG := Lbl(9, 112, 178, 858, "", CMUTED, 22, CPANEL)
ovErwS := Lbl(9, 112, 200, 858, "", CMUTED, 22, CPANEL)
btnOvErw := Btn(9, 988, 116, 144, 44, "▶  Starten", OvErwGo, CACC, "04262C")
btnOvErw.SetFont("s11 bold")
Btn(9, 988, 170, 144, 32, "Öffnen  ▸", (*) => ShowPage(10))

; --- Instanzen und Clicker
Lbl(9, 14, 242, 240, "INSTANZEN UND CLICKER", CMUTED, 20).SetFont("s9 bold")
lbHome := Lbl(9, 300, 242, 846, "", CMUTED, 20)
lbHome.Opt("+Right")
lbHome.SetFont("s9")
ovCells := []
Loop 6 {
    i := A_Index
    cx := 12 + Mod(i - 1, 3) * 383
    cy := 266 + ((i - 1) // 3) * 84
    o := {all: OvCard(cx, cy, 370, 74, OvOpen.Bind(i))}
    o.dot := Lbl(9, cx + 14, cy + 10, 18, "●", COFF, 24, CPANEL)
    o.t := Lbl(9, cx + 34, cy + 10, 258, "", "FFFFFF", 24, CPANEL)
    o.t.SetFont("s10 bold")
    o.s := Lbl(9, cx + 34, cy + 38, 258, "", CMUTED, 22, CPANEL)
    o.go := Btn(9, cx + 308, cy + 18, 48, 38, "▶", OvGo.Bind(i))
    o.all.Push(o.dot, o.t, o.s, o.go)
    for c in o.all
        c.ovN := i
    ovCells.Push(o)
}

; --- die ersten Tasten der gewählten Instanz (dieselben wie auf „Tasten & Klicks“)
OvCard(12, 440, 1136, 232)
ovKeyT := Lbl(9, 28, 448, 300, "Tasten", "FFFFFF", 26, CPANEL)
ovKeyT.SetFont("s10 bold")
btnOvSeq := Btn(9, 340, 448, 230, 26, "☐ der Reihe nach (1→…→12)", SeqToggle)
Btn(9, 988, 448, 144, 26, "Alle Tasten  ▸", (*) => ShowPage(5))
g.SetFont("s9 c" CTXT)
for hd in [[60, "Taste", 300], [424, "Pause danach", 240], [776, "Halten (ms)", 240]]
    Lbl(9, hd[1], 478, hd[3], hd[2], CMUTED, 18, CPANEL)
g.SetFont("s10 c" CTXT)
ovKeys := []
Loop 5 {
    i := A_Index
    cy := 498 + (i - 1) * 34
    Lbl(9, 30, cy, 24, i, CMUTED, 26, CPANEL)
    o := {key: Edt(9, 60, cy, 350, "", false, false), delay: Edt(9, 424, cy, 260, "", false, false), hold: Edt(9, 776, cy, 356, "", false, false)}
    o.unit := Btn(9, 690, cy, 72, 25, "ms", UnitToggle.Bind(i))
    for f, cue in Map("key", "Taste, z. B. F5", "delay", "Pause", "hold", "leer = kurz antippen") {
        o.%f%.OnEvent("Change", OvKeyChange.Bind(i, f))
        DllCall("SendMessageW", "ptr", o.%f%.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", cue)      ; grauer Hinweis im leeren Feld
    }
    ovKeys.Push(o)
}

; ============================================================================
; Seite 10: RAPPELZ ERWECKUNG (Logik steckt in RappelzErweckung_Lib.ahk)
; ============================================================================
pages.Push([])
Frame(10, 12, 96, 560, 236, "ABLAUF")
Lbl(10, 28, 126, 528, "Ein Schritt pro Zeile:", CMUTED, 20)
Lbl(10, 28, 146, 528, "drag VON NACH · click P · rclick P · dclick P · hover P · key TASTE · wait MS", CMUTED, 20)
edErwSteps := Reg(10, g.Add("Edit", Format("x28 y172 w528 h84 Multi WantReturn -Wrap VScroll -E0x200 c{} Background{}", CTXT, CROW)))
DarkCtl(edErwSteps, "DarkMode_Explorer")
Btn(10, 28, 262, 170, 28, "💾  Speichern", (*) => ErwSave())
Btn(10, 206, 262, 170, 28, "↺  Neu laden", ErwLoadUI)
Btn(10, 384, 262, 172, 28, "⚙  .ini öffnen", (*) => Erweckung.OpenSettings())
Btn(10, 28, 296, 528, 28, "📋  Vorlage: Enhance-Fenster (Enhance klicken + Tooltip lesen)", ErwTemplate)

Frame(10, 12, 344, 560, 328, "LOG")
Btn(10, 382, 352, 84, 24, "Kopieren", ErwLogCopy)
Btn(10, 472, 352, 84, 24, "Leeren", ErwLogClear, , CREDTXT)
edErwLog := Reg(10, g.Add("Edit", Format("x28 y384 w528 h276 Multi ReadOnly VScroll -E0x200 c{} Background{}", CTXT, CROW)))
edErwLog.SetFont("s9")
DarkCtl(edErwLog, "DarkMode_Explorer")
DllCall("SendMessage", "ptr", edErwLog.Hwnd, "uint", 0xC5, "ptr", 0x7FFFFFFE, "ptr", 0)      ; keine Längenbegrenzung

Frame(10, 588, 96, 560, 296)
Lbl(10, 602, 101, 90, "ZIELWERTE", "FFFFFF", 22).SetFont("s10 bold")
Choice(10, "erwart", ["Erweckung", "Identifikation", "Waffe (Lv 195)"], 700, 100, 141, 24, "Identifikation", 4)
groups["erwart"][1].OnEvent("Click", (*) => ErwArtSwitch("Awakened"))
groups["erwart"][2].OnEvent("Click", (*) => ErwArtSwitch("Identification"))
groups["erwart"][3].OnEvent("Click", (*) => ErwArtSwitch("Waffe"))
erwArt := "Identification"
lbErwHint := Lbl(10, 604, 126, 452, "", CMUTED, 20)
btnErwView := Btn(10, 1056, 125, 76, 21, "✎ Text", ErwViewToggle, CPANEL2, CMUTED)
btnErwStat := Btn(10, 604, 150, 226, 28, "", ErwStatMenu, CFIELD)
btnErwStat.Opt("+Left")
Link(btnErwStat, Btn(10, 830, 150, 18, 28, "▾", ErwStatMenu, CFIELD, CMUTED))
erwBuild := [btnErwStat, btnErwStat.mate, Lbl(10, 854, 150, 28, "Min", CMUTED, 28)]      ; Baukasten, im Waffen-Modus versteckt
edErwVal := Edt(10, 882, 153, 46, "")
erwBuild.Push(Lbl(10, 936, 150, 30, "Max", CMUTED, 28))
edErwHi := Edt(10, 966, 153, 46, "")
erwBuild.Push(edErwVal, edErwHi, Btn(10, 1020, 150, 112, 28, "＋ Hinzufügen", ErwAddTarget))
btnErwWf := Btn(10, 604, 150, 528, 28, "", WfOpen, CSEL)          ; nur im Waffen-Modus
erwWf := "", wfBusy := false
erwText := false, erwRows := []
lvErw := Reg(10, g.Add("ListView", Format("x604 y184 w528 h96 -Multi -Hdr -E0x200 +LV0x10000 Background{} c{}", CROW, CTXT), ["Stat", "Bereich", "Chance"]))
lvErw.ModifyCol(1, 320), lvErw.ModifyCol(2, 96), lvErw.ModifyCol(3, "88 Right")
DarkCtl(lvErw, "DarkMode_Explorer")
lvErw.OnEvent("Click", ErwRowClick)
lvErw.OnEvent("ContextMenu", ErwRowMenu)
lvErw.OnNotify(-12, ErwRowDraw)
lvErw.OnNotify(-155, ErwRowKey)
edErwTargets := Reg(10, g.Add("Edit", Format("x604 y184 w528 h96 Multi WantReturn -Wrap VScroll -E0x200 c{} Background{}", CTXT, CROW)))
DarkCtl(edErwTargets, "DarkMode_Explorer")
Btn(10, 604, 285, 92, 28, "✎ Ändern", ErwChangeTarget)
Btn(10, 702, 285, 104, 28, "✖ Entfernen", ErwRemoveRow, , CREDTXT)
Btn(10, 812, 285, 112, 28, "↶ Rückgängig", ErwUndoClick)
Btn(10, 930, 285, 70, 28, "Leeren", ErwClearTargets, , CREDTXT)
btnErwRg := Btn(10, 1006, 285, 126, 28, "☰ Min/Max", ErwRanges)
erwRg := "", erwHl := "", erwHlKey := "", erwRgKey := "", erwHlType := 1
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

Frame(10, 588, 404, 560, 268)
Lbl(10, 602, 409, 90, "STEUERUNG", "FFFFFF", 22).SetFont("s10 bold")
btnErwCh := Btn(10, 700, 408, 414, 26, "", ErwChances, CFIELD)
btnErwCh.Opt("+Left")
btnErwCh.SetFont("s9")
Link(btnErwCh, Btn(10, 1114, 408, 18, 26, "▸", ErwChances, CFIELD, CMUTED))
erwChScan := true, erwChMid := 0, erwChRes := "", erwChWin := "", erwRunNo := 0, erwChCol := Map(), footKey := "F10"
Btn(10, 604, 440, 170, 34, "⌖  Kalibrieren", ErwAction.Bind("cal"))
Btn(10, 783, 440, 170, 34, "✓  Punkt übernehmen", (*) => Erweckung.CalTake())
Toggle(10, "erwbox", "Lesebereich", 962, 440, 170, 34)
tg["erwbox"].OnEvent("Click", (*) => ErwBox.Switch(sel["erwbox"]))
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
    Link(r["win"], a1), Link(r["keys"], a2), Link(r["pts"], a3), Link(r["mac"], a4)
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
lbPresets := g.Add("ListView", Format("x26 y546 w1108 h80 -Multi -Hdr -E0x200 +LV0x10000 Background{} c{}", CROW, CTXT), ["Preset"])
lbPresets.SetFont("s10")
lbPresets.ModifyCol(1, 1080)
lbPresets.OnNotify(-12, LvDraw)
DarkCtl(lbPresets, "DarkMode_Explorer")
lbPresets.OnEvent("DoubleClick", ProfileLoadSel)
g.SetFont("s10 c" CTXT)
pb1 := Btn(0, 26, 634, 112, 30, "📂  Laden", ProfileLoadSel)
pb2 := Btn(0, 144, 634, 124, 30, "💾  Speichern", ProfileSave)
pb3 := Btn(0, 274, 634, 96, 30, "＋  Neu", ProfileSaveAs)
pb4 := Btn(0, 376, 634, 138, 30, "✎  Umbenennen", ProfileRename)
pb5 := Btn(0, 520, 634, 112, 30, "🗑  Löschen", ProfileDelete, CRUNBG, CREDTXT)

; --- Offene Fenster (nur auf INSTANZEN, an derselben Stelle wie die Presets) ---
owBox := g.Add("Text", Format("x12 y514 w1136 h160 Background{}", CBORD))
owIn := g.Add("Text", Format("x14 y516 w1132 h156 Background{}", CBG))
lbOw := Lbl(0, 26, 522, 150, "OFFENE FENSTER", CMUTED, 20)
lbOw.SetFont("s9 bold")
lbOwInfo := Lbl(0, 180, 522, 560, "", CMUTED, 20)
lbOwInfo.SetFont("s8")
g.SetFont("s9 c" CTXT)
lvOw := g.Add("ListView", Format("x26 y546 w964 h118 -Multi -Hdr -E0x200 +LV0x10000 Background{} c{}", CROW, CTXT), ["Titel", "Programm", "Instanz", "Stand", "PID"])
lvOw.ModifyCol(1, 480), lvOw.ModifyCol(2, 190), lvOw.ModifyCol(3, 130), lvOw.ModifyCol(4, 76), lvOw.ModifyCol(5, "60 Right")
lvOw.OnNotify(-12, LvDraw)
lvOw.OnEvent("ContextMenu", OwMenu)
lvOw.OnEvent("DoubleClick", (c, row) => row ? OwRename() : 0)
DarkCtl(lvOw, "DarkMode_Explorer")
ob1 := Btn(0, 998, 546, 136, 27, "✎  Titel ändern", OwRename)
ob2 := Btn(0, 998, 576, 136, 27, "↻  Aktualisieren", OwRefresh)
ob3 := Btn(0, 998, 606, 136, 27, "✖  Beenden", OwKill, CRUNBG, CREDTXT)
ob4 := Toggle(0, "owall", "Alle zeigen", 998, 636, 136, 27)
ob4.OnEvent("Click", OwRefresh)
g.SetFont("s10 c" CTXT)
owCtrls := [owBox, owIn, lbOw, lbOwInfo, lvOw, ob1, ob2, ob3, ob4]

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
bottomCtrls := [owBox, owIn, lbOw, lbOwInfo, lvOw, ob1, ob2, ob3, ob4, profBox, profIn, lbProf, lbProfHint, lbPresets, pb1, pb2, pb3, pb4, pb5, sepLine, lbStatus, lbMs, lbCps, lbCount, lbKeys, btnClick, btnStop]

; ============================================================================
; Alles rechts neben die Seitenleiste rücken. Die Koordinaten oben gelten für den Inhalt allein (x ab 12, y ab 52).
; ============================================================================
for hw, c in g {
    if c.HasOwnProp("side")
        continue
    c.GetPos(&cx, &cy)
    c.Move(cx + SBW, cy - HDY)
}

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
; Erweckung: roter Schein (5 bis 8) und links türkis/rechts rot (9 bis 12), entstehen beim ersten Gebrauch (MiniTint)
loop 8
    facePaths.Push(A_Temp "\Vendetta_mini_t1_" (A_Index + 4) ".png")
mini := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000", "VendettaMini")   ; WS_EX_LAYERED: weiche Transparenz
mini.MarginX := 0
mini.MarginY := 0
MINIW := 104
DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")   ; GDI+ dauerhaft geladen lassen
MINIH := 128
mini.OnEvent("ContextMenu", MiniMenu)
OnMessage(0x201, MiniDown)
OnMessage(0x201, ErwBox.Down.Bind(ErwBox))     ; Lesebereich: ziehen / ✕
OnMessage(0x20, ErwBox.Cursor.Bind(ErwBox))    ; Lesebereich: Mauszeiger an Rand und Ecken
OnMessage(0x200, UiHover)
UiTips()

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
ShowMainSmooth("w1316 h716")
; falls Windows das Fenster maximiert startet (z. B. Verknuepfung "Maximiert"): auf Normalgroesse zuruecksetzen
try {
    if WinGetMinMax("ahk_id " g.Hwnd) != 0
        WinRestore("ahk_id " g.Hwnd)
}
g.Show("w1316 h716")
DarkTitle(g.Hwnd)          ; nach dem Anzeigen nochmal (Titelleiste ohne Icon/Text)
Relayout()
DllCall("SendMessage", "Ptr", g.Hwnd, "UInt", 0x127, "Ptr", 0x30001, "Ptr", 0)   ; Fokusrahmen aus

SetTimer(UpdateInfo, 100)
SetTimer(CpsTick, 1000)
SetTimer(AutoTick, 2500)
SetTimer(OwTick, 1500)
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
    c.bg := bg
    hotMap[c.Hwnd] := c
    return Reg(page, c)
}

Edt(page, x, y, w, val, ro := false, center := true) {
    opt := Format("x{} y{} w{} -E0x200 +Border c{} Background{}", x, y, w, CTXT, CEDIT)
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
    c.bg := bg
    c.Opt("+Background" (hotNow = c.Hwnd && hotMap.Has(c.Hwnd) ? Lighter(bg) : bg))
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
    for b in navBtns {
        on := (b.pg = n)
        for x in [b, b.ic] {
            x.bg := on ? CSIDEON : CSIDE
            x.Opt("+Background" (hotNow = x.Hwnd || hotNow = x.mate.Hwnd ? Lighter(x.bg) : x.bg))
            x.SetFont("c" (on ? "FFFFFF" : CKEYTXT))
        }
        b.line.Opt("+Background" (on ? CACC : CSIDE))
    }
    if IsSet(lbTitle) && IsObject(lbTitle)
        SetTxt(lbTitle, Map(9, "Was läuft gerade", 5, "Tasten && Klicks", 2, "Makro", 3, "Clicker", 10, "Rappelz Erweckung", 8, "Instanzen", 4, "Einstellungen")[n])
    if IsSet(lbEditing) && IsObject(lbEditing)
        lbEditing.Visible := n != 10                      ; die Erweckung kennt keine Instanzen
    if IsSet(btnBgWin) && IsObject(btnBgWin)
        btnBg.Visible := btnBgWin.Visible := n != 10      ; die Erweckung hat ihren eigenen Schalter
    if IsSet(profCtrls) && IsObject(profCtrls)
        for c in profCtrls
            c.Visible := (n = 2 || n = 3)      ; Preset-Liste nur bei Makro und Clicker
    if IsSet(owCtrls) && IsObject(owCtrls)
        for c in owCtrls
            c.Visible := (n = 8)      ; offene Fenster nur bei INSTANZEN
    if n = 8
        try MultiRefresh()
    if n = 8
        try OwRefresh()
    ErwAutoSave()          ; noch nicht gespeicherte Eingaben der Erweckung sichern
    if n = 10 || n = 9
        try ErwLoadUI()
    if n = 9 && IsSet(ovCells)
        try OvKeysLoad(), OvUpdate()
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
    global fixOrg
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
            BgBindUnder(SelSlot(), win)
            edPos.Value := x "," y
            fixOrg := edPos.Value "|" BgIn.Org(BgIn.Alive(SelSlot()) ? SelSlot().hwnd : win)
            SetInfo("Feste Position gesetzt: " x ", " y)
        }
    } else
        SetInfo("Keine Position gewählt")
    SetColor(btnPickPos, CPANEL2)
    busy := false
}

CapturePos(*) {
    global fixOrg
    MouseGetPos &x, &y, &win
    fc := ""
    try fc := g.FocusedCtrl
    if fc = edPos || (fc != edDetail && sel["cpos"] = "Feste Position") {
        edPos.Value := x "," y
        fixOrg := edPos.Value "|" BgIn.Org(BgIn.Alive(SelSlot()) ? SelSlot().hwnd : win)
    } else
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
    ErwBox.Pass(Erweckung.Running)      ; Lesebereich lässt während eines Laufs Klicks durch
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
        SetTxt(lbRec, "  ►  " (sl.note != "" ? "WARTET: " sl.note : "MAKRO LÄUFT  ·" runTxt))
    else {
        total := 0
        for sp in steps
            total += sp["delay"]
        SetTxt(lbRec, "  " sl.name (BgMode() ? "  ·  Hintergrund: " (BgName(sl) = "" ? "kein Fenster" : ShortText(BgName(sl), 18)) : "") "  ·  Preset: " pre "  ·  " steps.Length " Schritte  ·  " Round(total / 1000, 1) " s")
    }

    if recording
        FootTxt(lbMs, "  " Round(QPC() - lastEvT) " ms seit letzter Aktion")
    else if sl.running
        FootTxt(lbMs, "  Schritt " sl.curStep "/" sl.steps.Length "  ·  " sl.curDelay " ms")
    else
        FootTxt(lbMs, curPage = 3 ? "  Intervall: " Round(IntervalMs(), 1) " ms" : "")
    FootTxt(lbCps, curPage = 3 || clicking ? "  CPS: " cps : "")
    FootTxt(lbKeys, "Clicker: " edClickKey.Value "  ·  Makro: " edRunKey.Value "  ·  Aufnahme: " edRecKey.Value "  ·  Not-Aus: " edNotKey.Value)
    BgUi()
    if curPage = 10
        FootErw()
    FootTxt(lbCount, "Klicks: " totalClicks "   ·   Tasten: " totalKeys)
    macroTxt := runN ? runN "x AN" : "aus"
    winTxt := "alle"
    if boundN
        winTxt := boundN "x " sel["inmode"]
    SetTxt(lbBig, Round(IntervalMs(), 1) " ms   ·   " cps " CPS")
    OvUpdate()
    SetTxt(lbHome, slots.Length " Instanzen  ·  " runN " laufen  ·  " boundN " Fenster gebunden  ·  Preset: " (curProfile = "" ? "—" : curProfile) "   ")
    SetTxt(btnClick, curPage = 10 ? (Erweckung.Running ? "■  ERWECKUNG" : "▶  ERWECKEN") : curPage = 5 ? "▶  START" : curPage = 2 ? "START MAKRO" : curPage = 3 ? (clicking ? "■  CLICKER" : "▶  CLICKER") : "START ALLE")
    SetTxt(btnClk, clicking ? "■  Clicker stoppen" : "▶  Clicker starten")
    if mRows.Length
        MultiUpdate()
    ; Mini-Icon: weiss = aus, tuerkiser Schein = Makro/Clicker/Aufnahme laeuft, roter Schein = Erweckung laeuft,
    ; links tuerkis/rechts rot = beides; blaues Auge = Instanz 2, gelbes Auge = Instanz 3
    mst := 0, mac := anyRun || clicking || recording, erw := Erweckung.Running
    if mac || erw {
        blueOn := (slots.Length >= 2 && slots[2].running) || (clicking && curSlot = 2)
        yellowOn := (slots.Length >= 3 && slots[3].running) || (clicking && curSlot = 3)
        mst := (mac && erw ? 9 : erw ? 5 : 1) + (blueOn ? 1 : 0) + (yellowOn ? 2 : 0)
    }
    if IsObject(mini) && mst != miniSt {
        miniSt := mst
        SetMiniImage(mst)
    }
}

; Statuszeile unten: auf der Erweckungsseite gilt FootErw
FootTxt(c, txt) {
    if curPage != 10
        SetTxt(c, txt)
}

; unten auf der Erweckungsseite: was dort zählt, statt Klicks und Tempo
FootErw() {
    SetTxt(lbCount, Erweckung.Running ? "Wurf " Max(erwRunNo, 1) : "Erweckung bereit")
    SetTxt(lbMs, "")
    SetTxt(lbCps, "")
    SetTxt(lbKeys, "Start/Stopp: " footKey "  ·  Not-Aus: " edNotKey.Value)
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
    if curPage = 3 {
        ClickerBtnToggle()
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
    global ktStop := true          ; bricht auch einen laufenden Tasten-Test ab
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
    if !IsSet(slots)          ; beendet vor dem Aufbau (z. B. Neustart als Administrator): nichts aufzuräumen
        return
    for sl in slots
        try {
            ReleaseAll(sl)                                   ; nichts im Spiel gedrückt zurücklassen
            if sl.bg
                BgIn.Rest(sl)
        }
    try OwShowAll()                                          ; versteckte Fenster nicht zurücklassen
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
    global bgWhy
    bgWhy := ""
    if ktBusy {
        bgWhy := "Erst den Tasten-Test abwarten (oder abbrechen)"
        return 0
    }
    if sl.tasks > 0
        return 0
    n := TaskCount(sl, mode)
    if !n
        return 0
    if BgMode() && (bgWhy := BgReady(sl)) != ""
        return 0
    sl.bg := BgMode()
    sl.hold := ""
    sl.note := ""
    sl.others := ""
    sl.running := true
    if (mode = "all" || mode = "macro") && sl.steps.Length > 0 {
        sl.tasks++
        Takt.Add(MacroJob(sl))
    }
    if (mode = "all" || mode = "keys" || mode = "kp") && sl.seqOn && SeqHasKeys(sl) {
        sl.tasks++
        Takt.Add(SeqJob(sl))
    }
    if (mode = "all" || mode = "keys" || mode = "kp") && sl.sglOn && sl.sglKey != "" {
        sl.tasks++
        Takt.Add(SingleJob(sl))
    }
    if (mode = "all" || mode = "points" || mode = "kp") && sl.ptOn && PtsHaveData(sl) {
        sl.tasks++
        Takt.Add(PointJob(sl))
    }
    return n
}

StartSlots(mode) {
    if recording || clicking
        return
    first := !AnyRunning()
    started := 0
    why := ""
    for sl in slots {
        if !sl.active || sl.running
            continue
        if LaunchTasks(sl, mode)
            started++
        else if bgWhy != ""
            why := bgWhy
    }
    if !started {
        BgWarn(why = "" ? "Nichts zu starten (Instanz AN + Makro, Tasten-Reihe oder Einzeltaste nötig)" : why, why != "")
        return
    }
    if first {
        StartTypePoll()
        ArmStop()
        SetColor(btnRun, CRUNBG, CREDTXT)
        ToMini()
    }
    suffix := started > 1 ? "en" : ""
    SetInfo(why = "" ? "Läuft " (BgMode() ? "im Hintergrund " : "") "(" started " Instanz" suffix ") - Stop mit " edRunKey.Value : why)
}

TaskDone(sl) {
    sl.tasks--
    if sl.tasks > 0
        return
    sl.tasks := 0
    sl.running := false
    ReleaseAll(sl)
    sl.hold := ""
    sl.note := ""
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
        BgWarn(bgWhy = "" ? sl.name ": nichts zu starten (Makro, Tasten-Reihe oder Einzeltaste)" : bgWhy, bgWhy != "")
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

; Meldung auch dann zeigen, wenn Vendetta gerade nur als Icon zu sehen ist
BgWarn(txt, loud) {
    SetInfo(txt)
    if loud && !WinActive("ahk_id " g.Hwnd)
        TrayTip(txt, "Vendetta", "Icon!")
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
    if clicking || recording || AnyRunning() || ktBusy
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

    sl.bg := BgMode()
    sl.hold := ""
    sl.note := ""
    sl.others := ""
    if sl.bg {
        StartClickerBg(sl, act, key, btn, fixed, px, py)
        return
    }
    if !fixed && SwapOn(sl) {
        MouseGetPos &px, &py   ; Klickposition beim Start merken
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

; Clicker im Hintergrund: läuft als Aufgabe im gemeinsamen Takt, die Stelle gilt im Spielfenster
StartClickerBg(sl, act, key, btn, fixed, px, py) {
    global clicking
    if (why := BgReady(sl)) != "" {
        BgWarn(why, true)
        return
    }
    cx := 0
    cy := 0
    if act = "Maus" {
        if DllCall("IsIconic", "ptr", sl.hwnd) {
            BgWarn("Spiel ist minimiert – bitte wiederherstellen (darf verdeckt sein)", true)
            return
        }
        if fixed {
            p := StrSplit(fixOrg, "|")
            BgIn.ToClient(sl, px, py, p.Length >= 2 && p[1] = edPos.Value ? p[2] : "", &cx, &cy)
        } else {
            BgIn.RealMouse(&px, &py)
            if BgIn.RootAt(px, py) != sl.hwnd {
                BgWarn("Zeige mit der Maus auf die Stelle im Spiel und drücke " edClickKey.Value " – oder nimm „Feste Position“", true)
                return
            }
            BgIn.ToClient(sl, px, py, "", &cx, &cy)
        }
        if !BgIn.Inside(sl, cx, cy) {
            BgWarn("Die Position liegt nicht im Spielfenster – bitte mit ⌖ neu setzen", true)
            return
        }
    }
    j := ClickJob(sl)
    j.act := act
    j.keyName := key
    j.btn := btn
    j.pos := {x: cx, y: cy, client: true}
    clicking := true
    StartTypePoll()
    ArmStop()
    ToMini()
    SetInfo("Clicker läuft im Hintergrund - Stop mit " edClickKey.Value)
    SetColor(btnClick, CSEL)
    Takt.Add(j)
}

; ============================================================================
; Makro: Schrittliste
; ============================================================================
ReadForm() {
    return Map(
        "type", stepType,
        "detail", Trim(edDetail.Value),
        "hold", Num(edHold.Value, 50),
        "delay", Num(edDelay.Value, 300),
        "org", StepOrg(edDetail.Value)
    )
}

; Lage des Spielfensters zu einer Position: so stimmt sie auch noch, wenn das Fenster später woanders steht
StepOrg(detail) {
    return RegExMatch(detail, "-?\d+\s*,\s*-?\d+") ? BgIn.Org(SelSlot().hwnd) : ""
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
    st := ReadForm()
    if st["detail"] = steps[r]["detail"] && steps[r].Has("org")
        st["org"] := steps[r]["org"]
    steps[r] := st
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

ReleaseAll(sl) {
    if sl.bg {
        if BgIn.Alive(sl) {
            for k in sl.held
                BgIn.Key(sl, k, "up")
            w := BgIn.Of(sl.hwnd)
            for b in sl.heldM
                BgIn.Button(sl, b, false, w.x, w.y)
        }
        sl.held.Clear()
        sl.heldM.Clear()
        return
    }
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
    steps.Push(Map("type", typ, "detail", detail, "hold", 0, "delay", 0, "org", InStr(detail, ",") ? RecOrg() : ""))
    recLast := steps.Length
    recCount++
    lv.Add(, recLast, typ, detail, 0, 0)
    lv.Modify(recLast, "Vis")
}

; Lage des Fensters, in dem gerade aufgenommen wird
RecOrg() {
    h := SelSlot().hwnd
    if !BgIn.Alive(SelSlot()) {
        BgIn.RealMouse(&x, &y)
        h := BgIn.RootAt(x, y)
    }
    return BgIn.Org(h)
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
    OvKeysLoad()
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
    MouseGetPos &mx, &my, &win
    sl := SelSlot()
    BgBindUnder(sl, win)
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
            } else if sl.note != "" {
                st := "p"
                txt := "Wartet"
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
    BindWin(slots[i], (idx > 1 && idx <= winList.Length) ? winList[idx] : 0)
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
    if cy < 56 || cy > 56 + 190 + (visRows - 3) * 44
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
    if !OwApply(hw, nn)
        winAlias[hw] := SubStr(nn, 1, 30)
    RefreshWindows()
}

ResetWindowEntry(idx) {
    if idx < 2 || idx > winList.Length
        return
    hw := winList[idx]
    if winAlias.Has(hw)
        winAlias.Delete(hw)
    if owTitles.Has(hw)
        OwSetText(hw, owTitles.Delete(hw).orig)
    RefreshWindows()
    SaveSession()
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
    BindWin(sl, win, (ctl && ctl != win) ? ctl : win)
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
        BindWin(sl, wins[k])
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
; Tasten-Test (Einstellungen): schickt eine Taste im Hintergrund an das Spiel der gewählten Instanz und vergleicht
; das Spielbild vorher und nachher. Kommt nichts an, werden die anderen Arten probiert (Post/Send, Aktiv halten, Ziel).
; Wartet mit Sleep, deshalb nur, wenn sonst nichts läuft; Starts sind solange gesperrt (ktBusy).
; Die Einstellungen werden nie umgestellt, der Test reicht seine Art über ktVar an BgIn weiter.
; ============================================================================
KtSend() => IsObject(ktVar) ? ktVar.send : sel["msgsend"]
KtTarget() => IsObject(ktVar) ? ktVar.target : sel["msgtarget"]
KtKeep() => IsObject(ktVar) ? ktVar.keep : sel["keepact"]

ChooseTestKey(*) {
    if ktBusy
        return
    ChooseInto(edTestKey)
    SaveSession()
}

KeyTest(*) {
    global ktBusy, ktStop
    if ktBusy {                       ; nochmal klicken = abbrechen
        ktStop := true
        return
    }
    if AnyRunning() || clicking || recording || Erweckung.Running {
        KtShow("Erst alles stoppen, dann testen.", CYELLOW)
        return
    }
    key := Trim(edTestKey.Value)
    if key = "" || !GetKeyVK(key) {
        ChooseInto(edTestKey)
        key := Trim(edTestKey.Value)
        if key = "" || !GetKeyVK(key) {
            KtShow("Erst eine Taste wählen (am besten eine, die im Spiel ein Fenster öffnet).", CYELLOW)
            return
        }
        SaveSession()
    }
    sl := SelSlot()
    if (why := BgReady(sl)) != "" {
        KtShow(why, CYELLOW)
        return
    }
    if DllCall("IsIconic", "ptr", sl.hwnd) {
        KtShow("Das Spiel ist minimiert – bitte wiederherstellen (darf verdeckt sein).", CYELLOW)
        return
    }
    ktBusy := true, ktStop := false
    SetTxt(btnKeyTest, "■  Abbrechen")
    r := ""
    try r := KtRun(sl, key)
    catch as e
        r := {ok: false, stop: false, v: "", msg: "Fehler beim Test: " e.Message, short: "⚠  Fehler beim Test: " e.Message}
    ktBusy := false
    SetTxt(btnKeyTest, "⌨  Taste testen")
    KtShow(r.short, r.ok ? CGREEN : r.stop ? CMUTED : CREDTXT)
    if r.stop
        return
    if r.ok && !KtIsCur(r.v) {
        if MsgBox(r.msg "`n`nDiese Einstellung übernehmen?", "Vendetta – Tasten-Test", "YesNo Iconi") = "Yes" {
            KtApply(r.v)
            KtShow(r.short "  ·  übernommen", CGREEN)
        }
    } else
        MsgBox(r.msg, "Vendetta – Tasten-Test", r.ok ? "Iconi" : "Icon!")
}

KtShow(txt, col := "") {
    SetTxt(lbKeyTest, txt)
    OvCol(lbKeyTest, col = "" ? CTXT : col)
    SetInfo("Tasten-Test: " txt)
}

KtRun(sl, key) {
    vars := KtVariants(sl), lines := [], rough := false, maybe := ""
    loop 3 {                          ; das erste Bild eines Fensters ist manchmal leer
        if IsObject(seen := KtShot(sl.hwnd))
            break
        Sleep 200
    }
    if !IsObject(seen)
        return KtManual(sl, key, vars)
    for i, v in vars {
        if KtAbort()
            return KtStopped()
        KtShow("Teste " i " von " vars.Length ":   " KtName(v) "  …")
        r := KtWith(v, KtTry.Bind(sl, key))
        if r.stop
            return KtStopped()
        if r.lost
            return {ok: false, stop: false, v: "", short: "⚠  Spielbild nicht mehr lesbar",
                msg: "Das Spielbild war plötzlich nicht mehr lesbar (Spiel minimiert oder geschlossen?). Bitte nochmal testen."}
        rough := rough || r.ctl >= 3
        if r.maybe && maybe = ""
            maybe := v
        lines.Push((r.found ? "✓  " : "–   ") KtName(v) ":   " (r.found ? "angekommen" : r.maybe ? "Bild verändert, aber nicht wieder zurück" : "keine Änderung")
            . "   (neu: " KtPct(r.sig / 144) " des Bilds, ohne Taste: " KtPct(r.ctl / 144) (r.back = "" ? "" : ", danach zurück: " KtPct(r.back)) ")")
        if r.found {
            msg := "Die Taste „" key "“ kam im Hintergrund an.`n`nDas Spielbild hat sich nach dem Drücken deutlich verändert (" KtPct(r.sig / 144) " der Fläche)"
                . " und ist beim zweiten Drücken wieder zurückgegangen."
                . "`n`nGeklappt hat:   " KtName(v)
            if !KtIsCur(v)
                msg .= "`nDeine Einstellung:   " KtName(vars[1]) "   (kam nicht an)"
            if !BgMode()
                msg .= "`n`n„Hintergrund“ ist gerade aus. Oben rechts einschalten, dann arbeiten Makro, Clicker und Tasten so."
            return {ok: true, stop: false, v: v, msg: msg KtLines(lines), short: "✓  „" key "“ kam an   ·   " KtName(v)}
        }
    }
    if maybe != "" {
        msg := "Bei " KtName(maybe) " hat sich das Spielbild verändert, ist beim zweiten Drücken aber nicht wieder zurückgegangen."
            . " Ob das die Taste war oder etwas anderes im Spiel, ist deshalb nicht sicher."
            . "`n`nBitte mit einer Taste testen, die ein Fenster auf- und wieder zumacht (z. B. Inventar), und im Spiel still stehen."
        return {ok: false, stop: false, v: "", msg: msg KtLines(lines), short: "⚠  „" key "“: unsicher – Bild verändert, aber nicht wieder zurück"}
    }
    msg := "Bei keiner Art hat sich das Spielbild sichtbar verändert.`n`nMögliche Gründe:"
        . "`n•  Die Taste öffnet im Spiel nichts Sichtbares. Nimm eine, die ein Fenster öffnet (z. B. Inventar)."
        . "`n•  Im Spiel ist gerade ein Chat- oder Eingabefeld offen."
        . "`n•  Das Spiel nimmt im Hintergrund keine Tasten an. Dann bleibt nur „Kurz aktivieren“ (Eingabe-Modus)."
    if rough
        msg .= "`n`nDas Bild war sehr unruhig (Figur oder Kamera hat sich bewegt). Bitte im Spiel still stehen und nochmal testen."
    return {ok: false, stop: false, v: "", msg: msg KtLines(lines), short: "⚠  „" key "“: keine Änderung im Spielbild" (rough ? " (Bild war unruhig)" : "")}
}

; Spielbild nicht lesbar (schwarz/einfarbig): der Nutzer schaut selbst hin
KtManual(sl, key, vars) {
    for i, v in vars {
        if KtAbort()
            return KtStopped()
        KtShow("Teste " i " von " vars.Length ":   " KtName(v) "  – bitte ins Spiel schauen")
        KtWith(v, KtPressRest.Bind(sl, key))
        a := MsgBox("Vendetta kann das Spielbild nicht lesen, bitte selbst hinschauen.`n`nGerade wurde „" key "“ geschickt (" KtName(v) ").`n`nHat sich im Spiel etwas geöffnet?",
            "Vendetta – Tasten-Test", "YesNoCancel Icon?")
        if a = "Cancel" || KtAbort()
            return KtStopped()
        if a = "Yes" {
            KtWith(v, KtPressRest.Bind(sl, key))        ; wieder zu
            msg := "Die Taste „" key "“ kam im Hintergrund an (von dir bestätigt).`n`nGeklappt hat:   " KtName(v)
            if !KtIsCur(v)
                msg .= "`nDeine Einstellung:   " KtName(vars[1])
            return {ok: true, stop: false, v: v, msg: msg, short: "✓  „" key "“ kam an   ·   " KtName(v) "   (selbst geprüft)"}
        }
    }
    return {ok: false, stop: false, v: "", short: "⚠  „" key "“ kam bei keiner Art an",
        msg: "Bei keiner Art hat sich im Spiel etwas getan.`n`nNimm eine Taste, die ein Fenster öffnet (z. B. Inventar). Klappt es dann auch nicht,`nnimmt das Spiel im Hintergrund keine Tasten an – dann bleibt nur „Kurz aktivieren“ (Eingabe-Modus)."}
}

; eine Art testen: vorher zweimal zwei Bilder (Ruhe), Taste, zwei Bilder; kam sie an, nochmal drücken (wieder zu)
KtTry(sl, key) {
    h := sl.hwnd, r := {found: false, maybe: false, sig: 0, ctl: 0, back: "", stop: false, lost: false}
    try {
        a1 := KtShot(h), Sleep(150), a2 := KtShot(h), Sleep(500), a3 := KtShot(h), Sleep(150), a4 := KtShot(h)
        if r.stop := KtAbort()
            return r
        if !(IsObject(a1) && IsObject(a2) && IsObject(a3) && IsObject(a4)) {
            r.lost := true
            return r
        }
        r.ctl := KtNew([a1, a2], a3, a4)
        KtPress(sl, key)
        Sleep(500), c1 := KtShot(h), Sleep(150), c2 := KtShot(h)
        if !(IsObject(c1) && IsObject(c2)) {
            r.lost := true
            return r
        }
        r.sig := KtNew([a3, a4], c1, c2, &idx)
        if r.sig < 2 {                                ; ab und zu liefert Windows ein veraltetes Bild: nochmal zwei nehmen
            Sleep(150), c3 := KtShot(h), Sleep(150), c4 := KtShot(h)
            if IsObject(c3) && IsObject(c4) && (more := KtNew([a3, a4], c3, c4, &idx2)) > r.sig
                r.sig := more, idx := idx2
        }
        if r.sig >= 2 && r.sig >= 2 * r.ctl + 2 {
            KtPress(sl, key), Sleep(600)              ; nochmal: muss wieder zugehen
            loop 2 {                                  ; auch hier kann ein Bild veraltet sein
                if IsObject(d := KtShot(h)) && (bk := KtBack(idx, d, a4)) != "" && (r.back = "" || bk > r.back)
                    r.back := bk
                if r.back != "" && r.back >= 0.5
                    break
                Sleep 250
            }
            ; erst wenn das Bild auch wieder zurückgeht, war es sicher die Taste (und kein Hinweis, der zufällig aufging)
            r.found := r.back != "" && r.back >= 0.5
            r.maybe := !r.found
        }
    } finally {
        BgIn.Rest(sl)
    }
    r.stop := KtAbort()
    return r
}

KtPress(sl, key) {
    if w := BgIn.Wake(sl)
        Sleep w
    BgIn.Key(sl, key, "down")
    Sleep Max(BgIn.HoldMs(), 50)
    BgIn.Key(sl, key, "up")
}

KtPressRest(sl, key) {
    KtPress(sl, key)
    Sleep 150
    BgIn.Rest(sl)
}

KtWith(v, fn) {
    global ktVar := v
    try {
        return fn()
    } finally {
        ktVar := ""
    }
}

; Stichprobe des Spielbilds (128 x 72 Punkte); "" = nicht lesbar (schwarz oder einfarbig)
KtShot(h) {
    static GW := 128, GH := 72
    if !DllCall("IsWindow", "ptr", h) || DllCall("IsIconic", "ptr", h)
        return ""
    WinGetClientPos(, , &cw, &ch, "ahk_id " h)
    if cw < 40 || ch < 40
        return ""
    gr := ErwBg.Grab(h, ErwHg.Kind, [0, 0, cw, ch])
    b := Buffer(GW * GH * 4), cols := Map()
    loop GH {
        y := (ch * (2 * A_Index - 1)) // (2 * GH), row := (A_Index - 1) * GW
        loop GW {
            c := NumGet(gr.bits, (y * cw + (cw * (2 * A_Index - 1)) // (2 * GW)) * 4, "uint") & 0xFFFFFF
            NumPut("uint", c, b, (row + A_Index - 1) * 4)
            if cols.Count < 8
                cols[c] := 1
        }
    }
    ErwBg.Free(gr)
    return cols.Count < 4 ? "" : b
}

KtDiff(a, b) => Abs((a >> 16) - (b >> 16)) + Abs(((a >> 8) & 255) - ((b >> 8) & 255)) + Abs((a & 255) - (b & 255))

; Wie viele der 144 Felder (je 8 x 8 Punkte) sind fast ganz neu: nachher ruhig (c1 = c2) und anders als jedes Bild vorher.
; So sieht ein geöffnetes Fenster im Spiel aus. Bewegtes (Figuren, Wasser) ist nachher nicht ruhig oder nur verstreut
; neu und füllt deshalb kein Feld. idx = die neuen Punkte in diesen Feldern.
KtNew(bef, c1, c2, &idx := "") {
    static GW := 128, GH := 72, CS := 8
    mark := Buffer(GW * GH, 0), idx := []
    loop GW * GH {
        o := (A_Index - 1) * 4, a := NumGet(c1, o, "uint")
        if KtDiff(a, NumGet(c2, o, "uint")) > 24
            continue
        fresh := true
        for b in bef
            if KtDiff(a, NumGet(b, o, "uint")) <= 48 {
                fresh := false
                break
            }
        if fresh
            NumPut("uchar", 1, mark, A_Index - 1)
    }
    cells := 0
    loop GH // CS {
        cy := (A_Index - 1) * CS
        loop GW // CS {
            cx := (A_Index - 1) * CS, n := 0
            loop CS {
                p := (cy + A_Index - 1) * GW + cx
                loop CS
                    n += NumGet(mark, p + A_Index - 1, "uchar")
            }
            if n < CS * CS * 0.7
                continue
            cells++
            loop CS {
                p := (cy + A_Index - 1) * GW + cx
                loop CS
                    if NumGet(mark, p + A_Index - 1, "uchar")
                        idx.Push((p + A_Index - 1) * 4)
            }
        }
    }
    return cells
}

; wie viele der neuen Punkte sind nach dem zweiten Drücken wieder wie vorher
KtBack(idx, d, before) {
    if !idx.Length
        return ""
    n := 0
    for o in idx
        n += KtDiff(NumGet(d, o, "uint"), NumGet(before, o, "uint")) <= 48
    return n / idx.Length
}

; Arten in der Reihenfolge: deine Einstellung, mit Aktiv halten, Post, Send, ohne Aktiv halten, anderes Ziel
KtVariants(sl) {
    two := sl.msgHwnd && sl.msgHwnd != sl.hwnd && DllCall("IsWindow", "ptr", sl.msgHwnd)
    cs := sel["msgsend"], ct := sel["msgtarget"], ck := !!sel["keepact"], other := ct = "Element" ? "Fenster" : "Element"
    list := [[cs, ct, ck], [cs, ct, true], ["Post", ct, true], ["Send", ct, true], ["Post", ct, false]]
    if two
        list.Push(["Post", other, true], ["Send", other, true])
    out := [], seen := Map()
    for v in list {
        k := v[1] "|" (two ? v[2] : "") "|" v[3]
        if !seen.Has(k)
            seen[k] := 1, out.Push({send: v[1], target: v[2], keep: v[3], two: two})
    }
    return out
}

KtName(v) => "Art " v.send "  ·  Aktiv halten " (v.keep ? "an" : "aus") (v.two ? "  ·  Ziel " v.target : "")
KtIsCur(v) => v.send = sel["msgsend"] && v.keep = !!sel["keepact"] && (!v.two || v.target = sel["msgtarget"])
KtPct(p) => StrReplace(Round(p * 100, 1), ".", ",") " %"
KtAbort() => ktStop || AnyRunning() || clicking || recording || Erweckung.Running
KtStopped() => {ok: false, stop: true, v: "", msg: "", short: "Test abgebrochen."}

KtLines(lines) {
    t := "`n`nGetestet:"
    for l in lines
        t .= "`n" l
    return t
}

KtApply(v) {
    ChoiceClick("msgsend", v.send)
    if v.two
        ChoiceClick("msgtarget", v.target)
    SetToggle("keepact", v.keep)
    SaveSession()
}

; ============================================================================
; Eingaben senden (normal / kurz aktivieren) – Hintergrund siehe Klasse BgIn
; ============================================================================
BgMode() {
    return sel["inmode"] = "Hintergrund"
}

; läuft diese Instanz gerade im Hintergrund? (beim Start festgelegt, gilt für den ganzen Lauf)
BgOn(sl) {
    return sl.bg
}

SwapOn(sl) {
    return !BgOn(sl) && sl.hwnd && sel["inmode"] = "Kurz aktivieren" && WinExist("ahk_id " sl.hwnd)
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

; Nur für Normal und Kurz aktivieren. Im Hintergrund wird hier nie etwas gesendet.
KeySend(sl, key, mode) {
    if BgOn(sl)
        return
    spec := mode = "tap" ? "{" key "}" : "{" key " " mode "}"
    Send spec
}

MouseSend(sl, btn, mode, x := "", y := "") {
    if BgOn(sl)
        return
    if x != ""
        MouseMove x, y, 0
    suffix := mode = "down" ? " Down" : mode = "up" ? " Up" : ""
    Click btn suffix
}

TargetHwnd(sl) {
    if KtTarget() = "Element" && sl.msgHwnd && sl.msgHwnd != sl.hwnd && DllCall("IsWindow", "Ptr", sl.msgHwnd)
        return sl.msgHwnd
    return sl.hwnd
}

; ============================================================================
; Hintergrund: Eingaben nur als Fensternachrichten. Die echte Maus und Tastatur werden nie benutzt.
; Wie bei der Erweckung: erst hinfahren, warten, dann klicken; Koordinaten gelten im Fenster.
; ============================================================================
class BgIn {
    static Wins := Map()
    static GAP := 35                ; so lange bleibt eine Taste mindestens oben (ein Bild bei 30 Bildern/s)
    static KeyCache := Map()

    ; Zustand je Fenster: gedachte Maus, wer gerade klickt, gedrückte Tasten
    static Of(h) {
        if !this.Wins.Has(h)
            this.Wins[h] := {x: -1, y: -1, t: 0, owner: 0, mask: 0, tDown: 0, tUp: 0, woken: false,
                             kDown: Map(), kUp: Map(), last: "", tRep: 0, alt: false}
        return this.Wins[h]
    }

    static HoldMs() => Max(Num(edBgDelay.Value, 50), 10)

    ; überschreibbar für Tests
    static Front() => DllCall("GetForegroundWindow", "ptr")
    static RealMouse(&x, &y) {
        pt := Buffer(8, 0)
        DllCall("GetCursorPos", "ptr", pt)
        x := NumGet(pt, 0, "int"), y := NumGet(pt, 4, "int")
    }
    static RootAt(x, y) {
        h := DllCall("WindowFromPoint", "int64", (y << 32) | (x & 0xFFFFFFFF), "ptr")
        return h ? DllCall("GetAncestor", "ptr", h, "uint", 2, "ptr") : 0
    }

    static Alive(sl) => sl.hwnd && DllCall("IsWindow", "ptr", sl.hwnd)
    static Hung(sl) => DllCall("IsHungAppWindow", "ptr", sl.hwnd)

    static Origin(h, &ox, &oy) {
        pt := Buffer(8, 0)
        DllCall("ClientToScreen", "ptr", h, "ptr", pt)
        ox := NumGet(pt, 0, "int"), oy := NumGet(pt, 4, "int")
    }

    ; Lage der Innenfläche als Text ("" = nicht bekannt, z. B. minimiert)
    static Org(h) {
        if !h || !DllCall("IsWindow", "ptr", h) || DllCall("IsIconic", "ptr", h)
            return ""
        this.Origin(h, &ox, &oy)
        return ox "," oy
    }

    ; Bildschirmpunkt -> Punkt im Fenster. org = Lage des Fensters, als der Punkt gesetzt wurde.
    static ToClient(sl, x, y, org, &cx, &cy) {
        if org = "" || !ParsePos(org, &ox, &oy)
            this.Origin(sl.hwnd, &ox, &oy)
        cx := x - ox, cy := y - oy
    }

    static Inside(sl, cx, cy) {
        rc := Buffer(16, 0)
        DllCall("GetClientRect", "ptr", sl.hwnd, "ptr", rc)
        return cx >= 0 && cy >= 0 && cx < NumGet(rc, 8, "int") && cy < NumGet(rc, 12, "int")
    }

    ; Warum gerade nicht geklickt werden darf ("" = frei). Tasten betrifft das nicht.
    static MouseBlocked(sl, cx := "", cy := "") {
        if DllCall("IsIconic", "ptr", sl.hwnd)
            return "Spiel ist minimiert – bitte wiederherstellen (darf verdeckt sein)"
        if !sel["mguard"]
            return ""
        this.RealMouse(&x, &y)
        if this.RootAt(x, y) != sl.hwnd
            return ""
        if cx != "" {
            this.Origin(sl.hwnd, &ox, &oy)
            if Abs(x - ox - cx) <= 4 && Abs(y - oy - cy) <= 4        ; Maus steht genau dort: stört nicht
                return ""
        }
        return "Maus ist im Spiel – Klicks gehen weiter, sobald du sie wegnimmst"
    }

    ; ------------------------------------------------------------------ Nachrichten
    static Post(sl, msg, wp, lp) {
        h := TargetHwnd(sl)
        if KtSend() = "Send" {
            res := 0
            ok := DllCall("SendMessageTimeout", "ptr", h, "uint", msg, "ptr", wp, "ptr", lp, "uint", 2, "uint", 500, "uptr*", &res)
        } else
            ok := DllCall("PostMessage", "ptr", h, "uint", msg, "ptr", wp, "ptr", lp)
        if !ok && A_LastError = 5 {
            sl.running := false
            if sl.n = curSlot
                StopClicking()
            SetTimer(() => SetInfo(sl.name ": Windows lässt keine Eingaben in dieses Fenster zu – Vendetta als Administrator starten"), -150)
        }
        return ok
    }

    static LP(sl, cx, cy) {
        h := TargetHwnd(sl)
        if h != sl.hwnd {
            pt := Buffer(8, 0)
            NumPut("int", cx, "int", cy, pt)
            DllCall("MapWindowPoints", "ptr", sl.hwnd, "ptr", h, "ptr", pt, "uint", 1)
            cx := NumGet(pt, 0, "int"), cy := NumGet(pt, 4, "int")
        }
        return ((cy & 0xFFFF) << 16) | (cx & 0xFFFF)
    }

    static Move(sl, cx, cy) {
        w := this.Of(sl.hwnd)
        w.x := cx, w.y := cy, w.t := QPC()
        this.Post(sl, 0x200, w.mask, this.LP(sl, cx, cy))
    }

    static Button(sl, btn, down, cx, cy) {
        w := this.Of(sl.hwnd)
        bit := btn = "Right" ? 2 : btn = "Middle" ? 16 : 1
        msg := (btn = "Right" ? 0x204 : btn = "Middle" ? 0x207 : 0x201) + (down ? 0 : 1)
        w.mask := down ? w.mask | bit : w.mask & ~bit
        w.x := cx, w.y := cy, w.t := QPC()
        if down
            w.tDown := w.t
        else
            w.tUp := w.t
        this.Post(sl, msg, w.mask, this.LP(sl, cx, cy))
    }

    static KeyInfo(key) {
        if this.KeyCache.Has(key)
            return this.KeyCache[key]
        vk := GetKeyVK(key), sc := GetKeySC(key)
        ext := (sc & 0x100) && vk != 0xA1 ? 1 : 0
        gen := (vk = 0xA0 || vk = 0xA1) ? 0x10 : (vk = 0xA2 || vk = 0xA3) ? 0x11 : (vk = 0xA4 || vk = 0xA5) ? 0x12 : vk
        return this.KeyCache[key] := {vk: gen, lp: 1 | ((sc & 0xFF) << 16) | (ext << 24), ch: StrLen(key) = 1 ? key : key = "Space" ? " " : ""}
    }

    static Key(sl, key, mode) {
        k := this.KeyInfo(key), w := this.Of(sl.hwnd)
        if !k.vk
            return
        isAlt := k.vk = 0x12
        sys := isAlt || k.vk = 0x79 || w.alt
        lp := k.lp | ((isAlt ? mode != "up" : w.alt) ? 0x20000000 : 0)
        if mode = "up" {
            if isAlt
                w.alt := false
            w.kUp[key] := QPC()
            if w.kDown.Has(key)
                w.kDown.Delete(key)
            if w.last = key
                w.last := ""
            this.Post(sl, sys ? 0x105 : 0x101, k.vk, lp | 0xC0000000)
            return
        }
        this.Post(sl, sys ? 0x104 : 0x100, k.vk, lp | (mode = "rep" ? 0x40000000 : 0))
        if k.ch != "" && KtSend() = "Send" && !w.alt      ; bei Post erzeugt das Spiel das Zeichen selbst
            this.Post(sl, 0x102, Ord(k.ch), lp)
        if mode = "rep"
            return
        if isAlt
            w.alt := true
        w.kDown[key] := QPC(), w.last := key, w.tRep := QPC() + 500
    }

    ; darf jetzt eine Taste gedrückt werden? 0 = ja, sonst in so vielen ms nochmal fragen
    static KeyReady(sl, key, gap) {
        if this.Hung(sl)
            return 100
        if r := this.Wake(sl)
            return r
        w := this.Of(sl.hwnd)
        rest := w.kUp.Has(key) ? gap - (QPC() - w.kUp[key]) : 0
        return Max(rest, 0)
    }

    ; Viele Spiele nehmen Tasten nur an, wenn sie sich für aktiv halten. Einmal melden genügt – bei jeder
    ; Taste melden (wie früher) lässt im Spiel gehaltene Tasten los.
    static Wake(sl) {
        if !KtKeep()
            return 0
        w := this.Of(sl.hwnd)
        if this.Front() = sl.hwnd {
            w.woken := false
            return 0
        }
        if w.woken
            return 0
        w.woken := true
        for m in [[0x86, 1], [0x06, 1], [0x07, 0]]
            this.Post(sl, m[1], m[2], 0)
        return 60
    }

    ; laufende Pflege: gehaltene Tasten wiederholen (wie eine echte Tastatur) und nach einem Fensterwechsel neu drücken
    static Care(sl, now) {
        if !this.Alive(sl)
            return
        w := this.Of(sl.hwnd)
        if this.Front() = sl.hwnd
            w.woken := false
        else if !w.woken && sl.held.Count && KtKeep() {
            this.Wake(sl)
            for key in sl.held
                this.Key(sl, key, "down")
        }
        if w.last != "" && now >= w.tRep && !this.Hung(sl) {
            w.tRep := now + 35
            this.Key(sl, w.last, "rep")
        }
    }

    ; niemand benutzt das Fenster mehr: „aktiv“ zurücknehmen
    static Rest(sl) {
        if !sl.hwnd || !this.Wins.Has(sl.hwnd)
            return
        w := this.Wins[sl.hwnd]
        if w.woken && this.Alive(sl) && this.Front() != sl.hwnd
            for m in [0x06, 0x08, 0x86]
                this.Post(sl, m, 0, 0)
        this.Wins.Delete(sl.hwnd)
    }
}

; ============================================================================
; Takt und Aufgaben: jede Aufgabe macht kurze Handgriffe mit Wartezeit dahinter. Alle teilen sich einen Takt,
; deshalb laufen mehrere Instanzen und Aufgaben (und die Erweckung) wirklich gleichzeitig.
; ============================================================================
class Takt {
    static jobs := []
    static on := false
    static busy := false
    static tCare := 0
    static fn := ObjBindMethod(this, "Tick")

    static Add(j) {
        j.until := QPC()
        j.due := j.until
        this.jobs.Push(j)
        if !this.on {
            this.on := true
            SetTimer(this.fn, 1)
        }
    }

    static Uses(h) {
        for j in this.jobs
            if j.sl.hwnd = h
                return true
        return false
    }

    static Tick() {
        if this.busy
            return
        Critical
        this.busy := true
        t0 := QPC()
        Loop {
            nextT := 1.0e12
            i := 1
            while i <= this.jobs.Length {
                j := this.jobs[i]
                t := QPC()
                if j.due <= t {
                    r := ""
                    try r := j.Next(t)
                    catch as err
                        SetInfo(j.sl.name ": Fehler – " err.Message)
                    if r = "" {
                        this.jobs.RemoveAt(i)
                        try j.Close()
                        continue
                    }
                    j.due := QPC() + r
                }
                nextT := Min(nextT, j.due)
                i++
            }
            t := QPC()
            if t - this.tCare >= 30 {
                this.tCare := t
                for j in this.jobs
                    if j.sl.bg && !j.pausedAt
                        try BgIn.Care(j.sl, t)
            }
            rest := nextT - QPC()
            if !this.jobs.Length || rest > 3 || QPC() - t0 > 8
                break
            if rest > 1.5
                DllCall("Sleep", "uint", 1)
        }
        if !this.jobs.Length {
            this.on := false
            SetTimer(this.fn, 0)
            BgIn.Wins.Clear()
        }
        this.busy := false
    }
}

class BgJob {
    __New(sl) {
        this.sl := sl, this.q := [], this.until := 0, this.due := 0
        this.extra := 0, this.debt := 0, this.pausedAt := 0, this.waited := 0
        this.cx := 0, this.cy := 0, this.skip := false, this.swap := false
        this.mHold := "", this.mGap := ""
    }

    Alive() => this.sl.running
    Fill() => false
    MinHold() => this.mHold = "" ? BgIn.HoldMs() : this.mHold
    MinGap() => this.mGap = "" ? BgIn.GAP : this.mGap
    Close() {
        sl := this.sl
        this.q := []
        this.Unlock()
        if this.swap {
            this.swap := false
            SwapEnd(sl)
        }
        this.Done()
        if sl.bg && !Takt.Uses(sl.hwnd)
            BgIn.Rest(sl)
    }
    Done() => TaskDone(this.sl)

    ; f = Handgriff, w = Wartezeit danach, c = diese Wartezeit darf Verspätungen ausgleichen
    Add(f, w := 0, c := false) => this.q.Push({f: f, w: w, c: c})
    Do(name, args*) => ObjBindMethod(this, name, args*)

    ; "" = fertig, sonst: in so vielen ms wieder fragen
    Next(now) {
        sl := this.sl
        if !this.Alive()
            return ""
        if IsPaused(sl) {
            if !this.pausedAt {
                this.pausedAt := now
                PauseHold(sl)
            }
            if sl.bg && !BgIn.Alive(sl) && now - sl.tRebind > 1000 {      ; Spiel neu gestartet: Fenster wiederfinden
                sl.tRebind := now
                if !IsObject(sl.others)
                    sl.others := OpenWindows(sl)            ; schon offene Clients sind tabu, nur ein neu gestarteter zählt
                if Rebind(sl, , sl.others)
                    sl.others := ""
            }
            return 20
        }
        if this.pausedAt {
            this.until += now - this.pausedAt
            this.pausedAt := 0
            PauseBack(sl)
        }
        if now < this.until - 0.3
            return Min(this.until - now, 20)
        if !this.q.Length && !this.Fill()
            return ""
        if !this.q.Length
            return 10
        m := this.q[1]
        r := m.f.Call()
        if IsNumber(r) && r > 0
            return Min(r, 100)
        this.q.RemoveAt(1)
        w := m.w + this.extra
        this.extra := 0
        if m.c && this.debt > 0 {
            cut := Min(this.debt, Max(w - 10, 0))
            this.debt -= cut, w -= cut
        }
        this.until := QPC() + w
        return Min(w, 20)
    }

    Late(ms) {
        this.debt := Min(this.debt + ms, 250)
        return ms
    }

    Note(txt) {
        sl := this.sl
        if sl.note = txt
            return
        sl.note := txt
        if txt != ""
            SetInfo(sl.name ": ⏸ " txt)
        else if clicking
            SetInfo("Clicker läuft im Hintergrund - Stop mit " edClickKey.Value)
        else
            SetInfo("Läuft im Hintergrund - Stop mit " edRunKey.Value)
    }

    Count(isKey) {
        global totalKeys, totalClicks
        if isKey
            totalKeys++
        else
            totalClicks++
    }

    ; ------------------------------------------------------------------ Tasten
    ; halves = auch ohne Haltezeit getrennt drücken und loslassen (Makro-Schritte)
    Key(key, hold, after, halves := false) {
        sw := SwapOn(this.sl)
        if sw
            this.Add(this.Do("SwapIn"))
        if hold > 0 || halves || this.sl.bg {
            this.Add(this.Do("KeyDn", key), this.sl.bg ? Max(hold, BgIn.HoldMs()) : hold)
            this.Add(this.Do("KeyUp", key), sw ? 0 : after, true)
        } else
            this.Add(this.Do("KeyTap", key), sw ? 0 : after)
        if sw
            this.Add(this.Do("SwapOut"), after)
    }

    KeyDn(key) {
        sl := this.sl
        if sl.bg {
            if r := BgIn.KeyReady(sl, key, this.MinGap())
                return this.Late(r)
            BgIn.Key(sl, key, "down")
        } else
            KeySend(sl, key, "down")
        sl.held[key] := 1
        this.Count(true)
    }

    KeyUp(key, force := false) {
        sl := this.sl
        if sl.bg {
            w := BgIn.Of(sl.hwnd)
            if !w.kDown.Has(key) {
                if sl.held.Has(key)
                    sl.held.Delete(key)
                return
            }
            rest := this.MinHold() - (QPC() - w.kDown[key])
            if rest > 1
                return this.Late(rest)
            BgIn.Key(sl, key, "up")
        } else if force || sl.held.Has(key)
            KeySend(sl, key, "up")
        if sl.held.Has(key)
            sl.held.Delete(key)
    }

    KeyTap(key) {
        KeySend(this.sl, key, "tap")
        this.Count(true)
    }

    ; ------------------------------------------------------------------ Maus
    ; pos = {x, y, org} (Bildschirm) oder {x, y, client: true} (im Fenster); x = "" -> aktuelle Stelle
    Mouse(btn, pos, hold, after, halves := false) {
        sl := this.sl
        if sl.bg {
            this.Add(this.Do("Aim", pos))
            this.Add(this.Do("BtnDn", btn), Max(hold, BgIn.HoldMs()))
            this.Add(this.Do("BtnUp", btn), after, true)
            return
        }
        sw := SwapOn(sl)
        if sw
            this.Add(this.Do("SwapIn"))
        if hold > 0 || halves {
            this.Add(this.Do("RealBtn", btn, "down", pos), hold)
            this.Add(this.Do("RealBtn", btn, "up", pos), sw ? 0 : after)
        } else
            this.Add(this.Do("RealBtn", btn, "tap", pos), sw ? 0 : after)
        if sw
            this.Add(this.Do("SwapOut"), after)
    }

    RealBtn(btn, mode, pos) {
        sl := this.sl
        if mode = "up" && !sl.heldM.Has(btn)
            return
        x := pos.x, y := pos.y
        if pos.HasOwnProp("client") && sl.hwnd && WinExist("ahk_id " sl.hwnd) {
            BgIn.Origin(sl.hwnd, &ox, &oy)
            x += ox, y += oy
        }
        MouseSend(sl, btn, mode, x, y)
        if mode != "up"
            this.Count(false)
        if mode = "down"
            sl.heldM[btn] := 1
        else if mode = "up"
            sl.heldM.Delete(btn)
    }

    RealMove(pos) {
        MouseMove pos.x, pos.y, 0
    }

    Lock() {
        w := BgIn.Of(this.sl.hwnd)
        if w.owner && w.owner != this
            return false
        w.owner := this
        return true
    }

    Unlock() {
        for , w in BgIn.Wins
            if w.owner = this
                w.owner := 0
    }

    ; Ziel im Fenster bestimmen. false = liegt außerhalb
    Find(pos) {
        sl := this.sl, w := BgIn.Of(sl.hwnd)
        if pos.x = "" {
            if w.x >= 0
                cx := w.x, cy := w.y
            else {
                BgIn.RealMouse(&x, &y)
                BgIn.ToClient(sl, x, y, "", &cx, &cy)
            }
        } else if pos.HasOwnProp("client")
            cx := pos.x, cy := pos.y
        else
            BgIn.ToClient(sl, pos.x, pos.y, pos.org, &cx, &cy)
        this.cx := cx, this.cy := cy
        return BgIn.Inside(sl, cx, cy)
    }

    ; hinfahren: erst daneben, dann aufs Ziel, dazwischen jeweils warten (das Spiel merkt die Stelle erst im nächsten Bild)
    Aim(pos) {
        sl := this.sl
        if !this.Lock()
            return 5
        if BgIn.Hung(sl)
            return 100
        if DllCall("IsIconic", "ptr", sl.hwnd)
            b := BgIn.MouseBlocked(sl)
        else {
            this.skip := !this.Find(pos)
            if this.skip {
                SetInfo(sl.name ": Punkt " this.cx "," this.cy " liegt nicht im Spielfenster – übersprungen")
                this.Unlock()
                return
            }
            b := BgIn.MouseBlocked(sl, this.cx, this.cy)
        }
        if b != "" {
            this.Note(b)
            this.waited := 1
            return 100
        }
        this.Note("")
        w := BgIn.Of(sl.hwnd)
        if w.x = this.cx && w.y = this.cy && QPC() - w.t < 1500 && !this.waited {
            BgIn.Move(sl, this.cx, this.cy)
            return
        }
        this.waited := 0
        BgIn.Move(sl, Max(this.cx - 8, 0), this.cy + (this.cy > 3 ? -3 : 3))
        this.q.InsertAt(2, {f: this.Do("Aim2"), w: 45, c: false})
        this.extra := this.Late(35)
        this.Late(45)
    }

    Aim2() {
        BgIn.Move(this.sl, this.cx, this.cy)
    }

    BtnDn(btn) {
        sl := this.sl
        if this.skip
            return
        b := BgIn.MouseBlocked(sl, this.cx, this.cy)
        if b != "" {
            this.Note(b)
            this.waited := 1
            return 100
        }
        if this.waited {                       ; Maus war dazwischen im Spiel: neu hinfahren
            this.Note("")
            if this.waited = 1 {
                this.waited := 2
                BgIn.Move(sl, Max(this.cx - 8, 0), this.cy + (this.cy > 3 ? -3 : 3))
                return 35
            }
            this.waited := 0
            BgIn.Move(sl, this.cx, this.cy)
            return 45
        }
        w := BgIn.Of(sl.hwnd)
        rest := this.MinGap() - (QPC() - w.tUp)
        if rest > 1
            return this.Late(rest)
        BgIn.Button(sl, btn, true, this.cx, this.cy)
        sl.heldM[btn] := 1
        this.Count(false)
    }

    BtnUp(btn, pos := "") {
        sl := this.sl
        if !sl.heldM.Has(btn) {
            this.Unlock()
            return
        }
        w := BgIn.Of(sl.hwnd)
        rest := this.MinHold() - (QPC() - w.tDown)
        if rest > 1
            return this.Late(rest)
        if IsObject(pos) && pos.x != "" && this.Find(pos) && (this.cx != w.x || this.cy != w.y) {
            BgIn.Move(sl, (w.x + this.cx) // 2, (w.y + this.cy) // 2)       ; gezogen: Weg zeigen, dann loslassen
            BgIn.Move(sl, this.cx, this.cy)
            return this.Late(35)
        }
        BgIn.Button(sl, btn, false, w.x, w.y)
        sl.heldM.Delete(btn)
        if !w.mask
            this.Unlock()
    }

    BgMove(pos) {
        sl := this.sl, w := BgIn.Of(sl.hwnd)
        if (w.owner && w.owner != this) || DllCall("IsIconic", "ptr", sl.hwnd)
            return
        if this.Find(pos) && BgIn.MouseBlocked(sl, this.cx, this.cy) = ""
            BgIn.Move(sl, this.cx, this.cy)
    }

    ; ------------------------------------------------------------------ Kurz aktivieren
    SwapIn() {
        if swapBusy
            return 5
        this.swap := true
        SwapBegin(this.sl)
    }

    SwapOut() {
        if this.swap {
            this.swap := false
            SwapEnd(this.sl)
        }
    }
}

; Makro: Schritte der Reihe nach
class MacroJob extends BgJob {
    i := 0
    n := 0
    loops := Num(edLoops.Value, 0)
    Fill() {
        sl := this.sl
        this.i++
        if this.i > sl.steps.Length {
            this.n++
            if !sl.steps.Length || (this.loops > 0 && this.n >= this.loops)
                return false
            this.i := 1
        }
        st := sl.steps[this.i]
        sl.curStep := this.i, sl.curDelay := st["delay"]
        t := st["type"], d := st["detail"], h := st["hold"], after := st["delay"]
        org := st.Has("org") ? st["org"] : ""
        sw := SwapOn(sl)
        switch t {
            case "Taste":
                if d != ""
                    this.Key(d, h, after, true)
                else
                    this.Add(() => "", after)
            case "Linksklick", "Rechtsklick", "Mittelklick":
                ParsePos(d, &x, &y)
                this.Mouse(t = "Linksklick" ? "Left" : t = "Rechtsklick" ? "Right" : "Middle", {x: x, y: y, org: org}, h, after, true)
            case "Mausbewegung":
                if ParsePos(d, &x, &y)
                    this.Add(this.Do(sl.bg ? "BgMove" : "RealMove", {x: x, y: y, org: org}), after)
                else
                    this.Add(() => "", after)
            case "Taste runter", "Taste hoch":
                if d = "" {
                    this.Add(() => "", after)
                    return true
                }
                if sw
                    this.Add(this.Do("SwapIn"))
                this.Add(t = "Taste runter" ? this.Do("KeyDn", d) : this.Do("KeyUp", d, true), sw ? 0 : after, t = "Taste hoch")
                if sw
                    this.Add(this.Do("SwapOut"), after)
            case "Maus runter", "Maus hoch":
                p := StrSplit(d, " ", , 2)
                btn := p.Length >= 1 && p[1] != "" ? p[1] : "Left"
                x := "", y := ""
                if p.Length >= 2
                    ParsePos(p[2], &x, &y)
                pos := {x: x, y: y, org: org}
                if sl.bg {
                    if t = "Maus runter" {
                        this.Add(this.Do("Aim", pos))
                        this.Add(this.Do("BtnDn", btn), after)
                    } else
                        this.Add(this.Do("BtnUp", btn, pos), after, true)
                } else {
                    if sw
                        this.Add(this.Do("SwapIn"))
                    this.Add(this.Do("RealHalf", btn, t = "Maus runter" ? "down" : "up", pos), sw ? 0 : after)
                    if sw
                        this.Add(this.Do("SwapOut"), after)
                }
            default:
                this.Add(() => "", after)
        }
        return true
    }
    RealHalf(btn, mode, pos) {
        sl := this.sl
        MouseSend(sl, btn, mode, pos.x, pos.y)
        if mode = "down" {
            sl.heldM[btn] := 1
            this.Count(false)
        } else if sl.heldM.Has(btn)
            sl.heldM.Delete(btn)
    }
}

; Tasten-Reihe: „∞“-Tasten bleiben gedrückt, der Rest läuft der Reihe nach
class SeqJob extends BgJob {
    i := 0
    n := 0
    any := false
    begun := false
    Fill() {
        sl := this.sl
        if !this.begun {
            this.begun := true
            for r in sl.rows
                if r["key"] != "" && r["forever"]
                    this.Add(this.Do("KeyDn", r["key"]))
            if this.q.Length
                return true
        }
        Loop {
            this.i++
            if this.i > sl.rows.Length {
                this.n++
                rounds := Num(sl.rounds, 0)
                if rounds > 0 && this.n >= rounds
                    return false
                this.i := 0
                if !this.any {
                    this.Add(() => "", 100)
                    return true
                }
                this.any := false
                continue
            }
            r := sl.rows[this.i]
            if r["key"] = "" || r["forever"]
                continue
            this.any := true
            sl.curStep := this.i
            this.Key(r["key"], NumF(r["hold"], 0), Max(NumF(r["delay"], 0) * (r["unit"] = "sec" ? 1000 : 1), 10))
            return true
        }
    }
}

class SingleJob extends BgJob {
    Fill() {
        sl := this.sl, key := Trim(sl.sglKey), d := Max(NumF(sl.sglDelay, 500), 10)
        if key != ""
            this.Key(key, 0, d)
        else
            this.Add(() => "", d)
        return true
    }
}

; Klickpunkte der Reihe nach
class PointJob extends BgJob {
    i := 0
    n := 0
    any := false
    Fill() {
        sl := this.sl
        Loop {
            this.i++
            if this.i > sl.pts.Length {
                this.n++
                rounds := Num(sl.ptRounds, 0)
                if rounds > 0 && this.n >= rounds
                    return false
                this.i := 0
                if !this.any {
                    this.Add(() => "", 100)
                    return true
                }
                this.any := false
                continue
            }
            pt := sl.pts[this.i]
            if !PtValid(pt)
                continue
            this.any := true
            sl.curStep := this.i
            cnt := Max(Num(pt["cnt"], 1), 1)
            btn := pt["btn"] = "Rechts" ? "Right" : pt["btn"] = "Mitte" ? "Middle" : "Left"
            d := Max(NumF(pt["delay"], 0) * (pt["unit"] = "sec" ? 1000 : 1), 10)
            Loop cnt
                this.Mouse(btn, {x: Integer(pt["x"]), y: Integer(pt["y"]), client: true}, 0, A_Index = cnt ? 30 + d : 30)
            return true
        }
    }
}

; Auto-Clicker im Hintergrund
class ClickJob extends BgJob {
    Alive() => clicking
    Done() {
        sl := this.sl
        ReleaseAll(sl)
        StopClicking()
        sl.note := ""
        StopTypePoll()
        SetColor(btnClick, CACC)
        SetInfo("Bereit")
    }
    Fill() {
        iv := sel["unl"] ? 40 : IntervalMs()
        if sel["var"] && !sel["unl"]
            iv := iv * (1 + Random(-20, 20) / 100)
        hold := Max(Min(Max(Num(edCHold.Value, 5), BgIn.HoldMs()), iv - 20), 20)
        after := Max(iv - hold, 20)
        this.mHold := Min(hold, BgIn.HoldMs()), this.mGap := Min(after, BgIn.GAP)
        if this.act = "Taste" {
            this.Add(this.Do("KeyDn", this.keyName), hold)
            this.Add(this.Do("KeyUp", this.keyName), after, true)
        } else {
            this.Add(this.Do("Aim", this.pos))
            this.Add(this.Do("BtnDn", this.btn), hold)
            this.Add(this.Do("BtnUp", this.btn), after, true)
        }
        return true
    }
    Count(isKey) {
        global clickCount, totalKeys, totalClicks
        clickCount++
        if isKey
            totalKeys++
        else
            totalClicks++
    }
}

StopClicking() {
    global clicking
    clicking := false
}

; Beim Pausieren alles loslassen und merken, danach wieder drücken
PauseHold(sl) {
    if IsObject(sl.hold)
        return
    keys := [], btns := []
    for k in sl.held
        keys.Push(k)
    for b in sl.heldM
        btns.Push(b)
    ReleaseAll(sl)
    sl.hold := {keys: keys, btns: btns, hwnd: sl.hwnd}
    SetInfo(sl.name " pausiert - " PauseReason(sl) " …")
}

PauseBack(sl) {
    if !IsObject(sl.hold)
        return
    h := sl.hold
    sl.hold := ""
    if clicking
        SetInfo("Clicker läuft" (sl.bg ? " im Hintergrund" : "") " - Stop mit " edClickKey.Value)
    sw := SwapOn(sl) && (h.keys.Length || h.btns.Length)
    if sw
        SwapBegin(sl)
    for k in h.keys {
        if sl.bg {
            BgIn.Wake(sl)
            BgIn.Key(sl, k, "down")
        } else
            KeySend(sl, k, "down")
        sl.held[k] := 1
    }
    if !sl.bg || h.hwnd = sl.hwnd
        for b in h.btns {
            if sl.bg
                BgIn.Button(sl, b, true, BgIn.Of(sl.hwnd).x, BgIn.Of(sl.hwnd).y)
            else
                MouseSend(sl, b, "down")
            sl.heldM[b] := 1
        }
    if sw
        SwapEnd(sl)
}

; ============================================================================
; Hintergrund: Spielfenster merken und wiederfinden
; ============================================================================
BindWin(sl, hwnd, msgHwnd := 0) {
    if sl.hwnd && sl.hwnd != hwnd && !sl.running && BgIn.Wins.Has(sl.hwnd)
        BgIn.Wins.Delete(sl.hwnd)
    sl.hwnd := hwnd
    sl.msgHwnd := msgHwnd
    sl.sig := ""
    if hwnd
        try sl.sig := OwFlat(WinGetProcessName("ahk_id " hwnd) "|" WinGetClass("ahk_id " hwnd) "|" OwStable(WinGetTitle("ahk_id " hwnd)))
    SaveSession()
}

; sichtbare fremde Fenster, die zu Programm und/oder Klasse passen und keiner anderen Instanz gehören
FreeWindows(sl, exe, cls) {
    out := []
    for hwnd in WinGetList() {
        try {
            if hwnd = g.Hwnd || Erweckung.IsOwnWindow(hwnd) || ErwBg.Cloaked(hwnd) || WinGetExStyle(hwnd) & 0xA0
                continue
            if (exe != "" && StrLower(WinGetProcessName(hwnd)) != StrLower(exe)) || (cls != "" && WinGetClass(hwnd) != cls)
                continue
            used := false
            for sx in slots
                used := used || (sx != sl && sx.hwnd = hwnd)
            if !used
                out.Push(hwnd)
        }
    }
    return out
}

; alle gerade offenen Fenster dieses Spiels
OpenWindows(sl) {
    p := StrSplit(sl.sig, "|", , 3), m := Map()
    if p.Length >= 3
        for h in FreeWindows(sl, p[1], p[2])
            m[h] := 1
    return m
}

; das gemerkte Spielfenster nach einem Neustart wiederfinden (nur wenn es eindeutig ist)
Rebind(sl, &count := 0, skip := "") {
    count := 0
    p := StrSplit(sl.sig, "|", , 3)
    if p.Length < 3
        return false
    list := []
    for h in FreeWindows(sl, p[1], p[2])
        if !IsObject(skip) || !skip.Has(h)
            list.Push(h)
    if list.Length > 1 {
        same := []
        for h in list
            try if OwStable(WinGetTitle(h)) = OwStable(p[3])
                same.Push(h)
        if same.Length
            list := same
    }
    count := list.Length
    if count != 1
        return false
    BindWin(sl, list[1])
    return true
}

; "" = Instanz hat ein Spielfenster, sonst der Grund
BgReady(sl) {
    if BgIn.Alive(sl)
        return ""
    if Rebind(sl, &n)
        return ""
    if !n && sl.sig = "" {
        exe := Trim(edGameExe.Value), cls := ""
        if exe = "" {
            f := StrSplit(Erweckung.Ini("Punkte", "Fenster"), ",")      ; von der Erweckung bekannt
            cls := f.Length >= 5 ? f[5] : ""
        }
        if exe != "" || cls != "" {
            list := FreeWindows(sl, exe, cls)
            n := list.Length
            if n = 1 {
                BindWin(sl, list[1])
                return ""
            }
        }
    }
    if n > 1
        return sl.name ": " n " Spielfenster passen – bitte oben rechts über „Fenster“ auswählen"
    return sl.name ": kein Spielfenster – oben rechts über „Fenster“ auswählen (oder „Hintergrund“ ausschalten)"
}

BgToggle(*) {
    if AnyRunning() || clicking {
        SetInfo("Erst stoppen, dann umschalten")
        return
    }
    if BgMode() {
        ChoiceClick("inmode", "Normal")
        SetInfo("Hintergrund aus: Vendetta benutzt die echte Maus und Tastatur")
    } else {
        ChoiceClick("inmode", "Hintergrund")
        why := BgReady(SelSlot())
        SetInfo(why = "" ? "Hintergrund an: " ShortText(BgName(SelSlot()), 40) " – Maus und Tastatur bleiben frei" : why)
    }
    SaveSession()
    MultiRefresh()
    BgUi()
}

BgName(sl) {
    if !BgIn.Alive(sl)
        return ""
    if owTitles.Has(sl.hwnd)
        return owTitles[sl.hwnd].name
    if winAlias.Has(sl.hwnd)
        return winAlias[sl.hwnd]
    t := OwText(sl.hwnd)
    if t = ""
        try t := WinGetProcessName("ahk_id " sl.hwnd)
    return t
}

BgUi() {
    static last := ""
    st := !BgMode() ? 0 : BgName(SelSlot()) != "" ? 1 : 2
    if st = last
        return
    last := st
    SetTxt(btnBg, (st ? "☑" : "☐") " Hintergrund")
    SetColor(btnBg, st = 1 ? CSEL : st = 2 ? CRUNBG : CPANEL2, st = 2 ? CREDTXT : CTXT)
}

BgWinMenu(*) {
    if SelSlot().running || clicking {
        SetInfo("Erst stoppen, dann das Fenster wechseln")
        return
    }
    RefreshWindows()
    i := curSlot
    m := Menu()
    m.Add("Ins Spielfenster klicken …", (*) => SetTimer(PickWindowFor.Bind(i), -10))
    m.Add()
    for k, label in winItems
        m.Add(label, MenuWinPicked.Bind(i, k))
    try m.Check(winItems[WinIndexOf(slots[i].hwnd)])
    m.Show()
}

; noch kein Fenster gebunden: das angeklickte nehmen, damit Punkte gleich im Fenster gelten
BgBindUnder(sl, win) {
    if !BgMode() || (sl.hwnd && WinExist("ahk_id " sl.hwnd)) || !win || Erweckung.IsOwnWindow(win)
        return
    try if WinGetClass("ahk_id " win) ~= "i)^(Progman|WorkerW|Shell_)"
        return
    BindWin(sl, win)
    MultiRefresh()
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
}

StopTypePoll() {
    SetTimer(PollTyping, 0)
}

; Im Hintergrund zählt Tippen nur, wenn das Spielfenster einer laufenden Instanz vorne ist
TypingCounts() {
    if testUntil > A_TickCount
        return true
    for sl in slots
        if (sl.running || (clicking && sl.n = curSlot)) && (!sl.bg || BgIn.Front() = sl.hwnd)
            return true
    return false
}

PollTyping() {
    global typeT, chatOn, enterPrev, lastTyped
    now := QPC()
    mode := sel["pmode"]
    if !TypingCounts() {                  ; du schreibst woanders (Discord, Browser …): geht das Spiel nichts an
        enterPrev := GetKeyState("Enter", "P") || GetKeyState("NumpadEnter", "P")
        return
    }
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
    if !sl.running && !clicking {
        ; nur „Erkennung testen“: Fenster spielt keine Rolle
    } else if sl.bg {
        if !BgIn.Alive(sl) || ErwUses(sl)
            return true
        if BgIn.Front() != sl.hwnd
            return false   ; du arbeitest woanders: Makro laeuft im Hintergrund weiter
    } else if sl.hwnd {
        if !WinExist("ahk_id " sl.hwnd)
            return true
        if sel["inmode"] != "Kurz aktivieren" && !WinActive("ahk_id " sl.hwnd)
            return true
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

; die Erweckung rollt gerade im Hintergrund in genau diesem Fenster: nicht dazwischenklicken
ErwUses(sl) {
    E := Erweckung
    if !E.Running || !sl.hwnd
        return false
    if IsObject(E.Dev)
        return ErwHg.H = sl.hwnd
    if E.GameHwnd && E.GameHwnd = sl.hwnd          ; normaler Modus: rollt mit der echten Maus in diesem Fenster
        return true
    return ErwHg.On() && ErwUsesClass(sl.hwnd)    ; Hintergrund: sucht noch sein Fenster
}

; Klasse des Fensters, in dem die Erweckung kalibriert wurde (einmal je Sekunde aus der .ini)
ErwUsesClass(h) {
    static cls := "", t := 0
    if A_TickCount - t > 1000 {
        t := A_TickCount, f := StrSplit(Erweckung.Ini("Punkte", "Fenster"), ",")
        cls := f.Length >= 5 ? f[5] : ""
    }
    try return cls != "" && WinGetClass("ahk_id " h) = cls
    return false
}

PauseReason(sl) {
    if sl.hwnd && !WinExist("ahk_id " sl.hwnd)
        return "Fenster nicht gefunden"
    if sl.bg && ErwUses(sl)
        return "die Erweckung läuft in diesem Fenster"
    if sl.hwnd && !sl.bg && sel["inmode"] != "Kurz aktivieren" && !WinActive("ahk_id " sl.hwnd)
        return "Fenster nicht aktiv - „Hintergrund“ einschalten"
    return "du tippst"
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
    out .= "o:pos=" fixOrg "`n"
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
        out .= "step=" st["type"] "`t" st["detail"] "`t" st["hold"] "`t" st["delay"] "`t" (st.Has("org") ? st["org"] : "") "`n"
    store[name] := out
    StoreSave()
}

ProfileRename(*) {
    global curProfile
    old := SelProfileName()
    if old = "" || !store.Has(old) {
        SetInfo("Erst ein Preset wählen")
        return
    }
    r := InputBox("Neuer Name für das Preset:", "Preset umbenennen", "w320 h130", old)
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
    global fixOrg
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
    if !onlyMacro
        fixOrg := ""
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
                newSteps.Push(Map("type", p[1], "detail", p[2], "hold", Num(p[3], 50), "delay", Num(p[4], 300), "org", p.Length >= 5 ? p[5] : ""))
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
        } else if k = "o:pos" {
            fixOrg := v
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
        out .= "slot" sl.n "=" sl.name "`t" (sl.active ? 1 : 0) "`t" sl.preset "`t" sl.presetKeys "`t" sl.presetPts "`t" sl.startKey "`t" sl.stopKey "`t" sl.presetMacro "`t" sl.sig "`n"
    out .= "env=inmode`t" sel["inmode"] "`n"
    out .= "env=msgsend`t" sel["msgsend"] "`n"
    out .= "env=msgtarget`t" sel["msgtarget"] "`n"
    out .= "env=keepact`t" (sel["keepact"] ? 1 : 0) "`n"
    out .= "env=minimize`t" (sel["minimize"] ? 1 : 0) "`n"
    out .= "env=profile`t" curProfile "`n"
    out .= "env=autowin`t" (sel["autowin"] ? 1 : 0) "`n"
    out .= "env=gameexe`t" edGameExe.Value "`n"
    out .= "env=bgdelay`t" edBgDelay.Value "`n"
    out .= "env=testkey`t" edTestKey.Value "`n"
    out .= "env=mguard`t" (sel["mguard"] ? 1 : 0) "`n"
    out .= "env=bgv`t2`n"
    for h, t in owTitles
        out .= "env=wtitle`t" h Chr(31) t.pid Chr(31) t.orig Chr(31) t.name "`n"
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
    bgv := ""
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
            else if ek = "mguard"
                SetToggle("mguard", ev = "1")
            else if ek = "bgv"
                bgv := ev
            else if ek = "wtitle" {
                wt := StrSplit(ev, Chr(31))       ; Spiel lief weiter, während Vendetta aus war: Titel behalten
                if wt.Length = 4 && IsInteger(wt[1]) && IsInteger(wt[2]) && OwSame(Integer(wt[1]), Integer(wt[2])) {
                    owTitles[Integer(wt[1])] := {name: wt[4], orig: wt[3], pid: Integer(wt[2])}
                    winAlias[Integer(wt[1])] := SubStr(wt[4], 1, 30)
                    SetTimer(OwKeep, 100)
                }
            }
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
            else if ek = "testkey"
                edTestKey.Value := ev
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
        if p.Length >= 9
            sl.sig := p[9]
    }
    if bgv = "" {
        ; bis 1.6.3 hieß „Hintergrund“ ohne Fenster: echte Maus. Damit sich nichts unbemerkt ändert, beginnt der Schalter aus;
        ; sobald ein Fenster gewählt wird, geht er von selbst an.
        if BgMode()
            ChoiceClick("inmode", "Normal")
        if edBgDelay.Value = "30"
            edBgDelay.Value := "50"
    }
    if BgMode()
        for sl in slots
            try Rebind(sl)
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
    if !tok {
        si := Buffer(24, 0)
        NumPut("UInt", 1, si)
        DllCall("gdiplus\GdiplusStartup", "UPtr*", &tok, "Ptr", si, "Ptr", 0)
    }
    path := facePaths[st + 1]
    if st >= 5 && !FileExist(path)          ; Erweckung: Bild beim ersten Mal aus dem türkisen erzeugen
        try MiniTint(facePaths[Mod(st - 5, 4) + 2], facePaths[1], path, st >= 9 ? 2 : 1)
    if !FileExist(path)                     ; klappt das nicht: türkis wie beim Makro
        path := facePaths[st >= 5 ? Mod(st - 5, 4) + 2 : st + 1]
    if !FileExist(path)
        return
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
    for it in items
        lbPresets.Add(, it)
    if pick
        lbPresets.Modify(pick, "Select Focus Vis")
    SetTxt(lbProfHint, (curProfile = "" ? "Kein Preset geladen" : "Geladen: " curProfile)
        . "   ·   gilt für die gewählte Instanz   ·   Doppelklick = laden")
}

; in der Liste markiertes Preset (sonst das geladene)
SelProfileName() {
    if IsSet(lbPresets) && IsObject(lbPresets) {
        i := lbPresets.GetNext()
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
    r := InputBox("Name für das neue Preset:", "Preset speichern", "w320 h130")
    if r.Result != "OK"
        return
    name := CleanName(r.Value)
    if name = ""
        return
    if store.Has(name) {
        if MsgBox("Das Preset gibt es schon. Überschreiben?", "Vendetta", "YesNo Icon?") != "Yes"
            return
    }
    WritePreset(name)
    RefreshPresets(name)
    SaveSession()
    SetInfo("Preset gespeichert: " name)
}

ProfileDelete(*) {
    global curProfile
    name := SelProfileName()
    if name = "" {
        SetInfo("Erst ein Preset wählen")
        return
    }
    if MsgBox("Preset '" name "' wirklich löschen?", "Vendetta", "YesNo Icon?") != "Yes"
        return
    if store.Has(name)
        store.Delete(name)
    StoreSave()
    if curProfile = name
        curProfile := ""
    RefreshPresets()
    SaveSession()
    SetInfo("Preset gelöscht: " name)
}

UpdateHeader() {
    if !IsSet(lbEditing) || !IsObject(lbEditing)
        return
    SetTxt(lbEditing, "  Instanz:  " ShortText(SelSlot().name, 12) "  ▾")
    BgUi()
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
    SetInfo("Neues Update verfügbar: " tag " – oben anklicken")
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
    Erweckung.OnThrow := ErwThrow
    Erweckung.OnFail := ErrLog
    Erweckung.OnBefore := ErwFlush
    Erweckung.OnStart := ErwOnStart          ; jeder echte Start (Knopf und F10-Taste der Lib)
    Erweckung.AreaBox := true                ; Stat-Bereich kommt vom Lesebereich (Kasten), Kalibrieren fragt keine Ecken
    ; frühere Version wertete beide Abschnitte zusammen aus -> auf Identifikation festlegen
    if Erweckung.Sects().Length != 1
        Erweckung.SetArt("Identification")
    ErwLoadUI()
    k := Erweckung.BindHotkeys()
    SetTxt(lbErwKeys, "Tasten:  " k["Kalibrieren"] " Kalibrieren  ·  " k["Punkt"] " Punkt  ·  "
        . k["StartStopp"] " Start/Stopp  ·  " k["Test"] " Test  ·  Not-Aus wie eingestellt")
    ErwBindRanges(k)
}

; Tasten für die Min/Max-Listen ([Tasten] MinMax in der .ini, sonst F7; [Tasten] MinMaxHoelle, sonst Shift+F7).
; Gelten nur, solange Vendetta vorne ist und die Seite "Rappelz Erweckung" zeigt (oder eine der Listen);
; überall sonst bleiben die Tasten unberührt.
ErwBindRanges(used) {
    global erwHlKey, erwRgKey
    key := Trim(Erweckung.Ini("Tasten", "MinMax", "F7"))
    hk := Trim(Erweckung.Ini("Tasten", "MinMaxHoelle", "+F7"))
    for name, u in used {
        if (u = key)
            key := ""           ; schon für Kalibrieren/Punkt/Start/Test vergeben
        if (u = hk)
            hk := ""
    }
    if (hk = key)
        hk := ""
    HotIf(ErwRangesKeyOk)
    erwRgKey := ""
    if (key != "")
        try {
            Hotkey(key, ErwRangesKey.Bind(LTrim(key, "^!+#<>*~$"), ErwRanges))
            SetTxt(btnErwRg, "☰ Min/Max (" key ")")
            erwRgKey := key
        }
    erwHlKey := ""
    if (hk != "")
        try {
            Hotkey(hk, ErwRangesKey.Bind(LTrim(hk, "^!+#<>*~$"), ErwHoelle))
            erwHlKey := hk
        }
    HotIf()
    Tip(btnErwRg, "Nachschlagen: kleinster und größter Wert jedes Stats."
        . (erwHlKey != "" ? "`nHöllen-Waffen (Lv 195): " KeyLabel(erwHlKey) : ""))
}

; gedrückt halten = einmal (sonst flackert die Liste durch die Tastenwiederholung)
ErwRangesKey(name, fn, *) {
    fn()
    try KeyWait(name, "T5")
}

ErwRangesKeyOk(*) {
    hw := WinExist("A")
    return (hw = g.Hwnd && curPage = 10) || (IsObject(erwRg) && hw = erwRg.Hwnd) || (IsObject(erwHl) && hw = erwHl.Hwnd)
}

; "+F7" -> "Shift+F7" (für Knöpfe und Hinweise)
KeyLabel(k) {
    static mods := Map("^", "Strg+", "!", "Alt+", "+", "Shift+", "#", "Win+")
    prefix := ""
    while (StrLen(k) > 1 && mods.Has(SubStr(k, 1, 1))) {
        prefix .= mods[SubStr(k, 1, 1)]
        k := SubStr(k, 2)
    }
    return prefix k
}

ErwLoadUI(*) {
    global erwArt, erwSaved, footKey
    WfLoad()
    erwArt := Erweckung.Art()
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
    ErwBox.Sync()
    SetToggle("debug", Erweckung.DebugOn())
    ErwShowInf()
    SetTimer(ErwAutoSave, 0)
    erwSaved := ErwSnap()
    footKey := Erweckung.Ini("Tasten", "StartStopp", "F10")
    ErwChLater(true)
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
        tgtArr.Push(line)
    }
    if !stepsArr.Length || !allArr.Length {
        if !quiet
            MsgBox("Bitte mindestens einen Schritt und ein Ziel eintragen.", "Rappelz Erweckung", "Icon!")
        return false
    }
    Erweckung.SetList("Ablauf", "Schritt", stepsArr)
    Erweckung.SetList("Ziele", "Ziel", tgtArr)
    Erweckung.SetList("Ziele", "Liste", allArr)      ; für ältere Versionen (dort samt ausgeschalteten Zeilen)
    Erweckung.SetArt(erwArt)
    erwSaved := ErwSnap()
    ErwChLater()
    if !silent
        SetInfo("Erweckung: Einstellungen gespeichert")
    return true
}

; Buttons auf Seite 10: vorher speichern, dann ausführen
ErwAction(what, *) {
    if ktBusy {
        SetInfo("Erst den Tasten-Test abwarten (oder abbrechen)")
        return
    }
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
        Erweckung.Start(3000)       ; 3 s Zeit, um ins Spiel zu wechseln (Mini-Icon kommt über ErwOnStart)
}

; Jeder echte Start der Erweckung kommt hier vorbei: Knopf, Übersicht und die Start/Stopp-Taste (F10), die die Lib selbst
; registriert und die ErwAction nie sieht (deshalb kam das Mini-Icon in 2.4.0 nur beim Knopf). Test, Kalibrierung und
; Hintergrund-Test laufen nicht über Start, dort bleibt das Fenster offen.
ErwOnStart(delayMs) {
    took := ErwHg.Start(delayMs)        ; Hintergrund-Modus übernimmt den Start, wenn er an ist
    SetTimer(ErwMiniLater, -1)          ; ob die Erweckung wirklich läuft, steht erst nach Start fest (Abbruch bei der Rückfrage)
    return took
}

; wie beim Makro: Fenster weg, nur die Maske bleibt (mit rotem Schein)
ErwMiniLater() {
    if !Erweckung.Running
        return
    UpdateInfo()                        ; Bild gleich auf Rot, sonst erscheint die Maske bis zu 100 ms weiß
    ToMini()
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
    global erwRunNo
    ; Hinweis auch im Spiel sichtbar; im Hintergrund nur, wenn der Nutzer etwas tun soll (⏸)
    Erweckung.ShowTip(IsObject(Erweckung.Dev) && SubStr(msg, 1, 1) != "⏸" ? "" : msg)
    ErwLogPause(msg)
    if RegExMatch(msg, "^Erweckung (\d+) /", &mn) && erwRunNo != Integer(mn[1]) {
        erwRunNo := Integer(mn[1])
        try ErwChShow()                 ; eine Anzeige darf den Lauf nie stören
    }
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
    global erwRunNo
    Erweckung.ShowTip("")
    erwRunNo := 0
    try ErwChLater(true)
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
    ChoiceClick("erwart", erwArt = "Awakened" ? "Erweckung" : erwArt = "Waffe" ? "Waffe (Lv 195)" : "Identifikation")
    ErwShowView()          ; Hinweis über der Liste hängt von der Art ab
}

ErwArtSwitch(art) {
    global erwArt, erwUndo
    if Erweckung.Running {
        ErwShowArt()
        SetInfo("Erst die Erweckung stoppen.")
        return
    }
    if (art = erwArt) {
        if (art = "Waffe")
            WfOpen()
        return
    }
    SetTimer(ErwAutoSave, 0)
    lines := ErwTargetLines()
    if (erwArt = "Waffe") {
        WfApply()                  ; gerade Getipptes noch übernehmen
        WfKeep()
        if IsObject(erwWf)
            erwWf.Hide()
    } else if lines.Length
        Erweckung.SaveArtTargets(erwArt, sel["erwmode"], edErwMin.Value, lines)
    WfUse(art = "Waffe")
    erwArt := art, erwUndo := ""
    ErwApplySet(art = "Waffe" ? WfTargets() : Erweckung.ArtTargets(art))
    ErwShowArt()
    if (art = "Waffe") {
        SetInfo("Waffe: nur [Effect of Identification] wird gelesen, mit den Werten der Höllen-Waffen Lv 195.")
        WfOpen()
        return
    }
    ErwSetStat(Erweckung.StatOf("Critical Power"))
    SetInfo(art = "Awakened" ? "Erweckung: nur [Awakened Bonus] wird gelesen, keine Slots. Gleiche Stats zählen zusammen (Wisdom +32 und +38 = 70)."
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
    ErwShowBeside(erwRg, erwHl)
}

ErwBuildRanges(opt) {
    return ErwTableWin(opt, "Vendetta Min/Max", "MIN/MAX-WERTE", Erweckung.RangeList()
        , "Slots: 2 bis 4. Alle anderen Werte stammen aus den Spieldateien.`n"
        . "Für die Erweckung stehen dort keine Min/Max-Werte."
        , "☰  Höllen-Waffen (Lv 195)" (erwHlKey != "" ? "  ·  " KeyLabel(erwHlKey) : ""), ErwHoelleOpen)
}

; Fenster mit der Tabelle Stat | Deutsch | Min | Max – F7 und Shift+F7 sehen gleich aus.
; list = [{title, rows: [{en, de, min, max}]}], unten ein Knopf zur anderen Liste.
; pick = Text einer Auswahl über der Tabelle (Klick → pickFn), rowsN = Mindesthöhe der Liste in Zeilen
ErwTableWin(opt, caption, heading, list, foot, btnText, btnFn, pick := "", pickFn := "", rowsN := 0) {
    w := Gui(opt " -MinimizeBox -MaximizeBox", caption)
    w.BackColor := CBG
    w.SetFont("s10 c" CTXT, "Segoe UI")
    w.MarginX := 14, w.MarginY := 12
    w.Add("Text", Format("x14 y10 w500 h24 c{} Background{}", "FFFFFF", CBG), heading).SetFont("s11 bold")
    y := 40
    if (pick != "") {
        pk := w.Add("Text", Format("x14 y40 w500 h28 +0x200 +0x100 c{} Background{}", CTXT, CPANEL2), pick)
        pk.bg := CPANEL2
        hotMap[pk.Hwnd] := pk
        pk.OnEvent("Click", (*) => pickFn())
        w.pick := pk
        y := 74
    }
    n := 0
    for b in list
        n += b.rows.Length + 1
    n := Max(n, rowsN)
    ; eigene Kopfzeile: die der Liste ist im dunklen Design kaum lesbar
    w.SetFont("s9 bold")
    for h in [["  Stat", 14, 130, ""], ["  Deutsch", 144, 222, ""], ["Min  ", 366, 64, "Right"], ["Max  ", 430, 64, "Right"], ["", 494, 20, ""]]
        w.Add("Text", Format("x{} y{} w{} h24 +0x200 {} c{} Background{}", h[2], y, h[3], h[4], CMUTED, CFIELD), h[1])
    w.SetFont("s9 norm")
    lvR := w.Add("ListView", Format("x14 y{} w500 r{} -Multi -Hdr -E0x200 +LV0x10000 Background{} c{}", y + 24, n, CROW, CTXT), ["Stat", "Deutsch", "Min", "Max"])
    DarkCtl(lvR, "DarkMode_Explorer")
    ErwTableFill(lvR, list)
    lvR.ModifyCol(1, 130), lvR.ModifyCol(2, 222), lvR.ModifyCol(3, "64 Right"), lvR.ModifyCol(4, "64 Right")
    w.lv := lvR
    w.foot := w.Add("Text", Format("x14 y+10 w500 c{} Background{}", CMUTED, CBG), foot)
    w.SetFont("s10 norm")
    hb := w.Add("Text", Format("x14 y+10 w500 h28 +0x200 +0x100 Center c{} Background{}", CTXT, CPANEL2), btnText)
    hb.bg := CPANEL2
    hotMap[hb.Hwnd] := hb
    hb.OnEvent("Click", (*) => btnFn())
    w.OnEvent("Escape", (*) => w.Hide())
    w.OnEvent("Close", (*) => w.Hide())
    DarkTitle(w.Hwnd)
    return w
}

; Tabelle (neu) füllen; seen = ",1,4," → diese Zeilen (ohne Überschriften gezählt) mit ✓
ErwTableFill(lv, list, seen := "") {
    lv.Opt("-Redraw")
    lv.Delete()
    k := 0
    for b in list {
        lv.Add(, "", "—  " b.title "  —")
        for r in b.rows {
            k++
            lv.Add(, r.en (InStr(seen, "," k ",") ? "  ✓" : ""), r.de, ErwNum(r.min), ErwNum(r.max))
        }
    }
    lv.Opt("+Redraw")
}

; zeigen; ist das andere Min/Max-Fenster offen, daneben statt darüber
ErwShowBeside(w, other) {
    if IsObject(other) && DllCall("IsWindowVisible", "Ptr", other.Hwnd) {
        w.Show("AutoSize Hide")
        WinGetPos(&ox, &oy, &ow, &oh, other)
        WinGetPos(, , &ww, &wh, w)
        if (mon := ErwMonOf(ox + ow // 2, oy + oh // 2)) {
            MonitorGetWorkArea(mon, &mL, &mT, &mR, &mB)
            p := ErwBesidePos(ox, oy, ow, ww, wh, mL, mT, mR, mB)
            w.Show("x" p[1] " y" p[2] " AutoSize")
            return
        }
    }
    w.Show("AutoSize")
}

; rechts daneben, sonst links, sonst an den rechten Rand – immer ganz auf dem Bildschirm
ErwBesidePos(ox, oy, ow, ww, wh, mL, mT, mR, mB) {
    x := ox + ow + 8
    if (x + ww > mR)
        x := ox - ww - 8
    if (x < mL)
        x := mR - ww
    return [Max(mL, x), Max(mT, Min(oy, mB - wh))]
}

; Bildschirm, auf dem der Punkt liegt (0 = keiner)
ErwMonOf(x, y) {
    Loop MonitorGetCount() {
        MonitorGet(A_Index, &mL, &mT, &mR, &mB)
        if (x >= mL && x < mR && y >= mT && y < mB)
            return A_Index
    }
    return 0
}

; ---------------------------------------------------------------- Lesebereich (seit v2.5.7)
; Kasten auf dem Bildschirm, gelesen wird nur seine Innenfläche ([Bereich] Modus=manuell, Stats = x,y,w,h in
; Bildschirmpunkten; Lib und Hintergrund lesen das von dort). Die Innenfläche ist aus dem Fenster ausgeschnitten
; (SetWindowRgn): dort gehen Klicks und Texterkennung ins Spiel. Leiste oben = verschieben, ✕ = aus,
; Rand und Ecken = Größe. Nimmt nie den Fokus (WS_EX_NOACTIVATE). Während eines Laufs gehen auch Klicks auf den
; Rand durch (Pass, WS_EX_TRANSPARENT am WS_EX_LAYERED-Fenster). Tests überschreiben OnScreen.
class ErwBox {
    static G := ""
    static R := ""
    static Drag := ""
    static Fn := ""
    static Busy := false
    static B := 5
    static T := 24
    static MinW := 80
    static MinH := 60

    ; Schalter und Kasten wie in der .ini (Start, ↺ Neu laden)
    static Sync() {
        on := !Erweckung.AutoArea()
        SetToggle("erwbox", on)
        if on
            this.Show()
        else
            this.Hide()
    }

    static Switch(on) {
        SetToggle("erwbox", on)
        IniWrite(on ? "manuell" : "auto", Erweckung.IniPath, "Bereich", "Modus")
        if on {
            this.Show(), this.Save()
            SetInfo("Lesebereich an: gelesen wird nur im Kasten  ·  oben ziehen = verschieben, Rand/Ecke = Größe, ✕ = aus")
        } else {
            this.Hide()
            SetInfo("Lesebereich aus: der Tooltip wird wieder rund um die Maus gesucht")
        }
    }

    static Hide() {
        if IsObject(this.G)
            this.G.Hide()
    }

    ; gemerkte Innenfläche; liegt die Leiste auf keinem Bildschirm (mehr), ein Vorschlag mitten auf dem Hauptbildschirm
    static Rect() {
        p := StrSplit(Erweckung.Ini("Bereich", "Stats"), ",")
        r := []
        for v in p
            if (A_Index <= 4 && IsNumber(Trim(v)))
                r.Push(Integer(Trim(v)))
        if (r.Length = 4 && r[3] >= this.MinW && r[4] >= this.MinH && this.OnScreen(r))
            return r
        MonitorGetWorkArea(MonitorGetPrimary(), &l, &t, &rr, &bb)
        return [(l + rr) // 2 - 210, (t + bb) // 2 - 260, 420, 520]
    }

    static OnScreen(r) => ErwMonOf(r[1] + r[3] // 2, r[2] - this.T // 2) > 0

    static Show(r := "") {
        if !IsObject(this.G) {
            w := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08080000", "Vendetta Lesebereich")
            w.BackColor := CACC
            w.MarginX := 0, w.MarginY := 0
            w.SetFont("s9 bold c" CBG, "Segoe UI")
            w.lb := w.Add("Text", "x8 y4 w200 h18 BackgroundTrans", "LESEBEREICH")
            w.cx := w.Add("Text", "x0 y3 w22 h18 Center BackgroundTrans", "✕")
            DllCall("SetLayeredWindowAttributes", "ptr", w.Hwnd, "uint", 0, "uchar", 255, "uint", 2)
            this.G := w, this.Busy := false
        }
        this.Place(IsObject(r) ? r : this.Rect())
        r := this.R
        this.G.Show(Format("NA x{} y{} w{} h{}", r[1] - this.B, r[2] - this.T, r[3] + 2 * this.B, r[4] + this.T + this.B))
    }

    ; Fenster um die Innenfläche r = [x, y, w, h] legen und die Innenfläche ausschneiden
    static Place(r) {
        b := this.B, t := this.T, ow := r[3] + 2 * b, oh := r[4] + t + b      ; Fenster außen
        this.R := r
        gw := this.G
        DllCall("MoveWindow", "ptr", gw.Hwnd, "int", r[1] - b, "int", r[2] - t, "int", ow, "int", oh, "int", 1)
        gw.lb.Move(8, 4, Max(10, ow - 40), 18)
        gw.cx.Move(ow - 24, 3, 22, 18)
        rg := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", ow, "int", oh, "ptr")
        inner := DllCall("CreateRectRgn", "int", b, "int", t, "int", b + r[3], "int", t + r[4], "ptr")
        DllCall("CombineRgn", "ptr", rg, "ptr", rg, "ptr", inner, "int", 4)      ; RGN_DIFF
        DllCall("DeleteObject", "ptr", inner)
        DllCall("SetWindowRgn", "ptr", gw.Hwnd, "ptr", rg, "int", 1)             ; die Region gehört danach Windows
    }

    static Save() {
        if IsObject(this.R)
            IniWrite(this.R[1] "," this.R[2] "," this.R[3] "," this.R[4], Erweckung.IniPath, "Bereich", "Stats")
    }

    ; was liegt an der Stelle (x, y) im Fenster: move, close, l, r, b, lb, rb
    static Zone(x, y) {
        b := this.B, t := this.T, ow := this.R[3] + 2 * b, oh := this.R[4] + t + b, c := 16
        if (y < t)
            return x >= ow - 26 ? "close" : "move"
        if (y >= oh - b - c)
            return x < b + c ? "lb" : x >= ow - b - c ? "rb" : "b"
        return x < ow // 2 ? "l" : "r"
    }

    ; neue Innenfläche nach dem Ziehen um (dx, dy)
    static Calc(r, z, dx, dy) {
        x := r[1], y := r[2], w := r[3], h := r[4]
        if (z = "move")
            x += dx, y += dy
        if (z = "r" || z = "rb")
            w := Max(this.MinW, w + dx)
        if (z = "l" || z = "lb")
            nw := Max(this.MinW, w - dx), x += w - nw, w := nw
        if (z = "b" || z = "lb" || z = "rb")
            h := Max(this.MinH, h + dy)
        return [x, y, w, h]
    }

    ; Linksklick auf Leiste oder Rand: ✕ schaltet ab, sonst wird gezogen, bis die Taste los ist
    static Down(wp, lp, msg, hwnd) {
        if (!IsObject(this.G) || hwnd != this.G.Hwnd || this.Busy)
            return
        z := this.Zone(lp << 48 >> 48, lp << 32 >> 48)
        if (z = "close") {
            SetTimer(() => this.Switch(false), -1)
            return 0
        }
        CoordMode("Mouse", "Screen")
        MouseGetPos(&mx, &my)
        this.Drag := {z: z, mx: mx, my: my, r: this.R.Clone()}
        if !IsObject(this.Fn)
            this.Fn := ObjBindMethod(this, "Track")
        SetTimer(this.Fn, 10)
        return 0
    }

    static Track() {
        d := this.Drag
        if (!IsObject(d) || !GetKeyState("LButton", "P")) {
            SetTimer(this.Fn, 0)
            if IsObject(d)
                this.Drag := "", this.Save()
            return
        }
        CoordMode("Mouse", "Screen")
        MouseGetPos(&mx, &my)
        r := this.Calc(d.r, d.z, mx - d.mx, my - d.my)
        if (r[1] != this.R[1] || r[2] != this.R[2] || r[3] != this.R[3] || r[4] != this.R[4])
            this.Place(r)
    }

    ; während eines Laufs: Klicks gehen durch den Kasten ins Spiel, Leiste zeigt "läuft"
    static Pass(on) {
        if (!IsObject(this.G) || on = this.Busy)
            return
        this.Busy := on
        h := this.G.Hwnd
        ex := DllCall("GetWindowLongPtr", "ptr", h, "int", -20, "ptr")
        DllCall("SetWindowLongPtr", "ptr", h, "int", -20, "ptr", on ? ex | 0x20 : ex & ~0x20)
        this.G.lb.Text := on ? "LESEBEREICH  ·  läuft" : "LESEBEREICH"
    }

    ; passender Mauszeiger über Leiste, Rand und Ecken
    static Cursor(wp, lp, msg, hwnd) {
        static ids := Map("move", 32646, "close", 32649, "l", 32644, "r", 32644, "b", 32645, "rb", 32642, "lb", 32643)
        if (!IsObject(this.G) || wp != this.G.Hwnd || !IsObject(this.R))
            return
        CoordMode("Mouse", "Screen")
        MouseGetPos(&mx, &my)
        z := this.Zone(mx - (this.R[1] - this.B), my - (this.R[2] - this.T))
        DllCall("SetCursor", "ptr", DllCall("LoadCursor", "ptr", 0, "ptr", ids[z], "ptr"))
        return 1
    }
}

; Knöpfe in den Listen: das andere Fenster zeigen (ist es schon offen, nur nach vorne holen)
ErwRangesOpen() {
    if IsObject(erwRg) && DllCall("IsWindowVisible", "Ptr", erwRg.Hwnd) {
        try WinActivate(erwRg)
    } else
        ErwRanges()
}

ErwHoelleOpen() {
    if IsObject(erwHl) && DllCall("IsWindowVisible", "Ptr", erwHl.Hwnd) {
        try WinActivate(erwHl)
    } else
        ErwHoelle()
}

; vor Lauf und Test ausblenden: die Texterkennung soll die Liste nicht mitlesen
ErwRangesHide() {
    if IsObject(erwChWin)
        erwChWin.Hide()
    if IsObject(erwRg)
        erwRg.Hide()
    if IsObject(erwHl)
        erwHl.Hide()
    if IsObject(erwWf) && DllCall("IsWindowVisible", "Ptr", erwWf.Hwnd) {
        WfApply()                  ; gerade Getipptes noch übernehmen
        erwWf.Hide()
    }
}

; Min/Max-Liste der Höllen-Waffen (Lv 195) als Tabelle wie F7; nochmal oder Esc schließt
ErwHoelle(*) {
    global erwHl
    if IsObject(erwHl) && DllCall("IsWindowVisible", "Ptr", erwHl.Hwnd) {
        erwHl.Hide()
        return
    }
    if Erweckung.Running {
        SetInfo("Die Min/Max-Liste gibt es erst nach dem Lauf – sie könnte sonst mitgelesen werden.")
        return
    }
    if !IsObject(erwHl)
        erwHl := ErwBuildHoelle("+Owner" g.Hwnd)
    ErwShowBeside(erwHl, erwRg)
}

ErwBuildHoelle(opt) {
    t := HoelleTypes()[erwHlType]
    w := ErwTableWin(opt, "Vendetta Min/Max – Höllen-Waffen", "MIN/MAX-WERTE – HÖLLEN-WAFFEN (LV 195)", t.list, HlFoot(t)
        , "☰  Min/Max erstes Item" (erwRgKey != "" ? "  ·  " KeyLabel(erwRgKey) : ""), ErwRangesOpen
        , HlPickText(t), HlPick, HlRowsMax())
    ErwTableFill(w.lv, t.list, t.seen)
    return w
}

; Fußtext: Stand des Waffentyps (gesehen/vermutet) und kurze Erklärung
HlFoot(t) {
    return t.note "`nNur Identifikation. „eine davon“: höchstens eine Zeile im Tooltip.`n"
        . "Zeilen mit + gehören zum Effekt darüber und kommen zusammen."
}

; Text im Menü und auf der Auswahl über der Tabelle
HlLabel(t) => t.name "  –  " t.item "  (" (t.tips ? t.tips (t.tips = 1 ? " Tooltip" : " Tooltips") : "vermutet") ")"
HlPickText(t) => "  Waffe:  " HlLabel(t) "   ▾"

; Waffentyp wählen: Menü an der Maus wie bei der Instanzen-Auswahl
HlPick() {
    HlMenu().Show()
}

HlMenu() {
    m := Menu()
    for i, t in HoelleTypes() {
        if t.sep
            m.Add()
        m.Add(HlLabel(t), HlChoose.Bind(i))
        if (i = erwHlType)
            m.Check(HlLabel(t))
    }
    return m
}

; anderen Waffentyp zeigen (gemerkt, bis Vendetta beendet wird)
HlChoose(i, *) {
    global erwHlType := i
    if !IsObject(erwHl)
        return
    t := HoelleTypes()[i]
    SetTxt(erwHl.pick, HlPickText(t))
    SetTxt(erwHl.foot, HlFoot(t))
    ErwTableFill(erwHl.lv, t.list, t.seen)
}

; ============================================================================
; Waffen-Modus (seit v2.5.11): Höllen-Waffen Lv 195, Seite 10 Auswahl „Waffe“. Gelesen wird die Identifikation, gewertet mit
; den Bereichen des Waffentyps (HoelleTypes). Das Fenster „Wunsch-Stats“ zeigt je Gruppe alle möglichen Zeilen zum Anhaken
; und schreibt daraus normale Zielzeilen: "[Zusatz] M. Ignore|M. Abw. ign. >= 480" (eine Zeile je Gruppe reicht),
; "[Effekt:2] Int. %|Intelligenz % >= 7" (gleiche Nummer = gehört zum selben Effekt). Wertung: Lib, „Waffen-Modus“.
; .ini: [Ziele] Waffe = Typ (leer = Modus aus), Waffentyp = zuletzt gewählter Typ, [Arten] Waffe <Typ> = Ziele je Typ.
; ============================================================================
WfIdx() {
    name := Erweckung.Ini("Ziele", "Waffentyp", "1H Stab")
    for i, t in HoelleTypes()
        if (t.name = name)
            return i
    return 1
}

WfType() => HoelleTypes()[WfIdx()]
WfKey() => "Waffe " WfType().name

; Soul-Slots, die dieser Waffentyp höchstens hat
WfSlots(t) => RegExMatch(t.name, "^(2H|Speer|Bogen|Armbrust)") ? 4 : 2

; Tabelle eines Typs als flache Liste: [{grp, part, en, de, min, max, extra}]
; grp "" = Grundwerte (immer da), part = Nummer des Effekts, extra = gehört zur Zeile darüber
WfRows(t) {
    out := []
    for b in t.list {
        f := StrSplit(b.title, " – "), grp := f.Length > 1 ? f[1] : "", nr := 0
        for r in b.rows {
            extra := SubStr(r.en, 1, 4) = "  + "
            if (grp = "Effekt" && !extra)
                nr++
            out.Push({grp: grp, part: grp = "Effekt" ? String(nr) : "", en: LTrim(r.en, " +"), de: LTrim(r.de, " +"), min: r.min, max: r.max, extra: extra})
        }
    }
    return out
}

; Effekt-Gruppe eines Waffentyps in den Spieldateien (RandomItemOptionResource)
WfEffGroup(t) => t.name = "1H Stab" ? 372 : t.name = "2H Stab" ? 371 : t.name = "Schild (Spiegel)" ? 380 : t.name = "Schild" ? 375
    : t.name = "Dolch" || SubStr(t.name, 1, 2) = "1H" ? 370 : 369

; Nummer und Werte aller Effekte eines Waffentyps: Map("700132" -> [["Int.", 48], ["Int. %", 8]]). Steht hinter dem Effekt
; die Nummer ("[ID:700132]"), ist er damit eindeutig, auch wenn die Texterkennung "+8%" nicht lesen kann.
WfEffects(t) {
    static e := ""
    if !IsObject(e) {
        e := Map()
        e[369] := "700001:Strength=40|Vitality=40|HP Regen %=50;700002:P. Atk %=4|Strength=100;700003:Critical Rate=10|Strength=50|Atk Spd=6;700004:All Stats=20;"
            . "700005:Dexterity %=6;700006:Dexterity %=4|Agility %=4|Agility+Dexterity=50;700014:Strength=44|Vitality=44|HP Regen %=55;700015:P. Atk %=5|Strength=110;"
            . "700016:Critical Rate=11|Strength=55|Atk Spd=6.6;700017:All Stats=22;700018:Dexterity %=7;700019:Dexterity %=5|Agility %=5|Agility+Dexterity=55;"
            . "700027:Strength=48|Vitality=48|HP Regen %=60;700028:P. Atk %=6|Strength=120;700029:Critical Rate=12|Strength=60|Atk Spd=7.2;700030:All Stats=24;"
            . "700031:Dexterity %=8;700032:Dexterity %=6|Agility %=6|Agility+Dexterity=60"
        e[370] := "700008:Strength=20|Vitality=20|HP Regen %=25;700009:Strength+Int.=15|M. Atk %=2|P. Atk %=1;700010:All Stats=12;"
            . "700012:Critical Rate=5|Strength=25|Atk Spd=3;700021:Strength=22|Vitality=22|HP Regen %=27;700022:Strength+Int.=16.5|M. Atk %=3|P. Atk %=2;"
            . "700023:All Stats=13.2;700025:Critical Rate=5.5|Strength=27.5|Atk Spd=3.3;700034:Strength=24|Vitality=24|HP Regen %=30;"
            . "700035:Strength+Int.=18|M. Atk %=4|P. Atk %=3;700036:All Stats=14.4;700038:Critical Rate=6|Strength=30|Atk Spd=3.6"
        e[371] := "700007:Int.=70|MP Regen %=40;700020:Int.=77|MP Regen %=44;700033:Int.=84|MP Regen %=48"
        e[372] := "700011:Int.=35|MP Regen %=20;700013:Int.=35|Int. %=4;700024:Int.=38.5|MP Regen %=22;700026:Int.=38.5|Int. %=5;700037:Int.=42|MP Regen %=24;"
            . "700039:Int.=42|Int. %=6;700130:Int.=46|Int. %=7;700132:Int.=48|Int. %=8;701037:Int.=46.2|MP Regen %=26;701038:Int.=50.8|MP Regen %=28"
        e[375] := "700134:Strength=20|Vitality=20|HP Regen %=25;700135:Strength+Int.=15|M. Atk %=2|P. Atk %=1;700136:All Stats=12;"
            . "700137:Critical Rate=5|Strength=25|Atk Spd=3;700138:Strength=22|Vitality=22|HP Regen %=27;700139:Strength+Int.=16.5|M. Atk %=3|P. Atk %=2;"
            . "700140:All Stats=13.2;700141:Critical Rate=5.5|Strength=27.5|Atk Spd=3.3;700142:Strength=24|Vitality=24|HP Regen %=30;"
            . "700143:Strength+Int.=18|M. Atk %=4|P. Atk %=3;700144:All Stats=14.4;700145:Critical Rate=6|Strength=30|Atk Spd=3.6"
        e[380] := "700011:Int.=35|MP Regen %=20;700013:Int.=35|Int. %=4;700024:Int.=38.5|MP Regen %=22;700026:Int.=38.5|Int. %=5;700037:Int.=42|MP Regen %=24;"
            . "700039:Int.=42|Int. %=6;700124:Int.=40|Int. %=4;700125:Int.=40|Wisdom %=4|M. Atk %=1;700126:Int.=42|Int. %=5;700127:Int.=42|Wisdom %=5|M. Atk %=2;"
            . "700128:Int.=44|Int. %=6;700129:Int.=44|Wisdom %=6|M. Atk %=3;700130:Int.=46|Int. %=7;700131:Int.=46|Wisdom %=7|M. Atk %=4;700132:Int.=48|Int. %=8;"
            . "700133:Int.=48|Wisdom %=8|M. Atk %=5;700313:Int.=35|Wisdom %=4;700326:Int.=38.5|Wisdom %=5;700339:Int.=42|Wisdom %=6"
    }
    out := Map()
    for one in StrSplit(e[WfEffGroup(t)], ";") {
        f := StrSplit(one, ":"), vals := []
        for p in StrSplit(f[2], "|")
            k := StrSplit(p, "="), vals.Push([k[1], Number(k[2])])
        out[f[1]] := vals
    }
    return out
}

; Waffen-Modus in der Lib an- oder ausschalten
WfUse(on) {
    t := WfType()
    Erweckung.SetWeapon(on ? t.name : "", WfSlots(t), on ? WfRows(t) : "", on ? WfEffects(t) : "")
}

; beim Laden der Seite: Stand aus der .ini
WfLoad() {
    name := Erweckung.Ini("Ziele", "Waffe", "")
    if (name != "" && name != Erweckung.Ini("Ziele", "Waffentyp", ""))
        IniWrite(name, Erweckung.IniPath, "Ziele", "Waffentyp")
    if !IsObject(Erweckung.Weapon) || name != Erweckung.Weapon.name
        WfUse(name != "")
}

; gespeicherte Ziele dieses Waffentyps, sonst ein Startwert (Angriff bei 80 %)
WfTargets() {
    s := Erweckung.ParseSet("", IniRead(Erweckung.IniPath, "Arten", WfKey(), ""))
    if IsObject(s) && s.targets.Length
        return s
    r := WfRows(WfType())[1]
    return {mode: "alle", min: 2, targets: [WfLine(r, WfHint(r), r.max)]}
}

; Vorschlag für Min: 80 % des Bereichs, rund
WfHint(r) {
    span := r.max - r.min, stp := span >= 100 ? 10 : span >= 12 ? 1 : span >= 2 ? 0.5 : 0.1
    v := Round(Round((r.min + span * 0.8) / stp) * stp, 1)
    return Max(r.min, Min(r.max, v))
}

; Zielzeile zu einer Tabellenzeile
WfLine(r, lo, hi, must := false) {
    f := (v) => Format("{:g}", v)
    return (must ? "!" : "") (r.grp = "" ? "" : "[" r.grp (r.part = "" ? "" : ":" r.part) "] ") r.en "|" r.de " "
        . (hi >= r.max ? ">= " f(lo) : lo = hi ? "= " f(lo) : "= " f(lo) "-" f(hi))
}

; Tabellenzeile zu einer zerlegten Zielzeile ("" = keine)
WfFind(p, rows) {
    en := Trim(StrSplit(p.name, "|")[1])
    for r in rows
        if (r.en = en && r.grp = p.grp && (p.part = "" || r.part = p.part))
            return r
    return ""
}

; [Text, Bereich] für die Zielliste auf Seite 10, "" = keine Waffen-Zeile
WfRowText(p) {
    if !(erwArt = "Waffe" && IsObject(Erweckung.Weapon))
        return ""
    r := WfFind(p, Erweckung.Weapon.rows)
    if !IsObject(r)
        return ""
    hi := p.op = "bis" ? p.max : p.op = ">=" ? Max(r.max, p.val) : p.val, lo := p.op = "<=" ? r.min : p.val
    return [(r.grp = "" ? "" : r.grp (r.part = "" ? "" : " " r.part) ":  ") r.en "  ·  " r.de
        , lo = hi ? ErwShort(lo) : ErwShort(lo) " - " ErwShort(hi)]
}

; ------------------------------------------------------------------ Fenster „Wunsch-Stats“
WfOpen(*) {
    global erwWf
    if Erweckung.Running {
        SetInfo("Die Wunsch-Stats lassen sich erst nach dem Lauf ändern.")
        return
    }
    if erwArt != "Waffe"
        return
    if IsObject(erwWf) && erwWf.typ = WfType().name && DllCall("IsWindowVisible", "Ptr", erwWf.Hwnd) {
        try WinActivate(erwWf)
        return
    }
    if !IsObject(erwWf) || erwWf.typ != WfType().name
        WfRebuild()
    WfSync()
    WfShow(erwWf)
}

; mitten über dem Hauptfenster, immer ganz auf dem Bildschirm
WfShow(w) {
    w.Show("AutoSize Hide")
    WinGetPos(&gx, &gy, &gw, &gh, g)
    WinGetPos(, , &ww, &wh, w)
    if w.HasOwnProp("at")
        x := w.at[1], y := w.at[2]
    else
        x := gx + (gw - ww) // 2, y := gy + (gh - wh) // 2
    if (mon := ErwMonOf(gx + gw // 2, gy + gh // 2)) {
        MonitorGetWorkArea(mon, &mL, &mT, &mR, &mB)
        x := Max(mL, Min(x, mR - ww)), y := Max(mT, Min(y, mB - wh))
    }
    w.Show("x" x " y" y " AutoSize")
}

; Fenster (neu) bauen: jeder Waffentyp hat andere Zeilen
WfRebuild() {
    global erwWf
    was := ""
    if IsObject(erwWf) {
        if DllCall("IsWindowVisible", "Ptr", erwWf.Hwnd) {
            WinGetPos(&x, &y, , , erwWf)
            was := [x, y]
        }
        for h in erwWf.hot {
            if hotMap.Has(h)
                hotMap.Delete(h)
            if tips.Has(h)
                tips.Delete(h)
        }
        erwWf.Destroy()
    }
    erwWf := WfBuild("+Owner" g.Hwnd)
    if IsObject(was)
        erwWf.at := was
    return IsObject(was)
}

WfBuild(opt) {
    t := WfType(), colW := 514
    w := Gui(opt " -MinimizeBox -MaximizeBox", "Vendetta Wunsch-Stats")
    w.typ := t.name, w.hot := [], w.lines := [], w.more := []
    w.BackColor := CBG
    w.SetFont("s10 c" CTXT, "Segoe UI")
    w.MarginX := 14, w.MarginY := 12
    Txt(x, y, wd, h, s, fg := "", bg := "", o := "") => w.Add("Text", Format("x{} y{} w{} h{} +0x200 {} c{} Background{}", x, y, wd, h, o, fg = "" ? CTXT : fg, bg = "" ? CBG : bg), StrReplace(s, "&", "&&"))
    Knob(x, y, wd, h, s, fn, bg := "", o := "Center", fg := "") {
        c := Txt(x, y, wd, h, s, fg, bg = "" ? CPANEL2 : bg, "+0x100 " o)
        c.bg := bg = "" ? CPANEL2 : bg
        hotMap[c.Hwnd] := c, w.hot.Push(c.Hwnd)
        c.OnEvent("Click", fn)
        return c
    }
    Fld(x, y, wd) {
        c := w.Add("Edit", Format("x{} y{} w{} h22 Center -E0x200 +Border c{} Background{}", x, y, wd, CTXT, CEDIT))
        DarkCtl(c)
        return c
    }
    Txt(14, 8, 600, 26, "WUNSCH-STATS  ·  HÖLLEN-WAFFEN (LV 195)", "FFFFFF").SetFont("s11 bold")
    w.pick := Knob(14, 40, 514, 30, "  Waffe:  " t.name "  –  " t.item "   ▾", (*) => WfMenu().Show(), CFIELD, "")
    Tip(w.pick, "Waffentyp wählen. Jeder Typ behält seine eigenen Wunsch-Stats.")
    ok := t.tips > 0
    Txt(540, 40, 300, 30, ok ? "✓  an " t.tips (t.tips = 1 ? " Tooltip" : " Tooltips") " geprüft" : "Werte vermutet, noch kein Tooltip", ok ? CGREEN : CYELLOW)
    Txt(868, 40, 130, 30, "Min. Soul-Slots", CMUTED, , "Right")
    w.slots := Fld(1008, 44, 46)
    w.slots.OnEvent("Change", (*) => WfTouch())
    w.sMax := WfSlots(t), w.slotN := 0
    Tip(w.slots, "So viele leere Slots muss die Waffe mindestens haben. 0 = egal, höchstens " w.sMax ".")
    ; Karten: links alle Gruppen, rechts der Effekt und was daraus gesucht wird
    note := Map("", "immer da – jeder Haken muss passen", "Effekt", "nur einer davon – mehrere Effekte = einer reicht")
    all := WfRows(t), x := 14, y := 82, yR := 82
    for b in t.list {
        f := StrSplit(b.title, " – "), grp := f.Length > 1 ? f[1] : "", mine := []
        for r in all
            if (r.grp = grp)
                mine.Push(r)
        right := grp = "Effekt"
        cx := right ? x + colW + 12 : x, cy := right ? yR : y, gaps := 0
        for i, r in mine
            gaps += (right && i > 1 && !r.extra) ? 7 : 0
        ch := 32 + mine.Length * 25 + gaps + 8
        w.Add("Text", Format("x{} y{} w{} h{} Background{}", cx, cy, colW, ch, CROW))
        w.SetFont("s9 bold")
        head := Txt(cx + 10, cy + 4, 90, 24, f[1], "FFFFFF", CROW)
        w.SetFont("s9 norm")
        Txt(cx + 100, cy + 4, 290, 24, note.Has(grp) ? note[grp] : "nur eine Zeile davon – ein Haken reicht", CMUTED, CROW)
        Txt(cx + 396, cy + 4, 52, 24, "Min", CMUTED, CROW, "Center")
        Txt(cx + 454, cy + 4, 52, 24, "Max", CMUTED, CROW, "Center")
        ry := cy + 32
        for i, r in mine {
            if (right && i > 1 && !r.extra) {
                w.Add("Text", Format("x{} y{} w{} h1 Background{}", cx + 10, ry + 2, colW - 20, CBORD))
                ry += 7
            }
            o := {r: r, on: false, must: false, line: ""}
            o.lbl := (r.extra ? "     +  " : "  ") r.de "  ·  " r.en
            o.box := Knob(cx + 8, ry, 270, 23, "☐" o.lbl, WfTick.Bind(o), CROW, "")
            Txt(cx + 282, ry, 106, 23, ErwNum(r.min) " – " ErwNum(r.max), CMUTED, CROW, "Right")
            o.lo := Fld(cx + 396, ry, 52), o.hi := Fld(cx + 454, ry, 52)
            o.lo.OnEvent("Change", WfTyped.Bind(o)), o.hi.OnEvent("Change", WfTyped.Bind(o))
            w.lines.Push(o)
            ry += 25
        }
        if right
            yR := cy + ch + 10
        else
            y := cy + ch + 10
    }
    ; was daraus gesucht wird
    hSum := Max(120, y - 10 - yR), cx := x + colW + 12
    w.Add("Text", Format("x{} y{} w{} h{} Background{}", cx, yR, colW, hSum, CROW))
    w.SetFont("s9 bold")
    Txt(cx + 10, yR + 4, 200, 24, "So wird gesucht", "FFFFFF", CROW)
    w.SetFont("s9 norm")
    w.sum := w.Add("Text", Format("x{} y{} w{} h{} c{} Background{}", cx + 10, yR + 32, colW - 20, hSum - 40, CTXT, CROW))
    yB := Max(y, yR + hSum + 10)
    w.SetFont("s10 norm")
    Knob(14, yB, 170, 32, "Alle abwählen", (*) => WfNone(), , , CREDTXT)
    Txt(196, yB, 600, 32, "Änderungen gelten sofort und stehen in der Zielliste.", CMUTED)
    Knob(884, yB, 170, 32, "Fertig", (*) => w.Hide(), CACC, , "04262C").SetFont("bold")
    w.OnEvent("Escape", (*) => w.Hide())
    w.OnEvent("Close", (*) => w.Hide())
    DarkTitle(w.Hwnd)
    return w
}

; Menü der Waffentypen, wie bei der Min/Max-Liste
WfMenu() {
    m := Menu(), cur := WfIdx()
    for i, t in HoelleTypes() {
        if t.sep
            m.Add()
        m.Add(HlLabel(t), WfSwitch.Bind(i))
        if (i = cur)
            m.Check(HlLabel(t))
    }
    return m
}

; anderer Waffentyp: seine eigenen Ziele laden, Fenster neu bauen
WfSwitch(i, *) {
    global erwUndo
    if Erweckung.Running {
        SetInfo("Erst die Erweckung stoppen.")
        return
    }
    if (i = WfIdx())
        return
    SetTimer(WfApply, 0)
    WfKeep()
    IniWrite(HoelleTypes()[i].name, Erweckung.IniPath, "Ziele", "Waffentyp")
    WfUse(true)
    erwUndo := ""
    ErwApplySet(WfTargets())
    ErwShowArt()
    if IsObject(erwWf) && WfRebuild() {
        WfSync()
        WfShow(erwWf)
    }
    SetInfo("Waffe: " WfType().name " (" WfType().item ")")
}

; Ziele des gewählten Typs für später merken
WfKeep() {
    lines := ErwTargetLines()
    if lines.Length
        Erweckung.SaveArtTargets(WfKey(), sel["erwmode"], edErwMin.Value, lines)
}

; Haken setzen oder wegnehmen
WfTick(o, *) {
    WfSet(o, !o.on)
    WfApply()
}

; on = Haken; ohne Werte kommt der Vorschlag in die Felder
WfSet(o, on, lo := "", hi := "") {
    global wfBusy
    o.on := on
    wfBusy := true
    lo := !on ? "" : lo != "" ? lo : WfHint(o.r), hi := !on ? "" : hi != "" ? hi : o.r.max
    if (o.lo.Value != ErwPlain(lo))
        o.lo.Value := ErwPlain(lo)
    if (o.hi.Value != ErwPlain(hi))
        o.hi.Value := ErwPlain(hi)
    wfBusy := false
    SetTxt(o.box, StrReplace((on ? "☑" : "☐") o.lbl, "&", "&&"))
    SetColor(o.box, on ? CSEL : CROW, on ? "FFFFFF" : CTXT)
    WfRed(o, false)
}

; Feld geändert: tippen setzt auch den Haken
WfTyped(o, *) {
    if wfBusy
        return
    if (!o.on && Trim(o.lo.Value o.hi.Value) != "") {
        o.on := true
        SetTxt(o.box, StrReplace("☑" o.lbl, "&", "&&"))
        SetColor(o.box, CSEL, "FFFFFF")
    }
    WfTouch()
}

WfTouch() {
    if !wfBusy
        SetTimer(WfApply, -500)
}

; ungültige Eingabe rot
WfRed(o, bad) {
    o.lo.SetFont("c" (bad ? CREDTXT : CTXT)), o.hi.SetFont("c" (bad ? CREDTXT : CTXT))
}

; Zahl aus einem Feld: "14,5" und "14.5" = 14,5, "1.300" = 1300 (drei Nachkommastellen gibt es nicht). "" = leer, "x" = ungültig
WfNum(s) {
    s := RegExReplace(StrReplace(Trim(s), ",", "."), "^(\d{1,3})\.(\d{3})(\.\d+)?$", "$1$2$3")
    return s = "" ? "" : IsNumber(s) && s >= 0 ? Number(s) : "x"
}

; Haken und Felder -> Zielzeilen
WfApply() {
    global wfBusy
    SetTimer(WfApply, 0)
    w := erwWf
    if !IsObject(w) || Erweckung.Running || erwArt != "Waffe"
        return
    out := [], bad := ""
    for o in w.lines {
        if !o.on {
            o.line := ""
            continue
        }
        r := o.r, lo := WfNum(o.lo.Value), hi := WfNum(o.hi.Value)
        why := lo = "x" || hi = "x" ? "bitte eine Zahl eintragen" : lo != "" && lo > r.max ? "geht nur bis " ErwNum(r.max)
            : hi != "" && hi < r.min ? "fängt erst bei " ErwNum(r.min) " an" : lo != "" && hi != "" && lo > hi ? "Min ist größer als Max" : ""
        WfRed(o, why != "")
        if (why = "")
            o.line := WfLine(r, lo = "" ? r.min : lo, hi = "" ? r.max : hi, o.must)
        else
            bad := r.de ": " why
        if (o.line != "")                       ; ungültig: so lange gilt die letzte gültige Eingabe
            out.Push(o.line)
    }
    n := WfNum(w.slots.Value)
    sBad := n = "x" || (n != "" && (n != Integer(n) || n > w.sMax))
    w.slots.SetFont("c" (sBad ? CREDTXT : CTXT))
    if sBad
        bad := "Soul-Slots: 0 bis " w.sMax
    else
        w.slotN := n = "" ? 0 : Integer(n)
    if (w.slotN > 0)
        out.Push("Slots >= " w.slotN)
    for l in w.more
        out.Push(l)
    if (Erweckung.List(out, "`n") != Erweckung.List(ErwTargetLines(), "`n")) {
        ErwRemember()
        wfBusy := true
        try ErwSetLines(out)
        wfBusy := false
        ErwCommit(out.Length ? "Wunsch-Stats gespeichert" : "")
    }
    WfSum(bad)
}

; Zielzeilen -> Haken und Felder (beim Öffnen, nach Rückgängig, Entfernen, Leeren)
WfSync() {
    global wfBusy
    w := erwWf
    if !IsObject(w) || w.typ != WfType().name
        return
    SetTimer(WfApply, 0)
    got := Map(), more := [], n := 0
    for l in ErwTargetLines() {
        p := Erweckung.SplitLine(ErwBare(l)), hit := ""
        if IsObject(p) {
            s := Erweckung.StatOf(StrSplit(p.name, "|")[1])
            if (IsObject(s) && s.en = "Slots" && p.op = ">=" && n = 0) {
                n := Integer(p.val)
                continue
            }
            r := p.op = "<=" ? "" : WfFind(p, Erweckung.Weapon.rows)
            if IsObject(r)
                for o in w.lines
                    if (o.r.en = r.en && o.r.grp = r.grp && o.r.part = r.part && !got.Has(o))
                        hit := o
        }
        if !IsObject(hit) {
            more.Push(l)                       ; von Hand geschriebene Zeile: bleibt, wie sie ist
            continue
        }
        got[hit] := 1, hit.must := ErwIsMust(l), hit.line := l
        WfSet(hit, true, p.val, p.op = "bis" ? p.max : p.op = "=" ? p.val : hit.r.max)
    }
    for o in w.lines
        if !got.Has(o) {
            o.must := false, o.line := ""
            if (o.on || o.lo.Value != "" || o.hi.Value != "")
                WfSet(o, false)
        }
    w.more := more
    wfBusy := true, w.slotN := n
    if (w.slots.Value != String(n))
        w.slots.Value := n
    w.slots.SetFont("c" CTXT)
    wfBusy := false
    WfSum()
}

WfNone() {
    global wfBusy
    for o in erwWf.lines
        if o.on
            WfSet(o, false)
    erwWf.more := []
    wfBusy := true
    erwWf.slots.Value := 0
    wfBusy := false
    WfApply()
}

; Klartext: was der Bot sucht
WfSum(bad := "") {
    txt := ""
    if !erwRows.Length
        txt := "Noch nichts angehakt. Zum Starten mindestens eine Zeile wählen."
    else
        try {
            tg_ := Erweckung.ReadTargets(), any := sel["erwmode"] = "mindestens"
            for u in Erweckung.Units(tg_) {
                one := ""
                for p in u.parts {
                    s := ""
                    for i in p
                        s .= (s = "" ? "" : "  +  ") Erweckung.GoalShort(tg_[i])
                    one .= (one = "" ? "" : "   oder   ") s
                }
                txt .= (txt = "" ? "" : "`n") (u.grp = "" ? "•  " : "•  " u.grp ":  ") one
            }
            txt := (any ? "Anhalten, sobald mindestens " edErwMin.Value " davon passen:" : "Anhalten, wenn alles davon passt:") "`n" txt
            if (m := Erweckung.CheckTargets(tg_)) != ""
                bad := bad = "" ? m : bad
        }
    if bad != ""
        txt := "⚠  " bad "`n`n" txt
    SetTxt(erwWf.sum, StrReplace(txt, "&", "&&"))
    erwWf.sum.SetFont("c" (bad != "" ? CYELLOW : CTXT))
}

; Min/Max-Liste der Höllen-Waffen (Lv 195) je Waffentyp für das Fenster Shift+F7, Tabellen wie Erweckung.RangeList().
; Erzeugt mit scratchpad\hoelle_typen.js + hoelle_tab2.js aus den Spieldateien. Die Gruppen je Typ folgen dem Aufbau
; der Spieldateien (dort steht nicht, welches Item welche Gruppe nutzt). Geprüft an den Tooltips des Nutzers (07.12.2026):
; seen = Nummern der Zeilen (ohne Überschriften) mit Wert aus einem Tooltip, in der Tabelle mit ✓.
HoelleTypes() {
    static hlAll := 0
    if IsObject(hlAll)
        return hlAll
    l1 := [{title: "Grundwerte", rows: HlRows("M. Atk|M. Ang.|642.6|1460.8"
            , "Critical Power|Krit. Trefferstärke|12.5|26")}
        , {title: "Zusatz – eine Zeile davon", rows: HlRows("M. Atk (2. Zeile)|M. Ang. (2. Zeile)|73|150.8"
            , "M. Ignore|M. Abw. ign.|356.4|514.8"
            , "M. Acc|M. Genauigkeit|81|287.8"
            , "Cast Spd|Zaubergeschw.|3.6|11.7")}
        , {title: "Abwehr – eine davon", rows: HlRows("P. Def|P. Abwehr|387|836.6"
            , "M. Def|M. Abwehr|462|1158.3"
            , "Evasion|Reflex|68.4|112.3"
            , "Magic Resist|M. Resistenz|68.4|112.3")}
        , {title: "LP/MP/Krit. – eine davon", rows: HlRows("MAX HP|Max. LP|1215|1755"
            , "MAX MP|Max. Mana|675|1053"
            , "HP Regen|LP-Regeneration|162|262.1"
            , "MP Regen|MP-Regeneration|135|227"
            , "Critical Rate|Krit. Trefferrate|1.8|7")}
        , {title: "Effekt – einer davon", rows: HlRows("Int.|Intelligenz|35|50.8"
            , "  + MP Regen %|  + MP-Regeneration %|20|28"
            , "Int.|Intelligenz|35|48"
            , "  + Int. %|  + Intelligenz %|4|8")}]
    l2 := [{title: "Grundwerte", rows: HlRows("M. Atk|M. Ang.|755|1717.3"
            , "Critical Power|Krit. Trefferstärke|25|52")}
        , {title: "Zusatz – eine Zeile davon", rows: HlRows("M. Atk (2. Zeile)|M. Ang. (2. Zeile)|146|301.6"
            , "M. Ignore|M. Abw. ign.|396|572"
            , "M. Acc|M. Genauigkeit|90|321.1"
            , "Cast Spd|Zaubergeschw.|5|14.3")}
        , {title: "Abwehr – eine davon", rows: HlRows("P. Def|P. Abwehr|258|371.8"
            , "Evasion|Reflex|77|127.3")}
        , {title: "M. Abwehr – eine davon", rows: HlRows("M. Def|M. Abwehr|308|514.8"
            , "Magic Resist|M. Resistenz|77|126.1")}
        , {title: "LP/MP/Krit. – eine davon", rows: HlRows("MAX HP|Max. LP|1350|1950"
            , "MAX MP|Max. Mana|750|1170"
            , "HP Regen|LP-Regeneration|180|292.5"
            , "MP Regen|MP-Regeneration|150|253.5"
            , "Critical Rate|Krit. Trefferrate|1|5.2")}
        , {title: "Effekt – einer davon", rows: HlRows("Int.|Intelligenz|70|84"
            , "  + MP Regen %|  + MP-Regeneration %|40|48")}]
    l3 := [{title: "Grundwerte", rows: HlRows("P. Atk|P. Ang.|398.5|906.8"
            , "Critical Power|Krit. Trefferstärke|12.5|26")}
        , {title: "Zusatz – eine Zeile davon", rows: HlRows("P. Atk (2. Zeile)|P. Ang. (2. Zeile)|128|230.1"
            , "P. Ignore|P. Abw. ign.|258|364"
            , "Accuracy|Genauigkeit|45|159.9"
            , "Atk Spd|Ang. Geschw.|2|6.5")}
        , {title: "Abwehr – eine davon", rows: HlRows("P. Def|P. Abwehr|129|185.9"
            , "Evasion|Reflex|38|62.4")}
        , {title: "LP/MP/Krit. – eine davon", rows: HlRows("MAX HP|Max. LP|1215|1755"
            , "MAX MP|Max. Mana|675|1053"
            , "HP Regen|LP-Regeneration|162|262.1"
            , "MP Regen|MP-Regeneration|135|227"
            , "Critical Rate|Krit. Trefferrate|1.8|7")}
        , {title: "Effekt – einer davon", rows: HlRows("Strength|Stärke|20|24"
            , "  + Vitality|  + Vitalität|20|24"
            , "  + HP Regen %|  + LP-Regeneration %|25|30"
            , "Strength, Int.|Stärke, Intelligenz|15|18"
            , "  + M. Atk %|  + M. Ang. %|2|4"
            , "  + P. Atk %|  + P. Ang. %|1|3"
            , "All Stats|alle Attribute|12|14.4"
            , "Critical Rate|Krit. Trefferrate|5|6"
            , "  + Strength|  + Stärke|25|30"
            , "  + Atk Spd|  + Ang. Geschw.|3|3.6")}]
    l4 := [{title: "Grundwerte", rows: HlRows("P. Atk|P. Ang.|797|1813.5"
            , "Critical Power|Krit. Trefferstärke|25|52")}
        , {title: "Zusatz – eine Zeile davon", rows: HlRows("P. Atk (2. Zeile)|P. Ang. (2. Zeile)|256|460.2"
            , "P. Ignore|P. Abw. ign.|517|729.3"
            , "Accuracy|Genauigkeit|90|321.1"
            , "Atk Spd|Ang. Geschw.|5|14.3")}
        , {title: "Abwehr – eine davon", rows: HlRows("P. Def|P. Abwehr|258|371.8"
            , "Evasion|Reflex|77|127.3")}
        , {title: "M. Abwehr – eine davon", rows: HlRows("M. Def|M. Abwehr|308|514.8"
            , "Magic Resist|M. Resistenz|77|126.1")}
        , {title: "LP/MP/Krit. – eine davon", rows: HlRows("MAX HP|Max. LP|1350|1950"
            , "MAX MP|Max. Mana|750|1170"
            , "HP Regen|LP-Regeneration|180|292.5"
            , "MP Regen|MP-Regeneration|150|253.5"
            , "Critical Rate|Krit. Trefferrate|1|5.2")}
        , {title: "Effekt – einer davon", rows: HlRows("Strength|Stärke|40|48"
            , "  + Vitality|  + Vitalität|40|48"
            , "  + HP Regen %|  + LP-Regeneration %|50|60"
            , "P. Atk %|P. Ang. %|4|6"
            , "  + Strength|  + Stärke|100|120"
            , "Critical Rate|Krit. Trefferrate|10|12"
            , "  + Strength|  + Stärke|50|60"
            , "  + Atk Spd|  + Ang. Geschw.|6|7.2"
            , "All Stats|alle Attribute|20|24"
            , "Dexterity %|Geschicklichkeit %|6|8"
            , "Dexterity %|Geschicklichkeit %|4|6"
            , "  + Agility %|  + Gewandtheit %|4|6"
            , "  + Agility, Dex.|  + Gewandtheit, Geschickl.|50|60")}]
    l5 := [{title: "Grundwerte", rows: HlRows("P. Atk|P. Ang.|338.5|770.3"
            , "M. Atk|M. Ang.|226.5|514.8"
            , "Critical Power|Krit. Trefferstärke|12.5|26")}
        , {title: "Zusatz – eine Zeile davon", rows: HlRows("P. Atk (2. Zeile)|P. Ang. (2. Zeile)|128|230.1"
            , "P. Ignore|P. Abw. ign.|258|364"
            , "Accuracy|Genauigkeit|45|159.9"
            , "Atk Spd|Ang. Geschw.|2|6.5")}
        , {title: "Abwehr – eine davon", rows: HlRows("P. Def|P. Abwehr|129|185.9"
            , "Evasion|Reflex|38|62.4")}
        , {title: "LP/MP/Krit. – eine davon", rows: HlRows("MAX HP|Max. LP|1215|1755"
            , "MAX MP|Max. Mana|675|1053"
            , "HP Regen|LP-Regeneration|162|262.1"
            , "MP Regen|MP-Regeneration|135|227"
            , "Critical Rate|Krit. Trefferrate|1.8|7")}
        , {title: "Effekt – einer davon", rows: HlRows("Strength|Stärke|20|24"
            , "  + Vitality|  + Vitalität|20|24"
            , "  + HP Regen %|  + LP-Regeneration %|25|30"
            , "Strength, Int.|Stärke, Intelligenz|15|18"
            , "  + M. Atk %|  + M. Ang. %|2|4"
            , "  + P. Atk %|  + P. Ang. %|1|3"
            , "All Stats|alle Attribute|12|14.4"
            , "Critical Rate|Krit. Trefferrate|5|6"
            , "  + Strength|  + Stärke|25|30"
            , "  + Atk Spd|  + Ang. Geschw.|3|3.6")}]
    l6 := [{title: "Grundwerte", rows: HlRows("P. Atk|P. Ang.|677|1540.5"
            , "M. Atk|M. Ang.|453|1029.6"
            , "Critical Power|Krit. Trefferstärke|25|52")}
        , {title: "Zusatz – eine Zeile davon", rows: HlRows("P. Atk (2. Zeile)|P. Ang. (2. Zeile)|256|460.2"
            , "P. Ignore|P. Abw. ign.|517|729.3"
            , "Accuracy|Genauigkeit|90|321.1"
            , "Atk Spd|Ang. Geschw.|5|14.3")}
        , {title: "Abwehr – eine davon", rows: HlRows("P. Def|P. Abwehr|258|371.8"
            , "Evasion|Reflex|77|127.3")}
        , {title: "LP/MP/Krit. – eine davon", rows: HlRows("MAX HP|Max. LP|1350|1950"
            , "MAX MP|Max. Mana|750|1170"
            , "HP Regen|LP-Regeneration|180|292.5"
            , "MP Regen|MP-Regeneration|150|253.5"
            , "Critical Rate|Krit. Trefferrate|1|5.2")}
        , {title: "Effekt – einer davon", rows: HlRows("Strength|Stärke|40|48"
            , "  + Vitality|  + Vitalität|40|48"
            , "  + HP Regen %|  + LP-Regeneration %|50|60"
            , "P. Atk %|P. Ang. %|4|6"
            , "  + Strength|  + Stärke|100|120"
            , "Critical Rate|Krit. Trefferrate|10|12"
            , "  + Strength|  + Stärke|50|60"
            , "  + Atk Spd|  + Ang. Geschw.|6|7.2"
            , "All Stats|alle Attribute|20|24"
            , "Dexterity %|Geschicklichkeit %|6|8"
            , "Dexterity %|Geschicklichkeit %|4|6"
            , "  + Agility %|  + Gewandtheit %|4|6"
            , "  + Agility, Dex.|  + Gewandtheit, Geschickl.|50|60")}]
    l7 := [{title: "Grundwerte", rows: HlRows("M. Atk|M. Ang.|642.6|1460.8"
            , "Critical Power|Krit. Trefferstärke|15|46.8")}
        , {title: "Zusatz – eine Zeile davon", rows: HlRows("M. Atk (2. Zeile)|M. Ang. (2. Zeile)|73|150.8"
            , "M. Ignore|M. Abw. ign.|356.4|514.8"
            , "M. Acc|M. Genauigkeit|81|287.8"
            , "Cast Spd|Zaubergeschw.|3.6|11.7")}
        , {title: "Abwehr – eine davon", rows: HlRows("P. Def|P. Abwehr|387|836.6"
            , "M. Def|M. Abwehr|462|1158.3"
            , "Evasion|Reflex|68.4|112.3"
            , "Magic Resist|M. Resistenz|68.4|112.3")}
        , {title: "LP/MP/Krit. – eine davon", rows: HlRows("MAX HP|Max. LP|1350|1579.5"
            , "MAX MP|Max. Mana|675|1053"
            , "HP Regen|LP-Regeneration|201.6|210.6"
            , "MP Regen|MP-Regeneration|135|227"
            , "Critical Rate|Krit. Trefferrate|1.8|7")}
        , {title: "Effekt – einer davon", rows: HlRows("Int.|Intelligenz|35|42"
            , "  + MP Regen %|  + MP-Regeneration %|20|24"
            , "Int.|Intelligenz|35|48"
            , "  + Int. %|  + Intelligenz %|4|8"
            , "Int.|Intelligenz|35|42"
            , "  + Wisdom %|  + Willenskraft %|4|6"
            , "Int.|Intelligenz|40|48"
            , "  + Wisdom %|  + Willenskraft %|4|8"
            , "  + M. Atk %|  + M. Ang. %|1|5")}]
    l8 := [{title: "Grundwerte", rows: HlRows("P. Atk|P. Ang.|718.2|1633.3"
            , "Critical Power|Krit. Trefferstärke|15|46.8")}
        , {title: "Zusatz – eine Zeile davon", rows: HlRows("P. Ignore|P. Abw. ign.|464.4|655.2"
            , "Accuracy|Genauigkeit|81|287.8"
            , "Atk Spd|Ang. Geschw.|3.6|11.7")}
        , {title: "Abwehr – eine davon", rows: HlRows("P. Def|P. Abwehr|387|836.6"
            , "M. Def|M. Abwehr|462|1158.3"
            , "Evasion|Reflex|68.4|112.3"
            , "Magic Resist|M. Resistenz|68.4|112.3")}
        , {title: "LP/MP/Krit. – eine davon", rows: HlRows("MAX HP|Max. LP|1350|1579.5"
            , "MAX MP|Max. Mana|675|1053"
            , "HP Regen|LP-Regeneration|201.6|210.6"
            , "MP Regen|MP-Regeneration|135|227"
            , "Critical Rate|Krit. Trefferrate|1.8|7")}
        , {title: "Block – eine davon", rows: HlRows("Perf. Block|Perf. Blockrate|1.8|7"
            , "Block Def|Block P. Abwehr|928.8|1338.5")}
        , {title: "Effekt – einer davon", rows: HlRows("Strength|Stärke|20|24"
            , "  + Vitality|  + Vitalität|20|24"
            , "  + HP Regen %|  + LP-Regeneration %|25|30"
            , "Strength, Int.|Stärke, Intelligenz|15|18"
            , "  + M. Atk %|  + M. Ang. %|2|4"
            , "  + P. Atk %|  + P. Ang. %|1|3"
            , "All Stats|alle Attribute|12|14.4"
            , "Critical Rate|Krit. Trefferrate|5|6"
            , "  + Strength|  + Stärke|25|30"
            , "  + Atk Spd|  + Ang. Geschw.|3|3.6")}]
    hlAll := [{name: "1H Stab", item: "Mark's Stick", tips: 6, sep: false, seen: ",1,2,4,5,6,7,10,11,12,16,18,", note: "✓ = an deinen 6 Tooltips (Mark's Stick) gesehen.", list: l1}
        , {name: "2H Stab", item: "Branium's Staff", tips: 0, sep: false, seen: ",,", note: "Vermutet aus dem Aufbau der Spieldateien – noch kein Tooltip.", list: l2}
        , {name: "1H Schwert", item: "Gladius", tips: 1, sep: true, seen: ",1,2,5,17,", note: "✓ = an deinem Tooltip (Gladius) gesehen, Rest vermutet.", list: l3}
        , {name: "2H Schwert", item: "Bellatrix's Sword", tips: 0, sep: false, seen: ",,", note: "Vermutet aus dem Aufbau der Spieldateien – noch kein Tooltip.", list: l4}
        , {name: "Dolch", item: "Poison Dagger", tips: 1, sep: false, seen: ",1,2,3,7,18,", note: "✓ = an deinem Tooltip (Poison Dagger) gesehen, Rest vermutet.", list: l5}
        , {name: "1H Axt", item: "Demonic Axe", tips: 0, sep: false, seen: ",,", note: "Vermutet aus dem Aufbau der Spieldateien – noch kein Tooltip.", list: l5}
        , {name: "2H Axt", item: "Rhegium's Outlaw", tips: 0, sep: false, seen: ",,", note: "Vermutet aus dem Aufbau der Spieldateien – noch kein Tooltip.", list: l6}
        , {name: "1H Kolben", item: "Strooder's Blessing", tips: 0, sep: false, seen: ",,", note: "Vermutet aus dem Aufbau der Spieldateien – noch kein Tooltip.", list: l5}
        , {name: "2H Kolben", item: "Hermes's Hammer", tips: 0, sep: false, seen: ",,", note: "Vermutet aus dem Aufbau der Spieldateien – noch kein Tooltip.", list: l6}
        , {name: "Speer", item: "Behemoth's Spear", tips: 0, sep: false, seen: ",,", note: "Vermutet aus dem Aufbau der Spieldateien – noch kein Tooltip.", list: l4}
        , {name: "Bogen", item: "Lartis's Bow", tips: 1, sep: true, seen: ",1,2,5,8,19,", note: "✓ = an deinem Tooltip (Lartis's Bow) gesehen, Rest vermutet.", list: l4}
        , {name: "Armbrust", item: "Lycan's Crossbow", tips: 0, sep: false, seen: ",,", note: "Gleiche Werte wie Bogen (deine Angabe) – kein eigener Tooltip.", list: l4}
        , {name: "Schild (Spiegel)", item: "Mirror of Janua", tips: 2, sep: true, seen: ",1,2,5,10,11,12,18,22,", note: "✓ = an deinen 2 Tooltips (Mirror of Janua) gesehen.", list: l7}
        , {name: "Schild", item: "Shield of Janua", tips: 0, sep: false, seen: ",,", note: "Vermutet (Gegenstück zum Spiegel) – noch kein Tooltip.", list: l8}]
    return hlAll
}

; so viele Zeilen hat die längste Tabelle (Höhe der Liste bleibt beim Umschalten gleich)
HlRowsMax() => 34

; "Stat|Deutsch|Min|Max" -> {en, de, min, max}
HlRows(rows*) {
    res := []
    for r in rows {
        p := StrSplit(r, "|")
        res.Push({en: p[1], de: p[2], min: Number(p[3]), max: Number(p[4])})
    }
    return res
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
        if (Trim(line) != "" && SubStr(Trim(line), 1, 1) != ";" && SubStr(Trim(line), 1, 1) != "~")      ; "~" = früher ausgeschaltet
            out.Push(Trim(line))
    return out
}

ErwIsMust(l) => SubStr(l, 1, 1) = "!"
; Zeile ohne "!"
ErwBare(l) => LTrim(l, " !")

ErwSetLines(arr) {
    txt := ""
    for l in arr
        txt .= l "`r`n"
    edErwTargets.Value := txt
    ErwShowLines()
    if (!wfBusy && erwArt = "Waffe" && IsObject(erwWf) && DllCall("IsWindowVisible", "Ptr", erwWf.Hwnd))
        WfSync()                   ; Rückgängig, Entfernen, Leeren: Haken nachziehen
}

; Ziele aus der .ini. Früher ausgeschaltete Zeilen (standen nur unter „Liste“) entfallen, gesucht wurden sie ohnehin nicht.
ErwLoadLines() => Erweckung.GetList("Ziele", "Ziel")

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
    if IsObject(wt := WfRowText(p))
        return [must wt[1], wt[2]]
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
        lvErw.Add(, t[1], t[2], erwChCol.Get(ErwBare(l), ""))
    }
    lvErw.Opt("+Redraw")
    if (erwText || curPage != 10) && lvErw.Visible       ; „+Redraw“ macht sie sonst auch auf anderen Seiten sichtbar
        lvErw.Visible := false
    if row && erwRows.Length
        ErwSelectRow(Min(row, erwRows.Length))
    ErwChLater()
}

ErwSelectRow(row) {
    lvErw.Modify(row, "Select Focus Vis")
}

; Liste oder Text
ErwShowView() {
    if curPage != 10
        return
    lvErw.Visible := !erwText, edErwTargets.Visible := erwText
    for c in erwBuild
        c.Visible := erwArt != "Waffe"
    btnErwWf.Visible := erwArt = "Waffe"
    if (erwArt = "Waffe")
        SetTxt(btnErwWf, "☰  Wunsch-Stats wählen   ·   " WfType().name " (" WfType().item ")")
    SetTxt(btnErwView, erwText ? "☰ Liste" : "✎ Text")
    SetTxt(lbErwHint, erwText ? "Zeile:  Name >= 8   oder   Name = 9-11   ·   ! davor = Pflicht"
        : erwArt = "Waffe" ? "Zeilen mit Gruppe davor (Zusatz, Abwehr …): eine je Gruppe reicht"
        : erwArt = "Awakened" ? "Gleiche Stats zählen zusammen  ·  Zeile anklicken = Min/Max ändern" : "Zeile anklicken = Min/Max ändern   ·   Rechtsklick = mehr")
}

ErwViewToggle(*) {
    global erwText := !erwText
    ErwShowLines()
    ErwShowView()
}

; die gewählte Zeile mit farbigem Balken
ErwRowDraw(c, lp) {
    stage := NumGet(lp, 24, "uint")
    if stage = 1
        return 0x20                 ; jede Zeile einzeln melden
    if stage = 0x10001 && SendMessage(0x102C, NumGet(lp, 56, "uptr"), 2, c)
        return LvPaintSel(c, lp)
    return 0
}

ErwRowKey(c, lp) {
    vk := NumGet(lp, 24, "ushort")
    if vk = 0x2E
        SetTimer(ErwRemoveRow, -1)
}

ErwRowClick(c, row) {
    if row
        ErwPickRow(row)
}

ErwRowMenu(c, row, *) {
    if row {
        ErwSelectRow(row)
        ErwBuildRowMenu(row).Show()
    }
}

ErwBuildRowMenu(row) {
    l := erwRows[row], m := Menu(), s := ErwLineStat(l)
    m.Add(ErwIsMust(l) ? "Nicht mehr Pflicht" : "Pflicht  (!)", (*) => ErwRowMust(row))
    if erwArt = "Waffe"
        m.Add("Wunsch-Stats öffnen", WfOpen)
    else if IsObject(s) && IsObject(r := Erweckung.Span(s, erwArt))
        m.Add("Ganzer Bereich  " ErwNum(r[1]) " - " ErwNum(r[2]), (*) => ErwRowFull(row))
    m.Add()
    m.Add("Entfernen", (*) => ErwRemoveRow())
    return m
}

; entfernt die anderen Zeilen desselben Stats (je Stat gilt nur eine Zeile), Rückgabe = wie viele
ErwOthersOut(rows, &keep) {
    s := ErwLineStat(rows[keep]), n := 0, i := rows.Length
    if IsObject(s)
        while i >= 1 {
            if i != keep && IsObject(x := ErwLineStat(rows[i])) && x.en = s.en {
                rows.RemoveAt(i), n++
                if i < keep
                    keep--
            }
            i--
        }
    return n
}

ErwRowMust(row) {
    rows := ErwTargetLines(), l := rows[row]
    ErwRemember()
    rows[row] := (ErwIsMust(l) ? "" : "!") ErwBare(l)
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
    rows[row] := (ErwIsMust(l) ? "!" : "") Erweckung.RangeTarget(s, lo, hi, erwArt)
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
    ErwOthersOut(rows, &row)
    ErwSetLines(rows)
    ErwSelectRow(row)
    ErwPickRow(row)
    t := ErwRowText(rows[row])
    ErwCommit("Geändert: " t[1] "   " t[2])
}

; angeklickte Zeile in die Felder holen
ErwPickRow(row) {
    if erwArt = "Waffe" {
        SetInfo("Ändern mit „Ändern“ oder oben über „Wunsch-Stats wählen“.")
        return
    }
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

; neue Zeile; steht der Stat schon in der Liste, wird seine Zeile ersetzt (je Stat gilt nur eine Zeile)
ErwAddTarget(*) {
    if erwStat.HasOwnProp("skill") {
        ErwAddSkill()
        return
    }
    if !ErwReadRange(&lo, &hi)
        return
    line := Erweckung.RangeTarget(erwStat, lo, hi, erwArt)
    rows := ErwTargetLines(), hit := 0
    for i, l in rows
        if ErwBare(l) = line || IsObject(x := ErwLineStat(l)) && x.en = erwStat.en {
            hit := i
            break
        }
    ErwRemember()
    swap := hit && ErwBare(rows[hit]) != line
    if hit
        rows[hit] := (ErwIsMust(rows[hit]) ? "!" : "") line
    else
        rows.Push(line), hit := rows.Length
    ErwOthersOut(rows, &hit)
    ErwSetLines(rows)
    ErwSelectRow(hit)
    t := ErwRowText(rows[hit])
    ErwCommit((swap ? "Ersetzt: " : "Hinzugefügt: ") t[1] "   " t[2])
}

; Min/Max der angeklickten Zeile ändern
ErwChangeTarget(*) {
    if erwArt = "Waffe" {
        WfOpen()
        return
    }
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
    w := ""
    try w := Erweckung.CheckTargets(Erweckung.ReadTargets())
    SetInfo(w != "" ? "⚠  " StrReplace(w, "`n", "  ·  ") : msg (Erweckung.Running ? "   ·   gilt ab dem nächsten Start" : ""))
}

; vor Start und Test: ohne Ziel gibt es nichts zu suchen
ErwNoTarget() {
    if ErwTargetLines().Length
        return false
    MsgBox("Es ist kein Ziel eingetragen.`n`nBitte oben mindestens ein Ziel hinzufügen.", "Rappelz Erweckung", "Icon!")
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

; ============================================================================
; Erweckung: Anzeige der Chancen auf Seite 10
; ============================================================================
; Zeile aus der Zielliste als Ziel für die Rechnung ("" = ungültig)
ErwGoal(line) {
    p := Erweckung.SplitLine(ErwBare(line))
    if !IsObject(p)
        return ""
    nm := p.name, st := ""
    if !RegExMatch(nm, "i)^\s*skill\s") && RegExMatch(nm, "^\s*([^:|]+?)\s*:\s*(.+)$", &ms)
        nm := ms[2]
    sk := Erweckung.SkillNames(nm)
    if !IsObject(sk)
        for part in StrSplit(nm, "|") {
            st := Erweckung.StatOf(Trim(part))
            if IsObject(st)
                break
        }
    return {kind: IsObject(sk) ? "skill" : !IsObject(st) ? "other" : st.en = "Slots" ? "slots" : "stat",
        names: IsObject(sk) ? ["Skill " sk[1]] : IsObject(st) ? st.names : [Trim(nm)], op: p.op, val: p.val, max: p.max,
        sect: "", must: ErwIsMust(line), stat: st, skills: IsObject(sk) ? sk : ""}
}

; bald neu rechnen; scan = vorher nach neuen Protokollen sehen
ErwChLater(scan := false) {
    global erwChScan
    if scan
        erwChScan := true
    if (curPage = 10 || curPage = 9) && !Erweckung.Running
        SetTimer(ErwChTick, 30)
}

; arbeitet in kurzen Häppchen, nie während eines Laufs
ErwChTick() {
    global erwChScan
    if (curPage != 10 && curPage != 9) || Erweckung.Running {
        SetTimer(ErwChTick, 0)
        return
    }
    if erwChScan {
        erwChScan := false
        try ErwChance.Scan()
    }
    if ErwChance.Work(12) {
        if ErwChance.queue.Length || IsObject(ErwChance.part)
            ErwChText("Chance:  lese Protokolle …")
        return
    }
    SetTimer(ErwChTick, 0)
    try ErwChUpdate()
    catch as err
        ErwChText("Chance:  gerade nicht möglich (" err.Message ")")
    if ErwChance.Busy()
        SetTimer(ErwChTick, 30)
}

ErwChText(txt, bad := false) {
    static was := -1
    SetTxt(btnErwCh, "  " txt)
    if bad != was {
        was := bad
        SetColor(btnErwCh, bad ? CRUNBG : CFIELD, bad ? CREDTXT : CTXT)
        SetColor(btnErwCh.mate, bad ? CRUNBG : CFIELD)
    }
}

; das Item, für das gerechnet wird: das gewählte, sonst das zuletzt benutzte
ErwChItem() {
    list := ErwChance.Items(erwArt)
    for it in list
        if erwChMid && Max(it.mid, erwChMid) / Min(it.mid, erwChMid) <= 1.35
            return {it: it, list: list}
    return {it: list.Length ? list[1] : "", list: list}
}

ErwChModel(it) {
    static key := "", m := ""
    k := erwArt "|" it.mid "|" it.throws.Length "|" ErwChance.rev
    if k != key
        m := ErwChance.Model(it.throws, erwArt), key := k
    return m
}

; alles neu rechnen und anzeigen
ErwChUpdate() {
    global erwChRes
    if erwArt = "Waffe" {
        erwChRes := "", erwChCol.Clear()
        Loop lvErw.GetCount()
            lvErw.Modify(A_Index, "Col3", "")
        ErwChText("Chance:  für Waffen noch keine Berechnung")
        ErwChFill()
        return
    }
    sel_ := ErwChItem(), it := sel_.it, erwChRes := ""
    ErwChance.pending := false
    erwChCol.Clear()
    if !IsObject(it) || it.throws.Length < ErwChance.MINTHROWS {
        for i, l in erwRows
            if i <= lvErw.GetCount()
                lvErw.Modify(i, "Col3", "")
        n := IsObject(it) ? it.throws.Length : 0
        ErwChText("Chance:  " (n ? "erst " n " Würfe mit diesem Item" : "noch keine Würfe") ", gezeigt ab " ErwChance.MINTHROWS)
        ErwChFill()
        return
    }
    m := ErwChModel(it), on := [], unknown := ""
    res := {it: it, list: sel_.list, m: m, rows: [], p: 0, why: "", unknown: "", pending: false, vars: [], mode: sel["erwmode"], need: Num(edErwMin.Value, 1)}
    for i, l in erwRows {
        t := ErwGoal(l), w := ""
        if !IsObject(t) {
            lvErw.Modify(i, "Col3", "")
            continue
        }
        if t.kind = "other" {
            lvErw.Modify(i, "Col3", "?")
            res.unknown := t.names[1]
            continue
        }
        was := ErwChance.pending, ErwChance.pending := false
        p := ErwChance.Joint([t], m, &w)
        erwChCol[ErwBare(l)] := ErwChance.pending ? "…" : ErwOdds(p)      ; für die nächste Anzeige der Liste
        lvErw.Modify(i, "Col3", erwChCol[ErwBare(l)])
        on.Push(t)
        res.rows.Push({t: t, p: p, why: w, pending: ErwChance.pending})
        ErwChance.pending := ErwChance.pending || was
    }
    if on.Length {
        res.p := ErwChance.Total(on, res.mode, res.need, m, &w)
        res.why := w, res.pending := ErwChance.pending
        if !res.pending
            res.vars := ErwChVariants(on, res)
    }
    erwChRes := res
    ErwChShow()
    ErwChFill()
}

; "Was wäre wenn": ein Ziel weglassen oder etwas senken, die lohnendsten zuerst
ErwChVariants(on, res) {
    out := []
    Try1(label, gls) {
        p := ErwChance.Total(gls, res.mode, res.need, res.m)
        if p > res.p * 1.05 && p > 0
            out.Push({label: label, p: p})
    }
    for i, t in on {
        rest := []
        for j, x in on
            if j != i
                rest.Push(x)
        if rest.Length && (res.mode != "mindestens" || t.must || rest.Length >= res.need)
            Try1("ohne " Erweckung.GoalShort(t), rest)
        lo := t.kind = "slots" ? 2 : ""
        if t.kind = "stat" && IsObject(r := Erweckung.Span(t.stat, erwArt))
            lo := r[1]
        if lo = "" || (t.op != ">=" && t.op != "bis") || t.val <= lo
            continue
        c := t.Clone()
        c.val := Max(lo, t.val - (t.kind = "slots" || r[2] - r[1] <= 10 ? 1 : Max(1, Round((r[2] - r[1]) / 10))))
        rest.Push(c)
        Try1(Erweckung.GoalShort(c) " statt " ErwNum(t.val), rest)
    }
    ; nach Chance sortieren
    loop out.Length - 1 {
        i := A_Index + 1, v := out[i], j := i - 1
        while j >= 1 && out[j].p < v.p
            out[j + 1] := out[j], j--
        out[j + 1] := v
    }
    while out.Length > 8
        out.Pop()
    return out
}

; Zeile neben „STEUERUNG“
ErwChShow() {
    r := erwChRes
    if !IsObject(r)
        return
    if !r.rows.Length {
        ErwChText("Chance:  " (r.unknown != "" ? "„" r.unknown "“ kenne ich nicht" : "kein Ziel eingetragen"))
        return
    }
    if r.pending {
        ErwChText("Chance:  rechne …")
        return
    }
    if Erweckung.Running && erwRunNo {
        ErwChText("Wurf " erwRunNo "  ·  " (r.p > 0 ? "Chance bis hier " ErwPct(1 - (1 - r.p) ** erwRunNo) "  ·  " ErwOdds(r.p) : "kam bisher nie vor"), r.p <= 0)
        return
    }
    if r.p <= 0 || r.why != ""
        ErwChText("⚠  " (r.why = "" ? "Diese Ziele kamen zusammen nie vor" : ErwChWhy(r.why)), true)
    else
        ErwChText((r.unknown != "" ? "ohne „" ShortText(r.unknown, 12) "“:  " : "Chance:  ") ErwOdds(r.p) "   ·   im Schnitt " ErwDur(r.it.pace / r.p))
}

; kurze Fassung für die schmale Zeile
ErwChWhy(w) {
    return StrLen(w) > 62 ? "So kam es bei diesem Item nie vor – klicken für den Grund" : w
}

ErwOdds(p) {
    if p <= 0
        return "nie"
    n := 1 / p
    if n < 1.05
        return "immer"
    if n < 10
        return "1 : " StrReplace(RegExReplace(Format("{:.1f}", n), "[.]0$"), ".", ",")
    e := 10 ** Max(0, Floor(Log(n)) - 1)           ; zwei gültige Stellen, mehr wäre geraten
    return "1 : " (n >= 1e9 ? "1 Mrd. +" : Round(Round(n / e) * e))
}

ErwPct(x) {
    x *= 100
    return (x < 0.1 ? "< 0,1" : x < 10 ? StrReplace(Format("{:.1f}", x), ".", ",") : Round(Min(x, 99.9))) " %"
}

ErwDur(sec) {
    De(v) => StrReplace(RegExReplace(Format(v < 10 ? "{:.1f}" : "{:.0f}", v), "[.]0$"), ".", ",")
    if sec < 90
        return Round(sec) " s"
    if sec < 5400
        return Round(sec / 60) " min"
    if sec < 129600
        return De(sec / 3600) " Std."
    if sec < 86400 * 365
        return De(sec / 86400) " Tage"
    return "über 1 Jahr"
}

; ------------------------------------------------------------------ Fenster mit den Einzelheiten
ErwChances(*) {
    global erwChWin
    if IsObject(erwChWin) && DllCall("IsWindowVisible", "Ptr", erwChWin.Hwnd) {
        erwChWin.Hide()
        return
    }
    if Erweckung.Running {
        SetInfo("Die Einzelheiten zur Chance gibt es nach dem Lauf.")
        return
    }
    if !IsObject(erwChWin)
        erwChWin := ErwChBuild("+Owner" g.Hwnd)
    ErwChFill()
    erwChWin.Show("AutoSize")
}

ErwChBuild(opt) {
    w := Gui(opt " -MinimizeBox -MaximizeBox", "Vendetta Chancen")
    w.BackColor := CBG
    w.SetFont("s10 c" CTXT, "Segoe UI")
    w.MarginX := 14, w.MarginY := 12
    w.Add("Text", Format("x14 y10 w120 h24 c{} Background{}", "FFFFFF", CBG), "CHANCEN").SetFont("s11 bold")
    w.item := w.Add("Text", Format("x134 y8 w520 h26 +0x200 +0x100 Center c{} Background{}", CTXT, CFIELD), "")
    w.item.OnEvent("Click", ErwChItemMenu)
    w.SetFont("s9 bold")
    for h in [["  Ziel", 14, 320, ""], ["Chance  ", 334, 104, "Right"], ["im Schnitt  ", 438, 108, "Right"], ["zu 90 %  ", 546, 108, "Right"]]
        w.Add("Text", Format("x{} y42 w{} h24 +0x200 {} c{} Background{}", h[2], h[3], h[4], CMUTED, CFIELD), h[1])
    w.SetFont("s9 norm")
    w.lv := w.Add("ListView", Format("x14 y66 w640 r16 -Multi -Hdr -E0x200 +LV0x10000 Background{} c{}", CROW, CTXT), ["Ziel", "Chance", "Schnitt", "90"])
    DarkCtl(w.lv, "DarkMode_Explorer")
    w.lv.ModifyCol(1, 318), w.lv.ModifyCol(2, "102 Right"), w.lv.ModifyCol(3, "106 Right"), w.lv.ModifyCol(4, "104 Right")
    w.note := w.Add("Text", Format("x14 y+10 w640 h54 c{} Background{}", CMUTED, CBG), "")
    w.OnEvent("Escape", (*) => w.Hide())
    w.OnEvent("Close", (*) => w.Hide())
    DarkTitle(w.Hwnd)
    return w
}

ErwChFill() {
    w := erwChWin
    if !IsObject(w)
        return
    lvc := w.lv, r := erwChRes
    lvc.Opt("-Redraw"), lvc.Delete()
    Row(label, p, wait := false) => lvc.Add(, label, wait ? "…" : ErwOdds(p), wait || p <= 0 ? "–" : ErwDur(r.it.pace / p), wait || p <= 0 ? "–" : ErwDur(r.it.pace * Log(0.1) / Log(1 - Min(p, 0.999))))
    if !IsObject(r) {
        w.item.Text := erwArt = "Waffe" ? "Waffen" : "noch zu wenig Würfe"
        w.note.Text := erwArt = "Waffe" ? "Für die Höllen-Waffen gibt es noch keine Protokolle, aus denen sich eine Chance rechnen lässt." : "Gerechnet wird mit deinen eigenen Protokollen im Log-Ordner, sobald es mit einem Item " ErwChance.MINTHROWS " Würfe gibt."
        lvc.Opt("+Redraw")
        return
    }
    w.item.Text := "Item  " ErwChName(r.it) "   ·   " r.it.throws.Length " Würfe   ·   " StrReplace(Format("{:.1f}", r.it.pace), ".", ",") " s je Wurf" (r.list.Length > 1 ? "   ▾" : "")
    lvc.Add(, "—  Jedes Ziel für sich  —")
    for x in r.rows
        Row((x.t.must ? "!  " : "") Erweckung.GoalShort(x.t), x.p, x.pending)
    if r.rows.Length {
        lvc.Add(, "—  Zusammen  —")
        Row(r.mode = "mindestens" && r.rows.Length > r.need ? "mindestens " r.need " von " r.rows.Length : r.rows.Length = 1 ? "dein Ziel" : "alle " r.rows.Length " Ziele", r.p, r.pending)
    }
    if r.vars.Length {
        lvc.Add(, "—  Was wäre wenn  —")
        for x in r.vars
            Row(x.label, x.p)
    }
    lvc.Opt("+Redraw")
    why := r.why
    for x in r.rows
        if x.why != "" && !InStr(why, x.why)
            why .= (why = "" ? "" : "  ·  ") x.why
    w.note.Text := (why != "" ? "⚠  " why ".`n" : "") (r.unknown != "" ? "„" r.unknown "“ ist kein bekannter Stat und wird nicht mitgerechnet.`n" : "")
        . "Gezählt aus deinen Protokollen, seltene Kombinationen sind hochgerechnet und nur ein Anhaltspunkt. „Zu 90 %“: so lange dauert es in 9 von 10 Fällen höchstens."
}

; so erkennt man das Item wieder
ErwChName(it) {
    en := "P. Def"
    for x in ["P. Def", "P. Atk", "M. Def", "M. Atk"]
        if it.throws[(it.throws.Length + 1) // 2].vals.Has(x) {
            en := x
            break
        }
    return "mit " en " " it.lo " bis " it.hi
}

ErwChItemMenu(*) {
    r := ErwChItem()
    if r.list.Length < 2
        return
    m := Menu()
    for it in r.list {
        label := ErwChName(it) "   (" it.throws.Length " Würfe" (A_Index = 1 ? ", zuletzt" : "") ")"
        m.Add(label, ErwChPick.Bind(A_Index = 1 ? 0 : it.mid))
        if it.mid = r.it.mid
            m.Check(label)
    }
    m.Show()
}

; 0 = immer das zuletzt benutzte Item
ErwChPick(mid, *) {
    global erwChMid := mid
    ErwChUpdate()
    ErwChLater()
}

; ============================================================================
; Erweckung: Chancen aus den eigenen Protokollen (run_*.txt). Liest nur mit, die Wertung im Lauf bleibt unberührt.
; ============================================================================
class ErwChance {
    static MINTHROWS := 30        ; darunter wird nichts behauptet
    static files := Map()         ; Name -> {size, art, secs, throws, mid}
    static queue := []            ; noch zu lesende Dateien
    static part := ""             ; gerade gelesene Datei
    static memo := Map()          ; Zeilenanfang -> Stat (spart fast die ganze Rechenzeit)
    static goals := ""            ; alle Stats, zum Erkennen
    static skillDone := Map()     ; Skill-Ziel|Item -> Anteil
    static skillJobs := []        ; Skill-Ziele, die noch gezählt werden
    static pending := false       ; die letzte Rechnung wartet noch auf so eine Zählung
    static loaded := false, dirty := false, rev := 0
    ; Verteilung eines Werts zwischen Min und Max, an 3758 gelesenen Werten gemessen: Mitte häufig, Ränder selten
    static BINS := [0.0195, 0.029, 0.0305, 0.0375, 0.048, 0.0565, 0.0635, 0.0655, 0.075, 0.075]

    ; ------------------------------------------------------------------ Protokolle lesen
    static Scan() {
        if !this.loaded {
            this.loaded := true
            try this.Load()
        }
        seen := Map()
        Loop Files Erweckung.LogDir "\run_*.txt" {
            seen[A_LoopFileName] := 1
            if this.files.Has(A_LoopFileName) && this.files[A_LoopFileName].size = A_LoopFileSize
                continue
            known := IsObject(this.part) && this.part.name = A_LoopFileName
            for q in this.queue
                known := known || q = A_LoopFileName
            if !known
                this.queue.Push(A_LoopFileName)
        }
        gone := []
        for n in this.files
            if !seen.Has(n)
                gone.Push(n)
        for n in gone
            this.files.Delete(n), this.dirty := true, this.rev++
        return this.Busy()
    }

    static Busy() => this.queue.Length || IsObject(this.part) || this.skillJobs.Length

    ; liest höchstens ms Millisekunden lang weiter. true = es ist noch etwas offen
    static Work(ms) {
        t0 := QPC()
        while QPC() - t0 < ms {
            if !IsObject(this.part) {
                if !this.queue.Length {
                    if !this.skillJobs.Length
                        break
                    this.SkillStep(this.skillJobs[1])
                    continue
                }
                this.Open(this.queue.RemoveAt(1))
                continue
            }
            p := this.part
            if p.i >= p.blocks.Length {
                this.Finish(p)
                this.part := ""
                continue
            }
            p.i++
            f := ""
            try f := this.Facts(p.blocks[p.i], p.ident)
            if IsObject(f)
                p.throws.Push(f)
        }
        if !this.Busy() && this.dirty {
            this.dirty := false
            try this.Save()
        }
        return this.Busy()
    }

    static Open(name) {
        try {
            size := FileGetSize(Erweckung.LogDir "\" name)
            raw := StrReplace(FileRead(Erweckung.LogDir "\" name, "UTF-8"), "`r")
        } catch
            return
        ident := !InStr(SubStr(raw, 1, 80), "Awakened"), wpn := RegExMatch(SubStr(raw, 1, 80), "^\W*Waffe / Weapon") > 0
        this.part := {name: name, size: size, ident: ident, wpn: wpn, i: 0, throws: [], blocks: wpn ? [] : StrSplit(RegExReplace(raw, "`n(?=\[\d+\] )", Chr(1)), Chr(1))}
    }

    static Finish(p) {
        n := p.throws.Length, secs := 0
        if RegExMatch(p.name, "run_(\d{8})_(\d{6})\.txt$", &m)
            try secs := DateDiff(FileGetTime(Erweckung.LogDir "\" p.name, "M"), m[1] m[2], "Seconds")
        if n < 5 || secs / n < 1 || secs / n > 15          ; Pausen und kurze Läufe verfälschen das Tempo
            secs := 0
        this.files[p.name] := {size: p.size, art: p.wpn ? "Waffe" : p.ident ? "Identification" : "Awakened", secs: secs, throws: p.throws, mid: this.Middle(p.throws)}
        this.dirty := true, this.rev++
    }

    ; mittlerer Wert, an dem sich das Item erkennen lässt
    static Middle(throws) {
        s := ""
        for t in throws
            if t.mark > 0
                s .= t.mark "`n"
        if s = ""
            return 0
        a := StrSplit(Sort(RTrim(s, "`n"), "N"), "`n")
        return Number(a[(a.Length + 1) // 2])
    }

    ; ein Wurf: {mark, slots, box, vals: Map(Stat -> Wert, "" = unlesbar), skill: Zeilen}
    static Facts(block, ident) {
        if !RegExMatch(block, "^\[\d+\] ")
            return ""
        votes := Map(), box := 0, ocr := 0, n := 0, skill := [], lines := Map()
        sect := ident ? "Identification" : "Awakened"
        for l in StrSplit(block, "`n") {
            if !RegExMatch(l, "^ +\d+: (.*)$", &m)
                continue
            n++
            seen := Map(), add := Map()
            if RegExMatch(m[1], "§Kasten=(\d)", &k)
                box := Max(box, Integer(k[1]))
            if RegExMatch(m[1], "§Slots=(\d)", &k)
                ocr := Max(ocr, Integer(k[1]))
            for line in StrSplit(m[1], " | ") {
                if line = "" || SubStr(line, 1, 1) = "§"
                    continue
                if !lines.Has(line) {
                    s := Erweckung.IsEmptySlot(line) ? "" : this.Owner(line)
                    if !IsObject(s) && !ident && !RegExMatch(line, "\d") && IsObject(o := this.Owner(line " +1"))
                        lines[line] := {s: o, num: {vals: [], clean: false, show: "unlesbar"}}
                    else
                        lines[line] := {s: s, num: IsObject(s) ? Erweckung.ParseNumber(SubStr(line, StrLen(Erweckung.LinePrefix(line)) + 1), !ident,
                            Erweckung.HardMax(s, sect), this.Range(s, sect)) : ""}
                }
                x := lines[line]
                if !IsObject(x.s) {
                    if ident && RegExMatch(line, "^[^\p{L}]*(?:[+1]|Tl|EI|El|T1|0\s?1)")
                        skill.Push(line)
                    continue
                }
                if !ident {                          ; Erweckung: gleiche Stats zählen zusammen (wie bei der Wertung)
                    if !add.Has(x.s.en)
                        add[x.s.en] := {v: 0, clean: true, ok: true}
                    a := add[x.s.en]
                    if x.num.vals.Length
                        a.v += x.num.vals[1], a.clean := a.clean && x.num.clean
                    else
                        a.ok := false
                    continue
                }
                if seen.Has(x.s.en)
                    continue
                seen[x.s.en] := 1
                if !votes.Has(x.s.en)
                    votes[x.s.en] := Map()
                c := votes[x.s.en]
                for v in x.num.vals {
                    key := Format("{:.1f}", v)
                    c[key] := c.Get(key, 0) + (x.num.clean ? 3 : 1)
                }
            }
            for en, a in add {
                if !a.ok
                    continue
                if !votes.Has(en)
                    votes[en] := Map()
                key := Format("{:.1f}", a.v), votes[en][key] := votes[en].Get(key, 0) + (a.clean ? 3 : 1)
            }
        }
        if !n
            return ""
        vals := Map()
        for en, c in votes {
            best := "", top := 0
            for key, cnt in c
                if cnt > top
                    top := cnt, best := Number(key)
            vals[en] := best
        }
        mark := 0
        for en in ["P. Def", "P. Atk", "M. Def", "M. Atk"]
            if vals.Get(en, "") != "" {
                mark := vals[en]
                break
            }
        return {mark: mark, slots: box ? box : ocr, box: box > 0, vals: vals, skill: skill}
    }

    ; Wertebereich (gemerkt, sonst würde je Zeile die .ini gelesen)
    static Range(s, sect) {
        static cache := Map()
        key := s.en "|" sect
        if !cache.Has(key)
            cache[key] := Erweckung.StatRange(s, sect, true)
        return cache[key]
    }

    ; welcher Stat steht in dieser Zeile? Nur der Text vor der Zahl entscheidet, deshalb merkbar.
    static Owner(line) {
        if !RegExMatch(line, "\d")
            return ""
        if !IsObject(this.goals) {
            this.goals := []
            for s in Erweckung.Stats()
                if s.en != "Slots"
                    this.goals.Push({names: s.names, stat: s})
        }
        if RegExMatch(line, "i)(?<!\p{L})(HP|MP)\s*(?=[+-]\s?\d|\s\d)", &m)
            for t in this.goals
                if t.stat.en = "MAX " StrUpper(m[1]) && Erweckung.StatPos(line, t)
                    return t.stat
        p := Erweckung.LinePrefix(line)
        if StrLen(p) <= 3
            return ""
        if this.memo.Has(p)
            return this.memo[p]
        for t in this.goals
            if Erweckung.StatPos(p " +1", t)
                return this.memo[p] := t.stat
        return this.memo[p] := ""
    }

    ; ------------------------------------------------------------------ Zwischenspeicher (damit nicht jedes Mal alles neu gelesen wird)
    static CachePath() => Erweckung.LogDir "\chancen.cache"

    static Save() {
        out := "VENDETTA-CHANCEN 1`n"
        for name, f in this.files {
            out .= "F`t" name "`t" f.size "`t" f.art "`t" f.secs "`n"
            for t in f.throws {
                v := ""
                for en, x in t.vals
                    v .= en "=" (x = "" ? "" : Format("{:.1f}", x)) "|"
                s := ""
                for l in t.skill
                    s .= StrReplace(l, "`t", " ") "`v"
                out .= "T`t" Format("{:.1f}", t.mark) "`t" t.slots "`t" (t.box ? 1 : 0) "`t" v "`t" s "`n"
            }
        }
        tmp := this.CachePath() ".tmp"
        try FileDelete(tmp)
        FileAppend(out, tmp, "UTF-8-RAW")
        FileMove(tmp, this.CachePath(), 1)
    }

    static Load() {
        if !FileExist(this.CachePath())
            return
        f := ""
        for l in StrSplit(FileRead(this.CachePath(), "UTF-8"), "`n") {
            if A_Index = 1 && l != "VENDETTA-CHANCEN 1"
                return
            p := StrSplit(l, "`t")
            if p.Length < 5
                continue
            if p[1] = "F" {
                f := {size: Integer(p[3]), art: p[4], secs: Integer(p[5]), throws: [], mid: 0}
                this.files[p[2]] := f
            } else if p[1] = "T" && p.Length >= 6 && IsObject(f) {
                vals := Map(), skill := []
                for x in StrSplit(RTrim(p[5], "|"), "|")
                    if k := InStr(x, "=")
                        vals[SubStr(x, 1, k - 1)] := (y := SubStr(x, k + 1)) = "" ? "" : Number(y)
                for x in StrSplit(RTrim(p[6], "`v"), "`v")
                    if x != ""
                        skill.Push(x)
                f.throws.Push({mark: Number(p[2]), slots: Integer(p[3]), box: p[4] = "1", vals: vals, skill: skill})
            }
        }
        for , f in this.files
            f.mid := this.Middle(f.throws)
        this.rev++
    }

    ; ------------------------------------------------------------------ Items
    ; Läufe am selben Item zusammenfassen (erkannt an P. Def bzw. P. Atk). Das zuletzt benutzte zuerst.
    static Items(art) {
        names := ""
        for n, f in this.files
            if f.art = art && f.throws.Length && f.mid > 0
                names .= n "`n"
        out := []
        for n in StrSplit(Sort(RTrim(names, "`n"), "R"), "`n") {
            if n = ""
                continue
            f := this.files[n], it := ""
            for x in out
                if Max(f.mid, x.mid) / Min(f.mid, x.mid) <= 1.35 {
                    it := x
                    break
                }
            if !IsObject(it) {
                it := {mid: f.mid, throws: [], secs: 0, timed: 0, last: n}
                out.Push(it)
            }
            it.throws.Push(f.throws*)
            if f.secs
                it.secs += f.secs, it.timed += f.throws.Length
        }
        for it in out {
            it.mid := this.Middle(it.throws)
            it.pace := it.timed ? it.secs / it.timed : 3.3
            s := ""
            for t in it.throws
                if t.mark > it.mid * 0.6 && t.mark < it.mid * 1.6
                    s .= t.mark "`n"
            a := StrSplit(Sort(RTrim(s, "`n"), "N"), "`n")
            it.lo := Round(a[Max(1, Round(a.Length * 0.01))]), it.hi := Round(a[Max(1, Round(a.Length * 0.99))])
        }
        return out
    }

    ; ------------------------------------------------------------------ Modell eines Items
    static Model(throws, art) {
        m := {art: art, n: throws.Length, throws: throws, cnt: Map(), fixed: Map(), kAll: Map(), kBox: Map(), nBox: 0, boxOnly: false, shares: Map()}
        boxed := 0
        for t in throws {
            boxed += t.box
            for en in t.vals
                m.cnt[en] := m.cnt.Get(en, 0) + 1
        }
        m.boxOnly := boxed >= 60                   ; ältere Protokolle zählen Slots nur per OCR und verschlucken welche
        for en, c in m.cnt
            if c >= m.n * 0.95
                m.fixed[en] := 1                   ; z. B. P. Def und M. Def: stehen immer da
        for t in throws {
            k := 0
            for en in t.vals
                k += !m.fixed.Has(en)
            m.kAll[k] := m.kAll.Get(k, 0) + 1
            if t.slots >= 1 && (t.box || !m.boxOnly) {
                m.nBox++
                key := k "|" t.slots
                m.kBox[key] := m.kBox.Get(key, 0) + 1
            }
        }
        return m
    }

    ; "k über r"
    static Choose(k, r) {
        x := 1
        loop r
            x := x * (k - A_Index + 1) / A_Index
        return r > k ? 0 : x
    }

    ; Anteil der Werte, die höchstens an der Stelle q (0 = Min, 1 = Max) liegen
    static Cdf(q) {
        if q <= 0
            return 0
        if q >= 1
            return 1
        i := Floor(q * 20), sum := 0
        loop i
            sum += this.BINS[A_Index <= 10 ? A_Index : 21 - A_Index]
        return Min(1, (sum + this.BINS[i < 10 ? i + 1 : 20 - i] * (q * 20 - i)) / 0.9995)
    }

    ; Wie oft passt der Wert, wenn der Stat da ist?
    static Share(t, m) {
        key := t.stat.en "|" t.op "|" t.val "|" t.max
        return m.shares.Has(key) ? m.shares[key] : m.shares[key] := this.CalcShare(t, m)
    }

    static CalcShare(t, m) {
        en := t.stat.en, r := Erweckung.Span(t.stat, m.art), all := 0, ok := 0, out := 0
        for x in m.throws {
            v := x.vals.Get(en, "")
            if v = ""
                continue
            all++, ok += Erweckung.Fits(v, t)
            if IsObject(r)
                out += v < r[1] - 0.06 || v > r[2] + 0.06
        }
        if IsObject(r) && (all < 20 || out <= all * 0.05) {
            w := r[2] - r[1]
            C(v) => this.Cdf((v - r[1]) / w)
            switch t.op {
                case ">=": return t.val <= r[1] ? 1 : t.val > r[2] + 0.04 ? 0 : 1 - C(t.val - 0.05)
                case "<=": return t.val >= r[2] ? 1 : t.val < r[1] - 0.04 ? 0 : C(t.val + 0.05)
                case "bis": return Max(0, (t.max >= r[2] ? 1 : C(t.max + 0.05)) - (t.val <= r[1] ? 0 : C(t.val - 0.05)))
                default: return Max(0, C(t.val + 0.05) - C(t.val - 0.05))
            }
        }
        return all ? (ok + 0.25) / (all + 0.5) : 1
    }

    ; ------------------------------------------------------------------ Chance einer Auswahl von Zielen (alle zusammen)
    ; why: Grund, wenn es nach den Protokollen nie vorkommt
    static Joint(goals, m, &why := "") {
        why := "", need := [], slots := [], p := 1
        for t in goals {
            if t.kind = "slots"
                slots.Push(t)
            else if t.kind = "skill"
                if (sh := this.SkillShare(t, m)) = ""
                    this.pending := true
                else
                    p *= sh
            else if t.kind = "stat" {
                sh := this.Share(t, m)
                if sh <= 0
                    why := Erweckung.GoalShort(t) " liegt außerhalb des möglichen Bereichs"
                p *= sh
                if m.fixed.Has(t.stat.en)
                    p *= m.cnt[t.stat.en] / m.n
                else
                    need.Push(t.stat.en)
            }
        }
        ; Kommen die Stats überhaupt zusammen vor? ind = Erwartung, wenn alle Stats gleich gut kombinierbar wären;
        ; die Beobachtung korrigiert sie (manche Stats schließen sich aus).
        r := need.Length, pm := 1, ek := 0, e1 := 0
        for k, c in m.kAll
            ek += c * this.Choose(k, r), e1 += c * k
        ek /= m.n, e1 /= m.n
        if r {
            seen := 0
            for x in m.throws {
                hit := true
                for en in need
                    hit := hit && x.vals.Has(en)
                seen += hit
            }
            ind := ek
            for en in need {
                ind := e1 > 0 ? ind * A_Index * m.cnt.Get(en, 0) / m.n / e1 : 0
                if !m.cnt.Has(en) && why = ""
                    why := en " kam in " m.n " Würfen nie vor"
            }
            exp := ind * m.n
            pm := r = 1 ? seen / m.n : exp > 0 ? ind * (seen + 3) / (exp + 3) : 0
            if r > 1 && !seen && exp >= 8 && why = ""
                why := this.Names(need) " kamen in " m.n " Würfen nie zusammen vor"
        }
        ; Slots und Anzahl der Stats hängen zusammen (mehr Stats = weniger Slots), deshalb je Anzahl gerechnet
        total := 0, kMax := -1, nSlot := 0
        if slots.Length {
            for key, c in m.kBox {
                q := StrSplit(key, "|"), k := Integer(q[1]), good := true
                for t in slots
                    good := good && Erweckung.Fits(Integer(q[2]), t)
                if good
                    total += c / Max(m.nBox, 1) * (ek > 0 ? Min(1, pm * this.Choose(k, r) / ek) : 0), kMax := Max(kMax, k), nSlot += c
            }
            if kMax < 0 && why = "" && m.nBox >= this.MINTHROWS
                why := Erweckung.GoalShort(slots[1]) " kam in " m.nBox " Würfen nie vor"
            else if kMax >= 0 && r > kMax && why = "" && nSlot >= 10
                why := "Mit " Erweckung.GoalShort(slots[1]) " hatte das Item nie mehr als " kMax " Stat" (kMax = 1 ? "" : "s") " – du willst " r
        } else
            total := r ? pm : 1
        return Max(0, Min(1, total * p))
    }

    static Names(list) {
        s := ""
        for x in list
            s .= (A_Index = 1 ? "" : A_Index = list.Length ? " und " : ", ") x
        return s
    }

    ; Chance je Wurf für die eingestellten Ziele. "mindestens" über alle Teilmengen (Ein- und Ausschluss).
    static Total(goals, mode, need, m, &why := "") {
        must := [], opt := []
        for t in goals
            (t.must ? must : opt).Push(t)
        if mode != "mindestens" || opt.Length <= need || opt.Length > 10
            return this.Joint(goals, m, &why)
        if need <= 0
            return this.Joint(must, m, &why)
        sum := 0, why := ""
        loop 2 ** opt.Length - 1 {
            mask := A_Index, set := must.Clone()
            for t in opt
                if mask & (1 << (A_Index - 1))
                    set.Push(t)
            k := set.Length - must.Length
            if k >= need
                sum += (Mod(k - need, 2) ? -1 : 1) * this.Choose(k - 1, need - 1) * this.Joint(set, m)
        }
        if sum <= 0
            this.Joint(must, m, &why)
        return Max(0, Min(1, sum))
    }

    ; Anteil der Würfe mit einem der gewünschten Skills (gleiche Entscheidung wie im Lauf). Rechnet im Hintergrund,
    ; bis dahin "" (pending).
    static SkillShare(t, m) {
        key := m.n "|" Round(this.Middle(m.throws)) "|"
        for n in t.skills
            key .= n "|"
        if this.skillDone.Has(key)
            return this.skillDone[key]
        for j in this.skillJobs
            if j.key = key
                return ""
        extra := []
        for n in t.skills
            extra.Push({name: n, fold: Erweckung.FoldSkill(n)})
        this.skillJobs.Push({key: key, skills: t.skills, extra: extra, pool: Erweckung.SkillPool(t.skills), near: Map(), throws: m.throws, i: 0, hit: 0, n: 0})
        return ""
    }

    static SkillStep(j) {
        if j.i >= j.throws.Length {
            this.skillDone[j.key] := j.n ? Max(j.hit, 0.3) / j.n : 0
            this.skillJobs.RemoveAt(1)
            return
        }
        j.i++
        x := j.throws[j.i], votes := Map(), mine := 0, other := 0
        for raw in x.skill {
            if !j.near.Has(raw) {
                j.near[raw] := ""
                for s in Erweckung.SkillLines("§Identification`n" raw) {
                    f := Erweckung.NearestSkill(s, j.extra, j.pool)
                    j.near[raw] := Erweckung.SkillFits(f) ? f.name : "?"
                }
            }
            if j.near[raw] != "" && j.near[raw] != "?"
                votes[j.near[raw]] := votes.Get(j.near[raw], 0) + 1
        }
        j.n += x.skill.Length > 0
        for n, c in votes {
            own := false
            for s in j.skills
                own := own || s = n
            if own
                mine += c
            else
                other := Max(other, c)
        }
        j.hit += mine > other
    }
}

; ============================================================================
; Hover und Hinweistexte
; ============================================================================
; zwei Controls, die wie ein Knopf wirken (Feld + ▾): leuchten gemeinsam auf
Link(a, b) {
    a.mate := b
    b.mate := a
    a.first := true
    b.first := false
}

; Hinweistext zu einem Knopf oder Feld
Tip(c, txt) {
    tips[c.Hwnd] := txt
}

; dasselbe für Knöpfe ohne eigene Variable: gesucht wird der Anfang der Beschriftung auf dieser Seite
TipBy(page, start, txt) {
    for c in pages[page]
        if InStr(c.Type = "Text" ? c.Text : "", start) = 1 && hotMap.Has(c.Hwnd)
            Tip(c, txt)
}

Lighter(hex) {
    out := ""
    loop 3 {
        v := Integer("0x" SubStr(hex, A_Index * 2 - 1, 2))
        out .= Format("{:02X}", Round(v + (255 - v) * 0.11))
    }
    return out
}

; Maus über einem Knopf: heller. Läuft bei jeder Mausbewegung, deshalb sofort raus, wenn sich nichts ändert.
UiHover(wParam, lParam, msg, hwnd) {
    global hotNow
    if hwnd = hotNow
        return
    if hotNow
        UiLeave()
    if !hotMap.Has(hwnd) && !tips.Has(hwnd)
        return
    hotNow := hwnd
    UiPaint(hwnd, true)
    SetTimer(UiLeaveCheck, 80)
    if tips.Has(hwnd)
        SetTimer(UiTip, -550)
}

UiPaint(hwnd, on) {
    if !hotMap.Has(hwnd)
        return
    c := hotMap[hwnd]
    if !c.HasOwnProp("mate") {
        UiPaintOne(c, on)
        return
    }
    UiPaintOne(c.first ? c : c.mate, on)          ; erst das Feld, dann der Pfeil, der darauf liegt
    UiPaintOne(c.first ? c.mate : c, on)
}

UiPaintOne(c, on) {
    c.Opt("+Background" (on ? Lighter(c.bg) : c.bg))
    DllCall("RedrawWindow", "Ptr", c.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x105)
}

UiLeave() {
    global hotNow
    was := hotNow
    hotNow := 0
    SetTimer(UiLeaveCheck, 0)
    SetTimer(UiTip, 0)
    ToolTip(, , , 18)
    if was
        try UiPaint(was, false)
}

; es gibt keine Nachricht „Maus weg“, deshalb kurz nachsehen
UiLeaveCheck() {
    if !hotNow {
        SetTimer(UiLeaveCheck, 0)
        return
    }
    if UiUnder() != hotNow
        UiLeave()
}

UiUnder() {
    try MouseGetPos(, , , &ctl, 2)
    return IsSet(ctl) && ctl ? ctl : 0
}

; während eines Laufs nie: der Text soll nicht über dem Spiel stehen
UiTip() {
    if !hotNow || !tips.Has(hotNow) || Erweckung.Running || UiUnder() != hotNow
        return
    ToolTip(tips[hotNow], , , 18)
    SetTimer(UiTipOff, -9000)
}

UiTipOff() {
    ToolTip(, , , 18)
}

; ausgewählte Zeile in Listen türkis statt Windows-Blau
LvDraw(c, lp) {
    stage := NumGet(lp, 24, "uint")
    if stage = 1
        return 0x20                                  ; jede Zeile einzeln melden
    if stage = 0x10001 && SendMessage(0x102C, NumGet(lp, 56, "uptr"), 2, c)
        return LvPaintSel(c, lp)
    return 0
}

; Windows malt seinen Balken im dunklen Design immer blau, deshalb die ganze Zeile selbst zeichnen
LvPaintSel(c, lp, color := 0xFFFFFF) {
    i := NumGet(lp, 56, "uptr"), dc := NumGet(lp, 32, "ptr")
    rc := Buffer(16, 0)
    if !SendMessage(0x100E, i, rc, c)                 ; Zeile (LVM_GETITEMRECT)
        return 0
    static brush := DllCall("CreateSolidBrush", "uint", 0x806F0E, "ptr")
    DllCall("FillRect", "ptr", dc, "ptr", rc, "ptr", brush)
    top := NumGet(rc, 4, "int"), bottom := NumGet(rc, 12, "int"), x := NumGet(rc, 0, "int")
    old := DllCall("SelectObject", "ptr", dc, "ptr", SendMessage(0x31, 0, 0, c), "ptr")
    DllCall("SetBkMode", "ptr", dc, "int", 1)
    DllCall("SetTextColor", "ptr", dc, "uint", color)
    loop c.GetCount("Col") {
        w := SendMessage(0x101D, A_Index - 1, 0, c)   ; Spaltenbreite
        lvc := Buffer(64, 0), NumPut("uint", 1, lvc)
        SendMessage(0x105F, A_Index - 1, lvc, c)      ; Ausrichtung
        NumPut("int", x + 6, "int", top, "int", x + w - 6, "int", bottom, rc)
        DllCall("DrawTextW", "ptr", dc, "wstr", c.GetText(i + 1, A_Index), "int", -1, "ptr", rc, "uint", 0x8824 | (NumGet(lvc, 4, "int") & 1 ? 2 : 0))
        x += w
    }
    DllCall("SelectObject", "ptr", dc, "ptr", old)
    return 4                                          ; fertig, Windows malt nichts mehr
}

; alle Hinweistexte an einer Stelle
UiTips() {
    Tip(btnBg, "An: Vendetta klickt und tippt nur im Spielfenster, deine Maus und Tastatur bleiben frei.`nTürkis = Fenster gefunden, rot = kein Spielfenster.")
    Tip(btnBgWin, "Spielfenster für diese Instanz auswählen. Es wird gemerkt.")
    Tip(lbEditing, "Welche Instanz du gerade bearbeitest (Makro, Tasten, Klickpunkte).")
    Tip(btnStop, "Stoppt alles, auch die Erweckung. Im Spiel geht es mit der Not-Aus-Taste.")
    Tip(lvOw, "Rechtsklick oder Doppelklick: Titel ändern. Auch verstecken, an eine Instanz binden oder beenden.")
    Tip(ob4, "Zeigt auch versteckte Fenster und solche ohne eigenes Symbol in der Taskleiste.")
    Tip(lbVersion, "Klicken: nach einer neuen Version suchen.")
    Tip(btnOvErw, "Startet oder stoppt die Erweckung mit den eingestellten Zielen.")
    Tip(btnOvSeq, "Drückt die Tasten der gewählten Instanz von oben nach unten und beginnt wieder von vorn.")
    for o in ovCells
        Tip(o.go, "Starten oder stoppen.")
    for o in ovKeys {
        Tip(o.key, "Taste, z. B. F5, 1 oder Space. Gilt auch auf „Tasten“.")
        Tip(o.delay, "Pause nach dieser Taste.")
        Tip(o.hold, "So lange wird die Taste gehalten, in Millisekunden. Leer = kurz antippen.")
        Tip(o.unit, "Umschalten: Millisekunden oder Sekunden.")
    }
    ; Makro & Clicker
    Tip(btnRec, "Nimmt Tasten und Mausklicks mit Position und Wartezeit auf.`nNochmal drücken beendet die Aufnahme.")
    Tip(btnRun, "Spielt das Makro der eingeschalteten Instanzen ab.")
    Tip(edLoops, "So oft läuft das Makro. 0 = bis du stoppst.")
    Tip(stepTypeBtn, "Was der Schritt tut.")
    Tip(edDetail, "Taste (z. B. F5) oder Position (z. B. 500,300).`nF2 trägt die aktuelle Mausposition ein.")
    Tip(edHold, "So lange wird gedrückt gehalten, in Millisekunden.")
    Tip(edDelay, "Pause nach dem Schritt, in Millisekunden.")
    TipBy(2, "＋ Neu", "Hängt den Schritt ans Ende an.")
    TipBy(2, "✓ Ändern", "Übernimmt die Felder in den markierten Schritt.")
    TipBy(2, "Alles löschen", "Löscht alle Schritte dieser Instanz.")
    Tip(tg["recmove"], "Zeichnet auch den Weg der Maus auf. Ergibt sehr viele Schritte.")
    Tip(groups["cmode"][1], "Klickt, solange du die Taste gedrückt hältst.")
    Tip(groups["cmode"][2], "Einmal drücken startet, nochmal drücken stoppt.")
    Tip(groups["cpos"][1], "Klickt dort, wo die Maus gerade ist.`nIm Hintergrund: dort, wo sie beim Start im Spiel stand.")
    Tip(groups["cpos"][2], "Klickt immer an derselben Stelle.")
    Tip(btnPickPos, "Stelle festlegen: hier drücken, dann ins Spiel klicken.")
    Tip(edCps, "Klicks pro Sekunde. Rechnet sich mit dem Intervall um.")
    Tip(edMs, "Abstand zwischen zwei Klicks in Millisekunden.")
    Tip(edCHold, "So lange bleibt die Maustaste unten, in Millisekunden.")
    Tip(tg["var"], "Abstände schwanken zufällig um bis zu 20 %.")
    Tip(tg["unl"], "So schnell es geht. Im Hintergrund etwa 25 Klicks pro Sekunde.")
    ; Einstellungen
    Tip(groups["inmode"][1], "Echte Maus und Tastatur. Ist ein Fenster gewählt, nur solange es vorne ist.")
    Tip(groups["inmode"][2], "Klickt und tippt nur im Spielfenster, du kannst nebenher arbeiten.")
    Tip(groups["inmode"][3], "Holt das Spiel für jeden Klick kurz nach vorne und geht wieder zurück.")
    Tip(groups["msgsend"][1], "Normal. Legt die Eingabe in die Warteschlange des Spiels.")
    Tip(groups["msgsend"][2], "Wartet, bis das Spiel die Eingabe verarbeitet hat.`nAusprobieren, wenn Tasten im Hintergrund nicht ankommen.")
    Tip(groups["msgtarget"][1], "Schickt Eingaben an das Spielfenster selbst.")
    Tip(groups["msgtarget"][2], "Schickt Eingaben an das angeklickte Unterfenster, falls das Spiel eines hat.")
    Tip(edBgDelay, "So lange wird im Hintergrund mindestens gedrückt gehalten. 50 hat sich bewährt.")
    Tip(btnErrLog, "Öffnet Vendetta_Fehler.txt: jeder Fehler mit Uhrzeit, Seite und dem, was gerade lief.")
    Tip(tg["debug"], "Zur Fehlersuche: Die Erweckung speichert bei jedem Wurf das gelesene Bild`nund eine Zeile in Erweckung_Logs\Debug\debug.txt (höchstens 300 Bilder).`nDanach wieder ausschalten, das Speichern kostet etwas Zeit.")
    Tip(btnKeyTest, "Schickt die Taste im Hintergrund an das Spiel und prüft am Spielbild, ob sie ankam. Klappt es nicht, werden die anderen Arten probiert. Nochmal klicken = abbrechen.")
    Tip(edTestKey, "Taste für den Test. Am besten eine, die im Spiel ein Fenster öffnet (z. B. Inventar).")
    Tip(tg["keepact"], "Meldet dem Spiel beim ersten Tastendruck, es sei aktiv.`nAusprobieren, wenn Tasten im Hintergrund nicht ankommen.")
    Tip(edGameExe, "Programmname des Spiels für das automatische Zuordnen, z. B. Spiel.exe.")
    TipBy(4, "Von Inst.", "Übernimmt das Programm des Fensters der gewählten Instanz.")
    Tip(tg["autowin"], "Verteilt neue Spielfenster von selbst auf die Instanzen.")
    Tip(tg["mguard"], "Solange deine Maus im Spielfenster ist, warten die Klicks. Tasten laufen weiter.")
    Tip(edFirstDelay, "Wartezeit nach dem START-Knopf, damit du ins Spiel wechseln kannst.")
    Tip(edStopMin, "Stoppt nach so vielen Minuten von selbst. Leer = nie.")
    Tip(edStartAt, "Uhrzeit, zu der der START-Knopf loslegt, z. B. 21:30. Leer = sofort.")
    Tip(tg["minimize"], "Beim Start verschwindet das Fenster und nur die kleine Maske bleibt: türkis beim Makro, rot bei der Erweckung.")
    Tip(tg["apause"], "Pausiert, während du im Spiel tippst, damit nichts im Chat landet.")
    Tip(edPauseMs, "So lange nach deiner letzten Taste geht es weiter, in Millisekunden.")
    Tip(edExc, "Tasten, die nicht als Tippen zählen, mit Leerzeichen getrennt, z. B. w a s d.")
    ; Tasten & Klicks
    Tip(btnSeq, "Drückt die Tasten von oben nach unten und beginnt wieder von vorn.")
    Tip(edRounds, "So oft wird die Liste durchlaufen. 0 = bis du stoppst.")
    Tip(btnSgl, "Drückt eine einzelne Taste in festem Abstand, zusätzlich zur Liste.")
    Tip(btnPtShow, "Zeigt die Punkte als Nummern auf dem Bildschirm.")
    Tip(btnPtOn, "Klickt die Punkte von oben nach unten und beginnt wieder von vorn.")
    Tip(edPtRounds, "So oft wird die Liste durchlaufen. 0 = bis du stoppst.")
    for c in rowFor
        Tip(c, "Hält die Taste dauerhaft gedrückt, bis du stoppst.")
    for c in rowUnit
        Tip(c, "Umschalten: Millisekunden oder Sekunden.")
    for c in ptUnit
        Tip(c, "Umschalten: Millisekunden oder Sekunden.")
    for c in rowHold
        Tip(c, "So lange wird die Taste gehalten, in Millisekunden. Leer = kurz antippen.")
    for c in ptBtn
        Tip(c, "Umschalten: links, rechts oder mittlere Maustaste.")
    TipBy(5, "⌖ Setzen", "Drücken, dann im Spiel auf den Punkt klicken.")
    ; Instanzen
    TipBy(8, "⚙ Auto-Zuordnen", "Verteilt die offenen Spielfenster auf die Instanzen.")
    TipBy(8, "⌖", "Drücken, dann ins Spielfenster klicken.")
    for r in mRows {
        Tip(r["sk"], "Eigene Starttaste für diese Instanz. Esc löscht sie.")
        Tip(r["xk"], "Eigene Stopptaste für diese Instanz. Esc löscht sie.")
        Tip(r["go"], "Nur diese Instanz starten oder stoppen.")
    }
    ; Erweckung
    Tip(groups["erwart"][1], "Liest nur [Awakened Bonus]: keine Slots, Critical Power bis 15 und mehr. Kommt ein Stat mehrmals vor, zählt die Summe.")
    Tip(groups["erwart"][2], "Liest nur [Effect of Identification]: 2 bis 4 Slots, Critical Power 3 bis 11.")
    Tip(groups["erwart"][3], "Höllen-Waffen Lv 195: Wunsch-Stats je Waffentyp anhaken, mit den möglichen Werten.`nNochmal klicken öffnet die Auswahl.")
    Tip(btnErwWf, "Waffentyp wählen und Stats anhaken. Je Gruppe reicht eine Zeile.")
    Tip(groups["erwmode"][1], "Hält erst an, wenn alle Ziele passen.")
    Tip(groups["erwmode"][2], "Hält an, sobald so viele Ziele passen. Pflichtziele (!) müssen immer passen.")
    Tip(tg["erwinf"], "Rollt bis zum Treffer, bis die Steine leer sind oder du stoppst.")
    Tip(edErwWait, "Pause nach dem Klick, bevor der Tooltip gelesen wird.")
    Tip(btnErwCh, "Wie selten deine Ziele sind, aus deinen eigenen Protokollen. Klicken für Einzelheiten.")
    Tip(tg["erwbg"], "Rollt ohne deine Maus. Das Spiel darf verdeckt sein, aber nicht minimiert.")
    Tip(btnErwRg, "Nachschlagen: kleinster und größter Wert jedes Stats.")
    TipBy(10, "⌖  Kalibrieren", "Legt fest, wo der Enhance-Knopf und dein Item sind.`nNeu nötig, wenn das Spielfenster eine andere Größe hat.")
    TipBy(10, "✓  Punkt übernehmen", "Beim Kalibrieren: merkt sich die Stelle unter der Maus (auch F9).")
    Tip(tg["erwbox"], "Zeigt einen Kasten: gelesen wird nur, was darin steht. Leg den ganzen Tooltip hinein.`nOben ziehen = verschieben, Rand/Ecke ziehen = Größe, ✕ = aus. Aus = Tooltip wird rund um die Maus gesucht.")
    TipBy(10, "🔍  Test", "Liest den Tooltip einmal, ohne zu klicken.")
    TipBy(10, "◐  Hintergrund-Test", "Prüft ohne Klick, ob das Rollen im Hintergrund auf deinem PC geht.")
    TipBy(10, "📋  Vorlage", "Setzt den üblichen Ablauf: Enhance klicken, warten, Item anfahren.")
}

; ============================================================================
; Offene Fenster (Seite INSTANZEN): Titel ändern, verstecken, beenden
; ============================================================================
; alle Fenster, die in die Liste gehören: [{h, title, exe, pid, state}]
OwCollect() {
    all := sel["owall"], out := [], old := A_DetectHiddenWindows
    DetectHiddenWindows true
    list := WinGetList()
    DetectHiddenWindows old
    for h in list {
        try {
            if h = g.Hwnd || Erweckung.IsOwnWindow(h)
                continue
            vis := DllCall("IsWindowVisible", "ptr", h), mine := owHidden.Has(h)
            title := OwText(h)
            if !mine && !all && (!vis || title = "" || WinExStyleOf(h) & 0x80 || ErwBg.Cloaked(h))
                continue
            if !mine && (title = "" || (!vis && !DllCall("GetWindowTextLengthW", "ptr", h)))
                continue
            DllCall("GetWindowThreadProcessId", "ptr", h, "uint*", &pid := 0)
            out.Push({h: h, title: title, exe: OwExe(pid), pid: pid,
                state: !vis ? "versteckt" : DllCall("IsIconic", "ptr", h) ? "minimiert" : ""})
        }
    }
    return out
}

; Titel lesen, ohne auf ein hängendes Programm zu warten
OwText(h) {
    buf := Buffer(1024, 0)
    n := DllCall("InternalGetWindowText", "ptr", h, "ptr", buf, "int", 511)
    return n ? StrGet(buf, n, "UTF-16") : ""
}

WinExStyleOf(h) {
    return DllCall("GetWindowLongW", "ptr", h, "int", -20, "uint")
}

OwExe(pid) {
    static cache := Map()
    if !cache.Has(pid) {
        nm := ""
        try nm := ProcessGetName(pid)
        cache[pid] := nm
    }
    return cache[pid]
}

OwSlot(h) {
    s := ""
    for sl in slots
        if sl.hwnd = h
            s .= (s = "" ? "" : ", ") sl.name
    return s
}

; Liste auffrischen. Nur was sich geändert hat, damit Auswahl und Bildlauf stehen bleiben (manche Spiele schreiben
; jede Sekunde die FPS in den Titel).
OwRefresh(*) {
    global owRows
    if curPage != 8
        return
    list := OwCollect()
    same := list.Length = owRows.Length
    if same
        for i, w in list
            if w.h != owRows[i].h {
                same := false
                break
            }
    if !same {
        ; sonst springt die Reihenfolge bei jedem Fensterwechsel: bekannte behalten ihren Platz, neue ans Ende
        pos := Map(), kept := [], neu := []
        for w in list
            pos[w.h] := w
        for w in owRows
            if pos.Has(w.h)
                kept.Push(pos.Delete(w.h))
        for w in list
            if pos.Has(w.h)
                neu.Push(w)
        for w in neu
            kept.Push(w)
        list := kept
        same := list.Length = owRows.Length
        if same
            for i, w in list
                same := same && w.h = owRows[i].h
    }
    if same {
        for i, w in list
            OwSetRow(i, w)
        owRows := list
        return
    }
    row := lvOw.GetNext(), keep := row && row <= owRows.Length ? owRows[row].h : 0
    owRows := list
    lvOw.Opt("-Redraw")
    lvOw.Delete()
    for i, w in list {
        c := OwCols(w)
        lvOw.Add(w.h = keep ? "Select Focus" : "", c*)
    }
    lvOw.Opt("+Redraw")
    SetTxt(lbOwInfo, list.Length " Fenster   ·   Rechtsklick oder Doppelklick: Titel ändern")
}

OwCols(w) {
    return [(owTitles.Has(w.h) ? "✎ " : "") w.title, w.exe, OwSlot(w.h), w.state, w.pid]
}

OwSetRow(i, w) {
    c := OwCols(w)
    loop 4
        if lvOw.GetText(i, A_Index) != c[A_Index]
            lvOw.Modify(i, "Col" A_Index, c[A_Index])
}

; ohne RegEx: die bricht bei manchen Zeichen in Fenstertiteln (z. B. Emojis) mit einem Fehler ab
OwFlat(t) {
    return StrReplace(StrReplace(StrReplace(t, "`r"), "`n", " "), "`t", " ")
}

; Titel ohne den Teil, der sich ständig ändert („… | FPS: 146“)
OwStable(t) {
    p := InStr(t, "FPS", , -1)
    if !p
        return t
    rest := LTrim(SubStr(t, p + 3), " :")
    return rest != "" && IsDigit(SubStr(rest, 1, 1)) ? RTrim(SubStr(t, 1, p - 1), " |–-:") : t
}

; ------------------------------------------------------------------ Titel
OwSelected() {
    row := lvOw.GetNext()
    if !row || row > owRows.Length {
        SetInfo("Erst ein Fenster in der Liste anklicken")
        return ""
    }
    return owRows[row]
}

; false = Windows oder das Programm hat es nicht angenommen
OwSetText(h, txt) {
    res := 0
    ok := DllCall("SendMessageTimeoutW", "ptr", h, "uint", 0xC, "ptr", 0, "wstr", txt, "uint", 2, "uint", 150, "uptr*", &res)
    return ok && OwText(h) = txt
}

OwRename(*) {
    w := OwSelected()
    if !IsObject(w)
        return
    cur := owTitles.Has(w.h) ? owTitles[w.h].name : OwStable(w.title)
    r := InputBox("Neuer Titel für dieses Fenster`n(" w.exe "):", "Titel ändern", "w360 h150", cur)
    if r.Result = "OK"
        OwApply(w.h, r.Value)
}

OwApply(h, txt) {
    txt := SubStr(Trim(OwFlat(txt)), 1, 120)
    if txt = ""
        return false
    if !DllCall("IsWindow", "ptr", h) {
        SetInfo("Das Fenster gibt es nicht mehr")
        OwRefresh()
        return false
    }
    orig := owTitles.Has(h) ? owTitles[h].orig : OwText(h)
    if !OwSetText(h, txt) && OwText(h) = orig {
        SetInfo("Dieses Fenster lässt sich nicht umbenennen")
        return false
    }
    DllCall("GetWindowThreadProcessId", "ptr", h, "uint*", &pid := 0)
    owTitles[h] := {name: txt, orig: orig, pid: pid}
    winAlias[h] := SubStr(txt, 1, 30)
    SetTimer(OwKeep, 100)
    OwChanged("Titel geändert: " txt)
    return true
}

OwReset(*) {
    w := OwSelected()
    if !IsObject(w) || !owTitles.Has(w.h)
        return
    t := owTitles.Delete(w.h)
    if winAlias.Has(w.h)
        winAlias.Delete(w.h)
    OwSetText(w.h, t.orig)
    OwChanged("Titel zurückgesetzt: " t.orig)
}

; Programme, die ihren Titel selbst neu schreiben (z. B. mit FPS), bekommen unseren immer wieder
OwKeep() {
    gone := []
    for h, t in owTitles {
        if !OwSame(h, t.pid)
            gone.Push(h)
        else if OwText(h) != t.name && (!t.HasOwnProp("skip") || A_TickCount > t.skip)
            if !OwSetText(h, t.name)
                t.skip := A_TickCount + 2000          ; hängt gerade: nicht ständig darauf warten
    }
    for h in gone
        owTitles.Delete(h)
    if !owTitles.Count
        SetTimer(OwKeep, 0)
}

; ist das noch dasselbe Fenster? (Windows vergibt Nummern neu)
OwSame(h, pid) {
    if !DllCall("IsWindow", "ptr", h)
        return false
    DllCall("GetWindowThreadProcessId", "ptr", h, "uint*", &now := 0)
    return now = pid
}

OwChanged(msg) {
    RefreshWindows()
    OwRefresh()
    SaveSession()
    SetInfo(msg)
}

; ------------------------------------------------------------------ weitere Befehle
OwFront(*) {
    w := OwSelected()
    if !IsObject(w)
        return
    OwShow(w.h)
    try WinActivate("ahk_id " w.h)
}

; versteckte Fenster merkt sich Vendetta und zeigt sie beim Beenden wieder
OwHide(*) {
    w := OwSelected()
    if !IsObject(w)
        return
    DllCall("GetWindowThreadProcessId", "ptr", w.h, "uint*", &pid := 0)
    owHidden[w.h] := pid
    DllCall("ShowWindowAsync", "ptr", w.h, "int", 0)
    Sleep 80
    OwChanged("Versteckt: " w.title "  ·  beim Beenden von Vendetta kommt es zurück")
}

OwShow(h) {
    if owHidden.Has(h)
        owHidden.Delete(h)
    if !DllCall("IsWindowVisible", "ptr", h)
        DllCall("ShowWindowAsync", "ptr", h, "int", 8)
}

OwShowSel(*) {
    w := OwSelected()
    if !IsObject(w)
        return
    OwShow(w.h)
    Sleep 80
    OwChanged("Wieder sichtbar: " w.title)
}

OwShowAll() {
    for h, pid in owHidden.Clone()
        if OwSame(h, pid)
            DllCall("ShowWindowAsync", "ptr", h, "int", 8)
}

OwBind(i, *) {
    w := OwSelected()
    if !IsObject(w)
        return
    if slots[i].running || (clicking && i = curSlot) {
        SetInfo("Erst stoppen, dann das Fenster wechseln")
        return
    }
    BindWin(slots[i], w.h)
    EnsureBgMode()
    OwChanged(slots[i].name ": Fenster gebunden – " w.title)
}

OwKill(*) {
    w := OwSelected()
    if !IsObject(w)
        return
    if OwProtected(w.exe) {
        SetInfo(w.exe " gehört zu Windows und wird nicht beendet")
        return
    }
    if MsgBox("Programm wirklich beenden?`n`n" w.title "`n" w.exe "`n`nNicht Gespeichertes geht dabei verloren.", "Vendetta", "YesNo Icon! Default2") != "Yes"
        return
    if !OwSame(w.h, w.pid) {
        SetInfo("Das Fenster gibt es nicht mehr")
        OwRefresh()
        return
    }
    try ProcessClose(w.pid)
    ProcessWaitClose(w.pid, 2)
    OwChanged(ProcessExist(w.pid) ? "Ließ sich nicht beenden: " w.exe : "Beendet: " w.exe)
}

OwProtected(exe) {
    try return RegExMatch(exe, "i)^(|explorer|dwm|csrss|winlogon|wininit|services|lsass|smss|svchost|sihost|taskmgr|textinputhost|shellexperiencehost|startmenuexperiencehost|searchhost|applicationframehost|systemsettings)(\.exe)?$")
}

OwMenu(c, row, *) {
    if !row
        return
    lvOw.Modify(0, "-Select"), lvOw.Modify(row, "Select Focus")
    OwBuildMenu(row).Show()
}

OwBuildMenu(row) {
    w := owRows[row], m := Menu(), b := Menu()
    m.Add("Titel ändern …", OwRename)
    m.Default := "Titel ändern …"
    if owTitles.Has(w.h)
        m.Add("Titel zurücksetzen", OwReset)
    m.Add()
    for i, sl in slots
        b.Add(sl.name "`t" i, OwBind.Bind(i))
    m.Add("An Instanz binden", b)
    m.Add("Nach vorne holen", OwFront)
    if DllCall("IsWindowVisible", "ptr", w.h)
        m.Add("Verstecken", OwHide)
    else
        m.Add("Anzeigen", OwShowSel)
    m.Add()
    m.Add("Programm beenden …", OwKill)
    return m
}

OwTick() {
    if curPage = 8 && DllCall("IsWindowVisible", "ptr", g.Hwnd)
        try OwRefresh()
}

; ============================================================================
; Übersicht: Anzeige und Knöpfe
; ============================================================================
; was steht in welcher Karte? Instanzen der Reihe nach, der Clicker zuletzt. Passt nicht alles, führt die vorletzte weiter.
OvKind(i) {
    n := slots.Length
    if n <= 5
        return i <= n ? "slot" : i = n + 1 ? "click" : ""
    return i <= 4 ? "slot" : i = 5 ? "more" : "click"
}

OvOpen(i, *) {
    switch OvKind(i) {
        case "slot":
            SelectSlot(i)
            ShowPage(slots[i].steps.Length ? 2 : 5)
        case "more": ShowPage(8)
        case "click": ShowPage(3)
    }
}

OvGo(i, *) {
    switch OvKind(i) {
        case "slot": MultiGoStop(i)
        case "more": ShowPage(8)
        case "click": ClickerBtnToggle()
    }
    OvUpdate()
}

OvErwGo(*) {
    ErwAction("run")
}

; setzt Text/Farbe nur, wenn sich etwas ändert (läuft 10x je Sekunde)
OvCol(c, col) {
    if !c.HasOwnProp("ovCol") || c.ovCol != col {
        c.ovCol := col
        c.SetFont("c" col)
        DllCall("RedrawWindow", "Ptr", c.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x105)
    }
}

OvBg(c, bg, fg) {
    if c.bg != bg
        SetColor(c, bg, fg)
}

; Karten, die es gerade nicht gibt, bleiben verborgen
OvLayout() {
    for i, o in ovCells {
        on := curPage = 9 && OvKind(i) != ""
        for c in o.all
            if c.Visible != on
                c.Visible := on
    }
}

OvSlotText(sl, &state, &col) {
    what := ""
    if sl.steps.Length
        what .= ", Makro" (sl.presetMacro != "" ? " " sl.presetMacro : "")
    if sl.seqOn || sl.sglOn
        what .= ", Tasten"
    if sl.ptOn
        what .= ", Klickpunkte"
    col := COFF
    if sl.running {
        if IsObject(sl.hold) || IsPaused(sl)
            state := "Pausiert, " PauseReason(sl), col := CYELLOW
        else if sl.note != ""
            state := "Wartet, " sl.note, col := CYELLOW
        else
            state := sl.steps.Length ? "Schritt " sl.curStep " von " sl.steps.Length : "läuft", col := CGREEN
    } else if !sl.active
        state := "ausgeschaltet"
    else if what = ""
        state := "nichts eingestellt"
    else
        state := "Bereit" (BgMode() ? (BgName(sl) = "" ? ", kein Fenster" : ", " BgName(sl)) : "")
    return sl.name what
}

OvUpdate() {
    if curPage != 9
        return
    OvLayout()
    ; Erweckung
    run := Erweckung.Running, r := erwChRes, p := IsObject(r) && !r.pending && r.rows.Length ? r.p : ""
    SetTxt(ovErwT, run ? "Erweckung, Wurf " Max(erwRunNo, 1) : "Erweckung")
    sofar := run && p != "" && p > 0 && erwRunNo ? 1 - (1 - p) ** erwRunNo : 0
    SetTxt(ovErwR, p = "" ? "" : p <= 0 ? "so kam es bei diesem Item nie vor" : run ? ErwOdds(p) ", bis hier " ErwPct(sofar) : ErwOdds(p) ", im Schnitt " ErwDur(r.it.pace / p))
    OvCol(ovErwR, p != "" && p <= 0 ? CREDTXT : CKEYTXT)
    v := Round(sofar * 1000)
    if ovErwP.Value != v
        ovErwP.Value := v
    SetTxt(ovErwB, IsObject(erwBest) ? (run ? "Bester Wurf: " : "Bester Wurf im letzten Lauf: ") erwBest.text "   (Wurf " erwBest.no ")" : "Bester Wurf: noch keiner")
    goal := ""
    if erwArt = "Waffe"
        goal := OvWfGoal()
    else
        for l in erwRows
            if IsObject(t := ErwGoal(l))
                goal .= (goal = "" ? "" : ", ") Erweckung.GoalShort(t)
    SetTxt(ovErwG, goal = "" ? "Kein Ziel eingetragen" : "Gesucht: " goal)
    st := StrSplit(lbErwStatus.Text, "`n", "`r")[1]
    SetTxt(ovErwS, st)
    OvCol(ovErwS, SubStr(st, 1, 1) = "⏸" ? CYELLOW : CMUTED)
    SetTxt(btnOvErw, run ? "■  Stoppen" : "▶  Starten")
    OvBg(btnOvErw, run ? CRUNBG : CACC, run ? CREDTXT : "04262C")
    ; Instanzen und Clicker
    for i, o in ovCells {
        switch OvKind(i) {
            case "slot":
                txt := OvSlotText(slots[i], &state, &col), on := slots[i].running
            case "more":
                txt := "＋ " (slots.Length - 4) " weitere Instanzen", state := "unter „Instanzen“", col := COFF, on := false
            case "click":
                txt := "Clicker", on := clicking
                col := clicking ? (SelSlot().note != "" ? CYELLOW : CGREEN) : COFF
                state := clicking ? (SelSlot().note != "" ? "Wartet, " SelSlot().note : "läuft, " cps " Klicks/s") : "Bereit, " edClickKey.Value ", " (sel["unl"] ? "unbegrenzt" : edCps.Value "/s")
            default: continue
        }
        SetTxt(o.t, StrReplace(ShortText(txt, 36), "&", "&&"))
        SetTxt(o.s, StrReplace(ShortText(state, 44), "&", "&&"))
        OvCol(o.s, col = CYELLOW ? CYELLOW : CMUTED)
        OvCol(o.dot, col)
        SetTxt(o.go, OvKind(i) = "more" ? "▸" : on ? "■" : "▶")
        OvBg(o.go, on ? CRUNBG : CPANEL2, on ? CREDTXT : CTXT)
    }
    ; Tasten
    SetTxt(ovKeyT, "Tasten von " ShortText(SelSlot().name, 22))
    SetTxt(btnOvSeq, btnSeq.Text)
    OvBg(btnOvSeq, SelSlot().seqOn ? CSEL : CPANEL2, CTXT)
    for i, o in ovKeys
        SetTxt(o.unit, rowUnit[i].Text)
}

; gesuchte Waffen-Stats mit ihren Gruppen (gemerkt, die Übersicht fragt zehnmal je Sekunde)
OvWfGoal() {
    static was := "", txt := ""
    if (was == edErwTargets.Value)
        return txt
    was := edErwTargets.Value, txt := ""
    if erwRows.Length
        try txt := Erweckung.List(Erweckung.GoalList(Erweckung.ReadTargets()), ", ")
    return txt
}

; Felder aus der gewählten Instanz füllen
OvKeysLoad() {
    global ovSync
    if !IsSet(ovKeys) || !IsObject(ovKeys)
        return
    ovSync := true
    for i, o in ovKeys {
        r := SelSlot().rows[i]
        for f in ["key", "delay", "hold"]
            if o.%f%.Value != r[f]
                o.%f%.Value := r[f]
    }
    ovSync := false
}

; Änderung hier gilt sofort auch auf „Tasten & Klicks“
OvKeyChange(i, f, ctrl, *) {
    if ovSync
        return
    v := Trim(ctrl.Value)
    if slots[curSlot].rows[i][f] = v
        return
    slots[curSlot].rows[i][f] := v
    c := f = "key" ? rowKey[i] : f = "delay" ? rowDelay[i] : rowHold[i]
    if c.Value != v
        c.Value := v
}

; ------------------------------------------------------------------ bester Wurf des Laufs
ErwThrow(no, e, texts) {
    global erwBest
    score := 0, txt := "", grpBest := Map()
    for x in e.goals {
        if x.HasOwnProp("skip") && x.skip
            continue
        t := x.t, v := RegExMatch(x.show, "-?\d+(\.\d+)?", &m) ? Number(m[0]) : "", pts := 0
        if x.state = "hit"
            pts := 10
        else if v != "" && x.state != "none" && t.op != "<=" {
            lo := t.HasOwnProp("wpn") && IsObject(t.wpn.own) ? t.wpn.own[1] : IsObject(t.stat) && IsObject(s := Erweckung.Span(t.stat, erwArt)) ? s[1] : 0
            if t.val > lo
                pts := Max(0, Min(0.99, (v - lo) / (t.val - lo)))
        }
        if (Erweckung.Grp(t) = "")
            score += pts
        else if (pts > grpBest.Get(t.grp, 0))          ; je Gruppe zählt nur die beste Zeile
            score += pts - grpBest.Get(t.grp, 0), grpBest[t.grp] := pts
        if x.state = "none" || (v = "" && !IsObject(t.skills)) || (IsObject(t.skills) && x.state != "hit")
            continue
        txt .= (txt = "" ? "" : ", ") (Erweckung.IsSlotTarget(t) ? v " Slots" : IsObject(t.skills) ? x.show : Erweckung.GoalName(t) " " StrReplace(x.show, "?"))
    }
    if no = 1 || !IsObject(erwBest) || no < erwBest.last || score > erwBest.score
        erwBest := {no: no, score: score, text: txt = "" ? "nichts davon" : txt, last: no}
    else
        erwBest.last := no
}

; ============================================================================
; Fehlerprotokoll: jeder unerwartete Fehler mit Uhrzeit, Version, Seite und dem, was gerade lief, in Vendetta_Fehler.txt
; (im Programmordner). Vendetta läuft weiter, es erscheint kein Fehlerfenster über dem Spiel, nur ein Hinweis unten
; und beim ersten Mal eine Windows-Benachrichtigung. Wiederholt sich derselbe Fehler, wird nur ab und zu mitgezählt.
; Die Erweckung meldet Fehler, die sie selbst abfängt (Lauf, Test, Hintergrund), über Erweckung.OnFail hierher.
; ============================================================================
ErrFile() => A_ScriptDir "\Vendetta_Fehler.txt"

ErrUnhandled(e, mode) {
    cnt := ErrLog(e, "")
    try SetInfo("⚠  Fehler: " ErrMsg(e) "  –  steht in Vendetta_Fehler.txt")
    if cnt = 1
        try TrayTip("Ein Fehler wurde in Vendetta_Fehler.txt notiert. Vendetta läuft weiter.", "Vendetta", "Icon!")
    return mode = "ExitApp" ? 0 : 1          ; Vendetta muss ohnehin beenden: dann wie bisher melden
}

ErrMsg(e) => e is Error ? e.Message : String(e)

ErrLog(e, where := "") {
    static seen := Map(), written := 0
    cnt := 1
    try {
        isErr := e is Error
        key := isErr ? e.Message "|" e.What "|" e.Line : String(e)
        cnt := seen.Get(key, 0) + 1, seen[key] := cnt
        ; derselbe Fehler immer wieder (z. B. in einem Takt): nur beim 1., 10., 100. und jedem 1000. Mal notieren
        if (cnt > 1 && cnt != 10 && cnt != 100 && Mod(cnt, 1000)) || ++written > 300
            return cnt
        f := ErrFile()
        if FileExist(f) && FileGetSize(f) > 1000000           ; nicht endlos wachsen lassen
            FileMove(f, A_ScriptDir "\Vendetta_Fehler_alt.txt", 1)
        txt := FormatTime(, "yyyy-MM-dd HH:mm:ss") "   Vendetta " APPVERSION (cnt > 1 ? "   (" cnt ". Mal)" : "") "`n"
            . "  Wo:      " (where = "" ? "Programm" : where) "   ·   Seite: " ErrPage() "`n"
            . "  Lief:    " ErrRunning() "`n"
            . "  Fehler:  " ErrMsg(e) (isErr && e.Extra != "" ? "   [" e.Extra "]" : "") "`n"
        if isErr {
            txt .= "  Stelle:  " (e.What != "" ? e.What ", " : "") "Zeile " e.Line "`n"
            stack := StrReplace(StrReplace(e.Stack, A_ScriptDir "\", ""), "`r", "")
            for l in StrSplit(Trim(stack, "`n"), "`n")
                if A_Index <= 12
                    txt .= "           " l "`n"
        }
        FileAppend(txt "`n", f, "UTF-8")
    }
    return cnt
}

ErrPage() {
    try return Map(9, "Übersicht", 5, "Tasten & Klicks", 2, "Makro", 3, "Clicker", 10, "Erweckung", 8, "Instanzen", 4, "Einstellungen")[curPage]
    return "beim Start"
}

ErrRunning() {
    out := []
    try {
        for sl in slots
            if sl.running
                out.Push(sl.name (sl.bg ? " (Hintergrund)" : ""))
        if clicking
            out.Push("Clicker")
        if recording
            out.Push("Aufnahme")
        if Erweckung.Running
            out.Push("Erweckung" (ErwHg.On() ? " (Hintergrund)" : ""))
        if ktBusy
            out.Push("Tasten-Test")
    }
    t := ""
    for x in out
        t .= (t = "" ? "" : ", ") x
    return t = "" ? "nichts" : t
}

ErrOpen(*) {
    if !FileExist(ErrFile()) {
        SetInfo("Bisher wurde kein Fehler notiert.")
        return
    }
    try Run('notepad.exe "' ErrFile() '"')
}

; Debug-Modus der Erweckung ([Debug] Ein in der RappelzErweckung.ini, seit v2.5.8): die Lib speichert je Wurf
; das gelesene Bild und eine Zeile in Erweckung_Logs\Debug (höchstens 300 Bilder)
DebugClick(*) {
    IniWrite(sel["debug"] ? 1 : 0, Erweckung.IniPath, "Debug", "Ein")
    SetInfo(sel["debug"] ? "Debug an: jeder Wurf speichert das gelesene Bild in Erweckung_Logs\Debug (die neuesten 300) und eine Zeile in debug.txt"
        : "Debug aus: es werden keine Bilder mehr gespeichert")
}

; Schein des Mini-Icons umfärben (die Bilder entstehen beim ersten Gebrauch und bleiben in %TEMP%):
; mode 1 = roter Schein (Erweckung läuft), 2 = links türkis, rechts rot (Erweckung und Makro/Clicker laufen).
; Umgefärbt wird nur außerhalb der Maske (Bild 0 = Maske ohne Schein), Augen und Maske bleiben, wie sie sind.
MiniTint(src, mask, dst, mode) {
    static png := ""
    if !IsObject(png)
        png := Buffer(16), DllCall("ole32\CLSIDFromString", "Str", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", png)
    pS := 0, pM := 0, ok := false
    DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", src, "Ptr*", &pS)
    DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", mask, "Ptr*", &pM)
    if pS && pM {
        w := 0, h := 0, mw := 0, mh := 0
        DllCall("gdiplus\GdipGetImageWidth", "Ptr", pS, "UInt*", &w), DllCall("gdiplus\GdipGetImageHeight", "Ptr", pS, "UInt*", &h)
        DllCall("gdiplus\GdipGetImageWidth", "Ptr", pM, "UInt*", &mw), DllCall("gdiplus\GdipGetImageHeight", "Ptr", pM, "UInt*", &mh)
        if w && h && w = mw && h = mh {
            rc := Buffer(16, 0), NumPut("Int", 0, "Int", 0, "Int", w, "Int", h, rc)
            dS := Buffer(16 + 2 * A_PtrSize, 0), dM := Buffer(16 + 2 * A_PtrSize, 0)
            DllCall("gdiplus\GdipBitmapLockBits", "Ptr", pS, "Ptr", rc, "UInt", 3, "Int", 0x26200A, "Ptr", dS)
            DllCall("gdiplus\GdipBitmapLockBits", "Ptr", pM, "Ptr", rc, "UInt", 1, "Int", 0x26200A, "Ptr", dM)
            sS := NumGet(dS, 8, "Int"), pxS := NumGet(dS, 16, "Ptr"), sM := NumGet(dM, 8, "Int"), pxM := NumGet(dM, 16, "Ptr")
            loop h {
                y := A_Index - 1
                loop w {
                    x := A_Index - 1, o := y * sS + x * 4, c := NumGet(pxS, o, "UInt")
                    if !(c >> 24)
                        continue
                    f := 1 - NumGet(pxM, y * sM + x * 4 + 3, "UChar") / 255          ; 1 = reiner Schein, 0 = Maske
                    if mode = 2
                        f *= Min(1, Max(0, (x - w * 0.38) / (w * 0.24)))            ; links türkis, weicher Übergang, rechts rot
                    if f <= 0.01
                        continue
                    r := c >> 16 & 255, gn := c >> 8 & 255, b := c & 255
                    hi := Max(r, gn, b), lo := Min(r, gn, b)                         ; Helligkeit bleibt, Türkis wird Rot (Grau bleibt Grau)
                    nr := Round(r + (hi - r) * f), ng := Round(gn + (lo - gn) * f), nb := Round(b + (Min(255, lo * 1.1) - b) * f)
                    NumPut("UInt", (c & 0xFF000000) | (nr << 16) | (ng << 8) | nb, pxS, o)
                }
            }
            DllCall("gdiplus\GdipBitmapUnlockBits", "Ptr", pM, "Ptr", dM)
            DllCall("gdiplus\GdipBitmapUnlockBits", "Ptr", pS, "Ptr", dS)
            ok := !DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pS, "WStr", dst, "Ptr", png, "Ptr", 0)
        }
    }
    if pS
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pS)
    if pM
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pM)
    return ok
}
