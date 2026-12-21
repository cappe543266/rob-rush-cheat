--[[
  Rob Low — Aimbot + ESP + Spinbot + Tung Tung Skin + Kill Sound + Sky + Silent Aim + Anti Recoil
  UI 2.0: animated menu, sidebar, toasts, watermark, rebindable keys, themes, JSON config
  Spinbot keeps your velocity so you don't get stuck
  Right Shift = menu (rebindable) | HOLD RMB = aim | Y = next sky (rebindable)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")
local InsertService = game:GetService("InsertService")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer

-- a second execution first tears the previous one down (connections, drawings, render steps, gui, skin, sky).
-- one table on purpose: the file is close to Lua's 200-locals cap
print("[RobLow] build 2.8-carchams starting")
local RL = {
    conns = {},
    env = (type(getgenv) == "function" and getgenv()) or shared,
    -- car chams state; the logic lives near the end of the file
    car = {
        color = Color3.fromRGB(150, 120, 255),
        seats = {},                                -- [Seat/VehicleSeat] = true
        of = setmetatable({}, { __mode = "k" }),   -- [seat] = vehicle Model, or false when it is not a vehicle
        hl = {},                                   -- [vehicle Model] = Highlight
    },
}
function RL.track(c)
    RL.conns[#RL.conns + 1] = c
    return c
end
if RL.env.RobLowUnload then
    local okU, errU = pcall(RL.env.RobLowUnload)
    print("[RobLow] previous run unloaded: " .. tostring(okU) .. (okU and "" or (" (" .. tostring(errU) .. ")")))
end

local cfg = {
    Aimbot = false,
    ESP = false,
    ESP_Box = false,
    ESP_Name = false,
    ESP_Dist = false,
    ESP_Skel = false,
    Spinbot = false,
    TungTung = false,      -- a skin is worn; set by the skin changer, not a menu switch anymore
    SkinIndex = 1,         -- entry in SKINX.list (1 = original skin, 3 = Tung Tung Sahur)
    KillSound = false,
    CustomSky = false,
    SilentAim = false,
    SilentShowFOV = false,
    SilentVisible = false, -- require a clear line from camera to target
    SilentFOV = 120,       -- pixels around the cursor, uncalibrated
    SilentChance = 100,    -- percent of reads/casts that get redirected
    AntiRecoil = false,    -- camera counter-rotation while LMB is held and the mouse is still
    RecoilV = 100,         -- percent of the vertical kick that gets cancelled
    RecoilH = 100,         -- percent of the horizontal kick that gets cancelled
    ZeroValues = false,     -- also zero recoil NumberValues and attributes on the equipped tool
    FovChanger = false,    -- force the camera's FieldOfView to Fov every frame
    Fov = 90,              -- degrees, 30-120 (Roblox's own default is 70)
    CarChams = false,      -- glowing see-through highlight on nearby vehicles
    CarFill = 55,          -- percent fill opacity
    CarRange = 1500,       -- studs
    CarPulse = false,      -- slow fill breathing
    CarMine = false,       -- also highlight the vehicle you are sitting in
    SpinSpeed = 18,
    AimAngle = 18,
    TargetVehicles = false, -- aimbot and silent aim also pick players who are seated in a vehicle
    MaxDist = 3000,
    ESP_Max = 2500,
    SkelMax = 350,
    ESP_Fill = false,
    ESP_FillAlpha = 18,    -- percent opacity of the box fill
    ESP_BoxStyle = 1,      -- 1 corners, 2 full
    ESP_Health = false,
    ESP_Weapon = false,
    ESP_Head = false,
    ESP_Tracers = false,
    ESP_TracerOrigin = 1,  -- 1 bottom, 2 center, 3 mouse
    ESP_Arrows = false,
    ESP_ArrowRadius = 220, -- px from screen center
    ESP_Chams = false,
    ESP_ChamsOpacity = 40, -- percent fill
    ESP_Fade = false,
    ESP_ColorMode = 1,     -- 1 static, 2 rainbow, 3 health, 4 team, 5 visibility
}

local holding = false
local locked = nil
local drawings = {}
local spinAngle = 0

local BOX_COLOR = Color3.fromRGB(180, 80, 255)
local SKEL_COLOR = Color3.fromRGB(0, 220, 255)
local NAME_COLOR = Color3.fromRGB(255, 255, 255)
local DIST_COLOR = Color3.fromRGB(200, 200, 200)
local SELF_SKEL_COLOR = Color3.fromRGB(255, 180, 50)

local SWATCHES = {
    Color3.fromRGB(80, 139, 252),
    Color3.fromRGB(180, 80, 255),
    Color3.fromRGB(74, 134, 232),
    Color3.fromRGB(0, 220, 255),
    Color3.fromRGB(80, 220, 120),
    Color3.fromRGB(255, 70, 70),
    Color3.fromRGB(255, 180, 50),
    Color3.fromRGB(255, 255, 255),
}

local function nextSwatch(cur)
    for i, c in ipairs(SWATCHES) do
        if c == cur then return SWATCHES[i % #SWATCHES + 1] end
    end
    return SWATCHES[1]
end

local BONES = {
    {"Head", "UpperTorso"},
    {"UpperTorso", "LowerTorso"},
    {"UpperTorso", "LeftUpperArm"},
    {"LeftUpperArm", "LeftHand"},
    {"UpperTorso", "RightUpperArm"},
    {"RightUpperArm", "RightHand"},
    {"LowerTorso", "LeftUpperLeg"},
    {"LeftUpperLeg", "LeftFoot"},
    {"LowerTorso", "RightUpperLeg"},
    {"RightUpperLeg", "RightFoot"},
}

local COL = {
    bg          = Color3.fromRGB(12, 15, 23),
    header      = Color3.fromRGB(14, 17, 26),
    sidebar     = Color3.fromRGB(10, 12, 19),
    card        = Color3.fromRGB(17, 21, 32),
    cardHi      = Color3.fromRGB(25, 30, 44),
    field       = Color3.fromRGB(12, 15, 23),
    border      = Color3.fromRGB(32, 37, 52),
    accent      = Color3.fromRGB(80, 139, 252),   -- sampled from the RL logo (75th pct value of opaque pixels)
    text        = Color3.fromRGB(236, 238, 244),
    dim         = Color3.fromRGB(142, 148, 166),
    switchOff   = Color3.fromRGB(38, 43, 58),
    knobOff     = Color3.fromRGB(98, 104, 122),
    ok          = Color3.fromRGB(80, 220, 120),
    bad         = Color3.fromRGB(255, 80, 90),
    warn        = Color3.fromRGB(255, 180, 50),
}

local function cam()
    return workspace.CurrentCamera
end

local function nd(t)
    local ok, o = pcall(Drawing.new, t)
    return ok and o or nil
end

local function alive(plr)
    local c = plr.Character
    if not c then return false end
    local h = c:FindFirstChildOfClass("Humanoid")
    local r = c:FindFirstChild("HumanoidRootPart")
    return h and r and h.Health > 0
end

local function isInVehicle(plr)
    local char = plr.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return false end
    return hum.Sit or hum.SeatPart ~= nil
end

-- alive, and seated players only count when TargetVehicles is on
local function targetable(plr)
    return alive(plr) and (cfg.TargetVehicles or not isInVehicle(plr))
end

local function angleTo(part)
    local c = cam()
    if not c or not part then return 999 end
    local offset = part.Position - c.CFrame.Position
    if offset.Magnitude < 0.5 then return 999 end
    return math.deg(math.acos(math.clamp(c.CFrame.LookVector:Dot(offset.Unit), -1, 1)))
end

local function w2s(p)
    local c = cam()
    if not c then return Vector2.zero, false end
    local v, on = c:WorldToViewportPoint(p)
    return Vector2.new(v.X, v.Y), on and v.Z > 0
end

-- ===================== FIXED SPINBOT =====================
local function doSpin(dt)
    if not cfg.Spinbot then return end
    if isInVehicle(LocalPlayer) then return end

    local char = LocalPlayer.Character
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local vel = root.AssemblyLinearVelocity
    local pos = root.Position

    spinAngle = spinAngle + (cfg.SpinSpeed * dt * 60)
    if spinAngle >= 360 then spinAngle = spinAngle - 360 end

    root.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(spinAngle), 0)
    root.AssemblyLinearVelocity = vel
end

-- ===================== SKIN CHANGER (client-side) =====================
-- the window lists SKINX.list. height / yaw / dy are per-skin fit values, all uncalibrated.
-- one table on purpose: Lua and Luau both cap a function at 200 live locals and this file is close to it
local SKINX = {
    list = {
        { name = "Original Skin", id = 0 },
        -- [asset id | source: Olivia's store link, Hello-Neighbor | not yet confirmed loading in this file]
        { name = "Hello Neighbor", id = 116569201826035, height = 5.5, yaw = 0, dy = 0, tag = Color3.fromRGB(255, 150, 50) },
        -- [asset id | source: Olivia's store link, Tung-Tung-Tung-Sahur | not yet confirmed loading in this file]
        { name = "Tung Tung Sahur", id = 138151705692565, height = 5.5, yaw = 0, dy = 0, tag = Color3.fromRGB(80, 220, 120) },
        -- [asset id | source: Olivia's store link, 67-Brainrot-working | not yet confirmed loading in this file]
        { name = "67 Brainrot", id = 112586636995159, height = 5.5, yaw = 0, dy = 0, tag = Color3.fromRGB(180, 80, 255) },
    },
    cache = {},   -- [asset id] = cleaned model template, so switching skins does not reload the asset
    token = 0,
}

local TUNG = {
    -- [asset id | source: Olivia's store link, Tung-Tung-Tung-Sahur | not yet confirmed loading in this file]
    ModelAssetId = 138151705692565,
    MeshId       = "",     -- alt route, "rbxassetid://..." for a single mesh
    TextureId    = "",     -- optional texture for MeshId
    TargetHeight = 5.5,    -- studs, auto-fit; 0 = use Scale instead. uncalibrated
    Scale        = 1.0,    -- only used when TargetHeight = 0
    YawOffset    = 0,      -- degrees; 180 if it faces backwards. uncalibrated
    Offset       = CFrame.new(0, 0, 0), -- extra nudge in root space
}

local TUNG_NAME = "TungSkin"
local tungSkin = nil
local tungRel = nil
local tungPin = nil
local hiddenOriginals = {}

local function tlog(msg)
    print("[TungTung] " .. msg)
end

local function tungLoadAsset(id)
    local ok, objs = pcall(function()
        return game:GetObjects("rbxassetid://" .. string.format("%.0f", id))
    end)
    if ok and objs and #objs > 0 then
        tlog("GetObjects ok, " .. #objs .. " object(s), first is " .. objs[1].ClassName)
        return objs
    end
    tlog("GetObjects failed (" .. tostring(objs) .. "), trying InsertService:LoadAsset")

    local ok2, res = pcall(function()
        return InsertService:LoadAsset(id)
    end)
    if ok2 and res then
        tlog("LoadAsset ok, got " .. res.ClassName)
        return { res }
    end
    warn("[TungTung] both loaders failed for " .. id .. ": " .. tostring(res))
    return nil
end

local function tungBuild()
    local model = Instance.new("Model")
    model.Name = TUNG_NAME

    local id = tonumber(TUNG.ModelAssetId) or 0
    if id ~= 0 and SKINX.cache[id] then
        model:Destroy()
        return SKINX.cache[id]:Clone()
    end
    if id ~= 0 then
        local objs = tungLoadAsset(id)
        if not objs then
            model:Destroy()
            return nil
        end
        for _, o in ipairs(objs) do
            if o:IsA("Model") or o:IsA("Folder") then
                for _, c in ipairs(o:GetChildren()) do c.Parent = model end
                o:Destroy()
            else
                o.Parent = model
            end
        end
    elseif TUNG.MeshId ~= "" then
        local p = Instance.new("Part")
        p.Size = Vector3.new(2, 5, 2)
        local m = Instance.new("SpecialMesh")
        m.MeshType = Enum.MeshType.FileMesh
        m.MeshId = TUNG.MeshId
        m.TextureId = TUNG.TextureId
        m.Parent = p
        p.Parent = model
    else
        warn("[TungTung] no ModelAssetId or MeshId set, skin disabled")
        model:Destroy()
        return nil
    end

    local kill = {}
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("Humanoid") or d:IsA("BaseScript") or d:IsA("JointInstance")
            or d:IsA("WeldConstraint") or d:IsA("Weld") then
            kill[#kill + 1] = d
        end
    end
    for _, d in ipairs(kill) do pcall(function() d:Destroy() end) end

    if id ~= 0 then SKINX.cache[id] = model:Clone() end
    return model
end

local function tungRemove()
    if tungPin then
        tungPin:Disconnect()
        tungPin = nil
    end
    tungRel = nil
    if tungSkin then
        pcall(function() tungSkin:Destroy() end)
        tungSkin = nil
    end
    local char = LocalPlayer.Character
    if char then
        for _, c in ipairs(char:GetChildren()) do
            if c.Name == TUNG_NAME then pcall(function() c:Destroy() end) end
        end
    end
    for inst, tr in pairs(hiddenOriginals) do
        pcall(function()
            if inst and inst.Parent then inst.Transparency = tr end
        end)
    end
    hiddenOriginals = {}
end

local function tungApply()
    tungRemove()
    if not cfg.TungTung then return end

    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then
        warn("[TungTung] no character / HumanoidRootPart yet")
        return
    end

    local model = tungBuild()
    if not model then return end

    local parts = {}
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("BasePart") then parts[#parts + 1] = d end
    end
    if #parts == 0 then
        warn("[TungTung] loaded asset has no BaseParts, skin disabled")
        pcall(function() model:Destroy() end)
        return
    end
    tlog("built skin with " .. #parts .. " part(s)")

    for _, p in ipairs(parts) do
        p.Anchored = true
        p.CanCollide = false
        p.CanQuery = false
        p.CanTouch = false
        p.Massless = true
        p.Transparency = math.min(p.Transparency, 0.99)
    end

    local rot = root.CFrame.Rotation * CFrame.Angles(0, math.rad(TUNG.YawOffset), 0)
    model.Parent = char
    model:PivotTo(CFrame.new(root.Position) * rot)

    local _, size0 = model:GetBoundingBox()
    local factor = TUNG.Scale
    if TUNG.TargetHeight > 0 and size0.Y > 0.01 then
        factor = TUNG.TargetHeight / size0.Y
    end
    local okScale = pcall(function() model:ScaleTo(model:GetScale() * factor) end)
    if not okScale then warn("[TungTung] ScaleTo unsupported here, skin keeps native size") end

    local bcf, bsize = model:GetBoundingBox()
    local hum = char:FindFirstChildOfClass("Humanoid")
    local feetY = root.Position.Y - root.Size.Y / 2 - (hum and hum.HipHeight or 0)
    local want = Vector3.new(root.Position.X, feetY + bsize.Y / 2, root.Position.Z)
    model:PivotTo(model:GetPivot() + (want - bcf.Position))
    model:PivotTo(model:GetPivot() * TUNG.Offset)

    tungRel = root.CFrame:ToObjectSpace(model:GetPivot())
    tungSkin = model
    tlog("placed, bbox size " .. tostring(bsize))

    tungPin = RL.track(RunService.RenderStepped:Connect(function()
        local c = LocalPlayer.Character
        local r = c and c:FindFirstChild("HumanoidRootPart")
        if r and tungSkin and tungSkin.Parent and tungRel then
            tungSkin:PivotTo(r.CFrame * tungRel)
        end
    end))
end

-- re-asserted every frame: the game and late-loading accessories undo a one-shot hide
local function tungHide()
    local char = LocalPlayer.Character
    if not (cfg.TungTung and tungSkin and tungSkin.Parent and char) then return end
    for _, d in ipairs(char:GetDescendants()) do
        if (d:IsA("BasePart") or d:IsA("Decal")) and not d:IsDescendantOf(tungSkin)
            and not d:FindFirstAncestorOfClass("Tool") then
            if hiddenOriginals[d] == nil then hiddenOriginals[d] = d.Transparency end
            if d.Transparency ~= 1 then d.Transparency = 1 end
        end
    end
end
RL.track(RunService.RenderStepped:Connect(tungHide))

RL.track(LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.5)
    tungApply()
end))
if LocalPlayer.Character then task.spawn(tungApply) end

function SKINX.select(i)
    local e = SKINX.list[i]
    if not e then
        i = 1
        e = SKINX.list[1]
    end
    cfg.SkinIndex = i
    if e.id == 0 then
        cfg.TungTung = false
        tungRemove()
    else
        cfg.TungTung = true
        TUNG.ModelAssetId = e.id
        TUNG.TargetHeight = e.height
        TUNG.YawOffset = e.yaw
        TUNG.Offset = CFrame.new(0, e.dy, 0)
        tungApply()
    end
    if SKINX.after then SKINX.after(e) end  -- the ui hooks in here once it exists
end

-- debounced re-place after the Adjust sliders move
function SKINX.reapply()
    SKINX.token = SKINX.token + 1
    local t = SKINX.token
    task.delay(0.2, function()
        if t == SKINX.token and cfg.TungTung then tungApply() end
    end)
end

-- ===================== KILL SOUND =====================
local KILL = {
    -- [asset id | source: Olivia's store link, Good-Boy | not yet confirmed loading in this file]
    SoundId   = 125692686351454,
    Volume    = 1.0,
    AimGrace  = 1.5,   -- seconds: a death counts as yours if aim was locked on that player this recently
    Cooldown  = 0.15,  -- seconds between plays
}

local killSound = nil
local lastLockPlr = nil
local lastLockTime = 0
local lastKillPlay = 0

local function klog(msg)
    print("[KillSound] " .. msg)
end

local function killPreload(snd)
    pcall(function() ContentProvider:PreloadAsync({ snd }) end)
    return snd.TimeLength > 0
end

local function killInit()
    local id = tonumber(KILL.SoundId) or 0
    if id == 0 then
        warn("[KillSound] no SoundId set, kill sound disabled")
        return
    end

    local s = Instance.new("Sound")
    s.Name = "RobLowKill"
    s.Volume = KILL.Volume
    s.SoundId = "rbxassetid://" .. string.format("%.0f", id)
    s.Parent = SoundService

    if killPreload(s) then
        killSound = s
        klog("loaded as audio asset, length " .. tostring(s.TimeLength) .. "s")
        return
    end

    local ok, objs = pcall(function()
        return game:GetObjects("rbxassetid://" .. string.format("%.0f", id))
    end)
    if ok and objs then
        for _, o in ipairs(objs) do
            local inner = o:IsA("Sound") and o or o:FindFirstChildWhichIsA("Sound", true)
            if inner and inner.SoundId ~= "" then
                s.SoundId = inner.SoundId
                if killPreload(s) then
                    killSound = s
                    klog("loaded from inside model, length " .. tostring(s.TimeLength) .. "s")
                    return
                end
            end
        end
    end

    warn("[KillSound] asset " .. id .. " did not load as audio, kill sound disabled")
    pcall(function() s:Destroy() end)
end
task.spawn(killInit)

local function killPlay()
    if not killSound then return end
    local now = os.clock()
    if now - lastKillPlay < KILL.Cooldown then return end
    lastKillPlay = now
    killSound.TimePosition = 0
    killSound:Play()
end

local function killWatch(plr)
    if plr == LocalPlayer then return end
    local function hook(char)
        local hum = char:WaitForChild("Humanoid", 5)
        if not hum then return end
        RL.track(hum.Died:Connect(function()
            if not cfg.KillSound then return end
            local tag = hum:FindFirstChild("creator")
            local byTag = tag ~= nil and tag.Value == LocalPlayer
            local byAim = lastLockPlr == plr and (os.clock() - lastLockTime) <= KILL.AimGrace
            if byTag or byAim then killPlay() end
        end))
    end
    if plr.Character then task.spawn(hook, plr.Character) end
    RL.track(plr.CharacterAdded:Connect(hook))
end

for _, p in ipairs(Players:GetPlayers()) do killWatch(p) end
RL.track(Players.PlayerAdded:Connect(killWatch))

-- ===================== SKY CHANGER (client-side) =====================
local SKY = {
    List = {
        -- [asset id | source: Olivia's store link, Anime-sky | not yet confirmed loading in this file]
        { name = "Anime sky", id = 13107361022 },
        -- [asset id | source: Olivia's store link, Galaxy-Nebula-Space-Sky | not yet confirmed loading in this file]
        { name = "Galaxy Nebula", id = 18618101697 },
        -- [asset id | source: Olivia's store link, CakeUp-Night-Sky-Galaxy-Planets | not yet confirmed loading in this file]
        { name = "CakeUp Night Galaxy", id = 15983996673 },
        -- add more as { name = "...", id = 123 },
    },
    CycleKey = Enum.KeyCode.Y,
    Recheck  = 1.0,   -- seconds between guard passes against the game swapping skies back
}

local SKY_NAME = "RobLowSky"
local skyIndex = 1
local skyInst = nil
local skyTemplates = {}   -- [id] = Sky, cached so cycling doesn't reload
local skyStash = {}       -- [Sky] = true, the game's own skies we took out of Lighting
local skyLastCheck = 0
local skyNameLabel = nil  -- set by the UI once it exists

local function slog(msg)
    print("[Sky] " .. msg)
end

local function skyFindIn(objs)
    for _, o in ipairs(objs) do
        if o:IsA("Sky") then return o end
        local inner = o:FindFirstChildWhichIsA("Sky", true)
        if inner then return inner end
    end
    return nil
end

local function skyTemplate(entry)
    if skyTemplates[entry.id] then return skyTemplates[entry.id] end

    local objs = nil
    local ok, res = pcall(function()
        return game:GetObjects("rbxassetid://" .. string.format("%.0f", entry.id))
    end)
    if ok and res and #res > 0 then
        objs = res
        slog("GetObjects ok for " .. entry.name .. ", first is " .. res[1].ClassName)
    else
        slog("GetObjects failed (" .. tostring(res) .. "), trying InsertService:LoadAsset")
        local ok2, res2 = pcall(function()
            return InsertService:LoadAsset(entry.id)
        end)
        if ok2 and res2 then
            objs = { res2 }
            slog("LoadAsset ok for " .. entry.name)
        end
    end

    if not objs then
        warn("[Sky] both loaders failed for " .. entry.name .. " (" .. entry.id .. ")")
        return nil
    end

    local found = skyFindIn(objs)
    if not found then
        warn("[Sky] " .. entry.name .. " (" .. entry.id .. ") loaded but holds no Sky object, sky disabled")
        for _, o in ipairs(objs) do pcall(function() o:Destroy() end) end
        return nil
    end

    local tpl = found:Clone()
    tpl.Name = SKY_NAME
    for _, o in ipairs(objs) do pcall(function() o:Destroy() end) end
    skyTemplates[entry.id] = tpl
    return tpl
end

local function skyStashOthers()
    for _, c in ipairs(Lighting:GetChildren()) do
        if c:IsA("Sky") and c ~= skyInst then
            skyStash[c] = true
            pcall(function() c.Parent = nil end)
        end
    end
end

local function skyRestore()
    for s in pairs(skyStash) do
        pcall(function() s.Parent = Lighting end)
    end
    skyStash = {}
end

local function skyRemoveOurs()
    if skyInst then
        pcall(function() skyInst:Destroy() end)
        skyInst = nil
    end
    for _, c in ipairs(Lighting:GetChildren()) do
        if c.Name == SKY_NAME then pcall(function() c:Destroy() end) end
    end
end

local function skyApply()
    skyRemoveOurs()
    if not cfg.CustomSky then
        skyRestore()
        return
    end

    local entry = SKY.List[skyIndex]
    if not entry then
        warn("[Sky] sky list is empty, sky disabled")
        return
    end

    if skyNameLabel then
        skyNameLabel.Text = entry.name .. "  (" .. skyIndex .. "/" .. #SKY.List .. ")"
    end

    local tpl = skyTemplate(entry)
    if not tpl then
        skyRestore()
        return
    end

    local inst = tpl:Clone()
    inst.Name = SKY_NAME
    skyInst = inst
    skyStashOthers()
    inst.Parent = Lighting
    slog("applied " .. entry.name .. " (" .. skyIndex .. "/" .. #SKY.List .. ")")
end

local function skyStep(dir)
    if #SKY.List == 0 then return end
    skyIndex = (skyIndex - 1 + dir) % #SKY.List + 1
    cfg.CustomSky = true
    skyApply()
end

local function skyCycle()
    skyStep(1)
end

-- the game re-adding or removing skies undoes a one-shot swap
local function skyGuard()
    if not cfg.CustomSky then return end
    if skyInst and skyInst.Parent ~= Lighting then
        local ok = pcall(function() skyInst.Parent = Lighting end)
        if not ok then
            skyApply()
            return
        end
    end
    if skyInst then skyStashOthers() end
end

RL.track(Lighting.ChildAdded:Connect(function(c)
    if not cfg.CustomSky then return end
    if skyInst and c:IsA("Sky") and c ~= skyInst then
        task.defer(skyGuard)
    end
end))

RL.track(RunService.Heartbeat:Connect(function()
    local now = os.clock()
    if now - skyLastCheck < SKY.Recheck then return end
    skyLastCheck = now
    skyGuard()
end))

task.spawn(skyApply)

-- ===================== SILENT AIM =====================
-- redirects what the game reads instead of moving the camera.
-- hookmetamethod is detectable by a game's own anti-cheat, the account risk is yours.
local SILENT = {
    Parts = { "Head", "HumanoidRootPart", "UpperTorso" },
    HookCameraRays = true,   -- also redirect Camera:ViewportPointToRay / ScreenPointToRay
}

local silentPartIdx = 1
local silentHooked = false
local sTargetPos = nil       -- read by the hooks, written once per frame
local sTargetPart = nil
local sCam = nil
local silentSeen = {}
local silentMouse = LocalPlayer:GetMouse()

local silentParams = RaycastParams.new()
silentParams.FilterType = Enum.RaycastFilterType.Exclude

local fovCircle = nd("Circle")
if fovCircle then
    fovCircle.Thickness = 1.5
    fovCircle.NumSides = 64
    fovCircle.Filled = false
    fovCircle.Color = COL.accent
    fovCircle.Visible = false
end

local function alog(msg)
    print("[SilentAim] " .. msg)
end

-- one console line per redirect path, so you can see which one the game uses
local function silentNote(path)
    if silentSeen[path] then return end
    silentSeen[path] = true
    alog("first redirect via " .. path)
end

local function silentRoll()
    return cfg.SilentChance >= 100 or math.random(1, 100) <= cfg.SilentChance
end

local function silentVisible(c, ch, pos)
    local origin = c.CFrame.Position
    local filter = { LocalPlayer.Character }
    if cfg.TargetVehicles then
        local hum = ch:FindFirstChildOfClass("Humanoid")
        local seat = hum and hum.SeatPart
        local car = seat and seat:FindFirstAncestorOfClass("Model")
        if car and car ~= ch then filter[#filter + 1] = car end
    end
    silentParams.FilterDescendantsInstances = filter
    local res = workspace:Raycast(origin, pos - origin, silentParams)
    return res == nil or res.Instance:IsDescendantOf(ch)
end

-- closest enemy to the cursor, inside the FOV circle
local function silentPick(c)
    if not cfg.SilentAim or not silentHooked or not c then return nil, nil end
    local me = LocalPlayer.Character
    local myRoot = me and me:FindFirstChild("HumanoidRootPart")
    local mouse = UserInputService:GetMouseLocation()
    local wanted = SILENT.Parts[silentPartIdx]

    local bestPart, bestPos, bestD = nil, nil, cfg.SilentFOV
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and targetable(plr) then
            local ch = plr.Character
            local part = ch:FindFirstChild(wanted) or ch:FindFirstChild("HumanoidRootPart")
            if part then
                local pos = part.Position
                if not myRoot or (pos - myRoot.Position).Magnitude <= cfg.MaxDist then
                    local sp, on = w2s(pos)
                    if on then
                        local d = (sp - mouse).Magnitude
                        if d < bestD and (not cfg.SilentVisible or silentVisible(c, ch, pos)) then
                            bestD = d
                            bestPart = part
                            bestPos = pos
                        end
                    end
                end
            end
        end
    end
    return bestPart, bestPos
end

local function silentInstall()
    if not (type(hookmetamethod) == "function"
        and type(getnamecallmethod) == "function"
        and type(checkcaller) == "function") then
        warn("[SilentAim] executor lacks hookmetamethod/getnamecallmethod/checkcaller, silent aim disabled")
        return
    end
    local ncc = (type(newcclosure) == "function") and newcclosure or function(f) return f end

    local oldIndex, oldNamecall
    local ok, err = pcall(function()
        oldIndex = hookmetamethod(game, "__index", ncc(function(self, key)
            if (key == "Hit" or key == "Target") and sTargetPos and self == silentMouse
                and not checkcaller() and silentRoll() then
                silentNote("Mouse." .. key)
                if key == "Hit" then return CFrame.new(sTargetPos) end
                return sTargetPart
            end
            return oldIndex(self, key)
        end))

        oldNamecall = hookmetamethod(game, "__namecall", ncc(function(self, ...)
            local pos = sTargetPos
            if pos and not checkcaller() then
                local method = getnamecallmethod()
                if self == workspace then
                    if method == "Raycast" then
                        local origin, dir, params = ...
                        if typeof(origin) == "Vector3" and typeof(dir) == "Vector3"
                            and dir.Magnitude > 0 and silentRoll() then
                            local toTarget = pos - origin
                            if toTarget.Magnitude > 0 then
                                silentNote("Raycast")
                                if type(setnamecallmethod) == "function" then setnamecallmethod(method) end
                                return oldNamecall(self, origin, toTarget.Unit * dir.Magnitude, params)
                            end
                        end
                    elseif method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList"
                        or method == "FindPartOnRayWithWhitelist" then
                        local ray, a2, a3, a4 = ...
                        if typeof(ray) == "Ray" and ray.Direction.Magnitude > 0 and silentRoll() then
                            local toTarget = pos - ray.Origin
                            if toTarget.Magnitude > 0 then
                                silentNote(method)
                                if type(setnamecallmethod) == "function" then setnamecallmethod(method) end
                                return oldNamecall(self,
                                    Ray.new(ray.Origin, toTarget.Unit * ray.Direction.Magnitude), a2, a3, a4)
                            end
                        end
                    end
                elseif SILENT.HookCameraRays and self == sCam
                    and (method == "ViewportPointToRay" or method == "ScreenPointToRay") then
                    local camPos = sCam.CFrame.Position
                    local toTarget = pos - camPos
                    if toTarget.Magnitude > 0 and silentRoll() then
                        silentNote(method)
                        return Ray.new(camPos, toTarget.Unit)
                    end
                end
            end
            return oldNamecall(self, ...)
        end))
    end)

    if ok then
        silentHooked = true
        alog("hooks installed (__index, __namecall)")
    else
        warn("[SilentAim] hook install failed: " .. tostring(err))
    end
end
silentInstall()

RL.track(RunService.RenderStepped:Connect(function()
    local c = cam()
    sCam = c
    local part, pos = silentPick(c)
    sTargetPart = part
    sTargetPos = pos

    if fovCircle then
        if cfg.SilentAim and silentHooked and cfg.SilentShowFOV then
            fovCircle.Position = UserInputService:GetMouseLocation()
            fovCircle.Radius = cfg.SilentFOV
            fovCircle.Visible = true
        else
            fovCircle.Visible = false
        end
    end
end))

-- ===================== ANTI RECOIL + RECOIL VALUES =====================
-- both routes live in a do-block: only weaponRefresh and weaponCount leave it (200-locals cap)
local weaponRefresh, weaponCount

do
    -- camera route: while LMB is held and the mouse is still, any camera rotation since last frame is not yours,
    -- so it is rotated back. a frame where the mouse moves lets that frame's kick through.
    -- needs a mouse (GetMouseDelta); gamepad and touch fire are not covered.
    local RECOIL = {
        Priority  = 3000,  -- after Enum.RenderPriority.Last (2000), behind the game's own camera scripts. uncalibrated
        IdleDelta = 1.0,   -- pixels of mouse delta that still count as idle. uncalibrated
        MaxStep   = 0.6,   -- radians per frame; bigger jumps are camera cuts, not recoil. uncalibrated
    }
    local arLast = nil

    local function recoilStep()
        local c = cam()
        if not c then
            arLast = nil
            return
        end
        local cur = c.CFrame
        local prev = arLast
        arLast = cur
        if not (cfg.AntiRecoil and prev) then return end
        if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return end
        if UserInputService:GetFocusedTextBox() then return end
        if isInVehicle(LocalPlayer) then return end
        if holding and locked then return end -- the aimbot is steering, that rotation is intentional
        if UserInputService:GetMouseDelta().Magnitude > RECOIL.IdleDelta then return end

        local lp, ly = prev:ToOrientation()
        local cp, cy, cr = cur:ToOrientation()
        local dp = cp - lp
        local dy = (cy - ly + math.pi) % (2 * math.pi) - math.pi
        if math.abs(dp) > RECOIL.MaxStep or math.abs(dy) > RECOIL.MaxStep then return end
        if dp == 0 and dy == 0 then return end

        local np = math.clamp(cp - dp * (cfg.RecoilV / 100), -1.5, 1.5)
        local ny = cy - dy * (cfg.RecoilH / 100)
        local fixed = CFrame.new(cur.Position) * CFrame.fromOrientation(np, ny, cr)
        c.CFrame = fixed
        arLast = fixed
    end
    pcall(function() RunService:UnbindFromRenderStep("RobLowRecoil") end)
    RunService:BindToRenderStep("RobLowRecoil", RECOIL.Priority, recoilStep)

    -- value route: games that keep recoil as NumberValues or attributes on the tool.
    -- the name lists are hypotheses, names differ per game. originals are saved and restored.
    local WEAPON = {
        RecoilWords = { "recoil" },
        ScanEvery   = 0.5,  -- seconds between passes
        MaxScan     = 300,  -- descendants looked at per pass
    }

    local weaponOrig = setmetatable({}, { __mode = "k" })  -- [Instance] = { value = n, attrs = { name = n } }
    local weaponLastScan = 0

    local function nameHas(name, words)
        local l = string.lower(name)
        for _, w in ipairs(words) do
            if string.find(l, w, 1, true) then return true end
        end
        return false
    end

    local function weaponWanted(name)
        return cfg.AntiRecoil and nameHas(name, WEAPON.RecoilWords)
    end

    local function weaponZeroAttrs(inst)
        local ok, attrs = pcall(function() return inst:GetAttributes() end)
        if not ok then return end
        for name, val in pairs(attrs) do
            if type(val) == "number" and val ~= 0 and weaponWanted(name) then
                local rec = weaponOrig[inst]
                if not rec then
                    rec = {}
                    weaponOrig[inst] = rec
                end
                rec.attrs = rec.attrs or {}
                if rec.attrs[name] == nil then rec.attrs[name] = val end
                pcall(function() inst:SetAttribute(name, 0) end)
            end
        end
    end

    local function weaponScan()
        if not cfg.ZeroValues or not cfg.AntiRecoil then return end
        local char = LocalPlayer.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        if not tool then return end

        weaponZeroAttrs(tool)
        local n = 0
        for _, d in ipairs(tool:GetDescendants()) do
            n = n + 1
            if n > WEAPON.MaxScan then break end
            if (d:IsA("NumberValue") or d:IsA("IntValue")) and d.Value ~= 0 and weaponWanted(d.Name) then
                local rec = weaponOrig[d]
                if not rec then
                    rec = {}
                    weaponOrig[d] = rec
                end
                if rec.value == nil then rec.value = d.Value end
                pcall(function() d.Value = 0 end)
            end
            weaponZeroAttrs(d)
        end
    end

    local function weaponRestore()
        for inst, rec in pairs(weaponOrig) do
            pcall(function()
                if rec.value ~= nil then inst.Value = rec.value end
                if rec.attrs then
                    for name, v in pairs(rec.attrs) do inst:SetAttribute(name, v) end
                end
            end)
        end
        weaponOrig = setmetatable({}, { __mode = "k" })
    end

    weaponRefresh = function()
        weaponRestore()
        pcall(weaponScan)
    end

    weaponCount = function()
        local n = 0
        for _ in pairs(weaponOrig) do n = n + 1 end
        return n
    end

    RL.track(RunService.Heartbeat:Connect(function()
        local now = os.clock()
        if now - weaponLastScan < WEAPON.ScanEvery then return end
        weaponLastScan = now
        pcall(weaponScan)
    end))
end

-- ===================== FOV CHANGER =====================
-- sets the camera's FieldOfView in a render step that runs after the game's own camera scripts,
-- so zooms and aim-down-sight FOV get overridden while it is on. the value the camera had before is put back when it is switched off.
do
    local orig = nil
    local function restore()
        local c = cam()
        if orig and c then pcall(function() c.FieldOfView = orig end) end
        orig = nil
    end
    RL.fovRestore = restore
    pcall(function() RunService:UnbindFromRenderStep("RobLowFov") end)
    RunService:BindToRenderStep("RobLowFov", 3001, function()
        local c = cam()
        if not c then return end
        if cfg.FovChanger then
            if orig == nil then orig = c.FieldOfView end
            if c.FieldOfView ~= cfg.Fov then c.FieldOfView = cfg.Fov end
        elseif orig ~= nil then
            restore()
        end
    end)
end

-- ===================== ESP =====================
-- every Drawing is created the first time a feature needs it, so a player costs nothing for what is switched off.
-- helpers live in one table: this file is close to Lua's 200-locals cap
local ESPX = {
    frame  = 0,
    params = RaycastParams.new(),
    tfrom  = Vector2.new(0, 0),
    folder = nil,
    VIS    = Color3.fromRGB(80, 220, 120),
    HID    = Color3.fromRGB(255, 70, 70),
    BLACK  = Color3.new(0, 0, 0),
    WHITE  = Color3.new(1, 1, 1),
    GREY   = Color3.fromRGB(190, 200, 215),
    Z      = { fill = 1, boxol = 2, box = 3, hpbg = 3, hp = 4, arrow = 4 },
    init   = {},
    skKeys = { "sk1", "sk2", "sk3", "sk4", "sk5", "sk6", "sk7", "sk8", "sk9", "sk10" },
    cKeys  = { "c1", "c2", "c3", "c4", "c5", "c6", "c7", "c8" },
}
ESPX.params.FilterType = Enum.RaycastFilterType.Exclude

-- static properties per drawing key, applied once at creation
ESPX.init.fill   = function(o) o.Filled = true; o.Thickness = 1 end
ESPX.init.boxol  = function(o) o.Thickness = 3.5; o.Color = ESPX.BLACK end
ESPX.init.hpbg   = function(o) o.Thickness = 4; o.Color = ESPX.BLACK end
ESPX.init.hp     = function(o) o.Thickness = 2 end
ESPX.init.hptext = function(o) o.Size = 10 end
ESPX.init.name   = function(o) o.Size = 13 end
ESPX.init.dist   = function(o) o.Size = 12; o.Color = DIST_COLOR end
ESPX.init.weapon = function(o) o.Size = 11; o.Color = ESPX.GREY end
ESPX.init.head   = function(o) o.NumSides = 20; o.Thickness = 1.5 end
ESPX.init.tracer = function(o) o.Thickness = 1 end
for i = 1, 8 do
    ESPX.init["c" .. i] = function(o) o.Thickness = 2 end
end

function ESPX.obj(e, key, kind)
    local o = e.o[key]
    if o then return o end
    o = nd(kind)
    if not o then return nil end
    o.Visible = false
    if kind == "Text" then
        o.Center = true
        o.Outline = true
        o.OutlineColor = ESPX.BLACK
        o.Size = 13
        o.Color = ESPX.WHITE
        pcall(function() o.Font = 2 end)
    elseif kind == "Line" then
        o.Thickness = 1.5
    elseif kind == "Square" then
        o.Thickness = 1.5
        o.Filled = false
    elseif kind == "Circle" then
        o.NumSides = 24
        o.Thickness = 1.5
        o.Filled = false
    elseif kind == "Triangle" then
        o.Thickness = 1.5
        o.Filled = true
    end
    local init = ESPX.init[key]
    if init then init(o) end
    pcall(function() o.ZIndex = ESPX.Z[key] or 5 end)
    e.o[key] = o
    return o
end

-- fetch (or create) a drawing, mark it as used this frame and show it
function ESPX.use(e, key, kind, alpha)
    local o = ESPX.obj(e, key, kind)
    if o then
        e.seen[key] = ESPX.frame
        o.Visible = true
        o.Transparency = alpha or 1
    end
    return o
end

local function clearPlr(plr)
    local t = drawings[plr]
    if not t then return end
    for _, o in pairs(t.o) do
        pcall(function() o:Remove() end)
    end
    if t.hl then pcall(function() t.hl:Destroy() end) end
    drawings[plr] = nil
end

local function ensure(plr)
    if drawings[plr] then return end
    drawings[plr] = {
        o = {}, seen = {},
        isSelf = (plr == LocalPlayer),
        hue = (plr.UserId % 100) / 100,
        vis = true, visT = 0,
        hl = nil,
    }
end

local function closest()
    if not cfg.Aimbot or isInVehicle(LocalPlayer) then return nil end
    local best, bestAng = nil, cfg.AimAngle
    local my = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local c = cam()
    if not c then return nil end

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and targetable(plr) then
            local part = plr.Character:FindFirstChild("Head")
                or plr.Character:FindFirstChild("HumanoidRootPart")
            if part then
                local dist = my and (part.Position - my.Position).Magnitude or 0
                if dist <= cfg.MaxDist then
                    local ang = angleTo(part)
                    if ang < bestAng then
                        bestAng = ang
                        best = part
                    end
                end
            end
        end
    end
    return best
end

ensure(LocalPlayer)
RL.track(LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.3)
    clearPlr(LocalPlayer)
    ensure(LocalPlayer)
end))

for _, p in ipairs(Players:GetPlayers()) do
    if p ~= LocalPlayer then
        ensure(p)
        RL.track(p.CharacterAdded:Connect(function()
            task.wait(0.3)
            clearPlr(p)
            ensure(p)
        end))
    end
end
RL.track(Players.PlayerAdded:Connect(function(p)
    ensure(p)
    RL.track(p.CharacterAdded:Connect(function()
        task.wait(0.3)
        clearPlr(p)
        ensure(p)
    end))
end))
RL.track(Players.PlayerRemoving:Connect(function(p)
    clearPlr(p)
end))

-- ===================== UI 2.0 =====================
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")

local uiCfg = {
    MenuKey = Enum.KeyCode.RightShift,
    Notify = false,
    Watermark = false,
    Rainbow = false,
    Scale = 1,
}

-- slider ranges, also used to clamp values loaded from a config file
local LIMITS = {
    SpinSpeed    = { 1, 60 },
    AimAngle     = { 1, 90 },
    MaxDist      = { 100, 5000 },
    ESP_Max      = { 100, 5000 },
    SkelMax      = { 50, 1000 },
    SilentFOV    = { 10, 500 },
    SilentChance = { 1, 100 },
    RecoilV      = { 0, 100 },
    RecoilH      = { 0, 100 },
    ESP_FillAlpha    = { 0, 60 },
    ESP_ArrowRadius  = { 80, 600 },
    ESP_ChamsOpacity = { 0, 100 },
    ESP_BoxStyle     = { 1, 2 },
    ESP_TracerOrigin = { 1, 3 },
    ESP_ColorMode    = { 1, 5 },
    SkinIndex        = { 1, 99 },
    Fov              = { 30, 120 },
    CarFill          = { 0, 100 },
    CarRange         = { 100, 5000 },
}

local CFG_DIR = "RobLow"
local CFG_FILE = "RobLow/config.json"

local TI = {
    FAST = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
    MED  = TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
    POP  = TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
}

local function tween(inst, info, props)
    local t = TweenService:Create(inst, info, props)
    t:Play()
    return t
end

-- remove an older copy of the menu
pcall(function()
    local o = CoreGui:FindFirstChild("RobLowUI")
    if o then o:Destroy() end
end)
pcall(function()
    if type(gethui) == "function" then
        local o = gethui():FindFirstChild("RobLowUI")
        if o then o:Destroy() end
    end
end)
pcall(function()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local o = pg and pg:FindFirstChild("RobLowUI")
    if o then o:Destroy() end
end)

-- ---- accent / theme plumbing ----
local accentHooks = {}
local gradients = {}

local function accent2()
    local h, s, v = COL.accent:ToHSV()
    return Color3.fromHSV((h + 0.08) % 1, math.clamp(s * 0.9, 0, 1), v)
end

local function accentSeq()
    return ColorSequence.new(COL.accent, accent2())
end

local function onAccent(fn)
    accentHooks[#accentHooks + 1] = fn
    pcall(fn)
end

local function setAccent(col)
    COL.accent = col
    for _, fn in ipairs(accentHooks) do pcall(fn) end
    for _, g in ipairs(gradients) do g.Color = accentSeq() end
    if fovCircle then fovCircle.Color = col end
end

local function gradient(inst, rot)
    local g = Instance.new("UIGradient")
    g.Rotation = rot or 0
    g.Color = accentSeq()
    g.Parent = inst
    gradients[#gradients + 1] = g
    return g
end

-- ---- small builders ----
local function corner(inst, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r)
    c.Parent = inst
    return c
end

local function stroke(inst, col, thick)
    local s = Instance.new("UIStroke")
    s.Color = col or COL.border
    s.Thickness = thick or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = inst
    return s
end

local function mkFrame(parent, size, pos, color, transp)
    local f = Instance.new("Frame")
    f.Size = size or UDim2.new(1, 0, 1, 0)
    f.Position = pos or UDim2.new(0, 0, 0, 0)
    f.BackgroundColor3 = color or COL.card
    f.BackgroundTransparency = transp or 0
    f.BorderSizePixel = 0
    f.Parent = parent
    return f
end

local function mkLabel(parent, text, size, font, color, xalign)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Size = UDim2.new(1, 0, 1, 0)
    l.Text = text
    l.TextSize = size
    l.Font = font
    l.TextColor3 = color
    l.TextXAlignment = xalign or Enum.TextXAlignment.Left
    l.TextTruncate = Enum.TextTruncate.AtEnd
    l.Parent = parent
    return l
end

-- a stroke drawn inside a CanvasGroup (outside strokes get clipped there)
local function insetBorder(parent, radius, col, thick)
    local f = mkFrame(parent, UDim2.new(1, -2, 1, -2), UDim2.new(0, 1, 0, 1), Color3.new(1, 1, 1), 1)
    f.ZIndex = 50
    corner(f, radius)
    local s = stroke(f, col or COL.border, thick or 1)
    return f, s
end

local function keyByName(name)
    if type(name) ~= "string" then return nil end
    local ok, kc = pcall(function() return Enum.KeyCode[name] end)
    if ok and typeof(kc) == "EnumItem" then return kc end
    return nil
end

local function col2t(c)
    return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function t2col(t)
    if type(t) ~= "table" then return nil end
    local r, g, b = t[1], t[2], t[3]
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return nil end
    return Color3.fromRGB(math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255))
end

local installLogo, installDiscord
do
-- ---- logo (embedded 128px PNG, written to RobLow/logo.png once, loaded with getcustomasset) ----
-- [source: Olivia's RL monogram, cropped to square + resized | not yet confirmed rendering in an executor]
local LOGO_FILE = "RobLow/logo.png"
local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local function b64decode(str)
    local lut = {}
    for i = 1, 64 do lut[string.byte(B64_CHARS, i)] = i - 1 end
    local out, n = {}, 0
    local buf, bits = 0, 0
    for i = 1, #str do
        local v = lut[string.byte(str, i)]
        if v then
            buf = buf * 64 + v
            bits = bits + 6
            if bits >= 8 then
                bits = bits - 8
                local div = 2 ^ bits
                local byte = math.floor(buf / div)
                buf = buf - byte * div
                n = n + 1
                out[n] = string.char(byte)
            end
        end
    end
    return table.concat(out)
end

local LOGO_B64 = table.concat({
    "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"
})

    installLogo = function(logoImg, logoFallback)
    if type(getcustomasset) ~= "function" or type(writefile) ~= "function" or type(isfile) ~= "function" then
        return
    end
    pcall(function()
        if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(CFG_DIR) then
            makefolder(CFG_DIR)
        end
    end)
    local okE, exists = pcall(isfile, LOGO_FILE)
    if not (okE and exists) then
        local okW = pcall(function() writefile(LOGO_FILE, b64decode(LOGO_B64)) end)
        if not okW then return end
    end
    local okA, asset = pcall(getcustomasset, LOGO_FILE)
    if okA and type(asset) == "string" and asset ~= "" then
        logoImg.Image = asset
        logoImg.Visible = true
        logoFallback.Visible = false
    end
    end

    -- [source: Olivia's Discord logo, white glyph on transparent, 96px | not yet confirmed rendering in an executor gui]
    local DISCORD_FILE = "RobLow/discord.png"
    local DISCORD_B64 = table.concat({
    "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",
    "7PLwfzXIfgVYNkJYAAAAAElFTkSuQmCC"
    })

    installDiscord = function(img, fallback)
        if type(getcustomasset) ~= "function" or type(writefile) ~= "function" or type(isfile) ~= "function" then
            return
        end
        pcall(function()
            if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(CFG_DIR) then
                makefolder(CFG_DIR)
            end
        end)
        local okE, exists = pcall(isfile, DISCORD_FILE)
        if not (okE and exists) then
            local okW = pcall(function() writefile(DISCORD_FILE, b64decode(DISCORD_B64)) end)
            if not okW then return end
        end
        local okA, asset = pcall(getcustomasset, DISCORD_FILE)
        if okA and type(asset) == "string" and asset ~= "" then
            img.Image = asset
            img.Visible = true
            fallback.Visible = false
        end
    end
end

-- ---- root gui ----
local gui = Instance.new("ScreenGui")
gui.Name = "RobLowUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 10
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

do
    local target = nil
    if type(gethui) == "function" then
        local ok, h = pcall(gethui)
        if ok and typeof(h) == "Instance" then target = h end
    end
    pcall(function() gui.Parent = target or CoreGui end)
    if not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
end

-- unlocks the mouse in first person while the menu is open
local modal = Instance.new("TextButton")
modal.Size = UDim2.new(0, 0, 0, 0)
modal.BackgroundTransparency = 1
modal.Text = ""
modal.Modal = true
modal.Parent = gui

local holder = Instance.new("Frame")
holder.Name = "Holder"
holder.AnchorPoint = Vector2.new(0.5, 0.5)
holder.Position = UDim2.new(0.5, 0, 0.5, 0)
holder.Size = UDim2.new(0, 760, 0, 500)
holder.BackgroundTransparency = 1
holder.Parent = gui

local userScale = Instance.new("UIScale")
userScale.Scale = uiCfg.Scale
userScale.Parent = holder

local glow = mkFrame(holder, UDim2.new(1, 30, 1, 30), UDim2.new(0, -15, 0, -15), Color3.new(1, 1, 1), 1)
corner(glow, 22)
gradient(glow, 45)

local main = Instance.new("CanvasGroup")
main.Name = "Main"
main.AnchorPoint = Vector2.new(0.5, 0.5)
main.Position = UDim2.new(0.5, 0, 0.5, 0)
main.Size = UDim2.new(1, 0, 1, 0)
main.BackgroundColor3 = COL.bg
main.BorderSizePixel = 0
main.GroupTransparency = 1
main.Parent = holder
corner(main, 10)

local animScale = Instance.new("UIScale")
animScale.Scale = 0.92
animScale.Parent = main

-- header: logo + wordmark on the left, search, stats and minimize on the right
local dragArea, searchBox, searchStroke, closeBtn, footR
do
    local header = mkFrame(main, UDim2.new(1, 0, 0, 48), nil, COL.header)
    mkFrame(header, UDim2.new(1, 0, 0, 1), UDim2.new(0, 0, 1, -1), COL.border)

    dragArea = mkFrame(header, UDim2.new(0, 224, 1, 0), nil, COL.header, 1)

    -- text monogram shows until (and unless) the image loads
    local logoFallback = mkLabel(dragArea, "RL", 18, Enum.Font.GothamBlack, Color3.new(1, 1, 1), Enum.TextXAlignment.Center)
    logoFallback.Size = UDim2.new(0, 32, 0, 32)
    logoFallback.Position = UDim2.new(0, 14, 0.5, -16)
    gradient(logoFallback, 0)

    local logoImg = Instance.new("ImageLabel")
    logoImg.Name = "Logo"
    logoImg.Size = UDim2.new(0, 32, 0, 32)
    logoImg.Position = UDim2.new(0, 14, 0.5, -16)
    logoImg.BackgroundTransparency = 1
    logoImg.ScaleType = Enum.ScaleType.Fit
    logoImg.Image = ""
    logoImg.Visible = false
    logoImg.Parent = dragArea
    task.spawn(installLogo, logoImg, logoFallback)

    local title = mkLabel(dragArea, "", 18, Enum.Font.GothamBold, COL.text)
    title.RichText = true
    title.TextTruncate = Enum.TextTruncate.None
    title.Size = UDim2.new(1, -60, 1, 0)
    title.Position = UDim2.new(0, 54, 0, 0)
    onAccent(function()
        title.Text = 'Rob<font color="#' .. COL.accent:ToHex() .. '">Low</font>'
    end)

    searchBox = Instance.new("TextBox")
    searchBox.Size = UDim2.new(0, 190, 0, 28)
    searchBox.Position = UDim2.new(0, 236, 0.5, -14)
    searchBox.BackgroundColor3 = COL.field
    searchBox.BorderSizePixel = 0
    searchBox.Text = ""
    searchBox.PlaceholderText = "Search features"
    searchBox.PlaceholderColor3 = COL.dim
    searchBox.TextColor3 = COL.text
    searchBox.TextSize = 12
    searchBox.Font = Enum.Font.GothamMedium
    searchBox.TextXAlignment = Enum.TextXAlignment.Left
    searchBox.ClearTextOnFocus = false
    searchBox.Parent = header
    corner(searchBox, 7)
    searchStroke = stroke(searchBox)
    do
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 12)
        pad.PaddingRight = UDim.new(0, 12)
        pad.Parent = searchBox
    end
    searchBox.Focused:Connect(function()
        tween(searchStroke, TI.FAST, { Color = COL.accent })
    end)
    searchBox.FocusLost:Connect(function()
        tween(searchStroke, TI.FAST, { Color = COL.border })
    end)

    footR = mkLabel(header, "", 12, Enum.Font.GothamMedium, COL.dim, Enum.TextXAlignment.Right)
    footR.Size = UDim2.new(0, 240, 1, 0)
    footR.Position = UDim2.new(1, -340, 0, 0)

    closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 30, 0, 28)
    closeBtn.Position = UDim2.new(1, -46, 0.5, -14)
    closeBtn.BackgroundColor3 = COL.field
    closeBtn.BorderSizePixel = 0
    closeBtn.AutoButtonColor = false
    closeBtn.Text = "–"
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 16
    closeBtn.TextColor3 = COL.text
    closeBtn.Parent = header
    corner(closeBtn, 7)
    stroke(closeBtn)
    closeBtn.MouseEnter:Connect(function()
        tween(closeBtn, TI.FAST, { BackgroundColor3 = COL.cardHi })
    end)
    closeBtn.MouseLeave:Connect(function()
        tween(closeBtn, TI.FAST, { BackgroundColor3 = COL.field })
    end)

    -- discord icon, left of the minimize button. its click handler is wired further down, once notify exists
    local discordBtn = Instance.new("TextButton")
    discordBtn.Size = UDim2.new(0, 30, 0, 28)
    discordBtn.Position = UDim2.new(1, -82, 0.5, -14)
    discordBtn.BackgroundColor3 = COL.field
    discordBtn.BorderSizePixel = 0
    discordBtn.AutoButtonColor = false
    discordBtn.Text = ""
    discordBtn.Parent = header
    corner(discordBtn, 7)
    stroke(discordBtn)

    local dFallback = mkLabel(discordBtn, "D", 13, Enum.Font.GothamBold, COL.text, Enum.TextXAlignment.Center)
    local dIcon = Instance.new("ImageLabel")
    dIcon.Size = UDim2.new(0, 18, 0, 18)
    dIcon.Position = UDim2.new(0.5, -9, 0.5, -9)
    dIcon.BackgroundTransparency = 1
    dIcon.ScaleType = Enum.ScaleType.Fit
    dIcon.ImageColor3 = COL.text
    dIcon.Image = ""
    dIcon.Visible = false
    dIcon.Parent = discordBtn
    task.spawn(installDiscord, dIcon, dFallback)

    discordBtn.MouseEnter:Connect(function()
        tween(discordBtn, TI.FAST, { BackgroundColor3 = COL.cardHi })
        tween(dIcon, TI.FAST, { ImageColor3 = COL.accent })
        tween(dFallback, TI.FAST, { TextColor3 = COL.accent })
    end)
    discordBtn.MouseLeave:Connect(function()
        tween(discordBtn, TI.FAST, { BackgroundColor3 = COL.field })
        tween(dIcon, TI.FAST, { ImageColor3 = COL.text })
        tween(dFallback, TI.FAST, { TextColor3 = COL.text })
    end)
    RL.discordBtn = discordBtn

    local topLine = mkFrame(main, UDim2.new(1, 0, 0, 2), nil, Color3.new(1, 1, 1))
    topLine.ZIndex = 6
    gradient(topLine, 0)
end

-- sidebar: icon + label per tab, accent bar on the active one
local sidebar = mkFrame(main, UDim2.new(0, 150, 1, -48), UDim2.new(0, 0, 0, 48), COL.bg, 1)
mkFrame(sidebar, UDim2.new(0, 1, 1, 0), UDim2.new(1, -1, 0, 0), COL.border)

local tabPill = mkFrame(sidebar, UDim2.new(0, 3, 0, 18), UDim2.new(0, 0, 0, 24), COL.accent)
corner(tabPill, 2)
gradient(tabPill, 90)

local footL = mkLabel(sidebar, "", 10, Enum.Font.GothamMedium, COL.dim)
footL.Size = UDim2.new(1, -28, 0, 44)
footL.Position = UDim2.new(0, 14, 1, -118)
footL.TextWrapped = true
footL.TextTruncate = Enum.TextTruncate.None
footL.TextYAlignment = Enum.TextYAlignment.Bottom

do
    local userCard = mkFrame(sidebar, UDim2.new(1, -16, 0, 52), UDim2.new(0, 8, 1, -60), COL.card)
    corner(userCard, 10)
    stroke(userCard)

    local avatar = Instance.new("ImageLabel")
    avatar.Size = UDim2.new(0, 34, 0, 34)
    avatar.Position = UDim2.new(0, 9, 0.5, -17)
    avatar.BackgroundColor3 = COL.field
    avatar.BorderSizePixel = 0
    avatar.Image = ""
    avatar.Parent = userCard
    corner(avatar, 99)

    local userName = mkLabel(userCard, LocalPlayer.DisplayName, 12, Enum.Font.GothamBold, COL.text)
    userName.Size = UDim2.new(1, -58, 0, 16)
    userName.Position = UDim2.new(0, 52, 0, 10)
    local userSub = mkLabel(userCard, "@" .. LocalPlayer.Name, 10, Enum.Font.GothamMedium, COL.dim)
    userSub.Size = UDim2.new(1, -58, 0, 14)
    userSub.Position = UDim2.new(0, 52, 0, 27)

    task.spawn(function()
        local ok, content = pcall(function()
            return (Players:GetUserThumbnailAsync(LocalPlayer.UserId,
                Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48))
        end)
        if ok and content then avatar.Image = content end
    end)
end

local pagesHolder = mkFrame(main, UDim2.new(1, -150, 1, -48), UDim2.new(0, 150, 0, 48), COL.bg, 1)
pagesHolder.ClipsDescendants = true

-- animated gradient border, on top of everything
local borderGrad
do
    local _, bs = insetBorder(main, 9, Color3.new(1, 1, 1), 1.5)
    borderGrad = gradient(bs, 0)
end

-- ---- toasts ----
local toastHost = Instance.new("Frame")
toastHost.BackgroundTransparency = 1
toastHost.AnchorPoint = Vector2.new(1, 0)
toastHost.Position = UDim2.new(1, -16, 0, 16)
toastHost.Size = UDim2.new(0, 290, 1, -32)
toastHost.Parent = gui
do
    local lay = Instance.new("UIListLayout")
    lay.Padding = UDim.new(0, 8)
    lay.SortOrder = Enum.SortOrder.LayoutOrder
    lay.HorizontalAlignment = Enum.HorizontalAlignment.Right
    lay.VerticalAlignment = Enum.VerticalAlignment.Top
    lay.Parent = toastHost
end
local toastN = 0

local function notify(title, text, col, force)
    if not (uiCfg.Notify or force) then return end
    toastN = toastN + 1

    local kids = {}
    for _, c in ipairs(toastHost:GetChildren()) do
        if c:IsA("Frame") then kids[#kids + 1] = c end
    end
    if #kids > 4 then kids[1]:Destroy() end

    local wrap = mkFrame(toastHost, UDim2.new(1, 0, 0, 48), nil, COL.card, 1)
    wrap.LayoutOrder = toastN

    local t = Instance.new("CanvasGroup")
    t.Size = UDim2.new(1, 0, 1, 0)
    t.Position = UDim2.new(0, 40, 0, 0)
    t.GroupTransparency = 1
    t.BackgroundColor3 = COL.card
    t.BorderSizePixel = 0
    t.Parent = wrap
    corner(t, 8)
    insetBorder(t, 7, COL.border, 1)

    local bar = mkFrame(t, UDim2.new(0, 3, 1, -16), UDim2.new(0, 9, 0, 8), col or COL.accent)
    corner(bar, 2)
    local tl = mkLabel(t, title, 12, Enum.Font.GothamBold, COL.text)
    tl.Size = UDim2.new(1, -30, 0, 16)
    tl.Position = UDim2.new(0, 22, 0, 7)
    local tx = mkLabel(t, text or "", 11, Enum.Font.GothamMedium, COL.dim)
    tx.Size = UDim2.new(1, -30, 0, 14)
    tx.Position = UDim2.new(0, 22, 0, 25)

    tween(t, TI.MED, { Position = UDim2.new(0, 0, 0, 0), GroupTransparency = 0 })
    task.delay(2.8, function()
        if not wrap.Parent then return end
        tween(t, TI.MED, { Position = UDim2.new(0, 40, 0, 0), GroupTransparency = 1 })
        task.delay(0.3, function()
            if wrap.Parent then wrap:Destroy() end
        end)
    end)
end

-- ---- discord invite (header icon) ----
-- opens the invite in the Discord desktop app through its local RPC port and always copies the link as well.
-- [rpc port 6463 | commonly used by executors, not confirmed on every one]
do
    local CODE = "FActkWZMEe"
    local URL = "https://discord.gg/" .. CODE

    RL.discordBtn.MouseButton1Click:Connect(function()
        local copied = false
        local clip = setclipboard or toclipboard
        if type(clip) == "function" then
            copied = pcall(clip, URL)
        end

        local req = (syn and syn.request) or http_request or request or (http and http.request)
        local opened = false
        if type(req) == "function" then
            local ok, res = pcall(req, {
                Url = "http://127.0.0.1:6463/rpc?v=1",
                Method = "POST",
                Headers = { ["Content-Type"] = "application/json", ["Origin"] = "https://discord.com" },
                Body = HttpService:JSONEncode({
                    cmd = "INVITE_BROWSER",
                    args = { code = CODE },
                    nonce = HttpService:GenerateGUID(false),
                }),
            })
            opened = ok and type(res) == "table" and (res.StatusCode == 200 or res.Success == true)
        end

        print("[RobLow] discord: " .. URL)
        if opened then
            notify("Discord", "invite opened in the Discord app", COL.ok, true)
        elseif copied then
            notify("Discord", "link copied: discord.gg/" .. CODE, COL.accent, true)
        else
            notify("Discord", "open discord.gg/" .. CODE .. " (see console)", COL.warn, true)
        end
    end)
end

-- ---- watermark ----
local wm = Instance.new("Frame")
wm.Position = UDim2.new(0, 16, 0, 16)
wm.Size = UDim2.new(0, 0, 0, 28)
wm.AutomaticSize = Enum.AutomaticSize.X
wm.BackgroundColor3 = COL.bg
wm.BackgroundTransparency = 0.1
wm.BorderSizePixel = 0
wm.Visible = uiCfg.Watermark
wm.Parent = gui
corner(wm, 6)
stroke(wm)
do
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 12)
    pad.PaddingRight = UDim.new(0, 12)
    pad.Parent = wm
end
local wmLabel = mkLabel(wm, "RobLow", 12, Enum.Font.GothamBold, COL.text)
wmLabel.Size = UDim2.new(0, 0, 1, 0)
wmLabel.AutomaticSize = Enum.AutomaticSize.X
wmLabel.TextTruncate = Enum.TextTruncate.None
local wmLine = mkFrame(wm, UDim2.new(1, 24, 0, 2), UDim2.new(0, -12, 1, -2), Color3.new(1, 1, 1))
gradient(wmLine, 0)

-- ---- pages, cards, controls ----
local renderers = {}
local statusRenderers = {}
local cards = {}
local pages = {}
local tabOrder = {}
local activeTab = nil
local rebinding = nil

local function refreshAll()
    for _, r in ipairs(renderers) do r() end
    for _, r in ipairs(statusRenderers) do pcall(r) end
end

local function selectTab(name)
    local prev = activeTab
    activeTab = name
    for _, n in ipairs(tabOrder) do
        local p = pages[n]
        local on = (n == name)
        p.frame.Visible = on
        tween(p.btn, TI.FAST, { BackgroundTransparency = on and 0 or 1 })
        tween(p.lab, TI.FAST, { TextColor3 = on and COL.text or COL.dim })
        p.setIcon(on and COL.accent or COL.dim)
        if on then
            tween(tabPill, TI.MED, { Position = UDim2.new(0, 0, 0, p.y + 10) })
            if prev ~= name then
                p.frame.Position = UDim2.new(0, 0, 0, 14)
                tween(p.frame, TI.MED, { Position = UDim2.new(0, 0, 0, 0) })
            end
        end
    end
end

-- 18x18 line icon drawn from frames; returns a function that recolors it
local function mkIcon(parent, kind)
    local box = Instance.new("Frame")
    box.Size = UDim2.new(0, 18, 0, 18)
    box.Position = UDim2.new(0, 12, 0.5, -9)
    box.BackgroundTransparency = 1
    box.Parent = parent
    local fills, strokes = {}, {}
    local function fill(x, y, w, h, r)
        local f = mkFrame(box, UDim2.new(0, w, 0, h), UDim2.new(0, x, 0, y), COL.dim)
        if r then corner(f, r) end
        fills[#fills + 1] = f
    end
    local function ring(x, y, w, h, r, th)
        local f = mkFrame(box, UDim2.new(0, w, 0, h), UDim2.new(0, x, 0, y), COL.dim, 1)
        corner(f, r)
        strokes[#strokes + 1] = stroke(f, COL.dim, th)
    end
    if kind == "combat" then
        ring(3, 3, 12, 12, 6, 1.5)
        fill(8.25, 0, 1.5, 4)
        fill(8.25, 14, 1.5, 4)
        fill(0, 8.25, 4, 1.5)
        fill(14, 8.25, 4, 1.5)
        fill(8, 8, 2, 2, 1)
    elseif kind == "eye" then
        ring(0, 4, 18, 10, 5, 1.5)
        fill(6.5, 6.5, 5, 5, 3)
    elseif kind == "globe" then
        ring(1, 1, 16, 16, 8, 1.5)
        ring(5, 1, 8, 16, 4, 1.5)
        fill(1, 8.25, 16, 1.5)
    else
        fill(0, 3, 18, 1.5)
        fill(0, 8.25, 18, 1.5)
        fill(0, 13.5, 18, 1.5)
        fill(2, 1.25, 5, 5, 3)
        fill(10, 6.5, 5, 5, 3)
        fill(5, 11.75, 5, 5, 3)
    end
    return function(c)
        for _, f in ipairs(fills) do f.BackgroundColor3 = c end
        for _, st in ipairs(strokes) do st.Color = c end
    end
end

local function addTab(name, sub, kind)
    local idx = #tabOrder + 1
    tabOrder[idx] = name
    local y = 14 + (idx - 1) * 42

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -20, 0, 38)
    btn.Position = UDim2.new(0, 10, 0, y)
    btn.BackgroundColor3 = COL.cardHi
    btn.BackgroundTransparency = 1
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Text = ""
    btn.Parent = sidebar
    corner(btn, 8)

    local setIcon = mkIcon(btn, kind)
    local lab = mkLabel(btn, name, 13, Enum.Font.GothamMedium, COL.dim)
    lab.Size = UDim2.new(1, -46, 1, 0)
    lab.Position = UDim2.new(0, 42, 0, 0)

    local sf = Instance.new("ScrollingFrame")
    sf.Size = UDim2.new(1, 0, 1, 0)
    sf.BackgroundTransparency = 1
    sf.BorderSizePixel = 0
    sf.ScrollBarThickness = 3
    sf.ScrollingDirection = Enum.ScrollingDirection.Y
    sf.CanvasSize = UDim2.new(0, 0, 0, 0)
    sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
    sf.Visible = false
    sf.Parent = pagesHolder
    onAccent(function() sf.ScrollBarImageColor3 = COL.accent end)
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 12)
    pad.PaddingRight = UDim.new(0, 14)
    pad.PaddingTop = UDim.new(0, 12)
    pad.PaddingBottom = UDim.new(0, 14)
    pad.Parent = sf

    local function column(xScale, xOff)
        local col = Instance.new("Frame")
        col.Size = UDim2.new(0.5, -6, 0, 0)
        col.Position = UDim2.new(xScale, xOff, 0, 0)
        col.AutomaticSize = Enum.AutomaticSize.Y
        col.BackgroundTransparency = 1
        col.Parent = sf
        local lay = Instance.new("UIListLayout")
        lay.Padding = UDim.new(0, 10)
        lay.SortOrder = Enum.SortOrder.LayoutOrder
        lay.Parent = col
        return col
    end

    local entry = {
        frame = sf, btn = btn, lab = lab, setIcon = setIcon,
        y = y, sub = sub or "",
        left = column(0, 0),
        right = column(0.5, 6),
    }
    pages[name] = entry

    btn.MouseButton1Click:Connect(function() selectTab(name) end)
    btn.MouseEnter:Connect(function()
        if activeTab ~= name then tween(btn, TI.FAST, { BackgroundTransparency = 0.7 }) end
    end)
    btn.MouseLeave:Connect(function()
        if activeTab ~= name then tween(btn, TI.FAST, { BackgroundTransparency = 1 }) end
    end)
    return entry
end

onAccent(function()
    local p = activeTab and pages[activeTab]
    if p then p.setIcon(COL.accent) end
end)

-- 40x20 switch. set(v) runs on every flip, onFlip(v) after it. returns { track, render, flip, click }
local function mkSwitch(parent, pos, get, set, onFlip)
    local track = Instance.new("TextButton")
    track.Size = UDim2.new(0, 40, 0, 20)
    track.Position = pos
    track.BackgroundColor3 = COL.switchOff
    track.BorderSizePixel = 0
    track.AutoButtonColor = false
    track.Text = ""
    track.Parent = parent
    corner(track, 10)
    local knob = mkFrame(track, UDim2.new(0, 14, 0, 14), UDim2.new(0, 3, 0.5, -7), COL.knobOff)
    corner(knob, 7)

    local sw = { track = track }
    function sw.render()
        local on = get()
        tween(track, TI.FAST, { BackgroundColor3 = on and COL.accent or COL.switchOff })
        tween(knob, TI.FAST, {
            Position = on and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7),
            BackgroundColor3 = on and Color3.new(1, 1, 1) or COL.knobOff,
        })
    end
    function sw.flip()
        local v = not get()
        set(v)
        sw.render()
        return v
    end
    function sw.click()
        local v = sw.flip()
        if onFlip then onFlip(v) end
    end
    renderers[#renderers + 1] = sw.render
    onAccent(function()
        if get() then track.BackgroundColor3 = COL.accent end
    end)
    track.MouseButton1Click:Connect(sw.click)
    sw.render()
    return sw
end

-- master = { get, set, text?, chip?, quiet? } puts the feature's own switch in the card header
local function addCard(col, titleText, master)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 0)
    frame.AutomaticSize = Enum.AutomaticSize.Y
    frame.BackgroundColor3 = COL.card
    frame.BorderSizePixel = 0
    frame.Parent = col
    corner(frame, 8)
    stroke(frame)

    local lay = Instance.new("UIListLayout")
    lay.SortOrder = Enum.SortOrder.LayoutOrder
    lay.Parent = frame

    local head = Instance.new("TextButton")
    head.Size = UDim2.new(1, 0, 0, 46)
    head.BackgroundTransparency = 1
    head.Text = ""
    head.AutoButtonColor = false
    head.LayoutOrder = 0
    head.Parent = frame

    local t = mkLabel(head, string.upper(titleText), 11, Enum.Font.GothamBold, COL.text)
    t.Size = UDim2.new(0, 0, 0, 16)
    t.AutomaticSize = Enum.AutomaticSize.X
    t.Position = UDim2.new(0, 14, 0, 15)
    t.TextTruncate = Enum.TextTruncate.None
    local ul = mkFrame(t, UDim2.new(1, 0, 0, 2), UDim2.new(0, 0, 1, 3), COL.accent)
    corner(ul, 1)
    onAccent(function() ul.BackgroundColor3 = COL.accent end)

    if master then
        mkSwitch(head, UDim2.new(1, -54, 0.5, -10), master.get, master.set, function(v)
            if not master.quiet then
                notify(master.text or titleText, v and "enabled" or "disabled", v and COL.accent or COL.dim)
            end
        end)
        if master.chip then
            local chip = mkFrame(head, UDim2.new(0, 40, 0, 18), UDim2.new(1, -(54 + 8 + 40), 0.5, -9), COL.field)
            corner(chip, 4)
            stroke(chip)
            mkLabel(chip, master.chip, 10, Enum.Font.GothamBold, COL.dim, Enum.TextXAlignment.Center)
        end
    end

    local body = Instance.new("Frame")
    body.Size = UDim2.new(1, 0, 0, 0)
    body.AutomaticSize = Enum.AutomaticSize.Y
    body.BackgroundTransparency = 1
    body.LayoutOrder = 1
    body.Parent = frame
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 6)
    pad.PaddingRight = UDim.new(0, 6)
    pad.PaddingTop = UDim.new(0, 8)
    pad.PaddingBottom = UDim.new(0, 12)
    pad.Parent = body
    local blay = Instance.new("UIListLayout")
    blay.Padding = UDim.new(0, 10)
    blay.SortOrder = Enum.SortOrder.LayoutOrder
    blay.Parent = body

    head.MouseButton1Click:Connect(function()
        body.Visible = not body.Visible
    end)

    local card = { frame = frame, body = body, rows = {} }
    cards[#cards + 1] = card
    return card
end

local function regRow(card, frame, text)
    card.rows[#card.rows + 1] = { frame = frame, text = string.lower(text) }
end

local function applySearch()
    local q = string.lower(searchBox.Text)
    for _, c in ipairs(cards) do
        local any = false
        for _, r in ipairs(c.rows) do
            local show = (q == "") or (string.find(r.text, q, 1, true) ~= nil)
            r.frame.Visible = show
            if show then any = true end
        end
        c.frame.Visible = any or q == ""
    end
end
searchBox:GetPropertyChangedSignal("Text"):Connect(applySearch)

-- toggle row. opts.chip = "MB2", opts.swatch = { get = fn, cycle = fn }, opts.quiet = no toast
local function addToggle(card, text, get, set, opts)
    opts = opts or {}
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, 0, 0, 30)
    row.BackgroundColor3 = COL.cardHi
    row.BackgroundTransparency = 1
    row.BorderSizePixel = 0
    row.AutoButtonColor = false
    row.Text = ""
    row.Parent = card.body
    corner(row, 6)

    local lab = mkLabel(row, text, 13, Enum.Font.GothamMedium, COL.dim)
    lab.Position = UDim2.new(0, 8, 0, 0)

    local x = 48
    local swatchBtn = nil

    if opts.swatch then
        x = x + 8 + 28
        local sw = Instance.new("TextButton")
        sw.Size = UDim2.new(0, 28, 0, 16)
        sw.Position = UDim2.new(1, -x, 0.5, -8)
        sw.Text = ""
        sw.AutoButtonColor = false
        sw.BorderSizePixel = 0
        sw.Parent = row
        corner(sw, 4)
        stroke(sw, COL.border)
        swatchBtn = sw
    end

    if opts.chip then
        x = x + 8 + 40
        local chip = mkFrame(row, UDim2.new(0, 40, 0, 18), UDim2.new(1, -x, 0.5, -9), COL.field)
        corner(chip, 4)
        stroke(chip)
        mkLabel(chip, opts.chip, 10, Enum.Font.GothamBold, COL.dim, Enum.TextXAlignment.Center)
    end

    lab.Size = UDim2.new(1, -(x + 16), 1, 0)

    local function style()
        lab.TextColor3 = get() and COL.text or COL.dim
        if swatchBtn then swatchBtn.BackgroundColor3 = opts.swatch.get() end
    end
    renderers[#renderers + 1] = style

    local sw = mkSwitch(row, UDim2.new(1, -48, 0.5, -10), get, set, function(v)
        style()
        if not opts.quiet then
            notify(text, v and "enabled" or "disabled", v and COL.accent or COL.dim)
        end
    end)

    row.MouseEnter:Connect(function() tween(row, TI.FAST, { BackgroundTransparency = 0.5 }) end)
    row.MouseLeave:Connect(function() tween(row, TI.FAST, { BackgroundTransparency = 1 }) end)
    row.MouseButton1Click:Connect(sw.click)

    if swatchBtn then
        swatchBtn.MouseButton1Click:Connect(function()
            opts.swatch.cycle()
            style()
        end)
    end

    regRow(card, row, text)
    style()
end

local function addSlider(card, text, minV, maxV, step, get, set, suffix)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 48)
    row.BackgroundTransparency = 1
    row.Parent = card.body

    local lab = mkLabel(row, text, 12, Enum.Font.GothamMedium, COL.dim)
    lab.Size = UDim2.new(0.6, 0, 0, 20)
    lab.Position = UDim2.new(0, 8, 0, 0)

    local valBox = Instance.new("TextBox")
    valBox.Size = UDim2.new(0, 96, 0, 20)
    valBox.Position = UDim2.new(1, -104, 0, 0)
    valBox.BackgroundTransparency = 1
    valBox.Text = ""
    valBox.Font = Enum.Font.GothamBold
    valBox.TextSize = 12
    valBox.TextColor3 = COL.text
    valBox.TextXAlignment = Enum.TextXAlignment.Right
    valBox.ClearTextOnFocus = false
    valBox.Parent = row

    local hit = Instance.new("TextButton")
    hit.Size = UDim2.new(1, -16, 0, 22)
    hit.Position = UDim2.new(0, 8, 0, 24)
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.AutoButtonColor = false
    hit.Parent = row

    local track = mkFrame(hit, UDim2.new(1, 0, 0, 4), UDim2.new(0, 0, 0.5, -2), COL.switchOff)
    corner(track, 2)
    local fill = mkFrame(track, UDim2.new(0, 0, 1, 0), nil, Color3.new(1, 1, 1))
    corner(fill, 2)
    gradient(fill, 0)
    local knob = mkFrame(track, UDim2.new(0, 14, 0, 14), UDim2.new(0, -7, 0.5, -7), Color3.fromRGB(240, 241, 245))
    corner(knob, 7)

    local dec = (step % 1 == 0) and 0 or (((step * 10) % 1 == 0) and 1 or 2)
    local fmt = "%." .. dec .. "f"

    local function render()
        local v = math.clamp(get(), minV, maxV)
        local a = (v - minV) / (maxV - minV)
        fill.Size = UDim2.new(a, 0, 1, 0)
        knob.Position = UDim2.new(a, -7, 0.5, -7)
        if not valBox:IsFocused() then
            valBox.Text = string.format(fmt, v) .. (suffix or "")
        end
    end
    renderers[#renderers + 1] = render

    local dragging = false
    local function setFromX(x)
        local w = track.AbsoluteSize.X
        if w <= 0 then return end
        local a = math.clamp((x - track.AbsolutePosition.X) / w, 0, 1)
        local v = minV + a * (maxV - minV)
        v = math.floor(v / step + 0.5) * step
        v = math.clamp(v, minV, maxV)
        set(v)
        render()
    end

    hit.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            tween(knob, TI.FAST, { Size = UDim2.new(0, 18, 0, 18) })
            setFromX(i.Position.X)
        end
    end)
    RL.track(UserInputService.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
            or i.UserInputType == Enum.UserInputType.Touch) then
            setFromX(i.Position.X)
        end
    end))
    RL.track(UserInputService.InputEnded:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            tween(knob, TI.FAST, { Size = UDim2.new(0, 14, 0, 14) })
        end
    end))

    valBox.Focused:Connect(function()
        valBox.Text = string.format(fmt, math.clamp(get(), minV, maxV))
    end)
    valBox.FocusLost:Connect(function()
        local n = tonumber(valBox.Text)
        if n and n == n and math.abs(n) ~= math.huge then
            n = math.floor(n / step + 0.5) * step
            set(math.clamp(n, minV, maxV))
        end
        render()
    end)

    regRow(card, row, text)
    render()
end

-- inline dropdown: label on the left, value field on the right, the list opens under the field.
-- returns the value label so the sky code can write into it
local function addDropdown(card, text, getNames, getIndex, onPick)
    local BASE, W = 32, 138
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, BASE)
    row.BackgroundTransparency = 1
    row.ClipsDescendants = true
    row.Parent = card.body

    local lab = mkLabel(row, text, 13, Enum.Font.GothamMedium, COL.dim)
    lab.Size = UDim2.new(1, -(W + 14), 0, BASE)
    lab.Position = UDim2.new(0, 8, 0, 0)

    local box = Instance.new("TextButton")
    box.Size = UDim2.new(0, W, 0, 26)
    box.Position = UDim2.new(1, -(W + 2), 0, 3)
    box.BackgroundColor3 = COL.field
    box.BorderSizePixel = 0
    box.AutoButtonColor = false
    box.Text = ""
    box.Parent = row
    corner(box, 6)
    local boxStroke = stroke(box)

    local valLab = mkLabel(box, "", 12, Enum.Font.GothamMedium, COL.text)
    valLab.Size = UDim2.new(1, -30, 1, 0)
    valLab.Position = UDim2.new(0, 10, 0, 0)

    local chev = mkLabel(box, "v", 11, Enum.Font.GothamBold, COL.dim, Enum.TextXAlignment.Center)
    chev.Size = UDim2.new(0, 22, 1, 0)
    chev.Position = UDim2.new(1, -24, 0, 0)

    box.MouseEnter:Connect(function() tween(boxStroke, TI.FAST, { Color = COL.accent }) end)
    box.MouseLeave:Connect(function() tween(boxStroke, TI.FAST, { Color = COL.border }) end)

    local listFrame = Instance.new("Frame")
    listFrame.Size = UDim2.new(0, W, 0, 0)
    listFrame.Position = UDim2.new(1, -(W + 2), 0, BASE + 2)
    listFrame.BackgroundColor3 = COL.field
    listFrame.BorderSizePixel = 0
    listFrame.ClipsDescendants = true
    listFrame.Visible = false
    listFrame.Parent = row
    corner(listFrame, 6)
    stroke(listFrame)

    local isOpen = false
    local setOpen

    local function rebuild()
        for _, c in ipairs(listFrame:GetChildren()) do
            if c:IsA("TextButton") then c:Destroy() end
        end
        local names = getNames()
        local cur = getIndex()
        for i, n in ipairs(names) do
            local b = Instance.new("TextButton")
            b.Size = UDim2.new(1, 0, 0, 26)
            b.Position = UDim2.new(0, 0, 0, (i - 1) * 26)
            b.BackgroundTransparency = 1
            b.Text = "  " .. n
            b.Font = Enum.Font.GothamMedium
            b.TextSize = 12
            b.TextXAlignment = Enum.TextXAlignment.Left
            b.TextColor3 = (i == cur) and COL.accent or COL.text
            b.Parent = listFrame
            b.MouseButton1Click:Connect(function()
                onPick(i)
                setOpen(false)
                refreshAll()
            end)
        end
        return #names * 26
    end

    setOpen = function(v)
        isOpen = v
        chev.Text = v and "^" or "v"
        if v then
            local h = rebuild()
            listFrame.Visible = true
            listFrame.Size = UDim2.new(0, W, 0, 0)
            tween(listFrame, TI.MED, { Size = UDim2.new(0, W, 0, h) })
            tween(row, TI.MED, { Size = UDim2.new(1, 0, 0, BASE + h + 6) })
        else
            tween(listFrame, TI.FAST, { Size = UDim2.new(0, W, 0, 0) })
            tween(row, TI.FAST, { Size = UDim2.new(1, 0, 0, BASE) })
            task.delay(0.15, function()
                if not isOpen then listFrame.Visible = false end
            end)
        end
    end

    box.MouseButton1Click:Connect(function()
        setOpen(not isOpen)
    end)

    local function render()
        local names = getNames()
        local e = names[getIndex()]
        valLab.Text = e and e or "none"
    end
    renderers[#renderers + 1] = render

    regRow(card, row, text)
    render()
    return valLab
end

local function addKeybind(card, text, get, set, onChange)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 30)
    row.BackgroundTransparency = 1
    row.Parent = card.body

    local lab = mkLabel(row, text, 13, Enum.Font.GothamMedium, COL.dim)
    lab.Size = UDim2.new(1, -120, 1, 0)
    lab.Position = UDim2.new(0, 8, 0, 0)

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 104, 0, 24)
    btn.Position = UDim2.new(1, -112, 0.5, -12)
    btn.BackgroundColor3 = COL.field
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 11
    btn.TextColor3 = COL.text
    btn.Text = ""
    btn.Parent = row
    corner(btn, 6)
    local bs = stroke(btn)

    local function render()
        btn.Text = get().Name
        bs.Color = COL.border
    end
    renderers[#renderers + 1] = render

    btn.MouseButton1Click:Connect(function()
        if rebinding then rebinding(nil) end
        btn.Text = "press a key"
        bs.Color = COL.accent
        rebinding = function(kc)
            rebinding = nil
            if kc and kc ~= Enum.KeyCode.Escape and kc ~= Enum.KeyCode.Unknown then
                set(kc)
                if onChange then onChange() end
            end
            render()
        end
    end)

    regRow(card, row, text)
    render()
end

local function addButton(card, text, fn)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 30)
    b.BackgroundColor3 = COL.field
    b.BorderSizePixel = 0
    b.AutoButtonColor = false
    b.Text = text
    b.Font = Enum.Font.GothamMedium
    b.TextSize = 12
    b.TextColor3 = COL.text
    b.Parent = card.body
    corner(b, 6)
    local s = stroke(b)

    b.MouseEnter:Connect(function()
        tween(b, TI.FAST, { BackgroundColor3 = COL.cardHi })
        tween(s, TI.FAST, { Color = COL.accent })
    end)
    b.MouseLeave:Connect(function()
        tween(b, TI.FAST, { BackgroundColor3 = COL.field })
        tween(s, TI.FAST, { Color = COL.border })
    end)
    b.MouseButton1Click:Connect(function()
        b.BackgroundColor3 = COL.accent
        tween(b, TI.MED, { BackgroundColor3 = COL.cardHi })
        local ok, err = pcall(fn)
        if not ok then warn("[RobLow] button '" .. text .. "' failed: " .. tostring(err)) end
    end)

    regRow(card, b, text)
end

local function addSwatches(card, text, colors, onPick, getCur)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 58)
    row.BackgroundTransparency = 1
    row.Parent = card.body

    local lab = mkLabel(row, text, 12, Enum.Font.GothamMedium, COL.dim)
    lab.Size = UDim2.new(1, -16, 0, 18)
    lab.Position = UDim2.new(0, 8, 0, 0)

    local list = {}
    for i, c in ipairs(colors) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 24, 0, 24)
        b.Position = UDim2.new(0, 8 + (i - 1) * 32, 0, 26)
        b.BackgroundColor3 = c
        b.BorderSizePixel = 0
        b.AutoButtonColor = false
        b.Text = ""
        b.Parent = row
        corner(b, 99)
        local s = stroke(b, Color3.new(1, 1, 1), 2)
        s.Enabled = false
        list[i] = { b = b, s = s, c = c }
        b.MouseButton1Click:Connect(function()
            onPick(c)
        end)
        b.MouseEnter:Connect(function() tween(b, TI.FAST, { Size = UDim2.new(0, 28, 0, 28), Position = UDim2.new(0, 6 + (i - 1) * 32, 0, 24) }) end)
        b.MouseLeave:Connect(function() tween(b, TI.FAST, { Size = UDim2.new(0, 24, 0, 24), Position = UDim2.new(0, 8 + (i - 1) * 32, 0, 26) }) end)
    end

    local function update()
        local cur = getCur and getCur() or COL.accent
        for _, it in ipairs(list) do it.s.Enabled = (cur == it.c) end
    end
    renderers[#renderers + 1] = update
    onAccent(update)

    regRow(card, row, text)
end

-- read-only status line: fn returns text, color
local function addStatus(card, text, fn)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 30)
    row.BackgroundTransparency = 1
    row.Parent = card.body

    local lab = mkLabel(row, text, 12, Enum.Font.GothamMedium, COL.dim)
    lab.Size = UDim2.new(1, -110, 1, 0)
    lab.Position = UDim2.new(0, 8, 0, 0)

    local pill = Instance.new("TextLabel")
    pill.Size = UDim2.new(0, 0, 0, 20)
    pill.AutomaticSize = Enum.AutomaticSize.X
    pill.Position = UDim2.new(1, -8, 0.5, -10)
    pill.AnchorPoint = Vector2.new(1, 0)
    pill.BackgroundColor3 = COL.field
    pill.BorderSizePixel = 0
    pill.Font = Enum.Font.GothamBold
    pill.TextSize = 11
    pill.TextColor3 = COL.dim
    pill.Text = ""
    pill.Parent = row
    corner(pill, 10)
    stroke(pill)
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 10)
    pad.PaddingRight = UDim.new(0, 10)
    pad.Parent = pill

    local function render()
        local t, c = fn()
        pill.Text = t
        pill.TextColor3 = c or COL.dim
    end
    statusRenderers[#statusRenderers + 1] = render

    regRow(card, row, text)
    render()
end

-- ---- footer / hints ----
local function updateHints()
    footL.Text = "HOLD RMB aim  ·  " .. uiCfg.MenuKey.Name .. " menu  ·  " .. SKY.CycleKey.Name .. " next sky"
end

-- ---- config snapshot / apply ----
local function cfgSnapshot()
    local d = { cfg = {}, ui = {} }
    for k, v in pairs(cfg) do
        if type(v) == "boolean" or type(v) == "number" then d.cfg[k] = v end
    end
    d.silentPart = silentPartIdx
    d.skyIndex = skyIndex
    d.boxColor = col2t(BOX_COLOR)
    d.skelColor = col2t(SKEL_COLOR)
    d.carColor = col2t(RL.car.color)
    d.accent = col2t(COL.accent)
    d.ui = {
        MenuKey = uiCfg.MenuKey.Name,
        SkyKey = SKY.CycleKey.Name,
        Notify = uiCfg.Notify,
        Watermark = uiCfg.Watermark,
        Rainbow = uiCfg.Rainbow,
        Scale = uiCfg.Scale,
    }
    return d
end

local defaultSnap = cfgSnapshot()

local function applySnapshot(d)
    local oldTung, oldSky, oldSkyIdx, oldSkin = cfg.TungTung, cfg.CustomSky, skyIndex, cfg.SkinIndex

    if type(d.cfg) == "table" then
        for k, v in pairs(d.cfg) do
            if cfg[k] ~= nil and type(cfg[k]) == type(v) then
                if type(v) == "number" then
                    if v == v and math.abs(v) ~= math.huge then
                        local lim = LIMITS[k]
                        cfg[k] = lim and math.clamp(v, lim[1], lim[2]) or v
                    end
                else
                    cfg[k] = v
                end
            end
        end
    end

    if type(d.silentPart) == "number" and SILENT.Parts[d.silentPart] then silentPartIdx = d.silentPart end
    if type(d.skyIndex) == "number" and SKY.List[d.skyIndex] then skyIndex = d.skyIndex end

    local bc = t2col(d.boxColor)
    if bc then BOX_COLOR = bc end
    local sc = t2col(d.skelColor)
    if sc then SKEL_COLOR = sc end
    local cc = t2col(d.carColor)
    if cc then RL.car.color = cc end

    if type(d.ui) == "table" then
        local u = d.ui
        local mk = keyByName(u.MenuKey)
        if mk then uiCfg.MenuKey = mk end
        local sk = keyByName(u.SkyKey)
        if sk then SKY.CycleKey = sk end
        if type(u.Notify) == "boolean" then uiCfg.Notify = u.Notify end
        if type(u.Watermark) == "boolean" then uiCfg.Watermark = u.Watermark end
        if type(u.Rainbow) == "boolean" then uiCfg.Rainbow = u.Rainbow end
        if type(u.Scale) == "number" and u.Scale == u.Scale then
            uiCfg.Scale = math.clamp(u.Scale, 0.7, 1.3)
        end
    end

    userScale.Scale = uiCfg.Scale
    wm.Visible = uiCfg.Watermark
    local ac = t2col(d.accent)
    if ac and not uiCfg.Rainbow then setAccent(ac) end
    updateHints()

    if cfg.SkinIndex ~= oldSkin or cfg.TungTung ~= oldTung then SKINX.select(cfg.SkinIndex) end
    if cfg.CustomSky ~= oldSky or skyIndex ~= oldSkyIdx then skyApply() end
    weaponRefresh()
    refreshAll()
end

local function saveConfig()
    if type(writefile) ~= "function" then return false, "executor lacks writefile" end
    pcall(function()
        if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(CFG_DIR) then
            makefolder(CFG_DIR)
        end
    end)
    local ok, err = pcall(function()
        writefile(CFG_FILE, HttpService:JSONEncode(cfgSnapshot()))
    end)
    if not ok then return false, tostring(err) end
    return true, CFG_FILE
end

local function loadConfig()
    if type(readfile) ~= "function" or type(isfile) ~= "function" then
        return false, "executor lacks readfile/isfile"
    end
    local okExists, exists = pcall(isfile, CFG_FILE)
    if not okExists or not exists then return false, "no saved config at " .. CFG_FILE end
    local ok, d = pcall(function() return HttpService:JSONDecode(readfile(CFG_FILE)) end)
    if not ok or type(d) ~= "table" then return false, "config file unreadable" end
    applySnapshot(d)
    return true, CFG_FILE
end

-- ---- menu open / close ----
local menuOpen = true
local menuToken = 0

local function setMenu(v)
    menuOpen = v
    menuToken = menuToken + 1
    local token = menuToken
    if v then
        holder.Visible = true
        modal.Visible = true
        refreshAll()
        tween(main, TI.MED, { GroupTransparency = 0 })
        tween(animScale, TI.POP, { Scale = 1 })
        tween(glow, TI.MED, { BackgroundTransparency = 0.9 })
    else
        if SKINX.hideUI then SKINX.hideUI() end
        tween(main, TI.FAST, { GroupTransparency = 1 })
        tween(animScale, TI.FAST, { Scale = 0.95 })
        tween(glow, TI.FAST, { BackgroundTransparency = 1 })
        task.delay(0.18, function()
            if not menuOpen and token == menuToken then
                holder.Visible = false
                modal.Visible = false
            end
        end)
    end
end
closeBtn.MouseButton1Click:Connect(function() setMenu(false) end)

-- ---- dragging ----
do
    local dragging, dragStart, startPos = false, nil, nil
    dragArea.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = i.Position
            startPos = holder.Position
        end
    end)
    RL.track(UserInputService.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
            or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            holder.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end))
    RL.track(UserInputService.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

-- ---- pages ----
local pCombat = addTab("Combat", "aimbot, spinbot and silent aim", "combat")
local pVis = addTab("Visuals", "ESP, skin and sound", "eye")
local pWorld = addTab("World", "sky changer", "globe")
local pSet = addTab("Settings", "interface, theme and config", "sliders")

-- Combat
do
    local c = addCard(pCombat.left, "Aimbot", {
        text = "Aimbot", chip = "MB2",
        get = function() return cfg.Aimbot end,
        set = function(v) cfg.Aimbot = v end,
    })
    addSlider(c, "Aim FOV", 1, 90, 1,
        function() return cfg.AimAngle end,
        function(v) cfg.AimAngle = v end, "°")
    addSlider(c, "Max distance", 100, 5000, 50,
        function() return cfg.MaxDist end,
        function(v) cfg.MaxDist = v end, " studs")
    addToggle(c, "Target players in vehicles", function() return cfg.TargetVehicles end,
        function(v) cfg.TargetVehicles = v end, { quiet = true })

    local s = addCard(pCombat.left, "Spinbot", {
        get = function() return cfg.Spinbot end,
        set = function(v) cfg.Spinbot = v end,
    })
    addSlider(s, "Spin speed", 1, 60, 1,
        function() return cfg.SpinSpeed end,
        function(v) cfg.SpinSpeed = v end)

    local ar = addCard(pCombat.left, "Anti Recoil", {
        chip = "LMB",
        get = function() return cfg.AntiRecoil end,
        set = function(v)
            cfg.AntiRecoil = v
            weaponRefresh()
        end,
    })
    addSlider(ar, "Vertical strength", 0, 100, 5,
        function() return cfg.RecoilV end,
        function(v) cfg.RecoilV = v end, "%")
    addSlider(ar, "Horizontal strength", 0, 100, 5,
        function() return cfg.RecoilH end,
        function(v) cfg.RecoilH = v end, "%")

    local sa = addCard(pCombat.right, "Silent Aim", {
        get = function() return cfg.SilentAim end,
        set = function(v)
            cfg.SilentAim = v
            if v and not silentHooked then
                notify("Silent Aim", "hooks unavailable on this executor", COL.bad, true)
            end
        end,
    })
    addStatus(sa, "Hooks", function()
        if silentHooked then return "installed", COL.ok end
        return "unavailable", COL.bad
    end)
    addToggle(sa, "Show FOV circle", function() return cfg.SilentShowFOV end, function(v) cfg.SilentShowFOV = v end, { quiet = true })
    addToggle(sa, "Visible only", function() return cfg.SilentVisible end, function(v) cfg.SilentVisible = v end, { quiet = true })
    addSlider(sa, "Silent FOV", 10, 500, 5,
        function() return cfg.SilentFOV end,
        function(v) cfg.SilentFOV = v end, " px")
    addSlider(sa, "Hit chance", 1, 100, 1,
        function() return cfg.SilentChance end,
        function(v) cfg.SilentChance = v end, "%")
    addDropdown(sa, "Hit part",
        function() return SILENT.Parts end,
        function() return silentPartIdx end,
        function(i) silentPartIdx = i end)

    local wv = addCard(pCombat.right, "Recoil values")
    addStatus(wv, "Tool values zeroed", function()
        local n = weaponCount()
        if n > 0 then return tostring(n), COL.ok end
        return "0", COL.dim
    end)
    addToggle(wv, "Zero tool values", function() return cfg.ZeroValues end, function(v)
        cfg.ZeroValues = v
        weaponRefresh()
    end, { quiet = true })
end

-- Visuals
do
    local BOXSTYLES = { "Corners", "Full" }
    local COLMODES = { "Static", "Rainbow", "Health", "Team", "Visibility" }
    local TRACERS = { "Bottom", "Center", "Mouse" }

    local e = addCard(pVis.left, "ESP", {
        get = function() return cfg.ESP end,
        set = function(v) cfg.ESP = v end,
    })
    addToggle(e, "Box", function() return cfg.ESP_Box end, function(v) cfg.ESP_Box = v end, {
        quiet = true,
        swatch = {
            get = function() return BOX_COLOR end,
            cycle = function() BOX_COLOR = nextSwatch(BOX_COLOR) end,
        },
    })
    addToggle(e, "Box fill", function() return cfg.ESP_Fill end, function(v) cfg.ESP_Fill = v end, { quiet = true })
    addToggle(e, "Health bar", function() return cfg.ESP_Health end, function(v) cfg.ESP_Health = v end, { quiet = true })
    addToggle(e, "Name", function() return cfg.ESP_Name end, function(v) cfg.ESP_Name = v end, { quiet = true })
    addToggle(e, "Distance", function() return cfg.ESP_Dist end, function(v) cfg.ESP_Dist = v end, { quiet = true })
    addToggle(e, "Weapon", function() return cfg.ESP_Weapon end, function(v) cfg.ESP_Weapon = v end, { quiet = true })
    addToggle(e, "Skeleton", function() return cfg.ESP_Skel end, function(v) cfg.ESP_Skel = v end, {
        quiet = true,
        swatch = {
            get = function() return SKEL_COLOR end,
            cycle = function() SKEL_COLOR = nextSwatch(SKEL_COLOR) end,
        },
    })
    addToggle(e, "Head dot", function() return cfg.ESP_Head end, function(v) cfg.ESP_Head = v end, { quiet = true })
    addToggle(e, "Tracers", function() return cfg.ESP_Tracers end, function(v) cfg.ESP_Tracers = v end, { quiet = true })
    addToggle(e, "Off-screen arrows", function() return cfg.ESP_Arrows end, function(v) cfg.ESP_Arrows = v end, { quiet = true })
    addToggle(e, "Chams", function() return cfg.ESP_Chams end, function(v) cfg.ESP_Chams = v end)
    addToggle(e, "Distance fade", function() return cfg.ESP_Fade end, function(v) cfg.ESP_Fade = v end, { quiet = true })

    local st = addCard(pVis.right, "ESP Style")
    addDropdown(st, "Color mode",
        function() return COLMODES end,
        function() return cfg.ESP_ColorMode end,
        function(i) cfg.ESP_ColorMode = i end)
    addDropdown(st, "Box style",
        function() return BOXSTYLES end,
        function() return cfg.ESP_BoxStyle end,
        function(i) cfg.ESP_BoxStyle = i end)
    addDropdown(st, "Tracer origin",
        function() return TRACERS end,
        function() return cfg.ESP_TracerOrigin end,
        function(i) cfg.ESP_TracerOrigin = i end)
    addSlider(st, "Box fill opacity", 0, 60, 1,
        function() return cfg.ESP_FillAlpha end,
        function(v) cfg.ESP_FillAlpha = v end, "%")
    addSlider(st, "Chams opacity", 0, 100, 5,
        function() return cfg.ESP_ChamsOpacity end,
        function(v) cfg.ESP_ChamsOpacity = v end, "%")
    addSlider(st, "Arrow radius", 80, 600, 10,
        function() return cfg.ESP_ArrowRadius end,
        function(v) cfg.ESP_ArrowRadius = v end, " px")

    local r = addCard(pVis.right, "ESP Range")
    addSlider(r, "ESP max range", 100, 5000, 50,
        function() return cfg.ESP_Max end,
        function(v) cfg.ESP_Max = v end, " studs")
    addSlider(r, "Skeleton range", 50, 1000, 10,
        function() return cfg.SkelMax end,
        function(v) cfg.SkelMax = v end, " studs")

    local fv = addCard(pVis.right, "FOV Changer", {
        get = function() return cfg.FovChanger end,
        set = function(v) cfg.FovChanger = v end,
    })
    addSlider(fv, "Field of view", 30, 120, 1,
        function() return cfg.Fov end,
        function(v) cfg.Fov = v end, "°")

    local CARCOLS = {
        Color3.fromRGB(150, 120, 255),
        Color3.fromRGB(180, 80, 255),
        Color3.fromRGB(80, 139, 252),
        Color3.fromRGB(0, 220, 255),
        Color3.fromRGB(255, 110, 200),
        Color3.fromRGB(80, 220, 120),
        Color3.fromRGB(255, 70, 70),
        Color3.fromRGB(255, 255, 255),
    }
    local cr = addCard(pVis.right, "Car Chams", {
        get = function() return cfg.CarChams end,
        set = function(v) cfg.CarChams = v end,
    })
    addSwatches(cr, "Color", CARCOLS, function(c)
        RL.car.color = c
        refreshAll()
    end, function() return RL.car.color end)
    addToggle(cr, "Pulse", function() return cfg.CarPulse end, function(v) cfg.CarPulse = v end, { quiet = true })
    addToggle(cr, "Include my car", function() return cfg.CarMine end, function(v) cfg.CarMine = v end, { quiet = true })
    addSlider(cr, "Fill opacity", 0, 100, 5,
        function() return cfg.CarFill end,
        function(v) cfg.CarFill = v end, "%")
    addSlider(cr, "Range", 100, 5000, 50,
        function() return cfg.CarRange end,
        function(v) cfg.CarRange = v end, " studs")

    local k = addCard(pVis.right, "Skin and Sound")
    addStatus(k, "Skin", function()
        local e = SKINX.list[cfg.SkinIndex]
        if not e or e.id == 0 then return "original", COL.dim end
        if tungSkin then return e.name, COL.ok end
        return "not loaded", COL.warn
    end)
    addButton(k, "Open Skin Changer", function() SKINX.toggleUI() end)
    addStatus(k, "Kill sound", function()
        if killSound then return "loaded", COL.ok end
        return "not loaded", COL.warn
    end)
    addToggle(k, "Kill Sound", function() return cfg.KillSound end, function(v) cfg.KillSound = v end)
end

-- World
do
    local s = addCard(pWorld.left, "Sky", {
        get = function() return cfg.CustomSky end,
        set = function(v)
            cfg.CustomSky = v
            skyApply()
        end,
    })
    addStatus(s, "Sky state", function()
        if not cfg.CustomSky then return "off", COL.dim end
        if skyInst then return "applied", COL.ok end
        return "not loaded", COL.warn
    end)
    skyNameLabel = addDropdown(s, "Sky",
        function()
            local names = {}
            for i, e in ipairs(SKY.List) do names[i] = e.name end
            return names
        end,
        function() return skyIndex end,
        function(i)
            skyIndex = i
            cfg.CustomSky = true
            skyApply()
        end)
    addButton(s, "Next sky", function()
        skyCycle()
        refreshAll()
    end)
end

-- Settings
do
    local i = addCard(pSet.left, "Interface")
    addKeybind(i, "Menu key",
        function() return uiCfg.MenuKey end,
        function(kc) uiCfg.MenuKey = kc end,
        updateHints)
    addKeybind(i, "Next sky key",
        function() return SKY.CycleKey end,
        function(kc) SKY.CycleKey = kc end,
        updateHints)
    addToggle(i, "Notifications", function() return uiCfg.Notify end, function(v) uiCfg.Notify = v end, { quiet = true })
    addToggle(i, "Watermark", function() return uiCfg.Watermark end, function(v)
        uiCfg.Watermark = v
        wm.Visible = v
    end, { quiet = true })
    addSlider(i, "UI scale", 0.7, 1.3, 0.05,
        function() return uiCfg.Scale end,
        function(v)
            uiCfg.Scale = v
            userScale.Scale = v
        end, "x")

    local t = addCard(pSet.right, "Theme")
    addSwatches(t, "Accent color", SWATCHES, function(c)
        uiCfg.Rainbow = false
        setAccent(c)
        refreshAll()
    end)
    addToggle(t, "Rainbow accent", function() return uiCfg.Rainbow end, function(v) uiCfg.Rainbow = v end, { quiet = true })

    local cc = addCard(pSet.right, "Config")
    addButton(cc, "Save config", function()
        local ok, msg = saveConfig()
        notify("Config", ok and ("saved to " .. msg) or msg, ok and COL.ok or COL.bad, true)
    end)
    addButton(cc, "Load config", function()
        local ok, msg = loadConfig()
        notify("Config", ok and ("loaded from " .. msg) or msg, ok and COL.ok or COL.bad, true)
    end)
    addButton(cc, "Reset to defaults", function()
        applySnapshot(defaultSnap)
        notify("Config", "defaults restored", COL.warn, true)
    end)
end

-- ---- skin changer window ----
-- built inside its own function: its locals get a separate 200-locals budget (the main chunk is nearly full)
;(function()
    local setTab
    local winOpen = false
    local winToken = 0

    local win = Instance.new("CanvasGroup")
    win.Name = "SkinWin"
    win.AnchorPoint = Vector2.new(0.5, 0.5)
    win.Position = UDim2.new(0.5, 0, 0.5, 0)
    win.Size = UDim2.new(0, 620, 0, 430)
    win.BackgroundColor3 = Color3.fromRGB(13, 13, 16)
    win.BorderSizePixel = 0
    win.GroupTransparency = 1
    win.Visible = false
    win.Parent = gui
    corner(win, 8)
    local winScale = Instance.new("UIScale")
    winScale.Scale = 0.94
    winScale.Parent = win
    insetBorder(win, 7, COL.border, 1)

    -- header: accent title, underlined tabs, close
    local head = mkFrame(win, UDim2.new(1, 0, 0, 42), nil, Color3.fromRGB(16, 16, 20))
    mkFrame(head, UDim2.new(1, 0, 0, 1), UDim2.new(0, 0, 1, -1), COL.border)

    local dragZone = mkFrame(head, UDim2.new(1, -50, 1, 0), nil, COL.bg, 1)
    local title = mkLabel(dragZone, "Skin Changer", 13, Enum.Font.GothamBold, COL.accent)
    title.Size = UDim2.new(0, 130, 1, 0)
    title.Position = UDim2.new(0, 14, 0, 0)
    onAccent(function() title.TextColor3 = COL.accent end)

    local tabBtns = {}
    for i, n in ipairs({ "Outfit", "Adjust" }) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 70, 1, 0)
        b.Position = UDim2.new(0, 150 + (i - 1) * 74, 0, 0)
        b.BackgroundTransparency = 1
        b.AutoButtonColor = false
        b.Text = n
        b.Font = Enum.Font.GothamMedium
        b.TextSize = 12
        b.TextColor3 = COL.dim
        b.Parent = head
        local ul = mkFrame(b, UDim2.new(1, -10, 0, 2), UDim2.new(0, 5, 1, -3), COL.accent)
        ul.Visible = false
        onAccent(function() ul.BackgroundColor3 = COL.accent end)
        tabBtns[n] = { btn = b, ul = ul }
        b.MouseButton1Click:Connect(function() setTab(n) end)
    end

    local closeW = Instance.new("TextButton")
    closeW.Size = UDim2.new(0, 28, 0, 28)
    closeW.Position = UDim2.new(1, -38, 0.5, -14)
    closeW.BackgroundColor3 = Color3.fromRGB(22, 23, 28)
    closeW.BorderSizePixel = 0
    closeW.AutoButtonColor = false
    closeW.Text = "X"
    closeW.Font = Enum.Font.GothamBold
    closeW.TextSize = 12
    closeW.TextColor3 = COL.dim
    closeW.Parent = head
    corner(closeW, 6)
    closeW.MouseEnter:Connect(function()
        tween(closeW, TI.FAST, { BackgroundColor3 = COL.bad, TextColor3 = Color3.new(1, 1, 1) })
    end)
    closeW.MouseLeave:Connect(function()
        tween(closeW, TI.FAST, { BackgroundColor3 = Color3.fromRGB(22, 23, 28), TextColor3 = COL.dim })
    end)

    -- Outfit page: search + card grid
    local gridPage = mkFrame(win, UDim2.new(1, 0, 1, -42), UDim2.new(0, 0, 0, 42), COL.bg, 1)

    local search = Instance.new("TextBox")
    search.Size = UDim2.new(0, 220, 0, 26)
    search.Position = UDim2.new(0, 14, 0, 8)
    search.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
    search.BorderSizePixel = 0
    search.Text = ""
    search.PlaceholderText = "Search Skins"
    search.PlaceholderColor3 = COL.dim
    search.TextColor3 = COL.text
    search.TextSize = 12
    search.Font = Enum.Font.GothamMedium
    search.TextXAlignment = Enum.TextXAlignment.Left
    search.ClearTextOnFocus = false
    search.Parent = gridPage
    corner(search, 5)
    do
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 10)
        pad.PaddingRight = UDim.new(0, 10)
        pad.Parent = search
    end

    local grid = Instance.new("ScrollingFrame")
    grid.Size = UDim2.new(1, -16, 1, -48)
    grid.Position = UDim2.new(0, 8, 0, 42)
    grid.BackgroundTransparency = 1
    grid.BorderSizePixel = 0
    grid.ScrollBarThickness = 3
    grid.CanvasSize = UDim2.new(0, 0, 0, 0)
    grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
    grid.Parent = gridPage
    onAccent(function() grid.ScrollBarImageColor3 = COL.accent end)
    do
        local gl = Instance.new("UIGridLayout")
        gl.CellSize = UDim2.new(0, 104, 0, 142)
        gl.CellPadding = UDim2.new(0, 8, 0, 8)
        gl.SortOrder = Enum.SortOrder.LayoutOrder
        gl.Parent = grid
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 6)
        pad.PaddingRight = UDim.new(0, 6)
        pad.PaddingTop = UDim.new(0, 4)
        pad.PaddingBottom = UDim.new(0, 8)
        pad.Parent = grid
    end

    -- Adjust page: fit sliders for the worn skin
    local adjustPage = mkFrame(win, UDim2.new(1, 0, 1, -42), UDim2.new(0, 0, 0, 42), COL.bg, 1)
    adjustPage.Visible = false
    do
        local lay = Instance.new("UIListLayout")
        lay.Padding = UDim.new(0, 8)
        lay.SortOrder = Enum.SortOrder.LayoutOrder
        lay.Parent = adjustPage
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 18)
        pad.PaddingRight = UDim.new(0, 18)
        pad.PaddingTop = UDim.new(0, 14)
        pad.Parent = adjustPage
    end
    local adjustHint = mkLabel(adjustPage, "", 12, Enum.Font.GothamMedium, COL.dim)
    adjustHint.Size = UDim2.new(1, 0, 0, 20)
    adjustHint.LayoutOrder = 0

    local function curSkin()
        local e = SKINX.list[cfg.SkinIndex]
        if e and e.id ~= 0 then return e end
        return nil
    end

    local acard = { body = adjustPage, rows = {} }
    addSlider(acard, "Height (studs)", 1, 20, 0.1,
        function() local e = curSkin(); return e and e.height or TUNG.TargetHeight end,
        function(v)
            local e = curSkin()
            if e then
                e.height = v
                TUNG.TargetHeight = v
                SKINX.reapply()
            end
        end)
    addSlider(acard, "Yaw offset", -180, 180, 5,
        function() local e = curSkin(); return e and e.yaw or 0 end,
        function(v)
            local e = curSkin()
            if e then
                e.yaw = v
                TUNG.YawOffset = v
                SKINX.reapply()
            end
        end, "°")
    addSlider(acard, "Vertical nudge", -5, 5, 0.1,
        function() local e = curSkin(); return e and e.dy or 0 end,
        function(v)
            local e = curSkin()
            if e then
                e.dy = v
                TUNG.Offset = CFrame.new(0, v, 0)
                SKINX.reapply()
            end
        end, " studs")
    addButton(acard, "Reapply skin", function()
        if cfg.TungTung then tungApply() end
    end)

    -- cards
    local cardStrokes = {}

    local function restyle()
        for i, st in pairs(cardStrokes) do
            local sel = (cfg.SkinIndex == i)
            st.Color = sel and COL.accent or COL.border
            st.Thickness = sel and 2 or 1
        end
        local e = curSkin()
        adjustHint.Text = e and ("Fitting: " .. e.name .. "  (live, values are uncalibrated)")
            or "Pick a skin in Outfit first, Original Skin has nothing to adjust."
    end
    onAccent(restyle)

    local function initials(name)
        local out = ""
        for w in string.gmatch(name, "%S+") do
            out = out .. string.upper(string.sub(w, 1, 1))
        end
        return string.sub(out, 1, 3)
    end

    local function makeCard(i, e)
        local btn = Instance.new("TextButton")
        btn.Text = ""
        btn.AutoButtonColor = false
        btn.BackgroundColor3 = Color3.fromRGB(22, 23, 28)
        btn.BorderSizePixel = 0
        btn.LayoutOrder = i
        btn.Parent = grid
        corner(btn, 6)
        cardStrokes[i] = stroke(btn, COL.border, 1)

        -- letters sit behind the thumbnail, so a thumbnail that fails to load still leaves a readable card
        local ini = mkLabel(btn, e.id == 0 and "OFF" or initials(e.name), 22, Enum.Font.GothamBold,
            Color3.fromRGB(70, 72, 82), Enum.TextXAlignment.Center)
        ini.Size = UDim2.new(1, 0, 0, 100)
        ini.Position = UDim2.new(0, 0, 0, 5)

        if e.id ~= 0 then
            -- [thumbnail url | rbxthumb Asset type | not yet confirmed rendering in an executor gui]
            local img = Instance.new("ImageLabel")
            img.Size = UDim2.new(1, -10, 0, 100)
            img.Position = UDim2.new(0, 5, 0, 5)
            img.BackgroundTransparency = 1
            img.ScaleType = Enum.ScaleType.Fit
            img.Image = "rbxthumb://type=Asset&id=" .. string.format("%.0f", e.id) .. "&w=150&h=150"
            img.Parent = btn
        end

        local nameL = mkLabel(btn, e.name, 11, Enum.Font.GothamMedium, COL.text, Enum.TextXAlignment.Center)
        nameL.Size = UDim2.new(1, -8, 0, 28)
        nameL.Position = UDim2.new(0, 4, 0, 108)
        nameL.TextWrapped = true
        nameL.TextTruncate = Enum.TextTruncate.None
        nameL.TextYAlignment = Enum.TextYAlignment.Top

        local tagCol = e.tag or COL.dim
        mkFrame(btn, UDim2.new(1, -12, 0, 2), UDim2.new(0, 6, 1, -5), tagCol)

        btn.MouseEnter:Connect(function()
            tween(btn, TI.FAST, { BackgroundColor3 = Color3.fromRGB(30, 31, 38) })
        end)
        btn.MouseLeave:Connect(function()
            tween(btn, TI.FAST, { BackgroundColor3 = Color3.fromRGB(22, 23, 28) })
        end)
        btn.MouseButton1Click:Connect(function()
            SKINX.select(i)
        end)
    end

    local function rebuild()
        for _, c in ipairs(grid:GetChildren()) do
            if c:IsA("TextButton") then c:Destroy() end
        end
        cardStrokes = {}
        local q = string.lower(search.Text)
        for i, e in ipairs(SKINX.list) do
            if q == "" or string.find(string.lower(e.name), q, 1, true) then
                makeCard(i, e)
            end
        end
        restyle()
    end
    search:GetPropertyChangedSignal("Text"):Connect(rebuild)

    setTab = function(n)
        gridPage.Visible = (n == "Outfit")
        adjustPage.Visible = (n == "Adjust")
        for name, t in pairs(tabBtns) do
            local on = (name == n)
            t.ul.Visible = on
            t.btn.TextColor3 = on and COL.text or COL.dim
        end
        refreshAll()
    end

    -- open / close
    local function setWin(v)
        winOpen = v
        winToken = winToken + 1
        local token = winToken
        if v then
            win.Visible = true
            rebuild()
            refreshAll()
            tween(win, TI.MED, { GroupTransparency = 0 })
            tween(winScale, TI.POP, { Scale = 1 })
        else
            tween(win, TI.FAST, { GroupTransparency = 1 })
            tween(winScale, TI.FAST, { Scale = 0.95 })
            task.delay(0.18, function()
                if not winOpen and token == winToken then win.Visible = false end
            end)
        end
    end
    SKINX.toggleUI = function() setWin(not winOpen) end
    SKINX.hideUI = function() if winOpen then setWin(false) end end
    closeW.MouseButton1Click:Connect(function() setWin(false) end)

    SKINX.after = function(e)
        restyle()
        refreshAll()
        notify("Skin Changer",
            e.id == 0 and "original skin restored" or ("wearing " .. e.name),
            COL.accent)
    end

    -- drag by the header
    do
        local dragging, dragStart, startPos = false, nil, nil
        dragZone.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
                or i.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = i.Position
                startPos = win.Position
            end
        end)
        RL.track(UserInputService.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
                or i.UserInputType == Enum.UserInputType.Touch) then
                local d = i.Position - dragStart
                win.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + d.X,
                    startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end))
        RL.track(UserInputService.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
                or i.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end))
    end

    setTab("Outfit")
