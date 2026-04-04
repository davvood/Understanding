--[[
    Understanding  v4 (modified with Emotes tab)
    No library  •  Low detection  •  Live player list
    Toggle keybinds (right-click)  •  Config system
]]

if _G.UnderstandingDestroy then pcall(_G.UnderstandingDestroy) task.wait(0.05) end

-- ════════════════════════════════════
-- SERVICES
-- ════════════════════════════════════
local Players         = game:GetService("Players")
local RunService      = game:GetService("RunService")
local UserInputSvc    = game:GetService("UserInputService")
local TweenService    = game:GetService("TweenService")
local Lighting        = game:GetService("Lighting")
local GroupService    = game:GetService("GroupService")
local VirtualUser     = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")
local HttpService     = game:GetService("HttpService")
local GuiService      = game:GetService("GuiService")
local Stats           = game:GetService("Stats")
local VoiceChatService = game:GetService("VoiceChatService")
local VoiceChatInternal = nil
pcall(function()
    VoiceChatInternal = game:GetService("VoiceChatInternal")
end)

local lp  = Players.LocalPlayer
local cam = workspace.CurrentCamera

-- ════════════════════════════════════
-- HELPERS
-- ════════════════════════════════════
local conns          = {}
local ToggleRegistry = {}  -- label -> handle {Get,Set,GetKey,SetKey}
local SliderRegistry  = {}  -- label -> {Get, Set}
local tabCallbacks   = {}  -- tabName -> function called on open

local function gc(c) table.insert(conns, c) return c end

-- Shared: rejoin + voice countdown (used by Settings / Visuals)
local autoRejoinConn     = nil
local autoRejoinEnabled  = false
local rejoinLock         = false
local lastRejoinAttempt  = 0
local voiceCountdownUntil = nil -- os.clock() when voice lockout countdown ends
local VOICE_DC_COUNTDOWN_SEC = 330 -- ~5.5 min; moderation / typical voice ban window
local function getChar()  return lp.Character end
local function getRoot()  return lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") end
local function getHuman() return lp.Character and lp.Character:FindFirstChildOfClass("Humanoid") end
local function isR15()
    local h = getHuman()
    return h and h.RigType == Enum.HumanoidRigType.R15
end

-- ════════════════════════════════════
-- PALETTE
-- ════════════════════════════════════
local C = {
    bg0         = Color3.fromRGB(13,  13,  17),
    bg1         = Color3.fromRGB(20,  20,  26),
    bg2         = Color3.fromRGB(28,  28,  36),
    bg3         = Color3.fromRGB(38,  38,  50),
    accent      = Color3.fromRGB(108, 82,  230),
    accentHover = Color3.fromRGB(130, 100, 255),
    green       = Color3.fromRGB(72,  199, 116),
    red         = Color3.fromRGB(200, 65,  65),
    txt         = Color3.fromRGB(225, 225, 235),
    dim         = Color3.fromRGB(130, 130, 148),
    border      = Color3.fromRGB(48,  48,  64),
}

-- ════════════════════════════════════
-- UI PRIMITIVES
-- ════════════════════════════════════
local function corner(r, p)
    local o = Instance.new("UICorner"); o.CornerRadius = UDim.new(0, r); o.Parent = p
end
local function stroke(col, th, tr, p)
    local o = Instance.new("UIStroke"); o.Color = col; o.Thickness = th; o.Transparency = tr; o.Parent = p
end
local function tw(obj, t, props)
    TweenService:Create(obj, TweenInfo.new(t, Enum.EasingStyle.Quad), props):Play()
end

local function mkFrame(parent, size, pos, bg, bgTr, zi, clips)
    local f = Instance.new("Frame")
    f.Size = size or UDim2.new(1,0,0,36)
    f.Position = pos or UDim2.new(0,0,0,0)
    f.BackgroundColor3 = bg or C.bg2
    f.BackgroundTransparency = bgTr or 0
    f.BorderSizePixel = 0
    if zi    then f.ZIndex = zi end
    if clips then f.ClipsDescendants = clips end
    f.Parent = parent
    return f
end

local function mkLabel(parent, size, pos, text, col, ts, font, xa, zi)
    local l = Instance.new("TextLabel")
    l.Size = size or UDim2.new(1,0,1,0)
    l.Position = pos or UDim2.new(0,0,0,0)
    l.BackgroundTransparency = 1
    l.BorderSizePixel = 0
    l.Text = text or ""
    l.TextColor3 = col or C.txt
    l.TextSize = ts or 13
    l.Font = font or Enum.Font.Gotham
    l.TextXAlignment = xa or Enum.TextXAlignment.Left
    l.TextTruncate = Enum.TextTruncate.AtEnd
    if zi then l.ZIndex = zi end
    l.Parent = parent
    return l
end

local function mkBtn(parent, size, pos, text, bg, tc, ts, font)
    local b = Instance.new("TextButton")
    b.Size = size or UDim2.new(1,0,1,0)
    b.Position = pos or UDim2.new(0,0,0,0)
    b.BackgroundColor3 = bg or C.bg2
    b.BackgroundTransparency = 0
    b.BorderSizePixel = 0
    b.AutoButtonColor = false
    b.Text = text or ""
    b.TextColor3 = tc or C.txt
    b.TextSize = ts or 13
    b.Font = font or Enum.Font.GothamSemibold
    b.TextXAlignment = Enum.TextXAlignment.Left
    b.Parent = parent
    return b
end

-- ════════════════════════════════════
-- SCREEN GUI
-- ════════════════════════════════════
local gui = Instance.new("ScreenGui")
gui.Name = "FKL" .. tostring(math.random(1000, 9999))
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = lp:WaitForChild("PlayerGui")

-- ════════════════════════════════════
-- NOTIFICATION
-- ════════════════════════════════════
local function notify(title, body, dur)
    dur = dur or 3
    local nf = mkFrame(gui, UDim2.fromOffset(260,56), UDim2.new(1,10,0,12), C.bg2, 0, 100)
    corner(8, nf); stroke(C.border, 1, 0.3, nf)
    local acc = mkFrame(nf, UDim2.fromOffset(3,36), UDim2.fromOffset(0,10), C.accent, 0, 101); corner(2, acc)
    mkLabel(nf, UDim2.new(1,-14,0,18), UDim2.fromOffset(12,8),  title, C.txt, 13, Enum.Font.GothamBold, nil, 101)
    mkLabel(nf, UDim2.new(1,-14,0,14), UDim2.fromOffset(12,30), body,  C.dim, 11, nil, nil, 101)
    tw(nf, 0.22, {Position = UDim2.new(1,-270,0,12)})
    task.delay(dur, function()
        tw(nf, 0.18, {Position = UDim2.new(1,10,0,12)})
        task.delay(0.25, function() if nf and nf.Parent then nf:Destroy() end end)
    end)
end

-- ════════════════════════════════════
-- MAIN WINDOW
-- ════════════════════════════════════
local WIN_W, WIN_H, TAB_W = 720, 500, 130

local win = mkFrame(gui, UDim2.fromOffset(WIN_W,WIN_H), UDim2.new(0.5,-WIN_W/2,0.5,-WIN_H/2), C.bg1, 0, 1, true)
corner(10, win); stroke(C.border, 1, 0, win); win.Active = true

local titleBar = mkFrame(win, UDim2.new(1,0,0,38), UDim2.new(0,0,0,0), C.bg0)
mkLabel(titleBar, UDim2.new(1,-80,1,0), UDim2.fromOffset(14,0), "Understanding Menu", C.txt, 15, Enum.Font.GothamBold)

local closeBtn = mkBtn(titleBar, UDim2.fromOffset(28,28), UDim2.new(1,-34,0.5,-14), "x",
    Color3.fromRGB(55,25,25), Color3.fromRGB(220,100,100), 18, Enum.Font.GothamBold)
closeBtn.TextXAlignment = Enum.TextXAlignment.Center; corner(6, closeBtn)

-- Drag
do
    local dragging, ds, sp
    titleBar.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true; ds = i.Position; sp = win.Position
        end
    end)
    gc(UserInputSvc.InputChanged:Connect(function(i)
        if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - ds
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset+d.X, sp.Y.Scale, sp.Y.Offset+d.Y)
        end
    end))
    gc(UserInputSvc.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end))
end

local menuOpen = true
local function setVisible(v) menuOpen = v; win.Visible = v end
closeBtn.MouseButton1Click:Connect(function() setVisible(false) end)

local toggleKey = Enum.KeyCode.C
gc(UserInputSvc.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == toggleKey then setVisible(not menuOpen) end
end))

-- ════════════════════════════════════
-- SIDEBAR + CONTENT
-- ════════════════════════════════════
local sidebar = mkFrame(win, UDim2.new(0,TAB_W,1,-38), UDim2.fromOffset(0,38), C.bg0)
do
    local sl = Instance.new("UIListLayout"); sl.Padding = UDim.new(0,2); sl.SortOrder = Enum.SortOrder.LayoutOrder; sl.Parent = sidebar
    local sp = Instance.new("UIPadding"); sp.PaddingTop = UDim.new(0,8); sp.PaddingLeft = UDim.new(0,6); sp.PaddingRight = UDim.new(0,6); sp.Parent = sidebar
end
mkFrame(win, UDim2.new(0,1,1,-38), UDim2.new(0,TAB_W,0,38), C.border)
local contentArea = mkFrame(win, UDim2.new(1,-TAB_W,1,-38), UDim2.new(0,TAB_W,0,38), C.bg1, 1)

-- ════════════════════════════════════
-- TAB SYSTEM
-- ════════════════════════════════════
local Pages   = {}
local TabBtns = {}
local activeTab = nil

local function selectTab(name)
    if activeTab == name then return end
    activeTab = name
    for n, pg in pairs(Pages)   do pg.Visible = (n == name) end
    for n, bt  in pairs(TabBtns) do
        local on = (n == name)
        tw(bt, 0.12, {BackgroundTransparency = on and 0 or 1, TextColor3 = on and C.txt or C.dim})
        local bar = bt:FindFirstChild("Bar"); if bar then bar.Visible = on end
    end
    local cb = tabCallbacks[name]; if cb then pcall(cb) end
end

local function addTab(name, order)
    local bt = mkBtn(sidebar, UDim2.new(1,0,0,34), nil, name, C.bg2, C.dim, 13, Enum.Font.GothamSemibold)
    bt.LayoutOrder = order; bt.BackgroundTransparency = 1
    do local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0,14); p.Parent = bt end
    corner(6, bt)
    local bar = mkFrame(bt, UDim2.fromOffset(3,18), UDim2.new(0,0,0.5,-9), C.accent); bar.Name = "Bar"; bar.Visible = false; corner(2, bar)
    bt.MouseButton1Click:Connect(function() selectTab(name) end)
    bt.MouseEnter:Connect(function() if activeTab ~= name then tw(bt,0.1,{TextColor3=C.txt}) end end)
    bt.MouseLeave:Connect(function() if activeTab ~= name then tw(bt,0.1,{TextColor3=C.dim}) end end)

    local pg = Instance.new("ScrollingFrame")
    pg.Name = name.."_page"; pg.Size = UDim2.new(1,0,1,0); pg.BackgroundTransparency = 1
    pg.BorderSizePixel = 0; pg.ScrollBarThickness = 3; pg.ScrollBarImageColor3 = C.accent
    pg.AutomaticCanvasSize = Enum.AutomaticSize.Y; pg.CanvasSize = UDim2.new(0,0,0,0)
    pg.Visible = false; pg.Parent = contentArea
    do
        local pl = Instance.new("UIListLayout"); pl.Padding = UDim.new(0,6); pl.SortOrder = Enum.SortOrder.LayoutOrder; pl.Parent = pg
        local pp = Instance.new("UIPadding"); pp.PaddingTop = UDim.new(0,10); pp.PaddingLeft = UDim.new(0,10); pp.PaddingRight = UDim.new(0,12); pp.PaddingBottom = UDim.new(0,10); pp.Parent = pg
    end
    TabBtns[name] = bt; Pages[name] = pg
    return pg
end

-- ════════════════════════════════════
-- CONTEXT MENU (right-click keybind)
-- ════════════════════════════════════
local ctxBackdrop = nil
local ctxPopup    = nil

local function closeCtx()
    if ctxBackdrop and ctxBackdrop.Parent then ctxBackdrop:Destroy() end
    if ctxPopup    and ctxPopup.Parent    then ctxPopup:Destroy()    end
    ctxBackdrop = nil; ctxPopup = nil
end

