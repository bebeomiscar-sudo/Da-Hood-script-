-- ================================================================
--   DA HOOD HUB  |  v2.0  |  Orion UI
--   Made by [bestDahoodscript]
--   PC + Mobile Compatible
-- ================================================================

-- ================================================================
--   SERVICES
-- ================================================================
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting          = game:GetService("Lighting")
local StarterGui        = game:GetService("StarterGui")
local Stats             = game:GetService("Stats")

-- ================================================================
--   CORE REFS
-- ================================================================
local LP     = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- ================================================================
--   ORION LOAD
-- ================================================================
local OrionLib = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/shlexware/Orion/main/source"
))()

-- ================================================================
--   SETTINGS STATE
-- ================================================================
local S = {
    -- Aimbot
    AimbotEnabled   = false,
    AimbotPart      = "Head",
    AimbotFOV       = 120,
    AimbotSmooth    = 0.3,
    AimbotFOVShow   = true,
    AimbotTeamCheck = false,
    AimbotVisCheck  = false,
    AimbotKey       = Enum.KeyCode.Q,
    AimbotRunning   = false,

    -- Silent Aim
    SilentEnabled   = false,
    SilentPart      = "Head",
    SilentFOV       = 180,
    SilentFOVShow   = false,
    SilentTeamCheck = false,
    SilentVisCheck  = false,

    -- Prediction
    PredEnabled     = false,
    PredAmount      = 0.15,
    PredAuto        = false,

    -- Crosshair
    CrossEnabled    = false,
    CrossStyle      = "Cross",
    CrossColor      = Color3.fromRGB(255, 255, 255),
    CrossSize       = 10,
    CrossThick      = 2,
    CrossDot        = true,
    CrossDynamic    = false,

    -- ESP
    ESPBoxes        = false,
    ESPNames        = false,
    ESPHealth       = false,
    ESPDist         = false,
    ESPTracers      = false,
    ESPChams        = false,
    ESPColor        = Color3.fromRGB(255, 50,  50),
    ESPTeamColor    = Color3.fromRGB(50,  255, 100),
    ESPTeamCheck    = true,
    ESPWeapons      = false,

    -- Movement
    InfStamina      = false,
    AntiRagdoll     = false,
    AutoGetUp       = false,
    WalkSpeed       = 16,
    JumpPower       = 50,
    Noclip          = false,
    Fly             = false,
    FlySpeed        = 40,
    InfJump         = false,
    LowGrav         = false,

    -- Combat
    AutoParry       = false,
    ParryDelay      = 0.1,
    AutoStomp       = false,
    Triggerbot      = false,
    TriggerDelay    = 0.1,
    AntiAim         = false,
    Spinbot         = false,
    SpinSpeed       = 10,
    Reach           = false,
    ReachDist       = 10,

    -- Misc
    AntiAFK         = false,
    FullBright      = false,
    RemoveFog       = false,
    SpamChat        = false,
    SpamMsg         = "Da Hood Hub",
    SpamDelay       = 3,
    AutoRejoin      = false,
}

-- ================================================================
--   RUNTIME VARS
-- ================================================================
local AimbotLocked      = nil
local hookInstalled     = false
local ESPObjects        = {}
local CrosshairDrawings = {}
local CH                = {}
local AimbotFOVCircle   = nil
local SilentFOVCircle   = nil
local FlyBody           = nil
local FlyBodyGyro       = nil
local spamTask          = nil
local antiAFKConn       = nil
local antiAimAngle      = 0
local spinAngle         = 0
local lastParryTime     = 0
local lastStompTime     = 0
local lastTriggerTime   = 0

-- ================================================================
--   UTILITY
-- ================================================================
local function GetChar()  return LP.Character end
local function GetHRP()
    local c = GetChar(); return c and c:FindFirstChild("HumanoidRootPart")
end
local function GetHum()
    local c = GetChar(); return c and c:FindFirstChildOfClass("Humanoid")
end

local function IsAlive(p)
    if not p or p == LP then return false end
    local c = p.Character
    if not c then return false end
    local h = c:FindFirstChildOfClass("Humanoid")
    return h and h.Health > 0 and c:FindFirstChild("HumanoidRootPart") ~= nil
end

local function IsTeammate(p)
    return LP.Team ~= nil and p.Team ~= nil and LP.Team == p.Team
end

local function GetCenter()
    local v = Camera.ViewportSize
    return Vector2.new(v.X / 2, v.Y / 2)
end

local function W2S(pos)
    local v, on = Camera:WorldToViewportPoint(pos)
    return Vector2.new(v.X, v.Y), on, v.Z
end

local function IsVisible(part)
    local origin = Camera.CFrame.Position
    local dir    = (part.Position - origin).Unit * 999
    local rp     = RaycastParams.new()
    rp.FilterDescendantsInstances = {LP.Character, workspace.Terrain}
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local result = workspace:Raycast(origin, dir, rp)
    if not result then return true end
    return result.Instance and result.Instance:IsDescendantOf(part.Parent)
end

local function GetPing()
    return math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
end

local function PredictPos(hrp)
    if not S.PredEnabled then return hrp.Position end
    local pred = S.PredAmount
    if S.PredAuto then
        local ok, ping = pcall(GetPing)
        pred = ok and (ping / 1000 * 0.5) or pred
    end
    return hrp.Position + (hrp.AssemblyLinearVelocity or Vector3.zero) * pred
end

-- ================================================================
--   AIMBOT TARGETING
-- ================================================================
local function GetAimbotTarget()
    local center  = GetCenter()
    local best, bestDist = nil, S.AimbotFOV
    for _, p in ipairs(Players:GetPlayers()) do
        if not IsAlive(p) then continue end
        if S.AimbotTeamCheck and IsTeammate(p) then continue end
        local char = p.Character
        local part = char:FindFirstChild(S.AimbotPart) or char:FindFirstChild("HumanoidRootPart")
        if not part then continue end
        if S.AimbotVisCheck and not IsVisible(part) then continue end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local sp, on = W2S(PredictPos(hrp))
        if not on then continue end
        local d = (center - sp).Magnitude
        if d < bestDist then bestDist = d; best = p end
    end
    return best
