--[[
	BoostUI — Modern Roblox UI Framework
	Single-file ModuleScript. Load with:
		local BoostUI = loadstring(game:HttpGet("..."))()
	or require() if placed as a ModuleScript.
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local BoostUI = {}
BoostUI.__index = BoostUI
BoostUI.Flags = {} -- global value store, keyed by Flag name, for ConfigManager

--============================================================
-- THEMES
--============================================================

local Themes = {
	DarkPurple = {
		Background        = Color3.fromRGB(16, 17, 22),
		SecondaryBackground = Color3.fromRGB(24, 25, 34),
		ComponentBackground = Color3.fromRGB(32, 33, 45),
		Accent            = Color3.fromRGB(139, 92, 246),
		SecondaryAccent   = Color3.fromRGB(99, 102, 241),
		Text              = Color3.fromRGB(245, 243, 255),
		SecondaryText     = Color3.fromRGB(153, 153, 170),
		Border            = Color3.fromRGB(48, 49, 61),
	},
	Light = {
		Background        = Color3.fromRGB(245, 245, 248),
		SecondaryBackground = Color3.fromRGB(235, 235, 240),
		ComponentBackground = Color3.fromRGB(255, 255, 255),
		Accent            = Color3.fromRGB(99, 92, 246),
		SecondaryAccent   = Color3.fromRGB(79, 82, 221),
		Text              = Color3.fromRGB(20, 20, 24),
		SecondaryText     = Color3.fromRGB(90, 90, 100),
		Border            = Color3.fromRGB(210, 210, 218),
	},
	Ocean = {
		Background        = Color3.fromRGB(12, 20, 28),
		SecondaryBackground = Color3.fromRGB(18, 30, 40),
		ComponentBackground = Color3.fromRGB(24, 40, 54),
		Accent            = Color3.fromRGB(56, 189, 248),
		SecondaryAccent   = Color3.fromRGB(14, 165, 233),
		Text              = Color3.fromRGB(230, 245, 255),
		SecondaryText     = Color3.fromRGB(140, 170, 185),
		Border            = Color3.fromRGB(40, 60, 78),
	},
	Crimson = {
		Background        = Color3.fromRGB(20, 14, 14),
		SecondaryBackground = Color3.fromRGB(30, 20, 20),
		ComponentBackground = Color3.fromRGB(40, 26, 26),
		Accent            = Color3.fromRGB(239, 68, 68),
		SecondaryAccent   = Color3.fromRGB(220, 38, 38),
		Text              = Color3.fromRGB(255, 240, 240),
		SecondaryText     = Color3.fromRGB(180, 140, 140),
		Border            = Color3.fromRGB(70, 40, 40),
	},
}

--============================================================
-- INTERNAL HELPERS
--============================================================

local function new(className, props)
	local inst = Instance.new(className)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 8), Parent = parent })
end

local function stroke(parent, color, thickness)
	return new("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function padding(parent, all)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, all),
		PaddingRight = UDim.new(0, all),
		PaddingTop = UDim.new(0, all),
		PaddingBottom = UDim.new(0, all),
		Parent = parent,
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

local function makeDraggable(dragHandle, target)
	local dragging, dragStart, startPos = false, nil, nil

	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			target.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)
end

--============================================================
-- WINDOW
--============================================================