end)()

-- ---- input ----
RL.track(UserInputService.InputBegan:Connect(function(i, g)
    if rebinding and i.UserInputType == Enum.UserInputType.Keyboard then
        rebinding(i.KeyCode)
        return
    end
    -- the sky key is checked before the gameProcessed gate: games that bind it swallow it otherwise
    if not UserInputService:GetFocusedTextBox() then
        if i.KeyCode == SKY.CycleKey then
            skyCycle()
            refreshAll()
            return
        end
    end
    if g then return end
    if i.UserInputType == Enum.UserInputType.MouseButton2 then
        holding = true
        locked = nil
    elseif i.KeyCode == uiCfg.MenuKey then
        setMenu(not menuOpen)
    end
end))

RL.track(UserInputService.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton2 then
        holding = false
        locked = nil
    end
end))

-- ---- ui loops: fps/ping, border spin, rainbow ----
do
    local fpsAcc, fpsFrames = 0, 0
    local rainHue = 0
    RL.track(RunService.RenderStepped:Connect(function(dt)
        fpsAcc = fpsAcc + dt
        fpsFrames = fpsFrames + 1
        if fpsAcc >= 0.5 then
            local fps = math.floor(fpsFrames / fpsAcc + 0.5)
            fpsAcc, fpsFrames = 0, 0
            local ok, ping = pcall(function()
                return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
            end)
            local pingMs = (ok and type(ping) == "number") and math.floor(ping + 0.5) or 0
            local line = fps .. " fps  ·  " .. pingMs .. " ms"
            footR.Text = "v2.8  ·  " .. line
            wmLabel.Text = "RobLow  |  " .. line .. "  |  " .. #Players:GetPlayers() .. " players"
        end
        if menuOpen then
            borderGrad.Rotation = (borderGrad.Rotation + dt * 45) % 360
        end
        if uiCfg.Rainbow then
            rainHue = (rainHue + dt * 0.12) % 1
            setAccent(Color3.fromHSV(rainHue, 0.7, 1))
        end
    end))

    task.spawn(function()
        while gui.Parent do
            if menuOpen then
                for _, r in ipairs(statusRenderers) do pcall(r) end
            end
            task.wait(1)
        end
    end)