end

-- ================================================================
--   SILENT AIM — namecall hook
-- ================================================================
local function GetSilentTarget()
    local center  = GetCenter()
    local best, bestDist = nil, S.SilentFOV
    for _, p in ipairs(Players:GetPlayers()) do
        if not IsAlive(p) then continue end
        if S.SilentTeamCheck and IsTeammate(p) then continue end
        local char = p.Character
        local part = char:FindFirstChild(S.SilentPart) or char:FindFirstChild("HumanoidRootPart")
        if not part then continue end
        if S.SilentVisCheck and not IsVisible(part) then continue end
        local sp, on = W2S(part.Position)
        if not on then continue end
        local d = (center - sp).Magnitude
        if d < bestDist then bestDist = d; best = part end
    end
    return best
end

local function InstallSilentAim()
    if hookInstalled then return end
    hookInstalled = true
    local mt   = getrawmetatable(game)
    local oldNC = mt.__namecall
    setreadonly(mt, false)
    mt.__namecall = newcclosure(function(self, ...)
        local method = getnamecallmethod()
        if S.SilentEnabled and method == "FireServer" then
            local ok, isRE = pcall(function() return self:IsA("RemoteEvent") end)
            if ok and isRE then
                local args   = {...}
                local target = GetSilentTarget()
                if target then
                    for i, v in ipairs(args) do
                        local t = typeof(v)
                        if t == "Vector3" then
                            args[i] = target.Position
                        elseif t == "CFrame" then
                            args[i] = CFrame.new(target.Position)
                        end
                    end
                    pcall(function() return oldNC(self, table.unpack(args)) end)
                    return
                end
            end
        end
        return oldNC(self, ...)
    end)
    setreadonly(mt, true)
end
pcall(InstallSilentAim)

-- ================================================================
--   FOV CIRCLES
-- ================================================================
local function MakeFOVCircle(col)
    local c = Drawing.new("Circle")
    c.Visible = false; c.Color = col; c.Thickness = 1.5
    c.Filled  = false; c.NumSides = 64; c.Radius = 120
    c.Transparency = 0.7
    return c
end
AimbotFOVCircle = MakeFOVCircle(Color3.fromRGB(255,255,255))
SilentFOVCircle = MakeFOVCircle(Color3.fromRGB(100,200,255))

-- ================================================================
--   CROSSHAIR
-- ================================================================
local function ClearCrosshair()
    for _, d in ipairs(CrosshairDrawings) do pcall(function() d:Remove() end) end
    CrosshairDrawings = {}; CH = {}
end

local function NewLine(col, thick)
    local l = Drawing.new("Line")
    l.Color = col; l.Thickness = thick; l.Visible = false
    table.insert(CrosshairDrawings, l); return l
end

local function NewCircle(col, thick)
    local c = Drawing.new("Circle")
    c.Color = col; c.Thickness = thick; c.Filled = false
    c.NumSides = 32; c.Visible = false
    table.insert(CrosshairDrawings, c); return c
end

local function NewDot(col)
    local d = Drawing.new("Circle")
    d.Color = col; d.Filled = true; d.NumSides = 32
    d.Radius = 2; d.Visible = false
    table.insert(CrosshairDrawings, d); return d
end

local function BuildCrosshair()
    ClearCrosshair()
    if not S.CrossEnabled then return end
    local c, t = S.CrossColor, S.CrossThick
    local style = S.CrossStyle
    if style == "Dot" then
        CH.dot = NewDot(c)
    elseif style == "Circle" then
        CH.circle = NewCircle(c, t)
        if S.CrossDot then CH.centerDot = NewDot(c) end
    else -- Cross / TCross / Dynamic
        CH.top    = NewLine(c, t)
        CH.bottom = NewLine(c, t)
        CH.left   = NewLine(c, t)
        CH.right  = NewLine(c, t)
        if S.CrossDot then CH.centerDot = NewDot(c) end
    end
end

local function UpdateCrosshair()
    if not S.CrossEnabled then
        for _, d in ipairs(CrosshairDrawings) do pcall(function() d.Visible = false end) end
        return
    end
    local cx, cy = GetCenter().X, GetCenter().Y
    local sz, gap = S.CrossSize, 4
    local style   = S.CrossStyle
    local c       = S.CrossColor

    if S.CrossDynamic and (style == "Cross" or style == "Dynamic") then
        local hrp = GetHRP()
        if hrp then
            local spd = hrp.AssemblyLinearVelocity.Magnitude
            gap = gap + math.clamp(spd * 0.3, 0, 20)
            sz  = sz  + math.clamp(spd * 0.2, 0, 10)
        end
    end

    if style == "Dot" and CH.dot then
        CH.dot.Position = Vector2.new(cx, cy)
        CH.dot.Radius   = sz / 3
        CH.dot.Color    = c
        CH.dot.Visible  = true

    elseif style == "Circle" and CH.circle then
        CH.circle.Position  = Vector2.new(cx, cy)
        CH.circle.Radius    = sz
        CH.circle.Color     = c
        CH.circle.Thickness = S.CrossThick
        CH.circle.Visible   = true
        if CH.centerDot then
            CH.centerDot.Position = Vector2.new(cx, cy)
            CH.centerDot.Color    = c
            CH.centerDot.Visible  = S.CrossDot
        end

    elseif CH.top then
        local function setL(l, fx, fy, tx, ty, vis)
            if not l then return end
            l.From = Vector2.new(fx, fy); l.To = Vector2.new(tx, ty)
            l.Color = c; l.Thickness = S.CrossThick; l.Visible = vis
        end
        local noTop = style == "TCross"
        setL(CH.top,    cx, cy-gap-sz, cx, cy-gap,    not noTop)
        setL(CH.bottom, cx, cy+gap,    cx, cy+gap+sz, true)
        setL(CH.left,   cx-gap-sz, cy, cx-gap, cy,    true)
        setL(CH.right,  cx+gap, cy,    cx+gap+sz, cy, true)
        if CH.centerDot then
            CH.centerDot.Position = Vector2.new(cx, cy)
            CH.centerDot.Color    = c
            CH.centerDot.Visible  = S.CrossDot
        end
    end
