#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn All, StdOut
#Include %A_ScriptDir%\VC2-Config.ahk
#Include %A_ScriptDir%\VC2-Input.ahk
SetTitleMatchMode(2)
global ClickProbeCounts := {Down:0,Up:0,Names:""}
global ClickProbeWindow := Gui("", "VC2 — проверка повторных кликов")
ClickProbeWindow.SetFont("s12")
ClickProbeWindow.AddText("w600 h50", "Проверка мыши в отдельном окне. Игровые команды не отправляются.")
global ClickProbeArea := ClickProbeWindow.AddButton("w600 h100", "Область проверки ЛКМ / ПКМ")
global ClickProbeStatus := ClickProbeWindow.AddText("w600 h140", "Нажатий: 0; отпусканий: 0; удерживается: 0")
global ClickProbeOutputs := VC2Outputs(ClickProbeOutput)
global ClickProbeBindings := VC2ProbeBindings("ahk_id " ClickProbeWindow.Hwnd,
    (action,base) => action.Output,ClickProbeOutputs,"F10",(*) => VC2MouseInClient(ClickProbeWindow.Hwnd))
ClickProbeBindings.Install(VC2DefaultSettings())
ClickProbeBindings.SetEnabled(true)
ClickProbeWindow.OnEvent("Close",(*) => ExitApp())
OnExit((*) => ClickProbeBindings.SetEnabled(false))
ClickProbeWindow.Show()
SetTimer(ClickProbeRefresh,100)

ClickProbeOutput(key,down) {
    global ClickProbeCounts
    if down
        ClickProbeCounts.Down += 1
    else
        ClickProbeCounts.Up += 1
    FileAppend("output " key " " (down ? "down" : "up") "`n","*")
}
ClickProbeRefresh() {
    global ClickProbeStatus, ClickProbeCounts, ClickProbeBindings
    ClickProbeStatus.Text := "Нажатий: " ClickProbeCounts.Down "; отпусканий: " ClickProbeCounts.Up
        . "; удерживается: " ClickProbeBindings.Pressed.Count "`nПоследнее имя события: " ClickProbeCounts.Names
}
class VC2ProbeBindings extends VC2Bindings {
    MouseReleaseAllowed(hotkeyName) {
        global ClickProbeCounts
        ClickProbeCounts.Names := hotkeyName
        return super.MouseReleaseAllowed(hotkeyName)
    }
}
