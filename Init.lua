--[[
    CleanKeySystem - Minimal modern key prompt UI
    Open-source, self-contained, no external APIs.
]]

local SharedEnv = (type(getgenv) == "function" and getgenv()) or _G

local Players           = game:GetService("Players")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local CoreGui           = game:GetService("CoreGui")

local KeySystem = {
    Version     = "1.0.0",
    ActivePrompt = nil,
    Connections = {},
    Theme = {
        Background   = Color3.fromRGB(14, 14, 16),
        Panel        = Color3.fromRGB(22, 22, 26),
        Element      = Color3.fromRGB(32, 32, 38),
        Hover        = Color3.fromRGB(42, 42, 50),
        Outline      = Color3.fromRGB(55, 55, 65),
        Accent       = Color3.fromRGB(255, 140, 40),
        AccentHover  = Color3.fromRGB(255, 160, 60),
        Text         = Color3.fromRGB(240, 240, 245),
        Muted        = Color3.fromRGB(140, 140, 155),
        Success      = Color3.fromRGB(100, 220, 140),
        Danger       = Color3.fromRGB(255, 90, 90),
    },
    Animation = {
        Time      = 0.22,
        Style     = Enum.EasingStyle.Quint,
        Direction = Enum.EasingDirection.Out,
    },
}

KeySystem.__index = KeySystem

------------------------------------------------------------
-- Helpers
------------------------------------------------------------
function KeySystem:Trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function KeySystem:Create(className, props)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do
        inst[k] = v
    end
    return inst
end

function KeySystem:Tween(obj, props, info)
    if not obj then return nil end
    local ti = info or TweenInfo.new(
        self.Animation.Time,
        self.Animation.Style,
        self.Animation.Direction
    )
    local tw = TweenService:Create(obj, ti, props)
    tw:Play()
    return tw
end

function KeySystem:Connect(signal, callback)
    local conn = signal:Connect(callback)
    table.insert(self.Connections, conn)
    return conn
end

function KeySystem:ProtectGui(gui)
    if syn and syn.protect_gui then
        pcall(syn.protect_gui, gui)
    elseif protectgui then
        pcall(protectgui, gui)
    end
end

function KeySystem:GetGuiParent()
    if type(gethui) == "function" then
        local ok, result = pcall(gethui)
        if ok and result then return result end
    end
    if CoreGui then return CoreGui end
    local lp = Players.LocalPlayer
    while not lp do
        task.wait()
        lp = Players.LocalPlayer
    end
    return lp:WaitForChild("PlayerGui")
end

function KeySystem:Copy(text)
    if type(setclipboard) == "function" then
        return pcall(setclipboard, text)
    end
    return false
end

