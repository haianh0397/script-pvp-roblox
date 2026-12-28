-- c:\Users\haian\Downloads\pvp mobile\bloxfruits_pvp.lua
-- Language: Luau | Target: Blox Fruits (PC & Mobile) | Self-contained PvP, Targeting, ESP, Teleport, FPS Boost & i18n Panel

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

-- Wait for Blox Fruits loading screen to finish ("Pick A Side!" visible or already in-game)
local State
local DefaultAutoTeam = (typeof(getgenv) == "function" and getgenv().AutoTeam) or "Pirates" -- "Pirates" | "Marines" | "Off"
do
    local remotes = ReplicatedStorage:WaitForChild("Remotes", 15)

    local function IsReadyForUI()
        if LocalPlayer.Team then return true end
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then return false end
        for _, desc in ipairs(pg:GetDescendants()) do
            if (desc:IsA("TextButton") or desc:IsA("ImageButton") or desc:IsA("TextLabel")) and desc.Visible then
                local n = string.lower(desc.Name)
                local txt = (desc:IsA("TextButton") or desc:IsA("TextLabel")) and string.lower(desc.Text) or ""
                if string.find(n, "pirate", 1, true) or string.find(n, "marine", 1, true)
                    or string.find(txt, "pirates", 1, true) or string.find(txt, "marines", 1, true) then
                    return true
                end
            end
        end
        return false
    end

    local t0 = os.clock()
    while not IsReadyForUI() and (os.clock() - t0) < 8 do
        task.wait(0.2)
    end

    -- ========================================================================
    -- 0. KEY SYSTEM (Online HWID-locked verification: 1 Key = 1 Device)
    -- ========================================================================
    local DefaultKeyServer = "https://script-pvp-roblox.onrender.com"
    local KeyExpiresAt = nil -- nil = Lifetime, number = unix timestamp
    local KeyServerOffset = 0
    local LastVerifyReason = ""

    local function GetDeviceHWID()
        local hwid = ""
        if typeof(gethwid) == "function" then
            pcall(function() hwid = tostring(gethwid() or "") end)
        end
        if hwid == "" then
            pcall(function()
                hwid = tostring(game:GetService("RbxAnalyticsService"):GetClientId() or "")
            end)
        end
        if hwid == "" and typeof(readfile) == "function" then
            pcall(function()
                local saved = readfile("bf_pvp_hwid.txt")
                if type(saved) == "string" and saved ~= "" then
                    hwid = saved
                end
            end)
        end
        if hwid == "" then
            hwid = "DEV-" .. tostring(LocalPlayer.UserId) .. "-" .. game:GetService("HttpService"):GenerateGUID(false)
            if typeof(writefile) == "function" then
                pcall(writefile, "bf_pvp_hwid.txt", hwid)
            end
        end
        return hwid
    end

    local function IsValidKey(k)
        if type(k) ~= "string" or k == "" then
            LastVerifyReason = ""
            return false
        end
        local serverUrl = (typeof(getgenv) == "function" and getgenv().KeyServerUrl) or DefaultKeyServer
        local hwid = GetDeviceHWID()

        local ok, res = pcall(function()
            local HttpService = game:GetService("HttpService")
            local raw = game:HttpGet(
                serverUrl .. "/api/verify?key=" .. HttpService:UrlEncode(k) .. "&hwid=" .. HttpService:UrlEncode(hwid)
            )
            return HttpService:JSONDecode(raw)
        end)
        if ok and type(res) == "table" and res.valid == true then
            KeyExpiresAt = res.expires_at
            if type(res.server_time) == "number" then
                KeyServerOffset = res.server_time - os.time()
            end
            if typeof(writefile) == "function" then
                pcall(writefile, "bf_pvp_key.txt", k)
            end
            LastVerifyReason = ""
            return true
        end
        if ok and type(res) == "table" and res.reason then
            LastVerifyReason = "Lỗi: " .. tostring(res.reason)
        else
            LastVerifyReason = "Lỗi kết nối server Key!"
        end
        return false
    end

    local providedKey = (typeof(getgenv) == "function" and getgenv().Key) or ""
    if providedKey == "" and typeof(readfile) == "function" then
        local ok, saved = pcall(readfile, "bf_pvp_key.txt")
        if ok and type(saved) == "string" then
            providedKey = string.gsub(saved, "%s+", "")
        end
    end
    if not IsValidKey(providedKey) then
        local unlocked = false
        local keyGui = Instance.new("ScreenGui")
        keyGui.Name = "BF_PvP_KeyGate"
        keyGui.ResetOnSpawn = false
        keyGui.IgnoreGuiInset = true
        keyGui.Parent = (typeof(gethui) == "function" and select(2, pcall(gethui))) or CoreGui or LocalPlayer:WaitForChild("PlayerGui")

        local box = Instance.new("Frame")
        box.Size = UDim2.new(0, 300, 0, 165)
        box.Position = UDim2.new(0.5, -150, 0.5, -82)
        box.BackgroundColor3 = Color3.fromRGB(17, 20, 28)
        box.Parent = keyGui
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 12)
        local st = Instance.new("UIStroke", box)
        st.Color = Color3.fromRGB(55, 115, 200)
        st.Thickness = 1.4

        local title = Instance.new("TextLabel")
        title.Size = UDim2.new(1, -20, 0, 32)
        title.Position = UDim2.new(0, 10, 0, 8)
        title.BackgroundTransparency = 1
        title.Font = Enum.Font.GothamBold
        title.TextSize = 14
        title.TextColor3 = Color3.fromRGB(235, 240, 250)
        title.Text = "Key Verification  |  Blox Fruits PvP"
        title.Parent = box

        local input = Instance.new("TextBox")
        input.Size = UDim2.new(1, -24, 0, 36)
        input.Position = UDim2.new(0, 12, 0, 48)
        input.BackgroundColor3 = Color3.fromRGB(26, 30, 42)
        input.Font = Enum.Font.GothamMedium
        input.TextSize = 13
        input.TextColor3 = Color3.fromRGB(240, 245, 255)
        input.PlaceholderText = "Paste Key (PVP-...)..."
        input.Text = ""
        input.ClearTextOnFocus = false
        input.Parent = box
        Instance.new("UICorner", input).CornerRadius = UDim.new(0, 8)

        local status = Instance.new("TextLabel")
        status.Size = UDim2.new(1, -24, 0, 18)
        status.Position = UDim2.new(0, 12, 0, 88)
        status.BackgroundTransparency = 1
        status.Font = Enum.Font.Gotham
        status.TextSize = 11
        status.TextColor3 = Color3.fromRGB(255, 110, 120)
        status.Text = LastVerifyReason
        status.Parent = box

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -24, 0, 36)
        btn.Position = UDim2.new(0, 12, 0, 114)
        btn.BackgroundColor3 = Color3.fromRGB(55, 115, 200)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 13
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Text = "Verify Key / Xác Nhận"
        btn.Parent = box
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

        btn.MouseButton1Click:Connect(function()
            local entered = string.gsub(input.Text or "", "%s+", "")
            if IsValidKey(entered) then
                if typeof(getgenv) == "function" then
                    getgenv().Key = entered
                end
                unlocked = true
                keyGui:Destroy()
            else
                status.Text = (LastVerifyReason ~= "" and LastVerifyReason) or "Invalid Key / Sai Key!"
            end
        end)

        while not unlocked do
            task.wait(0.15)
        end
    end

    -- Expose key expiry to UI
    if typeof(getgenv) == "function" then
        getgenv().__BF_KEY_EXPIRES_AT = KeyExpiresAt
        getgenv().__BF_KEY_SERVER_OFFSET = KeyServerOffset
    end
    local function GetLiveQuestPos(q)
    local npcs = Workspace:FindFirstChild("NPCs")
    if npcs then
        local mob = FindNearestMob(q.Mob)
        local anchor = (mob and mob:FindFirstChild("HumanoidRootPart") and mob.HumanoidRootPart.Position) or q.QPos
        local bestPos, bestDist = nil, 1500
        for _, npc in ipairs(npcs:GetChildren()) do
            local lower = string.lower(npc.Name)
            if string.find(lower, "quest", 1, true) or string.find(lower, "giver", 1, true) then
                local nRoot = npc:FindFirstChild("HumanoidRootPart") or npc:FindFirstChild("Head")
                if nRoot then
                    local d = (nRoot.Position - anchor).Magnitude
                    if d < bestDist then
                        bestDist = d
                        bestPos = nRoot.Position
                    end
                end
            end
        end
        if bestPos then return bestPos end
    end
    return q.QPos
end

local LastQuestTick = 0
task.spawn(function()
        task.wait(0.8)
        local commF = remotes and remotes:FindFirstChild("CommF_")
        while not LocalPlayer.Team do
            local mode = State and State.AutoTeam or DefaultAutoTeam
            if (mode == "Pirates" or mode == "Marines") and commF then
                pcall(function()
                    commF:InvokeServer("SetTeam", mode)
                end)
            end
            task.wait(0.5)
        end
    end)
end

local Camera = Workspace.CurrentCamera

