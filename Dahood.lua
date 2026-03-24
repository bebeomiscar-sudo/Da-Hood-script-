--// =============================================
--// RIVALS MOBILE AIMBOT
--// Custom CameraController · Pure Instance UI
--// Drawing FOV Circle · Fully Mobile Compatible
--// =============================================

--// cleanup previous execution
if getgenv().RivalsAimbotCleanup then
    pcall(getgenv().RivalsAimbotCleanup)
end

if not game:IsLoaded() then game.Loaded:Wait() end
task.wait(0.5)

--// =============================================
--// [1] SERVICES
--// =============================================
local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local UserInputService   = game:GetService("UserInputService")
local TweenService       = game:GetService("TweenService")
local CoreGui            = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Camera      = workspace.CurrentCamera

--// =============================================
--// [2] GET RIVALS CAMERA CONTROLLER
--// Rivals overrides Camera.CFrame every frame
--// so we MUST use their CameraController module
--// which exposes .Rotation and :SetRotation()
--// =============================================
local CameraController = nil

-- attempt 1: require CameraController directly
pcall(function()
    local module = LocalPlayer
        :WaitForChild("PlayerScripts", 10)
        :WaitForChild("Controllers", 10)
        :WaitForChild("TimerController", 10)
        :WaitForChild("CameraController", 10)
    CameraController = require(module)
end)

-- attempt 2: require TimerController and access .CameraController
if not CameraController then
    pcall(function()
        local timer = require(
            LocalPlayer
            :WaitForChild("PlayerScripts", 10)
            :WaitForChild("Controllers", 10)
            :WaitForChild("TimerController", 10)
        )
        if timer and timer.CameraController then
            CameraController = timer.CameraController
        end
    end)
end

-- attempt 3: search all modules for one with Rotation + SetRotation
if not CameraController then
    pcall(function()
        for _, desc in ipairs(LocalPlayer.PlayerScripts:GetDescendants()) do
            if desc:IsA("ModuleScript") and desc.Name == "CameraController" then
                local ok, mod = pcall(require, desc)
                if ok and mod and mod.Rotation and mod.SetRotation then
                    CameraController = mod
                    break
                end
            end
        end
    end)
end

--// =============================================
--// [3] SETTINGS
--// =============================================
local Settings = {
    Enabled    = false,
    AimHead    = true,     -- true=Head, false=HumanoidRootPart
    ShowFOV    = false,
    FOVRadius  = 150,
    Smoothness = 15,       -- divided by 100 when used (0.15)
}

--// =============================================
--// [4] FOV CIRCLE (Drawing Library)
--// =============================================
local fovCircle = nil

pcall(function()
    fovCircle = Drawing.new("Circle")
    fovCircle.Thickness    = 1.5
    fovCircle.NumSides     = 64
    fovCircle.Radius       = Settings.FOVRadius
    fovCircle.Filled       = false
    fovCircle.Visible      = false
    fovCircle.ZIndex        = 999
    fovCircle.Transparency = 0.8
    fovCircle.Color        = Color3.fromRGB(255, 255, 255)
end)

--// =============================================
--// [5] UTILITY FUNCTIONS
--// =============================================

local function getScreenCenter()
    return Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
end

-- wraps angle difference into [-pi, pi] range
-- prevents the camera from spinning 360 degrees
-- when target crosses the -pi/pi boundary
local function angleDiff(from, to)
    local d = to - from
    d = ((d + math.pi) % (math.pi * 2)) - math.pi
    return d
end

