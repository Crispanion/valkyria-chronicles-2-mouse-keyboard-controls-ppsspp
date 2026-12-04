#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn All, StdOut
;@Ahk2Exe-SetName VC2 Controls
;@Ahk2Exe-SetDescription Mouse and keyboard controls for Valkyria Chronicles II
;@Ahk2Exe-SetVersion 1.0.0.0
;@Ahk2Exe-SetOrigFilename VC2-Controls.exe
#Include %A_ScriptDir%\VC2-Vision.ahk
#Include %A_ScriptDir%\VC2-Profile.ahk
#Include %A_ScriptDir%\VC2-Aim.ahk
#Include %A_ScriptDir%\VC2-Config.ahk
#Include %A_ScriptDir%\VC2-Input.ahk
#Include %A_ScriptDir%\VC2-Emulator.ahk
#Include %A_ScriptDir%\VC2-Setup.ahk

global SettingsPath := A_ScriptDir "\VC2-Settings.ini"
global ProfilePath := IniRead(SettingsPath,"PPSSPP","ProfilePath",A_MyDocuments "\PPSSPP\PSP\SYSTEM\ULES01417_ppsspp.ini")
global Ready := false, PreviousTarget := 0, Emulator := VC2EmulatorSession()
global LastRefresh := 0, LastScan := 0, LastLabel := "", NativeToggle := ""
global Vision := VC2Vision(), Screen := 0, MouseInput := 0, Bindings := 0, SettingsUI := 0
global FocusWatch := 0
global Config := VC2DefaultSettings(), Outputs := VC2Outputs(SendGameKey), StartupMessage := ""
global PollMs := Max(100,Integer(IniRead(SettingsPath,"Detection","PollMs","180")))
global Policy := VC2ModePolicy(Max(3000,Integer(IniRead(SettingsPath,"Detection","EnterWaitMs","3500"))))

if A_Args.Length && A_Args[1] = "--check" {
    FileAppend("VC2 Controls initialization OK; embedded runtime=" A_IsCompiled "; architecture=" (A_PtrSize*8) "-bit`n","*")
    ExitApp(0)
}

SetTitleMatchMode(2)
SetKeyDelay(-1,-1)
OnError(RuntimeFailure)
OnExit(Cleanup)
DllCall("user32\SetThreadDpiAwarenessContext","Ptr",-4,"Ptr")
try {
    Config := VC2ReadSettings(SettingsPath)
    if IniRead(SettingsPath,"Settings","Version","1") != "2"
        VC2SaveSettings(SettingsPath,Config)
} catch as startupError {
    StartupMessage := "Could not read settings; defaults loaded. " startupError.Message
}
; User settings are now applied inside this process. Never rewrite PPSSPP's
; profile on startup, and never ask for a routine emulator/script restart.
RefreshProfile()
Bindings := VC2Bindings("ULES01417 ahk_exe PPSSPPWindows64.exe",DispatchAction,Outputs,NativeToggle,
    IsMouseTarget,(*) => Emulator.CaptureReady)
Bindings.Install(Config)
MouseInput := VC2RawMouse(CurrentMouseMode,Outputs,Config.Camera,Config.Aim)
A_TrayMenu.Delete()
A_TrayMenu.Add("Control settings…",ShowSettings)
A_TrayMenu.Default := "Control settings…"
A_TrayMenu.ClickCount := 2
A_TrayMenu.Add("Automatic mode",EnableAuto)
A_TrayMenu.Add("Cycle mode manually",ManualMode)
A_TrayMenu.Add()
A_TrayMenu.Add("Set up PPSSPP…",SetupPPSSPP)
A_TrayMenu.Add("Open user guide",OpenUserGuide)
A_TrayMenu.Add("Exit VC2 Controls",(*) => ExitApp())
A_IconTip := "VC2 Controls — double-click for settings"
SetTimer(WatchGame,75)
FocusWatch := VC2FocusWatch(WatchGame)
WatchGame()
if A_IsCompiled || StartupMessage != "" || (A_Args.Length && A_Args[1] = "--settings")
    ShowSettings()

IsTargetActive(*) {
    global Ready
    return Ready ? WinActive("ULES01417 ahk_exe PPSSPPWindows64.exe") : 0
}