-- ============================================================================
-- 1. LOCALIZATION (EN / VI)
-- ============================================================================
local Strings = {
    EN = {
        Title = "Blox Fruits PvP  |  PC & Mobile",
        TabAim = "Aim",
        TabPvP = "PvP",
        TabESP = "ESP",
        TabFarm = "Farm",
        TabTP = "TP",
        TabSettings = "Settings",

        AimEnabled = "Camera Auto-Aim",
        SilentRedirect = "Skill / Mouse Redirect",
        AimMode = "Aim Mode",
        AimPart = "Target Part",
        ShowFOV = "Show FOV Circle",
        FOVRadius = "FOV Radius",
        Smoothness = "Smoothness",
        Prediction = "Velocity Prediction",
        ProjectileSpeed = "Projectile Speed",
        WallCheck = "Wall Check",
        TeamCheck = "Team / Ally Check",

        ShowTargetHUD = "Target Info HUD",
        AutoBuso = "Auto Buso (Aura)",
        AutoKen = "Auto Ken (Observation)",
        AutoRaceV3 = "Auto Race V3 Ability",
        SpeedBoost = "Speed Boost (Fast Run)",
        WalkSpeedValue = "Run Speed",

        ESPEnabled = "Player ESP Master",
        ESPBox = "Highlight Character",
        ESPName = "Show Name & Level",
        ESPHealth = "Show Health %",
        ESPDistance = "Show Distance",
        ESPTracers = "Tracers (If Supported)",
        ESPHideAllies = "Hide Allies in ESP",

        AutoFarmLevel = "Auto Farm Level",
        AutoFarmMastery = "Auto Farm Mastery",
        AutoBone = "Auto Farm Bone (Sea 3)",
        AutoRandomBone = "Auto Random Bone",
        FarmWeapon = "Farm Weapon",
        MasteryWeapon = "Mastery Weapon",
        MasteryKillHP = "Mastery Switch HP %",
        BringMobs = "Bring Mobs",
        FastAttack = "Fast Attack",
        FarmHeight = "Hover Height",

        TPSelected = "Selected",
        TPNone = "None",
        TPRefresh = "Refresh Player List",
        TPTween = "Tween Teleport (Safe)",
        TPStop = "Stop Teleport",
        TPInstant = "Instant Teleport",
        TPSpeed = "Tween Speed",

        FPSBoost = "FPS Boost (Low Graphics)",
        AutoTeam = "Auto Team",
        Language = "Language",
        SafeMode = "Safe Mode (Humanized)",
        AntiKick = "Anti-Kick / Remote Guard",
        AntiAFK = "Anti-AFK",
        Unload = "Unload & Clean Up",

        TargetNone = "Target: None",
        KeybindHint = "PC Toggle: Ctrl / RightShift / Insert",
    },
    VI = {
        Title = "Blox Fruits PvP  |  PC & Mobile",
        TabAim = "Ngắm",
        TabPvP = "PvP",
        TabESP = "ESP",
        TabFarm = "Farm",
        TabTP = "TP",
        TabSettings = "Cài Đặt",

        AimEnabled = "Tự Động Ngắm (Camera)",
        SilentRedirect = "Chuyển Hướng Chiêu / Chuột",
        AimMode = "Kiểu Ngắm",
        AimPart = "Vị Trí Ngắm",
        ShowFOV = "Hiện Vòng FOV",
        FOVRadius = "Bán Kính FOV",
        Smoothness = "Độ Mượt",
        Prediction = "Dự Đoán Hướng Chạy",
        ProjectileSpeed = "Tốc Độ Đạn / Chiêu",
        WallCheck = "Kiểm Tra Tường",
        TeamCheck = "Tránh Đồng Đội",

        ShowTargetHUD = "Hiện Thanh Mục Tiêu",
        AutoBuso = "Tự Bật Haki Vũ Trang",
        AutoKen = "Tự Bật Haki Quan Sát",
        AutoRaceV3 = "Tự Bật Tộc V3",
        SpeedBoost = "Chạy Nhanh",
        WalkSpeedValue = "Tốc Độ Chạy",

        ESPEnabled = "Bật ESP Người Chơi",
        ESPBox = "Viền Sáng Nhân Vật",
        ESPName = "Hiện Tên & Level",
        ESPHealth = "Hiện % Máu",
        ESPDistance = "Hiện Khoảng Cách",
        ESPTracers = "Đường Kẻ (Nếu Hỗ Trợ)",
        ESPHideAllies = "Ẩn Đồng Đội Trong ESP",

        AutoFarmLevel = "Auto Farm Level",
        AutoFarmMastery = "Auto Farm Mastery (Trái/Súng)",
        AutoBone = "Auto Farm Bone (Sea 3)",
        AutoRandomBone = "Auto Đổi Bone (Death King)",
        FarmWeapon = "Vũ Khí Đánh Quái",
        MasteryWeapon = "Vũ Khí Lấy Mastery",
        MasteryKillHP = "% Máu Đổi Chiêu Mastery",
        BringMobs = "Gom Quái",
        FastAttack = "Đánh Nhanh",
        FarmHeight = "Độ Cao Bay Trên Đầu",

        TPSelected = "Đã Chọn",
        TPNone = "Chưa Chọn",
        TPRefresh = "Làm Mới Danh Sách",
        TPTween = "Bay Tới Người Chơi (An Toàn)",
        TPStop = "Dừng Bay",
        TPInstant = "Dịch Chuyển Tức Thì",
        TPSpeed = "Tốc Độ Bay",

        FPSBoost = "Giảm Lag / Tăng FPS",
        AutoTeam = "Tự Chọn Phe",
        Language = "Ngôn Ngữ",
        SafeMode = "Chế Độ An Toàn",
        AntiKick = "Chống Kick / Bảo Vệ Remote",
        AntiAFK = "Chống Treo Máy (AFK)",
        Unload = "Tắt & Dọn Sạch Script",

        TargetNone = "Mục Tiêu: Không",
        KeybindHint = "Phím Tắt PC: Ctrl / RightShift / Insert",
    }
}

-- ============================================================================
-- 2. STATE & CONFIGURATION
-- ============================================================================
State = {
    Unloaded = false,
    ActiveTab = "Aim",
    Language = "VI",

    -- Targeting
    AimEnabled = false,
    SilentRedirect = false,
    AimMode = "Closest", -- "Closest" (360 deg anywhere) | "FOV"
    AimPart = "HumanoidRootPart",
    FOVRadius = 140,
    ShowFOV = true,
    Smoothness = 0.25,
    Prediction = true,
    ProjectileSpeed = 350,
    MaxDistance = 1500,
    WallCheck = false,
    TeamCheck = true,
    IgnoreSafeZone = true,

    -- PvP Utilities
    ShowTargetHUD = true,
    AutoBuso = false,
    AutoKen = false,
    AutoRaceV3 = false,
    SpeedBoost = false,
    WalkSpeedValue = 85,

    -- Player ESP
    ESPEnabled = false,
    ESPBox = true,
    ESPName = true,
    ESPHealth = true,
    ESPDistance = true,
    ESPTracers = false,
    ESPHideAllies = false,

    -- Farm Level, Mastery & Bone
    AutoFarmLevel = false,
    AutoFarmMastery = false,
    AutoBone = false,
    AutoRandomBone = false,
    FarmWeapon = "Melee",      -- "Melee" | "Sword" | "Blox Fruit" | "Gun"
    MasteryWeapon = "Blox Fruit", -- "Blox Fruit" | "Gun"
    MasteryKillHP = 25,
    BringMobs = true,
    FastAttack = true,
    FarmHeight = 28,

    -- Teleport
    SelectedTPPlayer = nil,
    TweenSpeed = 300,
    IsTweening = false,

    -- Settings & Hygiene
    FPSBoost = false,
    FPSAppliedOnce = false,
    AutoTeam = DefaultAutoTeam,
    SafeMode = true,
    AntiKick = true,
    AntiAFK = true,
}

local Connections = {}
local Drawings = {}
local ESPObjects = {}
local LocalizeCallbacks = {}
local CurrentTarget = nil
local LastBusoTick = 0
local LastKenTick = 0
local LastV3Tick = 0

local function T(key)
    local langTable = Strings[State.Language] or Strings.EN
    return langTable[key] or Strings.EN[key] or key
end

local function RegisterLocalize(fn)
    table.insert(LocalizeCallbacks, fn)
    fn()
end

local function RefreshLanguage()
    for _, fn in ipairs(LocalizeCallbacks) do
        pcall(fn)
    end
end

local function AddConnection(conn)
    if conn then
        table.insert(Connections, conn)
    end
    return conn
end

-- ============================================================================
-- 3. SAFETY / ANTI-DETECTION HYGIENE LAYER
-- ============================================================================
local function GetSafeGuiParent()
    if typeof(gethui) == "function" then
        local ok, res = pcall(gethui)
        if ok and res then return res end
    end
    local ok, cg = pcall(function() return CoreGui end)
    if ok and cg then return cg end
    return LocalPlayer:WaitForChild("PlayerGui")
end

-- World-attached Billboards render reliably in CoreGui or PlayerGui (not hidden gethui containers)
local function GetWorldGuiParent()
    local ok, cg = pcall(function()
        if CoreGui and CoreGui:FindFirstChild("RobloxGui") then
            return CoreGui
        end
        return CoreGui
    end)
    if ok and cg then return cg end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local function ProtectGui(gui)
    if typeof(syn) == "table" and typeof(syn.protect_gui) == "function" then
        pcall(syn.protect_gui, gui)
    elseif typeof(protectgui) == "function" then
        pcall(protectgui, gui)
    end
end

-- Anti-AFK
AddConnection(LocalPlayer.Idled:Connect(function()
    if not State.Unloaded and State.AntiAFK then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end
end))

local OriginalNamecall = nil
local OriginalIndex = nil
local HookInstalled = false

local BlockedRemoteKeywords = {
    "ban", "kick", "flag", "report", "cheat", "exploit", "detect", "anticheat", "ac_"
}

local function IsSuspiciousRemote(name)
    local lower = string.lower(tostring(name))
    for _, kw in ipairs(BlockedRemoteKeywords) do
        if string.find(lower, kw, 1, true) then
            return true
        end
    end
    return false
end

local function InstallHooks()
    if HookInstalled then return end
    if typeof(hookmetamethod) ~= "function" or typeof(getnamecallmethod) ~= "function" then
        return
    end

    local ok = pcall(function()
        OriginalNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            if State.Unloaded then
                return OriginalNamecall(self, ...)
            end

            local method = getnamecallmethod()
            local caller = typeof(checkcaller) == "function" and checkcaller() or false

            if not caller and State.AntiKick then
                if method == "Kick" and self == LocalPlayer then
                    return nil
                end
                if (method == "FireServer" or method == "InvokeServer") and typeof(self) == "Instance" then
                    if IsSuspiciousRemote(self.Name) then
                        return nil
                    end
                end
            end

            if not caller and State.SilentRedirect and CurrentTarget and CurrentTarget.Character then
                local part = CurrentTarget.Character:FindFirstChild(State.AimPart)
                    or CurrentTarget.Character:FindFirstChild("HumanoidRootPart")
                if part and (method == "FireServer" or method == "InvokeServer") then
                    local aimPos = part.Position + (part.AssemblyLinearVelocity * 0.08)
                    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                    local args = { ... }
                    local modified = false
                    for i, v in ipairs(args) do
                        if typeof(v) == "Vector3" then
                            if v.Magnitude > 0.01 and v.Magnitude <= 1.05 and myRoot then
                                -- Direction vector
                                args[i] = (aimPos - myRoot.Position).Unit
                                modified = true
                            elseif v.Magnitude > 1.05 then
                                -- World position vector
                                args[i] = aimPos
                                modified = true
                            end
                        elseif typeof(v) == "CFrame" then
                            args[i] = CFrame.new(aimPos)
                            modified = true
                        end
                    end
                    if modified then
                        return OriginalNamecall(self, unpack(args))
                    end
                end
            end

            return OriginalNamecall(self, ...)
        end))

        OriginalIndex = hookmetamethod(game, "__index", newcclosure(function(self, key)
            if not State.Unloaded and State.SilentRedirect and CurrentTarget and CurrentTarget.Character then
                local caller = typeof(checkcaller) == "function" and checkcaller() or false
                if not caller and self:IsA("Mouse") and (key == "Hit" or key == "Target" or key == "UnitRay") then
                    local part = CurrentTarget.Character:FindFirstChild(State.AimPart)
                        or CurrentTarget.Character:FindFirstChild("HumanoidRootPart")
                    if part then
                        local aimPos = part.Position + (part.AssemblyLinearVelocity * 0.08)
                        if key == "Hit" then
                            return CFrame.new(aimPos)
                        elseif key == "Target" then
                            return part
                        elseif key == "UnitRay" then
                            local origin = (LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") and LocalPlayer.Character.HumanoidRootPart.Position) or Camera.CFrame.Position
                            return Ray.new(origin, (aimPos - origin).Unit)
                        end
                    end
                end
            end
            return OriginalIndex(self, key)
        end))
    end)

    if ok then
        HookInstalled = true
    end
