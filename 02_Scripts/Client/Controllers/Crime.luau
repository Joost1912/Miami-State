-- Crime-HUD (Prompt 09, Umbau Prompt 15): eigene ScreenGui "MiamiCrimeHUD".
-- * GTA-Sterne oben rechts unter dem Geld (privater Push "Wanted" = WantedService.Status), lokaler Countdown,
--   "VERFOLGUNG" waehrend die Polizei in der Naehe ist (Countdown pausiert serverseitig).
-- * Polizei im Dienst: Raubmeldungen (Push "CrimeAlert", nur an PD) mit Ort/Uhrzeit, Wegpunkt und Einsatzuebernahme;
--   Sterne ueber gesuchten Spielern (Push "WantedMarkers").
-- * Alarmlampen am Tatort blinken lokal (Tag HeistAlarmLight + ReplicatedStorage.MiamiCrime.*.Alarm).
-- * Hehler-Fenster (Push "OpenFence"): einzelne Beute-Stuecke oder alles verkaufen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local C = {}
local ctxRef, scr, starBox, starLbls, infoLbl, pursuitLbl, alertBox, fenceWin
local wanted = { Level = 0, Remaining = 0, BlackMoney = 0 }
local receivedAt = os.clock()
local alerts = {} -- Polizei: letzte Raubmeldungen
local markers = {} -- [userId] = BillboardGui
C.Changed = Instance.new("BindableEvent")

function C.Close() end

local function fmtTime(s)
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- aktueller Stand inkl. lokal heruntergezaehlter Restzeit (fuer KRIMINELL-App)
function C.Get()
	local w = table.clone(wanted)
	if (w.Level or 0) > 0 and not w.Pursued and not w.Jailed then
		w.Remaining = math.max(0, (w.Remaining or 0) - (os.clock() - receivedAt))
	end
	return w
end

-- Sterne ------------------------------------------------------------------------------------------------------
local GOLD = Color3.fromRGB(255, 214, 90)
local DIM = Color3.fromRGB(70, 74, 86)

local function renderStars()
	if not starBox then
		return
	end
	local lvl = wanted.Level or 0
	local max = wanted.MaxLevel or 5
	local show = lvl > 0
	if show and not starBox.Visible then
		starBox.Visible = true
		starBox.GroupTransparency = 1
		TweenService:Create(starBox, TweenInfo.new(0.25), { GroupTransparency = 0 }):Play()
	elseif not show then
		starBox.Visible = false
	end
	for i, l in ipairs(starLbls) do
		l.Visible = i <= max
		l.TextColor3 = i <= lvl and GOLD or DIM
		l.TextTransparency = i <= lvl and 0 or 0.35
	end
	pursuitLbl.Visible = show and wanted.Pursued == true
end

local function tickInfo()
	if not infoLbl or (wanted.Level or 0) == 0 then
		return
	end
	local w = C.Get()
	local parts = {}
	if w.Jailed then
		table.insert(parts, "IN HAFT")
	elseif w.Pursued then
		table.insert(parts, "Countdown pausiert")
	else
		table.insert(parts, "Erlischt in " .. fmtTime(w.Remaining))
	end
	if (w.BlackMoney or 0) > 0 then
		table.insert(parts, "Schwarzgeld " .. ctxRef.Format.money(w.BlackMoney))
	end
	infoLbl.Text = table.concat(parts, "  ·  ")
end

function C.Wanted(ctx, data)
	ctxRef = ctx
	local old = wanted.Level or 0
	wanted = type(data) == "table" and data or { Level = 0 }
	receivedAt = os.clock()
	renderStars()
	tickInfo()
	C.Changed:Fire(wanted)
	local lvl = wanted.Level or 0
	if lvl > old and starBox then
		-- kurzes Aufblinken der neuen Sterne
		for i = old + 1, lvl do
			local l = starLbls[i]
			if l then
				l.TextSize = 34
				TweenService:Create(l, TweenInfo.new(0.35, Enum.EasingStyle.Back), { TextSize = 24 }):Play()
			end
		end
	end
end

-- Kompatibilitaet: alter Ueberfall-Push (Prompt 09) wird nicht mehr gesendet
function C.Heist() end

-- Polizei: Raubmeldungen --------------------------------------------------------------------------------------
local function isCop()
	local p = Players.LocalPlayer
	return p:GetAttribute("Faction") == "Police" and p:GetAttribute("OnDuty") == true
end

