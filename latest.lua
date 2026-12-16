--[[
    BoostUI
    A single-file Roblox UI library: windows, tabs, sections, elements,
    a live search bar, and an optional key-system gate.

    Usage:
        local BoostUI = loadstring(game:HttpGet("<raw url>"))()
        local Window = BoostUI:CreateWindow({
            Name = "BoostUI",
            KeySystem = true,
            Key = { "EXAMPLE-KEY-1" },
            SaveKey = true,
        })
        local Tab = Window:CreateTab("Main")
        local Section = Tab:CreateSection("Stuff")
        Section:CreateButton({ Name = "Click me", Callback = function() end })
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local BoostUI = {}
BoostUI.__index = BoostUI

-- ===== Theme =====
local Theme = {
    Background = Color3.fromRGB(24, 24, 27),
    Secondary = Color3.fromRGB(32, 32, 36),
    Tertiary = Color3.fromRGB(42, 42, 48),
    Stroke = Color3.fromRGB(56, 56, 64),
    Accent = Color3.fromRGB(90, 110, 255),
    Text = Color3.fromRGB(235, 235, 240),
    SubText = Color3.fromRGB(160, 160, 170),
    Font = Enum.Font.Gotham,
    FontBold = Enum.Font.GothamBold,
}

-- ===== Helpers =====
local function create(class, props, children)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do
        inst[k] = v
    end
    for _, child in ipairs(children or {}) do
        child.Parent = inst
    end
    return inst
end

local function corner(radius)
    return create("UICorner", { CornerRadius = UDim.new(0, radius or 6) })
end

local function stroke(color, thickness)
    return create("UIStroke", {
        Color = color or Theme.Stroke,
        Thickness = thickness or 1,
    })
end

local function padding(all)
    return create("UIPadding", {
        PaddingTop = UDim.new(0, all),
        PaddingBottom = UDim.new(0, all),
        PaddingLeft = UDim.new(0, all),
        PaddingRight = UDim.new(0, all),
    })
end

local function tween(inst, props, time, style, dir)
    local t = TweenService:Create(
        inst,
        TweenInfo.new(time or 0.18, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
        props
    )
    t:Play()
    return t
end

local function makeDraggable(frame, handle)
    local dragging = false
    local dragStart, startPos

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    handle.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- ===== Root ScreenGui =====
local function getScreenGui()
    local existing = PlayerGui:FindFirstChild("BoostUI")
    if existing then
        existing:Destroy()
    end
    local gui = create("ScreenGui", {
        Name = "BoostUI",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder = 100,
    })
    local ok = pcall(function()
        gui.Parent = game:GetService("CoreGui")
    end)
    if not ok then
        gui.Parent = PlayerGui
    end
    return gui
end

-- ===== Notifications =====
local NotifyHolder

local function ensureNotifyHolder(screenGui)
    if NotifyHolder and NotifyHolder.Parent then
        return NotifyHolder
    end
    NotifyHolder = create("Frame", {
        Name = "Notifications",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -16, 1, -16),
        Size = UDim2.new(0, 280, 1, -32),
        Parent = screenGui,
    }, {
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            VerticalAlignment = Enum.VerticalAlignment.Bottom,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            Padding = UDim.new(0, 8),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })
    return NotifyHolder
end

function BoostUI:Notify(opts)
    opts = opts or {}
    local holder = ensureNotifyHolder(self.ScreenGui)
    local card = create("Frame", {
        BackgroundColor3 = Theme.Secondary,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Parent = holder,
    }, { corner(8), stroke(), padding(12) })

    create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 18),
        Font = Theme.FontBold,
        TextSize = 14,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = opts.Title or "Notification",
        Parent = card,
    })

    create("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, 20),
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Font = Theme.Font,
        TextSize = 13,
        TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
        Text = opts.Content or "",
        Parent = card,
    })

    task.delay(opts.Duration or 4, function()
        if card and card.Parent then
            tween(card, { BackgroundTransparency = 1 }, 0.25)
            task.wait(0.25)
            card:Destroy()
        end
    end)
end