end

InstallHooks()

-- ============================================================================
-- 4. FPS BOOST ENGINE
-- ============================================================================
local function OptimizeInstanceForFPS(obj)
    if not State.FPSBoost then return end
    if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
        pcall(function() obj.Enabled = false end)
    elseif obj:IsA("Explosion") then
        pcall(function() obj.Visible = false end)
    elseif obj:IsA("PostEffect") then
        pcall(function() obj.Enabled = false end)
    elseif obj:IsA("Decal") or obj:IsA("Texture") then
        if not obj:IsDescendantOf(Players) then
            pcall(function() obj.Transparency = 1 end)
        end
    elseif obj:IsA("BasePart") then
        local model = obj:FindFirstAncestorOfClass("Model")
        if not (model and Players:GetPlayerFromCharacter(model)) then
            pcall(function()
                obj.Material = Enum.Material.SmoothPlastic
                obj.Reflectance = 0
                obj.CastShadow = false
            end)
        end
    end
end

local function ApplyFPSBoost(enabled)
    if not enabled then return end
    pcall(function()
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        Lighting.Brightness = 1
    end)
    pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    end)
    pcall(function()
        local terrain = Workspace:FindFirstChildOfClass("Terrain")
        if terrain then
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 0
        end
    end)
    for _, v in ipairs(Lighting:GetChildren()) do
        OptimizeInstanceForFPS(v)
    end
    for _, v in ipairs(Workspace:GetDescendants()) do
        OptimizeInstanceForFPS(v)
    end
    if not State.FPSAppliedOnce then
        State.FPSAppliedOnce = true
        AddConnection(Workspace.DescendantAdded:Connect(function(desc)
            if State.FPSBoost and not State.Unloaded then
                OptimizeInstanceForFPS(desc)
            end
        end))
    end
end

-- ============================================================================
-- 5. TARGETING & COMBAT HELPERS
-- ============================================================================
local function IsAlly(player)
    if not State.TeamCheck then return false end
    if player == LocalPlayer then return true end
    if LocalPlayer.Team and player.Team and LocalPlayer.Team == player.Team then
        if LocalPlayer.Team.Name == "Marines" then
            return true
        end
    end
    local allies = LocalPlayer:FindFirstChild("Allies")
        or (LocalPlayer:FindFirstChild("Data") and LocalPlayer.Data:FindFirstChild("Allies"))
    if allies and allies:FindFirstChild(player.Name) then
        return true
    end
    return false
end

local function IsValidTarget(player)
    if not player or player == LocalPlayer then return false end
    local char = player.Character
    if not char then return false end

    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 then return false end

    if State.IgnoreSafeZone and char:FindFirstChildOfClass("ForceField") then
        return false
    end

    if IsAlly(player) then return false end

    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if myRoot then
        local dist = (root.Position - myRoot.Position).Magnitude
        if dist > State.MaxDistance then return false end
    end

    return true
end

local function HasLineOfSight(targetPart)
    if not State.WallCheck then return true end
    local origin = Camera.CFrame.Position
    local direction = targetPart.Position - origin

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignoreList = { Camera }
    if LocalPlayer.Character then
        table.insert(ignoreList, LocalPlayer.Character)
    end
    params.FilterDescendantsInstances = ignoreList

    local result = Workspace:Raycast(origin, direction, params)
    if not result then return true end
    return result.Instance:IsDescendantOf(targetPart.Parent)
end

local function GetPredictedPosition(part)
    local pos = part.Position
    if not State.Prediction then return pos end

    local vel = part.AssemblyLinearVelocity
    if vel.Magnitude < 1 then return pos end

    local dist = (pos - Camera.CFrame.Position).Magnitude
    local speed = math.max(State.ProjectileSpeed, 50)
    local timeToHit = math.clamp(dist / speed, 0, 0.85)
    return pos + (vel * timeToHit)
end

local function AcquireTarget()
    local screenCenter = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local bestPlayer = nil
    local bestScore = (State.AimMode == "Closest") and math.huge or State.FOVRadius

    for _, player in ipairs(Players:GetPlayers()) do
        if IsValidTarget(player) then
            local char = player.Character
            local part = char:FindFirstChild(State.AimPart) or char:FindFirstChild("HumanoidRootPart")
            if part and HasLineOfSight(part) then
                if State.AimMode == "Closest" then
                    local dist = myRoot and (part.Position - myRoot.Position).Magnitude or (part.Position - Camera.CFrame.Position).Magnitude
                    if dist < bestScore then
                        bestScore = dist
                        bestPlayer = player
                    end
                else
                    local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
                    if onScreen and screenPos.Z > 0 then
                        local mag = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                        if mag <= bestScore then
                            bestScore = mag
                            bestPlayer = player
                        end
                    end
                end
            end
        end
    end

    return bestPlayer
end

-- ============================================================================
-- 6. BLOX FRUITS PVP ABILITIES, SPEED BOOST & TELEPORT
-- ============================================================================
local function GetCommRemote()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    if not remotes then return nil end
    return remotes:FindFirstChild("CommF_") or remotes:FindFirstChild("CommE")
end

local function MaintainCombatBuffs(now)
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return end

    local comm = GetCommRemote()

    if State.AutoBuso and (now - LastBusoTick) > 3.0 then
        LastBusoTick = now
        if not char:FindFirstChild("HasBuso") and comm then
            pcall(function()
                if comm:IsA("RemoteFunction") then
                    comm:InvokeServer("Buso")
                else
                    comm:FireServer("Buso")
                end
            end)
        end
    end

    if State.AutoKen and (now - LastKenTick) > 4.0 then
        LastKenTick = now
        local commE = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("CommE")
        if commE then
            pcall(function()
                commE:FireServer("Ken", true)
            end)
        end
    end

    if State.AutoRaceV3 and (now - LastV3Tick) > 5.0 then
        LastV3Tick = now
        local commE = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("CommE")
        if commE then
            pcall(function()
                commE:FireServer("ActivateAbility")
            end)
        end
    end
end

-- SpeedBoost on Heartbeat (Velocity X/Z + WalkSpeed override, preserves Y gravity/jump)
AddConnection(RunService.Heartbeat:Connect(function()
    if State.Unloaded or not State.SpeedBoost or State.IsTweening then return end
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 then return end

    local targetSpeed = State.SafeMode and math.min(State.WalkSpeedValue, 120) or State.WalkSpeedValue
    hum.WalkSpeed = targetSpeed

    if hum.MoveDirection.Magnitude > 0.05 then
        local vel = root.AssemblyLinearVelocity
        root.AssemblyLinearVelocity = Vector3.new(
            hum.MoveDirection.X * targetSpeed,
            vel.Y,
            hum.MoveDirection.Z * targetSpeed
        )
    end
end))

-- Teleport Engine (Zero-Jitter Smooth Flight + Instant)
local TweenRenderConn = nil
local TweenNoclipConn = nil
local FlightBodyVel = nil

local function SetCharacterNoclip(char, noclip)
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = not noclip
        end
    end
end

local function StopTeleport()
    State.IsTweening = false
    if TweenRenderConn then
        pcall(function() TweenRenderConn:Disconnect() end)
        TweenRenderConn = nil
    end
    if TweenNoclipConn then
        pcall(function() TweenNoclipConn:Disconnect() end)
        TweenNoclipConn = nil
    end
    if FlightBodyVel then
        pcall(function() FlightBodyVel:Destroy() end)
        FlightBodyVel = nil
    end
    local char = LocalPlayer.Character
    if char then
        SetCharacterNoclip(char, false)
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.PlatformStand = false
        end
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end
end

local function StartTweenTeleport(targetPlayer)
    if not targetPlayer or targetPlayer == LocalPlayer then return end
    StopTeleport()

    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end

    State.IsTweening = true
    hum.PlatformStand = true

    -- Zero-gravity stabilizer eliminates 100% of physics fighting & rubberband jitter
    local bv = Instance.new("BodyVelocity")
    bv.Name = "BF_FlightStabilizer"
    bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
    bv.Velocity = Vector3.zero
    bv.P = 9e4
    bv.Parent = root
    FlightBodyVel = bv

    TweenNoclipConn = RunService.Stepped:Connect(function()
        if State.Unloaded or not State.IsTweening then return end
        local myChar = LocalPlayer.Character
        if myChar then
            SetCharacterNoclip(myChar, true)
        end
    end)

    TweenRenderConn = RunService.RenderStepped:Connect(function(dt)
        if State.Unloaded or not State.IsTweening then
            StopTeleport()
            return
        end

        local myChar = LocalPlayer.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
        local tChar = targetPlayer.Character
        local tRoot = tChar and tChar:FindFirstChild("HumanoidRootPart")

        if not myRoot or not myHum or myHum.Health <= 0 or not tRoot then
            StopTeleport()
            return
        end

        myHum.PlatformStand = true
        myRoot.AssemblyLinearVelocity = Vector3.zero
        myRoot.AssemblyAngularVelocity = Vector3.zero

        local dest = tRoot.Position + Vector3.new(0, 4, 4)
        local diff = dest - myRoot.Position
        local dist = diff.Magnitude

        if dist <= 6 then
            myRoot.CFrame = CFrame.new(dest) * myRoot.CFrame.Rotation
            StopTeleport()
            return
        end

        local step = math.min(State.TweenSpeed * math.clamp(dt, 0, 0.05), dist)
        local nextPos = myRoot.Position + (diff.Unit * step)
        myRoot.CFrame = CFrame.new(nextPos) * myRoot.CFrame.Rotation
    end)
end