--// =============================================
--// [6] FIND CLOSEST TARGET WITHIN FOV
--// loops all players, skips self and dead,
--// checks screen position against FOV radius,
--// returns the part closest to screen center
--// =============================================
local function getTarget()
    local center = getScreenCenter()
    local bestPart = nil
    local bestDist = Settings.FOVRadius

    for _, player in ipairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end

        local char = player.Character
        if not char then continue end

        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then continue end

        -- pick target part based on setting
        local partName = Settings.AimHead and "Head" or "HumanoidRootPart"
        local part = char:FindFirstChild(partName)
        if not part then continue end

        -- check if on screen and within FOV
        local screenPos, onScreen = Camera:WorldToScreenPoint(part.Position)
        if not onScreen then continue end

        local dist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
        if dist < bestDist then
            bestDist = dist
            bestPart = part
        end
    end

    return bestPart
end

--// =============================================
--// [7] AIMBOT RENDER LOOP
--// runs every frame, updates FOV circle,
--// finds target, calculates pitch/yaw angles,
--// smoothly lerps CameraController rotation
--// =============================================
local renderConnection = RunService.RenderStepped:Connect(function()
    Camera = workspace.CurrentCamera

    -- update FOV circle position and radius every frame
    if fovCircle then
        pcall(function()
            fovCircle.Position = getScreenCenter()
            fovCircle.Radius   = Settings.FOVRadius
            fovCircle.Visible  = Settings.ShowFOV
        end)
    end

    -- aimbot requires both enabled and CameraController
    if not Settings.Enabled then return end
    if not CameraController then return end

    local targetPart = getTarget()
    if not targetPart then return end

    pcall(function()
        local camPos   = Camera.CFrame.Position
        local targetPos = targetPart.Position

        -- direction vector from camera to target
        local direction = (targetPos - camPos)
        local dirUnit   = direction.Unit

        -- calculate desired pitch (vertical angle)
        -- math.asin gives angle from horizontal plane
        -- positive = looking up, negative = looking down
        local targetPitch = math.asin(dirUnit.Y)

        -- calculate desired yaw (horizontal angle)
        -- atan2(-X, -Z) matches Roblox camera convention
        -- where looking forward is -Z direction
        local targetYaw = math.atan2(-dirUnit.X, -dirUnit.Z)

        -- get current camera rotation from CameraController
        local current = CameraController.Rotation
        local smooth  = Settings.Smoothness / 100

        -- lerp pitch directly (no wrapping needed, range is [-pi/2, pi/2])
        local newPitch = current.X + (targetPitch - current.X) * smooth

        -- lerp yaw with angle wrapping to prevent 360 spin
        local newYaw = current.Y + angleDiff(current.Y, targetYaw) * smooth

        -- apply the new rotation through CameraController
        CameraController:SetRotation(Vector2.new(newPitch, newYaw))
    end)
end)

--// =============================================
--// [8] UI — COLOR PALETTE
--// =============================================
local C = {
    bg           = Color3.fromRGB(16, 16, 28),
    surface      = Color3.fromRGB(24, 24, 40),
    surfaceHover = Color3.fromRGB(32, 32, 52),
    accent       = Color3.fromRGB(124, 58, 237),
    accentGlow   = Color3.fromRGB(147, 87, 255),
    text         = Color3.fromRGB(225, 225, 240),
    textDim      = Color3.fromRGB(130, 130, 158),
    toggleOff    = Color3.fromRGB(50, 50, 70),
    knob         = Color3.fromRGB(240, 240, 250),
    sliderTrack  = Color3.fromRGB(40, 40, 60),
    danger       = Color3.fromRGB(220, 50, 50),
    warning      = Color3.fromRGB(255, 180, 50),
}

--// =============================================
--// [9] UI — DESTROY OLD + CREATE SCREENGUI
--// =============================================
pcall(function()
    local old = CoreGui:FindFirstChild("RivalsAimbotGui")
    if old then old:Destroy() end
end)

local screenGui = Instance.new("ScreenGui")
screenGui.Name               = "RivalsAimbotGui"
screenGui.ZIndexBehavior     = Enum.ZIndexBehavior.Sibling
screenGui.ResetOnSpawn       = false
screenGui.DisplayOrder       = 100