end

-- ================================================================
--   ESP
-- ================================================================
local function NewESP(p)
    local obj = {}
    obj.BoxLines = {}
    for i = 1, 4 do
        local l = Drawing.new("Line")
        l.Thickness = 1.5; l.Visible = false; l.ZIndex = 5
        obj.BoxLines[i] = l
    end
    obj.NameLabel           = Drawing.new("Text")
    obj.NameLabel.Size      = 13
    obj.NameLabel.Font      = Drawing.Fonts.UI
    obj.NameLabel.Outline   = true
    obj.NameLabel.Center    = true
    obj.NameLabel.Visible   = false

    obj.HealthBG            = Drawing.new("Line")
    obj.HealthBG.Thickness  = 4
    obj.HealthBG.Color      = Color3.fromRGB(0,0,0)
    obj.HealthBG.Visible    = false

    obj.HealthBar           = Drawing.new("Line")
    obj.HealthBar.Thickness = 3
    obj.HealthBar.Visible   = false

    obj.DistLabel           = Drawing.new("Text")
    obj.DistLabel.Size      = 11
    obj.DistLabel.Font      = Drawing.Fonts.UI
    obj.DistLabel.Outline   = true
    obj.DistLabel.Center    = true
    obj.DistLabel.Visible   = false

    obj.Tracer              = Drawing.new("Line")
    obj.Tracer.Thickness    = 1
    obj.Tracer.Visible      = false

    obj.WeaponLabel         = Drawing.new("Text")
    obj.WeaponLabel.Size    = 11
    obj.WeaponLabel.Font    = Drawing.Fonts.UI
    obj.WeaponLabel.Outline = true
    obj.WeaponLabel.Center  = true
    obj.WeaponLabel.Visible = false

    ESPObjects[p] = obj
end

local function RemoveESP(p)
    local obj = ESPObjects[p]
    if not obj then return end
    for _, l in ipairs(obj.BoxLines) do pcall(function() l:Remove() end) end
    for _, k in ipairs({"NameLabel","HealthBG","HealthBar","DistLabel","Tracer","WeaponLabel"}) do
        pcall(function() obj[k]:Remove() end)
    end
    ESPObjects[p] = nil
end

local function HideESPObj(obj)
    for _, l in ipairs(obj.BoxLines) do l.Visible = false end
    obj.NameLabel.Visible   = false
    obj.HealthBG.Visible    = false
    obj.HealthBar.Visible   = false
    obj.DistLabel.Visible   = false
    obj.Tracer.Visible      = false
    obj.WeaponLabel.Visible = false
end

local function UpdateESP()
    local myHRP = GetHRP()
    for _, p in ipairs(Players:GetPlayers()) do
        if p == LP then continue end
        if not ESPObjects[p] then NewESP(p) end
        local obj   = ESPObjects[p]
        local anyOn = S.ESPBoxes or S.ESPNames or S.ESPHealth or S.ESPDist or S.ESPTracers
        if not anyOn or not IsAlive(p) then HideESPObj(obj); continue end
        if S.ESPTeamCheck and IsTeammate(p) then HideESPObj(obj); continue end

        local char = p.Character
        local hrp  = char:FindFirstChild("HumanoidRootPart")
        local hum  = char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then HideESPObj(obj); continue end

        local col      = IsTeammate(p) and S.ESPTeamColor or S.ESPColor
        local topS, _  = W2S(hrp.Position + Vector3.new(0, 3.5, 0))
        local botS, on = W2S(hrp.Position - Vector3.new(0, 3.0, 0))
        if not on then HideESPObj(obj); continue end

        local boxH = math.abs(topS.Y - botS.Y)
        local boxW = boxH * 0.55
        local l, r = botS.X - boxW/2, botS.X + boxW/2
        local top, bot = topS.Y, botS.Y

        -- Box
        if S.ESPBoxes then
            local segs = {
                {Vector2.new(l,top), Vector2.new(r,top)},
                {Vector2.new(l,bot), Vector2.new(r,bot)},
                {Vector2.new(l,top), Vector2.new(l,bot)},
                {Vector2.new(r,top), Vector2.new(r,bot)},
            }
            for i, seg in ipairs(segs) do
                obj.BoxLines[i].From  = seg[1]; obj.BoxLines[i].To = seg[2]
                obj.BoxLines[i].Color = col;    obj.BoxLines[i].Visible = true
            end
        else
            for _, ln in ipairs(obj.BoxLines) do ln.Visible = false end
        end

        -- Name
        if S.ESPNames then
            obj.NameLabel.Text     = p.DisplayName
            obj.NameLabel.Color    = col
            obj.NameLabel.Position = Vector2.new(botS.X, top - 16)
            obj.NameLabel.Visible  = true
        else obj.NameLabel.Visible = false end

        -- Health bar
        if S.ESPHealth then
            local pct  = math.clamp(hum.Health / math.max(hum.MaxHealth,1), 0, 1)
            local barX = l - 5
            obj.HealthBG.From  = Vector2.new(barX, top)
            obj.HealthBG.To    = Vector2.new(barX, bot)
            obj.HealthBG.Visible = true
            obj.HealthBar.From  = Vector2.new(barX, bot)
            obj.HealthBar.To    = Vector2.new(barX, bot - boxH * pct)
            obj.HealthBar.Color = Color3.fromRGB(math.floor(255*(1-pct)), math.floor(255*pct), 0)
            obj.HealthBar.Visible = true
        else obj.HealthBG.Visible = false; obj.HealthBar.Visible = false end

        -- Distance
        if S.ESPDist and myHRP then
            obj.DistLabel.Text     = math.floor((myHRP.Position - hrp.Position).Magnitude) .. "m"
            obj.DistLabel.Color    = col
            obj.DistLabel.Position = Vector2.new(botS.X, bot + 2)
            obj.DistLabel.Visible  = true
        else obj.DistLabel.Visible = false end

        -- Tracer
        if S.ESPTracers then
            local vp = Camera.ViewportSize
            obj.Tracer.From    = Vector2.new(vp.X/2, vp.Y)
            obj.Tracer.To      = botS
            obj.Tracer.Color   = col
            obj.Tracer.Visible = true
        else obj.Tracer.Visible = false end

        -- Weapon
        if S.ESPWeapons then
            local tool = char:FindFirstChildOfClass("Tool")
            local wn   = tool and tool.Name or ""
            obj.WeaponLabel.Text     = wn
            obj.WeaponLabel.Color    = Color3.fromRGB(255,220,100)
            obj.WeaponLabel.Position = Vector2.new(botS.X, bot + 14)
            obj.WeaponLabel.Visible  = wn ~= ""
        else obj.WeaponLabel.Visible = false end

        -- Chams
        if S.ESPChams then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
                    pcall(function() part.Material = Enum.Material.Neon; part.Color = col end)
                end
            end
        end
    end