local function renderAlerts()
	if not alertBox then
		return
	end
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	for _, c in ipairs(alertBox:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local now = os.clock()
	for i = #alerts, 1, -1 do
		if now - alerts[i].At > 120 or not isCop() then
			table.remove(alerts, i)
		end
	end
	for i, a in ipairs(alerts) do
		local card = UI.new("Frame", { LayoutOrder = i, BackgroundColor3 = T.Bg, BackgroundTransparency = 0.18, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = alertBox })
		UI.corner(card, 10)
		UI.stroke(card, T.Danger, 1, 0.35)
		UI.pad(card, 10)
		UI.list(card, 4)
		UI.label(card, "● " .. tostring(a.Name):upper(), 12, { Font = T.FontBlack, TextColor3 = T.Danger })
		UI.label(card, string.format("%s  ·  %s Uhr%s", a.District or "?", a.Time or "--:--", a.CallId and ("  ·  #" .. a.CallId) or ""), 11, { TextColor3 = T.Text })
		if a.Desc and a.Desc ~= "" then
			UI.label(card, a.Desc, 11, { TextColor3 = T.Muted, AutomaticSize = Enum.AutomaticSize.Y })
		end
		local row = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), Parent = card })
		UI.list(row, 6, true)
		local wp = UI.button(row, "WEGPUNKT", "secondary", { Size = UDim2.new(0.5, -3, 1, 0), TextSize = 11 })
		wp.MouseButton1Click:Connect(function()
			ctxRef.Controllers.CityMap.Nav.SetTarget(a.X, a.Z, a.Name)
		end)
		local take = UI.button(row, "UEBERNEHMEN", "danger", { Size = UDim2.new(0.5, -3, 1, 0), TextSize = 11 })
		take.MouseButton1Click:Connect(function()
			if a.CallId then
				ctxRef.Request("Dispatch.Attach", { Id = a.CallId })
			else
				ctxRef.Controllers.CityMap.Nav.SetTarget(a.X, a.Z, a.Name)
			end
		end)
	end
end

function C.Alert(ctx, data)
	ctxRef = ctx
	if not isCop() or type(data) ~= "table" then
		return
	end
	table.insert(alerts, 1, { Name = data.Name, District = data.District, X = data.X, Z = data.Z, Time = data.Time, CallId = data.CallId, Desc = data.Desc, At = os.clock() })
	while #alerts > 3 do
		table.remove(alerts)
	end
	ctx.UI.toast("RAUBMELDUNG: " .. tostring(data.Name) .. " - " .. tostring(data.District or ""), "error")
	renderAlerts()
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.Volume = ctx.Config.Crime.Sounds.Volume.PoliceAlert
	s.Parent = scr
	s:Play()
	task.delay(2, function()
		s:Destroy()
	end)
end

-- Polizei: Sterne ueber gesuchten Spielern ---------------------------------------------------------------------
local lastMarkers = 0
function C.Markers(ctx, list)
	ctxRef = ctx
	lastMarkers = os.clock()
	local seen = {}
	if isCop() and type(list) == "table" then
		for _, m in ipairs(list) do
			local p = Players:GetPlayerByUserId(m.UserId)
			local head = p and p.Character and p.Character:FindFirstChild("Head")
			if head and p ~= Players.LocalPlayer then
				seen[m.UserId] = true
				local bb = markers[m.UserId]
				if not bb or not bb.Parent then
					bb = Instance.new("BillboardGui")
					bb.Name = "WantedMarker"
					bb.Size = UDim2.fromOffset(110, 22)
					bb.StudsOffset = Vector3.new(0, 2.6, 0)
					bb.AlwaysOnTop = true
					bb.MaxDistance = 260
					local l = Instance.new("TextLabel")
					l.Name = "Stars"
					l.BackgroundTransparency = 1
					l.Size = UDim2.fromScale(1, 1)
					l.Font = Enum.Font.GothamBlack
					l.TextSize = 18
					l.TextColor3 = GOLD
					l.TextStrokeTransparency = 0.3
					l.Parent = bb
					bb.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
					markers[m.UserId] = bb
				end
				bb.Adornee = head
				bb.Stars.Text = string.rep("★", math.clamp(m.Stars or 1, 1, 5))
			end
		end
	end
	for id, bb in pairs(markers) do
		if not seen[id] then
			bb:Destroy()
			markers[id] = nil
		end
	end
end