end

updateHints()
selectTab("Combat")
setMenu(true)
notify("RobLow", "ui loaded, " .. uiCfg.MenuKey.Name .. " toggles the menu", COL.accent)

pcall(function() RunService:UnbindFromRenderStep("RobLowAim") end)
RunService:BindToRenderStep("RobLowAim", Enum.RenderPriority.Camera.Value + 10, function()
    if not holding or not cfg.Aimbot then return end
    if isInVehicle(LocalPlayer) then
        locked = nil
        return
    end

    local c = cam()
    if not c then return end

    if locked and locked.Parent then
        local plr = Players:GetPlayerFromCharacter(locked.Parent)
        if not (plr and targetable(plr) and angleTo(locked) <= cfg.AimAngle * 1.5) then
            locked = closest()
        end
    else
        locked = closest()
    end

    if locked then
        c.CFrame = CFrame.new(c.CFrame.Position, locked.Position)
        local lp = locked.Parent and Players:GetPlayerFromCharacter(locked.Parent)
        if lp then
            lastLockPlr = lp
            lastLockTime = os.clock()
        end
    end
end)

RL.track(RunService.Heartbeat:Connect(function(dt)
    doSpin(dt)
end))

-- ===================== ESP RENDER =====================
function ESPX.seg(e, key, ax, ay, bx, by, col, alpha)
    local ln = ESPX.use(e, key, "Line", alpha)
    if ln then
        ln.From = Vector2.new(ax, ay)
        ln.To = Vector2.new(bx, by)
        ln.Color = col
    end
