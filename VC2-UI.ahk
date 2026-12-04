; Native Windows controls, with a dark palette and keyboard-accessible buttons.
; No browser runtime or external theme library is required.
class VC2SettingsWindow {
    __New(apply, current, setup:=0) {
        Critical("Off") ; Paint notifications must be handled synchronously.
        this.Apply := apply, this.Fields := Map(), this.Pages := Map()
        this.Buttons := Map(), this.Sliders := Map(), this.Nav := Map()
        this.BuildPage := "", this.ActivePage := "", this.Filling := false
        this.Bg := "12171F", this.Side := "0D1117", this.Card := "1C2430"
        this.TextColor := "EDF2F7", this.Muted := "A4B1C2", this.Accent := "73DFCA"
        this.ListHandles := Map()
        this.ListBrush := DllCall("gdi32\CreateSolidBrush","UInt",this.Color("10171F"),"Ptr")
        this.ListColorHandler := ObjBindMethod(this,"ColorList")
        OnMessage(0x134,this.ListColorHandler)
        this.Window := Gui("-MaximizeBox", "VC2 Controls")
        win := this.Window
        win.BackColor := this.Bg
        win.MarginX := 0, win.MarginY := 0
        win.SetFont("s10 c" this.TextColor, "Segoe UI")
        ; Supported on Windows 10/11; older Windows keeps its native title bar.
        try {
            DllCall("dwmapi\DwmSetWindowAttribute", "Ptr",win.Hwnd,"UInt",20,"Int*",1,"UInt",4)
            DllCall("dwmapi\DwmSetWindowAttribute", "Ptr",win.Hwnd,"UInt",35,"UInt*",this.Color(this.Side),"UInt",4)
        }

        this.Panel(0,0,220,660,this.Side)
        this.Label("VC2",24,26,172,46,29,this.Accent,700,this.Side)
        this.Label("MOUSE & CONTROLS",26,77,180,22,9,this.Muted,600,this.Side)
        this.Panel(24,118,172,1,"26313D")
        this.Label("SETTINGS",26,142,170,20,8,"7E8DA2",600,this.Side)
        this.Nav["mouse"] := this.Button("Mouse",20,178,180,46,(*) => this.SelectPage("mouse"),"nav")
        this.Nav["game"] := this.Button("Game bindings",20,234,180,46,(*) => this.SelectPage("game"),"nav")
        this.Nav["shortcuts"] := this.Button("Shortcuts",20,290,180,46,(*) => this.SelectPage("shortcuts"),"nav")
        if IsObject(setup)
            this.Button("Set up PPSSPP",20,504,180,40,setup,"quiet")

        this.BuildMousePage()
        this.BuildBindingsPage("game",1,9)
        this.BuildBindingsPage("camera",10,17)
        this.BuildShortcutsPage()
        this.BuildPage := ""
        this.Panel(220,564,760,1,"2A3442")
        this.Status := this.Label("",246,584,426,52,10,this.Muted)
        this.Button("Restore defaults",24,588,172,40,(*) => this.Reset(),"quiet")
        this.Button("Close",688,588,90,40,(*) => this.Close(),"quiet")
        this.SaveButton := this.Button("Apply changes",792,588,156,40,ObjBindMethod(this,"Save"),"primary")
        win.OnEvent("Close",(*) => this.Close())
        win.OnEvent("Escape",(*) => this.Close())
        this.Fill(current)
        this.SelectPage("mouse")
    }

    Track(control) {
        if this.BuildPage != "" {
            if !this.Pages.Has(this.BuildPage)
                this.Pages[this.BuildPage] := []
            this.Pages[this.BuildPage].Push(control)
            control.Visible := false
        }
        return control
    }

    Panel(x,y,w,h,color) {
        return this.Track(this.Window.AddText("x" x " y" y " w" w " h" h " Background" color,""))
    }

    Label(text,x,y,w,h,size:=10,color:="",weight:=400,bg:="") {
        color := color="" ? this.TextColor : color
        bg := bg="" ? this.Bg : bg
        this.Window.SetFont("s" size " w" weight " c" color,"Segoe UI")
        control := this.Track(this.Window.AddText("x" x " y" y " w" w " h" h " +0x80 Background" bg,text))
        this.Window.SetFont("s10 w400 c" this.TextColor,"Segoe UI")
        return control
    }