function BoostUI:CreateWindow(config)
	config = config or {}
	local themeName = config.Theme or "DarkPurple"
	local theme = Themes[themeName] or Themes.DarkPurple

	local Window = setmetatable({}, { __index = Window })
	Window.Theme = theme
	Window.ThemeName = themeName
	Window.Tabs = {}
	Window.Flags = {}
	Window.AnimationsEnabled = config.Animations ~= false

	local ScreenGui = new("ScreenGui", {
		Name = "BoostUI_" .. (config.Title or "Window"),
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = PlayerGui,
	})
	Window.ScreenGui = ScreenGui

	local size = config.Size or UDim2.fromOffset(600, 450)
	local Main = new("Frame", {
		Name = "Main",
		Size = UDim2.fromOffset(0, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = theme.Background,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = ScreenGui,
	})
	corner(Main, 12)
	stroke(Main, theme.Border, 1)
	Window.Main = Main

	-- Open animation: fade + scale
	Main.BackgroundTransparency = 1
	tween(Main, { Size = size, BackgroundTransparency = 0 }, 0.25, Enum.EasingStyle.Quint)

	-- Topbar
	local Topbar = new("Frame", {
		Name = "Topbar",
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = theme.SecondaryBackground,
		BorderSizePixel = 0,
		Parent = Main,
	})
	new("UICorner", { CornerRadius = UDim.new(0, 12), Parent = Topbar })
	-- mask the bottom corners of topbar with a flat patch so only the top is rounded
	new("Frame", {
		Size = UDim2.new(1, 0, 0, 12),
		Position = UDim2.new(0, 0, 1, -12),
		BackgroundColor3 = theme.SecondaryBackground,
		BorderSizePixel = 0,
		ZIndex = Topbar.ZIndex,
		Parent = Topbar,
	})

	local Title = new("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, -140, 1, 0),
		Position = UDim2.fromOffset(16, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = config.Title or "BoostUI",
		TextColor3 = theme.Text,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = Topbar,
	})
	if config.Description then
		Title.Text = (config.Title or "BoostUI")
		local Desc = new("TextLabel", {
			Size = UDim2.new(0, 200, 0, 14),
			Position = UDim2.new(0, 16 + 120, 0, 15),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			Text = config.Description,
			TextColor3 = theme.SecondaryText,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = Topbar,
		})
	end

	local CloseButton = new("TextButton", {
		Name = "Close",
		Size = UDim2.fromOffset(28, 28),
		Position = UDim2.new(1, -36, 0, 8),
		BackgroundColor3 = theme.ComponentBackground,
		Text = "X",
		Font = Enum.Font.GothamBold,
		TextColor3 = theme.SecondaryText,
		TextSize = 13,
		AutoButtonColor = false,
		Parent = Topbar,
	})
	corner(CloseButton, 6)

	local MinimizeButton = new("TextButton", {
		Name = "Minimize",
		Size = UDim2.fromOffset(28, 28),
		Position = UDim2.new(1, -70, 0, 8),
		BackgroundColor3 = theme.ComponentBackground,
		Text = "_",
		Font = Enum.Font.GothamBold,
		TextColor3 = theme.SecondaryText,
		TextSize = 13,
		AutoButtonColor = false,
		Parent = Topbar,
	})
	corner(MinimizeButton, 6)

	makeDraggable(Topbar, Main)

	-- Sidebar
	local Sidebar = new("Frame", {
		Name = "Sidebar",
		Size = UDim2.new(0, 160, 1, -44),
		Position = UDim2.new(0, 0, 0, 44),
		BackgroundColor3 = theme.SecondaryBackground,
		BorderSizePixel = 0,
		Parent = Main,
	})

	local SearchBox = new("TextBox", {
		Name = "Search",
		Size = UDim2.new(1, -16, 0, 30),
		Position = UDim2.fromOffset(8, 8),
		BackgroundColor3 = theme.ComponentBackground,
		PlaceholderText = "Search tabs...",
		PlaceholderColor3 = theme.SecondaryText,
		TextColor3 = theme.Text,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		ClearTextOnFocus = false,
		Parent = Sidebar,
	})
	corner(SearchBox, 6)
	padding(SearchBox, 8)

	local TabList = new("ScrollingFrame", {
		Name = "TabList",
		Size = UDim2.new(1, 0, 1, -46),
		Position = UDim2.fromOffset(0, 46),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.Accent,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = Sidebar,
	})
	local TabListLayout = new("UIListLayout", {
		Padding = UDim.new(0, 4),
		Parent = TabList,
	})
	padding(TabList, 8)

	SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local query = SearchBox.Text:lower()
		for _, tabData in ipairs(Window.Tabs) do
			tabData.Button.Visible = query == "" or tabData.Title:lower():find(query, 1, true) ~= nil
		end
	end)

	-- Content area
	local Content = new("Frame", {
		Name = "Content",
		Size = UDim2.new(1, -160, 1, -44 - 24),
		Position = UDim2.new(0, 160, 0, 44),
		BackgroundTransparency = 1,
		Parent = Main,
	})

	-- Footer
	local Footer = new("Frame", {
		Name = "Footer",
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.new(0, 0, 1, -24),
		BackgroundColor3 = theme.SecondaryBackground,
		BorderSizePixel = 0,
		Parent = Main,
	})
	new("TextLabel", {
		Size = UDim2.new(1, -16, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = "BoostUI v2.0",
		TextColor3 = theme.SecondaryText,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = Footer,
	})

	-- Notification holder (top-right)
	local NotifHolder = new("Frame", {
		Name = "Notifications",
		Size = UDim2.fromOffset(280, 1),
		Position = UDim2.new(1, -296, 0, 16),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = ScreenGui,
	})
	new("UIListLayout", {
		Padding = UDim.new(0, 8),
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Parent = NotifHolder,
	})
	Window.NotifHolder = NotifHolder

	local minimized = false
	local fullSize = size
	MinimizeButton.MouseButton1Click:Connect(function()
		minimized = not minimized
		if minimized then
			tween(Main, { Size = UDim2.fromOffset(fullSize.X.Offset, 44) }, 0.2)
			Sidebar.Visible = false
			Content.Visible = false
			Footer.Visible = false
		else
			Sidebar.Visible = true
			Content.Visible = true
			Footer.Visible = true
			tween(Main, { Size = fullSize }, 0.2)
		end
	end)

	CloseButton.MouseButton1Click:Connect(function()
		local t = tween(Main, { Size = UDim2.fromOffset(fullSize.X.Offset, 0), BackgroundTransparency = 1 }, 0.18)
		t.Completed:Connect(function()
			ScreenGui:Destroy()
		end)
	end)

	if config.MinimizeKey then
		UserInputService.InputBegan:Connect(function(input, gpe)
			if gpe then return end
			if input.KeyCode == config.MinimizeKey then
				MinimizeButton.MouseButton1Click:Fire()
			end
		end)
	end

	Window._internal = {
		Content = Content,
		TabList = TabList,
		Sidebar = Sidebar,
		FirstTabSelected = false,
	}

	function Window:Notify(opts)
		opts = opts or {}
		local kind = opts.Type or "Info" -- Success | Warning | Error | Info
		local kindColor = ({
			Success = Color3.fromRGB(74, 222, 128),
			Warning = Color3.fromRGB(250, 204, 21),
			Error = Color3.fromRGB(248, 113, 113),
			Info = theme.Accent,
		})[kind]

		local Notif = new("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = theme.ComponentBackground,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(40, 0),
			Parent = NotifHolder,
		})
		corner(Notif, 8)
		stroke(Notif, theme.Border, 1)
		padding(Notif, 10)
		new("Frame", {
			Size = UDim2.new(0, 3, 1, 0),
			BackgroundColor3 = kindColor,
			BorderSizePixel = 0,
			Parent = Notif,
		})
		local TitleLbl = new("TextLabel", {
			Size = UDim2.new(1, -10, 0, 16),
			Position = UDim2.fromOffset(10, 0),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			Text = opts.Title or kind,
			TextColor3 = theme.Text,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = Notif,
		})
		new("TextLabel", {
			Size = UDim2.new(1, -10, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.fromOffset(10, 18),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			Text = opts.Content or "",
			TextColor3 = theme.SecondaryText,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = Notif,
		})

		Notif.Position = UDim2.fromOffset(40, 0)
		Notif.BackgroundTransparency = 1
		tween(Notif, { Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 0 }, 0.2)

		task.delay(opts.Duration or 4, function()
			if Notif and Notif.Parent then
				local t = tween(Notif, { Position = UDim2.fromOffset(40, 0), BackgroundTransparency = 1 }, 0.2)
				t.Completed:Connect(function()
					Notif:Destroy()
				end)
			end
		end)
	end

	function Window:SetTheme(newTheme)
		local t = typeof(newTheme) == "string" and Themes[newTheme] or newTheme
		if not t then return end
		theme = t
		Window.Theme = t
		Main.BackgroundColor3 = t.Background
		Topbar.BackgroundColor3 = t.SecondaryBackground
		Sidebar.BackgroundColor3 = t.SecondaryBackground
		Footer.BackgroundColor3 = t.SecondaryBackground
		Title.TextColor3 = t.Text
		-- Component-level colors are applied live by each component via theme reference,
		-- since Lua tables are passed by reference, mutating `theme` in place updates them too.
		for k, v in pairs(t) do
			theme[k] = v
		end
	end

	function Window:SetSize(newSize)
		fullSize = newSize
		tween(Main, { Size = newSize }, 0.2)
	end

	function Window:Minimize()
		MinimizeButton.MouseButton1Click:Fire()
	end

	function Window:Destroy()
		ScreenGui:Destroy()
	end

	--========================================================
	-- TAB
	--========================================================

	function Window:CreateTab(tabConfig)
		tabConfig = tabConfig or {}
		local Tab = setmetatable({}, { __index = Tab })

		local TabButton = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundColor3 = theme.ComponentBackground,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			Parent = TabList,
		})
		corner(TabButton, 6)

		local Indicator = new("Frame", {
			Size = UDim2.new(0, 3, 0.6, 0),
			Position = UDim2.new(0, 0, 0.2, 0),
			BackgroundColor3 = theme.Accent,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = TabButton,
		})
		corner(Indicator, 2)

		new("TextLabel", {
			Size = UDim2.new(1, -36, 1, 0),
			Position = UDim2.fromOffset(32, 0),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			Text = tabConfig.Title or "Tab",
			TextColor3 = theme.SecondaryText,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			Name = "Label",
			Parent = TabButton,
		})

		local TabPage = new("ScrollingFrame", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = theme.Accent,
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Visible = false,
			Parent = Content,
		})
		new("UIListLayout", { Padding = UDim.new(0, 10), Parent = TabPage })
		padding(TabPage, 12)

		Tab.Page = TabPage
		Tab.Button = TabButton
		Tab.Theme = theme

		local tabData = { Title = tabConfig.Title or "Tab", Button = TabButton, Page = TabPage }
		table.insert(Window.Tabs, tabData)

		local function selectTab()
			for _, t in ipairs(Window.Tabs) do
				t.Page.Visible = (t == tabData)
				tween(t.Button, { BackgroundTransparency = (t == tabData) and 0 or 1 }, 0.15)
				tween(t.Indicator or t.Button:FindFirstChild("Frame"), {}, 0)
				local lbl = t.Button:FindFirstChild("Label")
				if lbl then
					tween(lbl, { TextColor3 = (t == tabData) and theme.Text or theme.SecondaryText }, 0.15)
				end
				local ind = t.Button:FindFirstChildOfClass("Frame")
				if ind then
					tween(ind, { BackgroundTransparency = (t == tabData) and 0 or 1 }, 0.15)
				end
			end
		end
		tabData.Select = selectTab

		TabButton.MouseButton1Click:Connect(selectTab)
		TabButton.MouseEnter:Connect(function()
			if not TabPage.Visible then
				tween(TabButton, { BackgroundTransparency = 0.7 }, 0.1)
			end
		end)
		TabButton.MouseLeave:Connect(function()
			if not TabPage.Visible then
				tween(TabButton, { BackgroundTransparency = 1 }, 0.1)
			end
		end)

		if not Window._internal.FirstTabSelected then
			Window._internal.FirstTabSelected = true
			selectTab()
		end

		--====================================================
		-- SECTION
		--====================================================

		function Tab:CreateSection(sectionConfig)
			sectionConfig = sectionConfig or {}
			local Section = setmetatable({}, { __index = Section })

			local SectionFrame = new("Frame", {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = theme.ComponentBackground,
				BorderSizePixel = 0,
				Parent = TabPage,
			})
			corner(SectionFrame, 8)
			stroke(SectionFrame, theme.Border, 1)
			padding(SectionFrame, 12)

			local Layout = new("UIListLayout", { Padding = UDim.new(0, 10), Parent = SectionFrame })

			new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 18),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				Text = sectionConfig.Title or "Section",
				TextColor3 = theme.Text,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 0,
				Parent = SectionFrame,
			})
			if sectionConfig.Description then
				new("TextLabel", {
					Size = UDim2.new(1, 0, 0, 14),
					BackgroundTransparency = 1,
					Font = Enum.Font.Gotham,
					Text = sectionConfig.Description,
					TextColor3 = theme.SecondaryText,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					LayoutOrder = 1,
					Parent = SectionFrame,
				})
			end

			local order = 10
			local function nextOrder()
				order = order + 1
				return order
			end

			-- Shared row builder: title + description on the left, control slot returned
			local function baseRow(height, title, desc)
				local Row = new("Frame", {
					Size = UDim2.new(1, 0, 0, height),
					BackgroundTransparency = 1,
					LayoutOrder = nextOrder(),
					Parent = SectionFrame,
				})
				new("TextLabel", {
					Size = UDim2.new(0.6, 0, 0, 16),
					BackgroundTransparency = 1,
					Font = Enum.Font.Gotham,
					Text = title or "",
					TextColor3 = theme.Text,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = Row,
				})
				if desc then
					new("TextLabel", {
						Size = UDim2.new(0.6, 0, 0, 14),
						Position = UDim2.fromOffset(0, 16),
						BackgroundTransparency = 1,
						Font = Enum.Font.Gotham,
						Text = desc,
						TextColor3 = theme.SecondaryText,
						TextSize = 11,
						TextXAlignment = Enum.TextXAlignment.Left,
						Parent = Row,
					})
				end
				return Row
			end

			function Section:CreateButton(cfg)
				cfg = cfg or {}
				local Row = baseRow(36, cfg.Title, cfg.Description)
				local Btn = new("TextButton", {
					Size = UDim2.fromOffset(100, 30),
					Position = UDim2.new(1, -100, 0, 3),
					BackgroundColor3 = theme.Accent,
					Text = cfg.ButtonText or "Execute",
					Font = Enum.Font.GothamBold,
					TextColor3 = Color3.new(1, 1, 1),
					TextSize = 13,
					AutoButtonColor = false,
					Parent = Row,
				})
				corner(Btn, 6)
				Btn.MouseButton1Click:Connect(function()
					tween(Btn, { Size = UDim2.fromOffset(96, 28), Position = UDim2.new(1, -98, 0, 4) }, 0.08)
					task.delay(0.08, function()
						tween(Btn, { Size = UDim2.fromOffset(100, 30), Position = UDim2.new(1, -100, 0, 3) }, 0.1)
					end)
					if cfg.Callback then
						local ok, err = pcall(cfg.Callback)
						if not ok then
							warn("[BoostUI] Button callback error: " .. tostring(err))
						end
					end
				end)
				return Btn
			end

			function Section:CreateToggle(cfg)
				cfg = cfg or {}
				local state = cfg.Default or false
				local Row = baseRow(36, cfg.Title, cfg.Description)

				local Track = new("Frame", {
					Size = UDim2.fromOffset(40, 22),
					Position = UDim2.new(1, -40, 0, 7),
					BackgroundColor3 = state and theme.Accent or theme.Border,
					Parent = Row,
				})
				corner(Track, 11)
				local Knob = new("Frame", {
					Size = UDim2.fromOffset(18, 18),
					Position = state and UDim2.new(1, -20, 0, 2) or UDim2.fromOffset(2, 2),
					BackgroundColor3 = Color3.new(1, 1, 1),
					Parent = Track,
				})
				corner(Knob, 9)

				local Click = new("TextButton", {
					Size = UDim2.new(1, 0, 1, 0),
					BackgroundTransparency = 1,
					Text = "",
					Parent = Track,
				})

				local function set(value, fireCallback)
					state = value
					tween(Track, { BackgroundColor3 = state and theme.Accent or theme.Border }, 0.15)
					tween(Knob, { Position = state and UDim2.new(1, -20, 0, 2) or UDim2.fromOffset(2, 2) }, 0.15)
					if cfg.Flag then
						BoostUI.Flags[cfg.Flag] = state
					end
					if fireCallback ~= false and cfg.Callback then
						local ok, err = pcall(cfg.Callback, state)
						if not ok then warn("[BoostUI] Toggle callback error: " .. tostring(err)) end
					end
				end

				Click.MouseButton1Click:Connect(function()
					set(not state)
				end)

				if cfg.Flag then BoostUI.Flags[cfg.Flag] = state end

				return { Set = set, Get = function() return state end }
			end

			function Section:CreateSlider(cfg)
				cfg = cfg or {}
				local min = cfg.Min or 0
				local max = cfg.Max or 100
				local value = math.clamp(cfg.Default or min, min, max)
				local Row = baseRow(44, cfg.Title, nil)

				local ValueLbl = new("TextLabel", {
					Size = UDim2.fromOffset(50, 16),
					Position = UDim2.new(1, -50, 0, 0),
					BackgroundTransparency = 1,
					Font = Enum.Font.Gotham,
					Text = tostring(value),
					TextColor3 = theme.SecondaryText,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Right,
					Parent = Row,
				})

				local Track = new("Frame", {
					Size = UDim2.new(1, 0, 0, 6),
					Position = UDim2.fromOffset(0, 26),
					BackgroundColor3 = theme.Border,
					Parent = Row,
				})
				corner(Track, 3)
				local Fill = new("Frame", {
					Size = UDim2.new((value - min) / (max - min), 0, 1, 0),
					BackgroundColor3 = theme.Accent,
					Parent = Track,
				})
				corner(Fill, 3)
				local Knob = new("Frame", {
					Size = UDim2.fromOffset(14, 14),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new((value - min) / (max - min), 0, 0.5, 0),
					BackgroundColor3 = Color3.new(1, 1, 1),
					Parent = Track,
				})
				corner(Knob, 7)

				local dragging = false
				local function setFromAlpha(alpha)
					alpha = math.clamp(alpha, 0, 1)
					value = math.floor(min + (max - min) * alpha + 0.5)
					Fill.Size = UDim2.new((value - min) / (max - min), 0, 1, 0)
					Knob.Position = UDim2.new((value - min) / (max - min), 0, 0.5, 0)
					ValueLbl.Text = tostring(value)
					if cfg.Flag then BoostUI.Flags[cfg.Flag] = value end
					if cfg.Callback then
						local ok, err = pcall(cfg.Callback, value)
						if not ok then warn("[BoostUI] Slider callback error: " .. tostring(err)) end
					end
				end

				Track.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						dragging = true
						local alpha = (input.Position.X - Track.AbsolutePosition.X) / Track.AbsoluteSize.X
						setFromAlpha(alpha)
					end
				end)
				UserInputService.InputChanged:Connect(function(input)
					if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
						local alpha = (input.Position.X - Track.AbsolutePosition.X) / Track.AbsoluteSize.X
						setFromAlpha(alpha)
					end
				end)
				UserInputService.InputEnded:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						dragging = false
					end
				end)

				if cfg.Flag then BoostUI.Flags[cfg.Flag] = value end

				return {
					Set = setFromAlpha,
					Get = function() return value end,
				}
			end

			function Section:CreateDropdown(cfg)
				cfg = cfg or {}
				local options = cfg.Options or {}
				local selected = cfg.Default or options[1]
				local Row = baseRow(36, cfg.Title, nil)

				local Box = new("TextButton", {
					Size = UDim2.fromOffset(160, 30),
					Position = UDim2.new(1, -160, 0, 3),
					BackgroundColor3 = theme.SecondaryBackground,
					Text = tostring(selected or "Select Option"),
					Font = Enum.Font.Gotham,
					TextColor3 = theme.Text,
					TextSize = 12,
					AutoButtonColor = false,
					Parent = Row,
				})
				corner(Box, 6)
				stroke(Box, theme.Border, 1)

				local ListFrame = new("Frame", {
					Size = UDim2.new(0, 160, 0, 0),
					Position = UDim2.new(1, -160, 0, 36),
					BackgroundColor3 = theme.SecondaryBackground,
					ClipsDescendants = true,
					ZIndex = 5,
					Visible = false,
					Parent = Row,
				})
				corner(ListFrame, 6)
				stroke(ListFrame, theme.Border, 1)
				local ListLayout = new("UIListLayout", { Parent = ListFrame })

				local open = false
				local function close()
					open = false
					tween(ListFrame, { Size = UDim2.new(0, 160, 0, 0) }, 0.12)
					task.delay(0.12, function() ListFrame.Visible = false end)
				end
				local function rebuild()
					for _, c in ipairs(ListFrame:GetChildren()) do
						if c:IsA("TextButton") then c:Destroy() end
					end
					for _, opt in ipairs(options) do
						local OptBtn = new("TextButton", {
							Size = UDim2.new(1, 0, 0, 28),
							BackgroundColor3 = theme.SecondaryBackground,
							BackgroundTransparency = 1,
							Text = tostring(opt),
							Font = Enum.Font.Gotham,
							TextColor3 = theme.Text,
							TextSize = 12,
							AutoButtonColor = false,
							ZIndex = 5,
							Parent = ListFrame,
						})
						OptBtn.MouseButton1Click:Connect(function()
							selected = opt
							Box.Text = tostring(opt)
							if cfg.Flag then BoostUI.Flags[cfg.Flag] = opt end
							if cfg.Callback then
								local ok, err = pcall(cfg.Callback, opt)
								if not ok then warn("[BoostUI] Dropdown callback error: " .. tostring(err)) end
							end
							close()
						end)
					end
				end
				rebuild()

				Box.MouseButton1Click:Connect(function()
					if open then
						close()
					else
						open = true
						ListFrame.Visible = true
						local h = math.min(#options, 5) * 28
						tween(ListFrame, { Size = UDim2.new(0, 160, 0, h) }, 0.12)
					end
				end)

				return {
					Get = function() return selected end,
					SetOptions = function(newOptions)
						options = newOptions
						rebuild()
					end,
				}
			end

			function Section:CreateInput(cfg)
				cfg = cfg or {}
				local Row = baseRow(36, cfg.Title, nil)
				local Box = new("TextBox", {
					Size = UDim2.fromOffset(180, 30),
					Position = UDim2.new(1, -180, 0, 3),
					BackgroundColor3 = theme.SecondaryBackground,
					PlaceholderText = cfg.Placeholder or "Enter text...",
					PlaceholderColor3 = theme.SecondaryText,
					Text = cfg.Default or "",
					TextColor3 = theme.Text,
					Font = Enum.Font.Gotham,
					TextSize = 12,
					ClearTextOnFocus = false,
					Parent = Row,
				})
				corner(Box, 6)
				stroke(Box, theme.Border, 1)
				padding(Box, 8)

				Box.FocusLost:Connect(function(enterPressed)
					if cfg.Flag then BoostUI.Flags[cfg.Flag] = Box.Text end
					if cfg.Callback then
						local ok, err = pcall(cfg.Callback, Box.Text, enterPressed)
						if not ok then warn("[BoostUI] Input callback error: " .. tostring(err)) end
					end
				end)

				return { Get = function() return Box.Text end, Set = function(v) Box.Text = v end }
			end

			function Section:CreateParagraph(cfg)
				cfg = cfg or {}
				local Row = new("Frame", {
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					LayoutOrder = nextOrder(),
					Parent = SectionFrame,
				})
				new("TextLabel", {
					Size = UDim2.new(1, 0, 0, 16),
					BackgroundTransparency = 1,
					Font = Enum.Font.GothamBold,
					Text = cfg.Title or "",
					TextColor3 = theme.Text,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = Row,
				})
				new("TextLabel", {
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					Position = UDim2.fromOffset(0, 18),
					BackgroundTransparency = 1,
					Font = Enum.Font.Gotham,
					Text = cfg.Content or "",
					TextColor3 = theme.SecondaryText,
					TextSize = 12,
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = Row,
				})
				return Row
			end

			function Section:CreateDivider()
				local Row = new("Frame", {
					Size = UDim2.new(1, 0, 0, 1),
					BackgroundColor3 = theme.Border,
					BorderSizePixel = 0,
					LayoutOrder = nextOrder(),
					Parent = SectionFrame,
				})
				return Row
			end

			function Section:CreateKeybind(cfg)
				cfg = cfg or {}
				local bound = cfg.Default or Enum.KeyCode.Unknown
				local Row = baseRow(36, cfg.Title, nil)
				local Box = new("TextButton", {
					Size = UDim2.fromOffset(100, 30),
					Position = UDim2.new(1, -100, 0, 3),
					BackgroundColor3 = theme.SecondaryBackground,
					Text = bound.Name,
					Font = Enum.Font.Gotham,
					TextColor3 = theme.Text,
					TextSize = 12,
					AutoButtonColor = false,
					Parent = Row,
				})
				corner(Box, 6)
				stroke(Box, theme.Border, 1)

				local listening = false
				Box.MouseButton1Click:Connect(function()
					listening = true
					Box.Text = "..."
				end)

				UserInputService.InputBegan:Connect(function(input, gpe)
					if listening and input.UserInputType == Enum.UserInputType.Keyboard then
						bound = input.KeyCode
						Box.Text = bound.Name
						listening = false
						if cfg.Flag then BoostUI.Flags[cfg.Flag] = bound end
						if cfg.Callback then
							local ok, err = pcall(cfg.Callback, bound)
							if not ok then warn("[BoostUI] Keybind callback error: " .. tostring(err)) end
						end
					elseif not listening and not gpe and input.KeyCode == bound and cfg.Triggered then
						local ok, err = pcall(cfg.Triggered)
						if not ok then warn("[BoostUI] Keybind trigger error: " .. tostring(err)) end
					end
				end)

				return { Get = function() return bound end }
			end

			function Section:CreateColorPicker(cfg)
				cfg = cfg or {}
				local color = cfg.Default or Color3.fromRGB(255, 255, 255)
				local Row = baseRow(36, cfg.Title, nil)
				local Swatch = new("TextButton", {
					Size = UDim2.fromOffset(30, 30),
					Position = UDim2.new(1, -30, 0, 3),
					BackgroundColor3 = color,
					Text = "",
					AutoButtonColor = false,
					Parent = Row,
				})
				corner(Swatch, 6)
				stroke(Swatch, theme.Border, 1)

				local Popup = new("Frame", {
					Size = UDim2.fromOffset(200, 110),
					Position = UDim2.new(1, -200, 0, 40),
					BackgroundColor3 = theme.SecondaryBackground,
					Visible = false,
					ZIndex = 6,
					Parent = Row,
				})
				corner(Popup, 8)
				stroke(Popup, theme.Border, 1)
				padding(Popup, 10)

				local function makeSlider(label, yPos, initial, onChange)
					new("TextLabel", {
						Size = UDim2.fromOffset(16, 16),
						Position = UDim2.fromOffset(0, yPos),
						BackgroundTransparency = 1,
						Text = label,
						Font = Enum.Font.Gotham,
						TextColor3 = theme.Text,
						TextSize = 12,
						ZIndex = 6,
						Parent = Popup,
					})
					local Track = new("Frame", {
						Size = UDim2.new(1, -24, 0, 6),
						Position = UDim2.new(0, 24, 0, yPos + 6),
						BackgroundColor3 = theme.Border,
						ZIndex = 6,
						Parent = Popup,
					})
					corner(Track, 3)
					local Fill = new("Frame", {
						Size = UDim2.new(initial, 0, 1, 0),
						BackgroundColor3 = theme.Accent,
						ZIndex = 6,
						Parent = Track,
					})
					corner(Fill, 3)
					local dragging = false
					Track.InputBegan:Connect(function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 then
							dragging = true
						end
					end)
					UserInputService.InputChanged:Connect(function(input)
						if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
							local alpha = math.clamp((input.Position.X - Track.AbsolutePosition.X) / Track.AbsoluteSize.X, 0, 1)
							Fill.Size = UDim2.new(alpha, 0, 1, 0)
							onChange(alpha)
						end
					end)
					UserInputService.InputEnded:Connect(function(input)
						if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
					end)
				end

				local r, g, b = color.R, color.G, color.B
				local function update()
					local newColor = Color3.new(r, g, b)
					color = newColor
					Swatch.BackgroundColor3 = newColor
					if cfg.Flag then BoostUI.Flags[cfg.Flag] = newColor end
					if cfg.Callback then
						local ok, err = pcall(cfg.Callback, newColor)
						if not ok then warn("[BoostUI] ColorPicker callback error: " .. tostring(err)) end
					end
				end
				makeSlider("R", 0, r, function(a) r = a; update() end)
				makeSlider("G", 25, g, function(a) g = a; update() end)
				makeSlider("B", 50, b, function(a) b = a; update() end)

				Swatch.MouseButton1Click:Connect(function()
					Popup.Visible = not Popup.Visible
				end)

				return { Get = function() return color end }
			end

			function Section:CreateProgressBar(cfg)
				cfg = cfg or {}
				local value = math.clamp(cfg.Default or 0, 0, 100)
				local Row = baseRow(30, cfg.Title, nil)
				local Track = new("Frame", {
					Size = UDim2.new(1, 0, 0, 8),
					Position = UDim2.fromOffset(0, 18),
					BackgroundColor3 = theme.Border,
					Parent = Row,
				})
				corner(Track, 4)
				local Fill = new("Frame", {
					Size = UDim2.new(value / 100, 0, 1, 0),
					BackgroundColor3 = theme.Accent,
					Parent = Track,
				})
				corner(Fill, 4)

				return {
					Set = function(v)
						value = math.clamp(v, 0, 100)
						tween(Fill, { Size = UDim2.new(value / 100, 0, 1, 0) }, 0.15)
					end,
					Get = function() return value end,
				}
			end

			return Section
		end

		return Tab
	end

	--========================================================
	-- CONFIG MANAGER (AutoSave-compatible)
	--========================================================

	function Window:SaveConfig(name)
		local ok, encoded = pcall(HttpService.JSONEncode, HttpService, BoostUI.Flags)
		if not ok then
			warn("[BoostUI] Config encode failed: " .. tostring(encoded))
			return false
		end
		if writefile then
			local okWrite, err = pcall(writefile, "BoostUI_" .. (name or "config") .. ".json", encoded)
			if not okWrite then
				warn("[BoostUI] Config write failed: " .. tostring(err))
				return false
			end
			return true
		end
		warn("[BoostUI] writefile not available in this executor")
		return false
	end

	function Window:LoadConfig(name)
		if not (readfile and isfile) then
			warn("[BoostUI] readfile/isfile not available in this executor")
			return false
		end
		local path = "BoostUI_" .. (name or "config") .. ".json"
		if not isfile(path) then
			return false
		end
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(readfile(path))
		end)
		if not ok then
			warn("[BoostUI] Config decode failed: " .. tostring(decoded))
			return false
		end
		for k, v in pairs(decoded) do
			BoostUI.Flags[k] = v
		end
		return true
	end

	return Window
