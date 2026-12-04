#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn All, StdOut
#Include %A_ScriptDir%\VC2-Config.ahk

; Open the real settings UI without connecting to PPSSPP or installing hooks.
; Apply validates the form, but does not write the user's settings.
OnError(PreviewError)
PreviewError(err,*) {
    FileAppend(err.Message " at " err.File ":" err.Line Chr(10) err.Stack Chr(10),"*")
    ExitApp(1)
}
settings := VC2ReadSettings(A_ScriptDir "\VC2-Settings.ini")
preview := VC2SettingsWindow((candidate) => "Preview updated.",settings)
preview.Window.Title := "VC2 Controls"
preview.Window.OnEvent("Close",(*) => ExitApp())
preview.Window.OnEvent("Escape",(*) => ExitApp())
preview.Show(settings)