end

-- pointer on a circle around the screen center, aimed at a target that is off screen
function ESPX.arrow(e, c, vp, worldPos, col, alpha)
    local rel = c.CFrame:PointToObjectSpace(worldPos)
    local dir = Vector2.new(rel.X, -rel.Y)
    if dir.Magnitude < 1e-3 then
        dir = Vector2.new(0, 1)
    else
        dir = dir.Unit
    end
    local radius = math.min(cfg.ESP_ArrowRadius, math.min(vp.X, vp.Y) / 2 - 20)
    local p = vp / 2 + dir * radius
    local size = 13
    local perp = Vector2.new(-dir.Y, dir.X)
    local tri = ESPX.use(e, "arrow", "Triangle", alpha)
    if tri then
        tri.PointA = p + dir * size
        tri.PointB = p - dir * (size * 0.6) + perp * (size * 0.7)
        tri.PointC = p - dir * (size * 0.6) - perp * (size * 0.7)
        tri.Color = col
    end
end

-- Highlight-based chams. not confirmed rendering from the gui container on every executor.
function ESPX.chams(e, char, col)
    if not cfg.ESP_Chams then
        if e.hl and e.hl.Enabled then e.hl.Enabled = false end
        return
    end
    local hl = e.hl
    if not hl or not hl.Parent then
        if not ESPX.folder or not ESPX.folder.Parent then
            local f = Instance.new("Folder")
            f.Name = "RobLowCham"
            f.Parent = gui.Parent
            ESPX.folder = f
        end
        hl = Instance.new("Highlight")
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.OutlineTransparency = 0
        hl.Parent = ESPX.folder
        e.hl = hl
    end
    if hl.Adornee ~= char then hl.Adornee = char end
    if not hl.Enabled then hl.Enabled = true end
    hl.FillColor = col
    hl.OutlineColor = col
    hl.FillTransparency = 1 - cfg.ESP_ChamsOpacity / 100