pcall(function()
    if syn and syn.protect_gui then syn.protect_gui(screenGui)
    elseif protectgui then protectgui(screenGui) end
end)

screenGui.Parent = CoreGui

--// =============================================
--// [10] UI — MAIN WINDOW FRAME
--// =============================================
local mainFrame = Instance.new("Frame")
mainFrame.Name                = "MainWindow"
mainFrame.Size                = UDim2.new(0, 260, 0, 0)
mainFrame.Position            = UDim2.new(0.5, -130, 0.12, 0)
mainFrame.BackgroundColor3    = C.bg
mainFrame.BorderSizePixel     = 0
mainFrame.AutomaticSize       = Enum.AutomaticSize.Y
mainFrame.Parent              = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 14)
mainCorner.Parent       = mainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color        = C.accent
mainStroke.Thickness    = 1.5
mainStroke.Transparency = 0.4
mainStroke.Parent       = mainFrame

local mainLayout = Instance.new("UIListLayout")
mainLayout.SortOrder = Enum.SortOrder.LayoutOrder
mainLayout.Padding   = UDim.new(0, 0)
mainLayout.Parent    = mainFrame

local mainPad = Instance.new("UIPadding")
mainPad.PaddingBottom = UDim.new(0, 12)
mainPad.Parent        = mainFrame

--// =============================================
--// [11] UI — TITLE BAR (draggable)
--// =============================================
local titleBar = Instance.new("Frame")
titleBar.Name             = "TitleBar"
titleBar.Size             = UDim2.new(1, 0, 0, 44)
titleBar.BackgroundColor3 = C.surface
titleBar.BorderSizePixel  = 0
titleBar.LayoutOrder       = 0
titleBar.Parent            = mainFrame

-- round top corners only (hack: cover bottom corners)
local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 14)
titleCorner.Parent       = titleBar

local titleFix = Instance.new("Frame")
titleFix.Size             = UDim2.new(1, 0, 0, 14)
titleFix.Position         = UDim2.new(0, 0, 1, -14)
titleFix.BackgroundColor3 = C.surface
titleFix.BorderSizePixel  = 0
titleFix.Parent            = titleBar

-- title text
local titleText = Instance.new("TextLabel")
titleText.Size                = UDim2.new(1, -56, 1, 0)
titleText.Position            = UDim2.new(0, 16, 0, 0)
titleText.BackgroundTransparency = 1
titleText.Text                = "⚡ Rivals Aimbot"
titleText.TextColor3          = C.text
titleText.TextSize            = 15
titleText.Font                = Enum.Font.GothamBold
titleText.TextXAlignment      = Enum.TextXAlignment.Left
titleText.Parent              = titleBar

-- close button
local closeBtn = Instance.new("TextButton")
closeBtn.Size             = UDim2.new(0, 28, 0, 28)
closeBtn.Position         = UDim2.new(1, -36, 0, 8)
closeBtn.BackgroundColor3 = C.danger
closeBtn.Text             = "✕"
closeBtn.TextColor3       = Color3.fromRGB(255, 255, 255)
closeBtn.TextSize         = 14
closeBtn.Font             = Enum.Font.GothamBold
closeBtn.BorderSizePixel  = 0
closeBtn.Parent            = titleBar

local closeCnr = Instance.new("UICorner")
closeCnr.CornerRadius = UDim.new(0, 8)
closeCnr.Parent       = closeBtn

--// =============================================
--// [12] UI — GLOBAL DRAG/SLIDE STATE
--// one InputChanged handler for everything
--// =============================================
local windowDragging   = false
local windowDragStart  = Vector2.zero
local windowFrameStart = UDim2.new()
local activeSlider     = nil  -- current slider being dragged

-- title bar begins window drag
titleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        windowDragging   = true
        windowDragStart  = Vector2.new(input.Position.X, input.Position.Y)
        windowFrameStart = mainFrame.Position
    end
end)

