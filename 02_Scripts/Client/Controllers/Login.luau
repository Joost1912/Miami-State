-- Login (Prompt 16): Spieleinstieg auf dem Client.
-- * Bis "Spiel betreten": HUD/Smartphone/Minimap ausgeblendet, Tastenkuerzel + Steuerung gesperrt (Server sperrt zusaetzlich).
-- * Lobby-Kamera: eigene Kabine (Attribut LobbyPod), Figur rechts im Bild, per Ziehen drehbar, Ganzkoerper/Gesicht.
-- * Nach dem Loading Screen: Charaktererstellung (neu) bzw. Charakterauswahl (vorhanden) -> SPIEL BETRETEN.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local L = {}
local player = Players.LocalPlayer
local ctxRef
local hidden = {} -- von uns ausgeblendete ScreenGuis
local ALLOWED = { MiamiLoading = true, MiamiLogin = true, MiamiCharacterCreator = true, MiamiToasts = true }
local camConn, yaw, zoomFace = nil, 0, false
local screen
local LOBBY_ORIGIN = Vector3.new(0, 1500, 0)

-- Steuerung sperren/freigeben (nicht blockierend; in der Lobby ist die Figur zusaetzlich serverseitig verankert)
local function controls(on)
	task.spawn(function()
		pcall(function()
			local ps = player:WaitForChild("PlayerScripts", 10)
			local pmod = ps and ps:WaitForChild("PlayerModule", 10)
			if not pmod then
				return
			end
			local c = require(pmod):GetControls()
			if on then
				c:Enable()
			else
				c:Disable()
			end
		end)
	end)
end

-- HUD sperren/freigeben ---------------------------------------------------------------------------------------------
local function gate(gui)
	if L.Entered() or not gui:IsA("ScreenGui") or ALLOWED[gui.Name] or gui.Name:sub(1, 5) ~= "Miami" then
		return
	end
	if gui.Enabled then
		hidden[gui] = true
		gui.Enabled = false
	end
	-- Controller, die ihr GUI spaeter wieder einschalten, bleiben bis zum Einstieg aus
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not L.Entered() and gui.Enabled then
			hidden[gui] = true
			gui.Enabled = false
		end
	end)
end

function L.Entered()
	return ctxRef and ctxRef.Entered == true
end

-- Lobby-Kamera -------------------------------------------------------------------------------------------------------
local function podCenter()
	local i = player:GetAttribute("LobbyPod")
	if not i then
		return nil
	end
	return LOBBY_ORIGIN + Vector3.new((i - 1) * 80, 0, 0)
end

local function startLobbyCamera()
	if camConn then
		return
	end
	local cam = Workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	camConn = RunService.RenderStepped:Connect(function(dt)
		local c = podCenter()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not c or not root then
			return
		end
		-- Figur lokal drehen (verankert, nur Ansicht)
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, math.rad(180) + yaw, 0)
		local vp = cam.ViewportSize
		local narrow = vp.X < 700
		local focus = zoomFace and Vector3.new(0, 5.6, 0) or Vector3.new(0, 3.6, 0)
		local dist = zoomFace and 4.2 or 11.5
		-- Figur rechts im Bild: Blickpunkt links neben der Figur (auf schmalen Bildschirmen zentriert, Menue unten)
		local side = narrow and 0 or (zoomFace and -1.3 or -3.6)
		local eye = c + focus + Vector3.new(side * 0.6, zoomFace and 0.2 or 0.8, dist)
		local target = c + focus + Vector3.new(side, 0, 0)
		local goal = CFrame.lookAt(eye, target)
		cam.CFrame = cam.CFrame:Lerp(goal, math.clamp(dt * 8, 0, 1))
		cam.FieldOfView = 50
	end)
	-- Drehen per Ziehen (Maus rechts oder links gedrueckt / Touch) auf der rechten Bildschirmseite
	local dragging, lastX = false, 0
	L._inputs = {
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Touch then
				if input.Position.X > Workspace.CurrentCamera.ViewportSize.X * 0.45 then
					dragging, lastX = true, input.Position.X
				end
			end
		end),
		UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				yaw += (input.Position.X - lastX) * 0.012
				lastX = input.Position.X
			end
		end),
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end),
	}
end

local function stopLobbyCamera()
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
	for _, c in ipairs(L._inputs or {}) do
		c:Disconnect()
	end
	L._inputs = nil
	local cam = Workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 70
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		cam.CameraSubject = hum
	end
end