CurrentMouseMode() {
    global Emulator, Policy
    return Emulator.Running && Emulator.CaptureReady && !Policy.Blocked && IsMouseTarget() ? Policy.Mode : ""
}

IsMouseTarget(*) {
    return VC2MouseInClient(IsTargetActive())
}

SendGameKey(key,down) {
    if down && !IsTargetActive()
        return
    SendEvent("{Blind}{" key (down ? " down}" : " up}"))
}

ReleaseMouse() {
    global MouseInput, Outputs
    if IsObject(MouseInput) {
        MouseInput.SetActive(false)
        MouseInput.Reset()
    }
    Outputs.SetOwner("menu",[])
}

ReleaseEverything() {
    global Bindings, Outputs
    ReleaseMouse()
    if IsObject(Bindings)
        Bindings.Release()
    Outputs.Clear()
}

DispatchAction(action,base) {
    global Emulator, Policy, LastScan
    ; Outside clicks and mouse-off clicks pass through in the hook itself.
    ; Never replay them with SendEvent: that interferes with Windows ClickLock.
    if !IsTargetActive() || !Emulator.Running
        return ""
    switch action.Id {
        case "ToggleMouse": ToggleMouse()
        case "Manual": ManualMode()
        case "Auto": EnableAuto()
        case "Settings": ShowSettings()
        case "Pause":
            Emulator.Pause(A_TickCount)
            Policy.LoseFocus()
            ReleaseMouse()
            LastScan := 0
        case "Aim", "Fire", "Cancel", "EndTurn", "GameMenu":
            if Emulator.Desired {
                if action.Id = "Fire"
                    Policy.Fire(A_TickCount)
                else
                    Policy.Request(A_TickCount,action.Id = "Aim" && Policy.Mode != "menu")
                ReleaseMouse()
                LastScan := 0
            }
    }
    return action.Output
}

ToggleMouse() {
    global Emulator, Policy, LastScan
    ReleaseMouse()
    Emulator.Toggle()
    Policy.Request(A_TickCount,false)
    ; WatchGame compares the native flag with the desired state. Never XOR
    ; two independent switches based on a possibly stale profile value.
    LastScan := 0
    ShowMode()
}

ManualMode(*) {
    global Policy
    ReleaseMouse()
    nextMode := Policy.Mode = "camera" ? "aim" : (Policy.Mode = "aim" ? "menu" : "camera")
    Policy.SetManual(nextMode)
    ShowMode()
}

EnableAuto(*) {
    global Policy, LastScan
    Policy.Request(A_TickCount,false)
    ReleaseMouse()
    LastScan := 0
    ShowMode()
}

ShowSettings(*) {
    global SettingsUI, Config, StartupMessage, MouseInput
    ReleaseEverything()
    HideTip()
    if !IsObject(SettingsUI)
        SettingsUI := VC2SettingsWindow(ApplySettings,Config,SetupPPSSPP)
    SettingsUI.Show(Config)
    if StartupMessage != ""
        SettingsUI.SetStatus(StartupMessage,"FFB1AC")
    else if MouseInput.Analog.Error != ""
        SettingsUI.SetStatus(MouseInput.Analog.Error,"FFB1AC")
}

RefreshProfile() {
    global ProfilePath, NativeToggle, Screen, Ready, StartupMessage
    Ready := false
    problem := VC2ProfileProblem(ProfilePath)
    if problem != "" {
        StartupMessage := problem " Use Set up PPSSPP."
        return
    }
    NativeToggle := VC2NativeToggle(ProfilePath)
    ; A game config can inherit its crop setting from the global config.
    SplitPath(ProfilePath,,&systemDir)
    cropDefault := IniRead(systemDir "\ppsspp.ini","Graphics","DisplayCropTo16x9","False")
    cropped := StrLower(IniRead(ProfilePath,"Graphics","DisplayCropTo16x9",cropDefault))="true"
    Screen := VC2Screen(cropped ? 16/9 : 480/272)
    Ready := true
}