local function InstantTeleport(targetPlayer)
    if not targetPlayer or targetPlayer == LocalPlayer then return end
    StopTeleport()
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local tRoot = targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
    if myRoot and tRoot then
        myRoot.AssemblyLinearVelocity = Vector3.zero
        myRoot.CFrame = tRoot.CFrame * CFrame.new(0, 3, 4)
    end
end

-- ============================================================================
-- 7. PLAYER ESP (FIXED: WORLD-PARENTED + NO RANGE CAP + DRAWING SUPPORT)
-- ============================================================================
local HasDrawing = (typeof(Drawing) == "table" or typeof(Drawing) == "function")
local FOVCircleDrawing = nil

if HasDrawing then
    local ok, circle = pcall(function()
        local c = Drawing.new("Circle")
        c.Thickness = 1.5
        c.NumSides = 48
        c.Filled = false
        c.Transparency = 0.75
        c.Color = Color3.fromRGB(110, 210, 255)
        c.Visible = false
        return c
    end)
    if ok and circle then
        FOVCircleDrawing = circle
        table.insert(Drawings, circle)
    end
end

local function ClearESPForPlayer(player)
    local entry = ESPObjects[player]
    if entry then
        if entry.Highlight then pcall(function() entry.Highlight:Destroy() end) end
        if entry.Billboard then pcall(function() entry.Billboard:Destroy() end) end
        if entry.Tracer then pcall(function() entry.Tracer:Remove() end) end
        ESPObjects[player] = nil
    end
end

local function GetPlayerLevel(player)
    local data = player:FindFirstChild("Data")
    local lvl = data and data:FindFirstChild("Level")
    if lvl and (lvl:IsA("IntValue") or lvl:IsA("NumberValue")) then
        return lvl.Value
    end
    return nil
end

local function IsPlayerVisibleInESP(player)
    if not player or player == LocalPlayer then return false end
    local char = player.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head") or char.PrimaryPart
    if not hum or not root or hum.Health <= 0 then return false end
    if State.ESPHideAllies and IsAlly(player) then return false end
    return true, char, root, hum
end

local function UpdateESP()
    local screenBottom = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y)
    local worldGuiParent = GetWorldGuiParent()

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local ok, char, root, hum = false, nil, nil, nil
            if State.ESPEnabled then
                ok, char, root, hum = IsPlayerVisibleInESP(player)
            end

            if ok and char and root and hum then
                local entry = ESPObjects[player]

                if not entry or entry.Character ~= char then
                    ClearESPForPlayer(player)
                    entry = { Character = char }

                    -- Highlight MUST live inside character (or Workspace) with AlwaysOnTop to render
                    local hl = Instance.new("Highlight")
                    hl.Name = "BF_PvP_HL"
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.FillColor = Color3.fromRGB(255, 85, 110)
                    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                    hl.FillTransparency = 0.65
                    hl.OutlineTransparency = 0.1
                    hl.Adornee = char
                    hl.Parent = char
                    entry.Highlight = hl

                    -- BillboardGui MUST live in CoreGui/PlayerGui (not hidden gethui) with MaxDistance = inf
                    local bb = Instance.new("BillboardGui")
                    bb.Name = "BF_PvP_Tag"
                    bb.Size = UDim2.new(0, 190, 0, 44)
                    bb.StudsOffset = Vector3.new(0, 3.6, 0)
                    bb.AlwaysOnTop = true
                    bb.MaxDistance = math.huge
                    bb.Adornee = root
                    bb.Parent = worldGuiParent

                    local lbl = Instance.new("TextLabel")
                    lbl.Size = UDim2.new(1, 0, 1, 0)
                    lbl.BackgroundTransparency = 1
                    lbl.Font = Enum.Font.GothamBold
                    lbl.TextSize = 13
                    lbl.TextColor3 = Color3.fromRGB(240, 244, 255)
                    lbl.TextStrokeTransparency = 0.15
                    lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
                    lbl.Parent = bb

                    if HasDrawing then
                        local dok, line = pcall(function()
                            local l = Drawing.new("Line")
                            l.Thickness = 1.4
                            l.Transparency = 0.75
                            l.Color = Color3.fromRGB(255, 100, 120)
                            l.Visible = false
                            return l
                        end)
                        if dok and line then
                            entry.Tracer = line
                        end
                    end

                    entry.Billboard = bb
                    entry.Label = lbl
                    ESPObjects[player] = entry
                end

                if entry and root and hum then
                    local isLocked = (CurrentTarget == player)
                    local isAllyPlayer = IsAlly(player)
                    local baseColor = isLocked and Color3.fromRGB(90, 235, 160)
                        or (isAllyPlayer and Color3.fromRGB(95, 185, 255) or Color3.fromRGB(255, 85, 110))

                    if entry.Highlight then
                        entry.Highlight.Enabled = State.ESPBox
                        entry.Highlight.FillColor = baseColor
                    end

                    local parts = {}
                    if State.ESPName then
                        local lvl = GetPlayerLevel(player)
                        if lvl then
                            table.insert(parts, string.format("%s [Lv.%d]", player.DisplayName, lvl))
                        else
                            table.insert(parts, player.DisplayName)
                        end
                    end
                    local sub = {}
                    if State.ESPHealth then
                        local hpPct = math.floor((hum.Health / math.max(hum.MaxHealth, 1)) * 100)
                        table.insert(sub, string.format("%d%% HP", hpPct))
                    end
                    if State.ESPDistance then
                        local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                        local dist = myRoot and math.floor((root.Position - myRoot.Position).Magnitude) or 0
                        table.insert(sub, string.format("%dm", dist))
                    end
                    if #sub > 0 then
                        table.insert(parts, table.concat(sub, " | "))
                    end

                    if entry.Billboard and entry.Label then
                        entry.Billboard.Adornee = root
                        entry.Billboard.Enabled = (#parts > 0)
                        entry.Label.Text = table.concat(parts, "\n")
                        entry.Label.TextColor3 = baseColor
                    end

                    if entry.Tracer then
                        if State.ESPTracers then
                            local sp, onScreen = Camera:WorldToViewportPoint(root.Position)
                            if onScreen and sp.Z > 0 then
                                entry.Tracer.Visible = true
                                entry.Tracer.From = screenBottom
                                entry.Tracer.To = Vector2.new(sp.X, sp.Y)
                                entry.Tracer.Color = baseColor
                            else
                                entry.Tracer.Visible = false
                            end
                        else
                            entry.Tracer.Visible = false
                        end
                    end
                end
            else
                ClearESPForPlayer(player)
            end
        end
    end
end

AddConnection(Players.PlayerRemoving:Connect(function(player)
    ClearESPForPlayer(player)
    if State.SelectedTPPlayer == player then
        State.SelectedTPPlayer = nil
    end
end))

-- ============================================================================
-- 8. PC & MOBILE UI PANEL
-- ============================================================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BF_PvP_Panel"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.IgnoreGuiInset = true
ProtectGui(ScreenGui)
ScreenGui.Parent = GetSafeGuiParent()

-- UI Fallback FOV Circle
local UIFOVCircle = Instance.new("Frame")
UIFOVCircle.Name = "UIFOV"
UIFOVCircle.AnchorPoint = Vector2.new(0.5, 0.5)
UIFOVCircle.Position = UDim2.new(0.5, 0, 0.5, 0)
UIFOVCircle.BackgroundTransparency = 1
UIFOVCircle.Visible = false
UIFOVCircle.Parent = ScreenGui

local UIFOVCorner = Instance.new("UICorner")
UIFOVCorner.CornerRadius = UDim.new(1, 0)
UIFOVCorner.Parent = UIFOVCircle

local UIFOVStroke = Instance.new("UIStroke")
UIFOVStroke.Color = Color3.fromRGB(110, 210, 255)
UIFOVStroke.Thickness = 1.5
UIFOVStroke.Transparency = 0.25
UIFOVStroke.Parent = UIFOVCircle

-- Floating Draggable Toggle Button
local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Name = "MobileToggle"
ToggleBtn.Size = UDim2.new(0, 52, 0, 52)
ToggleBtn.Position = UDim2.new(0, 18, 0.35, 0)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
ToggleBtn.Text = "PvP"
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 15
ToggleBtn.TextColor3 = Color3.fromRGB(110, 210, 255)
ToggleBtn.AutoButtonColor = true
ToggleBtn.Parent = ScreenGui

local ToggleCorner = Instance.new("UICorner")
ToggleCorner.CornerRadius = UDim.new(1, 0)
ToggleCorner.Parent = ToggleBtn

local ToggleStroke = Instance.new("UIStroke")
ToggleStroke.Color = Color3.fromRGB(110, 210, 255)
ToggleStroke.Thickness = 1.5
ToggleStroke.Parent = ToggleBtn

-- Main Panel
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 355, 0, 395)
MainFrame.Position = UDim2.new(0.5, -177, 0.5, -197)
MainFrame.BackgroundColor3 = Color3.fromRGB(17, 20, 28)
MainFrame.BorderSizePixel = 0
MainFrame.Visible = true
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(48, 56, 76)
MainStroke.Thickness = 1.2
MainStroke.Parent = MainFrame

-- Header
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 38)
Header.BackgroundColor3 = Color3.fromRGB(24, 28, 39)
Header.BorderSizePixel = 0
Header.Parent = MainFrame

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 12)
HeaderCorner.Parent = Header

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(1, -50, 1, 0)
TitleLbl.Position = UDim2.new(0, 12, 0, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 13
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.TextColor3 = Color3.fromRGB(235, 240, 250)
TitleLbl.Parent = Header
RegisterLocalize(function() TitleLbl.Text = T("Title") end)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 32, 0, 28)
CloseBtn.Position = UDim2.new(1, -38, 0, 5)
CloseBtn.BackgroundColor3 = Color3.fromRGB(36, 42, 58)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 14
CloseBtn.TextColor3 = Color3.fromRGB(200, 210, 230)
CloseBtn.Text = "-"
CloseBtn.Parent = Header

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 8)
CloseCorner.Parent = CloseBtn

-- Target HUD Pill
local TargetHUD = Instance.new("Frame")
TargetHUD.Size = UDim2.new(0, 240, 0, 40)
TargetHUD.Position = UDim2.new(0.5, -120, 0, 14)
TargetHUD.BackgroundColor3 = Color3.fromRGB(18, 22, 31)
TargetHUD.Visible = false
TargetHUD.Parent = ScreenGui

local THCorner = Instance.new("UICorner")
THCorner.CornerRadius = UDim.new(0, 10)
THCorner.Parent = TargetHUD