    Button(text,x,y,w,h,callback,kind:="quiet") {
        this.Window.SetFont("s10 w600","Segoe UI")
        control := this.Track(this.Window.AddButton("x" x " y" y " w" w " h" h,text))
        this.Buttons[control.Hwnd] := {Control:control,Kind:kind,Selected:false}
        control.OnNotify(-12,ObjBindMethod(this,"DrawButton"))
        control.OnEvent("Click",callback)
        this.Window.SetFont("s10 w400")
        return control
    }

    Header(description) {
        this.Label("CONTROL CENTER",246,28,600,20,8,this.Accent,600)
        this.Label(description,246,58,702,58,18,this.TextColor,600)
    }

    BuildMousePage() {
        this.BuildPage := "mouse"
        this.Header("Tune your camera and aiming independently.")
        this.SensitivityCard("Camera","Camera sensitivity","Look around and follow the action.",132,100)
        this.SensitivityCard("Aim","Aim sensitivity","Fine control when lining up a shot.",326,25)
    }

    SensitivityCard(which,title,description,y,defaultValue) {
        this.Panel(246,y,702,174,this.Card)
        this.Label(title,268,y+23,490,28,15,this.TextColor,600,this.Card)
        this.Label(description,268,y+61,500,24,10,this.Muted,400,this.Card)
        this.Window.SetFont("s20 w600 c" this.Accent,"Segoe UI")
        valueField := this.Track(this.Window.AddEdit("x808 y" y+20 " w88 h43 Center Number -E0x200 Background10171F",defaultValue))
        this.Label("%",905,y+29,25,30,14,this.Muted,400,this.Card)
        this.Window.SetFont("s10 w400 c" this.TextColor)
        slider := this.Track(this.Window.AddSlider("x264 y" y+117 " w664 h28 Range5-300 NoTicks AltSubmit Background" this.Card,defaultValue))
        this.%which "Value"% := valueField, this.%which "Slider"% := slider
        this.Sliders[slider.Hwnd] := slider
        slider.OnNotify(-12,ObjBindMethod(this,"DrawSlider"))
        slider.OnEvent("Change",(*) => this.SyncSlider(which))
        valueField.OnEvent("Change",(*) => this.SyncEdit(which))
    }

    BuildBindingsPage(page,first,last) {
        this.BuildPage := page
        this.Header("Choose a key or type a combination, such as Ctrl+E." Chr(10) "Blank means unassigned.")
        a := this.Button("Movement & combat",246,132,225,38,(*) => this.SelectPage("game"))
        b := this.Button("Camera & menus",483,132,225,38,(*) => this.SelectPage("camera"))
        this.Buttons[a.Hwnd].Selected := page="game"
        this.Buttons[b.Hwnd].Selected := page="camera"
        this.BindingTable(first,last,188)
        this.Label("Letter bindings work with any keyboard layout.",246,530,700,23,9,this.Muted)
    }

    BuildShortcutsPage() {
        this.BuildPage := "shortcuts"
        this.Header("Quick actions for mouse control and mode switching, available while in game.")
        this.BindingTable(18,21,132)
        this.Label("Manual mode",246,342,330,25,11,this.Accent,600)
        this.Label("Cycle between camera, aim and menu.",246,376,330,44,10,this.Muted)
        this.Label("Automatic mode",612,342,336,25,11,this.Accent,600)
        this.Label("Let VC2 detect the current scene again.",612,376,336,44,10,this.Muted)
        this.Label("You can also open settings by double-clicking the VC2 tray icon.",246,450,700,26,9,this.Muted)
    }