-- ===== Key System =====
local function runKeySystem(screenGui, cfg, onSuccess)
    local keys = cfg.Key or {}
    if type(keys) == "string" then
        keys = { keys }
    end

    local function isValidKey(input)
        for _, k in ipairs(keys) do
            if input == k then
                return true
            end
        end
        return false
    end

    -- optional local save so the player isn't asked every session
    local saveFile = "BoostUI_Key.txt"
    if cfg.SaveKey and isfile and isfile(saveFile) then
        local saved = readfile(saveFile)
        if isValidKey(saved) then
            onSuccess()
            return
        end
    end

    local overlay = create("Frame", {
        Name = "KeySystem",
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 0.4,
        Size = UDim2.fromScale(1, 1),
        Parent = screenGui,
    })

    local box = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(0, 340, 0, 220),
        BackgroundColor3 = Theme.Background,
        Parent = overlay,
    }, { corner(10), stroke(), padding(20) })

    create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 24),
        Font = Theme.FontBold,
        TextSize = 18,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = (cfg.Name or "BoostUI") .. " — Key Required",
        Parent = box,
    })

    create("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, 28),
        Size = UDim2.new(1, 0, 0, 34),
        Font = Theme.Font,
        TextSize = 13,
        TextColor3 = Theme.SubText,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = cfg.Note or "Enter your key to continue.",
        Parent = box,
    })

    local input = create("TextBox", {
        Position = UDim2.new(0, 0, 0, 70),
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = Theme.Secondary,
        Text = "",
        PlaceholderText = "Key...",
        PlaceholderColor3 = Theme.SubText,
        TextColor3 = Theme.Text,
        Font = Theme.Font,
        TextSize = 14,
        ClearTextOnFocus = false,
        Parent = box,
    }, { corner(6), stroke(), padding(8) })

    local status = create("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, 112),
        Size = UDim2.new(1, 0, 0, 18),
        Font = Theme.Font,
        TextSize = 12,
        TextColor3 = Color3.fromRGB(220, 90, 90),
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "",
        Parent = box,
    })

    local submit = create("TextButton", {
        Position = UDim2.new(0, 0, 0, 140),
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = Theme.Accent,
        Text = "Submit",
        Font = Theme.FontBold,
        TextSize = 14,
        TextColor3 = Color3.fromRGB(255, 255, 255),
        AutoButtonColor = false,
        Parent = box,
    }, { corner(6) })

    if cfg.KeyLink then
        local linkBtn = create("TextButton", {
            Position = UDim2.new(0, 0, 0, 182),
            Size = UDim2.new(1, 0, 0, 20),
            BackgroundTransparency = 1,
            Text = "Get a key",
            Font = Theme.Font,
            TextSize = 12,
            TextColor3 = Theme.Accent,
            Parent = box,
        })
        linkBtn.MouseButton1Click:Connect(function()
            if setclipboard then
                setclipboard(cfg.KeyLink)
            end
            status.TextColor3 = Theme.SubText
            status.Text = "Link copied to clipboard."
        end)
    end

    submit.MouseEnter:Connect(function() tween(submit, { BackgroundColor3 = Color3.fromRGB(110, 128, 255) }, 0.1) end)
    submit.MouseLeave:Connect(function() tween(submit, { BackgroundColor3 = Theme.Accent }, 0.1) end)

    local function attempt()
        local text = input.Text
        if isValidKey(text) then
            if cfg.SaveKey and writefile then
                writefile(saveFile, text)
            end
            overlay:Destroy()
            onSuccess()
        else
            status.Text = "Invalid key. Try again."
            tween(box, { Position = UDim2.fromScale(0.5, 0.5) }, 0.05)
        end
    end

    submit.MouseButton1Click:Connect(attempt)
    input.FocusLost:Connect(function(enterPressed)
        if enterPressed then
            attempt()
        end
    end)
end