end

function BoostUI:SetTheme(name)
	-- global helper if an operator wants a theme by name without a window reference
	return Themes[name]
end

--============================================================
-- KEY SYSTEM (separate premium authentication window)
--============================================================

-- config:
--   Title            string, default "BoostUI"
--   Subtitle         string, welcome message
--   Note             string, small helper line above the input
--   Theme            string, default "DarkPurple"
--   Keys             array<string> of valid keys, OR
--   KeyCheck         function(key: string): boolean, boolean  -- (isValid, errorMessage?)
--                    used instead of Keys when remote/server-side validation is wanted
--   SaveKey          boolean, default true. Persists a valid key to disk via writefile
--                    and skips the prompt next time (fulfills "Remember authorization")
--   GetKeyLink       string, URL opened by the "Get Key" button (copied to clipboard if
--                    setclipboard exists, since Roblox can't open a browser directly)
--   FileName         string, default "BoostUI_Key.txt" -- where SaveKey stores the key
--   OnSuccess        function()  -- called once verification passes
--   OnFailure        function(reason: string)  -- called on a rejected key, non-fatal
function BoostUI:CreateKeySystem(config)
	config = config or {}
	local theme = Themes[config.Theme or "DarkPurple"] or Themes.DarkPurple
	local fileName = config.FileName or "BoostUI_Key.txt"

	local KeySystem = {}

	local function tryCachedKey()
		if config.SaveKey == false then return nil end
		if not (readfile and isfile) then return nil end
		local ok, cached = pcall(function()
			if isfile(fileName) then
				return readfile(fileName)
			end
			return nil
		end)
		if ok then return cached end
		return nil
	end

	local function persistKey(key)
		if config.SaveKey == false then return end
		if not writefile then return end
		pcall(writefile, fileName, key)
	end

	local function validate(key)
		if type(config.KeyCheck) == "function" then
			local ok, isValid, reason = pcall(config.KeyCheck, key)
			if not ok then
				return false, "Validation error: " .. tostring(isValid)
			end
			return isValid, reason
		end
		local keys = config.Keys or {}
		for _, k in ipairs(keys) do
			if k == key then
				return true
			end
		end
		return false, "Invalid key."
	end

	-- Fast path: a cached key validates silently without showing the window at all.
	local cached = tryCachedKey()
	if cached and cached ~= "" then
		local ok = validate(cached)
		if ok then
			if config.OnSuccess then
				task.spawn(config.OnSuccess)
			end
			KeySystem.Skipped = true
			return KeySystem
		end
	end

	local ScreenGui = new("ScreenGui", {
		Name = "BoostUI_KeySystem",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = PlayerGui,
	})
	KeySystem.ScreenGui = ScreenGui

	local Main = new("Frame", {
		Size = UDim2.fromOffset(340, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = theme.Background,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = ScreenGui,
	})
	corner(Main, 12)
	stroke(Main, theme.Border, 1)
	padding(Main, 20)
	local Layout = new("UIListLayout", { Padding = UDim.new(0, 12), Parent = Main })

	makeDraggable(Main, Main)

	-- Entrance: fade + scale, matching window open animation
	tween(Main, { Size = UDim2.fromOffset(340, 360), BackgroundTransparency = 0 }, 0.25, Enum.EasingStyle.Quint)

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		Text = config.Title or "BoostUI",
		TextColor3 = theme.Accent,
		TextSize = 22,
		LayoutOrder = 1,
		Parent = Main,
	})

	new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = config.Subtitle or "Welcome back. Enter your key to continue.",
		TextColor3 = theme.SecondaryText,
		TextSize = 13,
		TextWrapped = true,
		LayoutOrder = 2,
		Parent = Main,
	})

	if config.Note then
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			Text = config.Note,
			TextColor3 = theme.SecondaryText,
			TextSize = 11,
			LayoutOrder = 3,
			Parent = Main,
		})
	end

	local InputRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundColor3 = theme.ComponentBackground,
		LayoutOrder = 4,
		Parent = Main,
	})
	corner(InputRow, 8)
	stroke(InputRow, theme.Border, 1)

	local KeyBox = new("TextBox", {
		Size = UDim2.new(1, -46, 1, 0),
		Position = UDim2.fromOffset(12, 0),
		BackgroundTransparency = 1,
		PlaceholderText = "Enter key...",
		PlaceholderColor3 = theme.SecondaryText,
		Text = "",
		TextColor3 = theme.Text,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = InputRow,
	})

	local hidden = true
	local ShowHide = new("TextButton", {
		Size = UDim2.fromOffset(30, 30),
		Position = UDim2.new(1, -36, 0, 4),
		BackgroundTransparency = 1,
		Text = "show",
		Font = Enum.Font.Gotham,
		TextColor3 = theme.SecondaryText,
		TextSize = 11,
		AutoButtonColor = false,
		Parent = InputRow,
	})
	ShowHide.MouseButton1Click:Connect(function()
		hidden = not hidden
		KeyBox.TextTransparency = 0 -- Roblox has no native masked TextBox; this toggles a visual hint only
		ShowHide.Text = hidden and "show" or "hide"
	end)

	local StatusLabel = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = "",
		TextColor3 = theme.SecondaryText,
		TextSize = 12,
		LayoutOrder = 5,
		Parent = Main,
	})

	local Spinner = new("Frame", {
		Size = UDim2.fromOffset(16, 16),
		BackgroundTransparency = 1,
		LayoutOrder = 5,
		Visible = false,
		Parent = Main,
	})
	local SpinnerRing = new("Frame", {
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = theme.Accent,
		Parent = Spinner,
	})
	corner(SpinnerRing, 8)
	local spinnerConn
	local function startSpinner()
		Spinner.Visible = true
		local rot = 0
		spinnerConn = RunService.RenderStepped:Connect(function(dt)
			rot = (rot + dt * 360) % 360
			SpinnerRing.Rotation = rot
		end)
	end
	local function stopSpinner()
		Spinner.Visible = false
		if spinnerConn then spinnerConn:Disconnect() end
	end

	local VerifyButton = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = theme.Accent,
		Text = "Verify",
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 14,
		AutoButtonColor = false,
		LayoutOrder = 6,
		Parent = Main,
	})
	corner(VerifyButton, 8)

	local BottomRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		LayoutOrder = 7,
		Parent = Main,
	})
	local GetKeyBtn = new("TextButton", {
		Size = UDim2.new(0.5, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "Get Key",
		Font = Enum.Font.Gotham,
		TextColor3 = theme.Accent,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoButtonColor = false,
		Parent = BottomRow,
	})
	GetKeyBtn.MouseButton1Click:Connect(function()
		if config.GetKeyLink then
			if setclipboard then
				pcall(setclipboard, config.GetKeyLink)
				StatusLabel.Text = "Link copied to clipboard."
				StatusLabel.TextColor3 = theme.Accent
			else
				StatusLabel.Text = config.GetKeyLink
				StatusLabel.TextColor3 = theme.SecondaryText
			end
		end
	end)

	local RememberToggleState = config.SaveKey ~= false
	local RememberBtn = new("TextButton", {
		Size = UDim2.new(0.5, 0, 1, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		BackgroundTransparency = 1,
		Text = RememberToggleState and "[x] Remember me" or "[ ] Remember me",
		Font = Enum.Font.Gotham,
		TextColor3 = theme.SecondaryText,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		AutoButtonColor = false,
		Parent = BottomRow,
	})
	RememberBtn.MouseButton1Click:Connect(function()
		RememberToggleState = not RememberToggleState
		RememberBtn.Text = RememberToggleState and "[x] Remember me" or "[ ] Remember me"
	end)

	local function shake()
		local orig = Main.Position
		local seq = { 10, -10, 6, -6, 0 }
		for _, offset in ipairs(seq) do
			tween(Main, { Position = orig + UDim2.fromOffset(offset, 0) }, 0.04)
			task.wait(0.04)
		end
	end

	local verifying = false
	local function attempt()
		if verifying then return end
		local key = KeyBox.Text
		if key == "" then
			StatusLabel.Text = "Enter a key first."
			StatusLabel.TextColor3 = Color3.fromRGB(248, 113, 113)
			return
		end

		verifying = true
		VerifyButton.Text = ""
		startSpinner()
		StatusLabel.Text = "Verifying..."
		StatusLabel.TextColor3 = theme.SecondaryText

		task.spawn(function()
			-- Yields here if KeyCheck performs an HTTP call to a trusted server;
			-- the spinner keeps spinning for the duration since this runs off the input thread.
			local ok, reason = validate(key)
			stopSpinner()
			VerifyButton.Text = "Verify"
			verifying = false

			if ok then
				StatusLabel.Text = "Key accepted."
				StatusLabel.TextColor3 = Color3.fromRGB(74, 222, 128)
				if RememberToggleState then
					persistKey(key)
				end
				tween(VerifyButton, { BackgroundColor3 = Color3.fromRGB(74, 222, 128) }, 0.15)
				task.wait(0.35)
				local closeTween = tween(Main, { BackgroundTransparency = 1, Size = UDim2.fromOffset(340, 0) }, 0.2)
				closeTween.Completed:Connect(function()
					ScreenGui:Destroy()
				end)
				if config.OnSuccess then
					task.spawn(config.OnSuccess)
				end
			else
				StatusLabel.Text = reason or "Invalid key."
				StatusLabel.TextColor3 = Color3.fromRGB(248, 113, 113)
				shake()
				if config.OnFailure then
					task.spawn(config.OnFailure, reason or "Invalid key.")
				end
			end
		end)
	end

	VerifyButton.MouseButton1Click:Connect(attempt)
	KeyBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then attempt() end
	end)

	KeySystem.Destroy = function()
		ScreenGui:Destroy()
	end

	return KeySystem
end

return BoostUI