end

Players.PlayerRemoving:Connect(RemoveESP)

-- ================================================================
--   AIMBOT LOOP
-- ================================================================
local function RunAimbot()
    if not S.AimbotEnabled or not S.AimbotRunning then
        AimbotLocked = nil
        AimbotFOVCircle.Visible = false
        return
    end
    local center = GetCenter()
    AimbotFOVCircle.Position = center
    AimbotFOVCircle.Radius   = S.AimbotFOV
    AimbotFOVCircle.Visible  = S.AimbotFOVShow

    -- Validate existing lock
    if AimbotLocked then
        if not IsAlive(AimbotLocked) then
            AimbotLocked = nil
        else
            local part = AimbotLocked.Character and
                AimbotLocked.Character:FindFirstChild(S.AimbotPart)
            if part then
                local sp, on = W2S(part.Position)
                if not on or (center - sp).Magnitude > S.AimbotFOV then
                    AimbotLocked = nil
                end
            else
                AimbotLocked = nil
            end
        end
    end

    if not AimbotLocked then AimbotLocked = GetAimbotTarget() end

    if AimbotLocked then
        AimbotFOVCircle.Color = Color3.fromRGB(255, 80, 80)
        local char = AimbotLocked.Character
        local part = char and (char:FindFirstChild(S.AimbotPart) or char:FindFirstChild("HumanoidRootPart"))
        if part then
            local hrp  = char:FindFirstChild("HumanoidRootPart")
            local pred = PredictPos(hrp)
            local tCF  = CFrame.lookAt(Camera.CFrame.Position, pred)
            if S.AimbotSmooth > 0 then
                Camera.CFrame = Camera.CFrame:Lerp(tCF, 1 - S.AimbotSmooth)
            else
                Camera.CFrame = tCF
            end
        end
    else
        AimbotFOVCircle.Color = Color3.fromRGB(255,255,255)
    end
end

-- Aimbot hold key
UserInputService.InputBegan:Connect(function(inp)
    if S.AimbotEnabled then
        pcall(function()
            if inp.KeyCode == S.AimbotKey or inp.UserInputType == S.AimbotKey then
                S.AimbotRunning = true
            end
        end)
    end
end)
UserInputService.InputEnded:Connect(function(inp)
    pcall(function()
        if inp.KeyCode == S.AimbotKey or inp.UserInputType == S.AimbotKey then
            S.AimbotRunning = false; AimbotLocked = nil
        end
    end)
end)

-- ================================================================
--   MOVEMENT
-- ================================================================
local function ApplyWalkSpeed(v)  local h = GetHum(); if h then h.WalkSpeed = v end end
local function ApplyJumpPower(v)  local h = GetHum(); if h then h.JumpPower  = v end end
local function ApplyLowGrav()     workspace.Gravity = S.LowGrav and 20 or 196.2 end

local function RunInfStamina()
    if not S.InfStamina then return end
    local c = GetChar(); if not c then return end
    for _, v in ipairs(c:GetDescendants()) do
        if (v:IsA("NumberValue") or v:IsA("IntValue")) then
            local n = v.Name:lower()
            if n:find("stamina") or n:find("energy") then
                pcall(function() v.Value = 9999 end)
            end
        end
    end
end

local function ApplyAntiRagdoll()
    local c = GetChar(); if not c then return end
    for _, v in ipairs(c:GetDescendants()) do
        if v:IsA("BallSocketConstraint") or v:IsA("HingeConstraint") then
            pcall(function() v.Enabled = not S.AntiRagdoll end)
        end
    end
    local h = GetHum()
    if h and S.AntiRagdoll then
        h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll,    false)
        h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
    end
end

local function RunAutoGetUp()
    if not S.AutoGetUp then return end
    local h = GetHum(); if not h then return end
    local st = h:GetState()
    if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown then
        h:ChangeState(Enum.HumanoidStateType.GettingUp)
    end
end

-- Noclip
RunService.Stepped:Connect(function()
    if S.Noclip then
        local c = GetChar(); if not c then return end
        for _, v in ipairs(c:GetDescendants()) do
            if v:IsA("BasePart") then pcall(function() v.CanCollide = false end) end
        end
    end
end)

-- Infinite Jump
UserInputService.JumpRequest:Connect(function()
    if S.InfJump then
        local h = GetHum()
        if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

-- Fly
local function StartFly()
    local hrp = GetHRP(); if not hrp then return end
    FlyBody = Instance.new("BodyVelocity")
    FlyBody.Velocity = Vector3.zero
    FlyBody.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    FlyBody.Parent   = hrp
    FlyBodyGyro = Instance.new("BodyGyro")
    FlyBodyGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
    FlyBodyGyro.D = 100
    FlyBodyGyro.Parent = hrp
end
local function StopFly()
    if FlyBody     then FlyBody:Destroy();     FlyBody     = nil end
    if FlyBodyGyro then FlyBodyGyro:Destroy(); FlyBodyGyro = nil end
end

RunService.RenderStepped:Connect(function()
    if S.Fly and FlyBody then
        local dir = Vector3.zero
        local cf  = Camera.CFrame
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + cf.LookVector  end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - cf.LookVector  end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - cf.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + cf.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space)      then dir = dir + Vector3.new(0,1,0)  end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)  then dir = dir - Vector3.new(0,1,0)  end
        FlyBody.Velocity   = dir.Magnitude > 0 and dir.Unit * S.FlySpeed or Vector3.zero
        FlyBodyGyro.CFrame = cf
    end
