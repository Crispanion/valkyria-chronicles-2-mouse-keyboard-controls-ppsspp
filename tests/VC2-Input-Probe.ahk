#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn All, StdOut
global RawA := 0, RawB := 0, Remapped := 0
global ProbeGui := Gui("", "VC2 — проверка переназначения")
global ProbeText := ProbeGui.AddText("w460 h80", "A → B. Ожидание проверки.")
ProbeGui.OnEvent("Close", (*) => ExitApp())
device := Buffer(8+A_PtrSize,0)
NumPut("UShort",1,"UShort",6,"UInt",0,"Ptr",ProbeGui.Hwnd,device)
if !DllCall("user32\RegisterRawInputDevices","Ptr",device,"UInt",1,"UInt",device.Size)
    ExitApp(2)
OnMessage(0xFF,ObserveProbe)
ProbeGui.Show()
#HotIf WinActive("ahk_id " ProbeGui.Hwnd)
$*sc01E::ProbeDown()
$*sc01E up::SendEvent("{sc030 up}")
#HotIf
ProbeDown() {
    global Remapped
    Remapped += 1
    SendEvent("{sc030 down}")
    RefreshProbe()
}
ObserveProbe(wParam,lParam,*) {
    global RawA, RawB
    header := 8+2*A_PtrSize, size := header+16, packet := Buffer(size,0)
    if DllCall("user32\GetRawInputData","Ptr",lParam,"UInt",0x10000003,"Ptr",packet,"UInt*",&size,"UInt",header,"UInt") != packet.Size
        return
    if NumGet(packet,0,"UInt") != 1 || NumGet(packet,header+8,"UInt") != 0x100
        return
    vk := NumGet(packet,header+6,"UShort")
    RawA += vk = 0x41, RawB += vk = 0x42
    RefreshProbe()
}
RefreshProbe() {
    global ProbeText, RawA, RawB, Remapped
    ProbeText.Text := "Переназначений: " Remapped "`nRaw Input A: " RawA "`nRaw Input B: " RawB
}