------------------------------------------------------------
-- Prompt
------------------------------------------------------------
--[[
    options = {
        Title         = string,
        Subtitle      = string,
        Status        = string,          -- initial status text
        Placeholder   = string,
        InitialKey    = string,
        Discord       = string,          -- link copied by secondary button
        GetKeyText    = string,          -- secondary button label
        SubmitText    = string,
        CheckingText  = string,
        SuccessText   = string,
        OnSubmit      = function(key, setStatus, close, prompt) -> valid:boolean, message?:string
        OnSuccess     = function(key)
        OnGetKey      = function(prompt)  -- optional override
    }
]]
function KeySystem:Prompt(options)
    options = options or {}

    if self.ActivePrompt and self.ActivePrompt.Close then
        self.ActivePrompt:Close(true)
    end

    local theme = self.Theme
    local isMobile = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

    local prompt = {
        Library     = self,
        Connections = {},
        Closed      = false,
        Submitting  = false,
        Items       = {},
    }

    local guiParent = self:GetGuiParent()
    local old = guiParent:FindFirstChild("CleanKeySystemPrompt")
    if old then
        pcall(function() old:Destroy() end)
    end

    -- ScreenGui
    local screenGui = self:Create("ScreenGui", {
        Name            = "CleanKeySystemPrompt",
        ResetOnSpawn    = false,
        IgnoreGuiInset  = true,
        ZIndexBehavior  = Enum.ZIndexBehavior.Sibling,
        DisplayOrder    = 999999,
    })
    prompt.Items.ScreenGui = screenGui
    self:ProtectGui(screenGui)

    -- Full-screen dim
    local overlay = self:Create("TextButton", {
        Size                  = UDim2.new(1, 0, 1, 0),
        BackgroundColor3      = Color3.new(0, 0, 0),
        BackgroundTransparency= 1,
        Text                  = "",
        AutoButtonColor       = false,
        Parent                = screenGui,
    })
    prompt.Items.Overlay = overlay

    -- Card
    local panelWidth = isMobile and 0.92 or 360
    local panel = self:Create("Frame", {
        AnchorPoint           = Vector2.new(0.5, 0.5),
        Position              = UDim2.new(0.5, 0, 0.5, 12),
        Size                  = isMobile and UDim2.new(panelWidth, 0, 0, 0) or UDim2.fromOffset(360, 0),
        AutomaticSize         = Enum.AutomaticSize.Y,
        BackgroundColor3      = theme.Panel,
        BackgroundTransparency= 1,
        BorderSizePixel       = 0,
        ClipsDescendants      = false,
        Parent                = overlay,
    })
    prompt.Items.Panel = panel

    self:Create("UISizeConstraint", {
        MinSize = Vector2.new(280, 0),
        MaxSize = Vector2.new(420, 9999),
        Parent  = panel,
    })
    self:Create("UICorner", { CornerRadius = UDim.new(0, 12), Parent = panel })

    local stroke = self:Create("UIStroke", {
        Color         = theme.Accent,
        Thickness     = 1.2,
        Transparency  = 1,
        Parent        = panel,
    })
    prompt.Items.Stroke = stroke

    local scale = self:Create("UIScale", { Scale = 0.94, Parent = panel })
    prompt.Items.Scale = scale

    -- Soft accent glow (shadow substitute)
    local glow = self:Create("ImageLabel", {
        AnchorPoint     = Vector2.new(0.5, 0.5),
        Position        = UDim2.fromScale(0.5, 0.5),
        Size            = UDim2.new(1, 40, 1, 40),
        BackgroundTransparency = 1,
        Image           = "rbxassetid://5028857084", -- soft circular glow
        ImageColor3     = theme.Accent,
        ImageTransparency = 1,
        ScaleType       = Enum.ScaleType.Slice,
        SliceCenter     = Rect.new(24, 24, 276, 276),
        ZIndex          = panel.ZIndex - 1,
        Parent          = panel,
    })
    prompt.Items.Glow = glow

    local content = self:Create("Frame", {
        BackgroundTransparency = 1,
        Size                   = UDim2.new(1, 0, 0, 0),
        AutomaticSize          = Enum.AutomaticSize.Y,
        Parent                 = panel,
    })
    self:Create("UIPadding", {
        PaddingTop    = UDim.new(0, 20),
        PaddingBottom = UDim.new(0, 20),
        PaddingLeft   = UDim.new(0, 20),
        PaddingRight  = UDim.new(0, 20),
        Parent        = content,
    })
    self:Create("UIListLayout", {
        Padding     = UDim.new(0, 12),
        SortOrder   = Enum.SortOrder.LayoutOrder,
        Parent      = content,
    })

    -- Header
    local header = self:Create("Frame", {
        BackgroundTransparency = 1,
        Size                   = UDim2.new(1, 0, 0, 42),
        LayoutOrder            = 1,
        Parent                 = content,
    })

    local title = self:Create("TextLabel", {
        BackgroundTransparency = 1,
        Size                   = UDim2.new(1, 0, 0, 22),
        Font                   = Enum.Font.GothamBold,
        Text                   = options.Title or "Key System",
        TextColor3            = theme.Text,
        TextSize              = 18,
        TextXAlignment        = Enum.TextXAlignment.Left,
        TextTruncate          = Enum.TextTruncate.AtEnd,
        Parent                 = header,
    })

    self:Create("TextLabel", {
        BackgroundTransparency = 1,
        Position               = UDim2.fromOffset(0, 24),
        Size                   = UDim2.new(1, 0, 0, 16),
        Font                   = Enum.Font.Gotham,
        Text                   = options.Subtitle or "Enter your key to continue",
        TextColor3            = theme.Muted,
        TextSize              = 12,
        TextXAlignment        = Enum.TextXAlignment.Left,
        TextTruncate          = Enum.TextTruncate.AtEnd,
        Parent                 = header,
    })

    -- Accent line under header
    self:Create("Frame", {
        BackgroundColor3 = theme.Accent,
        BackgroundTransparency = 0.3,
        Size             = UDim2.new(1, 0, 0, 1),
        LayoutOrder      = 2,
        Parent           = content,
    })

    -- Status
    local status = self:Create("TextLabel", {
        BackgroundTransparency = 1,
        Size                   = UDim2.new(1, 0, 0, 0),
        AutomaticSize          = Enum.AutomaticSize.Y,
        Font                   = Enum.Font.Gotham,
        Text                   = options.Status or "Paste your key below.",
        TextColor3            = theme.Muted,
        TextSize              = 12,
        TextWrapped           = true,
        TextXAlignment        = Enum.TextXAlignment.Left,
        LayoutOrder            = 3,
        Parent                 = content,
    })
    prompt.Items.Status = status

    -- Input
    local inputFrame = self:Create("Frame", {
        Size               = UDim2.new(1, 0, 0, 38),
        BackgroundColor3   = theme.Element,
        BackgroundTransparency = 0,
        BorderSizePixel    = 0,
        LayoutOrder        = 4,
        Parent             = content,
    })
    prompt.Items.InputFrame = inputFrame
    self:Create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = inputFrame })

    local inputStroke = self:Create("UIStroke", {
        Color        = theme.Outline,
        Thickness    = 1,
        Transparency = 0.6,
        Parent       = inputFrame,
    })
    prompt.Items.InputStroke = inputStroke

    local input = self:Create("TextBox", {
        BackgroundTransparency = 1,
        ClearTextOnFocus       = false,
        Font                   = Enum.Font.Code,
        PlaceholderText        = options.Placeholder or "Paste key here...",
        PlaceholderColor3      = theme.Muted,
        Position               = UDim2.fromOffset(12, 0),
        Size                   = UDim2.new(1, -24, 1, 0),
        Text                   = self:Trim(options.InitialKey),
        TextColor3            = theme.Text,
        TextSize              = 14,
        TextXAlignment        = Enum.TextXAlignment.Left,
        TextTruncate          = Enum.TextTruncate.AtEnd,
        Parent                 = inputFrame,
    })
    prompt.Items.Input = input

    -- Buttons row
    local buttonRow = self:Create("Frame", {
        BackgroundTransparency = 1,
        Size                   = UDim2.new(1, 0, 0, 36),
        LayoutOrder            = 5,
        Parent                 = content,
    })
    self:Create("UIListLayout", {
        FillDirection       = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
        Padding             = UDim.new(0, 10),
        SortOrder           = Enum.SortOrder.LayoutOrder,
        Parent              = buttonRow,
    })

    local getKey = self:Create("TextButton", {
        AutoButtonColor        = false,
        BackgroundColor3       = theme.Element,
        BorderSizePixel        = 0,
        Font                   = Enum.Font.GothamBold,
        LayoutOrder            = 1,
        Size                   = UDim2.new(0.38, -5, 1, 0),
        Text                   = options.GetKeyText or "Get Key",
        TextColor3            = theme.Text,
        TextSize              = 13,
        Parent                 = buttonRow,
    })
    self:Create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = getKey })
    local getKeyStroke = self:Create("UIStroke", {
        Color        = theme.Outline,
        Thickness    = 1,
        Transparency = 0.55,
        Parent       = getKey,
    })

    local submit = self:Create("TextButton", {
        AutoButtonColor  = false,
        BackgroundColor3 = theme.Accent,
        BorderSizePixel  = 0,
        Font             = Enum.Font.GothamBold,
        LayoutOrder      = 2,
        Size             = UDim2.new(0.62, -5, 1, 0),
        Text             = options.SubmitText or "Validate",
        TextColor3      = Color3.fromRGB(20, 18, 15),
        TextSize        = 13,
        Parent           = buttonRow,
    })
    self:Create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = submit })
    local submitStroke = self:Create("UIStroke", {
        Color        = Color3.fromRGB(255, 190, 100),
        Thickness    = 1,
        Transparency = 0.4,
        Parent       = submit,
    })

    ------------------------------------------------------------
    -- Prompt API
    ------------------------------------------------------------
    function prompt:SetStatus(message, color)
        status.Text = tostring(message or "")
        status.TextColor3 = color or theme.Muted
    end

    function prompt:SetSubmitting(value)
        self.Submitting = value == true
        submit.Text = self.Submitting and (options.CheckingText or "Checking...") or (options.SubmitText or "Validate")
        self.Library:Tween(submit, {
            BackgroundColor3 = self.Submitting and theme.AccentHover or theme.Accent,
            BackgroundTransparency = self.Submitting and 0.25 or 0,
        })
        self.Library:Tween(submitStroke, {
            Transparency = self.Submitting and 0.7 or 0.4,
        })
        input.TextEditable = not self.Submitting
    end

    function prompt:GetKey()
        return self.Library:Trim(input.Text)
    end

    function prompt:Close(instant)
        if self.Closed then return end
        self.Closed = true
        self.Library.ActivePrompt = nil
        self.Library:DisconnectAll(self.Connections)

        if instant then
            if screenGui then pcall(function() screenGui:Destroy() end) end
            return
        end

        self.Library:Tween(scale, { Scale = 0.96 })
        self.Library:Tween(panel, {
            Position = UDim2.new(0.5, 0, 0.5, 12),
            BackgroundTransparency = 1,
        })
        self.Library:Tween(overlay, { BackgroundTransparency = 1 })
        self.Library:Tween(stroke, { Transparency = 1 })
        self.Library:Tween(glow, { ImageTransparency = 1 })

        task.delay(0.25, function()
            if screenGui then
                pcall(function() screenGui:Destroy() end)
            end
        end)
    end

    ------------------------------------------------------------
    -- Interactions
    ------------------------------------------------------------
    local function track(conn)
        table.insert(prompt.Connections, conn)
        return conn
    end

    local function hover(btn, strokeObj, normal, hoverCol, normalT, hoverT)
        track(btn.MouseEnter:Connect(function()
            if prompt.Submitting and btn == submit then return end
            self:Tween(btn, { BackgroundColor3 = hoverCol })
            if strokeObj then
                self:Tween(strokeObj, { Color = theme.Accent, Transparency = hoverT or 0.3 })
            end
        end))
        track(btn.MouseLeave:Connect(function()
            if prompt.Submitting and btn == submit then return end
            self:Tween(btn, {
                BackgroundColor3 = normal,
                BackgroundTransparency = (btn == submit) and 0 or 0,
            })
            if strokeObj then
                self:Tween(strokeObj, {
                    Color = (btn == submit) and Color3.fromRGB(255, 190, 100) or theme.Outline,
                    Transparency = normalT or 0.55,
                })
            end
        end))
    end

    hover(getKey, getKeyStroke, theme.Element, theme.Hover, 0.55, 0.3)
    hover(submit, submitStroke, theme.Accent, theme.AccentHover, 0.4, 0.2)

    track(input.Focused:Connect(function()
        self:Tween(inputFrame, { BackgroundColor3 = theme.Hover })
        self:Tween(inputStroke, { Color = theme.Accent, Transparency = 0.25 })
    end))

    track(input.FocusLost:Connect(function(enter)
        self:Tween(inputFrame, { BackgroundColor3 = theme.Element })
        self:Tween(inputStroke, { Color = theme.Outline, Transparency = 0.6 })
        if enter then
            prompt.SubmitKey()
        end
    end))

    function prompt.SubmitKey()
        if prompt.Submitting or prompt.Closed then return end

        local key = prompt:GetKey()
        if key == "" then
            prompt:SetStatus("Please enter a key.", theme.Danger)
            return
        end

        prompt:SetSubmitting(true)
        prompt:SetStatus(options.CheckingStatus or "Validating...", theme.Accent)

        task.spawn(function()
            local ok, valid, message = pcall(function()
                if type(options.OnSubmit) == "function" then
                    return options.OnSubmit(key, function(msg, col)
                        prompt:SetStatus(msg, col)
                    end, function()
                        prompt:Close()
                    end, prompt)
                end
                return false, "No OnSubmit handler provided"
            end)

            if prompt.Closed then return end

            if not ok then
                prompt:SetSubmitting(false)
                prompt:SetStatus("Error: " .. tostring(valid), theme.Danger)
                return
            end

            -- OnSubmit can return:
            --   true / true, "msg"  → success
            --   false / false, "msg" → fail
            --   nil                  → handler already managed the UI
            if valid == nil then
                prompt:SetSubmitting(false)
                return
            end

            if valid then
                prompt:SetStatus(message or "Key accepted!", theme.Success)
                submit.Text = options.SuccessText or "Welcome"
                task.wait(0.55)
                prompt:Close()
                if type(options.OnSuccess) == "function" then
                    task.spawn(options.OnSuccess, key)
                end
            else
                prompt:SetSubmitting(false)
                prompt:SetStatus(message or "Invalid key.", theme.Danger)
            end
        end)
    end

    track(getKey.MouseButton1Click:Connect(function()
        if type(options.OnGetKey) == "function" then
            return options.OnGetKey(prompt)
        end
        local link = self:Trim(options.Discord or "")
        if link == "" then
            prompt:SetStatus("No Discord link configured.", theme.Danger)
            return
        end
        if self:Copy(link) then
            prompt:SetStatus("Discord invite copied to clipboard.", theme.Accent)
        else
            prompt:SetStatus("Discord: " .. link, theme.Accent)
        end
    end))

    track(submit.MouseButton1Click:Connect(prompt.SubmitKey))

    ------------------------------------------------------------
    -- Show
    ------------------------------------------------------------
    screenGui.Parent = guiParent
    self.ActivePrompt = prompt

    task.defer(function()
        self:Tween(overlay, { BackgroundTransparency = 0.45 })
        self:Tween(panel, {
            Position = UDim2.new(0.5, 0, 0.5, 0),
            BackgroundTransparency = 0,
        })
        self:Tween(scale, { Scale = 1 })
        self:Tween(stroke, { Transparency = 0.25 })
        self:Tween(glow, { ImageTransparency = 0.75 })
    end)

    return prompt
end

function KeySystem:DisconnectAll(list)
    for _, conn in ipairs(list or self.Connections) do
        if typeof(conn) == "RBXScriptConnection" then
            pcall(function() conn:Disconnect() end)
        end
    end
end

function KeySystem:Unload()
    if self.ActivePrompt then
        pcall(function() self.ActivePrompt:Close(true) end)
    end
    self:DisconnectAll()
    self.Connections = {}
end

SharedEnv.CleanKeySystem = KeySystem
return KeySystem