end)

-- ================================================================
--   COMBAT
-- ================================================================
local function RunAutoParry()
    if not S.AutoParry then return end
    local now = tick()
    if now - lastParryTime < S.ParryDelay then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if not IsAlive(p) or p == LP then continue end
        local char = p.Character
        local hum  = char:FindFirstChildOfClass("Humanoid")
        local anim = hum and hum:FindFirstChildOfClass("Animator")
        if not anim then continue end
        for _, track in ipairs(anim:GetPlayingAnimationTracks()) do
            local n = track.Name:lower()
            if n:find("punch") or n:find("swing") or n:find("attack")
            or n:find("m1")    or n:find("hit")   or n:find("combo") then
                lastParryTime = now
                pcall(function()
                    local r = ReplicatedStorage:FindFirstChild("Remotes")
                    if r then
                        local block = r:FindFirstChild("Block") or r:FindFirstChild("Parry")
                        if block then block:FireServer(true) end
                    end
                end)
                pcall(function()
                    if VirtualInputManager then
                        VirtualInputManager:SendKeyEvent(true,  Enum.KeyCode.F, false, game)
                        task.delay(0.05, function()
                            VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.F, false, game)
                        end)
                    end
                end)
                break
            end
        end
    end
end

local function RunAutoStomp()
    if not S.AutoStomp then return end
    local now = tick()
    if now - lastStompTime < 0.5 then return end
    local myHRP = GetHRP(); if not myHRP then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if not IsAlive(p) or p == LP then continue end
        local char = p.Character
        local hum  = char:FindFirstChildOfClass("Humanoid")
        local hrp  = char:FindFirstChild("HumanoidRootPart")
        if not hum or not hrp then continue end
        local st   = hum:GetState()
        local dist = (myHRP.Position - hrp.Position).Magnitude
        if (st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown) and dist < 8 then
            lastStompTime = now
            pcall(function() myHRP.CFrame = CFrame.new(hrp.Position + Vector3.new(0,2,0)) end)
            pcall(function()
                local r = ReplicatedStorage:FindFirstChild("Remotes")
                if r then
                    local stomp = r:FindFirstChild("Stomp")
                    if stomp then stomp:FireServer(p) end
                end
            end)
            break
        end
    end
end

local function RunTriggerbot()
    if not S.Triggerbot then return end
    local now = tick()
    if now - lastTriggerTime < S.TriggerDelay then return end
    local target = GetAimbotTarget()
    if target then
        local char = target.Character
        local part = char and char:FindFirstChild(S.AimbotPart)
        if part then
            local sp, on = W2S(part.Position)
            if on and (GetCenter() - sp).Magnitude < 30 then
                lastTriggerTime = now
                pcall(function()
                    local tool = GetChar() and GetChar():FindFirstChildOfClass("Tool")
                    if tool then
                        local remote = tool:FindFirstChildOfClass("RemoteEvent")
                        if remote then remote:FireServer() end
                    end
                end)
            end
        end
    end
end

local function RunAntiAim()
    if not S.AntiAim then return end
    local hrp = GetHRP(); if not hrp then return end
    antiAimAngle = antiAimAngle + 45
    pcall(function()
        hrp.CFrame = CFrame.new(hrp.Position)
            * CFrame.Angles(0, math.rad(antiAimAngle), math.rad(180))
    end)
end

local function RunSpinbot()
    if not S.Spinbot then return end
    local hrp = GetHRP(); if not hrp then return end
    spinAngle = (spinAngle + S.SpinSpeed) % 360
    pcall(function()
        hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, math.rad(spinAngle), 0)
    end)
end

local function ApplyReach()
    local c = GetChar(); if not c then return end
    local hrp = c:FindFirstChild("HumanoidRootPart"); if not hrp then return end
    pcall(function()
        local hb = hrp:FindFirstChild("HitBox") or hrp:FindFirstChild("Hitbox")
        if hb and hb:IsA("BasePart") then
            hb.Size = S.Reach
                and Vector3.new(S.ReachDist, S.ReachDist, S.ReachDist)
                or  Vector3.new(4, 4, 4)
        end
    end)
end

-- ================================================================
--   MISC
-- ================================================================
local function SetAntiAFK(v)
    if antiAFKConn then antiAFKConn:Disconnect(); antiAFKConn = nil end
    if v then
        task.spawn(function()
            while S.AntiAFK do
                task.wait(55)
                pcall(function()
                    local h = GetHum(); if h then h.Jump = true end
                end)
            end
        end)
    end
end

local function ApplyFullBright(v)
    if v then
        Lighting.Ambient = Color3.fromRGB(255,255,255)
        Lighting.Brightness = 2
        Lighting.GlobalShadows = false
        Lighting.OutdoorAmbient = Color3.fromRGB(255,255,255)
    else
        Lighting.Ambient = Color3.fromRGB(70,70,70)
        Lighting.Brightness = 1
        Lighting.GlobalShadows = true
        Lighting.OutdoorAmbient = Color3.fromRGB(127,127,127)
    end
end

local function ApplyRemoveFog(v)
    Lighting.FogEnd   = v and 10000   or 100000
    Lighting.FogStart = v and 10000   or 0
end

local function SetChatSpam(v)
    if spamTask then task.cancel(spamTask); spamTask = nil end
    if not v then return end
    spamTask = task.spawn(function()
        while S.SpamChat do
            pcall(function()
                local rs = game:GetService("ReplicatedStorage")
                local ev = rs:FindFirstChild("DefaultChatSystemChatEvents")
                if ev then
                    local sr = ev:FindFirstChild("SayMessageRequest")
                    if sr then sr:FireServer(S.SpamMsg, "All") end
                end
            end)
            task.wait(math.max(S.SpamDelay, 0.5))
        end
    end)
end