    BindingTable(first,last,y) {
        this.Panel(246,y,702,42+(last-first+1)*32,this.Card)
        this.Label("ACTION",266,y+14,280,20,8,this.Muted,600,this.Card)
        this.Label("PRIMARY",568,y+14,160,20,8,this.Muted,600,this.Card)
        this.Label("SECONDARY",752,y+14,170,20,8,this.Muted,600,this.Card)
        choices := ["", "LMB", "RMB", "MMB", "Mouse 4", "Mouse 5", "Space", "Enter", "Esc", "Tab", "Up", "Down", "Left", "Right"]
        Loop 26
            choices.Push(Chr(64+A_Index))
        Loop 12
            choices.Push("F" A_Index)
        choices.Push("Shift+C","Ctrl+E","Ctrl+P")
        actions := VC2Actions()
        Loop last-first+1 {
            action := actions[first+A_Index-1], rowY := y+42+(A_Index-1)*32
            this.Label(action.Label,266,rowY+4,292,27,10,this.TextColor,400,this.Card)
            fields := []
            for x in [568,752] {
                field := this.Track(this.Window.AddComboBox("x" x " y" rowY " w170 R9 Background10171F cEDF2F7",choices))
                ; Dark native drop arrow, while AHK colors the edit and list.
                DllCall("uxtheme\SetWindowTheme","Ptr",field.Hwnd,"Str","DarkMode_CFD","Ptr",0)
                info := Buffer(A_PtrSize=8 ? 64 : 52,0)
                NumPut("UInt",info.Size,info)
                if DllCall("user32\GetComboBoxInfo","Ptr",field.Hwnd,"Ptr",info) {
                    listHandle := NumGet(info,40+2*A_PtrSize,"Ptr")
                    this.ListHandles[listHandle] := true
                    DllCall("uxtheme\SetWindowTheme","Ptr",listHandle,"Str","DarkMode_Explorer","Ptr",0)
                }
                field.OnEvent("Change",(*) => this.MarkDirty())
                fields.Push(field)
            }
            this.Fields[action.Id] := fields
        }
    }

    SelectPage(page) {
        Critical("Off") ; Paint notifications must be handled synchronously.
        for id, controls in this.Pages {
            for control in controls
                control.Visible := id=page
        }
        this.ActivePage := page
        for id, control in this.Nav {
            this.Buttons[control.Hwnd].Selected := id=(page="camera" ? "game" : page)
            control.Redraw()
        }
    }

    SyncSlider(which) {
        Critical("Off") ; Paint notifications must be handled synchronously.
        this.%which "Value"%.Value := this.%which "Slider"%.Value
        this.MarkDirty()
    }

    SyncEdit(which) {
        Critical("Off") ; Paint notifications must be handled synchronously.
        value := this.%which "Value"%.Value
        if IsInteger(value) && value>=5 && value<=300
            this.%which "Slider"%.Value := Integer(value)
        this.MarkDirty()
    }

    SetStatus(text,color:="") {
        this.Status.Opt("c" (color="" ? this.Muted : color))
        this.Status.Text := text
    }

    MarkDirty(*) {
        if !this.Filling
            this.SetStatus("Unsaved changes. Apply when you're ready.","EAC58B")
    }

    Fill(settings) {
        Critical("Off") ; Paint notifications must be handled synchronously.
        this.Filling := true
        try {
            this.CameraValue.Value := settings.Camera, this.CameraSlider.Value := settings.Camera
            this.AimValue.Value := settings.Aim, this.AimSlider.Value := settings.Aim
            for action in VC2Actions() {
                Loop 2
                    this.Fields[action.Id][A_Index].Text := VC2DisplayKey(settings.Bindings[action.Id][A_Index])
            }
        } finally {
            this.Filling := false
        }
        this.SetStatus("")
    }

    Reset() {
        this.Fill(VC2DefaultSettings())
        this.SetStatus("Defaults restored in this form. Apply to save.","EAC58B")
    }

    Show(settings) {
        Critical("Off") ; Paint notifications must be handled synchronously.
        this.Fill(settings)
        this.Window.Show("w980 h660")
        ; During script startup Windows may paint before AHK dispatches
        ; custom-draw notifications. Repaint once after the event loop starts.
        SetTimer(ObjBindMethod(this,"RefreshPaint"),-30)
    }