local function openCtx(label, getKey, setKey)
    closeCtx()

    -- Backdrop catches outside clicks
    local bd = Instance.new("TextButton")
    bd.Size = UDim2.new(1,0,1,0); bd.BackgroundTransparency = 1
    bd.Text = ""; bd.AutoButtonColor = false; bd.ZIndex = 199; bd.Parent = gui
    bd.MouseButton1Click:Connect(closeCtx)
    ctxBackdrop = bd

    -- Popup
    local mp  = UserInputSvc:GetMouseLocation()
    local vpx = cam.ViewportSize.X; local vpy = cam.ViewportSize.Y
    local W, H = 210, 96
    local px = math.min(mp.X + 4, vpx - W - 4)
    local py = math.min(mp.Y + 4, vpy - H - 4)

    local ctx = mkFrame(gui, UDim2.fromOffset(W, H), UDim2.fromOffset(px, py), C.bg0, 0, 200)
    corner(8, ctx); stroke(C.accent, 1, 0.4, ctx)
    ctxPopup = ctx

    -- Title bar
    local tf = mkFrame(ctx, UDim2.new(1,0,0,26), nil, C.bg2, 0, 201); corner(8, tf)
    mkFrame(tf, UDim2.new(1,0,0,8), UDim2.new(0,0,1,-8), C.bg2, 0, 202)  -- fill bottom to square it
    mkLabel(tf, UDim2.new(1,-8,1,0), UDim2.fromOffset(8,0), label, C.txt, 11, Enum.Font.GothamBold, nil, 202)

    local cur = getKey()
    mkLabel(ctx, UDim2.new(1,-16,0,14), UDim2.fromOffset(8,28),
        cur and ("Bound: " .. cur.Name) or "No keybind set", C.dim, 10, nil, nil, 201)

    -- Set button
    local setB = mkBtn(ctx, UDim2.new(1,-16,0,24), UDim2.fromOffset(8,44),
        "Set Keybind", C.bg3, C.txt, 11, Enum.Font.GothamSemibold)
    setB.ZIndex = 201; setB.TextXAlignment = Enum.TextXAlignment.Center; corner(5, setB)
    setB.MouseEnter:Connect(function() tw(setB,0.1,{BackgroundColor3=C.bg3:Lerp(Color3.new(1,1,1),0.08)}) end)
    setB.MouseLeave:Connect(function() tw(setB,0.1,{BackgroundColor3=C.bg3}) end)

    -- Clear button
    local clrB = mkBtn(ctx, UDim2.new(1,-16,0,24), UDim2.fromOffset(8,70),
        "Clear Keybind", Color3.fromRGB(50,20,20), C.dim, 11, Enum.Font.Gotham)
    clrB.ZIndex = 201; clrB.TextXAlignment = Enum.TextXAlignment.Center; corner(5, clrB)
    clrB.MouseEnter:Connect(function() tw(clrB,0.1,{BackgroundColor3=Color3.fromRGB(75,25,25)}) end)
    clrB.MouseLeave:Connect(function() tw(clrB,0.1,{BackgroundColor3=Color3.fromRGB(50,20,20)}) end)

    local listening = false
    setB.MouseButton1Click:Connect(function()
        if listening then return end; listening = true
        setB.Text = "Press any key..."; setB.TextColor3 = C.accent
        local kc; kc = UserInputSvc.InputBegan:Connect(function(i)
            if i.UserInputType ~= Enum.UserInputType.Keyboard then return end
            kc:Disconnect()
            if i.KeyCode == Enum.KeyCode.Escape then closeCtx(); return end
            setKey(i.KeyCode)
            notify("Keybind Set", label .. "  →  " .. i.KeyCode.Name, 2)
            closeCtx()
        end)
    end)

    clrB.MouseButton1Click:Connect(function()
        setKey(nil)
        notify("Keybind Cleared", label, 2)
        closeCtx()
    end)
end

-- ════════════════════════════════════
-- WIDGET HELPERS
-- ════════════════════════════════════

local function wSection(pg, order, title)
    local f = mkFrame(pg, UDim2.new(1,0,0,24), nil, C.bg1, 1); f.LayoutOrder = order
    mkLabel(f, UDim2.new(1,0,1,0), nil, title:upper(), C.accent, 10, Enum.Font.GothamBold)
end

local function wToggle(pg, order, label, default, cb)
    local r = mkFrame(pg, UDim2.new(1,0,0,36), nil, C.bg2); r.LayoutOrder = order; corner(6, r)
    local nameLbl = mkLabel(r, UDim2.new(1,-58,1,0), UDim2.fromOffset(12,0), label, C.txt, 13)
    local state = default or false
    local pill  = mkFrame(r, UDim2.fromOffset(38,20), UDim2.new(1,-50,0.5,-10), state and C.accent or C.bg3); corner(10, pill)
    local knob  = mkFrame(pill, UDim2.fromOffset(14,14), state and UDim2.fromOffset(21,3) or UDim2.fromOffset(3,3), Color3.new(1,1,1)); corner(7, knob)

    -- Forward-declare so setKeybind closure can call setState
    local setState
    local boundKey  = nil
    local boundConn = nil

    local function setKeybind(key)
        if boundConn then boundConn:Disconnect(); boundConn = nil end
        boundKey = key
        if key then
            boundConn = gc(UserInputSvc.InputBegan:Connect(function(i, gp)
                if gp then return end
                if i.KeyCode == key then setState(not state) end
            end))
            nameLbl.Text = label .. "  [" .. key.Name .. "]"
        else
            nameLbl.Text = label
        end
    end

    setState = function(v)
        state = v
        tw(pill, 0.15, {BackgroundColor3 = v and C.accent or C.bg3})
        tw(knob, 0.15, {Position = v and UDim2.fromOffset(21,3) or UDim2.fromOffset(3,3)})
        pcall(cb, v)
    end

    local hit = mkBtn(r, UDim2.new(1,0,1,0), nil, "", C.bg2, C.txt, 13); hit.BackgroundTransparency = 1
    hit.MouseButton1Click:Connect(function() setState(not state) end)
    hit.MouseButton2Click:Connect(function()
        openCtx(label, function() return boundKey end, setKeybind)
    end)
    r.MouseEnter:Connect(function() tw(r,0.1,{BackgroundColor3=C.bg3}) end)
    r.MouseLeave:Connect(function() tw(r,0.1,{BackgroundColor3=C.bg2}) end)

    local handle = {
        Get    = function() return state   end,
        Set    = setState,
        GetKey = function() return boundKey end,
        SetKey = setKeybind,
    }
    ToggleRegistry[label] = handle
    return handle
end

local function wButton(pg, order, label, cb)
    local r = mkFrame(pg, UDim2.new(1,0,0,34), nil, C.bg2); r.LayoutOrder = order; corner(6, r)
    do local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0,12); p.Parent = r end
    mkLabel(r, UDim2.new(1,-30,1,0), nil, label, C.txt, 13)
    mkLabel(r, UDim2.fromOffset(20,34), UDim2.new(1,-22,0,0), ">", C.dim, 18, nil, Enum.TextXAlignment.Center)
    local hit = mkBtn(r, UDim2.new(1,0,1,0), nil, "", C.bg2, C.txt, 13); hit.BackgroundTransparency = 1
    hit.MouseButton1Click:Connect(function() pcall(cb) end)
    r.MouseEnter:Connect(function() tw(r,0.1,{BackgroundColor3=C.bg3}) end)
    r.MouseLeave:Connect(function() tw(r,0.1,{BackgroundColor3=C.bg2}) end)
end

local function wSlider(pg, order, label, minV, maxV, def, suffix, cb)
    local r = mkFrame(pg, UDim2.new(1,0,0,50), nil, C.bg2); r.LayoutOrder = order; corner(6, r)
    local vl = mkLabel(r, UDim2.new(1,-12,0,18), UDim2.fromOffset(12,8), label..":  "..def..(suffix or ""), C.txt, 13)
    local tr = mkFrame(r, UDim2.new(1,-24,0,4), UDim2.new(0,12,1,-14), C.bg3); corner(2, tr)
    local fl = mkFrame(tr, UDim2.new((def-minV)/(maxV-minV),0,1,0), nil, C.accent); corner(2, fl)
    local val = def
    local function setV(pct)
        pct = math.clamp(pct,0,1); val = math.floor(minV+(maxV-minV)*pct+0.5)
        tw(fl,0.05,{Size=UDim2.new(pct,0,1,0)}); vl.Text = label..":  "..val..(suffix or ""); pcall(cb, val)
    end
    local drag = false
    local function fromM() setV((UserInputSvc:GetMouseLocation().X - tr.AbsolutePosition.X) / tr.AbsoluteSize.X) end
    local hit = mkBtn(r, UDim2.new(1,0,1,0), nil, "", C.bg2, C.txt, 13); hit.BackgroundTransparency = 1
    hit.MouseButton1Down:Connect(function() drag = true; fromM() end)
    gc(UserInputSvc.InputEnded:Connect(function(i)   if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end end))
    gc(UserInputSvc.InputChanged:Connect(function(i) if drag and i.UserInputType == Enum.UserInputType.MouseMovement then fromM() end end))
    r.MouseEnter:Connect(function() tw(r,0.1,{BackgroundColor3=C.bg3}) end)
    r.MouseLeave:Connect(function() tw(r,0.1,{BackgroundColor3=C.bg2}) end)
    local handle = {
        Get = function() return val end,
        Set = function(v)
            v = math.clamp(math.floor(v+0.5), minV, maxV)
            local pct = (v - minV) / (maxV - minV)
            val = v
            tw(fl, 0.05, {Size = UDim2.new(pct,0,1,0)})
            vl.Text = label..":  "..v..(suffix or "")
            pcall(cb, v)
        end,
    }
    SliderRegistry[label] = handle
    return handle
end

-- ════════════════════════════════════
-- BUILD TABS
-- ════════════════════════════════════
local pgPlayers  = addTab("Players",  1)
local pgTrolling = addTab("Trolling", 2)
local pgMyself   = addTab("Myself",   3)
local pgEmotes   = addTab("Emotes",   4)
local pgVisuals  = addTab("Visuals",  5)
local pgWorld    = addTab("World",    6)
local pgSettings = addTab("Settings", 7)
selectTab("Players")