local function TeleportToBank()
    local hrp = GetHRP(); if not hrp then return end
    for _, name in ipairs({"Bank","bank","BankInterior","BankVault"}) do
        local obj = workspace:FindFirstChild(name, true)
        if obj then
            local pos = obj:IsA("BasePart") and obj.Position
                or obj:FindFirstChildOfClass("BasePart") and obj:FindFirstChildOfClass("BasePart").Position
            if pos then
                pcall(function() hrp.CFrame = CFrame.new(pos + Vector3.new(0,5,0)) end)
                OrionLib:MakeNotification({Name="Teleport", Content="Teleported to Bank!", Time=3})
                return
            end
        end
    end
    OrionLib:MakeNotification({Name="Teleport", Content="Bank not found!", Time=3})
end

local function TeleportToGunShop()
    local hrp = GetHRP(); if not hrp then return end
    for _, name in ipairs({"GunShop","gun_shop","WeaponShop","Shop","Guns"}) do
        local obj = workspace:FindFirstChild(name, true)
        if obj then
            local pos = obj:IsA("BasePart") and obj.Position
                or obj:FindFirstChildOfClass("BasePart") and obj:FindFirstChildOfClass("BasePart").Position
            if pos then
                pcall(function() hrp.CFrame = CFrame.new(pos + Vector3.new(0,5,0)) end)
                OrionLib:MakeNotification({Name="Teleport", Content="Teleported to Gun Shop!", Time=3})
                return
            end
        end
    end
    OrionLib:MakeNotification({Name="Teleport", Content="Gun Shop not found!", Time=3})
end

local function CopyServerLink()
    local link = "https://www.roblox.com/games/" .. game.PlaceId .. "?privateServerLinkCode=" .. tostring(game.JobId)
    pcall(function() setclipboard(link) end)
    OrionLib:MakeNotification({Name="Copied!", Content="Server link copied to clipboard.", Time=3})
end

-- ================================================================
--   MAIN RENDER LOOP
-- ================================================================
RunService.RenderStepped:Connect(function()
    pcall(RunAimbot)

    -- Silent Aim FOV circle
    if S.SilentEnabled then
        SilentFOVCircle.Position = GetCenter()
        SilentFOVCircle.Radius   = S.SilentFOV
        SilentFOVCircle.Visible  = S.SilentFOVShow
    else
        SilentFOVCircle.Visible = false
    end

    pcall(UpdateCrosshair)
    pcall(UpdateESP)
    if S.InfStamina then pcall(RunInfStamina) end
    if S.AutoGetUp  then pcall(RunAutoGetUp)  end
    if S.LowGrav    then pcall(ApplyLowGrav)  end
    if S.AutoParry  then pcall(RunAutoParry)  end
    if S.AutoStomp  then pcall(RunAutoStomp)  end
    if S.Triggerbot then pcall(RunTriggerbot) end
    if S.AntiAim    then pcall(RunAntiAim)    end
    if S.Spinbot    then pcall(RunSpinbot)    end
end)

RunService.Heartbeat:Connect(function()
    pcall(function()
        local h = GetHum(); if not h then return end
        if S.WalkSpeed ~= 16 then h.WalkSpeed = S.WalkSpeed end
        if S.JumpPower  ~= 50 then h.JumpPower  = S.JumpPower  end
    end)
end)

LP.CharacterAdded:Connect(function()
    task.wait(1)
    pcall(ApplyAntiRagdoll)
    pcall(ApplyReach)
end)

-- ================================================================
--   ORION WINDOW
-- ================================================================
local Window = OrionLib:MakeWindow({
    Name          = "Da Hood Hub",
    HidePremium   = true,
    SaveConfig    = true,
    ConfigFolder  = "DaHoodHub",
    IntroEnabled  = true,
    IntroText     = "Da Hood Hub",
})

-- ================================================================
--   TAB 1 — AIMBOT
-- ================================================================
local AimbotTab = Window:MakeTab({ Name = "Aimbot", Icon = "rbxassetid://4483362458", PremiumOnly = false })

AimbotTab:AddToggle({ Name = "Enable Aimbot", Default = false, Callback = function(v)
    S.AimbotEnabled = v
    if not v then S.AimbotRunning = false; AimbotFOVCircle.Visible = false end
end })

AimbotTab:AddDropdown({ Name = "Hit Part", Default = "Head", Options = {"Head","Neck","HumanoidRootPart","Torso","UpperTorso"}, Callback = function(v)
    S.AimbotPart = v; AimbotLocked = nil
end })

AimbotTab:AddSlider({ Name = "FOV Size", Min = 1, Max = 500, Default = 120, Color = Color3.fromRGB(255,255,255), Increment = 1, ValueName = "px", Callback = function(v)
    S.AimbotFOV = v
end })

AimbotTab:AddSlider({ Name = "Smoothness  (0 = snap)", Min = 0, Max = 10, Default = 3, Color = Color3.fromRGB(255,255,255), Increment = 1, ValueName = "", Callback = function(v)
    S.AimbotSmooth = v / 10
end })

AimbotTab:AddToggle({ Name = "Show FOV Circle", Default = true, Callback = function(v)
    S.AimbotFOVShow = v
end })

AimbotTab:AddToggle({ Name = "Team Check", Default = false, Callback = function(v)
    S.AimbotTeamCheck = v
end })

AimbotTab:AddToggle({ Name = "Visibility Check", Default = false, Callback = function(v)
    S.AimbotVisCheck = v
end })

AimbotTab:AddKeybind({ Name = "Hold Key (PC)", Default = Enum.KeyCode.Q, Hold = true, Callback = function()
    S.AimbotRunning = true
end })

AimbotTab:AddButton({ Name = "📱 Toggle Aimbot (Mobile)", Callback = function()
    S.AimbotRunning = not S.AimbotRunning
    OrionLib:MakeNotification({ Name = "Aimbot", Content = S.AimbotRunning and "Active" or "Stopped", Time = 2 })
end })

-- ================================================================
--   TAB 2 — SILENT AIM
-- ================================================================
local SilentTab = Window:MakeTab({ Name = "Silent Aim", Icon = "rbxassetid://4483362458", PremiumOnly = false })