    RefreshPaint() {
        Critical("Off")
        Sleep(-1)
        if !DllCall("user32\IsWindow","Ptr",this.Window.Hwnd)
            return
        for handle, button in this.Buttons {
            if button.Control.Visible
                button.Control.Redraw()
        }
        for handle, slider in this.Sliders {
            if slider.Visible
                slider.Redraw()
        }
    }

    Close() {
        this.Window.Hide()
    }

    Destroy() {
        OnMessage(0x134,this.ListColorHandler,0)
        DllCall("gdi32\DeleteObject","Ptr",this.ListBrush)
        this.Window.Destroy()
    }

    ColorList(dc,listHandle,*) {
        if !this.ListHandles.Has(listHandle)
            return
        DllCall("gdi32\SetTextColor","Ptr",dc,"UInt",this.Color(this.TextColor))
        DllCall("gdi32\SetBkColor","Ptr",dc,"UInt",this.Color("10171F"))
        return this.ListBrush
    }

    Save(*) {
        Critical("Off") ; Paint notifications must be handled synchronously.
        try {
            for which in ["Camera","Aim"] {
                value := this.%which "Value"%.Value
                if !IsInteger(value) || value<5 || value>300 {
                    this.SelectPage("mouse")
                    this.%which "Value"%.Focus()
                    throw ValueError(which " sensitivity must be a whole number from 5 to 300%.")
                }
            }
            candidate := {Camera:Integer(this.CameraValue.Value), Aim:Integer(this.AimValue.Value), Bindings:Map()}
            for action in VC2Actions()
                candidate.Bindings[action.Id] := [this.Fields[action.Id][1].Text,this.Fields[action.Id][2].Text]
            VC2ValidateSettings(candidate)
            message := this.Apply.Call(candidate)
            this.SetStatus(Type(message)="String" && message!="" ? message : "Saved. Your controls are up to date.",this.Accent)
        } catch as err {
            this.SetStatus(err.Message,"FFB1AC")
        }
    }

    Color(hex) {
        rgb := Integer("0x" hex)
        return ((rgb & 255)<<16) | (rgb & 0xFF00) | ((rgb>>16) & 255)
    }

    FillRect(dc,rect,color) {
        brush := DllCall("gdi32\CreateSolidBrush","UInt",this.Color(color),"Ptr")
        DllCall("user32\FillRect","Ptr",dc,"Ptr",rect,"Ptr",brush)
        DllCall("gdi32\DeleteObject","Ptr",brush)
    }

    DrawButton(control,lParam) {
        offset := A_PtrSize=8 ? 24 : 12
        if NumGet(lParam,offset,"UInt")!=1
            return 0
        dcOffset := offset+(A_PtrSize=8 ? 8 : 4)
        dc := NumGet(lParam,dcOffset,"Ptr"), rect := lParam+dcOffset+A_PtrSize
        state := NumGet(rect+16+A_PtrSize,0,"UInt")
        button := this.Buttons[control.Hwnd]
        saved := DllCall("gdi32\SaveDC","Ptr",dc)
        bg := button.Kind="primary" ? this.Accent : (button.Selected ? "203D3E" : (button.Kind="nav" ? this.Side : "242E3C"))
        fg := button.Kind="primary" ? "0C2623" : (button.Selected ? this.Accent : this.TextColor)
        if state & 1
            bg := button.Kind="primary" ? "52BDAA" : "344959"
        try {
            this.FillRect(dc,rect,button.Kind="nav" ? this.Side : this.Bg)
            brush := DllCall("gdi32\CreateSolidBrush","UInt",this.Color(bg),"Ptr")
            pen := DllCall("gdi32\CreatePen","Int",0,"Int",1,"UInt",this.Color(state & 0x10 ? this.Accent : bg),"Ptr")
            oldBrush := DllCall("gdi32\SelectObject","Ptr",dc,"Ptr",brush,"Ptr")
            oldPen := DllCall("gdi32\SelectObject","Ptr",dc,"Ptr",pen,"Ptr")
            left := NumGet(rect,0,"Int"), top := NumGet(rect,4,"Int"), right := NumGet(rect,8,"Int"), bottom := NumGet(rect,12,"Int")
            DllCall("gdi32\RoundRect","Ptr",dc,"Int",left+1,"Int",top+1,"Int",right-1,"Int",bottom-1,"Int",10,"Int",10)
            DllCall("gdi32\SelectObject","Ptr",dc,"Ptr",oldBrush)
            DllCall("gdi32\SelectObject","Ptr",dc,"Ptr",oldPen)
            DllCall("gdi32\DeleteObject","Ptr",brush)
            DllCall("gdi32\DeleteObject","Ptr",pen)
            DllCall("gdi32\SetBkMode","Ptr",dc,"Int",1)
            DllCall("gdi32\SetTextColor","Ptr",dc,"UInt",this.Color(fg))
            DllCall("gdi32\SelectObject","Ptr",dc,"Ptr",SendMessage(0x31,0,0,control))
            textRect := Buffer(16)
            DllCall("ntdll\RtlMoveMemory","Ptr",textRect,"Ptr",rect,"UPtr",16)
            if button.Kind="nav"
                NumPut("Int",left+Round(18*A_ScreenDPI/96),textRect,0)
            DllCall("user32\DrawTextW","Ptr",dc,"Str",control.Text,"Int",-1,"Ptr",textRect,"UInt",0x824 | (button.Kind="nav" ? 0 : 1))
        } finally {
            DllCall("gdi32\RestoreDC","Ptr",dc,"Int",saved)
        }
        return 4 ; CDRF_SKIPDEFAULT
    }