-- ════════════════════════════════════
-- PLAYERS TAB
-- ════════════════════════════════════
local target = nil
do
    local o = 0; local function ns() o+=1; return o end

    -- Search
    local sf = mkFrame(pgPlayers, UDim2.new(1,0,0,32), nil, C.bg2); sf.LayoutOrder = ns(); corner(6, sf); stroke(C.border,1,0.4,sf)
    local sb = Instance.new("TextBox")
    sb.Size=UDim2.new(1,-16,1,-8); sb.Position=UDim2.fromOffset(10,4); sb.BackgroundTransparency=1
    sb.BorderSizePixel=0; sb.Font=Enum.Font.Gotham; sb.TextSize=13; sb.TextColor3=C.txt
    sb.PlaceholderText="Search players..."; sb.PlaceholderColor3=C.dim
    sb.Text=""; sb.ClearTextOnFocus=false; sb.TextXAlignment=Enum.TextXAlignment.Left; sb.Parent=sf

    -- List
    local ls = Instance.new("ScrollingFrame")
    ls.LayoutOrder=ns(); ls.Size=UDim2.new(1,0,0,220); ls.BackgroundColor3=C.bg2; ls.BorderSizePixel=0
    ls.ScrollBarThickness=3; ls.ScrollBarImageColor3=C.accent; ls.AutomaticCanvasSize=Enum.AutomaticSize.Y
    ls.CanvasSize=UDim2.new(0,0,0,0); ls.Parent=pgPlayers; corner(6,ls)
    do
        local ll=Instance.new("UIListLayout"); ll.Padding=UDim.new(0,2); ll.SortOrder=Enum.SortOrder.Name; ll.Parent=ls
        local lp2=Instance.new("UIPadding"); lp2.PaddingTop=UDim.new(0,4); lp2.PaddingBottom=UDim.new(0,4); lp2.PaddingLeft=UDim.new(0,4); lp2.PaddingRight=UDim.new(0,4); lp2.Parent=ls
    end
    local cntLbl = mkLabel(pgPlayers, UDim2.new(1,0,0,14), nil, "", C.dim, 11); cntLbl.LayoutOrder = ns()
    local selName = nil

    local function makeEntry(p)
        if p == lp or ls:FindFirstChild(p.Name) then return end
        local row = mkBtn(ls, UDim2.new(1,0,0,44), nil, "", C.bg3, C.txt, 13)
        row.Name=p.Name; row:SetAttribute("DN", p.DisplayName); row.BackgroundTransparency=0.55; corner(5,row)
        local ava=Instance.new("ImageLabel"); ava.Size=UDim2.fromOffset(32,32); ava.Position=UDim2.fromOffset(5,6)
        ava.BackgroundColor3=C.bg2; ava.BorderSizePixel=0; ava.ZIndex=2; ava.Parent=row; corner(16,ava)
        task.spawn(function()
            local ok,url=pcall(Players.GetUserThumbnailAsync, Players, p.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
            if ok then ava.Image=url end
        end)
        mkLabel(row, UDim2.new(1,-52,0,16), UDim2.fromOffset(44,5),  p.DisplayName, C.txt, 13, Enum.Font.GothamSemibold, nil, 2)
        mkLabel(row, UDim2.new(1,-52,0,13), UDim2.fromOffset(44,22), "@"..p.Name,   C.dim, 11, nil, nil, 2)
        local sel = mkFrame(row, UDim2.fromOffset(3,26), UDim2.new(1,-6,0.5,-13), C.accent, 0, 2); sel.Visible=false; corner(2,sel)
        row.MouseButton1Click:Connect(function()
            if selName and selName~=p.Name then
                local old=ls:FindFirstChild(selName)
                if old then old.BackgroundTransparency=0.55; local sb=old:FindFirstChild("Frame"); if sb then sb.Visible=false end end
            end
            selName=p.Name; target=Players:FindFirstChild(p.Name)
            row.BackgroundTransparency=0.15; sel.Visible=true
            notify("Target", p.DisplayName.." (@"..p.Name..")", 2)
        end)
        row.MouseEnter:Connect(function() if selName~=p.Name then row.BackgroundTransparency=0.35 end end)
        row.MouseLeave:Connect(function() if selName~=p.Name then row.BackgroundTransparency=0.55 end end)
    end
    local function removeEntry(p)
        local e=ls:FindFirstChild(p.Name); if e then e:Destroy() end
        if target==p then target=nil end; if selName==p.Name then selName=nil end
    end
    local function refreshFilter()
        local q=sb.Text:lower(); local shown,tot=0,0
        for _,e in ipairs(ls:GetChildren()) do
            if e:IsA("TextButton") then
                tot+=1
                local dn=e:GetAttribute("DN") or ""
                local ok=q=="" or e.Name:lower():find(q,1,true) or dn:lower():find(q,1,true)
                e.Visible=ok~=nil; if ok then shown+=1 end
            end
        end
        cntLbl.Text=shown.." / "..math.max(0,#Players:GetPlayers()-1).." players"
    end
    for _,p in ipairs(Players:GetPlayers()) do makeEntry(p) end; refreshFilter()
    gc(sb:GetPropertyChangedSignal("Text"):Connect(refreshFilter))
    gc(Players.PlayerAdded:Connect(function(p) makeEntry(p); refreshFilter() end))
    gc(Players.PlayerRemoving:Connect(function(p) removeEntry(p); task.defer(refreshFilter) end))

    wSection(pgPlayers, ns(), "Actions")
    wButton(pgPlayers, ns(), "Spectate / Stop Spectating", function()
        if not target then notify("No target","Click a player above.",2); return end
        local th=target.Character and target.Character:FindFirstChild("Humanoid"); local mh=getHuman()
        if cam.CameraSubject==th then
            if mh then cam.CameraSubject=mh end; cam.CameraType=Enum.CameraType.Custom; notify("Spectate","Stopped.",2)
        elseif th then cam.CameraSubject=th; notify("Spectating",target.DisplayName,2) end
    end)
    wButton(pgPlayers, ns(), "Teleport to Target", function()
        if not target then notify("No target","",2); return end
        local tr=target.Character and target.Character:FindFirstChild("HumanoidRootPart"); local mr=getRoot()
        if tr and mr then mr.CFrame=tr.CFrame+Vector3.new(2,0,0); notify("Teleported","",2) end
    end)
    wButton(pgPlayers, ns(), "Copy Profile Link", function()
        if not target then notify("No target","",2); return end
        setclipboard("https://www.roblox.com/users/"..target.UserId.."/profile")
        notify("Copied","Profile link copied",2)
    end)
end

-- ════════════════════════════════════
-- TROLLING TAB
-- ════════════════════════════════════
do
    local o=0; local function ns() o+=1; return o end

    wSection(pgTrolling, ns(), "Target Trolling")

    local sitC=nil
    wToggle(pgTrolling, ns(), "Sit On Head", false, function(v)
        if sitC then sitC:Disconnect(); sitC=nil end
        if v then
            if not target then notify("No target","Select in Players tab.",3); return end
            local mh=getHuman(); if mh then mh.Sit=true end
            sitC=gc(RunService.Heartbeat:Connect(function()
                local mr=getRoot(); local tr=target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
                if mr and tr then local h=getHuman(); if h then h.Sit=true end; mr.CFrame=tr.CFrame*CFrame.new(0,2.2,0) end
            end))
        else local h=getHuman(); if h then h.Sit=false end end
    end)

    wButton(pgTrolling, ns(), "Fling Target (Burst)", function()
        if not target then notify("No target","",2); return end
        local tr=target.Character and target.Character:FindFirstChild("HumanoidRootPart")
        if not tr then notify("No character","",2); return end
        local bv=Instance.new("BodyVelocity"); bv.MaxForce=Vector3.new(math.huge,math.huge,math.huge)
        bv.Velocity=Vector3.new(math.random(-600,600),900,math.random(-600,600)); bv.Parent=tr
        game:GetService("Debris"):AddItem(bv,0.1); notify("Flung",target.DisplayName,2)
    end)

    -- Jumpscare: teleport in front of target's face for chosen duration
    local jumpscareTime = 0.3
    wSlider(pgTrolling, ns(), "Jumpscare Duration", 100, 1000, 300, "ms", function(v)
        jumpscareTime = v / 1000  -- convert ms to seconds
    end)
    wButton(pgTrolling, ns(), "Jumpscare Target", function()
        if not target then notify("No target","",2); return end
        local mr  = getRoot()
        local th  = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
        if not mr or not th then notify("No character","",2); return end

        -- Save where we were standing
        local returnCF = mr.CFrame

        -- Teleport to right in front of target's face, facing them
        -- Position 2.5 studs in front of target, then rotate to face them
        local targetPos = th.Position
        local offsetPos = th.CFrame * Vector3.new(0, 0, -2.5)
        mr.CFrame = CFrame.new(offsetPos, targetPos)

        notify("Jumpscare!", target.DisplayName, 1)

        -- Stay for the configured duration then return
        task.delay(jumpscareTime, function()
            local r = getRoot()
            if r then r.CFrame = returnCF end
        end)
    end)

    -- Chat spam
    local chatMsg = "At least i got a better understanding of things"
    local ciRow = mkFrame(pgTrolling, UDim2.new(1,0,0,34), nil, C.bg2); ciRow.LayoutOrder=ns(); corner(6,ciRow)
    mkLabel(ciRow, UDim2.fromOffset(86,34), UDim2.fromOffset(10,0), "Spam msg:", C.dim, 11)
    local ci=Instance.new("TextBox")
    ci.Size=UDim2.new(1,-100,1,-8); ci.Position=UDim2.fromOffset(92,4); ci.BackgroundColor3=C.bg3
    ci.BorderSizePixel=0; ci.Font=Enum.Font.Gotham; ci.TextSize=13; ci.TextColor3=C.txt
    ci.PlaceholderText="message..."; ci.PlaceholderColor3=C.dim; ci.Text=chatMsg
    ci.ClearTextOnFocus=false; ci.TextXAlignment=Enum.TextXAlignment.Left; ci.Parent=ciRow; corner(4,ci)
    do local p=Instance.new("UIPadding"); p.PaddingLeft=UDim.new(0,6); p.Parent=ci end
    ci:GetPropertyChangedSignal("Text"):Connect(function() if ci.Text~="" then chatMsg=ci.Text end end)

    local function sendChat(msg)
        local sent=false
        pcall(function()
            local tcs=game:GetService("TextChatService")
            if tcs.ChatVersion==Enum.ChatVersion.TextChatService then
                local ch=tcs.TextChannels:FindFirstChild("RBXGeneral")
                if ch then ch:SendAsync(msg); sent=true end
            end
        end)
        if not sent then
            pcall(function()
                game:GetService("ReplicatedStorage").DefaultChatSystemChatEvents.SayMessageRequest:FireServer(msg,"All")
            end)
        end
    end

    local spamActive=false
    wToggle(pgTrolling, ns(), "Chat Spam", false, function(v)
        spamActive=v
        if v then
            task.spawn(function()
                while spamActive do
                    sendChat(chatMsg~="" and chatMsg or "lol"); task.wait(0.5)
                end
            end)
        end
    end)

    wSection(pgTrolling, ns(), "Self")

    -- Invisible — ported directly from Infinity Yield logic
    local invisRunning  = false
    local isInvis       = false
    local invisChar     = nil   -- the clone others see (InvisibleCharacter)
    local realChar      = nil   -- original character (Character)
    local invisFix      = nil
    local invisDied     = nil

    local function Respawn()
        if invisFix  then invisFix:Disconnect();  invisFix  = nil end
        if invisDied then invisDied:Disconnect(); invisDied = nil end
        if isInvis then
            pcall(function()
                lp.Character = realChar
                task.wait()
                realChar.Parent = workspace
                local h = realChar:FindFirstChildWhichIsA("Humanoid")
                if h then h:Destroy() end
                isInvis = false
                if invisChar then invisChar.Parent = nil end
                invisRunning = false
            end)
        else
            pcall(function()
                lp.Character = realChar
                task.wait()
                realChar.Parent = workspace
                local h = realChar:FindFirstChildWhichIsA("Humanoid")
                if h then h:Destroy() end
                invisRunning = false
            end)
        end
    end

    local function TurnVisible()
        if not isInvis then return end
        if invisFix  then invisFix:Disconnect();  invisFix  = nil end
        if invisDied then invisDied:Disconnect(); invisDied = nil end

        -- Get fake char's current position, apply to real char
        local CF_1 = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
            and lp.Character.HumanoidRootPart.CFrame
        if CF_1 and realChar:FindFirstChild("HumanoidRootPart") then
            realChar.HumanoidRootPart.CFrame = CF_1
        end

        -- Destroy fake, restore real
        if invisChar then invisChar:Destroy(); invisChar = nil end
        lp.Character = realChar
        realChar.Parent = workspace
        isInvis = false

        pcall(function()
            realChar.Animate.Disabled = true
            realChar.Animate.Disabled = false
        end)

        -- Re-hook died on real char
        local rh = realChar:FindFirstChildOfClass("Humanoid")
        if rh then
            invisDied = rh.Died:Connect(function()
                Respawn()
                if invisDied then invisDied:Disconnect(); invisDied = nil end
            end)
        end

        -- Restore camera
        cam.CameraType    = Enum.CameraType.Custom
        cam.CameraSubject = rh
        invisRunning = false
    end

    local function TurnInvisible()
        if invisRunning then return end
        invisRunning = true

        repeat task.wait(0.1) until lp.Character
        realChar = lp.Character
        realChar.Archivable = true

        -- Clone — this is what the server/others will see
        invisChar = realChar:Clone()
        invisChar.Parent = Lighting
        invisChar.Name   = ""

        -- Make clone semi-transparent (HRP fully hidden)
        for _, v in ipairs(invisChar:GetDescendants()) do
            if v:IsA("BasePart") then
                v.Transparency = v.Name == "HumanoidRootPart" and 1 or 0.5
            end
        end

        -- Void-fall check (IY logic: handle both positive and negative voidY)
        local voidY = workspace.FallenPartsDestroyHeight
        invisFix = gc(RunService.Stepped:Connect(function()
            pcall(function()
                local char = lp.Character
                if not char then return end
                local root = char:FindFirstChild("HumanoidRootPart")
                if not root then return end
                local y = root.Position.Y
                local isNeg = tostring(voidY):find("-") ~= nil
                if (isNeg and y <= voidY) or (not isNeg and y >= voidY) then
                    Respawn()
                end
            end)
        end))

        -- If clone's humanoid dies, respawn
        local fh = invisChar:FindFirstChildOfClass("Humanoid")
        if fh then
            invisDied = fh.Died:Connect(function()
                Respawn()
                if invisDied then invisDied:Disconnect(); invisDied = nil end
            end)
        end

        if isInvis then return end
        isInvis = true

        -- Store real char CFrame, move far away first (IY step), then Lighting
        local CF_1 = realChar.HumanoidRootPart.CFrame
        realChar:MoveTo(Vector3.new(0, math.pi * 1000000, 0))

        cam.CameraType = Enum.CameraType.Scriptable
        task.wait(0.2)
        cam.CameraType = Enum.CameraType.Custom

        realChar.Parent = Lighting
        invisChar.Parent = workspace
        invisChar.HumanoidRootPart.CFrame = CF_1

        lp.Character = invisChar
        cam.CameraSubject = invisChar:FindFirstChildWhichIsA("Humanoid")

        task.wait(0.1)
        pcall(function()
            lp.Character.Animate.Disabled = true
            lp.Character.Animate.Disabled = false
        end)
    end

    wToggle(pgTrolling, ns(), "Invisible (Server-side)", false, function(v)
        if v then
            task.spawn(TurnInvisible)
        else
            task.spawn(TurnVisible)
        end
    end)
end

-- ════════════════════════════════════
-- MYSELF TAB
-- ════════════════════════════════════
do
    local o=0; local function ns() o+=1; return o end
    wSection(pgMyself, ns(), "Movement")

    local flySpd=50; local flyC={}; local flyI={}
    local function stopFly()
        for _,c in ipairs(flyC) do c:Disconnect() end; flyC={}; flyI={}
        local mr=getRoot(); if mr then
            local g=mr:FindFirstChild("FlyGyro"); if g then g:Destroy() end
            local v=mr:FindFirstChild("FlyVelocity"); if v then v:Destroy() end
        end
    end
    wToggle(pgMyself, ns(), "Fly  (WASD + Space/Shift)", false, function(v)
        stopFly(); if not v then return end
        local mr=getRoot(); if not mr then return end
        local gy=Instance.new("BodyGyro"); gy.Name="FlyGyro"; gy.MaxTorque=Vector3.new(9e5,9e5,9e5); gy.P=20000; gy.Parent=mr
        local vl=Instance.new("BodyVelocity"); vl.Name="FlyVelocity"; vl.MaxForce=Vector3.new(9e5,9e5,9e5); vl.Velocity=Vector3.zero; vl.Parent=mr
        local function go()
            local mv=Vector3.zero
            if flyI[Enum.KeyCode.W] then mv+=cam.CFrame.LookVector  end
            if flyI[Enum.KeyCode.S] then mv-=cam.CFrame.LookVector  end
            if flyI[Enum.KeyCode.D] then mv+=cam.CFrame.RightVector end
            if flyI[Enum.KeyCode.A] then mv-=cam.CFrame.RightVector end
            if flyI[Enum.KeyCode.Space] or flyI[Enum.KeyCode.E]          then mv+=Vector3.new(0,1,0) end
            if flyI[Enum.KeyCode.LeftShift] or flyI[Enum.KeyCode.Q]      then mv-=Vector3.new(0,1,0) end
            gy.CFrame=cam.CFrame; vl.Velocity=mv.Magnitude>0 and mv.Unit*flySpd or Vector3.zero
        end
        table.insert(flyC, gc(RunService.RenderStepped:Connect(go)))
        table.insert(flyC, gc(UserInputSvc.InputBegan:Connect(function(i)  flyI[i.KeyCode]=true  end)))
        table.insert(flyC, gc(UserInputSvc.InputEnded:Connect(function(i)  flyI[i.KeyCode]=false end)))
    end)
    wSlider(pgMyself, ns(), "Fly Speed",  10,300,50," st/s", function(v) flySpd=v end)
    wSlider(pgMyself, ns(), "Walk Speed",  2,250,16,"",      function(v) local h=getHuman(); if h then h.WalkSpeed=v end end)
    wSlider(pgMyself, ns(), "Jump Power",  0,300,50,"",      function(v) local h=getHuman(); if h then h.UseJumpPower=true; h.JumpPower=v end end)

    wSection(pgMyself, ns(), "Abilities")

    local ncC=nil
    wToggle(pgMyself, ns(), "Noclip", false, function(v)
        if ncC then ncC:Disconnect(); ncC=nil end
        if v then ncC=gc(RunService.Stepped:Connect(function()
            local c=getChar(); if not c then return end
            for _,p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide=false end end
        end)) end
    end)
    wToggle(pgMyself, ns(), "Godmode", false, function(v)
        local h=getHuman(); if not h then return end
        if v then h.MaxHealth=math.huge; h.Health=math.huge else h.MaxHealth=100; h.Health=100 end
    end)
    local ijC=nil
    wToggle(pgMyself, ns(), "Infinite Jump", false, function(v)
        if ijC then ijC:Disconnect(); ijC=nil end
        if v then ijC=gc(UserInputSvc.InputBegan:Connect(function(i,gp)
            if gp then return end
            if i.KeyCode==Enum.KeyCode.Space then local h=getHuman(); if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end end
        end)) end
    end)
    local afC=nil
    wToggle(pgMyself, ns(), "Anti-Fling", false, function(v)
        if afC then afC:Disconnect(); afC=nil end
        if v then afC=gc(RunService.Stepped:Connect(function()
            local mr=getRoot()
            if mr and mr.AssemblyLinearVelocity.Magnitude>150 then
                mr.AssemblyLinearVelocity=Vector3.new(mr.AssemblyLinearVelocity.X*0.1,mr.AssemblyLinearVelocity.Y,mr.AssemblyLinearVelocity.Z*0.1)
            end
        end)) end
    end)
    local akC=nil
    wToggle(pgMyself, ns(), "Anti-AFK", false, function(v)
        if akC then akC:Disconnect(); akC=nil end
        if v then
            akC=gc(lp.Idled:Connect(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.zero) end))
            notify("Anti-AFK","Active.",2)
        end
    end)

    wSection(pgMyself, ns(), "Identity")
    local prevUid=nil
    wToggle(pgMyself, ns(), "Change UserId to Creator", false, function(v)
        if v then
            prevUid=lp.UserId
            if game.CreatorType==Enum.CreatorType.User then
                lp.UserId=game.CreatorId; notify("UserId","→ "..game.CreatorId,3)
            elseif game.CreatorType==Enum.CreatorType.Group then
                local ok,info=pcall(GroupService.GetGroupInfoAsync,GroupService,game.CreatorId)
                if ok and info then lp.UserId=info.Owner.Id; notify("UserId","→ "..info.Owner.Id,3) end
            end
        else if prevUid then lp.UserId=prevUid; notify("UserId","Reverted.",2); prevUid=nil end end
    end)
    wButton(pgMyself, ns(), "Give Jerk Tool", function()
        local h=getHuman(); local bp=lp:FindFirstChildOfClass("Backpack")
        if not h or not bp then return end
        if bp:FindFirstChild("Jerk Off") then notify("Already in backpack","",2); return end
        local tool=Instance.new("Tool"); tool.Name="Jerk Off"; tool.RequiresHandle=false; tool.Parent=bp
        local jorking,track=false,nil
        local function stopJ() jorking=false; if track then track:Stop(); track=nil end end
        tool.Equipped:Connect(function() jorking=true end); tool.Unequipped:Connect(stopJ); h.Died:Connect(stopJ)
        task.spawn(function()
            while task.wait(0.05) do
                if not jorking then continue end
                local r15=isR15()
                if not track then
                    local a=Instance.new("Animation"); a.AnimationId=r15 and "rbxassetid://698251653" or "rbxassetid://72042024"; track=h:LoadAnimation(a)
                end
                track:Play(); track:AdjustSpeed(r15 and 0.7 or 0.65); track.TimePosition=0.6; task.wait(0.1)
                while track and track.TimePosition<(r15 and 0.7 or 0.65) do task.wait(0.05) end
                if track then track:Stop(); track=nil end
            end
        end)
        notify("Jerk Tool","Added.",2)
    end)
end

-- ════════════════════════════════════
-- EMOTES TAB
-- ════════════════════════════════════
do
    local o = 0
    local function ns() o += 1; return o end

    local EMOTES_URL = "https://raw.githubusercontent.com/7yd7/sniper-Emote/refs/heads/test/EmoteSniper.json"
    local FAVORITES_FILE = "Understanding_favorite_emotes.json"
    local ITEMS_PER_PAGE_FAV = 12
    local ITEMS_PER_PAGE_ALL = 20

    local searchTerm = ""
    local allEmotes = {}        -- { {id=number,name=string}, ... }
    local filteredAll = {}      -- subset of allEmotes (non-favorites), filtered by search
    local filteredFav = {}      -- subset of allEmotes (favorites), filtered by search
    local favorites = {}        -- ["<id>"]=true
    local pageAll = 1
    local pageFav = 1
    local isLoading = false
    local isFetching = false

    local currentTrack = nil
    local currentHandle = nil

    local function normalize(s)
        return tostring(s or ""):lower()
    end

    local function loadFavorites()
        favorites = {}
        pcall(function()
            if isfile and isfile(FAVORITES_FILE) then
                local raw = readfile(FAVORITES_FILE)
                local decoded = HttpService:JSONDecode(raw)
                if type(decoded) == "table" then
                    for k, v in pairs(decoded) do
                        if v then favorites[tostring(k)] = true end
                    end
                end
            end
        end)
    end

    local function saveFavorites()
        pcall(function()
            if writefile then
                writefile(FAVORITES_FILE, HttpService:JSONEncode(favorites))
            end
        end)
    end

    local function stopCurrent()
        if currentTrack then
            pcall(function() currentTrack:Stop() end)
            currentTrack = nil
        end
        if currentHandle and currentHandle.Get and currentHandle.Set and currentHandle.Get() then
            pcall(function() currentHandle.Set(false) end)
        end
        currentHandle = nil
    end

    local function playEmoteById(emoteId, handleForSync)
        local hum = getHuman()
        if not hum then return false end

        stopCurrent()
        currentHandle = handleForSync

        local idNum = tonumber(emoteId)
        local ok, track = pcall(function()
            if idNum and hum.PlayEmoteAndGetAnimTrackById then
                return hum:PlayEmoteAndGetAnimTrackById(idNum)
            end
            return nil
        end)

        if not (ok and track) then
            ok, track = pcall(function()
                local animator = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 1)
                if not animator then return nil end
                local anim = Instance.new("Animation")
                anim.AnimationId = "rbxassetid://" .. tostring(emoteId)
                return animator:LoadAnimation(anim)
            end)
        end

        if ok and track then
            currentTrack = track
            pcall(function()
                track.Priority = Enum.AnimationPriority.Action
                track.Looped = true
                track:Play()
            end)
            track.Stopped:Connect(function()
                if currentTrack == track then
                    currentTrack = nil
                    if currentHandle and currentHandle.Set then pcall(function() currentHandle.Set(false) end) end
                    currentHandle = nil
                end
            end)
            track.Ended:Connect(function()
                if currentTrack == track then
                    currentTrack = nil
                    if currentHandle and currentHandle.Set then pcall(function() currentHandle.Set(false) end) end
                    currentHandle = nil
                end
            end)
            return true
        end

        currentHandle = nil
        return false
    end

    local function loadEmotesList()
        if isFetching then return end
        isFetching = true
        allEmotes = {}

        local ok, data = pcall(function()
            local jsonContent = game:HttpGet(EMOTES_URL)
            if not jsonContent or jsonContent == "" then return nil end
            local decoded = HttpService:JSONDecode(jsonContent)
            return decoded and decoded.data or nil
        end)

        if ok and type(data) == "table" then
            for _, item in pairs(data) do
                local id = tonumber(item.id)
                local name = item.name or ("Emote_" .. tostring(item.id or "Unknown"))
                if id and id > 0 then
                    table.insert(allEmotes, { id = id, name = tostring(name) })
                end
            end
        end

        if #allEmotes == 0 then
            allEmotes = {
                {id = 3360686498, name = "Stadium"},
                {id = 3360692915, name = "Tilt"},
                {id = 3576968026, name = "Shrug"},
                {id = 3360689775, name = "Salute"},
            }
        end

        table.sort(allEmotes, function(a, b)
            return normalize(a.name) < normalize(b.name)
        end)

        isFetching = false
    end

    local function isFav(emoteId)
        return favorites[tostring(emoteId)] == true
    end

    local function setFav(emoteId, v)
        local k = tostring(emoteId)
        if v then favorites[k] = true else favorites[k] = nil end
        saveFavorites()
    end

    local function buildFiltered()
        filteredAll = {}
        filteredFav = {}
        local q = normalize(searchTerm)

        for _, em in ipairs(allEmotes) do
            local nameOk = (q == "") or normalize(em.name):find(q, 1, true)
            if nameOk then
                if isFav(em.id) then
                    table.insert(filteredFav, em)
                else
                    table.insert(filteredAll, em)
                end
            end
        end

        local favPages = math.max(1, math.ceil(#filteredFav / ITEMS_PER_PAGE_FAV))
        local allPages = math.max(1, math.ceil(#filteredAll / ITEMS_PER_PAGE_ALL))
        pageFav = math.clamp(pageFav, 1, favPages)
        pageAll = math.clamp(pageAll, 1, allPages)
    end

    local function clearList(container)
        for _, c in ipairs(container:GetChildren()) do
            if c:IsA("Frame") or c:IsA("TextButton") then
                c:Destroy()
            end
        end
    end

    local render -- forward-declare (used inside wEmoteRow)

    local function wEmoteRow(container, order, em)
        local label = ("%s (%d)"):format(em.name, em.id)

        local r = mkFrame(container, UDim2.new(1,0,0,36), nil, C.bg2)
        r.LayoutOrder = order
        corner(6, r)

        local nameLbl = mkLabel(r, UDim2.new(1,-110,1,0), UDim2.fromOffset(12,0), label, C.txt, 13)

        local state = false
        local pill  = mkFrame(r, UDim2.fromOffset(38,20), UDim2.new(1,-88,0.5,-10), C.bg3); corner(10, pill)
        local knob  = mkFrame(pill, UDim2.fromOffset(14,14), UDim2.fromOffset(3,3), Color3.new(1,1,1)); corner(7, knob)

        local star = mkBtn(r, UDim2.fromOffset(24,24), UDim2.new(1,-42,0.5,-12), isFav(em.id) and "★" or "☆", C.bg3, C.txt, 14, Enum.Font.GothamBold)
        star.TextXAlignment = Enum.TextXAlignment.Center
        corner(6, star)
        stroke(C.border, 1, 0.5, star)
        star.ZIndex = 5

        local setState
        local boundKey = nil
        local boundConn = nil
        local handle = {
            _skipConfig = true,
            Get = function() return state end,
            Set = function(v) setState(v) end,
            GetKey = function() return boundKey end,
            SetKey = function(key)
                if boundConn then boundConn:Disconnect(); boundConn = nil end
                boundKey = key
                if boundKey then
                    boundConn = gc(UserInputSvc.InputBegan:Connect(function(i, gp)
                        if gp then return end
                        if i.UserInputType ~= Enum.UserInputType.Keyboard then return end
                        if i.KeyCode == boundKey then
                            setState(not state)
                        end
                    end))
                    nameLbl.Text = label .. "  [" .. boundKey.Name .. "]"
                else
                    nameLbl.Text = label
                end
            end,
        }
        ToggleRegistry[label] = handle

        setState = function(v)
            state = v
            tw(pill, 0.15, {BackgroundColor3 = v and C.accent or C.bg3})
            tw(knob, 0.15, {Position = v and UDim2.fromOffset(21,3) or UDim2.fromOffset(3,3)})

            if v then
                local okPlay = playEmoteById(em.id, handle)
                if not okPlay then
                    notify("Emote", "Failed to play: " .. em.name, 2)
                    task.defer(function() if handle.Get() then handle.Set(false) end end)
                end
            else
                if currentHandle == handle then
                    stopCurrent()
                end
            end
        end

        -- Important: don't cover the star button; otherwise the row hitbox steals its clicks.
        local hit = mkBtn(r, UDim2.new(1,-54,1,0), nil, "", C.bg2, C.txt, 13)
        hit.BackgroundTransparency = 1
        hit.ZIndex = 2
        hit.MouseButton1Click:Connect(function()
            setState(not state)
        end)
        hit.MouseButton2Click:Connect(function()
            openCtx(label, function() return boundKey end, handle.SetKey)
        end)

        star.MouseButton1Click:Connect(function()
            local nowFav = not isFav(em.id)
            setFav(em.id, nowFav)
            star.Text = nowFav and "★" or "☆"
            pageFav = 1
            pageAll = 1
            render()
        end)

        r.MouseEnter:Connect(function() tw(r,0.1,{BackgroundColor3=C.bg3}) end)
        r.MouseLeave:Connect(function() tw(r,0.1,{BackgroundColor3=C.bg2}) end)
        return handle, nameLbl
    end

    -- UI: Search box
    wSection(pgEmotes, ns(), "Search")
    local searchRow = mkFrame(pgEmotes, UDim2.new(1,0,0,32), nil, C.bg2); searchRow.LayoutOrder = ns(); corner(6, searchRow); stroke(C.border,1,0.4,searchRow)
    local searchBox = Instance.new("TextBox")
    searchBox.Size=UDim2.new(1,-16,1,-8); searchBox.Position=UDim2.fromOffset(10,4); searchBox.BackgroundTransparency=1
    searchBox.BorderSizePixel=0; searchBox.Font=Enum.Font.Gotham; searchBox.TextSize=13; searchBox.TextColor3=C.txt
    searchBox.PlaceholderText="Search emotes..."; searchBox.PlaceholderColor3=C.dim
    searchBox.Text=""; searchBox.ClearTextOnFocus=false; searchBox.TextXAlignment=Enum.TextXAlignment.Left; searchBox.Parent=searchRow

    local statusRow = mkFrame(pgEmotes, UDim2.new(1,0,0,16), nil, C.bg1, 1); statusRow.LayoutOrder = ns()
    local statusLbl = mkLabel(statusRow, UDim2.new(1,0,1,0), nil, "Loading emotes...", C.dim, 11)

    -- Favorites controls
    wSection(pgEmotes, ns(), "Favorites")
    local favCtl = mkFrame(pgEmotes, UDim2.new(1,0,0,34), nil, C.bg2); favCtl.LayoutOrder = ns(); corner(6, favCtl)
    local favPrev = mkBtn(favCtl, UDim2.fromOffset(70,24), UDim2.fromOffset(10,5), "< Prev", C.bg3, C.txt, 11, Enum.Font.GothamSemibold)
    favPrev.TextXAlignment = Enum.TextXAlignment.Center; corner(5, favPrev)
    local favNext = mkBtn(favCtl, UDim2.fromOffset(70,24), UDim2.new(0,88,0,5), "Next >", C.bg3, C.txt, 11, Enum.Font.GothamSemibold)
    favNext.TextXAlignment = Enum.TextXAlignment.Center; corner(5, favNext)
    local favPageLbl = mkLabel(favCtl, UDim2.new(1,-260,1,0), UDim2.fromOffset(170,0), "Page 1 / 1", C.dim, 11, nil, Enum.TextXAlignment.Left)
    local favClear = mkBtn(favCtl, UDim2.fromOffset(90,24), UDim2.new(1,-104,0,5), "Clear", Color3.fromRGB(55,20,20), C.dim, 11, Enum.Font.Gotham)
    favClear.TextXAlignment = Enum.TextXAlignment.Center; corner(5, favClear)

    local favList = mkFrame(pgEmotes, UDim2.new(1,0,0,0), nil, C.bg1, 1); favList.LayoutOrder = ns()
    favList.AutomaticSize = Enum.AutomaticSize.Y
    do
        local ll = Instance.new("UIListLayout"); ll.Padding = UDim.new(0,2); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = favList
    end

    -- All emotes controls
    wSection(pgEmotes, ns(), "All Emotes")
    local allCtl = mkFrame(pgEmotes, UDim2.new(1,0,0,34), nil, C.bg2); allCtl.LayoutOrder = ns(); corner(6, allCtl)
    local allPrev = mkBtn(allCtl, UDim2.fromOffset(70,24), UDim2.fromOffset(10,5), "< Prev", C.bg3, C.txt, 11, Enum.Font.GothamSemibold)
    allPrev.TextXAlignment = Enum.TextXAlignment.Center; corner(5, allPrev)
    local allNext = mkBtn(allCtl, UDim2.fromOffset(70,24), UDim2.new(0,88,0,5), "Next >", C.bg3, C.txt, 11, Enum.Font.GothamSemibold)
    allNext.TextXAlignment = Enum.TextXAlignment.Center; corner(5, allNext)
    local allPageLbl = mkLabel(allCtl, UDim2.new(1,-260,1,0), UDim2.fromOffset(170,0), "Page 1 / 1", C.dim, 11, nil, Enum.TextXAlignment.Left)
    local reloadBtn = mkBtn(allCtl, UDim2.fromOffset(90,24), UDim2.new(1,-104,0,5), "Reload", C.accent, Color3.new(1,1,1), 11, Enum.Font.GothamSemibold)
    reloadBtn.TextXAlignment = Enum.TextXAlignment.Center; corner(5, reloadBtn)

    local allList = mkFrame(pgEmotes, UDim2.new(1,0,0,0), nil, C.bg1, 1); allList.LayoutOrder = ns()
    allList.AutomaticSize = Enum.AutomaticSize.Y
    do
        local ll = Instance.new("UIListLayout"); ll.Padding = UDim.new(0,2); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = allList
    end

    render = function()
        buildFiltered()

        local favPages = math.max(1, math.ceil(#filteredFav / ITEMS_PER_PAGE_FAV))
        local allPages = math.max(1, math.ceil(#filteredAll / ITEMS_PER_PAGE_ALL))
        favPageLbl.Text = ("Page %d / %d  (%d)"):format(pageFav, favPages, #filteredFav)
        allPageLbl.Text = ("Page %d / %d  (%d)"):format(pageAll, allPages, #filteredAll)

        clearList(favList)
        clearList(allList)

        -- Favorites page
        local favStart = (pageFav - 1) * ITEMS_PER_PAGE_FAV + 1
        local favEnd   = math.min(#filteredFav, favStart + ITEMS_PER_PAGE_FAV - 1)
        local ord = 0
        if #filteredFav == 0 then
            local row = mkFrame(favList, UDim2.new(1,0,0,30), nil, C.bg2); row.LayoutOrder = 1; corner(6,row)
            mkLabel(row, UDim2.new(1,0,1,0), UDim2.fromOffset(12,0), "No favorites yet.", C.dim, 12)
        else
            for i = favStart, favEnd do
                ord += 1
                wEmoteRow(favList, ord, filteredFav[i])
            end
        end

        -- All page
        local allStart = (pageAll - 1) * ITEMS_PER_PAGE_ALL + 1
        local allEnd   = math.min(#filteredAll, allStart + ITEMS_PER_PAGE_ALL - 1)
        ord = 0
        if #filteredAll == 0 then
            local row = mkFrame(allList, UDim2.new(1,0,0,30), nil, C.bg2); row.LayoutOrder = 1; corner(6,row)
            mkLabel(row, UDim2.new(1,0,1,0), UDim2.fromOffset(12,0), (searchTerm ~= "" and "No matches." or "No emotes loaded."), C.dim, 12)
        else
            for i = allStart, allEnd do
                ord += 1
                wEmoteRow(allList, ord, filteredAll[i])
            end
        end

        if isLoading then
            statusLbl.Text = "Loading emotes..."
            statusLbl.TextColor3 = C.dim
        else
            statusLbl.Text = ("Loaded %d emotes  •  Favorites %d"):format(#allEmotes, (function()
                local n=0; for _ in pairs(favorites) do n+=1 end; return n
            end)())
            statusLbl.TextColor3 = C.dim
        end
    end

    local function fullRefresh()
        loadFavorites()
        loadEmotesList()
        buildFiltered()
        render()
    end

    -- Wiring
    searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        searchTerm = searchBox.Text or ""
        pageFav = 1
        pageAll = 1
        render()
    end)

    favPrev.MouseButton1Click:Connect(function()
        pageFav = math.max(1, pageFav - 1)
        render()
    end)
    favNext.MouseButton1Click:Connect(function()
        pageFav = pageFav + 1
        render()
    end)
    allPrev.MouseButton1Click:Connect(function()
        pageAll = math.max(1, pageAll - 1)
        render()
    end)
    allNext.MouseButton1Click:Connect(function()
        pageAll = pageAll + 1
        render()
    end)

    favClear.MouseButton1Click:Connect(function()
        favorites = {}
        saveFavorites()
        pageFav = 1
        pageAll = 1
        stopCurrent()
        render()
        notify("Favorites", "Cleared.", 2)
    end)

    reloadBtn.MouseButton1Click:Connect(function()
        stopCurrent()
        task.defer(function()
            isLoading = true
            statusLbl.Text = "Loading emotes..."
            loadEmotesList()
            pageFav = 1
            pageAll = 1
            isLoading = false
            render()
            notify("Emotes", "Reloaded.", 2)
        end)
    end)

    -- Initial load
    task.defer(function()
        isLoading = true
        statusLbl.Text = "Loading emotes..."
        fullRefresh()
        isLoading = false
        render()
    end)
end

-- ════════════════════════════════════
-- VISUALS TAB
-- ════════════════════════════════════
do
    local o=0; local function ns() o+=1; return o end
    local CHAMS="UnderstandingChams"; local ESP="UnderstandingESP"; local HESP="UnderstandingHESP"
    local chC={}; local eC={}; local hC={}

    local function applyChams(char,p,on)
        if not char then return end
        if on then
            if char:FindFirstChild(CHAMS) then return end
            local hl=Instance.new("Highlight"); hl.Name=CHAMS; hl.FillColor=Color3.fromRGB(100,50,220)
            hl.FillTransparency=0.4; hl.OutlineColor=Color3.fromRGB(180,100,255); hl.OutlineTransparency=0
            hl.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop; hl.Parent=char
        else local hl=char:FindFirstChild(CHAMS); if hl then hl:Destroy() end end
    end
    local function applyESP(char,p,on)
        if not char then return end; local head=char:FindFirstChild("Head"); if not head then return end
        if on then
            if head:FindFirstChild(ESP) then return end
            local bb=Instance.new("BillboardGui"); bb.Name=ESP; bb.Adornee=head; bb.AlwaysOnTop=true
            bb.Size=UDim2.fromOffset(160,22); bb.StudsOffset=Vector3.new(0,3.2,0)
            local lb=Instance.new("TextLabel"); lb.BackgroundTransparency=1; lb.Size=UDim2.new(1,0,1,0)
            lb.Font=Enum.Font.GothamBold; lb.TextStrokeTransparency=0; lb.TextColor3=Color3.fromRGB(180,120,255)
            lb.TextSize=13; lb.Text=p.DisplayName; lb.Parent=bb; bb.Parent=head
        else local bb=head:FindFirstChild(ESP); if bb then bb:Destroy() end end
    end
    local function applyHESP(char,p,on)
        if not char then return end; local head=char:FindFirstChild("Head"); if not head then return end
        if on then
            if head:FindFirstChild(HESP) then return end
            local bb=Instance.new("BillboardGui"); bb.Name=HESP; bb.Adornee=head; bb.AlwaysOnTop=true
            bb.Size=UDim2.fromOffset(80,8); bb.StudsOffset=Vector3.new(0,2.2,0)
            local bg=Instance.new("Frame"); bg.Size=UDim2.new(1,0,1,0); bg.BackgroundColor3=Color3.fromRGB(40,40,40); bg.BorderSizePixel=0; bg.Parent=bb; corner(3,bg)
            local fl=Instance.new("Frame"); fl.Name="Fill"; fl.Size=UDim2.new(1,0,1,0); fl.BackgroundColor3=C.green; fl.BorderSizePixel=0; fl.Parent=bg; corner(3,fl)
            gc(RunService.RenderStepped:Connect(function()
                local h=char:FindFirstChildOfClass("Humanoid")
                if h and h.MaxHealth>0 then
                    local pct=math.clamp(h.Health/h.MaxHealth,0,1)
                    fl.Size=UDim2.new(pct,0,1,0); fl.BackgroundColor3=Color3.fromRGB(math.floor((1-pct)*220),math.floor(pct*199+30),40)
                end
            end))
            bb.Parent=head
        else local bb=head:FindFirstChild(HESP); if bb then bb:Destroy() end end
    end

    local function wireESP(connList, fn)
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=lp then
                fn(p.Character,p,true)
                table.insert(connList, gc(p.CharacterAdded:Connect(function(c)
                    pcall(function() c:WaitForChild("Head",5) end); fn(c,p,true)
                end)))
            end
        end
        table.insert(connList, gc(Players.PlayerAdded:Connect(function(p)
            table.insert(connList, gc(p.CharacterAdded:Connect(function(c)
                pcall(function() c:WaitForChild("Head",5) end); fn(c,p,true)
            end)))
            if p.Character then fn(p.Character,p,true) end
        end)))
    end
    local function clearESP(connList, fn)
        for _,c in ipairs(connList) do c:Disconnect() end
        while #connList>0 do table.remove(connList) end
        if fn then for _,p in ipairs(Players:GetPlayers()) do if p~=lp and p.Character then fn(p.Character,p,false) end end end
    end

    wSection(pgVisuals, ns(), "Player Highlights")
    wToggle(pgVisuals, ns(), "Chams (Always-On-Top)", false, function(v)
        clearESP(chC, applyChams); if v then wireESP(chC, applyChams) end
    end)
    local rbC=nil
    wToggle(pgVisuals, ns(), "Rainbow Chams", false, function(v)
        if rbC then rbC:Disconnect(); rbC=nil end
        if v then rbC=gc(RunService.RenderStepped:Connect(function()
            local hue=(tick()*0.3)%1
            for _,p in ipairs(Players:GetPlayers()) do
                if p~=lp and p.Character then
                    local hl=p.Character:FindFirstChild(CHAMS)
                    if hl then hl.FillColor=Color3.fromHSV(hue,0.9,1); hl.OutlineColor=Color3.fromHSV((hue+0.5)%1,0.9,1) end
                end
            end
        end)); notify("Rainbow Chams","Enable Chams first.",3) end
    end)
    wToggle(pgVisuals, ns(), "Name ESP", false, function(v)
        clearESP(eC, applyESP); if v then wireESP(eC, applyESP) end
    end)
    wToggle(pgVisuals, ns(), "Health Bar ESP", false, function(v)
        clearESP(hC, applyHESP); if v then wireESP(hC, applyHESP) end
    end)

    -- Tracers
    local tC={}; local tL={}
    wToggle(pgVisuals, ns(), "Tracers", false, function(v)
        for _,c in ipairs(tC) do c:Disconnect() end; tC={}
        for _,l in ipairs(tL) do pcall(function() l:Remove() end) end; tL={}
        if not v then return end
        if not Drawing then notify("Tracers","Drawing API not available.",4); return end
        table.insert(tC, gc(RunService.RenderStepped:Connect(function()
            for _,l in ipairs(tL) do pcall(function() l:Remove() end) end; tL={}
            local vp=cam.ViewportSize; local orig=Vector2.new(vp.X/2,vp.Y)
            for _,p in ipairs(Players:GetPlayers()) do
                if p==lp or not p.Character then continue end
                local rt=p.Character:FindFirstChild("HumanoidRootPart"); if not rt then continue end
                local sp,on=cam:WorldToViewportPoint(rt.Position); if not on then continue end
                local ln=Drawing.new("Line"); ln.Visible=true; ln.From=orig; ln.To=Vector2.new(sp.X,sp.Y)
                ln.Color=Color3.fromRGB(180,100,255); ln.Thickness=1; ln.Transparency=1; table.insert(tL,ln)
            end
        end)))
    end)

    wSection(pgVisuals, ns(), "Camera")
    wToggle(pgVisuals, ns(), "Infinite Zoom", false, function(v)
        pcall(function() lp.CameraMaxZoomDistance=v and 3000 or 128; lp.CameraMinZoomDistance=v and 0 or 0.5 end)
        if v then notify("Zoom","Scroll out up to 3000 studs.",3) end
    end)
    wSlider(pgVisuals, ns(), "Camera Distance", 0, 200, 12, " st", function(v)
        pcall(function() lp.CameraMaxZoomDistance=v; lp.CameraMinZoomDistance=v end)
    end)

    -- Misc: watermark + keybind overlay (separate draggable frames)
    wSection(pgVisuals, ns(), "Misc")

    local function makeDraggableFrame(frame, ...)
        local hitParts = { frame, ... }
        local dragging, ds, sp
        local function onBegin(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging = true
                ds = i.Position
                sp = frame.Position
            end
        end
        for _, h in ipairs(hitParts) do
            h.Active = true
            h.InputBegan:Connect(onBegin)
        end
        gc(UserInputSvc.InputChanged:Connect(function(i)
            if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
                local d = i.Position - ds
                frame.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
            end
        end))
        gc(UserInputSvc.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
        end))
    end

    local watermarkFrame = mkFrame(gui, UDim2.fromOffset(0, 0), UDim2.new(0, 10, 1, -10), C.bg0, 0, 50)
    watermarkFrame.Name = "UnderstandingWatermark"
    watermarkFrame.AnchorPoint = Vector2.new(0, 1)
    watermarkFrame.AutomaticSize = Enum.AutomaticSize.XY
    watermarkFrame.Visible = false
    corner(8, watermarkFrame)
    stroke(C.border, 1, 0.35, watermarkFrame)
    do
        local p = Instance.new("UIPadding")
        p.PaddingLeft = UDim.new(0, 8)
        p.PaddingRight = UDim.new(0, 8)
        p.PaddingTop = UDim.new(0, 6)
        p.PaddingBottom = UDim.new(0, 6)
        p.Parent = watermarkFrame
    end
    local wmLine = Instance.new("TextLabel")
    wmLine.BackgroundTransparency = 1
    wmLine.Size = UDim2.fromOffset(0, 0)
    wmLine.AutomaticSize = Enum.AutomaticSize.XY
    wmLine.Font = Enum.Font.GothamBold
    wmLine.TextSize = 12
    wmLine.TextColor3 = C.txt
    wmLine.TextXAlignment = Enum.TextXAlignment.Left
    wmLine.TextYAlignment = Enum.TextYAlignment.Center
    wmLine.TextWrapped = false
    wmLine.Text = "Understanding menu  |  … FPS  |  … ms"
    wmLine.Parent = watermarkFrame
    makeDraggableFrame(watermarkFrame, wmLine)

    local keybindFrame = mkFrame(gui, UDim2.fromOffset(220, 0), UDim2.new(0, 10, 1, -48), C.bg0, 0, 50)
    keybindFrame.Name = "UnderstandingKeybindList"
    keybindFrame.AnchorPoint = Vector2.new(0, 1)
    keybindFrame.AutomaticSize = Enum.AutomaticSize.Y
    keybindFrame.Visible = false
    corner(8, keybindFrame)
    stroke(C.border, 1, 0.35, keybindFrame)
    do
        local p = Instance.new("UIPadding")
        p.PaddingLeft = UDim.new(0, 8)
        p.PaddingRight = UDim.new(0, 8)
        p.PaddingTop = UDim.new(0, 6)
        p.PaddingBottom = UDim.new(0, 6)
        p.Parent = keybindFrame
    end
    local kbLbl = Instance.new("TextLabel")
    kbLbl.BackgroundTransparency = 1
    kbLbl.Size = UDim2.new(1, 0, 0, 0)
    kbLbl.AutomaticSize = Enum.AutomaticSize.Y
    kbLbl.Font = Enum.Font.Gotham
    kbLbl.TextSize = 11
    kbLbl.TextColor3 = C.dim
    kbLbl.TextXAlignment = Enum.TextXAlignment.Left
    kbLbl.TextYAlignment = Enum.TextYAlignment.Top
    kbLbl.TextWrapped = true
    kbLbl.Text = "(none)"
    kbLbl.Parent = keybindFrame
    makeDraggableFrame(keybindFrame, kbLbl)

    local showWatermark = false
    local showKeybindList = false

    local function setMiscVisibility()
        watermarkFrame.Visible = showWatermark
        keybindFrame.Visible = showKeybindList
    end

    local function getPingMs()
        local ok, v = pcall(function()
            return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
        end)
        if ok and v ~= nil then
            return math.floor(tonumber(v) or 0)
        end
        return 0
    end

    local function buildKeybindLines()
        local lines = {}
        for lbl, h in pairs(ToggleRegistry) do
            if h and not h._skipConfig and h.Get and h.GetKey and h.Get() and h.GetKey() then
                local kc = h.GetKey()
                table.insert(lines, lbl .. "  [" .. kc.Name .. "]")
            end
        end
        table.sort(lines)
        local maxN = 8
        if #lines == 0 then
            return "(no toggled keybinds)"
        end
        if #lines > maxN then
            local kept = {}
            for i = 1, maxN do
                kept[i] = lines[i]
            end
            table.insert(kept, "... +" .. tostring(#lines - maxN) .. " more")
            return table.concat(kept, "\n")
        end
        return table.concat(lines, "\n")
    end

    local fpsFrames = 0
    local fpsLast = os.clock()
    local fpsDisplay = 0
    local pingAccum = 0
    local pingLast = 0
    local kbRefreshLast = 0

    wToggle(pgVisuals, ns(), "Watermark", false, function(v)
        showWatermark = v
        setMiscVisibility()
    end)
    wToggle(pgVisuals, ns(), "Keybind List", false, function(v)
        showKeybindList = v
        setMiscVisibility()
    end)

    local function isVoiceSessionState(st)
        return st == Enum.VoiceChatState.Joining
            or st == Enum.VoiceChatState.JoiningRetry
            or st == Enum.VoiceChatState.Joined
    end
    local function isVoiceDisconnectedState(st)
        return st == Enum.VoiceChatState.Ended
            or st == Enum.VoiceChatState.Failed
            or st == Enum.VoiceChatState.Leaving
    end
    local function onVoiceStateChanged(oldState, newState)
        if newState == Enum.VoiceChatState.Joined then
            voiceCountdownUntil = nil
            return
        end
        if isVoiceSessionState(oldState) and isVoiceDisconnectedState(newState) then
            voiceCountdownUntil = os.clock() + VOICE_DC_COUNTDOWN_SEC
        end
    end

    pcall(function()
        gc(VoiceChatService.StateChanged:Connect(onVoiceStateChanged))
    end)
    pcall(function()
        if VoiceChatInternal and VoiceChatInternal.StateChanged then
            gc(VoiceChatInternal.StateChanged:Connect(onVoiceStateChanged))
        end
    end)
    -- Voice moderation bans often fire here instead of a clean Joined→Failed transition
    pcall(function()
        if VoiceChatInternal and VoiceChatInternal.LocalPlayerModerated then
            gc(VoiceChatInternal.LocalPlayerModerated:Connect(function()
                voiceCountdownUntil = os.clock() + VOICE_DC_COUNTDOWN_SEC
            end))
        end
    end)

    gc(RunService.RenderStepped:Connect(function()
        if not showWatermark and not showKeybindList then
            return
        end
        local now = os.clock()

        if showWatermark then
            fpsFrames += 1
            if now - fpsLast >= 1 then
                fpsDisplay = fpsFrames
                fpsFrames = 0
                fpsLast = now
            end
            if now - pingLast >= 0.5 then
                pingAccum = getPingMs()
                pingLast = now
            end
            local line = ("Understanding menu  |  %d FPS  |  %d ms"):format(fpsDisplay, pingAccum)
            if voiceCountdownUntil then
                local rem = voiceCountdownUntil - now
                if rem > 0 then
                    local m = math.floor(rem / 60)
                    local s = math.floor(rem % 60)
                    line = line .. ("  |  %d:%02d"):format(m, s)
                else
                    voiceCountdownUntil = nil
                end
            end
            wmLine.Text = line
        end

        if showKeybindList and (now - kbRefreshLast >= 0.25) then
            kbRefreshLast = now
            kbLbl.Text = buildKeybindLines()
        end
    end))
end

-- ════════════════════════════════════
-- WORLD TAB
-- ════════════════════════════════════
do
    local o=0; local function ns() o+=1; return o end
    local origL={}

    wSection(pgWorld, ns(), "Lighting")
    wToggle(pgWorld, ns(), "Fullbright", false, function(v)
        if v then
            origL.b=Lighting.Brightness; origL.a=Lighting.Ambient; origL.oa=Lighting.OutdoorAmbient; origL.fe=Lighting.FogEnd
            Lighting.Brightness=2; Lighting.Ambient=Color3.new(1,1,1); Lighting.OutdoorAmbient=Color3.new(1,1,1); Lighting.FogEnd=1e6
            for _,obj in ipairs(Lighting:GetChildren()) do
                if obj:IsA("Atmosphere") or obj:IsA("BlurEffect") or obj:IsA("SunRaysEffect") or obj:IsA("ColorCorrectionEffect") then obj.Enabled=false end
            end
        else
            Lighting.Brightness=origL.b or 1; Lighting.Ambient=origL.a or Color3.new(0,0,0)
            Lighting.OutdoorAmbient=origL.oa or Color3.fromRGB(127,127,127); Lighting.FogEnd=origL.fe or 1e5
            for _,obj in ipairs(Lighting:GetChildren()) do
                if obj:IsA("Atmosphere") or obj:IsA("BlurEffect") or obj:IsA("SunRaysEffect") or obj:IsA("ColorCorrectionEffect") then obj.Enabled=true end
            end
        end
    end)
    wSlider(pgWorld, ns(), "Brightness",  0, 5,      1,      "x",   function(v) Lighting.Brightness=v end)
    wSlider(pgWorld, ns(), "Time of Day", 0, 24,     14,     ":00", function(v) Lighting.ClockTime=v  end)

    wSection(pgWorld, ns(), "Environment")
    wSlider(pgWorld, ns(), "Fog Distance", 0, 100000, 100000, "", function(v) Lighting.FogEnd=v end)
    wButton(pgWorld, ns(), "Remove All Fog", function() Lighting.FogEnd=1e6; notify("Fog","Removed.",2) end)
    wButton(pgWorld, ns(), "Clear Weather Effects", function()
        for _,obj in ipairs(Lighting:GetChildren()) do
            if obj:IsA("Atmosphere") or obj:IsA("BlurEffect") or obj:IsA("SunRaysEffect") or obj:IsA("DepthOfFieldEffect") then obj.Enabled=false end
        end
        notify("Weather","Disabled.",2)
    end)

-- ── Teleport Saves (Simplified & More Reliable) ───────────────────────────────────────────────
wSection(pgWorld, ns(), "Saved Teleports")

local TP_PREFIX = tostring(game.PlaceId) .. "_"
local TP_EXT    = ".tp"

-- Save directly to root (most reliable in 2026 executors)
local function tpPath(name)
    return TP_PREFIX .. name .. TP_EXT
end

local function encodeCF(cf)
    local c = {cf:GetComponents()}
    for i = 1, 12 do
        c[i] = math.floor(c[i] * 1000 + 0.5) / 1000
    end
    return table.concat(c, ",")
end

local function decodeCF(str)
    local parts = {}
    for v in (str .. ","):gmatch("([^,]*),") do
        table.insert(parts, tonumber(v) or 0)
    end
    if #parts < 12 then return nil end
    return CFrame.new(unpack(parts))
end

-- Status label
local tpStatRow = mkFrame(pgWorld, UDim2.new(1,0,0,16), nil, C.bg1, 1)
tpStatRow.LayoutOrder = ns()
local tpStatLbl = mkLabel(tpStatRow, UDim2.new(1,0,1,0), nil, "No teleports saved yet.", C.dim, 11)

local function tpStatus(msg, col)
    tpStatLbl.Text = msg
    tpStatLbl.TextColor3 = col or C.dim
end

-- Name input
local tpNameRow = mkFrame(pgWorld, UDim2.new(1,0,0,34), nil, C.bg2)
tpNameRow.LayoutOrder = ns(); corner(6, tpNameRow)
mkLabel(tpNameRow, UDim2.fromOffset(52,34), UDim2.fromOffset(10,0), "Name:", C.dim, 11)

local tpInput = Instance.new("TextBox")
tpInput.Size = UDim2.new(1,-66,1,-8)
tpInput.Position = UDim2.fromOffset(58,4)
tpInput.BackgroundColor3 = C.bg3
tpInput.BorderSizePixel = 0
tpInput.Font = Enum.Font.Gotham
tpInput.TextSize = 13
tpInput.TextColor3 = C.txt
tpInput.PlaceholderText = "spawn, base, shop..."
tpInput.PlaceholderColor3 = C.dim
tpInput.Text = ""
tpInput.ClearTextOnFocus = false
tpInput.TextXAlignment = Enum.TextXAlignment.Left
tpInput.Parent = tpNameRow
corner(4, tpInput)
do local p = Instance.new("UIPadding"); p.PaddingLeft = UDim.new(0,6); p.Parent = tpInput end

-- Scroll list for saved positions
local tpScroll = Instance.new("ScrollingFrame")
tpScroll.LayoutOrder = ns()
tpScroll.Size = UDim2.new(1,0,0,120)
tpScroll.BackgroundColor3 = C.bg2
tpScroll.BorderSizePixel = 0
tpScroll.ScrollBarThickness = 3
tpScroll.ScrollBarImageColor3 = C.accent
tpScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
tpScroll.CanvasSize = UDim2.new(0,0,0,0)
tpScroll.Parent = pgWorld
corner(6, tpScroll)

do
    local ll = Instance.new("UIListLayout")
    ll.Padding = UDim.new(0,2)
    ll.SortOrder = Enum.SortOrder.Name
    ll.Parent = tpScroll
    local lp2 = Instance.new("UIPadding")
    lp2.PaddingTop = UDim.new(0,4)
    lp2.PaddingBottom = UDim.new(0,4)
    lp2.PaddingLeft = UDim.new(0,4)
    lp2.PaddingRight = UDim.new(0,4)
    lp2.Parent = tpScroll
end

local tpCount = 0
local function updateTpSize()
    tpScroll.Size = UDim2.new(1,0,0, math.min(180, math.max(46, tpCount * 42 + 8)))
end

local function clearTpRows()
    for _, child in ipairs(tpScroll:GetChildren()) do
        if child:IsA("Frame") or child:IsA("TextButton") then
            child:Destroy()
        end
    end
    tpCount = 0
    updateTpSize()
end

local refreshTpList

local function saveTp(name)
    if name == "" then name = "pos_" .. os.time() end

    local root = getRoot()
    if not root then
        tpStatus("No character! Stand somewhere first.", C.red)
        notify("Teleport Save", "Stand in the game world first.", 2)
        return
    end

    local data = encodeCF(root.CFrame)
    local path = tpPath(name)

    local success, err = pcall(writefile, path, data)

    if success then
        tpStatus("Saved: " .. name, C.green)
        notify("Saved", "Position '" .. name .. "' saved successfully!", 2)
        refreshTpList()
    else
        -- Last resort: copy to clipboard
        setclipboard(data)
        tpStatus("writefile failed → data copied to clipboard", C.red)
        notify("Save Failed", "CFrame copied to clipboard (paste it somewhere safe)", 4)
        print("[Understanding] writefile failed: " .. tostring(err))
    end
end

local function loadTp(name)
    local path = tpPath(name)
    local success, data = pcall(readfile, path)
    if not success or not data or data == "" then
        tpStatus("Failed to load " .. name, C.red)
        return
    end

    local cf = decodeCF(data)
    if not cf then
        tpStatus("Corrupted data for " .. name, C.red)
        return
    end

    local root = getRoot()
    if root then
        root.CFrame = cf + Vector3.new(0, 4, 0)  -- small offset to avoid floor sticking
        notify("Teleported", name, 2)
    else
        tpStatus("No character to teleport", C.red)
    end
end

local function deleteTp(name)
    local path = tpPath(name)
    pcall(delfile, path)
    tpStatus("Deleted: " .. name, C.dim)
    refreshTpList()
end

local function addTpRow(name)
    tpCount += 1
    local row = mkFrame(tpScroll, UDim2.new(1,0,0,38), nil, C.bg3)
    row.Name = name
    corner(5, row)

    mkLabel(row, UDim2.new(1,-120,1,0), UDim2.fromOffset(10,0), name, C.txt, 13, Enum.Font.GothamSemibold)

    local goBtn = mkBtn(row, UDim2.fromOffset(48,26), UDim2.new(1,-110,0.5,-13), "Go", C.accent, Color3.new(1,1,1), 12)
    goBtn.TextXAlignment = Enum.TextXAlignment.Center
    corner(4, goBtn)
    goBtn.MouseButton1Click:Connect(function() loadTp(name) end)

    local delBtn = mkBtn(row, UDim2.fromOffset(48,26), UDim2.new(1,-56,0.5,-13), "Del", Color3.fromRGB(60,20,20), C.dim, 12)
    delBtn.TextXAlignment = Enum.TextXAlignment.Center
    corner(4, delBtn)
    delBtn.MouseButton1Click:Connect(function() deleteTp(name) end)

    updateTpSize()
end

refreshTpList = function()
    clearTpRows()

    local success, files = pcall(listfiles, "")
    if not success then
        tpStatus("Cannot list files (executor limitation)", C.red)
        return
    end

    local found = 0
    for _, path in ipairs(files) do
        if path:find("^" .. TP_PREFIX) and path:find(TP_EXT .. "$") then
            local name = path:match(TP_PREFIX .. "(.+)" .. TP_EXT .. "$")
            if name and name ~= "" then
                addTpRow(name)
                found += 1
            end
        end
    end

    if found == 0 then
        tpStatus("No saved positions yet for this game.", C.dim)
    else
        tpStatus(found .. " position" .. (found == 1 and "" or "s") .. " saved", C.green)
    end
end

-- Save button
wButton(pgWorld, ns(), "Save Current Position", function()
    local name = tpInput.Text
    saveTp(name)
end)

-- Load list on open
task.defer(refreshTpList)
end

-- ════════════════════════════════════
-- SETTINGS TAB
-- ════════════════════════════════════
do
    local o=0; local function ns() o+=1; return o end

    -- ── Menu key ──
    wSection(pgSettings, ns(), "Menu")
    local kbRow=mkFrame(pgSettings,UDim2.new(1,0,0,36),nil,C.bg2); kbRow.LayoutOrder=ns(); corner(6,kbRow)
    local kbLbl=mkLabel(kbRow,UDim2.new(1,-12,1,0),UDim2.fromOffset(12,0),"Toggle Key:  C",C.txt,13)
    local kbHit=mkBtn(kbRow,UDim2.new(1,0,1,0),nil,"",C.bg2,C.txt,13); kbHit.BackgroundTransparency=1
    local kbBinding=false
    kbHit.MouseButton1Click:Connect(function()
        if kbBinding then return end; kbBinding=true
        kbLbl.Text="Toggle Key:  [press any key...]"; kbLbl.TextColor3=C.accent
        local kc; kc=UserInputSvc.InputBegan:Connect(function(i)
            if i.UserInputType~=Enum.UserInputType.Keyboard then return end
            kc:Disconnect(); toggleKey=i.KeyCode; kbLbl.Text="Toggle Key:  "..i.KeyCode.Name; kbLbl.TextColor3=C.txt; kbBinding=false
        end)
    end)
    kbRow.MouseEnter:Connect(function() tw(kbRow,0.1,{BackgroundColor3=C.bg3}) end)
    kbRow.MouseLeave:Connect(function() tw(kbRow,0.1,{BackgroundColor3=C.bg2}) end)

    -- ── Rejoin ──
    wSection(pgSettings, ns(), "Rejoin")

    local function rejoinSameServer()
        if rejoinLock then return end
        local now = os.clock()
        if now - lastRejoinAttempt < 2.5 then return end
        lastRejoinAttempt = now
        rejoinLock = true
        task.delay(4, function() rejoinLock = false end)
        notify("Rejoin", "Rejoining same server...", 2)
        pcall(function()
            if #Players:GetPlayers() <= 1 then
                TeleportService:Teleport(game.PlaceId, lp)
            else
                TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, lp)
            end
        end)
    end

    local function errorLooksLikeDisconnect(msg)
        if not msg or msg == "" then return false end
        local m = string.lower(msg)
        return m:find("kick", 1, true) ~= nil or m:find("disconnect", 1, true) ~= nil
            or m:find("lost", 1, true) ~= nil or m:find("connection", 1, true) ~= nil
            or m:find("rejoin", 1, true) ~= nil or m:find("teleport", 1, true) ~= nil
            or m:find("shut", 1, true) ~= nil or m:find("ban", 1, true) ~= nil
            or m:find("fail", 1, true) ~= nil or m:find("error", 1, true) ~= nil
    end

    wToggle(pgSettings, ns(), "Auto Rejoin", false, function(enabled)
        autoRejoinEnabled = enabled
        if autoRejoinConn then
            pcall(function() autoRejoinConn:Disconnect() end)
            autoRejoinConn = nil
        end
        if enabled then
            autoRejoinConn = gc(GuiService.ErrorMessageChanged:Connect(function()
                if not autoRejoinEnabled then return end
                local msg = ""
                pcall(function() msg = GuiService.ErrorMessage end)
                if errorLooksLikeDisconnect(msg) then
                    rejoinSameServer()
                end
            end))
            notify("Auto Rejoin", "Auto rejoin enabled", 2)
        else
            notify("Auto Rejoin", "Auto rejoin disabled", 2)
        end
    end)

    wButton(pgSettings, ns(), "Rejoin (Same Server)", function()
        rejoinSameServer()
    end)

    -- ── Configs ──
    wSection(pgSettings, ns(), "Configs")

    -- Name input
    local cnRow=mkFrame(pgSettings,UDim2.new(1,0,0,34),nil,C.bg2); cnRow.LayoutOrder=ns(); corner(6,cnRow)
    mkLabel(cnRow,UDim2.fromOffset(52,34),UDim2.fromOffset(10,0),"Name:",C.dim,11)
    local cnInput=Instance.new("TextBox")
    cnInput.Size=UDim2.new(1,-66,1,-8); cnInput.Position=UDim2.fromOffset(58,4)
    cnInput.BackgroundColor3=C.bg3; cnInput.BorderSizePixel=0; cnInput.Font=Enum.Font.Gotham; cnInput.TextSize=13
    cnInput.TextColor3=C.txt; cnInput.PlaceholderText="e.g. pvp, troll, default..."; cnInput.PlaceholderColor3=C.dim
    cnInput.Text="default"; cnInput.ClearTextOnFocus=false; cnInput.TextXAlignment=Enum.TextXAlignment.Left; cnInput.Parent=cnRow
    corner(4,cnInput); do local p=Instance.new("UIPadding"); p.PaddingLeft=UDim.new(0,6); p.Parent=cnInput end

    -- Status label
    local csRow=mkFrame(pgSettings,UDim2.new(1,0,0,18),nil,C.bg1,1); csRow.LayoutOrder=ns()
    local csLbl=mkLabel(csRow,UDim2.new(1,0,1,0),nil,"No config loaded.",C.dim,11)
    local function cfgStatus(msg,col) csLbl.Text=msg; csLbl.TextColor3=col or C.dim end

    -- Config list scroll
    local cfgScroll=Instance.new("ScrollingFrame")
    cfgScroll.LayoutOrder=ns(); cfgScroll.Size=UDim2.new(1,0,0,46)
    cfgScroll.BackgroundColor3=C.bg2; cfgScroll.BorderSizePixel=0
    cfgScroll.ScrollBarThickness=3; cfgScroll.ScrollBarImageColor3=C.accent
    cfgScroll.AutomaticCanvasSize=Enum.AutomaticSize.Y; cfgScroll.CanvasSize=UDim2.new(0,0,0,0)
    cfgScroll.Parent=pgSettings; corner(6,cfgScroll)
    do
        local ll=Instance.new("UIListLayout"); ll.Padding=UDim.new(0,2); ll.SortOrder=Enum.SortOrder.Name; ll.Parent=cfgScroll
        local lp2=Instance.new("UIPadding"); lp2.PaddingTop=UDim.new(0,4); lp2.PaddingBottom=UDim.new(0,4); lp2.PaddingLeft=UDim.new(0,4); lp2.PaddingRight=UDim.new(0,4); lp2.Parent=cfgScroll
    end

    local CFG_FOLDER = "Understanding_configs"
    local CFG_EXT    = ".json"
    local cfgCount   = 0
    local MAX_CFG    = 5
    local CFG_ROW_H  = 40

    local function cfgPath(name) return CFG_FOLDER .. "/" .. name .. CFG_EXT end
    local function ensureDir()   pcall(function() if not isfolder(CFG_FOLDER) then makefolder(CFG_FOLDER) end end) end

    local function updateCfgSize()
        local h = math.min(cfgCount, MAX_CFG) * CFG_ROW_H + 8
        cfgScroll.Size = UDim2.new(1, 0, 0, math.max(h, 46))
        cfgScroll.ScrollBarThickness = cfgCount > MAX_CFG and 3 or 0
    end
    local function clearCfgRows()
        for _,c in ipairs(cfgScroll:GetChildren()) do
            if c:IsA("TextButton") or c:IsA("Frame") then c:Destroy() end
        end
        cfgCount = 0; updateCfgSize()
    end

    -- Serialise all toggle states + keybinds into a simple key=value format
    -- (avoids string.format %q which is not in Luau)
    local function serializeCfg()
        local lines = {}
        -- Toggles: T|label|on|keyname
        for lbl, h in pairs(ToggleRegistry) do
            if h and h._skipConfig then
                continue
            end
            local key     = h.GetKey()
            local keyName = key and key.Name or "nil"
            local on      = h.Get() and "1" or "0"
            table.insert(lines, "T|" .. lbl .. "|" .. on .. "|" .. keyName)
        end
        -- Sliders: S|label|value
        for lbl, h in pairs(SliderRegistry) do
            table.insert(lines, "S|" .. lbl .. "|" .. tostring(h.Get()))
        end
        table.sort(lines)
        return table.concat(lines, "\n")
    end

    local function applyCfg(raw)
        if not raw or raw == "" then return 0 end
        local n = 0
        for line in (raw .. "\n"):gmatch("([^\n]*)\n") do
            if line == "" then continue end
            local kind = line:sub(1,1)
            if kind == "T" then
                -- T|label|on|keyname
                local lbl, on, keyName = line:match("^T|(.+)|([01])|(.+)$")
                if lbl and on and keyName then
                    local h = ToggleRegistry[lbl]
                    if h then
                        h.Set(on == "1")
                        if keyName == "nil" then
                            h.SetKey(nil)
                        else
                            local ok, kc = pcall(function() return Enum.KeyCode[keyName] end)
                            if ok and kc then h.SetKey(kc) end
                        end
                        n = n + 1
                    end
                end
            elseif kind == "S" then
                -- S|label|value
                local lbl, valStr = line:match("^S|(.+)|(.+)$")
                if lbl and valStr then
                    local h = SliderRegistry[lbl]
                    local v = tonumber(valStr)
                    if h and v then h.Set(v); n = n + 1 end
                end
            end
        end
        return n
    end

    local refreshCfgList  -- forward declare

    local function loadCfg(name)
        ensureDir()
        local ok, raw = pcall(readfile, cfgPath(name))
        if not ok or not raw or raw == "" then cfgStatus("Config '"..name.."' not found.", C.red); return end
        local n = applyCfg(raw)
        cnInput.Text = name
        cfgStatus("Loaded '"..name.."'  ("..n.." toggles applied)", C.green)
    end

    local function saveCfg(name)
        if name == "" then cfgStatus("Enter a name first.", C.red); return end
        ensureDir()
        local data = serializeCfg()
        local ok = pcall(writefile, cfgPath(name), data)
        if ok then
            cfgStatus("Saved '"..name.."'", C.green); refreshCfgList()
        else
            setclipboard(data); cfgStatus("writefile failed — data copied to clipboard.", C.red)
        end
    end

    local function deleteCfg(name)
        ensureDir(); pcall(delfile, cfgPath(name))
        if cnInput.Text == name then cnInput.Text = "default" end
        cfgStatus("Deleted '"..name.."'", C.dim); refreshCfgList()
    end

    local function addCfgRow(name)
        cfgCount += 1
        local row = mkFrame(cfgScroll, UDim2.new(1,0,0,36), nil, C.bg3)
        row.Name = name; row.BackgroundTransparency = 0.5; corner(5, row)
        mkLabel(row, UDim2.new(1,-84,1,0), UDim2.fromOffset(10,0), name, C.txt, 12, Enum.Font.GothamSemibold, nil, 2)

        local ldB = mkBtn(row, UDim2.fromOffset(52,24), UDim2.new(1,-116,0.5,-12), "Load", C.accent, Color3.new(1,1,1), 11, Enum.Font.GothamSemibold)
        ldB.ZIndex=2; ldB.TextXAlignment=Enum.TextXAlignment.Center; corner(4,ldB)
        ldB.MouseButton1Click:Connect(function() loadCfg(name) end)
        ldB.MouseEnter:Connect(function() tw(ldB,0.1,{BackgroundColor3=C.accentHover}) end)
        ldB.MouseLeave:Connect(function() tw(ldB,0.1,{BackgroundColor3=C.accent}) end)

        local dlB = mkBtn(row, UDim2.fromOffset(52,24), UDim2.new(1,-60,0.5,-12), "Delete", Color3.fromRGB(55,20,20), C.dim, 11, Enum.Font.Gotham)
        dlB.ZIndex=2; dlB.TextXAlignment=Enum.TextXAlignment.Center; corner(4,dlB)
        dlB.MouseButton1Click:Connect(function() deleteCfg(name) end)
        dlB.MouseEnter:Connect(function() tw(dlB,0.1,{BackgroundColor3=Color3.fromRGB(80,25,25)}) end)
        dlB.MouseLeave:Connect(function() tw(dlB,0.1,{BackgroundColor3=Color3.fromRGB(55,20,20)}) end)

        updateCfgSize()
    end

    refreshCfgList = function()
        clearCfgRows()
        local ok, files = pcall(listfiles, CFG_FOLDER)
        if not ok or not files then return end
        for _, path in ipairs(files) do
            local name = (path:match("[/\\]([^/\\]+)$") or path):gsub(CFG_EXT.."$","")
            if name ~= "" then addCfgRow(name) end
        end
    end

    wButton(pgSettings, ns(), "Save Current Config", function()
        saveCfg(cnInput.Text ~= "" and cnInput.Text or "default")
    end)

    -- ── Server Browser ──
    wSection(pgSettings, ns(), "Server Browser")

    local ssRow=mkFrame(pgSettings,UDim2.new(1,0,0,20),nil,C.bg1,1); ssRow.LayoutOrder=ns()
    local ssLbl=mkLabel(ssRow,UDim2.new(1,0,1,0),nil,"Loading servers...",C.dim,11)

    local srvScroll=Instance.new("ScrollingFrame")
    srvScroll.LayoutOrder=ns(); srvScroll.Size=UDim2.new(1,0,0,46)
    srvScroll.BackgroundColor3=C.bg2; srvScroll.BorderSizePixel=0
    srvScroll.ScrollBarThickness=3; srvScroll.ScrollBarImageColor3=C.accent
    srvScroll.AutomaticCanvasSize=Enum.AutomaticSize.Y; srvScroll.CanvasSize=UDim2.new(0,0,0,0)
    srvScroll.Parent=pgSettings; corner(6,srvScroll)
    do
        local ll=Instance.new("UIListLayout"); ll.Padding=UDim.new(0,2); ll.SortOrder=Enum.SortOrder.LayoutOrder; ll.Parent=srvScroll
        local lp2=Instance.new("UIPadding"); lp2.PaddingTop=UDim.new(0,4); lp2.PaddingBottom=UDim.new(0,4); lp2.PaddingLeft=UDim.new(0,4); lp2.PaddingRight=UDim.new(0,4); lp2.Parent=srvScroll
    end

    local srvCount=0; local MAX_SRV=5; local SRV_ROW=46
    local _valid={}
    local function updateSrvSize()
        local h=math.min(srvCount,MAX_SRV)*SRV_ROW+8
        srvScroll.Size=UDim2.new(1,0,0,math.max(h,46))
        srvScroll.ScrollBarThickness=srvCount>MAX_SRV and 3 or 0
    end
    local function clearSrvList()
        for _,c in ipairs(srvScroll:GetChildren()) do
            if c:IsA("TextButton") or c:IsA("Frame") then c:Destroy() end
        end
        srvCount=0; updateSrvSize()
    end

    local _scriptSrc=nil
    task.spawn(function() local ok,s=pcall(readfile,"Understanding_menu.lua"); if ok and s and #s>100 then _scriptSrc=s end end)

    local function doHop(jobId, playing)
        notify("Server Hop","Joining ("..tostring(playing).." players)...",3)
        if queue_on_teleport and _scriptSrc and #_scriptSrc>100 then pcall(queue_on_teleport,_scriptSrc) end
        task.wait(1.5)
        pcall(TeleportService.TeleportToPlaceInstance,TeleportService,game.PlaceId,jobId,lp)
    end

    local srvOrder=0
    local function addSrvRow(s, idx)
        srvCount+=1; srvOrder+=1
        local playing=s.playing or 0; local maxP=s.maxPlayers or s.maxplayers or 0; local ping=s.ping or 0
        local jobId=s.id
        local pingCol=ping<80 and Color3.fromRGB(72,199,116) or ping<150 and Color3.fromRGB(220,180,60) or Color3.fromRGB(200,65,65)
        -- TextButton so clicks register
        local row=mkBtn(srvScroll,UDim2.new(1,0,0,40),nil,"",C.bg3,C.txt,13)
        row.Name="S"..idx; row.LayoutOrder=srvOrder; row.BackgroundTransparency=0.55; corner(5,row)
        mkLabel(row,UDim2.fromOffset(24,40),UDim2.fromOffset(6,0),tostring(idx),C.dim,10,nil,Enum.TextXAlignment.Center,2)
        local barBg=mkFrame(row,UDim2.fromOffset(80,6),UDim2.fromOffset(34,17),C.bg0,0,2); corner(3,barBg)
        local barFill=mkFrame(barBg,UDim2.new(maxP>0 and playing/maxP or 0,0,1,0),nil,C.accent,0,3); corner(3,barFill)
        mkLabel(row,UDim2.fromOffset(90,14),UDim2.fromOffset(34,4),tostring(playing).."/"..tostring(maxP),C.txt,11,Enum.Font.GothamSemibold,Enum.TextXAlignment.Center,2)
        mkLabel(row,UDim2.fromOffset(60,14),UDim2.fromOffset(126,4),tostring(math.floor(ping)).." ms",pingCol,11,Enum.Font.GothamSemibold,nil,2)
        mkLabel(row,UDim2.fromOffset(40,40),UDim2.new(1,-42,1,0),"Join >",C.dim,10,nil,Enum.TextXAlignment.Right,2)
        row.MouseButton1Click:Connect(function() doHop(jobId, playing) end)
        row.MouseEnter:Connect(function() tw(row,0.1,{BackgroundTransparency=0.3}) end)
        row.MouseLeave:Connect(function() tw(row,0.1,{BackgroundTransparency=0.55}) end)
        updateSrvSize()
    end

    local refreshing=false
    local function refreshSrv()
        if refreshing then return end; refreshing=true
        clearSrvList(); ssLbl.Text="Fetching servers..."; ssLbl.TextColor3=C.accent; srvOrder=0
        task.spawn(function()
            -- Always reset refreshing when done, even if we error mid-fetch
            local function done()
                refreshing=false
            end
            local ok, err = pcall(function()
                local cursor=""; local all={}; local pages=0
                repeat
                    local url=("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100&cursor=%s"):format(game.PlaceId,cursor)
                    local reqOk,res=pcall(function() return HttpService:JSONDecode(game:HttpGet(url)) end)
                    if not reqOk or not res or not res.data then break end
                    for _,s in ipairs(res.data) do table.insert(all,s) end
                    cursor=res.nextPageCursor or ""; pages+=1
                until cursor=="" or pages>=3
                local valid={}
                for _,s in ipairs(all) do
                    local pl=s.playing or 0; local mx=s.maxPlayers or s.maxplayers or 0
                    if s.id~=game.JobId and (mx==0 or pl<mx) then table.insert(valid,s) end
                end
                table.sort(valid,function(a,b) return (a.ping or 9999)<(b.ping or 9999) end)
                if #valid==0 then
                    ssLbl.Text="No servers found."; ssLbl.TextColor3=C.red
                else
                    for i,s in ipairs(valid) do addSrvRow(s,i) end
                    _valid=valid
                    ssLbl.Text=#valid.." server"..(#valid==1 and "" or "s").." found"
                    ssLbl.TextColor3=C.green
                end
            end)
            if not ok then
                ssLbl.Text="Error fetching servers."; ssLbl.TextColor3=C.red
            end
            done()  -- always runs
        end)
    end

    -- ── Script ──
    wSection(pgSettings, ns(), "Script")
    wButton(pgSettings, ns(), "Unload Script", function()
        if _G.UnderstandingDestroy then pcall(_G.UnderstandingDestroy) end
    end)

    -- Tab open callback: refresh both server list and cfg list
    tabCallbacks["Settings"] = function()
        task.spawn(refreshSrv)
        refreshCfgList()
    end
end

-- ════════════════════════════════════
-- SHUTDOWN
-- ════════════════════════════════════
_G.UnderstandingDestroy = function()
    closeCtx()
    for _,c in ipairs(conns) do pcall(function() c:Disconnect() end) end; conns={}
    pcall(function()
        local h=getHuman(); local mr=getRoot()
        if h then h.WalkSpeed=16; h.JumpPower=50; h.MaxHealth=100; h.Health=100; h.Sit=false end
        if mr then
            local g=mr:FindFirstChild("FlyGyro"); if g then g:Destroy() end
            local v=mr:FindFirstChild("FlyVelocity"); if v then v:Destroy() end
        end
    end)
    pcall(function() cam.CameraType=Enum.CameraType.Custom; lp.CameraMaxZoomDistance=128; lp.CameraMinZoomDistance=0.5 end)
    pcall(function()
        Lighting.Brightness=1; Lighting.FogEnd=1e5
        for _,obj in ipairs(Lighting:GetChildren()) do
            if obj:IsA("Atmosphere") or obj:IsA("BlurEffect") or obj:IsA("SunRaysEffect") then obj.Enabled=true end
        end
    end)
    pcall(function()
        for _,p in ipairs(Players:GetPlayers()) do
            if p.Character then
                local ch=p.Character:FindFirstChild("UnderstandingChams"); if ch then ch:Destroy() end
                local hd=p.Character:FindFirstChild("Head")
                if hd then
                    local e=hd:FindFirstChild("UnderstandingESP"); if e then e:Destroy() end
                    local h=hd:FindFirstChild("UnderstandingHESP"); if h then h:Destroy() end
                end
            end
        end
    end)
    pcall(function() gui:Destroy() end)
    _G.UnderstandingDestroy=nil
    print("[Understanding] unloaded.")
end

notify("Understanding", "v4  •  Emotes tab added  •  C to toggle", 4)
print("[Understanding] ready.")