-- ===== Window =====
function BoostUI:CreateWindow(cfg)
    cfg = cfg or {}
    local screenGui = getScreenGui()

    local self_ = setmetatable({}, BoostUI)
    self_.ScreenGui = screenGui
    self_.Tabs = {}
    self_.SearchIndex = {} -- {name=string, instance=Frame, tabButton=Frame}

    local main = create("Frame", {
        Name = "Main",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(0, cfg.Width or 560, 0, cfg.Height or 380),
        BackgroundColor3 = Theme.Background,
        Visible = not cfg.KeySystem,
        Parent = screenGui,
    }, { corner(10), stroke() })

    local topBar = create("Frame", {
        Name = "TopBar",
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = Theme.Secondary,
        Parent = main,
    }, { corner(10) })

    -- square off the bottom corners of the rounded top bar
    create("Frame", {
        Position = UDim2.new(0, 0, 1, -10),
        Size = UDim2.new(1, 0, 0, 10),
        BackgroundColor3 = Theme.Secondary,
        BorderSizePixel = 0,
        Parent = topBar,
    })

    create("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 14, 0, 0),
        Size = UDim2.new(0.5, 0, 1, 0),
        Font = Theme.FontBold,
        TextSize = 16,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = cfg.Name or "BoostUI",
        Parent = topBar,
    })

    local closeBtn = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.new(0, 26, 0, 26),
        BackgroundColor3 = Theme.Tertiary,
        Text = "✕",
        TextColor3 = Theme.Text,
        Font = Theme.Font,
        TextSize = 14,
        Parent = topBar,
    }, { corner(6) })
    closeBtn.MouseButton1Click:Connect(function()
        main.Visible = false
    end)

    makeDraggable(main, topBar)

    -- search bar
    local searchBar = create("Frame", {
        Position = UDim2.new(0, 10, 0, 50),
        Size = UDim2.new(1, -20, 0, 32),
        BackgroundColor3 = Theme.Secondary,
        Parent = main,
    }, { corner(6), stroke(), padding(6) })

    local searchInput = create("TextBox", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        PlaceholderText = "Search...",
        PlaceholderColor3 = Theme.SubText,
        Text = "",
        TextColor3 = Theme.Text,
        Font = Theme.Font,
        TextSize = 13,
        ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = searchBar,
    })

    -- tab bar
    local tabBar = create("Frame", {
        Position = UDim2.new(0, 10, 0, 90),
        Size = UDim2.new(0, 130, 1, -100),
        BackgroundColor3 = Theme.Secondary,
        Parent = main,
    }, { corner(8) })

    local tabList = create("UIListLayout", {
        Padding = UDim.new(0, 4),
        SortOrder = Enum.SortOrder.LayoutOrder,
    })
    tabList.Parent = tabBar
    create("UIPadding", {
        PaddingTop = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 8),
    }).Parent = tabBar

    -- content area
    local content = create("Frame", {
        Position = UDim2.new(0, 150, 0, 90),
        Size = UDim2.new(1, -160, 1, -100),
        BackgroundTransparency = 1,
        Parent = main,
    })

    self_.Main = main
    self_.TabBar = tabBar
    self_.Content = content

    -- live search: filters elements across every tab's page by name
    searchInput:GetPropertyChangedSignal("Text"):Connect(function()
        local q = searchInput.Text:lower()
        for _, entry in ipairs(self_.SearchIndex) do
            local match = q == "" or entry.name:lower():find(q, 1, true) ~= nil
            entry.instance.Visible = match
        end
    end)

    -- toggle UI visibility with Right Control (common convention, like Rayfield)
    UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if input.KeyCode == Enum.KeyCode.RightControl then
            main.Visible = not main.Visible
        end
    end)

    if cfg.KeySystem then
        runKeySystem(screenGui, cfg, function()
            main.Visible = true
        end)
    end

    return self_
end

-- ===== Tab =====
function BoostUI:CreateTab(name)
    local tabButton = create("TextButton", {
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = Theme.Tertiary,
        Text = name,
        Font = Theme.Font,
        TextSize = 13,
        TextColor3 = Theme.SubText,
        AutoButtonColor = false,
        Parent = self.TabBar,
    }, { corner(6) })

    local page = create("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.Accent,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticCanvasSize.Y,
        Visible = false,
        Parent = self.Content,
    })

    local layout = create("UIListLayout", {
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    })
    layout.Parent = page

    local tab = setmetatable({
        Window = self,
        Page = page,
        Button = tabButton,
    }, { __index = BoostUI })

    tabButton.MouseButton1Click:Connect(function()
        for _, t in ipairs(self.Tabs) do
            t.Page.Visible = false
            t.Button.BackgroundColor3 = Theme.Tertiary
            t.Button.TextColor3 = Theme.SubText
        end
        page.Visible = true
        tabButton.BackgroundColor3 = Theme.Accent
        tabButton.TextColor3 = Theme.Text
    end)

    table.insert(self.Tabs, tab)
    if #self.Tabs == 1 then
        page.Visible = true
        tabButton.BackgroundColor3 = Theme.Accent
        tabButton.TextColor3 = Theme.Text
    end

    return tab
end