SilentTab:AddToggle({ Name = "Enable Silent Aim", Default = false, Callback = function(v)
    S.SilentEnabled = v
end })

SilentTab:AddDropdown({ Name = "Hit Part", Default = "Head", Options = {"Head","Torso","HumanoidRootPart","UpperTorso"}, Callback = function(v)
    S.SilentPart = v
end })

SilentTab:AddSlider({ Name = "Silent Aim FOV", Min = 1, Max = 500, Default = 180, Color = Color3.fromRGB(100,200,255), Increment = 1, ValueName = "px", Callback = function(v)
    S.SilentFOV = v
end })

SilentTab:AddToggle({ Name = "Show FOV Circle", Default = false, Callback = function(v)
    S.SilentFOVShow = v
end })

SilentTab:AddToggle({ Name = "Team Check", Default = false, Callback = function(v)
    S.SilentTeamCheck = v
end })

SilentTab:AddToggle({ Name = "Visibility Check", Default = false, Callback = function(v)
    S.SilentVisCheck = v
end })

SilentTab:AddLabel("Redirects bullets to target via namecall hook.")
SilentTab:AddLabel("Priority feature for mobile players.")

-- ================================================================
--   TAB 3 — PREDICTION
-- ================================================================
local PredTab = Window:MakeTab({ Name = "Prediction", Icon = "rbxassetid://4483362458", PremiumOnly = false })

PredTab:AddToggle({ Name = "Enable Prediction", Default = false, Callback = function(v)
    S.PredEnabled = v
end })

PredTab:AddSlider({ Name = "Prediction Amount", Min = 0, Max = 100, Default = 15, Color = Color3.fromRGB(255,255,255), Increment = 1, ValueName = "ms", Callback = function(v)
    S.PredAmount = v / 100
end })

PredTab:AddToggle({ Name = "Auto Prediction (uses ping)", Default = false, Callback = function(v)
    S.PredAuto = v
end })

PredTab:AddButton({ Name = "Check Current Ping", Callback = function()
    local ok, ping = pcall(GetPing)
    OrionLib:MakeNotification({ Name = "Ping", Content = ok and (tostring(math.floor(ping)) .. "ms") or "N/A", Time = 3 })
end })

-- ================================================================
--   TAB 4 — CROSSHAIR
-- ================================================================
local CrossTab = Window:MakeTab({ Name = "Crosshair", Icon = "rbxassetid://4483362458", PremiumOnly = false })

CrossTab:AddToggle({ Name = "Enable Crosshair", Default = false, Callback = function(v)
    S.CrossEnabled = v; BuildCrosshair()
end })

CrossTab:AddDropdown({ Name = "Style", Default = "Cross", Options = {"Dot","Cross","Circle","Dynamic","TCross"}, Callback = function(v)
    S.CrossStyle = v; BuildCrosshair()
end })

CrossTab:AddColorpicker({ Name = "Color", Default = Color3.fromRGB(255,255,255), Callback = function(v)
    S.CrossColor = v; BuildCrosshair()
end })

CrossTab:AddSlider({ Name = "Size", Min = 1, Max = 30, Default = 10, Color = Color3.fromRGB(255,255,255), Increment = 1, ValueName = "px", Callback = function(v)
    S.CrossSize = v
end })

CrossTab:AddSlider({ Name = "Thickness", Min = 1, Max = 5, Default = 2, Color = Color3.fromRGB(255,255,255), Increment = 1, ValueName = "px", Callback = function(v)
    S.CrossThick = v
end })

CrossTab:AddToggle({ Name = "Center Dot", Default = true, Callback = function(v)
    S.CrossDot = v; BuildCrosshair()
end })

CrossTab:AddToggle({ Name = "Dynamic (expands when moving)", Default = false, Callback = function(v)
    S.CrossDynamic = v
end })

-- ================================================================
--   TAB 5 — VISUALS / ESP
-- ================================================================
local ESPTab = Window:MakeTab({ Name = "Visuals / ESP", Icon = "rbxassetid://4483362458", PremiumOnly = false })

ESPTab:AddToggle({ Name = "ESP Boxes",      Default = false, Callback = function(v) S.ESPBoxes   = v end })
ESPTab:AddToggle({ Name = "ESP Names",      Default = false, Callback = function(v) S.ESPNames   = v end })
ESPTab:AddToggle({ Name = "ESP Health Bar", Default = false, Callback = function(v) S.ESPHealth  = v end })
ESPTab:AddToggle({ Name = "ESP Distance",   Default = false, Callback = function(v) S.ESPDist    = v end })
ESPTab:AddToggle({ Name = "Tracers",        Default = false, Callback = function(v) S.ESPTracers = v end })

ESPTab:AddToggle({ Name = "Chams (see through walls)", Default = false, Callback = function(v)
    S.ESPChams = v
    if not v then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                for _, part in ipairs(p.Character:GetDescendants()) do
                    if part:IsA("BasePart") then
                        pcall(function() part.Material = Enum.Material.SmoothPlastic end)
                    end
                end
            end
        end
    end
end })

ESPTab:AddColorpicker({ Name = "Enemy ESP Color", Default = Color3.fromRGB(255,50,50),   Callback = function(v) S.ESPColor     = v end })
ESPTab:AddColorpicker({ Name = "Team ESP Color",  Default = Color3.fromRGB(50,255,100),  Callback = function(v) S.ESPTeamColor = v end })
ESPTab:AddToggle({ Name = "Team Check",  Default = true,  Callback = function(v) S.ESPTeamCheck = v end })
ESPTab:AddToggle({ Name = "Show Weapons", Default = false, Callback = function(v) S.ESPWeapons  = v end })

-- ================================================================
--   TAB 6 — MOVEMENT
-- ================================================================
local MoveTab = Window:MakeTab({ Name = "Movement", Icon = "rbxassetid://4483362458", PremiumOnly = false })

MoveTab:AddToggle({ Name = "Infinite Stamina", Default = false, Callback = function(v) S.InfStamina = v end })

MoveTab:AddToggle({ Name = "Anti Ragdoll", Default = false, Callback = function(v)
    S.AntiRagdoll = v; pcall(ApplyAntiRagdoll)
end })