local THStroke = Instance.new("UIStroke")
THStroke.Color = Color3.fromRGB(90, 235, 160)
THStroke.Thickness = 1.2
THStroke.Parent = TargetHUD

local THLabel = Instance.new("TextLabel")
THLabel.Size = UDim2.new(1, -16, 1, 0)
THLabel.Position = UDim2.new(0, 8, 0, 0)
THLabel.BackgroundTransparency = 1
THLabel.Font = Enum.Font.GothamSemibold
THLabel.TextSize = 12
THLabel.TextColor3 = Color3.fromRGB(235, 245, 255)
THLabel.Text = T("TargetNone")
THLabel.Parent = TargetHUD

-- Touch & Mouse Dragger
local function MakeDraggable(handle, target)
    local dragging = false
    local dragStart, startPos

    AddConnection(handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = target.Position
        end
    end))

    AddConnection(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            target.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end))

    AddConnection(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

MakeDraggable(Header, MainFrame)
MakeDraggable(ToggleBtn, ToggleBtn)

AddConnection(ToggleBtn.MouseButton1Click:Connect(function()
    MainFrame.Visible = not MainFrame.Visible
end))
AddConnection(CloseBtn.MouseButton1Click:Connect(function()
    MainFrame.Visible = false
end))

AddConnection(UserInputService.InputBegan:Connect(function(input)
    if State.Unloaded or UserInputService:GetFocusedTextBox() then return end
    if input.KeyCode == Enum.KeyCode.LeftControl
        or input.KeyCode == Enum.KeyCode.RightControl
        or input.KeyCode == Enum.KeyCode.RightShift
        or input.KeyCode == Enum.KeyCode.Insert then
        MainFrame.Visible = not MainFrame.Visible
    end
end))

-- Tab Bar (5 Tabs)
local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -20, 0, 32)
TabBar.Position = UDim2.new(0, 10, 0, 44)
TabBar.BackgroundTransparency = 1
TabBar.Parent = MainFrame

local TabLayout = Instance.new("UIListLayout")
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.SortOrder = Enum.SortOrder.LayoutOrder
TabLayout.Padding = UDim.new(0, 4)
TabLayout.Parent = TabBar

local ContentArea = Instance.new("Frame")
ContentArea.Size = UDim2.new(1, -20, 1, -104)
ContentArea.Position = UDim2.new(0, 10, 0, 82)
ContentArea.BackgroundTransparency = 1
ContentArea.Parent = MainFrame

local function FormatKeyRemaining()
    local exp = typeof(getgenv) == "function" and getgenv().__BF_KEY_EXPIRES_AT or nil
    local offset = typeof(getgenv) == "function" and getgenv().__BF_KEY_SERVER_OFFSET or 0
    if exp == nil then
        return (State.Language == "VI") and "Key: Vĩnh Viễn" or "Key: Lifetime"
    end
    local rem = math.max(0, math.floor(exp - (os.time() + offset)))
    if rem <= 0 then
        return (State.Language == "VI") and "Key: Đã Hết Hạn" or "Key: Expired"
    end
    local d = math.floor(rem / 86400)
    local h = math.floor((rem % 86400) / 3600)
    local m = math.floor((rem % 3600) / 60)
    local s = rem % 60
    if d > 0 then
        return string.format("Key: %dd %dh %dm", d, h, m)
    end
    return string.format("Key: %dh %dm %ds", h, m, s)
end

local FooterHint = Instance.new("TextLabel")
FooterHint.Size = UDim2.new(1, -20, 0, 18)
FooterHint.Position = UDim2.new(0, 10, 1, -20)
FooterHint.BackgroundTransparency = 1
FooterHint.Font = Enum.Font.Gotham
FooterHint.TextSize = 11
FooterHint.TextColor3 = Color3.fromRGB(130, 140, 165)
FooterHint.Parent = MainFrame
RegisterLocalize(function()
    FooterHint.Text = FormatKeyRemaining() .. "  |  " .. T("KeybindHint")
end)

local TabPages = {}
local TabButtons = {}

local function SelectTab(id)
    State.ActiveTab = id
    for k, page in pairs(TabPages) do
        page.Visible = (k == id)
    end
    for k, btn in pairs(TabButtons) do
        if k == id then
            btn.BackgroundColor3 = Color3.fromRGB(55, 115, 200)
            btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        else
            btn.BackgroundColor3 = Color3.fromRGB(28, 33, 46)
            btn.TextColor3 = Color3.fromRGB(175, 185, 205)
        end
    end
end

local function CreateTab(id, locKey)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0.166, -3, 1, 0)
    btn.BackgroundColor3 = Color3.fromRGB(28, 33, 46)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 11
    btn.Parent = TabBar
    RegisterLocalize(function() btn.Text = T(locKey) end)

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = btn

    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 4
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Visible = false
    page.Parent = ContentArea

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 8)
    layout.Parent = page

    TabButtons[id] = btn
    TabPages[id] = page

    AddConnection(btn.MouseButton1Click:Connect(function()
        SelectTab(id)
    end))

    return page
end

-- Reusable Controls
local function AddToggle(page, locKey, stateKey, onChanged)
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, -6, 0, 36)
    row.BackgroundColor3 = Color3.fromRGB(25, 29, 40)
    row.Text = ""
    row.AutoButtonColor = false
    row.Parent = page

    local rc = Instance.new("UICorner")
    rc.CornerRadius = UDim.new(0, 8)
    rc.Parent = row

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextColor3 = Color3.fromRGB(225, 232, 245)
    lbl.Parent = row
    RegisterLocalize(function() lbl.Text = T(locKey) end)

    local pill = Instance.new("Frame")
    pill.Size = UDim2.new(0, 40, 0, 20)
    pill.Position = UDim2.new(1, -48, 0.5, -10)
    pill.Parent = row

    local pc = Instance.new("UICorner")
    pc.CornerRadius = UDim.new(1, 0)
    pc.Parent = pill

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.Parent = pill

    local kc = Instance.new("UICorner")
    kc.CornerRadius = UDim.new(1, 0)
    kc.Parent = knob

    local function Refresh()
        local val = State[stateKey]
        pill.BackgroundColor3 = val and Color3.fromRGB(65, 195, 130) or Color3.fromRGB(58, 65, 84)
        knob.Position = val and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
    end
    Refresh()

    AddConnection(row.MouseButton1Click:Connect(function()
        State[stateKey] = not State[stateKey]
        Refresh()
        if onChanged then onChanged(State[stateKey]) end
    end))
end

local function AddSlider(page, locKey, stateKey, minVal, maxVal, step)
    local box = Instance.new("Frame")
    box.Size = UDim2.new(1, -6, 0, 48)
    box.BackgroundColor3 = Color3.fromRGB(25, 29, 40)
    box.Parent = page

    local bc = Instance.new("UICorner")
    bc.CornerRadius = UDim.new(0, 8)
    bc.Parent = box

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -20, 0, 20)
    lbl.Position = UDim2.new(0, 10, 0, 4)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextColor3 = Color3.fromRGB(215, 224, 240)
    lbl.Parent = box

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1, -20, 0, 10)
    bar.Position = UDim2.new(0, 10, 0, 28)
    bar.BackgroundColor3 = Color3.fromRGB(44, 50, 68)
    bar.Parent = box

    local barC = Instance.new("UICorner")
    barC.CornerRadius = UDim.new(1, 0)
    barC.Parent = bar

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(110, 210, 255)
    fill.Parent = bar

    local fillC = Instance.new("UICorner")
    fillC.CornerRadius = UDim.new(1, 0)
    fillC.Parent = fill

    local function Refresh()
        local v = State[stateKey]
        local pct = math.clamp((v - minVal) / (maxVal - minVal), 0, 1)
        fill.Size = UDim2.new(pct, 0, 1, 0)
        if step < 1 then
            lbl.Text = string.format("%s: %.2f", T(locKey), v)
        else
            lbl.Text = string.format("%s: %d", T(locKey), math.floor(v))
        end
    end
    RegisterLocalize(Refresh)

    local sliding = false
    local function UpdateFromX(x)
        local rel = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        local raw = minVal + (maxVal - minVal) * rel
        local snapped = math.floor((raw / step) + 0.5) * step
        State[stateKey] = math.clamp(snapped, minVal, maxVal)
        Refresh()
    end

    AddConnection(bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            sliding = true
            UpdateFromX(input.Position.X)
        end
    end))
    AddConnection(UserInputService.InputChanged:Connect(function(input)
        if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            UpdateFromX(input.Position.X)
        end
    end))
    AddConnection(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            sliding = false
        end
    end))
end

local function AddCycleButton(page, locKey, stateKey, options, displayMap, onChanged)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -6, 0, 36)
    btn.BackgroundColor3 = Color3.fromRGB(25, 29, 40)
    btn.Font = Enum.Font.GothamMedium
    btn.TextSize = 13
    btn.TextColor3 = Color3.fromRGB(225, 232, 245)
    btn.Parent = page

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = btn

    local idx = 1
    for i, opt in ipairs(options) do
        if opt == State[stateKey] then idx = i break end
    end

    local function Refresh()
        local val = State[stateKey]
        local shown = (displayMap and displayMap[val]) or tostring(val)
        btn.Text = string.format("%s: %s", T(locKey), shown)
    end
    RegisterLocalize(Refresh)

    AddConnection(btn.MouseButton1Click:Connect(function()
        idx = (idx % #options) + 1
        State[stateKey] = options[idx]
        Refresh()
        if onChanged then onChanged(State[stateKey]) end
    end))
end

local function AddActionButton(page, locKey, bgColor, onClick)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -6, 0, 34)
    btn.BackgroundColor3 = bgColor
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 12
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Parent = page
    RegisterLocalize(function() btn.Text = T(locKey) end)

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = btn

    AddConnection(btn.MouseButton1Click:Connect(onClick))
    return btn
end

-- Build 6 Tabs
local AimPage = CreateTab("Aim", "TabAim")
local PvPPage = CreateTab("PvP", "TabPvP")
local ESPPage = CreateTab("ESP", "TabESP")
local FarmPage = CreateTab("Farm", "TabFarm")
local TPPage = CreateTab("TP", "TabTP")
local SettingsPage = CreateTab("Settings", "TabSettings")