-- single InputChanged for window drag + slider drag
UserInputService.InputChanged:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch
    and input.UserInputType ~= Enum.UserInputType.MouseMovement then
        return
    end

    -- window drag
    if windowDragging then
        local delta = Vector2.new(input.Position.X, input.Position.Y) - windowDragStart
        mainFrame.Position = UDim2.new(
            windowFrameStart.X.Scale,
            windowFrameStart.X.Offset + delta.X,
            windowFrameStart.Y.Scale,
            windowFrameStart.Y.Offset + delta.Y
        )
    end

    -- slider drag
    if activeSlider then
        local s       = activeSlider
        local trackX  = s.track.AbsolutePosition.X
        local trackW  = s.track.AbsoluteSize.X
        local touchX  = input.Position.X
        local pct     = math.clamp((touchX - trackX) / trackW, 0, 1)
        local val     = math.floor(s.min + pct * (s.max - s.min))

        s.fill.Size         = UDim2.new(pct, 0, 1, 0)
        s.thumb.Position    = UDim2.new(pct, -9, 0.5, -9)
        s.label.Text        = s.name .. ": " .. val
        s.value             = val

        if s.callback then s.callback(val) end
    end
end)

-- release everything
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        windowDragging = false
        activeSlider   = nil
    end
end)