MoveTab:AddToggle({ Name = "Auto Get Up", Default = false, Callback = function(v) S.AutoGetUp = v end })

MoveTab:AddSlider({ Name = "Walk Speed", Min = 16, Max = 100, Default = 16, Color = Color3.fromRGB(255,255,255), Increment = 1, ValueName = "", Callback = function(v)
    S.WalkSpeed = v; pcall(ApplyWalkSpeed, v)
end })

MoveTab:AddSlider({ Name = "Jump Power", Min = 50, Max = 250, Default = 50, Color = Color3.fromRGB(255,255,255), Increment = 1, ValueName = "", Callback = function(v)
    S.JumpPower = v; pcall(ApplyJumpPower, v)
end })

MoveTab:AddToggle({ Name = "Noclip",        Default = false, Callback = function(v) S.Noclip  = v end })
MoveTab:AddToggle({ Name = "Infinite Jump", Default = false, Callback = function(v) S.InfJump = v end })

MoveTab:AddToggle({ Name = "Fly", Default = false, Callback = function(v)
    S.Fly = v
    if v then pcall(StartFly) else pcall(StopFly) end
end })

MoveTab:AddSlider({ Name = "Fly Speed", Min = 5, Max = 200, Default = 40, Color = Color3.fromRGB(255,255,255), Increment = 5, ValueName = "", Callback = function(v)
    S.FlySpeed = v
end })

MoveTab:AddToggle({ Name = "Low Gravity", Default = false, Callback = function(v)
    S.LowGrav = v; ApplyLowGrav()
end })

-- ================================================================
--   TAB 7 — COMBAT
-- ================================================================
local CombatTab = Window:MakeTab({ Name = "Combat", Icon = "rbxassetid://4483362458", PremiumOnly = false })

CombatTab:AddToggle({ Name = "Auto Parry  [📱 Priority]", Default = false, Callback = function(v) S.AutoParry = v end })

CombatTab:AddSlider({ Name = "Auto Parry Delay", Min = 0, Max = 30, Default = 10, Color = Color3.fromRGB(255,255,255), Increment = 1, ValueName = "0ms", Callback = function(v)
    S.ParryDelay = v / 100
end })

CombatTab:AddToggle({ Name = "Auto Stomp", Default = false, Callback = function(v) S.AutoStomp = v end })

CombatTab:AddToggle({ Name = "Triggerbot", Default = false, Callback = function(v) S.Triggerbot = v end })

CombatTab:AddSlider({ Name = "Triggerbot Delay", Min = 0, Max = 50, Default = 10, Color = Color3.fromRGB(255,255,255), Increment = 1, ValueName = "0ms", Callback = function(v)
    S.TriggerDelay = v / 100
end })

CombatTab:AddToggle({ Name = "Anti Aim", Default = false, Callback = function(v) S.AntiAim = v end })

CombatTab:AddToggle({ Name = "Spinbot", Default = false, Callback = function(v) S.Spinbot = v end })

CombatTab:AddSlider({ Name = "Spin Speed", Min = 1, Max = 50, Default = 10, Color = Color3.fromRGB(255,255,255), Increment = 1, ValueName = "", Callback = function(v)
    S.SpinSpeed = v
end })

CombatTab:AddToggle({ Name = "Reach Extender (M1)", Default = false, Callback = function(v)
    S.Reach = v; pcall(ApplyReach)
end })

CombatTab:AddSlider({ Name = "Reach Distance", Min = 5, Max = 50, Default = 10, Color = Color3.fromRGB(255,255,255), Increment = 1, ValueName = " studs", Callback = function(v)
    S.ReachDist = v
    if S.Reach then pcall(ApplyReach) end
end })

-- ================================================================
--   TAB 8 — MISC
-- ================================================================
local MiscTab = Window:MakeTab({ Name = "Misc", Icon = "rbxassetid://4483362458", PremiumOnly = false })

MiscTab:AddToggle({ Name = "Anti AFK", Default = false, Callback = function(v)
    S.AntiAFK = v; SetAntiAFK(v)
end })

MiscTab:AddToggle({ Name = "Full Bright", Default = false, Callback = function(v)
    S.FullBright = v; ApplyFullBright(v)
end })

MiscTab:AddToggle({ Name = "Remove Fog", Default = false, Callback = function(v)
    S.RemoveFog = v; ApplyRemoveFog(v)
end })

MiscTab:AddTextbox({ Name = "Spam Message", Default = "Da Hood Hub", TextDisappear = false, Callback = function(v)
    S.SpamMsg = v
end })

MiscTab:AddSlider({ Name = "Chat Spam Delay", Min = 5, Max = 300, Default = 30, Color = Color3.fromRGB(255,255,255), Increment = 5, ValueName = "0ms", Callback = function(v)
    S.SpamDelay = v / 10
end })

MiscTab:AddToggle({ Name = "Chat Spam", Default = false, Callback = function(v)
    S.SpamChat = v; SetChatSpam(v)
end })

MiscTab:AddToggle({ Name = "Auto Rejoin on Kick", Default = false, Callback = function(v)
    S.AutoRejoin = v
    if v then
        LP.OnTeleport:Connect(function(state)
            if state == Enum.TeleportState.Failed then
                task.wait(3)
                pcall(function()
                    game:GetService("TeleportService")
                        :TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
                end)
            end
        end)
    end
end })

MiscTab:AddButton({ Name = "Teleport to Bank",     Callback = TeleportToBank    })
MiscTab:AddButton({ Name = "Teleport to Gun Shop", Callback = TeleportToGunShop })
MiscTab:AddButton({ Name = "Copy Server Link",     Callback = CopyServerLink    })

MiscTab:AddLabel("Da Hood Hub v2.0  |  Made by [bestDahoodscript]")

-- ================================================================
--   INIT
-- ================================================================
OrionLib:Init()

OrionLib:MakeNotification({
    Name    = "Da Hood Hub",
    Content = "Loaded! v2.0 — All systems ready.",
    Time    = 4,
})

print("[DaHoodHub] v2.0 loaded | Orion UI | Made by [bestDahoodscript]")