-- Alarmlampen ---------------------------------------------------------------------------------------------------------
local blinking = {}
local function setAlarm(heistId, on)
	if blinking[heistId] == on then
		return
	end
	blinking[heistId] = on
	if not on then
		return
	end
	task.spawn(function()
		local sound
		local lamps = {}
		for _, l in ipairs(CollectionService:GetTagged("HeistAlarmLight")) do
			if l:GetAttribute("HeistId") == heistId then
				table.insert(lamps, l)
			end
		end
		if lamps[1] then
			sound = Instance.new("Sound")
			sound.SoundId = "rbxasset://sounds/electronicpingshort.wav"
			sound.Volume = ctxRef.Config.Crime.Sounds.Volume.Alarm
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = 8
			sound.RollOffMaxDistance = 55
			sound.Parent = lamps[1]
		end
		local phase = false
		-- Der Ton meldet den Alarm nur kurz und leise, danach blinken nur noch die Lampen
		local V = ctxRef.Config.Crime.Sounds.Volume
		local pings, nextPing = 0, 0
		while blinking[heistId] do
			phase = not phase
			for _, l in ipairs(lamps) do
				l.Material = phase and Enum.Material.Neon or Enum.Material.SmoothPlastic
				l.Color = phase and Color3.fromRGB(255, 40, 40) or Color3.fromRGB(110, 20, 24)
				local pl = l:FindFirstChildOfClass("PointLight")
				if pl then
					pl.Enabled = phase
				end
			end
			if sound and pings < V.AlarmPings and os.clock() >= nextPing then
				pings += 1
				nextPing = os.clock() + V.AlarmInterval
				sound:Play()
			end
			task.wait(0.45)
		end
		for _, l in ipairs(lamps) do
			l.Material, l.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(110, 20, 24)
			local pl = l:FindFirstChildOfClass("PointLight")
			if pl then
				pl.Enabled = false
			end
		end
		if sound then
			sound:Destroy()
		end
	end)
end

-- Hehler ----------------------------------------------------------------------------------------------------------------
function C.Fence(ctx, data)
	ctxRef = ctx
	local UI, T, F = ctx.UI, ctx.UI.Theme, ctx.Format
	if fenceWin then
		fenceWin:Destroy()
	end
	fenceWin = UI.screen("MiamiFence", 21)
	local _, content, close = UI.window(fenceWin, "Hehler", UDim2.fromOffset(460, 440), function()
		fenceWin:Destroy()
		fenceWin = nil
	end)
	local function render(offer)
		content:ClearAllChildren()
		UI.pad(content, 16)
		UI.list(content, 8)
		offer = offer or {}
		UI.label(content, "\"Schmuck und Gold nehme ich - gegen bar, mit Abschlag.\"", 13, { TextColor3 = T.Muted, Font = T.FontBold })
		local list = UI.scroll(content, { Size = UDim2.new(1, 0, 0, 230) })
		UI.list(list, 6)
		for _, it in ipairs(offer.Items or {}) do
			local row = UI.new("Frame", { BackgroundColor3 = T.Panel2, BackgroundTransparency = 0.2, Size = UDim2.new(1, -6, 0, 40), Parent = list })
			UI.corner(row, 8)
			UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -130, 1, 0), Font = T.FontBold, TextSize = 13, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = string.format("%dx %s   %s/Stk.", it.Count, it.Name, F.money(it.Net)), Parent = row })
			local b = UI.button(row, "VERKAUFEN", "secondary", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(104, 28), TextSize = 11 })
			b.MouseButton1Click:Connect(function()
				if ctx.Request("Crime.Fence", { ItemId = it.Id }).ok then
					local r = ctx.Request("Crime.FenceOffer", nil, true)
					render(r.ok and r.data or nil)
				end
			end)
		end
		if #(offer.Items or {}) == 0 then
			UI.label(list, "Du hast nichts, was mich interessiert.", 13, { TextColor3 = T.Warning })
		end
		UI.label(content, string.format("Gesamt: %s  ·  Abschlag %d %%  ·  Limit diese Stunde: %s", F.money(math.min(offer.Total or 0, offer.CapLeft or 0)), math.floor((offer.Cut or 0) * 100), F.money(offer.CapLeft or 0)), 12, { TextColor3 = T.Success, Font = T.FontBold })
		if offer.Wanted then
			UI.label(content, "Du wirst gesucht: Erloes wird als Schwarzgeld gefuehrt, bis die Fahndung endet.", 11, { TextColor3 = T.Warning, AutomaticSize = Enum.AutomaticSize.Y })
		end
		local b = UI.button(content, "ALLES VERKAUFEN", "primary", { Size = UDim2.new(1, 0, 0, 38) })
		b.MouseButton1Click:Connect(function()
			if ctx.Request("Crime.Fence", {}).ok then
				close()
			end
		end)
	end
	render(data)