SetupPPSSPP(*) {
    global SettingsUI, SettingsPath, ProfilePath, StartupMessage, Config, Bindings, NativeToggle, Emulator
    if !IsObject(SettingsUI)
        ShowSettings()
    ReleaseEverything()
    if ProcessExist("PPSSPPWindows64.exe") || ProcessExist("PPSSPPWindows.exe") {
        SettingsUI.SetStatus("Close PPSSPP before setting up its controls.","EAC58B")
        return
    }
    selected := FileSelect(3,ProfilePath,"Select ppsspp.ini or ULES01417_ppsspp.ini in PSP\SYSTEM","PPSSPP configuration (*.ini)")
    if selected=""
        return
    try {
        target := VC2SetupTarget(selected)
        answer := MsgBox("Set up mouse and keyboard controls for Valkyria Chronicles II?" Chr(10) Chr(10)
            target Chr(10) Chr(10) "This replaces this game's keyboard/mouse mappings, keeps gamepad mappings and enables mapping combos in PPSSPP. Backups are saved beside changed files.",
            "VC2 Controls","OKCancel Iconi Default2")
        if answer!="OK"
            return
        result := VC2InstallProfile(selected)
        IniWrite(result.Profile,SettingsPath,"PPSSPP","ProfilePath")
        ProfilePath := result.Profile, StartupMessage := ""
        RefreshProfile()
        Bindings.NativeToggle := NativeToggle
        Bindings.Install(Config)
        Emulator.Suspend()
        SettingsUI.SetStatus("PPSSPP is ready. Open Valkyria Chronicles II to play.","73DFCA")
    } catch as err {
        SettingsUI.SetStatus(err.Message,"FFB1AC")
    }
}

OpenUserGuide(*) {
    guide := A_ScriptDir "\README.md"
    if FileExist(guide)
        Run('notepad.exe "' guide '"')
    else
        MsgBox("Use Set up PPSSPP and select ppsspp.ini in your PSP\SYSTEM folder, with PPSSPP closed. Then open Valkyria Chronicles II (ULES01417)." Chr(10) Chr(10)
            "Supported: the verified PPSSPP 1.20.4 Windows x64 build. AutoHotkey is not required for the EXE.","VC2 Controls","Iconi")
}

ApplySettings(candidate) {
    global Config, SettingsPath, Bindings, MouseInput, LastLabel, StartupMessage
    VC2ValidateSettings(candidate)
    ReleaseEverything()
    previous := Config
    try {
        Bindings.Install(candidate)
        VC2SaveSettings(SettingsPath,candidate)
    } catch as err {
        Bindings.Install(previous)
        throw err
    }
    Config := candidate
    MouseInput.Configure(Config.Camera,Config.Aim)
    LastLabel := "", StartupMessage := ""
}