end

-- returns true when the player passed the range gate (chams and drawings were handled)
function ESPX.player(plr, e, char, root, head, hum, c, my, vp, now)
    local isSelf = e.isSelf
    local distM = 0
    if not isSelf and my then distM = (root.Position - my.Position).Magnitude end
    if not isSelf and distM > cfg.ESP_Max then return false end

    local hpRatio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
    local alpha = 1
    if cfg.ESP_Fade and not isSelf then
        alpha = 1 - 0.65 * math.clamp(distM / math.max(cfg.ESP_Max, 1), 0, 1)
    end

    -- primary color for box, tracer, arrow, head dot and chams
    local mode = cfg.ESP_ColorMode
    local col = BOX_COLOR
    if mode == 2 then
        col = Color3.fromHSV((now * 0.25 + e.hue) % 1, 0.75, 1)
    elseif mode == 3 then
        col = Color3.fromHSV(hpRatio * 0.33, 1, 1)
    elseif mode == 4 then
        if plr.Team then col = plr.TeamColor.Color end
    elseif mode == 5 and not isSelf then
        if now - e.visT > 0.08 then
            e.visT = now
            local origin = c.CFrame.Position
            ESPX.params.FilterDescendantsInstances = { LocalPlayer.Character }
            local res = workspace:Raycast(origin, head.Position - origin, ESPX.params)
            e.vis = res == nil or res.Instance:IsDescendantOf(char)
        end
        col = e.vis and ESPX.VIS or ESPX.HID
    end

    -- skeleton, also drawn for yourself
    if cfg.ESP_Skel and (isSelf or distM <= cfg.SkelMax) then
        local skCol = isSelf and SELF_SKEL_COLOR or (mode == 1 and SKEL_COLOR or col)
        for i, pair in ipairs(BONES) do
            local a = char:FindFirstChild(pair[1])
            local b = char:FindFirstChild(pair[2])
            if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
                local sa, oa = w2s(a.Position)
                local sb, ob = w2s(b.Position)
                if oa and ob then
                    local ln = ESPX.use(e, ESPX.skKeys[i], "Line", alpha)
                    if ln then
                        ln.From = sa
                        ln.To = sb
                        ln.Color = skCol
                    end
                end
            end
        end
    end
    if isSelf then return true end

    ESPX.chams(e, char, col)

    local top, o1 = w2s(head.Position + Vector3.new(0, 0.9, 0))
    local bot, o2 = w2s(root.Position - Vector3.new(0, 2.6, 0))
    if not (o1 and o2) then
        if cfg.ESP_Arrows then
            local _, rootOn = w2s(root.Position)
            if not rootOn then ESPX.arrow(e, c, vp, root.Position, col, alpha) end
        end
        return true
    end

    local h = math.abs(top.Y - bot.Y)
    local w = math.max(h * 0.5, 4)
    local cx = (top.X + bot.X) / 2
    local x0, y0 = cx - w / 2, top.Y
    local x1, y1 = x0 + w, y0 + h

    if cfg.ESP_Box and cfg.ESP_Fill then
        local f = ESPX.use(e, "fill", "Square", (cfg.ESP_FillAlpha / 100) * alpha)
        if f then
            f.Position = Vector2.new(x0, y0)
            f.Size = Vector2.new(w, h)
            f.Color = col
        end
    end

    if cfg.ESP_Box then
        if cfg.ESP_BoxStyle == 2 then
            local pos, size = Vector2.new(x0, y0), Vector2.new(w, h)
            local ol = ESPX.use(e, "boxol", "Square", 0.8 * alpha)
            if ol then
                ol.Position = pos
                ol.Size = size
            end
            local b = ESPX.use(e, "box", "Square", alpha)
            if b then
                b.Position = pos
                b.Size = size
                b.Color = col
            end
        else
            local L = math.clamp(w * 0.3, 4, 18)
            local k = ESPX.cKeys
            ESPX.seg(e, k[1], x0, y0, x0 + L, y0, col, alpha)
            ESPX.seg(e, k[2], x0, y0, x0, y0 + L, col, alpha)
            ESPX.seg(e, k[3], x1, y0, x1 - L, y0, col, alpha)
            ESPX.seg(e, k[4], x1, y0, x1, y0 + L, col, alpha)
            ESPX.seg(e, k[5], x0, y1, x0 + L, y1, col, alpha)
            ESPX.seg(e, k[6], x0, y1, x0, y1 - L, col, alpha)
            ESPX.seg(e, k[7], x1, y1, x1 - L, y1, col, alpha)
            ESPX.seg(e, k[8], x1, y1, x1, y1 - L, col, alpha)
        end
    end

    if cfg.ESP_Health then
        local bx = x0 - 5
        local bg = ESPX.use(e, "hpbg", "Line", 0.7 * alpha)
        if bg then
            bg.From = Vector2.new(bx, y0 - 1)
            bg.To = Vector2.new(bx, y1 + 1)
        end
        local fg = ESPX.use(e, "hp", "Line", alpha)
        if fg then
            fg.From = Vector2.new(bx, y1)
            fg.To = Vector2.new(bx, y1 - h * hpRatio)
            fg.Color = Color3.fromHSV(hpRatio * 0.33, 1, 1)
        end
        if h > 50 and hpRatio < 0.999 then
            local t = ESPX.use(e, "hptext", "Text", alpha)
            if t then
                t.Text = tostring(math.floor(hum.Health + 0.5))
                t.Position = Vector2.new(bx - 12, y1 - h * hpRatio - 5)
            end
        end
    end

    if cfg.ESP_Name then
        local t = ESPX.use(e, "name", "Text", alpha)
        if t then
            t.Text = plr.DisplayName
            t.Position = Vector2.new(cx, y0 - 16)
        end
    end

    local below = y1 + 2
    if cfg.ESP_Dist then
        local t = ESPX.use(e, "dist", "Text", alpha)
        if t then
            t.Text = "[" .. math.floor(distM) .. "m]"
            t.Position = Vector2.new(cx, below)
        end
        below = below + 13
    end

    if cfg.ESP_Weapon then
        local tool = char:FindFirstChildOfClass("Tool")
        if tool then
            local t = ESPX.use(e, "weapon", "Text", alpha)
            if t then
                t.Text = tool.Name
                t.Position = Vector2.new(cx, below)
            end
        end
    end

    if cfg.ESP_Head then
        local hs, hon = w2s(head.Position)
        if hon then
            local ring = ESPX.use(e, "head", "Circle", alpha)
            if ring then
                ring.Position = hs
                ring.Radius = math.clamp(h * 0.07, 2, 12)
                ring.Color = col
            end
        end
    end

    if cfg.ESP_Tracers then
        local ln = ESPX.use(e, "tracer", "Line", 0.9 * alpha)
        if ln then
            ln.From = ESPX.tfrom
            ln.To = Vector2.new(cx, y1)
            ln.Color = col
        end
    end
    return true