-- Aim Tab
AddToggle(AimPage, "AimEnabled", "AimEnabled")
AddToggle(AimPage, "SilentRedirect", "SilentRedirect")
AddCycleButton(AimPage, "AimMode", "AimMode", { "FOV", "Closest" })
AddCycleButton(AimPage, "AimPart", "AimPart", { "HumanoidRootPart", "Head", "UpperTorso" })
AddToggle(AimPage, "ShowFOV", "ShowFOV")
AddSlider(AimPage, "FOVRadius", "FOVRadius", 40, 360, 5)
AddSlider(AimPage, "Smoothness", "Smoothness", 0.05, 1.0, 0.05)
AddToggle(AimPage, "Prediction", "Prediction")
AddSlider(AimPage, "ProjectileSpeed", "ProjectileSpeed", 100, 800, 25)
AddToggle(AimPage, "WallCheck", "WallCheck")
AddToggle(AimPage, "TeamCheck", "TeamCheck")

-- PvP Tab
AddToggle(PvPPage, "ShowTargetHUD", "ShowTargetHUD")
AddToggle(PvPPage, "AutoBuso", "AutoBuso")
AddToggle(PvPPage, "AutoKen", "AutoKen")
AddToggle(PvPPage, "AutoRaceV3", "AutoRaceV3")
AddToggle(PvPPage, "SpeedBoost", "SpeedBoost", function(on)
    if not on then
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = 16 end
    end
end)
AddSlider(PvPPage, "WalkSpeedValue", "WalkSpeedValue", 16, 250, 5)

-- ESP Tab
AddToggle(ESPPage, "ESPEnabled", "ESPEnabled")
AddToggle(ESPPage, "ESPBox", "ESPBox")
AddToggle(ESPPage, "ESPName", "ESPName")
AddToggle(ESPPage, "ESPHealth", "ESPHealth")
AddToggle(ESPPage, "ESPDistance", "ESPDistance")
AddToggle(ESPPage, "ESPTracers", "ESPTracers")
AddToggle(ESPPage, "ESPHideAllies", "ESPHideAllies")

-- Farm Tab
AddToggle(FarmPage, "AutoFarmLevel", "AutoFarmLevel", function(on)
    if not on and not State.AutoFarmMastery and not State.AutoBone then StopFarmFlight(); StopTeleport() end
end)
AddToggle(FarmPage, "AutoFarmMastery", "AutoFarmMastery", function(on)
    if not on and not State.AutoFarmLevel and not State.AutoBone then StopFarmFlight(); StopTeleport() end
end)
AddToggle(FarmPage, "AutoBone", "AutoBone", function(on)
    if not on and not State.AutoFarmLevel and not State.AutoFarmMastery then StopFarmFlight(); StopTeleport() end
end)
AddToggle(FarmPage, "AutoRandomBone", "AutoRandomBone")
AddCycleButton(FarmPage, "FarmWeapon", "FarmWeapon", { "Melee", "Sword", "Blox Fruit", "Gun" })
AddCycleButton(FarmPage, "MasteryWeapon", "MasteryWeapon", { "Blox Fruit", "Gun" })
AddSlider(FarmPage, "MasteryKillHP", "MasteryKillHP", 10, 80, 5)
AddToggle(FarmPage, "BringMobs", "BringMobs")
AddToggle(FarmPage, "FastAttack", "FastAttack")
AddSlider(FarmPage, "FarmHeight", "FarmHeight", 12, 45, 2)

-- TP Tab (Server Player Teleport)
local SelectedTPLabel = Instance.new("TextLabel")
SelectedTPLabel.Size = UDim2.new(1, -6, 0, 26)
SelectedTPLabel.BackgroundColor3 = Color3.fromRGB(25, 29, 40)
SelectedTPLabel.Font = Enum.Font.GothamBold
SelectedTPLabel.TextSize = 12
SelectedTPLabel.TextColor3 = Color3.fromRGB(110, 210, 255)
SelectedTPLabel.Parent = TPPage

local selCorner = Instance.new("UICorner")
selCorner.CornerRadius = UDim.new(0, 8)
selCorner.Parent = SelectedTPLabel

local function RefreshSelectedTPLabel()
    local p = State.SelectedTPPlayer
    local name = (p and p.Parent) and p.DisplayName or T("TPNone")
    SelectedTPLabel.Text = string.format("%s: %s", T("TPSelected"), name)
end
RegisterLocalize(RefreshSelectedTPLabel)

local PlayerListFrame = Instance.new("ScrollingFrame")
PlayerListFrame.Size = UDim2.new(1, -6, 0, 125)
PlayerListFrame.BackgroundColor3 = Color3.fromRGB(21, 25, 35)
PlayerListFrame.BorderSizePixel = 0
PlayerListFrame.ScrollBarThickness = 4
PlayerListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
PlayerListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
PlayerListFrame.Parent = TPPage

local plCorner = Instance.new("UICorner")
plCorner.CornerRadius = UDim.new(0, 8)
plCorner.Parent = PlayerListFrame

local plLayout = Instance.new("UIListLayout")
plLayout.Padding = UDim.new(0, 4)
plLayout.Parent = PlayerListFrame

