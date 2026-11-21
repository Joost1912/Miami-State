-- Admin-Menue (Update 3). Wird NUR aufgebaut, wenn der Server den privaten Push "AdminReady" schickt
-- (Server prueft die Roblox-UserId). Jede Aktion geht ueber Request "Admin.Do" und wird dort erneut geprueft.
-- F6: Menue, G: Fly-Modus. Fly: Blickrichtung + WASD, Leertaste hoch, Strg runter, Shift schneller.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local AD = {}
local ctxRef, gui, win, body, tabBtns
local enabled = false
local menuKey, flyKey = Enum.KeyCode.F6, Enum.KeyCode.G
local catalog
local selTarget -- UserId
local tab = "Players"
local player = Players.LocalPlayer

-- Fly / No-Clip -----------------------------------------------------------------------------------------------
local flying, noclip = false, false
local flySpeed = 80
local flyConn, clipConn, lv, ao, att
local savedCollide = {}

local function char()
	return player.Character
end

local function stopFly()
	flying = false
	if flyConn then
		flyConn:Disconnect()
		flyConn = nil
	end
	for _, o in ipairs({ lv, ao, att }) do
		if o then
			o:Destroy()
		end
	end
	lv, ao, att = nil, nil, nil
	local h = char() and char():FindFirstChildOfClass("Humanoid")
	if h then
		h.PlatformStand = false
		h:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

local function startFly()
	local c = char()
	local hrp = c and c:FindFirstChild("HumanoidRootPart")
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not hrp or not h or h.SeatPart then
		return false
	end
	flying = true
	att = Instance.new("Attachment")
	att.Name = "AdminFlyAtt"
	att.Parent = hrp
	lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = math.huge
	lv.VectorVelocity = Vector3.zero
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = hrp
	ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.MaxTorque = math.huge
	ao.Responsiveness = 60
	ao.Parent = hrp
	h.PlatformStand = true
	flyConn = RunService.RenderStepped:Connect(function()
		if not player:GetAttribute("AdminFly") or not hrp.Parent then
			stopFly()
			return
		end
		local cam = workspace.CurrentCamera.CFrame
		local dir = Vector3.zero
		if not UserInputService:GetFocusedTextBox() then
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then
				dir += cam.LookVector
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then
				dir -= cam.LookVector
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then
				dir -= cam.RightVector
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then
				dir += cam.RightVector
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
				dir += Vector3.yAxis
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
				dir -= Vector3.yAxis
			end
		end
		-- Mobile: Joystick-Richtung des Humanoids nutzen
		if dir.Magnitude < 0.01 and h.MoveDirection.Magnitude > 0.1 then
			dir = h.MoveDirection + Vector3.new(0, cam.LookVector.Y * h.MoveDirection.Magnitude, 0)
		end
		local mult = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and 2.5 or 1
		lv.VectorVelocity = dir.Magnitude > 0 and dir.Unit * flySpeed * mult or Vector3.zero
		ao.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z) + Vector3.new(0, 0, 1e-4))
	end)
	return true
end

local function setNoclip(on)
	noclip = on
	if clipConn then
		clipConn:Disconnect()
		clipConn = nil
	end
	local c = char()
	if on then
		clipConn = RunService.Stepped:Connect(function()
			local cc = char()
			if not cc or not player:GetAttribute("AdminFly") then
				return
			end
			for _, p in ipairs(cc:GetDescendants()) do
				if p:IsA("BasePart") and p.CanCollide then
					savedCollide[p] = true
					p.CanCollide = false
				end
			end
		end)
	elseif c then
		for p in pairs(savedCollide) do
			if p.Parent then
				p.CanCollide = true
			end
		end
		table.clear(savedCollide)
	end
end

local function toggleFly(want)
	if want == nil then
		want = not flying
	end
	if want then
		local r = ctxRef.Request("Admin.Do", { Cmd = "Fly", On = true }, true)
		if r.ok then
			task.wait(0.15)
			if startFly() then
				ctxRef.UI.toast("Fly-Modus an (WASD, Leertaste/Strg, Shift = schneller)", "success")
			end
		end
	else
		stopFly()
		setNoclip(false)
		ctxRef.Request("Admin.Do", { Cmd = "Fly", On = false }, true)
		ctxRef.UI.toast("Fly-Modus aus", "info")
	end
end

-- Menue ------------------------------------------------------------------------------------------------------
local function req(p, refresh)
	local r = ctxRef.Request("Admin.Do", p)
	if refresh and r.ok then
		task.delay(0.2, function()
			local c = ctxRef.Request("Admin.Do", { Cmd = "Catalog" }, true)
			if c.ok then
				catalog = c.data
			end
		end)
	end
	return r