-- Andere Spieler in der Lobby lokal ausblenden (jede Kabine zeigt nur die eigene Figur)
local function hideOthers()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p.Character then
			local inLobby = p:GetAttribute("InLobby") == true
			for _, d in ipairs(p.Character:GetDescendants()) do
				if d:IsA("BasePart") or d:IsA("Decal") then
					d.LocalTransparencyModifier = (inLobby and not L.Entered()) and 1 or 0
				end
			end
		end
	end
end

-- Kleine UI-Bausteine fuer die Lobby-Ansicht (Drehen / Zoom)
function L.ViewControls(parent)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local bar = UI.new("Frame", { Name = "ViewControls", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -24), Size = UDim2.fromOffset(300, 40), BackgroundTransparency = 1, Parent = parent })
	UI.list(bar, 8, true)
	bar:FindFirstChildOfClass("UIListLayout").HorizontalAlignment = Enum.HorizontalAlignment.Right
	for _, b in ipairs({ { "<", function() yaw -= math.rad(45) end }, { ">", function() yaw += math.rad(45) end }, { "GESICHT", function() zoomFace = not zoomFace end } }) do
		local btn = UI.button(bar, b[1], "secondary", { Size = UDim2.fromOffset(b[1] == "GESICHT" and 110 or 44, 40), TextSize = b[1] == "GESICHT" and 13 or 20, BackgroundTransparency = 0.15 })
		btn.MouseButton1Click:Connect(function()
			b[2]()
			if b[1] == "GESICHT" then
				btn.Text = zoomFace and "GANZKOERPER" or "GESICHT"
			end
		end)
	end
	UI.new("TextLabel", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -70), Size = UDim2.fromOffset(300, 18), BackgroundTransparency = 1, Font = T.FontBold, TextSize = 12, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Right, Text = "Ziehen zum Drehen", Parent = parent })
end

-- Charakterauswahl ---------------------------------------------------------------------------------------------------
local function fmtHours(s)
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	return string.format("%d h %02d min", h, m)
end

function L.ShowSelection()
	local ctx = ctxRef
	local UI, T, F = ctx.UI, ctx.UI.Theme, ctx.Format
	if ctx.Controllers.CharacterCreator.Close then
		ctx.Controllers.CharacterCreator.Close()
	end
	if screen then
		screen:Destroy()
	end
	screen = UI.screen("MiamiLogin", 60)
	startLobbyCamera()
	local vp = Workspace.CurrentCamera.ViewportSize
	local narrow = vp.X < 700
	local w = narrow and (vp.X - 24) or math.clamp(vp.X * 0.36, 330, 460)
	local panel = UI.new("Frame", { Position = narrow and UDim2.new(0, 12, 0.5, 0) or UDim2.fromOffset(28, 70), Size = narrow and UDim2.new(1, -24, 0.5, -12) or UDim2.new(0, w, 1, -98), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.08, Parent = screen })
	UI.corner(panel, 16)
	UI.stroke(panel, T.Stroke, 1, 0.2)
	UI.pad(panel, 22)
	UI.new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Font = T.FontBlack, TextSize = 34, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = "MIAMI STATE", Parent = panel })
	local sub = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 18), Font = T.FontBold, TextSize = 13, TextColor3 = T.Accent, TextXAlignment = Enum.TextXAlignment.Left, Text = "CHARAKTERAUSWAHL", Parent = panel })
	UI.new("UIGradient", { Color = ColorSequence.new(T.Accent, T.Accent2), Parent = sub })
	local list = UI.scroll(panel, { Position = UDim2.fromOffset(0, 74), Size = UDim2.new(1, 0, 1, -140) })
	UI.list(list, 10)
	local r = ctx.Request("Character.Info", nil, true)
	local info = r.data or { Characters = {}, Slots = 1 }
	local chosen = info.Characters[1]
	for _, c in ipairs(info.Characters) do
		local card = UI.new("Frame", { BackgroundColor3 = T.Panel2, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = list })
		UI.corner(card, 12)
		UI.stroke(card, T.Accent, 1.5, 0.1)
		UI.pad(card, 14)
		UI.list(card, 4)
		UI.label(card, c.Name, 22, { Font = T.FontBlack })
		UI.label(card, c.Job .. (c.WorkJob ~= "" and ("  |  " .. c.WorkJob) or ""), 13, { TextColor3 = T.Accent, Font = T.FontBold })
		local grid = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card })
		UI.new("UIGridLayout", { CellSize = UDim2.new(0.5, -6, 0, 40), CellPadding = UDim2.fromOffset(8, 6), Parent = grid })
		for _, s in ipairs({ { "BARGELD", F.money(c.Cash) }, { "BANK", F.money(c.Bank) }, { "SPIELZEIT", fmtHours(c.PlayTime) }, { "LETZTER ORT", c.Location }, { "FAHRZEUGE", tostring(c.Vehicles) }, { "IMMOBILIEN", tostring(c.Properties) } }) do
			local cell = UI.new("Frame", { BackgroundTransparency = 1, Parent = grid })
			UI.new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), Font = T.FontBold, TextSize = 10, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left, Text = s[1], Parent = cell })
			UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 15), Size = UDim2.new(1, 0, 0, 20), Font = T.FontBlack, TextSize = 15, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = s[2], Parent = cell })
		end
		UI.label(card, "Charakter-ID " .. tostring(c.Id), 10, { TextColor3 = T.Muted })
	end
	for i = #info.Characters + 1, math.max(2, info.Slots + 1) do
		local lock = UI.new("Frame", { BackgroundColor3 = T.Panel, Size = UDim2.new(1, -6, 0, 54), Parent = list })
		UI.corner(lock, 12)
		UI.stroke(lock, T.Stroke, 1, 0.4)
		UI.pad(lock, 14)
		UI.label(lock, "\u{1F512}  Weiterer Charakterplatz", 14, { Font = T.FontBold, TextColor3 = T.Muted })
		UI.label(lock, "Folgt in einem spaeteren Update", 11, { TextColor3 = T.Muted, Position = UDim2.fromOffset(0, 18) })
	end
	local enter = UI.button(panel, "SPIEL BETRETEN", "primary", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 52), TextSize = 18 })
	UI.new("UIGradient", { Color = ColorSequence.new(T.Accent, T.Accent2), Parent = enter })
	local busy = false
	enter.MouseButton1Click:Connect(function()
		if busy or not chosen then
			return
		end
		busy = true
		enter.Text = "WIRD GELADEN ..."
		local res = ctx.Request("Character.Enter", {})
		if res.ok then
			L.OnEntered()
		else
			busy = false
			enter.Text = "SPIEL BETRETEN"
		end
	end)
	L.ViewControls(screen)