local function PopulateTPPlayerList()
    for _, child in ipairs(PlayerListFrame:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end

    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local btn = Instance.new("TextButton")
            btn.Size = UDim2.new(1, -6, 0, 28)
            btn.BackgroundColor3 = (State.SelectedTPPlayer == player)
                and Color3.fromRGB(55, 115, 200)
                or Color3.fromRGB(30, 35, 48)
            btn.Font = Enum.Font.GothamMedium
            btn.TextSize = 12
            btn.TextXAlignment = Enum.TextXAlignment.Left
            btn.TextColor3 = Color3.fromRGB(230, 238, 250)
            btn.Parent = PlayerListFrame

            local bc = Instance.new("UICorner")
            bc.CornerRadius = UDim.new(0, 6)
            bc.Parent = btn

            local lvl = GetPlayerLevel(player)
            local tRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            local distStr = (myRoot and tRoot) and (math.floor((tRoot.Position - myRoot.Position).Magnitude) .. "m") or "?"
            local lvlStr = lvl and (" [Lv." .. lvl .. "]") or ""
            btn.Text = string.format("  %s%s (%s)", player.DisplayName, lvlStr, distStr)

            btn.MouseButton1Click:Connect(function()
                State.SelectedTPPlayer = player
                RefreshSelectedTPLabel()
                PopulateTPPlayerList()
            end)
        end
    end
end

PopulateTPPlayerList()
AddConnection(Players.PlayerAdded:Connect(PopulateTPPlayerList))
AddConnection(Players.PlayerRemoving:Connect(function()
    task.defer(PopulateTPPlayerList)
end))

AddActionButton(TPPage, "TPRefresh", Color3.fromRGB(48, 60, 86), PopulateTPPlayerList)
AddSlider(TPPage, "TPSpeed", "TweenSpeed", 150, 500, 25)
AddActionButton(TPPage, "TPTween", Color3.fromRGB(46, 155, 105), function()
    if State.SelectedTPPlayer then
        StartTweenTeleport(State.SelectedTPPlayer)
    end
end)
AddActionButton(TPPage, "TPStop", Color3.fromRGB(175, 110, 42), StopTeleport)
AddActionButton(TPPage, "TPInstant", Color3.fromRGB(65, 115, 200), function()
    if State.SelectedTPPlayer then
        InstantTeleport(State.SelectedTPPlayer)
    end
end)

-- Settings Tab
AddToggle(SettingsPage, "FPSBoost", "FPSBoost", function(on)
    if on then ApplyFPSBoost(true) end
end)
AddCycleButton(
    SettingsPage,
    "AutoTeam",
    "AutoTeam",
    { "Pirates", "Marines", "Off" },
    nil,
    function(val)
        if typeof(getgenv) == "function" then
            getgenv().AutoTeam = val
        end
        if val == "Pirates" or val == "Marines" then
            local remotes = ReplicatedStorage:FindFirstChild("Remotes")
            local commF = remotes and remotes:FindFirstChild("CommF_")
            if commF then
                pcall(function() commF:InvokeServer("SetTeam", val) end)
            end
        end
    end
)
AddCycleButton(
    SettingsPage,
    "Language",
    "Language",
    { "VI", "EN" },
    { VI = "Tiếng Việt", EN = "English" },
    function()
        RefreshLanguage()
        PopulateTPPlayerList()
    end
)
AddToggle(SettingsPage, "SafeMode", "SafeMode")
AddToggle(SettingsPage, "AntiKick", "AntiKick")
AddToggle(SettingsPage, "AntiAFK", "AntiAFK")

local UnloadBtn = AddActionButton(SettingsPage, "Unload", Color3.fromRGB(165, 52, 62), function() end)

SelectTab("Aim")

-- ============================================================================
-- 9. MAIN RUNTIME LOOP & CLEANUP
-- ============================================================================
local function UnloadAll()
    if State.Unloaded then return end
    State.Unloaded = true
    State.AimEnabled = false
    State.SilentRedirect = false
    State.ESPEnabled = false
    State.SpeedBoost = false
    State.AutoFarmLevel = false
    State.AutoFarmMastery = false
    State.AutoBone = false
    State.AutoRandomBone = false
    StopFarmFlight()
    StopTeleport()

    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.WalkSpeed = 16 end

    pcall(function() RunService:UnbindFromRenderStep("BF_PvP_Aim") end)

    for _, conn in ipairs(Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Connections)

    for _, d in ipairs(Drawings) do
        pcall(function() d:Remove() end)
    end
    table.clear(Drawings)

    for player, _ in pairs(ESPObjects) do
        ClearESPForPlayer(player)
    end

    pcall(function() ScreenGui:Destroy() end)
end

AddConnection(UnloadBtn.MouseButton1Click:Connect(UnloadAll))

local LastESPTick = 0

-- Camera Lock bound AFTER Roblox CameraModule so mobile/PC camera never fights it
RunService:BindToRenderStep("BF_PvP_Aim", Enum.RenderPriority.Camera.Value + 1, function(dt)
    if State.Unloaded then return end
    Camera = Workspace.CurrentCamera
    if not Camera then return end

    if State.AimEnabled or State.SilentRedirect then
        CurrentTarget = AcquireTarget()
    else
        CurrentTarget = nil
    end

    if State.AimEnabled and CurrentTarget and CurrentTarget.Character then
        local part = CurrentTarget.Character:FindFirstChild(State.AimPart)
            or CurrentTarget.Character:FindFirstChild("HumanoidRootPart")
        if part then
            local aimPos = GetPredictedPosition(part)
            local desiredCF = CFrame.lookAt(Camera.CFrame.Position, aimPos)
            local smooth = State.Smoothness
            if State.SafeMode then
                smooth = math.clamp(smooth, 0.12, 1.0)
            end
            local alpha = math.clamp(1 - math.pow(1 - smooth, math.clamp(dt * 60, 0.1, 3)), 0.08, 1)
            Camera.CFrame = Camera.CFrame:Lerp(desiredCF, alpha)
        end
    end
end)

AddConnection(RunService.RenderStepped:Connect(function()
    if State.Unloaded then return end
    Camera = Workspace.CurrentCamera
    if not Camera then return end

    local now = os.clock()

    -- Always use native ScreenGui UIFOVCircle so it renders 100% on both Mobile and PC
    if FOVCircleDrawing then
        FOVCircleDrawing.Visible = false
    end
    UIFOVCircle.Visible = State.ShowFOV
    UIFOVCircle.Size = UDim2.new(0, State.FOVRadius * 2, 0, State.FOVRadius * 2)

    -- Target HUD
    if State.ShowTargetHUD and CurrentTarget and CurrentTarget.Character then
        local hum = CurrentTarget.Character:FindFirstChildOfClass("Humanoid")
        local root = CurrentTarget.Character:FindFirstChild("HumanoidRootPart")
        local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if hum and root then
            local dist = myRoot and math.floor((root.Position - myRoot.Position).Magnitude) or 0
            local hpPct = math.floor((hum.Health / math.max(hum.MaxHealth, 1)) * 100)
            THLabel.Text = string.format("%s  |  %d%% HP  |  %dm", CurrentTarget.DisplayName, hpPct, dist)
            TargetHUD.Visible = true
        else
            TargetHUD.Visible = false
        end
    else
        TargetHUD.Visible = false
    end

    -- Throttled ESP, Combat Buffs & Key Countdown (~10Hz / 1Hz)
    if (now - LastESPTick) >= 0.1 then
        LastESPTick = now
        UpdateESP()
        MaintainCombatBuffs(now)
        FooterHint.Text = FormatKeyRemaining() .. "  |  " .. T("KeybindHint")
    end
end))

-- ============================================================================
-- 10. AUTO FARM LEVEL & FARM MASTERY ENGINE (SEA 1 / SEA 2 / SEA 3)
-- ============================================================================
local FarmQuests = {
    -- Sea 1 (2753915549)
    [2753915549] = {
        { Min = 0,   Q = "BanditQuest1",     L = 1, Mob = "Bandit",               QPos = Vector3.new(1060, 16, 1547),   MPos = Vector3.new(1145, 17, 1634) },
        { Min = 15,  Q = "JungleQuest",      L = 1, Mob = "Monkey",               QPos = Vector3.new(-1601, 36, 153),   MPos = Vector3.new(-1448, 67, 11) },
        { Min = 30,  Q = "JungleQuest",      L = 2, Mob = "Gorilla",              QPos = Vector3.new(-1601, 36, 153),   MPos = Vector3.new(-1142, 40, -515) },
        { Min = 60,  Q = "BuggyQuest1",      L = 1, Mob = "Pirate",               QPos = Vector3.new(-1140, 4, 3827),   MPos = Vector3.new(-1103, 13, 3896) },
        { Min = 90,  Q = "DesertQuest",      L = 1, Mob = "Desert Bandit",        QPos = Vector3.new(897, 6, 4388),     MPos = Vector3.new(924, 6, 4481) },
        { Min = 120, Q = "SnowQuest",        L = 1, Mob = "Snow Bandit",          QPos = Vector3.new(1386, 87, -1297),  MPos = Vector3.new(1354, 87, -1393) },
        { Min = 175, Q = "MarineQuest2",     L = 1, Mob = "Chief Petty Officer",  QPos = Vector3.new(-5035, 28, 4324),  MPos = Vector3.new(-4881, 22, 4273) },
        { Min = 225, Q = "SkyQuest",         L = 1, Mob = "Sky Bandit",           QPos = Vector3.new(-4841, 717, -2623),MPos = Vector3.new(-4953, 295, -2899) },
        { Min = 300, Q = "PrisonerQuest",    L = 1, Mob = "Prisoner",             QPos = Vector3.new(5308, 1, 474),     MPos = Vector3.new(5098, -0.3, 474) },
        { Min = 375, Q = "ColosseumQuest",   L = 1, Mob = "Toga Warrior",         QPos = Vector3.new(-1576, 7, -2983),  MPos = Vector3.new(-1820, 51, -2740) },
        { Min = 475, Q = "MagmaQuest",       L = 1, Mob = "Military Soldier",     QPos = Vector3.new(-5316, 12, 8517),  MPos = Vector3.new(-5411, 11, 8454) },
        { Min = 625, Q = "FountainQuest",    L = 1, Mob = "Galley Pirate",        QPos = Vector3.new(5258, 38, 4050),   MPos = Vector3.new(5551, 78, 3930) },
    },
    -- Sea 2 (4442272183)
    [4442272183] = {
        { Min = 700,  Q = "Area1Quest",      L = 1, Mob = "Raider",               QPos = Vector3.new(-427, 72, 1835),   MPos = Vector3.new(-728, 52, 2345) },
        { Min = 775,  Q = "Area2Quest",      L = 1, Mob = "Swan Pirate",          QPos = Vector3.new(635, 73, 917),     MPos = Vector3.new(1060, 121, 1242) },
        { Min = 875,  Q = "MarineQuest3",    L = 1, Mob = "Marine Lieutenant",    QPos = Vector3.new(-2440, 73, -3217), MPos = Vector3.new(-2821, 73, -3039) },
        { Min = 1000, Q = "ZombieQuest",     L = 1, Mob = "Zombie",               QPos = Vector3.new(-5494, 48, -794),  MPos = Vector3.new(-5657, 78, -928) },
        { Min = 1100, Q = "SnowMountainQuest",L = 1,Mob = "Snow Trooper",         QPos = Vector3.new(607, 401, -5371),  MPos = Vector3.new(549, 427, -5563) },
        { Min = 1250, Q = "IceSideQuest",    L = 1, Mob = "Lab Subordinate",      QPos = Vector3.new(-6061, 15, -4902), MPos = Vector3.new(-5707, 15, -4513) },
        { Min = 1350, Q = "FireSideQuest",   L = 1, Mob = "Magma Ninja",          QPos = Vector3.new(-5429, 15, -5297), MPos = Vector3.new(-5449, 76, -5808) },
        { Min = 1425, Q = "ForgottenQuest",  L = 1, Mob = "Sea Soldier",          QPos = Vector3.new(-3054, 236, -10147),MPos= Vector3.new(-3028, 65, -9777) },
    },
    -- Sea 3 (7449423635)
    [7449423635] = {
        { Min = 1500, Q = "PiratePortQuest", L = 1, Mob = "Pirate Millionaire",   QPos = Vector3.new(-290, 43, 5580),   MPos = Vector3.new(-245, 47, 5584) },
        { Min = 1575, Q = "AmazonQuest",     L = 1, Mob = "Dragon Crew Warrior",  QPos = Vector3.new(5833, 51, -1103),  MPos = Vector3.new(6141, 51, -1340) },
        { Min = 1700, Q = "MarineTreeIsland",L = 1, Mob = "Marine Commodore",     QPos = Vector3.new(2179, 28, -6740),  MPos = Vector3.new(2286, 73, -7157) },
        { Min = 1775, Q = "DeepForestIsland3",L = 1,Mob = "Fishman Raider",       QPos = Vector3.new(-10581, 331, -8761),MPos=Vector3.new(-10407, 331, -8368) },
        { Min = 1850, Q = "DeepForestIsland",L = 1, Mob = "Forest Pirate",        QPos = Vector3.new(-13232, 332, -7626),MPos=Vector3.new(-13274, 332, -7769) },
        { Min = 1975, Q = "HauntedQuest1",   L = 1, Mob = "Reborn Skeleton",      QPos = Vector3.new(-9480, 142, 5567), MPos = Vector3.new(-8763, 165, 6159) },
        { Min = 2075, Q = "NutsIslandQuest", L = 1, Mob = "Peanut Scout",         QPos = Vector3.new(-2104, 38, -10192),MPos = Vector3.new(-2143, 47, -10029) },
        { Min = 2200, Q = "CakeQuest1",      L = 1, Mob = "Cookie Crafter",       QPos = Vector3.new(-2022, 36, -12030),MPos = Vector3.new(-2374, 37, -12125) },
        { Min = 2300, Q = "ChocQuest1",      L = 1, Mob = "Cocoa Warrior",        QPos = Vector3.new(231, 23, -12200),  MPos = Vector3.new(-21, 80, -12352) },
        { Min = 2450, Q = "TikiQuest1",      L = 1, Mob = "Isle Outlaw",          QPos = Vector3.new(-16547, 55, -173), MPos = Vector3.new(-16442, 116, -264) },
    },
}

local function GetBestQuest()
    local list = FarmQuests[game.PlaceId] or FarmQuests[7449423635]
    local myLvl = GetPlayerLevel(LocalPlayer) or 1
    local best = list[1]
    for _, q in ipairs(list) do
        if myLvl >= q.Min then
            best = q
        end
    end
    return best
end

local function EquipToolByType(toolType)
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not char or not hum then return nil end

    for _, t in ipairs(char:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == toolType then
            return t
        end
    end
    for _, t in ipairs(LocalPlayer.Backpack:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == toolType then
            pcall(function() hum:EquipTool(t) end)
            return t
        end
    end
    return nil
end

local function FindNearestMob(mobName)
    local enemies = Workspace:FindFirstChild("Enemies")
    if not enemies then return nil end
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local bestMob, bestDist = nil, math.huge
    for _, m in ipairs(enemies:GetChildren()) do
        if (not mobName or m.Name == mobName) then
            local hum = m:FindFirstChildOfClass("Humanoid")
            local root = m:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health > 0 then
                local d = myRoot and (root.Position - myRoot.Position).Magnitude or 0
                if d < bestDist then
                    bestDist = d
                    bestMob = m
                end
            end
        end
    end
    return bestMob
end

local FarmBodyVel = nil

local function StopFarmFlight()
    if FarmBodyVel then
        pcall(function() FarmBodyVel:Destroy() end)
        FarmBodyVel = nil
    end
    local char = LocalPlayer.Character
    if char then
        SetCharacterNoclip(char, false)
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then hum.PlatformStand = false end
    end
end

AddConnection(RunService.Stepped:Connect(function()
    if State.Unloaded then return end
    if State.AutoFarmLevel or State.AutoFarmMastery or State.AutoBone then
        local char = LocalPlayer.Character
        if char then
            SetCharacterNoclip(char, true)
        end
    end
end))

local function FlyStepTo(destPos, dt)
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum or hum.Health <= 0 then return false end

    hum.PlatformStand = true
    if not FarmBodyVel or FarmBodyVel.Parent ~= root then
        if FarmBodyVel then pcall(function() FarmBodyVel:Destroy() end) end
        local bv = Instance.new("BodyVelocity")
        bv.Name = "BF_FarmStabilizer"
        bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
        bv.Velocity = Vector3.zero
        bv.P = 9e4
        bv.Parent = root
        FarmBodyVel = bv
    end
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero

    -- Rescue if ever clipped below sea level / underground
    if root.Position.Y < 5 then
        root.CFrame = CFrame.new(root.Position.X, math.max(destPos.Y + 60, 120), root.Position.Z) * root.CFrame.Rotation
    end

    -- Smooth 3D arc over water/cliffs without abrupt vertical-only stalls
    local horizDist = Vector2.new(destPos.X - root.Position.X, destPos.Z - root.Position.Z).Magnitude
    local targetPoint = destPos
    if horizDist > 120 then
        local safeY = math.max(destPos.Y + 120, 220)
        targetPoint = Vector3.new(destPos.X, safeY, destPos.Z)
    end

    local diff = targetPoint - root.Position
    local dist = diff.Magnitude
    if horizDist <= 8 and math.abs(destPos.Y - root.Position.Y) <= 8 then
        root.CFrame = CFrame.new(destPos) * root.CFrame.Rotation
        return true
    end
    -- 250 studs/s is Blox Fruits' sweet spot (zero anti-teleport rubberband pauses)
    local safeSpeed = math.min(State.TweenSpeed, 250)
    local step = math.min(safeSpeed * math.clamp(dt, 0.005, 0.05), dist)
    if dist > 0.05 then
        root.CFrame = CFrame.new(root.Position + (diff.Unit * step)) * root.CFrame.Rotation
    end
    return false
end

local LastAttackTick = 0
local SkillKeys = { Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V }
local SkillIdx = 1

local function PerformFastAttack(tool)
    local now = os.clock()
    if (now - LastAttackTick) < (State.FastAttack and 0.12 or 0.35) then return end
    LastAttackTick = now
    if tool then
        pcall(function() tool:Activate() end)
    end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton1(Vector2.new(0, 0))
    end)
end

local function CastMasterySkill()
    local vim = game:GetService("VirtualInputManager")
    local key = SkillKeys[SkillIdx]
    SkillIdx = (SkillIdx % #SkillKeys) + 1
    pcall(function()
        vim:SendKeyEvent(true, key, false, game)
        task.wait(0.05)
        vim:SendKeyEvent(false, key, false, game)
    end)
end

local BoneMobs = {
    ["Reborn Skeleton"] = true,
    ["Living Zombie"] = true,
    ["Demonic Soul"] = true,
    ["Posessed Mummy"] = true,
}
local BoneCenterPos = Vector3.new(-9515, 164, 5786)
local LastRandomBoneTick = 0

local function FindNearestBoneMob()
    local enemies = Workspace:FindFirstChild("Enemies")
    if not enemies then return nil end
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local bestMob, bestDist = nil, math.huge
    for _, m in ipairs(enemies:GetChildren()) do
        if BoneMobs[m.Name] then
            local hum = m:FindFirstChildOfClass("Humanoid")
            local root = m:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health > 0 then
                local d = myRoot and (root.Position - myRoot.Position).Magnitude or 0
                if d < bestDist then
                    bestDist = d
                    bestMob = m
                end
            end
        end
    end
    return bestMob
end

local LastSeaTravelTick = 0
local function CheckAutoSeaTravel(now)
    if (now - LastSeaTravelTick) < 5 then return false end
    local myLvl = GetPlayerLevel(LocalPlayer) or 1
    local comm = GetCommRemote()
    if not comm then return false end

    -- In Sea 1 (2753915549) or Sea 2 (4442272183), auto-travel to Sea 3 if Lv >= 1500
    if game.PlaceId ~= 7449423635 and myLvl >= 1500 then
        LastSeaTravelTick = now
        pcall(function() comm:InvokeServer("TravelZou") end)
        return true
    end
    -- In Sea 1, auto-travel to Sea 2 if 700 <= Lv < 1500
    if game.PlaceId == 2753915549 and myLvl >= 700 then
        LastSeaTravelTick = now
        pcall(function() comm:InvokeServer("TravelDressrosa") end)
        return true
    end
    return false
end

local function GetLiveQuestPos(q)
    local npcs = Workspace:FindFirstChild("NPCs")
    if npcs then
        local mob = FindNearestMob(q.Mob)
        local anchor = (mob and mob:FindFirstChild("HumanoidRootPart") and mob.HumanoidRootPart.Position) or q.QPos
        local bestPos, bestDist = nil, 1500
        for _, npc in ipairs(npcs:GetChildren()) do
            local lower = string.lower(npc.Name)
            if string.find(lower, "quest", 1, true) or string.find(lower, "giver", 1, true) then
                local nRoot = npc:FindFirstChild("HumanoidRootPart") or npc:FindFirstChild("Head")
                if nRoot then
                    local d = (nRoot.Position - anchor).Magnitude
                    if d < bestDist then
                        bestDist = d
                        bestPos = nRoot.Position
                    end
                end
            end
        end
        if bestPos then return bestPos end
    end
    return q.QPos
end

local LastQuestTick = 0
task.spawn(function()
    local lastStep = os.clock()
    while not State.Unloaded do
        local now = os.clock()
        local dt = now - lastStep
        lastStep = now

        if State.AutoRandomBone and (now - LastRandomBoneTick) > 2.5 then
            LastRandomBoneTick = now
            local comm = GetCommRemote()
            if comm then
                pcall(function() comm:InvokeServer("Bones", "Buy", 1, 1) end)
            end
        end

        if State.AutoFarmLevel or State.AutoFarmMastery or State.AutoBone then
            if (State.AutoFarmLevel or State.AutoBone) and CheckAutoSeaTravel(now) then
                task.wait(2)
            end
            local char = LocalPlayer.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")

            if char and root and hum and hum.Health > 0 then
                -- Ensure Buso Aura is active while farming
                if not char:FindFirstChild("HasBuso") then
                    local comm = GetCommRemote()
                    if comm then pcall(function() comm:InvokeServer("Buso") end) end
                end

                if State.AutoBone then
                    local mob = FindNearestBoneMob()
                    if mob then
                        local mRoot = mob:FindFirstChild("HumanoidRootPart")
                        local mHum = mob:FindFirstChildOfClass("Humanoid")
                        if mRoot and mHum and mHum.Health > 0 then
                            if State.BringMobs then
                                local enemies = Workspace:FindFirstChild("Enemies")
                                if enemies then
                                    for _, other in ipairs(enemies:GetChildren()) do
                                        if other ~= mob and BoneMobs[other.Name] then
                                            local oRoot = other:FindFirstChild("HumanoidRootPart")
                                            local oHum = other:FindFirstChildOfClass("Humanoid")
                                            if oRoot and oHum and oHum.Health > 0 and (oRoot.Position - mRoot.Position).Magnitude <= 350 then
                                                oRoot.CanCollide = false
                                                oRoot.CFrame = mRoot.CFrame
                                                oHum.WalkSpeed = 0
                                            end
                                        end
                                    end
                                end
                            end

                            FlyStepTo(mRoot.Position + Vector3.new(0, State.FarmHeight, 0), dt)

                            local hpPct = (mHum.Health / math.max(mHum.MaxHealth, 1)) * 100
                            if State.AutoFarmMastery and hpPct <= State.MasteryKillHP then
                                local mTool = EquipToolByType(State.MasteryWeapon)
                                PerformFastAttack(mTool)
                                CastMasterySkill()
                            else
                                local fTool = EquipToolByType(State.FarmWeapon)
                                PerformFastAttack(fTool)
                            end
                        end
                    else
                        FlyStepTo(BoneCenterPos + Vector3.new(0, State.FarmHeight, 0), dt)
                    end
                else
                    local q = GetBestQuest()
                    local pg = LocalPlayer:FindFirstChild("PlayerGui")
                    local mainGui = pg and pg:FindFirstChild("Main")
                    local questFrame = mainGui and mainGui:FindFirstChild("Quest")
                    local hasQuest = questFrame and questFrame.Visible

                    if State.AutoFarmLevel and not hasQuest then
                        -- Try starting quest directly first; if proximity is required, fly to live Quest NPC
                        if (now - LastQuestTick) > 0.8 then
                            LastQuestTick = now
                            local comm = GetCommRemote()
                            if comm then
                                pcall(function() comm:InvokeServer("StartQuest", q.Q, q.L) end)
                            end
                        end
                        local liveQPos = GetLiveQuestPos(q)
                        FlyStepTo(liveQPos + Vector3.new(0, 4, 0), dt)
                    else
                        local targetMobName = State.AutoFarmLevel and q.Mob or nil
                        local mob = FindNearestMob(targetMobName)
                        if mob then
                            local mRoot = mob:FindFirstChild("HumanoidRootPart")
                            local mHum = mob:FindFirstChildOfClass("Humanoid")
                            if mRoot and mHum and mHum.Health > 0 then
                                if State.BringMobs then
                                    local enemies = Workspace:FindFirstChild("Enemies")
                                    if enemies then
                                        for _, other in ipairs(enemies:GetChildren()) do
                                            if other ~= mob and other.Name == mob.Name then
                                                local oRoot = other:FindFirstChild("HumanoidRootPart")
                                                local oHum = other:FindFirstChildOfClass("Humanoid")
                                                if oRoot and oHum and oHum.Health > 0 and (oRoot.Position - mRoot.Position).Magnitude <= 250 then
                                                    oRoot.CanCollide = false
                                                    oRoot.CFrame = mRoot.CFrame
                                                    oHum.WalkSpeed = 0
                                                end
                                            end
                                        end
                                    end
                                end

                                FlyStepTo(mRoot.Position + Vector3.new(0, State.FarmHeight, 0), dt)

                                local hpPct = (mHum.Health / math.max(mHum.MaxHealth, 1)) * 100
                                if State.AutoFarmMastery and hpPct <= State.MasteryKillHP then
                                    local mTool = EquipToolByType(State.MasteryWeapon)
                                    PerformFastAttack(mTool)
                                    CastMasterySkill()
                                else
                                    local fTool = EquipToolByType(State.FarmWeapon)
                                    PerformFastAttack(fTool)
                                end
                            end
                        elseif State.AutoFarmLevel then
                            FlyStepTo(q.MPos + Vector3.new(0, State.FarmHeight, 0), dt)
                        end
                    end
                end
            end
        end

        RunService.Heartbeat:Wait()
    end
end)