end

function ESPX.render()
    ESPX.frame = ESPX.frame + 1
    local frame = ESPX.frame
    local c = cam()
    local my = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local now = os.clock()
    local vp = c and c.ViewportSize or Vector2.new(1920, 1080)

    local origin = cfg.ESP_TracerOrigin
    if origin == 2 then
        ESPX.tfrom = vp / 2
    elseif origin == 3 then
        ESPX.tfrom = UserInputService:GetMouseLocation()
    else
        ESPX.tfrom = Vector2.new(vp.X / 2, vp.Y)
    end

    for plr, e in pairs(drawings) do
        local active = false
        if cfg.ESP and c and alive(plr) then
            local char = plr.Character
            local root = char:FindFirstChild("HumanoidRootPart")
            local head = char:FindFirstChild("Head") or root
            local hum = char:FindFirstChildOfClass("Humanoid")
            if root and head and hum then
                active = ESPX.player(plr, e, char, root, head, hum, c, my, vp, now)
            end
        end
        -- hide whatever this player did not draw this frame
        for key, d in pairs(e.o) do
            if e.seen[key] ~= frame and d.Visible then d.Visible = false end
        end
        if not active and e.hl and e.hl.Enabled then e.hl.Enabled = false end
    end
end

RL.track(RunService.RenderStepped:Connect(ESPX.render))

