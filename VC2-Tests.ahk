#Requires AutoHotkey v2.0
#SingleInstance Off
#Warn All, StdOut
#Include %A_ScriptDir%\VC2-Vision.ahk
#Include %A_ScriptDir%\VC2-Profile.ahk
#Include %A_ScriptDir%\VC2-Aim.ahk
#Include %A_ScriptDir%\VC2-Config.ahk
#Include %A_ScriptDir%\VC2-Input.ahk
#Include %A_ScriptDir%\VC2-Emulator.ahk
#Include %A_ScriptDir%\VC2-Setup.ahk

global Passed := 0, Failed := 0
OnError(TestError)
TestError(err, *) {
    FileAppend("ERROR: " err.Message " at " err.File ":" err.Line "`n" err.Stack "`n", "*")
    ExitApp(2)
}
Assert(condition, message) {
    global Passed, Failed
    if condition {
        Passed += 1
    } else {
        Failed += 1
        FileAppend("FAIL: " message "`n", "*")
    }
}

vision := VC2Vision()
Assert(!IsObject(VC2AnalogStick.Layout("unknown")),"unknown emulator builds have no writable controller layout")
Assert(VC2AnalogStick.Layout(VC2AnalogStick.OfficialExeHash).Stick=0x121E9B8,"official PPSSPP 1.20.4 uses its separately verified controller address")
Assert(VC2AnalogStick.Layout(VC2AnalogStick.ExeHash).Stick=0x12189C8,"the previously supported local build keeps its original controller address")
start := A_TickCount
Loop Read A_ScriptDir "\tests\fixtures\cases.tsv" {
    cols := StrSplit(A_LoopReadLine, "`t")
    raw := FileRead(A_ScriptDir "\tests\fixtures\" cols[1] ".bgra", "RAW")
    imageResultTest := vision.Classify(raw.Ptr)
    Assert(imageResultTest = cols[2], cols[1] ": expected " cols[2] ", got " imageResultTest)
}
FileAppend("Image cases completed in " (A_TickCount-start) " ms`n", "*")

p := VC2ModePolicy(3500)
p.Observe("camera",1000), p.Observe("camera",1360)
Assert(p.Gate()="F6", "stable camera uses camera gate")
p.Request(1400,true)
Assert(p.Gate()="", "RMB immediately releases camera")
for t in [1600,2000,2500,3000,4000]
    p.Observe("camera",t)
Assert(p.Gate()="", "old camera frame during 3-second animation must not resume camera")
p.Observe("aim",4200), p.Observe("aim",4380)
Assert(p.Gate()="F9", "actual aim frame enables fast aiming before timeout")
p.Observe("camera",4500)
Assert(p.Gate()="F9", "one camera classification does not flicker the mode")
p.Request(4600,false)
p.Observe("camera",4800), p.Observe("camera",5160)
Assert(p.Gate()="F6", "leaving aim returns to camera")
p.Request(5300,true)
for t in [5500,5900,6500,7300,8500]
    p.Observe("camera",t)
Assert(p.Gate()="", "failed aim request still waits full interval")
p.Observe("camera",8980)
Assert(p.Gate()="F6", "camera returns if aim never appeared")
p.Observe("menu",9200), p.Observe("menu",9400)
Assert(p.Gate()="F6", "transient missing HUD does not switch to menu")
p.Observe("menu",9950)
Assert(p.Gate()="F7", "stable non-battle UI uses original directional menu controls")
p.Request(10000,false)
p.Observe("unknown",11000)
Assert(p.Gate()="", "capture failure never implies menu or camera")
generation := p.Generation
p.SetManual("aim")
p.Observe("camera",11500)
Assert(p.Generation!=generation && p.Gate()="F9", "manual selection invalidates in-flight automatic result")
p.LoseFocus()
Assert(p.Gate()="", "losing focus releases every gate")
p.Request(12000,false)
p.Observe("aim",12100), p.Observe("aim",12300)
Assert(!p.Manual && p.Gate()="F9", "automatic mode can resume after manual override")

; Prompt disappearance while aiming is not evidence for a menu or a camera.
p.Observe("battle",12500), p.Observe("battle",13000)
Assert(p.Gate()="F9", "aim survives a disappearing prompt when battle HUD is visible")
p.Fire(13200)
Assert(p.Gate()="", "firing immediately releases aim directions")
p.Observe("aim",13300), p.Observe("aim",13500)
Assert(p.Gate()="", "stale aim frames immediately after a shot stay blocked")
p.Observe("battle",13700), p.Observe("battle",14200)
Assert(p.Gate()="", "post-shot fallback waits for animation")
p.Observe("menu",14300), p.Observe("menu",14400)
Assert(p.Gate()="" && p.ShotAt=13200,"animation with hidden HUD cannot erase the recorded shot")
p.Observe("battle",16800), p.Observe("battle",17200)
Assert(p.Gate()="F6", "post-shot camera restores with HUD but no prompt or map letters")
p.Observe("battle",17500), p.Observe("battle",18000)
Assert(p.Gate()="F6", "camera remains usable after shot fallback finishes")
p.Request(18100,true)
p.Observe("battle",18500), p.Observe("battle",19000)
Assert(p.Gate()="", "battle fallback respects new RMB transition")
p.Observe("aim",20000), p.Observe("aim",20200)
Assert(p.Gate()="F9", "next aiming action works after a shot")
p.Fire(20400)
p.Observe("unknown",22000), p.Observe("unknown",25000)
Assert(p.Gate()="", "elapsed shot timer alone never enables input on a black frame")
p.Observe("menu",25200), p.Observe("menu",26000)
Assert(p.Gate()="F7" && p.ShotAt=-1, "real menu clears post-shot context")
p.Observe("battle",26500), p.Observe("battle",27000)
Assert(p.Gate()="", "HUD without battle history cannot resurrect an old mode")

; Lancers may have neither the weapon prompt nor a visible shot counter.
lancerPolicyTest := VC2ModePolicy(3500)
lancerPolicyTest.Observe("camera",1000), lancerPolicyTest.Observe("camera",1400)
lancerPolicyTest.Request(1500,true)
lancerPolicyTest.Observe("battle",2000), lancerPolicyTest.Observe("battle",4800)
Assert(lancerPolicyTest.Gate()="","lancer fallback waits for the aiming transition")
lancerPolicyTest.Observe("battle",5000), lancerPolicyTest.Observe("battle",5200)
Assert(lancerPolicyTest.Gate()="F9","requested aim with battle HUD works without either label or counter")
lancerPolicyTest.Observe("battle",6000)
Assert(lancerPolicyTest.Gate()="F9","lancer aim persists after the request has been consumed")
lancerPolicyTest.Request(6100,false)
lancerPolicyTest.Observe("camera",6400), lancerPolicyTest.Observe("camera",6800)
Assert(lancerPolicyTest.Gate()="F6","leaving lancer aim restores the camera")
lancerPolicyTest.Request(7000,true)
lancerPolicyTest.Observe("unknown",11000), lancerPolicyTest.Observe("unknown",12000)
Assert(lancerPolicyTest.Gate()="","aim request alone cannot enable input on an unrecognized screen")
lancerPolicyTest.Observe("menu",13000), lancerPolicyTest.Observe("menu",13700)
Assert(lancerPolicyTest.Gate()="F7" && !lancerPolicyTest.EnteringAim,"a real menu cancels the pending aim request")

deploymentPolicyTest := VC2ModePolicy()
deploymentPolicyTest.Observe("camera",1000), deploymentPolicyTest.Observe("camera",1400)
deploymentRawTest := FileRead(A_ScriptDir "\tests\fixtures\deployment.bgra","RAW")
deploymentModeTest := vision.Classify(deploymentRawTest.Ptr)
deploymentPolicyTest.Observe(deploymentModeTest,2000), deploymentPolicyTest.Observe(deploymentModeTest,2750)
Assert(deploymentPolicyTest.Gate()="F7" && deploymentPolicyTest.LastBattleMode="","real deployment map switches from camera to menu and clears battle history")
Assert(vision.HasHUD(deploymentRawTest.Ptr)<.65,"deployment's dark panels cannot substitute for the blue battle HUD")

; Keep the existing CAMERA pulse behavior unchanged.
aimMotionTest := VC2AimMotion(5)
for aimDeltaTest in [1,2,8,40,4000,-1,-4000] {
    aimMotionTest.Reset()
    aimMotionTest.Add(aimDeltaTest,0,1000)
    Assert(aimMotionTest.State(1001)[1]=(aimDeltaTest>0?1:-1), "raw movement responds at delta " aimDeltaTest)
    Loop 25
        aimMotionTest.State(1001+A_Index*5)
    Assert(aimMotionTest.State(1131)[1]=0, "raw movement stops promptly at delta " aimDeltaTest)
}
aimMotionTest.Reset()
aimContinuousTest := true
Loop 500 {
    aimTimeTest := 1000+A_Index*10
    aimMotionTest.Add(100,0,aimTimeTest)
    aimContinuousTest := aimContinuousTest && aimMotionTest.State(aimTimeTest+9)[1]=1
}
Assert(aimContinuousTest,"five seconds of fast motion never drops the held direction")
aimMotionTest.Add(-1,-1,6010)
Assert(aimMotionTest.State(6011)[1]=-1 && aimMotionTest.State(6011)[2]=-1,"reversal cancels old direction immediately and supports diagonals")
aimMotionTest.Reset()
Assert(aimMotionTest.State(6012)[1]=0 && aimMotionTest.State(6012)[2]=0,"mode/focus reset discards pending motion")
aimMotionTest.Add(1,0,7000), aimMotionTest.Add(0,0,7020)
aimMotionTest.State(7000)
Assert(aimMotionTest.State(7041)[1]=0,"zero-delta button or wheel packets cannot prolong aiming")
MeasureMotion(gain, interval := 10, packet := 1) {
    measuredMotion := VC2AimMotion(gain)
    activeTime := 0
    Loop 1020 {
        now := A_Index*10
        if now <= 10000 && Mod(now,interval)=0
            measuredMotion.Add(packet,0,now)
        activeTime += measuredMotion.State(now)[1] != 0 ? 10 : 0
    }
    return activeTime
}
fullResponse := MeasureMotion(1), quarterResponse := MeasureMotion(.25)
Assert(quarterResponse < fullResponse*.35 && quarterResponse > fullResponse*.2,"25% sensitivity actually produces about one quarter of the movement")
Assert(Abs(MeasureMotion(1,200,20)-fullResponse)<=40,"same distance in different packet sizes has the same response")
Assert(MeasureMotion(.05)>0 && MeasureMotion(.05)<quarterResponse,"very low sensitivity accumulates tiny movements without a velocity threshold")

; Aiming now varies stick magnitude, rather than holding full deflection for
; the same minimum 40 ms. These tests exercise continuous values and decay.
smoothTest := VC2SmoothAim(100)
smoothMagnitudesTest := []
for smoothDeltaTest in [1,2,4,8,40,4000] {
    smoothTest.Reset()
    smoothTest.Add(smoothDeltaTest,0,1000)
    smoothMagnitudesTest.Push(smoothTest.State(1000)[1])
    Assert(smoothTest.State(1000)[1]>0 && smoothTest.State(1000)[1]<=1,"analog responds at delta " smoothDeltaTest)
    Assert(smoothTest.State(1160)[1]=0,"analog returns to neutral after stopping at delta " smoothDeltaTest)
}
Assert(smoothMagnitudesTest[1]<smoothMagnitudesTest[2] && smoothMagnitudesTest[2]<smoothMagnitudesTest[3]
    && smoothMagnitudesTest[3]<smoothMagnitudesTest[4],"small movements have distinct proportional magnitudes, not equal full-stick steps")
Assert(Abs(smoothMagnitudesTest[2]/smoothMagnitudesTest[1]-2)<.00001,"twice the small movement produces twice the stick deflection")
Assert(VC2StickByte(smoothMagnitudesTest[1])<VC2StickByte(smoothMagnitudesTest[2])
    && VC2StickByte(smoothMagnitudesTest[2])<255,"different small movements remain different in actual PSP bytes")
smoothTest.Reset(), smoothTest.Add(2,1,1000)
smoothStartTest := smoothTest.State(1000)
smoothLaterTest := smoothTest.State(1010)
Assert(smoothLaterTest[1]>0 && smoothLaterTest[1]<smoothStartTest[1],"smooth input has no 40 ms full-strength plateau")
smoothTest.Add(-1,-1,1011)
Assert(smoothTest.State(1011)[1]<0 && smoothTest.State(1011)[2]<0,"both axes reverse immediately without the old tail")
smoothTest.Add(0,0,1100)
Assert(smoothTest.State(1171)[1]=0,"zero-motion mouse packets cannot prolong the smoothing tail")
smoothTest.Add(2,2,1200), smoothTest.Reset()
Assert(smoothTest.State(1201)[1]=0 && smoothTest.State(1201)[2]=0,"focus reset clears both analog axes")
smoothLowTest := VC2SmoothAim(25)
smoothLowTest.Add(1,0,1000)
Assert(Abs(smoothLowTest.State(1000)[1]*4-smoothMagnitudesTest[1])<.00001,"aim sensitivity scales magnitude continuously")
Assert(VC2StickByte(0)=128 && VC2StickByte(-1)=0 && VC2StickByte(1)=255,"controller center and endpoints use the full byte range")
Assert(VC2StickByte(-2)=0 && VC2StickByte(2)=255,"oversized controller inputs are clamped")

; Exercise the real two-byte Windows transport only against this test process.
; Sentinel bytes catch accidental writes outside the controller pair.
transportBufferTest := Buffer(8,0xA5)
transportTest := VC2AnalogStick()
transportTest.Handle := DllCall("kernel32\OpenProcess","UInt",0x438,"Int",false,"UInt",DllCall("GetCurrentProcessId"),"Ptr")
transportTest.Address := transportBufferTest.Ptr+3
try {
    Assert(transportTest.WritePair(.25,-.5),"native controller transport can write two analog bytes")
    Assert(NumGet(transportBufferTest,3,"UChar")=160 && NumGet(transportBufferTest,4,"UChar")=64,"native transport preserves fractional magnitude and Y direction")
    transportTest.Owned := true
    transportTest.Release()
    Assert(NumGet(transportBufferTest,3,"UChar")=128 && NumGet(transportBufferTest,4,"UChar")=128,"release restores neutral")
    Assert(VC2Hex(transportBufferTest)="A5A5A58080A5A5A5","transport and release leave every surrounding byte unchanged")
} finally {
    transportTest.Close()
}
Assert(!transportTest.Alive() && !transportTest.WritePair(1,1),"a closed process cannot receive movement")
hashPathTest := A_Temp "\VC2-hash-test-" DllCall("GetCurrentProcessId")
try {
    FileAppend("abc",hashPathTest,"UTF-8-RAW")
    Assert(VC2SHA256(hashPathTest)="BA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD","executable verification uses a known-correct SHA-256 implementation")
} finally {
    FileDelete(hashPathTest)
}
unsupportedTest := VC2AnalogStick()
Assert(!unsupportedTest.Attach(DllCall("GetCurrentProcessId")) && unsupportedTest.Handle=0
    && unsupportedTest.Error!="","unknown executables are rejected before controller access")

; Configuration validation, migration, persistence and duplicate protection.
settingsTest := VC2DefaultSettings()
VC2ValidateSettings(settingsTest)
Assert(settingsTest.Bindings["ToggleMouse"][1]="P" && settingsTest.Aim=25,"defaults preserve P and reduce aim sensitivity")
Assert(VC2ParseKey("Ctrl+Shift+c").Key=VC2ParseKey("Shift+Control+C").Key,"equivalent modifier spellings have the same identity")
Assert(VC2ParseKey("ПКМ").Key="RButton" && VC2ParseKey("Пробел").Key="sc039","Russian mouse and keyboard labels are accepted")
Assert(VC2ParseKey("RMB").Key=VC2ParseKey("ПКМ").Key && VC2ParseKey("LMB").Key=VC2ParseKey("ЛКМ").Key,"English mouse labels preserve existing bindings")
Assert(VC2ParseKey("Ctrl+Mouse 4").Key=VC2ParseKey("Ctrl+Мышь 4").Key,"English side-button combinations preserve their physical key")
Assert(VC2DisplayKey("Shift+ПКМ")="Shift+RMB" && VC2DisplayKey("Вверх")="Up","legacy key labels display in English without losing modifiers")
Assert(VC2ParseKey("").Key="","secondary binding can be removed")
settingsRejected := false
settingsTest.Bindings["Aim"][1] := "P"
try VC2ValidateSettings(settingsTest)
catch
    settingsRejected := true
Assert(settingsRejected,"duplicate keys cannot replace a working configuration")
settingsTest := VC2DefaultSettings()
settingsTemp := A_Temp "\VC2-settings-test-" DllCall("GetCurrentProcessId") ".ini"
try {
    FileAppend("[Aim]`r`nGain=5`r`n",settingsTemp,"CP0")
    IniWrite(180,settingsTemp,"Detection","PollMs")
    Assert(VC2ReadSettings(settingsTemp).Aim=25,"legacy fixed-pulse gain migrates to reduced sensitivity")
    settingsTest.Camera := 140, settingsTest.Aim := 15
    settingsTest.Bindings["Aim"] := ["Мышь 4","Ctrl+E"]
    VC2SaveSettings(settingsTemp,settingsTest)
    roundTripSettings := VC2ReadSettings(settingsTemp)
    Assert(roundTripSettings.Camera=140 && roundTripSettings.Aim=15,"both sensitivities survive a reload independently")
    Assert(roundTripSettings.Bindings["Aim"][2]="Ctrl+E","custom combinations survive a reload")
    Assert(roundTripSettings.Bindings["Aim"][1]="Мышь 4","Russian button labels survive migration from an ANSI file")
    Assert(NumGet(FileRead(settingsTemp,"RAW"),0,"UShort")=0xFEFF,"settings are stored in Unicode for the Windows INI API")
    Assert(IniRead(settingsTemp,"Detection","PollMs")="180","saving UI settings preserves detection tuning")
} finally {
    if FileExist(settingsTemp)
        FileDelete(settingsTemp)
}

; Real hotkey registration under an always-false context: no game keys sent.
outputEvents := []
fakeOutputs := VC2Outputs((key,down) => outputEvents.Push([key,down]))
fakeOutputs.SetOwner("mouse",["sc02C"])
fakeOutputs.SetOwner("button",["sc02C"])
fakeOutputs.SetOwner("mouse",[])
Assert(outputEvents.Length=1 && fakeOutputs.Counts["sc02C"]=1,"releasing the mouse does not release a shared user key")
fakeOutputs.Clear()
Assert(outputEvents.Length=2 && !outputEvents[2][2],"focus loss releases all output owners once")
mouseScopeTest := {Inside:false,Enabled:true}
testBindings := VC2Bindings("VC2 nonexistent test window ahk_exe VC2-no-process.exe",
    (action,base) => action.Output,fakeOutputs,"F10",(*) => mouseScopeTest.Inside,(*) => mouseScopeTest.Enabled)
testBindings.Install(VC2DefaultSettings())
Assert(!testBindings.Enabled,"bindings start disabled outside the game")
testBindings.SetEnabled(true)
settingsTest := VC2DefaultSettings()
settingsTest.Bindings["Forward"] := ["T", ""]
testBindings.Install(settingsTest)
Assert(testBindings.Registered.Has("key|$*sc014"),"remapped hotkeys install without restarting")
testAction := VC2Actions()[1]
testParsed := VC2ParseKey("Ctrl+T")
testBindings.Down(testAction,testParsed)
testBindings.Up(testParsed.Physical)
Assert(fakeOutputs.Counts.Count=0,"release by physical key works even when modifiers were released first")
testBindings.Release()
Assert(!testBindings.MouseAllowed("$*LButton"),"an outside click is never a game action even while game focus is retained")
mouseScopeTest.Inside := true
Assert(testBindings.MouseAllowed("$*LButton"),"mouse bindings work within the active game client")
mouseScopeTest.Enabled := false
Assert(!testBindings.MouseAllowed("$*LButton") && !testBindings.MouseAllowed("$*RButton"),"mouse-off clicks pass natively without synthetic down/up pairs")
settingsTest.Bindings["ToggleMouse"] := ["Мышь 4", ""]
testBindings.Install(settingsTest)
Assert(testBindings.MouseAllowed("$*XButton1"),"mouse-bound toggle can re-enable mouse capture")
Assert(testBindings.MouseAllowed("~$*XButton1"),"mouse toggle accepts the permanent name inherited from its first pass-through variant")
Assert(testBindings.Registered.Has("outside|~$*LButton") && testBindings.Registered.Has("outside|~$*LButton up"),"outside clicks and releases both have native pass-through variants for ClickLock")
Assert(!testBindings.MouseReleaseAllowed("$*LButton up"),"native ClickLock release is never consumed without a matching remapped press")
mousePressTest := VC2ParseKey("ЛКМ")
testBindings.Down(VC2Actions()[6],mousePressTest)
Assert(testBindings.MouseReleaseAllowed("$*LButton up"),"only a mouse press remapped by this script owns its matching release")
Assert(testBindings.MouseReleaseAllowed("~$*LButton up"),"real AHK release name includes the first variant's tilde and must release the first click")
testBindings.Up(mousePressTest.Physical)
Assert(!testBindings.MouseReleaseAllowed("$*LButton up") && fakeOutputs.Counts.Count=0,"mouse release clears game input and restores native release handling")

; Route repeated clicks through the ACTUAL permanent names first registered
; for each hotkey. Calling Up directly would hide the tilde-name regression.
mouseScopeTest.Enabled := true
for repeatClickTest in [{Action:VC2Actions()[6],Key:"ЛКМ"},{Action:VC2Actions()[5],Key:"ПКМ"}] {
    repeatParsedTest := VC2ParseKey(repeatClickTest.Key)
    permanentDownTest := "", permanentUpTest := ""
    for registeredTokenTest, registeredEntryTest in testBindings.Registered {
        if registeredEntryTest.Scope!="outside"
            continue
        if VC2HotkeyIdentity(registeredEntryTest.Name)=VC2HotkeyIdentity(repeatParsedTest.Key)
            permanentDownTest := registeredEntryTest.Name
        if VC2HotkeyIdentity(registeredEntryTest.Name)=VC2HotkeyIdentity(repeatParsedTest.Physical " up")
            permanentUpTest := registeredEntryTest.Name
    }
    Assert(permanentDownTest!="" && permanentUpTest!="","repeat test uses installed callback names for " repeatClickTest.Key)
    repeatEventStartTest := outputEvents.Length
    repeatReleasedTest := true
    Loop 5 {
        if testBindings.MouseAllowed(permanentDownTest)
            testBindings.Down(repeatClickTest.Action,repeatParsedTest)
        if testBindings.MouseReleaseAllowed(permanentUpTest)
            testBindings.Up(repeatParsedTest.Physical)
        repeatReleasedTest := repeatReleasedTest && testBindings.Pressed.Count=0 && fakeOutputs.Counts.Count=0
    }
    repeatPairsTest := outputEvents.Length-repeatEventStartTest=10
    if repeatPairsTest {
        Loop 10 {
            repeatEventTest := outputEvents[repeatEventStartTest+A_Index]
            repeatPairsTest := repeatPairsTest && repeatEventTest[1]=repeatClickTest.Action.Output
                && repeatEventTest[2]=Mod(A_Index,2)
        }
    }
    Assert(repeatPairsTest && repeatReleasedTest,"five consecutive " repeatClickTest.Key " clicks each send one game down/up pair and leave no held button")
}
testBindings.Down(VC2Actions()[6],mousePressTest)
Assert(testBindings.MouseReleaseAllowed("~*$LBUTTON UP"),"release identity tolerates prefix order and letter case")
testBindings.Up(mousePressTest.Physical)
mouseScopeTest.Enabled := false
settingsTest.Bindings["ToggleMouse"] := ["Ctrl+Shift+Мышь 4", ""]
testBindings.Install(settingsTest)
Assert(testBindings.MouseAllowed("~*+$^XBUTTON1"),"mouse toggle tolerates modifier order in AHK's permanent name")
Assert(!testBindings.MouseAllowed("~$*XButton1"),"normalization does not drop required Ctrl/Shift modifiers")
testBindings.SetEnabled(false)
testBindings.Down(testAction,testParsed)
Assert(testBindings.Pressed.Count=0 && fakeOutputs.Counts.Count=0,"a queued hotkey cannot emit input after focus loss")
testBindings.SetEnabled(true)
testBindings.Down(testAction,testParsed)
Assert(fakeOutputs.Counts.Count=1,"focus return re-enables configured keys")
testBindings.SetEnabled(false)
Assert(fakeOutputs.Counts.Count=0 && testBindings.Pressed.Count=0,"focus loss releases keys and clears pressed state")
Assert(!VC2MouseInClient(0),"missing foreground game never captures the mouse")

focusEventsTest := []
focusWatchTest := VC2FocusWatch((*) => focusEventsTest.Push(1))
Assert(focusWatchTest.Hook!=0,"Windows foreground notifications can be installed")
focusWatchTest.Notify()
focusWatchTest.Close()
Assert(focusEventsTest.Length>=1 && !focusWatchTest.Hook && !focusWatchTest.Callback,"focus notification and hook cleanup work without desktop input")

; Check the actual settings controls and save/error handlers without showing
; a test window or sending any desktop input.
uiSavesTest := []
uiSettingsTest := VC2SettingsWindow((candidate) => uiSavesTest.Push(candidate),VC2DefaultSettings())
uiSettingsTest.CameraValue.Value := 120
uiSettingsTest.AimValue.Value := 15
uiSettingsTest.Save()
Assert(uiSavesTest.Length=1 && uiSavesTest[1].Camera=120 && uiSavesTest[1].Aim=15,"GUI passes both sensitivity values to the live apply handler")
uiSettingsTest.Fields["Forward"][1].Text := "P"
uiSettingsTest.Save()
Assert(uiSavesTest.Length=1 && InStr(uiSettingsTest.Status.Text,"assigned twice"),"GUI displays duplicate binding errors without applying them")
uiSettingsTest.Fill(VC2DefaultSettings())
Assert(uiSavesTest.Length=1 && uiSettingsTest.AimValue.Value=25,"reset edits the form but does not silently save")
uiSettingsTest.AimValue.Value := ""
uiSettingsTest.Save()
Assert(uiSavesTest.Length=1 && InStr(uiSettingsTest.Status.Text,"whole number"),"empty sensitivity is explained without applying settings")
uiSettingsTest.Fill(roundTripSettings)
Assert(uiSettingsTest.Fields["Aim"][1].Text="Mouse 4" && roundTripSettings.Bindings["Aim"][1]="Мышь 4","opening settings translates legacy labels without mutating saved configuration")
uiSettingsTest.SelectPage("camera")
Assert(uiSettingsTest.ActivePage="camera" && uiSettingsTest.Fields["CameraLeft"][1].Visible && !uiSettingsTest.Fields["Forward"][1].Visible,"binding pages expose the intended controls")
uiSettingsTest.Destroy()

; Installation tests operate only on temporary copies, never live settings.
temp := A_Temp "\VC2-test-" DllCall("GetCurrentProcessId") ".ini"
backup := temp ".backup"
try {
    FileCopy(A_ScriptDir "\tests\fixtures\profile-before-fix.ini",temp,true)
    IniWrite("1-44",temp,"ControlMapping","Toggle mouse input")
    movement := RegExReplace(IniRead(temp,"ControlMapping","An.Up"),",1-139:2-4055", "")
    camera := IniRead(temp,"ControlMapping","L")
    Assert(VC2ProfileNeedsUpdate(temp,1.1),"old profile requires installation")
    VC2UpdateProfile(temp,1.1,backup)
    Assert(!VC2ProfileNeedsUpdate(temp,1.1),"updated profile is recognized")
    Assert(IniRead(temp,"ControlMapping","Toggle mouse input")="1-44","user's P binding is unchanged")
    Assert(VC2NativeToggle(temp)="sc019","P forwards without recursion")
    Assert(IniRead(temp,"ControlMapping","L")=camera,"camera bindings are unchanged")
    Assert(InStr(IniRead(temp,"ControlMapping","An.Up"),movement)=1,"existing WASD and gamepad bindings are preserved")
    firstProfileTest := FileRead(temp)
    VC2UpdateProfile(temp,1.1,backup)
    Assert(FileRead(temp)=firstProfileTest,"installation is idempotent")
    Assert(Float(IniRead(backup,"Control","AnalogSensitivity"))=5.5,"backup retains previous sensitivity")
    Assert(Float(IniRead(temp,"Control","AnalogSensitivity"))=1.1,"aim gain no longer changes the global analog response")
    Assert(!InStr(IniRead(temp,"ControlMapping","An.Up"),"2-4055"),"old native mouse aim binding is removed")
    Assert(InStr("," IniRead(temp,"ControlMapping","An.Up") ",",",1-37,"),"new raw aim sends a direct analog key, without combo decay")
    IniWrite("1-140",temp,"ControlMapping","Toggle mouse input")
    Assert(VC2NativeToggle(temp)="F10","P can forward to an older emulator binding without rewriting it")
    Assert(!InStr(IniRead(temp,"ControlMapping","Cross"),"1-139:"),"fast-aim gate cannot fire via mouse motion")
} finally {
    if FileExist(temp)
        FileDelete(temp)
    if FileExist(backup)
        FileDelete(backup)
}

#Include %A_ScriptDir%\tests\setup_cases.ahk

; Allocate/release the actual bitmap surface without taking any screen capture.
surface := VC2Screen()
Assert(surface.Ptr!=0 && surface.Bitmap!=0,"screen buffer allocation works")
surface := 0
; Exercise the real Windows registration and cleanup, with input disabled.
rawModeTest := {Value:""}
mockAnalogTest := VC2MockAnalog()
rawMouseTest := VC2RawMouse((*) => rawModeTest.Value,fakeOutputs,100,25,mockAnalogTest)
Assert(!rawMouseTest.Enabled && !HasRawMouseTest(),"Windows has no raw mouse registration outside the game")
rawMouseTest.Pump()
Assert(fakeOutputs.Counts.Count=0,"disabled raw input cannot emit movement")
rawMouseTest.Configure(50,10)
Assert(rawMouseTest.Motions["camera"].MsPerCount=1 && Abs(rawMouseTest.Motions["aim"].Scale-.15)<.00001,"sensitivity updates affect the intended mode only")
rawModeTest.Value := "aim"
rawMouseTest.SetActive(true)
SetTimer(rawMouseTest.Timer,0)
Assert(rawMouseTest.Enabled && HasRawMouseTest(),"entering mouse control registers raw input in Windows")
rawMouseTest.Pump()
rawMouseTest.Motions["aim"].Add(1,0,A_TickCount)
rawMouseTest.Pump()
Assert(mockAnalogTest.Events.Length=1 && mockAnalogTest.Events[1][1]>0 && mockAnalogTest.Events[1][1]<1
    && fakeOutputs.Counts.Count=0,"aim adapter sends a fractional stick value without directional key pulses")
fakeOutputs.SetOwner("keyboard-test",["sc020"])
rawMouseTest.Pump()
Assert(!mockAnalogTest.Owned && mockAnalogTest.Released[1]=1 && mockAnalogTest.Released[2]=0,"held movement key takes priority and is restored on releasing mouse ownership")
fakeOutputs.SetOwner("keyboard-test",[])
rawMouseTest.Motions["aim"].Add(1,0,A_TickCount)
rawMouseTest.Pump()
rawModeTest.Value := ""
rawMouseTest.Pump()
Assert(!mockAnalogTest.Owned && mockAnalogTest.Released[1]=0 && mockAnalogTest.Released[2]=0,"focus loss neutralizes the stick")
Assert(!rawMouseTest.Enabled && !HasRawMouseTest(),"focus loss removes the actual Windows background mouse registration")
mockEventCountTest := mockAnalogTest.Events.Length
rawModeTest.Value := "camera"
rawMouseTest.SetActive(true)
SetTimer(rawMouseTest.Timer,0)
rawMouseTest.Pump()
rawMouseTest.Motions["camera"].Add(1,0,A_TickCount)
rawMouseTest.Pump()
Assert(fakeOutputs.Counts.Has("sc021") && mockAnalogTest.Events.Length=mockEventCountTest,"camera retains its original key output and never uses the new analog transport")
rawModeTest.Value := "menu"
rawMouseTest.Pump()
Assert(fakeOutputs.Counts.Count=0,"menu transition releases camera output")
rawMouseTest.Close()
#Include %A_ScriptDir%\tests\emulator_cases.ahk
FileAppend("Passed " Passed ", failed " Failed "`n", "*")
ExitApp(Failed ? 1 : 0)

class VC2MockAnalog {
    __New() {
        this.Events := [], this.Owned := false, this.Released := [0,0]
    }
    Send(pid,x,y) {
        this.Events.Push([x,y]), this.Owned := true
        return true
    }
    Release(x:=0,y:=0) {
        if this.Owned
            this.Released := [x,y]
        this.Owned := false
    }
    Close() {
        this.Release()
    }
}

HasRawMouseTest() {
    registeredCountTest := 0, registeredSizeTest := 8+A_PtrSize
    DllCall("user32\GetRegisteredRawInputDevices","Ptr",0,"UInt*",&registeredCountTest,"UInt",registeredSizeTest,"UInt")
    if !registeredCountTest
        return false
    registeredDataTest := Buffer(registeredCountTest*registeredSizeTest,0)
    registeredResultTest := DllCall("user32\GetRegisteredRawInputDevices","Ptr",registeredDataTest,
        "UInt*",&registeredCountTest,"UInt",registeredSizeTest,"UInt")
    if registeredResultTest=0xFFFFFFFF
        throw OSError()
    Loop registeredResultTest {
        registeredOffsetTest := (A_Index-1)*registeredSizeTest
        if NumGet(registeredDataTest,registeredOffsetTest,"UShort")=1
            && NumGet(registeredDataTest,registeredOffsetTest+2,"UShort")=2
            return true
    }
    return false
}