end

local render

local function section(title)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	UI.label(body, title, 11, { Font = T.FontBold, TextColor3 = T.Muted })
end

local function row(h)
	local UI = ctxRef.UI
	local f = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, h or 32), Parent = body })
	UI.list(f, 6, true)
	return f
end

local function btn(parent, text, w, style, fn)
	local b = ctxRef.UI.button(parent, text, style or "secondary", { Size = UDim2.new(w, -6, 1, 0), TextSize = 12 })
	b.MouseButton1Click:Connect(fn)
	return b
end

local function input(parent, ph, w, default)
	local UI = ctxRef.UI
	local box = UI.input(parent, ph, { Size = UDim2.new(w, -6, 1, 0), Text = default or "", TextSize = 13 })
	local pd = box:FindFirstChildOfClass("UIPadding")
	if pd then
		pd.PaddingTop, pd.PaddingBottom = UDim.new(0, 2), UDim.new(0, 2)
	end
	return box
end

-- Gegenstandsauswahl (Suche + Liste)
local itemSel
local function itemPicker(onPick)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local r = row(32)
	local search = input(r, "Gegenstand suchen ...", 1)
	local list = UI.scroll(body, { Size = UDim2.new(1, -8, 0, 150) })
	UI.list(list, 3)
	local function fill()
		list:ClearAllChildren()
		UI.list(list, 3)
		local q = string.lower(search.Text or "")
		local n = 0
		for _, it in ipairs(catalog.Items) do
			if q == "" or string.find(string.lower(it.Name), q, 1, true) or string.find(string.lower(it.Id), q, 1, true) then
				n += 1
				if n > 60 then
					break
				end
				local b = UI.button(list, string.format("%s%s   (%s)", it.Name, it.Illegal and "  ·  illegal" or "", it.Id), it.Id == itemSel and "primary" or "secondary", { Size = UDim2.new(1, -8, 0, 26), TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left })
				b.MouseButton1Click:Connect(function()
					itemSel = it.Id
					onPick(it)
					fill()
				end)
			end
		end
	end
	search:GetPropertyChangedSignal("Text"):Connect(fill)
	fill()
end

local views = {}

views.Players = function()
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	section("SPIELER WAEHLEN")
	local list = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = body })
	UI.new("UIGridLayout", { CellSize = UDim2.new(0.5, -6, 0, 40), CellPadding = UDim2.fromOffset(6, 6), Parent = list })
	for _, p in ipairs(catalog.Players) do
		local sel = selTarget == p.UserId
		local b = UI.button(list, string.format("%s%s\n%s  ·  %s★  ·  $%d", p.Name, p.UserId == player.UserId and " (du)" or "", p.RP, p.Stars, p.Cash), sel and "primary" or "secondary", { TextSize = 11 })
		b.MouseButton1Click:Connect(function()
			selTarget = p.UserId
			render()
		end)
	end
	if not selTarget then
		UI.label(body, "Spieler oben auswaehlen.", 12, { TextColor3 = T.Muted })
		return
	end
	local t = selTarget
	section("GELD")
	local r1 = row(32)
	local amt = input(r1, "Betrag", 0.3, "1000")
	btn(r1, "+ BAR", 0.23, "primary", function()
		req({ Cmd = "GiveMoney", Target = t, Account = "Cash", Amount = tonumber(amt.Text) }, true)
	end)
	btn(r1, "+ KONTO", 0.23, nil, function()
		req({ Cmd = "GiveMoney", Target = t, Account = "Bank", Amount = tonumber(amt.Text) }, true)
	end)
	btn(r1, "+ SCHWARZ", 0.24, nil, function()
		req({ Cmd = "GiveMoney", Target = t, Account = "Black", Amount = tonumber(amt.Text) }, true)
	end)
	section("ZUSTAND & FAHNDUNG")
	local r2 = row(32)
	btn(r2, "HEILEN", 0.2, "primary", function()
		req({ Cmd = "Heal", Target = t })
	end)
	btn(r2, "WIEDERBELEBEN", 0.27, nil, function()
		req({ Cmd = "Revive", Target = t })
	end)
	btn(r2, "AUSDAUER", 0.2, nil, function()
		req({ Cmd = "Stamina", Target = t })
	end)
	btn(r2, "★ +1", 0.16, "danger", function()
		req({ Cmd = "Stars", Target = t, Delta = 1 }, true)
	end)
	btn(r2, "★ -1", 0.17, nil, function()
		req({ Cmd = "Stars", Target = t, Delta = -1 }, true)
	end)
	local r3 = row(32)
	btn(r3, "ZU SPIELER", 0.33, nil, function()
		req({ Cmd = "GoTo", Target = t })
	end)
	btn(r3, "ZU MIR HOLEN", 0.33, nil, function()
		req({ Cmd = "Bring", Target = t })
	end)
	btn(r3, "FAHNDUNG LOESCHEN", 0.34, nil, function()
		req({ Cmd = "ClearCrime", Target = t }, true)
	end)
	section("GEGENSTAENDE / WAFFEN / MUNITION")
	local r4 = row(32)
	local cnt = input(r4, "Menge", 0.25, "1")
	local giveBtn = btn(r4, "GEBEN", 0.45, "primary", function()
		if itemSel then
			req({ Cmd = "GiveItem", Target = t, ItemId = itemSel, Count = tonumber(cnt.Text) or 1, Loaded = true })
		end
	end)
	local selLbl = UI.label(r4, itemSel or "-", 11, { Size = UDim2.new(0.3, -6, 1, 0), TextColor3 = T.Accent })
	itemPicker(function(it)
		selLbl.Text = it.Id
		giveBtn.Text = "GEBEN: " .. it.Name
	end)
