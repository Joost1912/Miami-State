-- Login (Prompt 16): Spieleinstieg auf dem Client.
-- * Bis "Spiel betreten": HUD/Smartphone/Minimap ausgeblendet, Tastenkuerzel + Steuerung gesperrt (Server sperrt zusaetzlich).
-- * Lobby-Kamera: eigene Kabine (Attribut LobbyPod), Figur rechts im Bild, per Ziehen drehbar, Ganzkoerper/Gesicht.
-- * Nach dem Loading Screen: Charaktererstellung (nur neue Spieler), danach direkter Einstieg ohne Auswahlmenue
--   (Update 4) mit Kamerafahrt von hoch ueber der Stadt bis zum Spawnpunkt.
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

-- Update 4: keine Charakterauswahl mehr - direkter Einstieg mit GTA-artiger Kamerafahrt -------------------------------
local SPAWN_FLIGHT = 7.5 -- Sekunden Kamerafahrt
local SPAWN_FLIGHT_ENABLED = false -- vorerst deaktiviert (Wunsch); true = Kamerafahrt beim Einstieg wieder an
local blackGui

local function black(on, fadeTime)
	local UI = ctxRef.UI
	if on then
		if not blackGui then
			blackGui = UI.screen("MiamiLoginFade", 200)
			UI.new("Frame", { Name = "F", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Parent = blackGui })
		end
		TweenService:Create(blackGui.F, TweenInfo.new(fadeTime or 0.35), { BackgroundTransparency = 0 }):Play()
	elseif blackGui then
		local g = blackGui
		blackGui = nil
		TweenService:Create(g.F, TweenInfo.new(fadeTime or 0.8), { BackgroundTransparency = 1 }):Play()
		task.delay((fadeTime or 0.8) + 0.05, function()
			g:Destroy()
		end)
	end
end

-- Spiel betreten (Server setzt die Figur an die letzte Position bzw. den Startpunkt); bei Fehler erneut versuchen
function L.AutoEnter()
	local ctx = ctxRef
	if ctx.Entered then
		return
	end
	if ctx.Controllers.CharacterCreator.Close then
		ctx.Controllers.CharacterCreator.Close()
	end
	black(true, 0.3)
	for attempt = 1, 20 do
		local res = ctx.Request("Character.Enter", {}, attempt < 20)
		if res.ok then
			if res.msg then
				task.delay(SPAWN_FLIGHT_ENABLED and SPAWN_FLIGHT + 0.3 or 1.2, function()
					ctx.UI.toast(res.msg, "success")
				end)
			end
			L.OnEntered()
			return
		end
		task.wait(1.5)
	end
	black(false)
end

-- Kamerafahrt: startet hoch ueber der Stadt, sinkt in einer weichen Spirale zum Spawnpunkt und endet genau dort,
-- wo die normale Spielerkamera beginnt (kein Sprung beim Uebergang). Steuerung bleibt bis zum Ende gesperrt.
local function spawnFlight()
	local cam = Workspace.CurrentCamera
	local char = player.Character or player.CharacterAdded:Wait()
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	-- warten, bis die Figur vom Server an den Spawnpunkt gesetzt wurde (nicht mehr in der Lobby ueber der Stadt)
	local t0 = os.clock()
	while root.Position.Y > 900 and os.clock() - t0 < 6 do
		task.wait(0.05)
	end
	pcall(function()
		player:RequestStreamAroundAsync(root.Position, 4)
	end)
	local focus = root.Position + Vector3.new(0, 1.5, 0)
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(0, 0, -1)
	-- Endpunkt = Standard-Folgekamera (12.5 Studs hinter dem Kopf, leicht von oben)
	local endDir = (flat * math.cos(math.rad(18)) - Vector3.yAxis * math.sin(math.rad(18))).Unit
	local endPos = focus - endDir * 12.5
	local endAng = math.atan2(-endDir.X, -endDir.Z) -- Blick vom Kamerastandort nach vorn
	local startAng = endAng + math.rad(140)
	local H0, H1 = 1700, endPos.Y - focus.Y
	local R0, R1 = 520, (Vector2.new(endPos.X - focus.X, endPos.Z - focus.Z)).Magnitude
	cam.CameraType = Enum.CameraType.Scriptable
	local function frame(a)
		-- weiche Kurve: langsam starten, zuegig sinken, sanft auslaufen
		local e = a < 0.5 and 4 * a * a * a or 1 - (-2 * a + 2) ^ 3 / 2
		local h = H1 + (H0 - H1) * ((1 - e) ^ 2.2)
		local r = R1 + (R0 - R1) * ((1 - e) ^ 1.6)
		local ang = startAng + (endAng - startAng) * e
		local pos = focus + Vector3.new(-math.sin(ang) * r, h, -math.cos(ang) * r)
		if a >= 1 then
			pos = endPos
		end
		-- Blickziel: anfangs steil nach unten auf die Stadt, am Ende auf den Kopf
		cam.CFrame = CFrame.lookAt(pos, focus)
		cam.FieldOfView = 50 + 20 * e -- Zoom-Effekt
	end
	frame(0)
	black(false, 0.9)
	local start = os.clock()
	while true do
		local a = math.clamp((os.clock() - start) / SPAWN_FLIGHT, 0, 1)
		frame(a)
		if a >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	cam.FieldOfView = 70
	cam.CameraType = Enum.CameraType.Custom
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		cam.CameraSubject = hum
	end
end

-- Einstieg abgeschlossen: Kamerafahrt, danach HUD + Steuerung frei
local entering = false
function L.OnEntered()
	local ctx = ctxRef
	if ctx.Entered or entering then
		return
	end
	entering = true
	black(true, 0.25)
	task.wait(0.3)
	if screen then
		screen:Destroy()
		screen = nil
	end
	if ctx.Controllers.CharacterCreator.Close then
		ctx.Controllers.CharacterCreator.Close()
	end
	stopLobbyCamera()
	hideOthers()
	controls(false)
	if SPAWN_FLIGHT_ENABLED then
		spawnFlight()
	else
		-- ohne Kamerafahrt: normale Spielerkamera, kurz warten bis die Figur am Spawnpunkt steht
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local t0 = os.clock()
		while root and root.Position.Y > 900 and os.clock() - t0 < 6 do
			task.wait(0.05)
		end
		local cam = Workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
	end
	for gui in pairs(hidden) do
		if gui.Parent then
			gui.Enabled = true
		end
	end
	hidden = {}
	ctx.Entered = true
	controls(true)
	black(false, SPAWN_FLIGHT_ENABLED and 0.3 or 0.8)
	entering = false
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
		L.AutoEnter() -- Update 4: keine Charakterauswahl, direkt ins Spiel
	else
		startLobbyCamera()
		ctx.Controllers.CharacterCreator.Open(ctx, { OnCreated = L.AutoEnter })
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
		-- Update 4: Lobby-Kamera nur noch fuer die Charaktererstellung (bestehende Charaktere steigen direkt ein)
		while not ctx.Profile do
			task.wait(0.1)
		end
		if not ctx.Entered and not ctx.Profile.Character.Created then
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