--// =============================================
--// [13] UI COMPONENT — TOGGLE
--// animated pill switch with tween
--// entire row is tappable for mobile
--// =============================================
local function createToggle(name, default, order, callback)
    local row = Instance.new("Frame")
    row.Name                = "Toggle_" .. name
    row.Size                = UDim2.new(1, 0, 0, 44)
    row.BackgroundTransparency = 1
    row.LayoutOrder         = order
    row.Parent              = mainFrame

    -- label
    local lbl = Instance.new("TextLabel")
    lbl.Size                   = UDim2.new(1, -74, 1, 0)
    lbl.Position               = UDim2.new(0, 18, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text                   = name
    lbl.TextColor3             = C.text
    lbl.TextSize               = 14
    lbl.Font                   = Enum.Font.GothamMedium
    lbl.TextXAlignment         = Enum.TextXAlignment.Left
    lbl.Parent                 = row

    -- pill background
    local pill = Instance.new("Frame")
    pill.Size             = UDim2.new(0, 46, 0, 26)
    pill.Position         = UDim2.new(1, -62, 0.5, -13)
    pill.BackgroundColor3 = default and C.accent or C.toggleOff
    pill.BorderSizePixel  = 0
    pill.Parent            = row

    local pillCnr = Instance.new("UICorner")
    pillCnr.CornerRadius = UDim.new(0, 13)
    pillCnr.Parent       = pill

    -- knob
    local knob = Instance.new("Frame")
    knob.Size             = UDim2.new(0, 22, 0, 22)
    knob.Position         = default and UDim2.new(0, 22, 0, 2) or UDim2.new(0, 2, 0, 2)
    knob.BackgroundColor3 = C.knob
    knob.BorderSizePixel  = 0
    knob.Parent            = pill

    local knobCnr = Instance.new("UICorner")
    knobCnr.CornerRadius = UDim.new(1, 0)
    knobCnr.Parent       = knob

    -- knob shadow
    local knobStroke = Instance.new("UIStroke")
    knobStroke.Color        = Color3.fromRGB(0, 0, 0)
    knobStroke.Thickness    = 1
    knobStroke.Transparency = 0.8
    knobStroke.Parent       = knob

    -- state
    local state = default

    -- invisible click area covering whole row
    local btn = Instance.new("TextButton")
    btn.Size                   = UDim2.new(1, 0, 1, 0)
    btn.BackgroundTransparency = 1
    btn.Text                   = ""
    btn.Parent                 = row

    btn.MouseButton1Click:Connect(function()
        state = not state

        local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

        -- animate knob position
        TweenService:Create(knob, info, {
            Position = state and UDim2.new(0, 22, 0, 2) or UDim2.new(0, 2, 0, 2)
        }):Play()

        -- animate pill color
        TweenService:Create(pill, info, {
            BackgroundColor3 = state and C.accent or C.toggleOff
        }):Play()

        if callback then callback(state) end
    end)

    return {
        getState = function() return state end,
        setState = function(v)
            state = v
            knob.Position = v and UDim2.new(0, 22, 0, 2) or UDim2.new(0, 2, 0, 2)
            pill.BackgroundColor3 = v and C.accent or C.toggleOff
            if callback then callback(v) end
        end,
    }
end

--// =============================================
--// [14] UI COMPONENT — SLIDER
--// touch-draggable track with fill + thumb
--// works on both mobile and PC
--// =============================================
local function createSlider(name, min, max, default, order, callback)
    local row = Instance.new("Frame")
    row.Name                = "Slider_" .. name
    row.Size                = UDim2.new(1, 0, 0, 58)
    row.BackgroundTransparency = 1
    row.LayoutOrder         = order
    row.Parent              = mainFrame

    -- label showing name: value
    local lbl = Instance.new("TextLabel")
    lbl.Name                   = "Label"
    lbl.Size                   = UDim2.new(1, -36, 0, 20)
    lbl.Position               = UDim2.new(0, 18, 0, 4)
    lbl.BackgroundTransparency = 1
    lbl.Text                   = name .. ": " .. default
    lbl.TextColor3             = C.textDim
    lbl.TextSize               = 13
    lbl.Font                   = Enum.Font.GothamMedium
    lbl.TextXAlignment         = Enum.TextXAlignment.Left
    lbl.Parent                 = row

    -- track background
    local track = Instance.new("Frame")
    track.Name             = "Track"
    track.Size             = UDim2.new(1, -36, 0, 8)
    track.Position         = UDim2.new(0, 18, 0, 32)
    track.BackgroundColor3 = C.sliderTrack
    track.BorderSizePixel  = 0
    track.Parent            = row

    local trackCnr = Instance.new("UICorner")
    trackCnr.CornerRadius = UDim.new(0, 4)
    trackCnr.Parent       = track

    -- fill (colored portion from left)
    local initPct = math.clamp((default - min) / (max - min), 0, 1)

    local fill = Instance.new("Frame")
    fill.Name             = "Fill"
    fill.Size             = UDim2.new(initPct, 0, 1, 0)
    fill.BackgroundColor3 = C.accent
    fill.BorderSizePixel  = 0
    fill.Parent            = track

    local fillCnr = Instance.new("UICorner")
    fillCnr.CornerRadius = UDim.new(0, 4)
    fillCnr.Parent       = fill

    -- thumb (draggable circle)
    local thumb = Instance.new("Frame")
    thumb.Name             = "Thumb"
    thumb.Size             = UDim2.new(0, 18, 0, 18)
    thumb.Position         = UDim2.new(initPct, -9, 0.5, -9)
    thumb.BackgroundColor3 = C.knob
    thumb.BorderSizePixel  = 0
    thumb.ZIndex           = 3
    thumb.Parent            = track

    local thumbCnr = Instance.new("UICorner")
    thumbCnr.CornerRadius = UDim.new(1, 0)
    thumbCnr.Parent       = thumb

    local thumbStroke = Instance.new("UIStroke")
    thumbStroke.Color     = C.accent
    thumbStroke.Thickness = 2
    thumbStroke.Parent    = thumb

    -- slider data object (used by global InputChanged)
    local sliderData = {
        track    = track,
        fill     = fill,
        thumb    = thumb,
        min      = min,
        max      = max,
        value    = default,
        callback = callback,
        label    = lbl,
        name     = name,
    }

    -- begin slide on touch/click
    local function beginSlide(input)
        activeSlider = sliderData

        -- immediately update to touch position
        local trackX = track.AbsolutePosition.X
        local trackW = track.AbsoluteSize.X
        local touchX = input.Position.X
        local pct    = math.clamp((touchX - trackX) / trackW, 0, 1)
        local val    = math.floor(min + pct * (max - min))

        fill.Size      = UDim2.new(pct, 0, 1, 0)
        thumb.Position = UDim2.new(pct, -9, 0.5, -9)
        lbl.Text       = name .. ": " .. val
        sliderData.value = val

        if callback then callback(val) end
    end

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
        or input.UserInputType == Enum.UserInputType.MouseButton1 then
            beginSlide(input)
        end
    end)

    thumb.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
        or input.UserInputType == Enum.UserInputType.MouseButton1 then
            beginSlide(input)
        end
    end)

    return sliderData