end

-- Raub-HUD: solange man am Tatort ist und der Alarm laeuft, rote Bildschirmraender und eine Karte mit Beutestand
function C.StartHeistHUD(ctx, folder)
	local UI, T = ctx.UI, ctx.UI.Theme
	-- Jedes Beutestueck braucht einen eigenen Tastendruck: erst nach dem Loslassen von E ist das naechste waehlbar
	local PPS = game:GetService("ProximityPromptService")
	local UIS = game:GetService("UserInputService")
	PPS.PromptTriggered:Connect(function(prompt)
		local item = prompt.Parent
		if item and (CollectionService:HasTag(item, "BankLoot") or CollectionService:HasTag(item, "JewelItem") or CollectionService:HasTag(item, "VillaLoot")) then
			PPS.Enabled = false
			task.delay(0.18, function()
				local t0 = os.clock()
				while UIS:IsKeyDown(Enum.KeyCode.E) and os.clock() - t0 < 4 do
					task.wait(0.03)
				end
				PPS.Enabled = true
			end)
		end
	end)
	local RED = Color3.fromRGB(226, 40, 48)
	local gui = UI.screen("MiamiHeistHUD", 6)
	gui.IgnoreGuiInset = true
	local edges = UI.new("Frame", { Name = "AlarmEdges", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = gui })
	local grads = {}
	for _, e in ipairs({
		{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.1), 90 },
		{ UDim2.fromScale(0, 0.9), UDim2.fromScale(1, 0.1), -90 },
		{ UDim2.fromScale(0, 0), UDim2.fromScale(0.07, 1), 0 },
		{ UDim2.fromScale(0.93, 0), UDim2.fromScale(0.07, 1), 180 },
	}) do
		local f = UI.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = RED, Position = e[1], Size = e[2], Parent = edges })
		table.insert(grads, UI.new("UIGradient", { Rotation = e[3], Parent = f }))
	end
	local card = UI.new("Frame", { Name = "HeistCard", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -212), Size = UDim2.fromOffset(252, 66), BackgroundColor3 = Color3.fromRGB(16, 18, 24), BackgroundTransparency = 0.08, Visible = false, Parent = gui })
	UI.corner(card, 8)
	UI.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = RED, Size = UDim2.new(0, 3, 1, 0), Parent = card })
	local title = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 7), Size = UDim2.new(1, -24, 0, 16), Font = T.FontBlack, TextSize = 13, TextColor3 = Color3.fromRGB(255, 96, 100), TextXAlignment = Enum.TextXAlignment.Left, Text = "Alarm aktiviert", Parent = card })
	local sub = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 24), Size = UDim2.new(1, -24, 0, 15), Font = T.Font, TextSize = 12, TextColor3 = Color3.fromRGB(226, 228, 234), TextXAlignment = Enum.TextXAlignment.Left, Text = "Die Polizei wurde gerufen", Parent = card })
	local info = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 42), Size = UDim2.new(1, -24, 0, 15), Font = T.FontBold, TextSize = 12, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = card })
	local clock = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		clock += dt
		local r = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		local active
		if r then
			for _, z in ipairs(CollectionService:GetTagged("HeistZone")) do
				local id = z:GetAttribute("HeistId")
				local st = id and folder:FindFirstChild(id)
				if st and st:GetAttribute("Alarm") and z:IsDescendantOf(workspace) then
					local rel = z.CFrame:PointToObjectSpace(r.Position)
					local h = z.Size / 2 + Vector3.new(id == "Bank" and 60 or 16, 12, id == "Bank" and 60 or 16)
					if math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z then
						active = st
						break
					end
				end
			end
		end
		edges.Visible, card.Visible = active ~= nil, active ~= nil
		if not active then
			return
		end
		local pulse = 0.76 + math.sin(clock * 3.5) * 0.08
		local seq = NumberSequence.new({ NumberSequenceKeypoint.new(0, pulse), NumberSequenceKeypoint.new(0.55, 0.95), NumberSequenceKeypoint.new(1, 1) })
		for _, g in ipairs(grads) do
			g.Transparency = seq
		end
		local state = active:GetAttribute("State")
		if (active.Name == "Bank" or active.Name == "Villa") and state == "Fuse" then
			info.Text = string.format("Sprengung in %d s", math.max(0, (active:GetAttribute("FuseAt") or 0) - os.time()))
		elseif active.Name == "Bank" and state == "Drill" then
			info.Text = string.format("Bohrer: noch %d s", math.max(0, (active:GetAttribute("FuseAt") or 0) - os.time()))
		elseif active.Name == "Bank" and state == "Open" and not active:GetAttribute("GateOpen") then
			info.Text = "Gitter aufbrechen  ·  Beute " .. (active:GetAttribute("LootTaken") or 0) .. " / " .. (active:GetAttribute("LootTotal") or 0)
		else
			info.Text = "Beute " .. (active:GetAttribute("LootTaken") or 0) .. " / " .. (active:GetAttribute("LootTotal") or 0)
		end
	end)