    DrawSlider(control,lParam) {
        offset := A_PtrSize=8 ? 24 : 12
        if NumGet(lParam,offset,"UInt")!=1
            return 0
        dc := NumGet(lParam,offset+(A_PtrSize=8 ? 8 : 4),"Ptr")
        rect := Buffer(16), thumb := Buffer(16), channel := Buffer(16)
        DllCall("user32\GetClientRect","Ptr",control.Hwnd,"Ptr",rect)
        this.FillRect(dc,rect,this.Card)
        SendMessage(0x419,0,thumb.Ptr,control) ; TBM_GETTHUMBRECT
        SendMessage(0x41A,0,channel.Ptr,control) ; TBM_GETCHANNELRECT
        x1 := NumGet(channel,0,"Int"), x2 := NumGet(channel,8,"Int")
        cx := (NumGet(thumb,0,"Int")+NumGet(thumb,8,"Int"))//2
        cy := (NumGet(thumb,4,"Int")+NumGet(thumb,12,"Int"))//2
        scale := A_ScreenDPI/96, radius := Round(6*scale), line := Max(2,Round(2*scale))
        NumPut("Int",x1,"Int",cy-line,"Int",x2,"Int",cy+line,rect)
        this.FillRect(dc,rect,"3A485A")
        NumPut("Int",cx,rect,8)
        this.FillRect(dc,rect,this.Accent)
        brush := DllCall("gdi32\CreateSolidBrush","UInt",this.Color(this.Accent),"Ptr")
        oldBrush := DllCall("gdi32\SelectObject","Ptr",dc,"Ptr",brush,"Ptr")
        oldPen := DllCall("gdi32\SelectObject","Ptr",dc,"Ptr",DllCall("gdi32\GetStockObject","Int",8,"Ptr"),"Ptr")
        DllCall("gdi32\Ellipse","Ptr",dc,"Int",cx-radius,"Int",cy-radius,"Int",cx+radius,"Int",cy+radius)
        DllCall("gdi32\SelectObject","Ptr",dc,"Ptr",oldBrush)
        DllCall("gdi32\SelectObject","Ptr",dc,"Ptr",oldPen)
        DllCall("gdi32\DeleteObject","Ptr",brush)
        if DllCall("user32\GetFocus","Ptr")=control.Hwnd {
            DllCall("user32\GetClientRect","Ptr",control.Hwnd,"Ptr",rect)
            DllCall("user32\DrawFocusRect","Ptr",dc,"Ptr",rect)
        }
        return 4 ; CDRF_SKIPDEFAULT: native keyboard and mouse behavior stays intact.
    }
}