WatchGame() {
    global PreviousTarget, Emulator, Policy, Vision, Screen, LastScan, PollMs, Outputs, LastRefresh, Bindings, MouseInput, NativeToggle
    target := IsTargetActive()
    if target != PreviousTarget {
        Emulator.Suspend()
        Bindings.SetEnabled(false)
        ReleaseEverything()
        Policy.LoseFocus()
        PreviousTarget := target
        LastScan := 0
        if !target {
            HideTip()
            return
        }
    }
    if !target {
        ReleaseMouse()
        return
    }
    wasRunning := Emulator.Running, wasCaptured := Emulator.CaptureReady
    state := VC2EmulationState(target)
    nativeMouse := state=1 ? MouseInput.Analog.MouseControl(WinGetPID("ahk_id " target)) : -1
    ; Hashing/reading may outlast a focus change. No keys or cursor operations
    ; may be sent to the new foreground app.
    if target!=IsTargetActive() {
        Emulator.Suspend()
        Bindings.SetEnabled(false)
        ReleaseEverything()
        return
    }
    operation := Emulator.Observe(state,nativeMouse,A_TickCount)
    Bindings.SetEnabled(Emulator.Running)
    if !Emulator.Running {
        ReleaseEverything()
        if wasRunning
            Policy.LoseFocus()
        if state=0 && A_TickCount-LastRefresh>=500 {
            VC2RefreshCursor(target)
            LastRefresh := A_TickCount
        }
        ShowMode()
        return
    }
    if !wasRunning {
        ; Saving/loading may dismiss the pause screen without a second Esc.
        ; Reclassify the actual returned frame, not the cached CAMERA label.
        Policy.Request(A_TickCount,false)
        LastScan := 0
        VC2RefreshCursor(target)
    }
    if operation="toggle" {
        ReleaseMouse()
        if target=IsTargetActive() && VC2EmulationState(target)=1 {
            SendGameKey(NativeToggle,true)
            Sleep(25)
            SendGameKey(NativeToggle,false)
        } else {
            Emulator.Suspend()
        }
    }
    if !Emulator.CaptureReady {
        ReleaseMouse()
        ; Also refresh when disabling, once PPSSPP has acknowledged the flag.
        if nativeMouse=0 && !Emulator.Desired
            VC2RefreshCursor(target)
        ShowMode()
        return
    }
    if !wasCaptured
        VC2RefreshCursor(target)
    if !Policy.Manual && A_TickCount-LastScan >= PollMs {
        LastScan := A_TickCount
        generation := Policy.Generation
        try
            result := Screen.Capture(target) ? Vision.Classify(Screen.Ptr) : "unknown"
        catch
            result := "unknown"
        if generation != Policy.Generation || target != IsTargetActive() || !Emulator.Running
            return
        Policy.Observe(result,A_TickCount)
    }
    ; Only menu navigation uses PPSSPP's native mouse gate now.
    mouseInside := IsMouseTarget()
    MouseInput.SetActive(mouseInside && !Policy.Blocked && (Policy.Mode="aim" || Policy.Mode="camera"))
    Outputs.SetOwner("menu",mouseInside && !Policy.Blocked && Policy.Mode = "menu" ? ["F7"] : [])
    if A_TickCount-LastRefresh >= 500 {
        Outputs.Refresh("F7")
        VC2RefreshCursor(target)
        LastRefresh := A_TickCount
    }
    ShowMode()
}

KeyLabel(id) {
    global Config
    for value in Config.Bindings[id] {
        if Trim(value) != ""
            return VC2DisplayKey(value)
    }
    return "Unassigned"
}

ShowMode() {
    global Policy, Emulator, LastLabel, Config, MouseInput
    labels := Map("camera","CAMERA " Config.Camera "%","aim","AIM " Config.Aim "%","menu","MENU")
    label := !Emulator.Running ? "PPSSPP MENU / PAUSED" : (!Emulator.Desired ? "MOUSE OFF"
        : (!Emulator.CaptureReady ? "RESTORING MOUSE CONTROL…" : (Policy.Blocked ? "DETECTING MODE…" : labels[Policy.Mode])))
    label .= Policy.Manual ? " (manual)" : " (auto)"
    if Emulator.Running && Emulator.Desired && MouseInput.Analog.Error!=""
        label := "Mouse connection error — see settings"
    else if Emulator.Failed
        label := "PPSSPP did not confirm the mouse toggle"
    if label = LastLabel
        return
    LastLabel := label
    A_IconTip := "VC2: " label
    if IsTargetActive() {
        CoordMode("ToolTip","Client")
        hint := Emulator.Running ? KeyLabel("ToggleMouse") " — mouse; " KeyLabel("Settings") " — settings" : "Desktop mouse"
        ToolTip("VC2: " label "`n" hint,20,55)
        SetTimer(HideTip,-1700)
    }
}

HideTip() {
    ToolTip()
}

Cleanup(*) {
    global MouseInput, FocusWatch, Bindings
    if IsObject(FocusWatch)
        FocusWatch.Close()
    if IsObject(Bindings)
        Bindings.SetEnabled(false)
    ReleaseEverything()
    if IsObject(MouseInput)
        MouseInput.Close()
    HideTip()
}

RuntimeFailure(err,*) {
    ReleaseEverything()
    FileAppend(FormatTime(,"yyyy-MM-dd HH:mm:ss") " | " err.Message " | " err.File ":" err.Line "`n",
        A_ScriptDir "\VC2-errors.log","UTF-8")
    TrayTip("Details saved to VC2-errors.log in the application folder.","VC2 Controls error")
    ExitApp(1)
}
