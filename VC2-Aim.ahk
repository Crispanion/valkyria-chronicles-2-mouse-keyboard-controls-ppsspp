#Include %A_ScriptDir%\VC2-Analog.ahk

; Camera only: distance is accumulated, including fractions. Negative credit repays the
; initial responsive pulse, so low sensitivity really emits fewer game frames.
class VC2AimMotion {
    __New(gain := 1.0, msPerCount := 1.5) {
        this.MsPerCount := gain * msPerCount
        this.Quantum := 40, this.MaxTail := 80
        this.Reset()
    }
    Reset() {
        this.Axes := [{Direction:0, Credit:0, Until:0},{Direction:0, Credit:0, Until:0}]
    }
    Add(dx, dy, now) {
        for index, delta in [dx,dy] {
            if !delta
                continue
            axis := this.Axes[index], direction := delta > 0 ? 1 : -1
            if axis.Direction != direction
                axis.Direction := direction, axis.Credit := 0, axis.Until := 0
            remaining := Max(0,axis.Until-now)
            axis.Credit := Min(this.MaxTail-remaining,axis.Credit+Abs(delta)*this.MsPerCount)
        }
    }
    State(now) {
        result := []
        for axis in this.Axes {
            if now >= axis.Until && axis.Credit > 0 {
                axis.Credit -= this.Quantum
                axis.Until := now+this.Quantum
            }
            result.Push(now < axis.Until ? axis.Direction : 0)
        }
        return result
    }
}

class VC2RawMouse {
    __New(mode, outputs, camera := 100, aim := 25, analog:=0) {
        this.Mode := mode, this.Outputs := outputs, this.PreviousMode := ""
        this.Analog := IsObject(analog) ? analog : VC2AnalogStick()
        this.Configure(camera,aim)
        this.HeaderSize := 8+2*A_PtrSize
        this.Raw := Buffer(this.HeaderSize+24,0)
        this.Callback := ObjBindMethod(this,"OnInput"), this.Timer := ObjBindMethod(this,"Pump")
        this.Enabled := false
        OnMessage(0xFF,this.Callback)
    }
    SetActive(active) {
        if this.Enabled=!!active
            return
        device := Buffer(8+A_PtrSize,0)
        NumPut("UShort",1,"UShort",2,"UInt",active ? 0x100 : 1,
            "Ptr",active ? A_ScriptHwnd : 0,device)
        if !DllCall("user32\RegisterRawInputDevices","Ptr",device,"UInt",1,"UInt",device.Size)
            throw OSError(A_LastError,"RegisterRawInputDevices")
        this.Enabled := !!active
        SetTimer(this.Timer,this.Enabled ? 10 : 0)
        if !this.Enabled
            this.Reset()
    }
    Configure(camera,aim) {
        this.Motions := Map("camera",VC2AimMotion(camera/100,2.0),"aim",VC2SmoothAim(aim))
        this.Reset()
    }
    CurrentMode() {
        mode := this.Mode.Call()
        if mode != this.PreviousMode {
            this.Reset()
            this.PreviousMode := mode
        }
        return mode
    }
    OnInput(wParam,lParam,*) {
        if !this.Enabled
            return
        mode := this.CurrentMode()
        if !this.Motions.Has(mode)
            return
        size := this.Raw.Size
        read := DllCall("user32\GetRawInputData","Ptr",lParam,"UInt",0x10000003,
            "Ptr",this.Raw,"UInt*",&size,"UInt",this.HeaderSize,"UInt")
        if read != this.Raw.Size || NumGet(this.Raw,0,"UInt") != 0
            return
        if NumGet(this.Raw,this.HeaderSize,"UShort") & 1
            return
        this.Motions[mode].Add(NumGet(this.Raw,this.HeaderSize+12,"Int"),
            NumGet(this.Raw,this.HeaderSize+16,"Int"),A_TickCount)
    }
    Pump() {
        mode := this.CurrentMode()
        if !this.Motions.Has(mode) {
            this.SetActive(false)
            return
        }
        state := this.Motions[mode].State(A_TickCount), keys := []
        if mode = "aim" {
            this.Outputs.SetOwner("mouse",[])
            keyboard := this.KeyboardStick()
            ; Explicit keyboard aiming takes precedence over mouse smoothing.
            if keyboard[1] || keyboard[2] {
                this.Analog.Release(keyboard[1],keyboard[2])
                this.Motions["aim"].Reset()
            } else if state[1] || state[2] {
                target := WinActive("ULES01417 ahk_exe PPSSPPWindows64.exe")
                this.Analog.Send(target ? WinGetPID("ahk_id " target) : 0,state[1],state[2])
            } else {
                this.Analog.Release()
            }
            return
        } else {
            if state[1]
                keys.Push(state[1]>0 ? "sc021" : "sc010")
            if state[2]
                keys.Push(state[2]>0 ? "sc02C" : "sc013")
        }
        this.Outputs.SetOwner("mouse",keys)
    }
    Reset() {
        for mode, motion in this.Motions
            motion.Reset()
        this.Outputs.SetOwner("mouse",[])
        keyboard := this.Mode.Call()!="" ? this.KeyboardStick() : [0,0]
        this.Analog.Release(keyboard[1],keyboard[2])
    }
    KeyboardStick() {
        held := this.Outputs.Counts
        return [(held.Has("sc020")?1:0)-(held.Has("sc01E")?1:0),
            (held.Has("sc01F")?1:0)-(held.Has("sc011")?1:0)]
    }
    Close() {
        this.SetActive(false)
        OnMessage(0xFF,this.Callback,0)
        this.Reset()
        this.Analog.Close()
    }
}