end

views.Self = function()
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local me = player.UserId
	section("BEWEGUNG")
	local r1 = row(32)
	btn(r1, flying and "FLY AUS (G)" or "FLY AN (G)", 0.34, flying and "danger" or "primary", function()
		toggleFly()
		render()
	end)
	btn(r1, noclip and "NO-CLIP AUS" or "NO-CLIP AN", 0.33, noclip and "danger" or nil, function()
		if not player:GetAttribute("AdminFly") then
			toggleFly(true)
		end
		setNoclip(not noclip)
		render()
	end)
	UI.label(r1, "Tempo: " .. flySpeed, 12, { Size = UDim2.new(0.33, -6, 1, 0), TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Center })
	local r2 = row(30)
	for _, s in ipairs(catalog.FlySpeeds or { 40, 80, 160, 320 }) do
		btn(r2, tostring(s), 0.25, s == flySpeed and "primary" or nil, function()
			flySpeed = s
			render()
		end)
	end
	section("SCHNELLE HILFE FUER MICH")
	local r3 = row(32)
	btn(r3, "HEILEN", 0.25, "primary", function()
		req({ Cmd = "Heal", Target = me })
	end)
	btn(r3, "AUSDAUER", 0.25, nil, function()
		req({ Cmd = "Stamina", Target = me })
	end)
	btn(r3, "STERNE WEG", 0.25, nil, function()
		req({ Cmd = "ClearCrime", Target = me }, true)
	end)
	btn(r3, "+$10.000", 0.25, nil, function()
		req({ Cmd = "GiveMoney", Target = me, Account = "Cash", Amount = 10000 }, true)
	end)
	section("TELEPORT")
	local grid = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = body })
	UI.new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 0, 30), CellPadding = UDim2.fromOffset(6, 6), Parent = grid })
	for _, l in ipairs(catalog.Locations) do
		local b = UI.button(grid, l.Name, "secondary", { TextSize = 11 })
		b.MouseButton1Click:Connect(function()
			req({ Cmd = "Location", Index = l.Index })
		end)
	end
	local r4 = row(32)
	local x = input(r4, "X", 0.3)
	local z = input(r4, "Z", 0.3)
	btn(r4, "ZU KOORDINATEN", 0.4, nil, function()
		req({ Cmd = "TeleportXZ", X = tonumber(x.Text), Z = tonumber(z.Text) })
	end)
end