-- ===== Section =====
function BoostUI:CreateSection(name)
    local section = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Secondary,
        Parent = self.Page,
    }, { corner(8), stroke(), padding(10) })

    create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 20),
        Font = Theme.FontBold,
        TextSize = 14,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = name,
        Parent = section,
    })

    local holder = create("Frame", {
        Position = UDim2.new(0, 0, 0, 24),
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = section,
    })
    create("UIListLayout", {
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }).Parent = holder

    local window = self.Window
    local sec = setmetatable({
        Window = window,
        Holder = holder,
        SectionFrame = section,
    }, { __index = BoostUI })

    return sec
end

local function registerSearch(sec, name, instance)
    table.insert(sec.Window.SearchIndex, { name = name, instance = instance })
end

-- ===== Elements =====
function BoostUI:CreateButton(opts)
    opts = opts or {}
    local btn = create("TextButton", {
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = Theme.Tertiary,
        Text = opts.Name or "Button",
        Font = Theme.Font,
        TextSize = 13,
        TextColor3 = Theme.Text,
        AutoButtonColor = false,
        Parent = self.Holder,
    }, { corner(6) })

    btn.MouseEnter:Connect(function() tween(btn, { BackgroundColor3 = Theme.Stroke }, 0.1) end)
    btn.MouseLeave:Connect(function() tween(btn, { BackgroundColor3 = Theme.Tertiary }, 0.1) end)
    btn.MouseButton1Click:Connect(function()
        if opts.Callback then
            local ok, err = pcall(opts.Callback)
            if not ok then
                warn("[BoostUI] Button callback error: " .. tostring(err))
            end
        end
    end)

    registerSearch(self, opts.Name or "Button", btn)
    return btn
end

function BoostUI:CreateToggle(opts)
    opts = opts or {}
    local state = opts.Default or false

    local row = create("Frame", {
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = Theme.Tertiary,
        Parent = self.Holder,
    }, { corner(6), padding(8) })

    create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0.75, 0, 1, 0),
        Font = Theme.Font,
        TextSize = 13,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = opts.Name or "Toggle",
        Parent = row,
    })

    local switch = create("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, 40, 0, 20),
        BackgroundColor3 = state and Theme.Accent or Theme.Stroke,
        Parent = row,
    }, { corner(10) })

    local knob = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
        Size = UDim2.new(0, 16, 0, 16),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        Parent = switch,
    }, { corner(8) })

    local click = create("TextButton", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        Text = "",
        Parent = row,
    })

    local function set(value, fire)
        state = value
        tween(switch, { BackgroundColor3 = state and Theme.Accent or Theme.Stroke }, 0.12)
        tween(knob, { Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0) }, 0.12)
        if fire and opts.Callback then
            local ok, err = pcall(opts.Callback, state)
            if not ok then
                warn("[BoostUI] Toggle callback error: " .. tostring(err))
            end
        end
    end

    click.MouseButton1Click:Connect(function()
        set(not state, true)
    end)

    registerSearch(self, opts.Name or "Toggle", row)
    return { Set = function(_, v) set(v, true) end, Get = function() return state end }
end

function BoostUI:CreateSlider(opts)
    opts = opts or {}
    local min = opts.Min or 0
    local max = opts.Max or 100
    local value = math.clamp(opts.Default or min, min, max)

    local row = create("Frame", {
        Size = UDim2.new(1, 0, 0, 44),
        BackgroundColor3 = Theme.Tertiary,
        Parent = self.Holder,
    }, { corner(6), padding(8) })

    create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0.7, 0, 0, 16),
        Font = Theme.Font,
        TextSize = 13,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = opts.Name or "Slider",
        Parent = row,
    })

    local valueLabel = create("TextLabel", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(0.3, 0, 0, 16),
        BackgroundTransparency = 1,
        Font = Theme.Font,
        TextSize = 13,
        TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Right,
        Text = tostring(value),
        Parent = row,
    })

    local track = create("Frame", {
        Position = UDim2.new(0, 0, 0, 24),
        Size = UDim2.new(1, 0, 0, 6),
        BackgroundColor3 = Theme.Stroke,
        Parent = row,
    }, { corner(3) })

    local fillRatio = (value - min) / (max - min)
    local fill = create("Frame", {
        Size = UDim2.new(fillRatio, 0, 1, 0),
        BackgroundColor3 = Theme.Accent,
        Parent = track,
    }, { corner(3) })

    local dragging = false

    local function updateFromX(x)
        local relative = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        value = math.floor(min + (max - min) * relative + 0.5)
        fill.Size = UDim2.new(relative, 0, 1, 0)
        valueLabel.Text = tostring(value)
        if opts.Callback then
            local ok, err = pcall(opts.Callback, value)
            if not ok then
                warn("[BoostUI] Slider callback error: " .. tostring(err))
            end
        end
    end

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            updateFromX(input.Position.X)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            updateFromX(input.Position.X)
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    registerSearch(self, opts.Name or "Slider", row)
    return { Set = function(_, v) updateFromX(track.AbsolutePosition.X + (math.clamp(v, min, max) - min) / (max - min) * track.AbsoluteSize.X) end, Get = function() return value end }