end

--// =============================================
--// [15] UI COMPONENT — DIVIDER LINE
--// =============================================
local function createDivider(order)
    local container = Instance.new("Frame")
    container.Size                = UDim2.new(1, 0, 0, 12)
    container.BackgroundTransparency = 1
    container.LayoutOrder         = order
    container.Parent              = mainFrame

    local line = Instance.new("Frame")
    line.Size             = UDim2.new(1, -36, 0, 1)
    line.Position         = UDim2.new(0, 18, 0.5, 0)
    line.BackgroundColor3 = C.surfaceHover
    line.BorderSizePixel  = 0
    line.Parent            = container

    return container
end

--// =============================================
--// [16] UI COMPONENT — STATUS LABEL
--// =============================================
local function createStatusLabel(text, color, order)
    local row = Instance.new("Frame")
    row.Size                = UDim2.new(1, 0, 0, 28)
    row.BackgroundTransparency = 1
    row.LayoutOrder         = order
    row.Parent              = mainFrame

    local lbl = Instance.new("TextLabel")
    lbl.Size                   = UDim2.new(1, -36, 1, 0)
    lbl.Position               = UDim2.new(0, 18, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text                   = text
    lbl.TextColor3             = color
    lbl.TextSize               = 12
    lbl.Font                   = Enum.Font.GothamMedium
    lbl.TextXAlignment         = Enum.TextXAlignment.Left
    lbl.Parent                 = row

    return lbl
end

--// =============================================
--// [17] BUILD ALL UI ELEMENTS
--// =============================================

-- status: camera controller found?
if CameraController then
    createStatusLabel("✓ CameraController found", Color3.fromRGB(80, 220, 100), 1)
else
    createStatusLabel("✗ CameraController not found", C.warning, 1)
end

createDivider(2)

-- Toggle: Aimbot on/off
createToggle("Aimbot", false, 3, function(v)
    Settings.Enabled = v
end)

-- Toggle: Aim At Head
createToggle("Aim At Head", true, 4, function(v)
    Settings.AimHead = v
end)

-- Toggle: Show FOV Circle
createToggle("Show FOV", false, 5, function(v)
    Settings.ShowFOV = v
end)

createDivider(6)

-- Slider: FOV Radius (10 - 500, default 150)
createSlider("FOV Radius", 10, 500, 150, 7, function(v)
    Settings.FOVRadius = v
end)

-- Slider: Smoothness (1 - 100, default 15)
createSlider("Smoothness", 1, 100, 15, 8, function(v)
    Settings.Smoothness = v
end)

--// =============================================
--// [18] CLOSE BUTTON + CLEANUP
--// =============================================

local function fullCleanup()
    pcall(function() renderConnection:Disconnect() end)
    pcall(function()
        if fovCircle then
            fovCircle.Visible = false
            fovCircle:Remove()
            fovCircle = nil
        end
    end)
    pcall(function() screenGui:Destroy() end)
    getgenv().RivalsAimbotCleanup = nil
end

closeBtn.MouseButton1Click:Connect(fullCleanup)

-- store cleanup globally so re-execution cleans up previous
getgenv().RivalsAimbotCleanup = fullCleanup