views.Tests = function()
	local UI = ctxRef.UI
	section("RAUB & KRIMINALITAET")
	local r1 = row(32)
	btn(r1, "VITRINEN RESET", 0.34, nil, function()
		req({ Cmd = "ResetJeweler" })
	end)
	btn(r1, "BANK RESET", 0.33, nil, function()
		req({ Cmd = "ResetBank" })
	end)
	btn(r1, "AUTOMATEN RESET", 0.33, nil, function()
		req({ Cmd = "ResetVending" })
	end)
	local r2 = row(32)
	btn(r2, "PD-MELDUNG TESTEN", 0.34, "danger", function()
		req({ Cmd = "TestAlert" })
	end)
	btn(r2, "MICH +1 STERN", 0.33, nil, function()
		req({ Cmd = "Stars", Target = player.UserId, Delta = 1 })
	end)
	btn(r2, "DEALER HERHOLEN", 0.33, nil, function()
		req({ Cmd = "Dealer" })
	end)
	section("MEDIC")
	local r3 = row(32)
	btn(r3, "MICH VERLETZEN", 0.5, nil, function()
		req({ Cmd = "TestInjury" })
	end)
	btn(r3, "MICH WIEDERBELEBEN", 0.5, nil, function()
		req({ Cmd = "Revive", Target = player.UserId })
	end)
	section("WETTER & UHRZEIT")
	local r4 = row(32)
	for _, f in ipairs({ { "NEBEL AUTO", nil }, { "KEIN NEBEL", 0 }, { "LEICHT", 0.35 }, { "DICHT", 0.75 } }) do
		btn(r4, f[1], 0.25, nil, function()
			req({ Cmd = "Fog", Level = f[2] })
		end)
	end
	local r5 = row(32)
	for _, h in ipairs({ 6, 9, 13, 18, 20, 22, 1 }) do
		btn(r5, string.format("%02d:00", h), 1 / 7, nil, function()
			req({ Cmd = "Time", Hour = h })
		end)
	end
	section("FAHRZEUG SPAWNEN")
	local grid = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = body })
	UI.new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 0, 30), CellPadding = UDim2.fromOffset(6, 6), Parent = grid })
	for _, v in ipairs(catalog.Vehicles) do
		local b = UI.button(grid, v.Name, "secondary", { TextSize = 11 })
		b.MouseButton1Click:Connect(function()
			req({ Cmd = "Vehicle", Model = v.Id })
		end)
	end
	section("GEGENSTAND FUER MICH")
	local r6 = row(32)
	local cnt = input(r6, "Menge", 0.3, "1")
	local give = btn(r6, "MIR GEBEN", 0.7, "primary", function()
		if itemSel then
			req({ Cmd = "GiveItem", Target = player.UserId, ItemId = itemSel, Count = tonumber(cnt.Text) or 1, Loaded = true })
		end
	end)
	itemPicker(function(it)
		give.Text = "MIR GEBEN: " .. it.Name
	end)
end

render = function()
	if not win or not catalog then
		return
	end
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	for id, b in pairs(tabBtns) do
		b.BackgroundColor3 = id == tab and T.Accent or T.Panel2
		b.TextColor3 = id == tab and T.Bg or T.Text
	end
	body:ClearAllChildren()
	UI.list(body, 6)
	UI.pad(body, 4)
	views[tab]()
end

function AD.Close()
	if gui then
		gui:Destroy()
		gui, win = nil, nil
	end
end

function AD.Open()
	if not enabled then
		return
	end
	local r = ctxRef.Request("Admin.Do", { Cmd = "Catalog" }, true)
	if not r.ok then
		ctxRef.UI.toast(r.msg or "Keine Berechtigung", "error")
		return
	end
	catalog = r.data
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	gui = UI.screen("MiamiAdmin", 40)
	local content
	win, content = UI.window(gui, "Admin  ·  MIAMI STATE", UDim2.fromOffset(640, 600), function()
		gui = nil
		win = nil
	end)
	local tabs = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Parent = content })
	UI.list(tabs, 6, true)
	tabBtns = {}
	for _, d in ipairs({ { "Players", "SPIELER" }, { "Self", "ICH" }, { "Tests", "TESTS" } }) do
		local b = UI.button(tabs, d[2], "secondary", { Size = UDim2.new(1 / 3, -4, 1, 0), TextSize = 12 })
		b.MouseButton1Click:Connect(function()
			tab = d[1]
			render()
		end)
		tabBtns[d[1]] = b
	end
	body = UI.scroll(content, { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -40), ScrollBarThickness = 4 })
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	render()
end

-- Push "AdminReady" (nur fuer Admins)
function AD.Ready(ctx, data)
	ctxRef = ctx
	if enabled then
		return
	end
	enabled = true
	menuKey = (data and Enum.KeyCode[data.Key]) or menuKey
	flyKey = (data and Enum.KeyCode[data.FlyKey]) or flyKey
	ctx.UI.toast("Admin-Modus aktiv: " .. menuKey.Name .. " = Menue, " .. flyKey.Name .. " = Fly", "info")
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed and input.KeyCode ~= menuKey then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		end
		if input.KeyCode == menuKey then
			if gui then
				AD.Close()
			else
				AD.Open()
			end
		elseif input.KeyCode == flyKey then
			toggleFly()
			if gui then
				render()
			end
		end
	end)
	player.CharacterAdded:Connect(function()
		flying = false
		setNoclip(false)
		if player:GetAttribute("AdminFly") then
			ctx.Request("Admin.Do", { Cmd = "Fly", On = false }, true)
		end
	end)
end

function AD.Start(ctx)
	ctxRef = ctx
end

return AD