end

function C.Start(ctx)
	ctxRef = ctx
	local UI, T = ctx.UI, ctx.UI.Theme
	scr = UI.screen("MiamiCrimeHUD", 7)
	-- Sterne oben rechts unter dem Geld
	starBox = UI.new("CanvasGroup", { Name = "Stars", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 124), Size = UDim2.fromOffset(250, 58), BackgroundTransparency = 1, Visible = false, Parent = scr })
	local row = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28), Parent = starBox })
	local l = UI.list(row, 2, true)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Right
	starLbls = {}
	for i = 1, 5 do
		starLbls[i] = UI.new("TextLabel", { LayoutOrder = i, BackgroundTransparency = 1, Size = UDim2.fromOffset(26, 28), Font = T.FontBlack, TextSize = 24, Text = "★", TextColor3 = DIM, TextStrokeTransparency = 0.35, Parent = row })
	end
	infoLbl = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 14), Font = T.FontBold, TextSize = 11, TextColor3 = Color3.fromRGB(220, 224, 234), TextStrokeTransparency = 0.5, TextXAlignment = Enum.TextXAlignment.Right, Text = "", Parent = starBox })
	pursuitLbl = UI.new("TextLabel", { BackgroundColor3 = T.Danger, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 43), Size = UDim2.fromOffset(86, 15), Font = T.FontBlack, TextSize = 10, TextColor3 = Color3.new(1, 1, 1), Text = "VERFOLGUNG", Visible = false, Parent = starBox })
	UI.corner(pursuitLbl, 4)
	-- Polizei-Meldungen links unter dem oberen Rand
	alertBox = UI.new("Frame", { Name = "PoliceAlerts", Position = UDim2.fromOffset(16, 120), Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = scr })
	UI.list(alertBox, 6)
	renderStars()
	task.spawn(function()
		while true do
			task.wait(1)
			tickInfo()
			-- Blinken der "VERFOLGUNG"-Marke
			if pursuitLbl.Visible then
				pursuitLbl.BackgroundTransparency = pursuitLbl.BackgroundTransparency == 0 and 0.4 or 0
			end
			if #alerts > 0 then
				renderAlerts()
			end
			-- Marker verfallen, wenn keine Aktualisierung mehr kommt (Dienstende)
			if next(markers) and os.clock() - lastMarkers > 8 then
				C.Markers(ctx, {})
			end
		end
	end)
	-- oeffentlicher Status: Alarmlampen
	local folder = ReplicatedStorage:WaitForChild("MiamiCrime", 30)
	if folder then
		local function hook(f)
			local function update()
				setAlarm(f.Name, f:GetAttribute("Alarm") == true)
			end
			f.AttributeChanged:Connect(function(attr)
				if attr == "Alarm" then
					update()
				end
			end)
			update()
		end
		for _, f in ipairs(folder:GetChildren()) do
			hook(f)
		end
		folder.ChildAdded:Connect(hook)
		task.spawn(C.StartHeistHUD, ctx, folder)
	end
	Players.LocalPlayer:GetAttributeChangedSignal("OnDuty"):Connect(function()
		if not isCop() then
			C.Markers(ctx, {})
			renderAlerts()
		end
	end)
	-- eigenen Status beim Start abfragen
	task.delay(3, function()
		local r = ctx.Request("Crime.Status", nil, true)
		if r.ok and r.data then
			C.Wanted(ctx, r.data)
		end
	end)
end

return C