-- ===================== CAR CHAMS =====================
-- translucent glowing vehicles, visible through walls. a vehicle is the outermost Model around a Seat or VehicleSeat.
-- Roblox draws at most 31 Highlights at once and player chams use some of them, so only the nearest cars get one.
-- [highlight rendering from the gui container | not yet confirmed on every executor]
do
    local CAR = RL.car
    local MAX_CARS = 8    -- highlights used at most, nearest first. uncalibrated
    local MAX_SIZE = 120  -- studs; a Model bigger than this on any axis is the map, not a car. uncalibrated
    local lastPass = 0
    local folder = nil
    local scanning = false

    local function tooBig(m)
        local ok, size = pcall(function() return m:GetExtentsSize() end)
        return not ok or size.X > MAX_SIZE or size.Y > MAX_SIZE or size.Z > MAX_SIZE
    end

    local function vehicleOf(seat)
        local m = seat:FindFirstAncestorOfClass("Model")
        if not m then return nil end
        while m.Parent and m.Parent:IsA("Model") and not tooBig(m.Parent) do
            m = m.Parent
        end
        if m:FindFirstChildOfClass("Humanoid") then return nil end
        if tooBig(m) then return nil end
        return m
    end

    local function modelOf(seat)
        local m = CAR.of[seat]
        if m == nil or (m and not m.Parent) then
            m = vehicleOf(seat) or false
            CAR.of[seat] = m
        end
        return m
    end

    local function addSeat(inst)
        if inst:IsA("Seat") or inst:IsA("VehicleSeat") then CAR.seats[inst] = true end
    end

    -- one chunked sweep the first time it is switched on, DescendantAdded keeps it current after that
    local function scan()
        local n = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            addSeat(d)
            n = n + 1
            if n % 3000 == 0 then task.wait() end
        end
    end
    RL.track(workspace.DescendantAdded:Connect(addSeat))

    local function clear()
        for m, hl in pairs(CAR.hl) do
            pcall(function() hl:Destroy() end)
            CAR.hl[m] = nil
        end
    end

    local function pass()
        local c = cam()
        if not c then return end
        local camPos = c.CFrame.Position

        local mine = nil
        if not cfg.CarMine then
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local sp = hum and hum.SeatPart
            if sp then mine = modelOf(sp) end
        end

        local cars, seen = {}, {}
        for seat in pairs(CAR.seats) do
            if not seat.Parent then
                CAR.seats[seat] = nil
            else
                local m = modelOf(seat)
                if m and m ~= mine and not seen[m] then
                    seen[m] = true
                    local ok, pos = pcall(function() return m:GetPivot().Position end)
                    if ok then
                        local d = (pos - camPos).Magnitude
                        if d <= cfg.CarRange then cars[#cars + 1] = { m = m, d = d } end
                    end
                end
            end
        end
        table.sort(cars, function(a, b) return a.d < b.d end)

        local want = {}
        for i = 1, math.min(#cars, MAX_CARS) do want[cars[i].m] = true end

        for m, hl in pairs(CAR.hl) do
            if not want[m] or not m.Parent then
                pcall(function() hl:Destroy() end)
                CAR.hl[m] = nil
            end
        end
        for m in pairs(want) do
            if not CAR.hl[m] then
                if not folder or not folder.Parent then
                    folder = Instance.new("Folder")
                    folder.Name = "RobLowCar"
                    folder.Parent = gui.Parent
                end
                local hl = Instance.new("Highlight")
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                hl.OutlineTransparency = 0
                hl.Adornee = m
                hl.Parent = folder
                CAR.hl[m] = hl
            end
        end
    end

    RL.track(RunService.RenderStepped:Connect(function()
        if not cfg.CarChams then
            if next(CAR.hl) then clear() end
            return
        end
        if not scanning then
            scanning = true
            task.spawn(scan)
        end
        local now = os.clock()
        if now - lastPass >= 0.3 then
            lastPass = now
            pass()
        end
        local ft = 1 - cfg.CarFill / 100
        if cfg.CarPulse then ft = math.clamp(ft + 0.12 * math.sin(now * 2.2), 0, 1) end
        local outline = CAR.color:Lerp(Color3.new(1, 1, 1), 0.45)
        for _, hl in pairs(CAR.hl) do
            hl.FillColor = CAR.color
            hl.OutlineColor = outline
            hl.FillTransparency = ft
        end
    end))

    CAR.destroy = function()
        clear()
        if folder then pcall(function() folder:Destroy() end) end
    end
end

-- ===================== UNLOAD =====================
-- called by the next execution of this script (see the top of the file)
RL.env.RobLowUnload = function()
    for _, c in ipairs(RL.conns) do
        pcall(function() c:Disconnect() end)
    end
    RL.conns = {}
    pcall(function() RunService:UnbindFromRenderStep("RobLowAim") end)
    pcall(function() RunService:UnbindFromRenderStep("RobLowRecoil") end)
    pcall(function() RunService:UnbindFromRenderStep("RobLowFov") end)
    if RL.fovRestore then pcall(RL.fovRestore) end
    -- the silent aim hooks cannot be removed, so they are starved: no target means they pass everything through
    sTargetPos = nil
    sTargetPart = nil
    silentHooked = false
    for plr in pairs(drawings) do clearPlr(plr) end
    if fovCircle then pcall(function() fovCircle:Remove() end) end
    if ESPX.folder then pcall(function() ESPX.folder:Destroy() end) end
    if RL.car.destroy then pcall(RL.car.destroy) end
    cfg.AntiRecoil = false
    pcall(weaponRefresh)
    pcall(tungRemove)
    pcall(skyRemoveOurs)
    pcall(skyRestore)
    if killSound then pcall(function() killSound:Destroy() end) end
    pcall(function() gui:Destroy() end)
end

print("[RobLow] loaded — aimbot, ESP, spinbot, Tung Tung skin, kill sound, sky, silent aim, anti recoil (ui 2.0)")