end

function BoostUI:CreateDropdown(opts)
    opts = opts or {}
    local options = opts.Options or {}
    local selected = opts.Default or options[1]
    local open = false

    local row = create("Frame", {
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = Theme.Tertiary,
        ClipsDescendants = false,
        Parent = self.Holder,
    }, { corner(6) })

    local head = create("TextButton", {
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundTransparency = 1,
        Text = "",
        Parent = row,
    })

    create("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 10, 0, 0),
        Size = UDim2.new(0.6, 0, 1, 0),
        Font = Theme.Font,
        TextSize = 13,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = opts.Name or "Dropdown",
        Parent = row,
    })

    local selectedLabel = create("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -28, 0.5, 0),
        Size = UDim2.new(0.35, 0, 1, 0),
        BackgroundTransparency = 1,
        Font = Theme.Font,
        TextSize = 13,
        TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Right,
        Text = tostring(selected or ""),
        Parent = row,
    })

    local list = create("Frame", {
        Position = UDim2.new(0, 0, 0, 34),
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Secondary,
        Visible = false,
        ZIndex = 5,
        Parent = row,
    }, { corner(6), stroke(), padding(4) })

    create("UIListLayout", {
        Padding = UDim.new(0, 2),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }).Parent = list

    local function setSelected(v, fire)
        selected = v
        selectedLabel.Text = tostring(v)
        if fire and opts.Callback then
            local ok, err = pcall(opts.Callback, v)
            if not ok then
                warn("[BoostUI] Dropdown callback error: " .. tostring(err))
            end
        end
    end

    for _, option in ipairs(options) do
        local optBtn = create("TextButton", {
            Size = UDim2.new(1, 0, 0, 26),
            BackgroundColor3 = Theme.Tertiary,
            Text = tostring(option),
            Font = Theme.Font,
            TextSize = 12,
            TextColor3 = Theme.Text,
            AutoButtonColor = false,
            Parent = list,
        }, { corner(4) })
        optBtn.MouseButton1Click:Connect(function()
            setSelected(option, true)
            list.Visible = false
            open = false
        end)
    end

    head.MouseButton1Click:Connect(function()
        open = not open
        list.Visible = open
    end)

    registerSearch(self, opts.Name or "Dropdown", row)
    return { Set = function(_, v) setSelected(v, true) end, Get = function() return selected end }
end

function BoostUI:CreateTextbox(opts)
    opts = opts or {}
    local row = create("Frame", {
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = Theme.Tertiary,
        Parent = self.Holder,
    }, { corner(6), padding(6) })

    create("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0.4, 0, 1, 0),
        Font = Theme.Font,
        TextSize = 13,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = opts.Name or "Textbox",
        Parent = row,
    })

    local box = create("TextBox", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0.55, 0, 1, 0),
        BackgroundColor3 = Theme.Secondary,
        Text = opts.Default or "",
        PlaceholderText = opts.Placeholder or "",
        TextColor3 = Theme.Text,
        PlaceholderColor3 = Theme.SubText,
        Font = Theme.Font,
        TextSize = 12,
        ClearTextOnFocus = false,
        Parent = row,
    }, { corner(4), padding(6) })

    box.FocusLost:Connect(function(enterPressed)
        if opts.Callback then
            local ok, err = pcall(opts.Callback, box.Text, enterPressed)
            if not ok then
                warn("[BoostUI] Textbox callback error: " .. tostring(err))
            end
        end
    end)

    registerSearch(self, opts.Name or "Textbox", row)
    return { Set = function(_, v) box.Text = v end, Get = function() return box.Text end }
end

function BoostUI:CreateLabel(text)
    local label = create("TextLabel", {
        Size = UDim2.new(1, 0, 0, 20),
        BackgroundTransparency = 1,
        Font = Theme.Font,
        TextSize = 13,
        TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text or "",
        Parent = self.Holder,
    })
    registerSearch(self, text or "Label", label)
    return label
end

return BoostUI