end

-- Einstieg abgeschlossen ---------------------------------------------------------------------------------------------
function L.OnEntered()
	local ctx = ctxRef
	if ctx.Entered then
		return
	end
	ctx.Entered = true
	-- weicher Uebergang
	local UI = ctx.UI
	local fade = UI.screen("MiamiLoginFade", 200)
	local f = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Parent = fade })
	TweenService:Create(f, TweenInfo.new(0.35), { BackgroundTransparency = 0 }):Play()
	task.wait(0.4)
	if screen then
		screen:Destroy()
		screen = nil
	end
	if ctx.Controllers.CharacterCreator.Close then
		ctx.Controllers.CharacterCreator.Close()
	end
	stopLobbyCamera()
	hideOthers()
	for gui in pairs(hidden) do
		if gui.Parent then
			gui.Enabled = true
		end
	end
	hidden = {}
	controls(true)
	task.wait(0.3)
	TweenService:Create(f, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	task.delay(0.7, function()
		fade:Destroy()
	end)
end

-- Ablauf ----------------------------------------------------------------------------------------------------------------
function L.ShowMenu()
	local ctx = ctxRef
	while not ctx.Profile do
		task.wait(0.2)
	end
	if ctx.Entered then
		return
	end
	if ctx.Profile.Character.Created then
		L.ShowSelection()
	else
		startLobbyCamera()
		ctx.Controllers.CharacterCreator.Open(ctx, { OnCreated = L.ShowSelection })
	end
end

function L.Start(ctx)
	ctxRef = ctx
	ctx.Entered = player:GetAttribute("Entered") == true
	if ctx.Entered then
		return
	end
	controls(false)
	local pg = player:WaitForChild("PlayerGui")
	for _, g in ipairs(pg:GetChildren()) do
		gate(g)
	end
	pg.ChildAdded:Connect(gate)
	-- Lobby-Kamera erst nach dem Loading Screen (der fliegt waehrenddessen mit der Kamera durch die Stadt)
	task.spawn(function()
		while not ctx.Entered and not (player:GetAttribute("LobbyPod") and player:GetAttribute("LoadingDone")) do
			task.wait(0.2)
		end
		if not ctx.Entered then
			startLobbyCamera()
		end
	end)
	-- andere Spieler in der Lobby ausblenden
	task.spawn(function()
		while not ctx.Entered do
			hideOthers()
			task.wait(1)
		end
		hideOthers()
	end)
	-- Menue erst nach dem Loading Screen
	task.spawn(function()
		while not player:GetAttribute("LoadingDone") do
			task.wait(0.1)
		end
		L.ShowMenu()
	end)
end

return L
