-- Handy-Apps, die frueher eigene Fenster geoeffnet haben, laufen jetzt komplett im Handy:
-- Karte, Jobs, Karriere, Firmen, Mitarbeiter, Finanzen, Immobilien, Garage (+ Tuning), Polizei- und Fire/EMS-Dienst.
-- Gleiche Server-Aktionen wie die grossen Menues (Tasten V, J, K usw. bleiben unveraendert); der Server prueft alles.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local PA = {}
local ctx, Phone, H

local function UI()
	return ctx.UI
end
local function T()
	return ctx.UI.Theme
end
local function money(n)
	return ctx.Format.money(n or 0)
end

-- Bausteine ---------------------------------------------------------------------------------------------
local function header(title, color, onBack)
	return H.appHeader(title, color, onBack)
end
local function card(parent)
	local c = H.card(parent, 0)
	c.AutomaticSize = Enum.AutomaticSize.Y
	UI().list(c, 4)
	return c
end
local function txt(parent, t, size, color, bold)
	return H.small(parent, t, size or 12, color or T().Text, bold and { Font = T().FontBold } or nil)
end
local function title(parent, t, size, color)
	return H.small(parent, t, size or 15, color or T().Text, { Font = T().FontBlack })
end
local function section(parent, t)
	return H.small(parent, string.upper(t), 11, T().Accent, { Font = T().FontBold })
end
-- Knopfzeile, die bei Platzmangel umbricht (2 Knoepfe pro Zeile)
local function row(parent)
	local f = UI().new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
	local l = UI().list(f, 6, true)
	l.Wraps = true
	return f
end
local function btn(parent, text, style, fn, full)
	local b = UI().button(parent, text, style or "secondary", { Size = full and UDim2.new(1, 0, 0, 32) or UDim2.new(0.5, -3, 0, 32), TextSize = 12, TextWrapped = true })
	b.MouseButton1Click:Connect(fn)
	return b
end
-- zweimal tippen zum Bestaetigen
local function confirmBtn(parent, text, confirmText, style, fn, full)
	local armed = false
	local b
	b = btn(parent, text, style, function()
		if not armed then
			armed = true
			b.Text = confirmText
			task.delay(4, function()
				if b.Parent then
					armed = false
					b.Text = text
				end
			end)
			return
		end
		fn()
	end, full)
	return b
end
-- Reiterleiste
local function tabs(parent, defs, current, onPick)
	local f = UI().new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -4, 0, 30), Parent = parent })
	UI().list(f, 4, true)
	local n = #defs
	for _, d in ipairs(defs) do
		local b = UI().button(f, d[2], d[1] == current and "primary" or "secondary", { Size = UDim2.new(1 / n, -4 * (n - 1) / n, 1, 0), TextSize = 11 })
		b.MouseButton1Click:Connect(function()
			onPick(d[1])
		end)
	end
	return f
end
local function input(parent, placeholder, text)
	return UI().input(parent, placeholder, { Text = text or "", Size = UDim2.new(1, -4, 0, 34), TextSize = 13 })
end
local function nav(x, z, label, y)
	ctx.Controllers.CityMap.Nav.SetTarget(x, z, label, y)
end
local function later(fn)
	task.delay(0.25, fn)
end
local function fmtDuration(s)
	s = math.floor(s or 0)
	return string.format("%d h %02d min", s // 3600, (s % 3600) // 60)
end

-- KARTE ---------------------------------------------------------------------------------------------------
local BASE = 0.25
local mapCache
local function alive(inst)
	return inst ~= nil and pcall(function()
		local _ = inst.Name
		inst.Parent = inst.Parent
	end)
end

local function buildMapCanvas()
	local M = ctx.Controllers.CityMap
	local D, G = ctx.Config.MapData, ctx.Config.MapGeo
	local canvas = UI().new("Frame", { Name = "PhoneMapCanvas", BorderSizePixel = 0 })
	local scale = UI().new("UIScale", { Parent = canvas })
	M.Build(canvas, BASE)
	local route = UI().new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 15, Parent = canvas })
	local poi = UI().new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = canvas })
	local dot = UI().new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Font = T().FontBlack, TextSize = 24, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.2, Text = "▲", ZIndex = 30, Parent = canvas })
	local target = UI().new("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(26, 30), BackgroundTransparency = 1, Font = T().FontBlack, TextSize = 26, TextColor3 = Color3.fromRGB(80, 200, 255), Text = "📍", ZIndex = 29, Visible = false, Parent = canvas })
	local mc = { Canvas = canvas, Scale = scale, Route = route, Dot = dot, Target = target, Pois = {}, Zoom = 1.0, Pan = Vector2.zero, Centered = false }
	for _, p in ipairs(G and G.POI or {}) do
		local cat = D.Category(p[1])
		local pos = M.ToMap(p[3], p[4], BASE)
		local ic = M.Icon(poi, cat, 22, 20)
		ic.Position = UDim2.fromOffset(pos.X, pos.Y)
		local entry = { Name = p[2], Cat = cat, X = p[3], Z = p[4] }
		table.insert(mc.Pois, entry)
		ic.MouseButton1Click:Connect(function()
			if mc.OnPoi then
				mc.OnPoi(entry)
			end
		end)
	end
	local function redraw()
		local Nav = M.Nav
		M.DrawPolyline(route, Nav.Route, BASE, Color3.fromRGB(80, 200, 255), 5, 15)
		target.Visible = Nav.Target ~= nil
		if Nav.Target then
			local p = M.ToMap(Nav.Target.X, Nav.Target.Z, BASE)
			target.Position = UDim2.fromOffset(p.X, p.Y)
		end
		if mc.OnNav then
			mc.OnNav()
		end
	end
	M.Nav.Changed.Event:Connect(redraw)
	redraw()
	return mc
end

local function rootPos()
	local c = Players.LocalPlayer.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return r and r.Position
end

local function openMap()
	local c = header("Karte", Color3.fromRGB(20, 120, 90))
	local page = c.Parent
	if not ctx.Config.MapGeo then
		txt(c, "Kartendaten fehlen.", 13)
		return
	end
	c:Destroy()
	local M = ctx.Controllers.CityMap
	local Nav = M.Nav
	if not mapCache or not alive(mapCache.Canvas) then
		mapCache = buildMapCanvas()
	end
	local mc = mapCache
	local B = ctx.Config.MapData.Bounds
	local VW = 280
	local vp = UI().new("Frame", { Position = UDim2.fromOffset(12, 54), Size = UDim2.new(1, -24, 1, -104), BackgroundColor3 = Color3.fromRGB(16, 38, 58), ClipsDescendants = true, Active = true, Parent = page })
	UI().corner(vp, 12)
	mc.Canvas.Parent = vp
	local function sc()
		return math.max(0.1, vp.AbsoluteSize.X / VW)
	end
	local function vsize()
		return vp.AbsoluteSize / sc()
	end
	local function apply()
		mc.Scale.Scale = mc.Zoom
		local vs = vsize()
		local w, h = (B.X1 - B.X0) * BASE * mc.Zoom, (B.Z1 - B.Z0) * BASE * mc.Zoom
		mc.Pan = Vector2.new(math.clamp(mc.Pan.X, math.min(0, vs.X - w), 0), math.clamp(mc.Pan.Y, math.min(0, vs.Y - h), 0))
		mc.Canvas.Position = UDim2.fromOffset(mc.Pan.X, mc.Pan.Y)
	end
	local function centerOn(x, z)
		local p = M.ToMap(x, z, BASE) * mc.Zoom
		local vs = vsize()
		mc.Pan = Vector2.new(vs.X / 2 - p.X, vs.Y / 2 - p.Y)
		apply()
	end
	local function setZoom(z)
		local old = mc.Zoom
		mc.Zoom = math.clamp(z, 0.35, 5)
		local f = vsize() / 2
		mc.Pan = f - (f - mc.Pan) * (mc.Zoom / old)
		apply()
	end
	-- Info-Karte unten in der Karte
	local info = UI().new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -16, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = T().Panel, Visible = false, ZIndex = 40, Parent = vp })
	UI().corner(info, 10)
	UI().pad(info, 10)
	UI().list(info, 4)
	local function showInfo(name, sub, x, z)
		for _, ch in ipairs(info:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		info.Visible = true
		local p = rootPos()
		local dist = p and (Vector3.new(x, p.Y, z) - p).Magnitude or 0
		H.small(info, name, 14, T().Text, { Font = T().FontBlack, ZIndex = 41 })
		H.small(info, string.format("%s  ·  %s  ·  %d m", sub, ctx.Config.MapData.DistrictAt(x, z), math.floor(dist * 0.28)), 11, T().Muted, { ZIndex = 41 })
		local r = row(info)
		local go = btn(r, "Navigation", "primary", function()
			nav(x, z, name)
			info.Visible = false
		end)
		local cl = btn(r, "Schliessen", "secondary", function()
			info.Visible = false
		end)
		go.ZIndex, cl.ZIndex = 41, 41
	end
	local lastPoi = 0
	mc.OnPoi = function(e)
		lastPoi = os.clock()
		showInfo(e.Name, e.Cat.Name, e.X, e.Z)
	end
	-- Ortsliste (nach Entfernung)
	local list = UI().scroll(vp, { BackgroundTransparency = 0, BackgroundColor3 = T().Panel, Visible = false, ZIndex = 45, ScrollBarThickness = 3 })
	UI().pad(list, 8)
	UI().list(list, 4)
	local function showList()
		for _, ch in ipairs(list:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		local p = rootPos() or Vector3.zero
		local sorted = table.clone(mc.Pois)
		table.sort(sorted, function(a, b)
			return (a.X - p.X) ^ 2 + (a.Z - p.Z) ^ 2 < (b.X - p.X) ^ 2 + (b.Z - p.Z) ^ 2
		end)
		for i = 1, math.min(60, #sorted) do
			local e = sorted[i]
			local d = math.floor(math.sqrt((e.X - p.X) ^ 2 + (e.Z - p.Z) ^ 2) * 0.28)
			local b = UI().button(list, e.Cat.Icon .. "  " .. e.Name .. "   " .. d .. " m", "secondary", { Size = UDim2.new(1, -4, 0, 30), TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 46 })
			b.MouseButton1Click:Connect(function()
				list.Visible = false
				setZoom(2.2)
				centerOn(e.X, e.Z)
				showInfo(e.Name, e.Cat.Name, e.X, e.Z)
			end)
		end
		list.Visible = true
	end
	-- Steuerleiste
	local bar = UI().new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -8), Size = UDim2.new(1, -24, 0, 34), Parent = page })
	UI().list(bar, 4, true)
	local stop
	for _, d in ipairs({ { "−", function()
		setZoom(mc.Zoom / 1.4)
	end }, { "+", function()
		setZoom(mc.Zoom * 1.4)
	end }, { "Ich", function()
		local p = rootPos()
		if p then
			centerOn(p.X, p.Z)
		end
	end }, { "Orte", function()
		if list.Visible then
			list.Visible = false
		else
			showList()
		end
	end }, { "Stop", function()
		Nav.Clear()
	end } }) do
		local b = UI().button(bar, d[1], d[1] == "Stop" and "danger" or "secondary", { Size = UDim2.new(0.2, -4, 1, 0), TextSize = (#d[1] == 1 or d[1] == "−") and 18 or 12 })
		b.MouseButton1Click:Connect(d[2])
		if d[1] == "Stop" then
			stop = b
		end
	end
	mc.OnNav = function()
		if stop and stop.Parent then
			stop.Visible = Nav.Target ~= nil
		end
	end
	mc.OnNav()
	-- Ziehen zum Verschieben, Tippen = eigener Wegpunkt, Mausrad = Zoom
	local dragging, start, panStart, moved = false, nil, nil, false
	local conns = {}
	table.insert(conns, vp.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging, moved = true, false
			start, panStart = Vector2.new(inp.Position.X, inp.Position.Y), mc.Pan
		end
	end))
	table.insert(conns, vp.InputChanged:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseWheel then
			setZoom(mc.Zoom * (inp.Position.Z > 0 and 1.25 or 0.8))
		end
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			local delta = (Vector2.new(inp.Position.X, inp.Position.Y) - start) / sc()
			if delta.Magnitude > 3 then
				moved = true
			end
			mc.Pan = panStart + delta
			apply()
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved and not list.Visible then
				local pos = Vector2.new(inp.Position.X, inp.Position.Y) + GuiService:GetGuiInset()
				task.delay(0.08, function()
					if os.clock() - lastPoi < 0.3 or not vp.Parent then
						return
					end
					-- Tipp auf die Info-Karte nicht als Wegpunkt werten
					if info.Visible then
						local ip, is = info.AbsolutePosition, info.AbsoluteSize
						if pos.X >= ip.X and pos.X <= ip.X + is.X and pos.Y >= ip.Y and pos.Y <= ip.Y + is.Y then
							return
						end
					end
					local l = (pos - vp.AbsolutePosition) / sc() - mc.Pan
					local wx, wz = l.X / (BASE * mc.Zoom) + B.X0, l.Y / (BASE * mc.Zoom) + B.Z0
					showInfo("Markierung", "Eigener Wegpunkt", wx, wz)
				end)
			end
		end
	end))
	table.insert(conns, RunService.RenderStepped:Connect(function()
		local r = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if r then
			local p = M.ToMap(r.Position.X, r.Position.Z, BASE)
			mc.Dot.Position = UDim2.fromOffset(p.X, p.Y)
			local look = workspace.CurrentCamera.CFrame.LookVector
			mc.Dot.Rotation = math.deg(math.atan2(look.X, -look.Z))
		end
	end))
	-- Karte beim Verlassen der App aufheben (nicht neu zeichnen)
	page.Destroying:Connect(function()
		for _, cn in ipairs(conns) do
			cn:Disconnect()
		end
		mc.OnPoi, mc.OnNav = nil, nil
		pcall(function()
			mc.Canvas.Parent = nil
		end)
	end)
	task.defer(function()
		local p = rootPos()
		if p and not mc.Centered then
			mc.Centered = true
			centerOn(p.X, p.Z)
		else
			apply()
		end
	end)
end

-- JOBS / KARRIERE / FIRMEN / MITARBEITER / FINANZEN --------------------------------------------------------
local JOB_COLOR = Color3.fromRGB(150, 105, 50)
local openJobs, openFactions, openInvoice, openCareer

openJobs = function()
	local c = header("Jobs", JOB_COLOR)
	tabs(c, { { "Jobs", "Berufe" }, { "Career", "Karriere" } }, "Jobs", function(id)
		if id == "Career" then
			openCareer()
		end
	end)
	local res = ctx.Request("Work.Info", nil, true)
	if not res.ok then
		txt(c, res.msg or "Nicht verfuegbar", 13)
		return
	end
	local d = res.data
	local job = d.Current ~= "" and ctx.Config.Work.Jobs[d.Current]
	local cur = card(c)
	title(cur, job and (job.Icon .. "  " .. job.Name) or "Kein ziviler Beruf", 16)
	if job then
		txt(cur, job.Company, 11, T().Muted)
	end
	txt(cur, d.OnShift and ("IM DIENST" .. (d.Task and ("  ·  " .. d.Task.Label) or "")) or (job and "Nicht im Dienst - Schicht am Depot beginnen" or "Waehle unten einen Beruf"), 12, d.OnShift and T().Success or T().Muted, true)
	txt(cur, string.format("Stufe %d  ·  Lohnbonus +%d%%", d.Level, math.floor(d.PayBonus * 100)), 11, T().Muted)
	txt(cur, string.format("Diese Stunde %s / %s", money(d.HourEarned), money(d.HourlyCap)), 11, T().Muted)
	local r = row(cur)
	if d.OnShift then
		btn(r, "Schicht beenden", "danger", function()
			ctx.Request("Work.EndShift")
			later(openJobs)
		end)
		btn(r, "Neuer Auftrag", "secondary", function()
			ctx.Request("Work.Skip")
		end)
		if d.Current == "Mechanic" then
			btn(r, "Fahrzeug warten", "secondary", function()
				ctx.Request("Work.Service")
			end)
			btn(r, "Rechnung stellen", "primary", function()
				openInvoice()
			end)
		end
	elseif job then
		btn(r, "Depot markieren", "primary", function()
			ctx.Request("Work.Select", { Job = d.Current })
		end)
		confirmBtn(r, "Beruf aufgeben", "Wirklich?", "secondary", function()
			ctx.Request("Work.Quit")
			later(openJobs)
		end)
	end
	btn(r, "Fraktionen & Rollen", "secondary", function()
		openFactions()
	end, true)
	section(c, "Berufe")
	for _, j in ipairs(d.Jobs) do
		local k = card(c)
		title(k, j.Icon .. "  " .. j.Name, 14, j.Unlocked and T().Text or T().Muted)
		txt(k, j.Company .. "  ·  " .. (j.Unlocked and j.Hourly or ("ab Stufe " .. j.Level)), 11, j.Unlocked and T().Success or T().Warning, true)
		txt(k, j.Desc, 12)
		txt(k, "Voraussetzung: " .. j.Requires .. "  ·  Ort: " .. j.Location, 11, T().Muted)
		txt(k, "Aufgaben: " .. table.concat(j.Tasks, " → ") .. (j.Uniform and "  ·  Arbeitskleidung wird gestellt" or ""), 11, T().Muted)
		txt(k, string.format("Fortschritt: %d Auftraege, %s verdient", j.Done, money(j.Earned)), 11, T().Accent)
		if j.Unlocked and j.Id ~= d.Current then
			btn(k, "Diesen Beruf waehlen", "primary", function()
				ctx.Request("Work.Select", { Job = j.Id })
				later(openJobs)
			end, true)
		end
	end
end

openInvoice = function()
	local c = header("Rechnung stellen", JOB_COLOR, openJobs)
	local me = Players.LocalPlayer
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	section(c, "Kunde in der Naehe abrechnen")
	local amount = input(c, "Betrag in $ (10 - 5000)")
	local reason = input(c, "Leistung (z.B. Reparatur, Wartung)")
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if p ~= me and r and root and (r.Position - root.Position).Magnitude < 20 then
			n += 1
			local k = card(c)
			title(k, (p:GetAttribute("RPName") or "") ~= "" and p:GetAttribute("RPName") or p.Name, 14)
			btn(k, "Rechnung senden", "primary", function()
				ctx.Request("Work.Invoice", { Target = p.UserId, Amount = tonumber(amount.Text), Reason = reason.Text })
			end, true)
		end
	end
	if n == 0 then
		txt(c, "Kein Kunde in der Naehe (20 Studs).", 12, T().Muted)
	end
end

openFactions = function()
	local c = header("Fraktionen & Rollen", JOB_COLOR, openJobs)
	local Factions = ctx.Config.Factions
	local d = ctx.Profile
	if not d then
		return
	end
	local info = ctx.Request("Job.Info", nil, true).data or {}
	local f = Factions[d.Job.Faction]
	local cur = card(c)
	txt(cur, "AKTUELLER BERUF", 11, T().Muted, true)
	title(cur, f.Ranks[d.Job.Rank].Name .. "  -  " .. f.Name, 15, d.Job.Faction ~= "Civilian" and f.Color or T().Text)
	txt(cur, string.format("Gehalt: %s alle %d Min.%s", money(f.Ranks[d.Job.Rank].Salary), (info.PayInterval or 600) // 60, f.DutyRequired and " (nur im Dienst)" or ""), 12, T().Muted)
	if d.Job.Faction ~= "Civilian" then
		local r = row(cur)
		btn(r, d.Job.OnDuty and "Dienst beenden" or "Dienst antreten", d.Job.OnDuty and "secondary" or "primary", function()
			if ctx.Request("Job.SetDuty", { On = not ctx.Profile.Job.OnDuty }).ok then
				later(openFactions)
			end
		end)
		confirmBtn(r, "Fraktion verlassen", "Wirklich?", "danger", function()
			if ctx.Request("Job.Resign").ok then
				later(openFactions)
			end
		end)
	else
		section(c, "Zivile Rolle waehlen")
		local r = row(c)
		for i, rk in ipairs(Factions.Civilian.Ranks) do
			btn(r, rk.Name, i == d.Job.Rank and "primary" or "secondary", function()
				if ctx.Request("Job.SelectCivilian", { Rank = i }).ok then
					later(openFactions)
				end
			end)
		end
	end
	section(c, "Fraktionen")
	for _, id in ipairs(Factions.Order) do
		local fac = Factions[id]
		local k = card(c)
		title(k, fac.Name, 14, fac.Color)
		txt(k, fac.Whitelisted and "Zuweisung durch Leitung" or "frei waehlbar", 11, T().Muted)
		local lines = {}
		for i, rk in ipairs(fac.Ranks) do
			table.insert(lines, string.format("%d. %s - %s", i, rk.Name, money(rk.Salary)))
		end
		txt(k, table.concat(lines, "\n"), 11, T().Text)
	end
	if info.IsAdmin or info.CanManage then
		section(c, info.IsAdmin and "Verwaltung (Admin)" or "Verwaltung (Leitung)")
		local box = card(c)
		local players = ctx.Request("Players.List", nil, true).data or {}
		local sel = { Target = nil, Faction = d.Job.Faction ~= "Civilian" and d.Job.Faction or "Police", Rank = 1 }
		local pIdx, fIdx = 0, table.find(Factions.Order, sel.Faction) or 2
		local pb, fb, rb
		pb = btn(box, "Spieler waehlen >", "secondary", function()
			pIdx = pIdx % math.max(#players, 1) + 1
			sel.Target = players[pIdx] and players[pIdx].UserId
			pb.Text = players[pIdx] and ("Spieler: " .. players[pIdx].Name) or "Spieler waehlen >"
		end, true)
		fb = btn(box, "Fraktion: " .. Factions[sel.Faction].Short, "secondary", function()
			fIdx = fIdx % #Factions.Order + 1
			sel.Faction, sel.Rank = Factions.Order[fIdx], 1
			fb.Text = "Fraktion: " .. Factions[sel.Faction].Short
			rb.Text = "Rang: " .. Factions[sel.Faction].Ranks[1].Name
		end, true)
		rb = btn(box, "Rang: " .. Factions[sel.Faction].Ranks[1].Name, "secondary", function()
			sel.Rank = sel.Rank % #Factions[sel.Faction].Ranks + 1
			rb.Text = "Rang: " .. Factions[sel.Faction].Ranks[sel.Rank].Name
		end, true)
		btn(box, "Zuweisen", "primary", function()
			if not sel.Target then
				UI().toast("Bitte Spieler waehlen", "error")
				return
			end
			if ctx.Request("Job.Set", sel).ok then
				later(openFactions)
			end
		end, true)
		txt(box, "Der Server prueft jede Zuweisung.", 11, T().Muted)
	end
end

openCareer = function()
	local c = header("Jobs", JOB_COLOR)
	tabs(c, { { "Jobs", "Berufe" }, { "Career", "Karriere" } }, "Career", function(id)
		if id == "Jobs" then
			openJobs()
		end
	end)
	local res = ctx.Request("Work.Info", nil, true)
	if not res.ok then
		return
	end
	local d = res.data
	local k = card(c)
	title(k, "Stufe " .. d.Level, 26)
	txt(k, string.format("%d XP  ·  naechste Stufe bei %d XP", d.XP, d.NextXP), 12, T().Muted)
	txt(k, string.format("Lohnbonus +%d%%  ·  gesamt verdient %s", math.floor(d.PayBonus * 100), money(d.Earned)), 12, T().Muted)
	local bg = UI().new("Frame", { BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = T().Bg, Parent = k })
	UI().corner(bg, 4)
	local frac = d.Level >= d.MaxLevel and 1 or (d.XP - d.LevelXP) / math.max(1, d.NextXP - d.LevelXP)
	local fill = UI().new("Frame", { BorderSizePixel = 0, Size = UDim2.fromScale(math.clamp(frac, 0.02, 1), 1), BackgroundColor3 = T().Accent, Parent = bg })
	UI().corner(fill, 4)
	section(c, "Freischaltungen")
	for _, u in ipairs(d.Unlocks) do
		txt(c, (d.Level >= u.Level and "✓  " or "🔒  ") .. "Stufe " .. u.Level .. ": " .. u.Text, 12, d.Level >= u.Level and T().Success or T().Muted, true)
	end
	section(c, "Jobfortschritt")
	for _, j in ipairs(d.Jobs) do
		txt(c, string.format("%s  %s: %d Auftraege  ·  %s", j.Icon, j.Name, j.Done, money(j.Earned)), 12)
	end
	txt(c, "XP gibt es fuer Auftraege, Lieferungen, Dienstleistungen, Arbeit in Unternehmen und Unternehmensfuehrung.", 11, T().Muted)
end

local BIZ_COLOR = Color3.fromRGB(110, 70, 180)
local bizSel
local openBusiness, openEmployees
local function openBusinessDetail(id)
	bizSel = id
	local res = ctx.Request("Business.List", nil, true)
	if not res.ok then
		return
	end
	local d = res.data
	local b
	for _, x in ipairs(d.Businesses) do
		if x.Id == id then
			b = x
		end
	end
	local c = header(b and b.Name or "Unternehmen", BIZ_COLOR, function()
		bizSel = nil
		openBusiness()
	end)
	if not b then
		return
	end
	local function again()
		later(function()
			openBusinessDetail(id)
		end)
	end
	local k = card(c)
	txt(k, b.TypeName, 11, T().Accent, true)
	title(k, b.Name, 17)
	txt(k, string.format("Status: %s  ·  Inhaber: %s", b.Status, b.Owned and b.Owner or "-"), 11, T().Muted)
	txt(k, string.format("Mitarbeiter: %d  ·  %s", b.Employees, b.Hours), 11, T().Muted)
	txt(k, string.format("Kaufpreis %s  ·  Wert %s", money(b.Price), money(b.Value)), 12)
	txt(k, "Betriebskosten " .. money(b.Upkeep) .. " / Tag", 12)
	local r = row(k)
	btn(r, "Route", "secondary", function()
		nav(b.X, b.Z, b.Name, b.Y)
	end)
	if not b.Owned then
		confirmBtn(r, "Kaufen " .. money(b.Price), "Sicher kaufen?", "primary", function()
			if ctx.Request("Business.Buy", { Id = b.Id, TxId = ctx.TxId() }).ok then
				again()
			end
		end)
	elseif b.Role == 0 and not d.Employer then
		btn(r, "Bewerben", "primary", function()
			ctx.Request("Business.Apply", { Id = b.Id })
		end)
	end
	if b.Role > 0 then
		local on = d.OnDuty == b.Id
		btn(r, on and "Ausstempeln" or "Einstempeln", on and "danger" or "primary", function()
			ctx.Request("Business.Clock", { Id = b.Id, On = not on })
			again()
		end)
	end
	if b.Account ~= nil then
		section(c, "Finanzen")
		local f = card(c)
		title(f, money(b.Account), 20, b.Account >= 0 and T().Success or T().Danger)
		txt(f, string.format("Einnahmen %s  ·  Ausgaben %s", money(b.Revenue), money(b.Expenses)), 11, T().Muted)
		if b.Role >= 5 then
			local amt = input(f, "Betrag in $")
			local r2 = row(f)
			btn(r2, "Einzahlen", "secondary", function()
				ctx.Request("Business.Deposit", { Id = b.Id, Amount = tonumber(amt.Text), TxId = ctx.TxId() })
				again()
			end)
			if b.Role >= 6 then
				btn(r2, "Auszahlen", "secondary", function()
					ctx.Request("Business.Withdraw", { Id = b.Id, Amount = tonumber(amt.Text), TxId = ctx.TxId() })
					again()
				end)
			end
			section(c, "Betrieb")
			local r3 = row(c)
			btn(r3, b.Open and "Geoeffnet" or "Geschlossen", b.Open and "primary" or "danger", function()
				ctx.Request("Business.Settings", { Id = b.Id, Open = not b.Open })
				again()
			end, true)
			btn(r3, "Oeffnet " .. b.OpenHour .. ":00 +1", "secondary", function()
				ctx.Request("Business.Settings", { Id = b.Id, OpenHour = (b.OpenHour + 1) % 24 })
				again()
			end)
			btn(r3, "Schliesst " .. b.CloseHour .. ":00 +1", "secondary", function()
				ctx.Request("Business.Settings", { Id = b.Id, CloseHour = (b.CloseHour + 1) % 24 })
				again()
			end)
			if b.Prices then
				txt(c, string.format("Preise x%.2f", b.PriceFactor), 12)
				local r4 = row(c)
				for _, dlt in ipairs({ -0.05, 0.05 }) do
					btn(r4, dlt > 0 and "+5%" or "-5%", "secondary", function()
						ctx.Request("Business.Settings", { Id = b.Id, PriceFactor = b.PriceFactor + dlt })
						again()
					end)
				end
			end
			if b.EntryFeeSupported then
				txt(c, "Eintritt " .. money(b.EntryFee), 12)
				local r5 = row(c)
				for _, dlt in ipairs({ -10, 10 }) do
					btn(r5, (dlt > 0 and "+" or "") .. dlt, "secondary", function()
						ctx.Request("Business.Settings", { Id = b.Id, EntryFee = math.max(0, b.EntryFee + dlt) })
						again()
					end)
				end
			end
		end
		if b.Log and #b.Log > 0 then
			section(c, "Buchungen")
			for i = 1, math.min(8, #b.Log) do
				local l = b.Log[i]
				txt(c, string.format("%s  %s  %s", os.date("%d.%m %H:%M", l.T), l.X, l.A ~= 0 and money(l.A) or ""), 11, l.A < 0 and T().Danger or T().Muted)
			end
		end
		if b.Role >= 6 then
			confirmBtn(c, "Unternehmen verkaufen", "Wirklich verkaufen?", "danger", function()
				ctx.Request("Business.Sell", { Id = b.Id })
				later(openBusiness)
			end, true)
		end
	end
end

openBusiness = function()
	if bizSel then
		return openBusinessDetail(bizSel)
	end
	local c = header("Firmen", BIZ_COLOR)
	tabs(c, { { "List", "Unternehmen" }, { "Staff", "Mitarbeiter" } }, "List", function(id)
		if id == "Staff" then
			openEmployees()
		end
	end)
	local res = ctx.Request("Business.List", nil, true)
	if not res.ok then
		txt(c, res.msg or "Nicht verfuegbar", 13)
		return
	end
	for _, b in ipairs(res.data.Businesses) do
		local k = UI().new("TextButton", { AutoButtonColor = true, Text = "", Size = UDim2.new(1, -4, 0, 52), BackgroundColor3 = T().Panel2, Parent = c })
		UI().corner(k, 12)
		UI().new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 18), Font = T().FontBold, TextSize = 13, TextColor3 = T().Text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = b.Name, Parent = k })
		UI().new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 27), Size = UDim2.new(1, -20, 0, 16), Font = T().Font, TextSize = 11, TextColor3 = b.Role > 0 and T().Accent or (b.Owned and T().Muted or T().Success), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = b.Role >= 6 and "Dein Unternehmen" or (b.Role > 0 and "Arbeitgeber") or (b.Owned and (b.TypeName .. " · " .. b.Status)) or (b.TypeName .. " · zu verkaufen " .. money(b.Price)), Parent = k })
		k.MouseButton1Click:Connect(function()
			openBusinessDetail(b.Id)
		end)
	end
end

openEmployees = function()
	local c = header("Firmen", BIZ_COLOR)
	tabs(c, { { "List", "Unternehmen" }, { "Staff", "Mitarbeiter" } }, "Staff", function(id)
		if id == "List" then
			bizSel = nil
			openBusiness()
		end
	end)
	local res = ctx.Request("Business.List", nil, true)
	if not res.ok then
		return
	end
	local d = res.data
	local function again()
		later(openEmployees)
	end
	section(c, "Meine Anstellung")
	if d.Employer then
		local k = card(c)
		title(k, d.EmployerName, 14)
		txt(k, d.Positions[d.Position].Name, 12, T().Muted)
		local r = row(k)
		local on = d.OnDuty == d.Employer
		btn(r, on and "Ausstempeln" or "Einstempeln", on and "danger" or "primary", function()
			ctx.Request("Business.Clock", { Id = d.Employer, On = not on })
			again()
		end)
		confirmBtn(r, "Kuendigen", "Wirklich?", "secondary", function()
			ctx.Request("Business.Resign")
			again()
		end)
	else
		txt(c, "Keine Anstellung. Bewerben: Reiter Unternehmen → Unternehmen waehlen → Bewerben.", 12, T().Muted)
	end
	for _, b in ipairs(d.Businesses) do
		if b.Role >= d.Rights.Hire then
			local info = ctx.Request("Business.Info", { Id = b.Id }, true)
			local x = info.ok and info.data
			if x then
				section(c, x.Name .. "  ·  Personal")
				for _, e in ipairs(x.Staff or {}) do
					local k = card(c)
					title(k, e.Name, 13)
					txt(k, e.PositionName .. "  ·  " .. money(e.Salary) .. " / 10 Min", 11, T().Muted)
					txt(k, (e.OnDuty and "im Dienst" or (e.Online and "online" or "offline")) .. "  ·  seit " .. os.date("%d.%m.%Y", e.Hired), 11, e.OnDuty and T().Success or T().Muted)
					if b.Role >= d.Rights.Promote then
						local r = row(k)
						if e.Position < #d.Positions and e.Position + 1 < b.Role then
							btn(r, "Befoerdern", "primary", function()
								ctx.Request("Business.Staff", { Id = b.Id, Do = "Promote", Target = e.UserId, Position = e.Position + 1 })
								again()
							end)
						end
						if e.Position > 1 then
							btn(r, "Zurueckstufen", "secondary", function()
								ctx.Request("Business.Staff", { Id = b.Id, Do = "Promote", Target = e.UserId, Position = e.Position - 1 })
								again()
							end)
						end
						for _, dlt in ipairs({ -20, 20 }) do
							btn(r, "Gehalt " .. (dlt > 0 and "+" or "") .. dlt, "secondary", function()
								ctx.Request("Business.Staff", { Id = b.Id, Do = "Salary", Target = e.UserId, Salary = math.max(0, e.Salary + dlt) })
								again()
							end)
						end
						confirmBtn(r, "Entlassen", "Wirklich?", "danger", function()
							ctx.Request("Business.Staff", { Id = b.Id, Do = "Fire", Target = e.UserId })
							again()
						end)
					end
				end
				if #(x.Staff or {}) == 0 then
					txt(c, "Noch keine Mitarbeiter.", 12, T().Muted)
				end
				if x.Applications and #x.Applications > 0 then
					section(c, "Bewerbungen")
					for _, a in ipairs(x.Applications) do
						local k = card(c)
						title(k, string.format("%s (Stufe %d)", a.Name, a.Level or 1), 13)
						local r = row(k)
						btn(r, "Als Praktikant", "secondary", function()
							ctx.Request("Business.Staff", { Id = b.Id, Do = "Hire", Target = a.UserId, Position = 1 })
							again()
						end)
						btn(r, "Als Mitarbeiter", "primary", function()
							ctx.Request("Business.Staff", { Id = b.Id, Do = "Hire", Target = a.UserId, Position = 2 })
							again()
						end)
						btn(r, "Ablehnen", "danger", function()
							ctx.Request("Business.Staff", { Id = b.Id, Do = "Reject", Target = a.UserId })
							again()
						end, true)
					end
				end
			end
		end
	end
	section(c, "Positionen")
	for i, p in ipairs(d.Positions) do
		txt(c, string.format("%d. %s - bis %s / 10 Min%s", i, p.Name, money(p.MaxSalary), p.MinLevel and (" (ab Stufe " .. p.MinLevel .. ")") or ""), 11, T().Muted)
	end
end

local function openFinances()
	local c = header("Finanzen", Color3.fromRGB(26, 120, 80))
	local p = ctx.Profile
	if not p then
		return
	end
	local info = ctx.Request("Work.Info", nil, true)
	local k = card(c)
	txt(k, "BARGELD", 11, T().Muted, true)
	title(k, money(p.Money.Cash), 18, T().Success)
	txt(k, "BANKKONTO", 11, T().Muted, true)
	title(k, money(p.Money.Bank), 18, T().Accent)
	txt(k, "Verdienst durch Arbeit: " .. money(info.ok and info.data.Earned or 0), 12)
	section(c, "Laufende Kosten")
	for _, prop in ipairs(p.Properties.Owned or {}) do
		local tier = ctx.Config.Properties.Tiers[prop.Tier]
		txt(c, string.format("🏠 %s (%s): %s", prop.Number, prop.Mode == "Rent" and "Miete" or "Eigentum", prop.Mode == "Rent" and (money(tier and tier.Rent or 0) .. " / Woche") or "keine Miete"), 12)
	end
	txt(c, string.format("🚗 %d Fahrzeug(e) - Kosten: Tanken, Tuning, Abschleppen", #(p.Vehicles.Owned or {})), 12)
	local biz = ctx.Request("Business.List", nil, true)
	if biz.ok then
		for _, b in ipairs(biz.data.Businesses) do
			if b.Role >= 6 then
				txt(c, string.format("🏢 %s: Konto %s · %s / Tag", b.Name, money(b.Account), money(b.Upkeep)), 12)
			end
		end
	end
	section(c, "Preisuebersicht")
	for _, h in ipairs(ctx.Config.Work.CostHints) do
		txt(c, h[1] .. ": " .. h[2], 11, T().Muted)
	end
	section(c, "Letzte Kontobewegungen")
	for i = 1, math.min(15, #p.Money.History) do
		local h = p.Money.History[i]
		txt(c, string.format("%s  %s  %s%s", os.date("%d.%m %H:%M", h.T), h.K .. (h.N ~= "" and (" · " .. h.N) or ""), h.A >= 0 and "+" or "", money(h.A)), 11, h.A >= 0 and T().Success or T().Danger)
	end
end

-- IMMOBILIEN ----------------------------------------------------------------------------------------------
local estate = {}
local function rentText(p)
	if p.Mode ~= "Rent" then
		return "Eigentum"
	end
	local days = math.max(0, math.floor((p.RentUntil - os.time()) / 86400))
	return string.format("Miete %s / Woche  ·  noch %d Tage", money(p.Rent), days)
end
local function openEstate()
	local c = header("Immobilien", Color3.fromRGB(60, 130, 60))
	local res = ctx.Request("Property.Manage", nil, true)
	if not res.ok then
		txt(c, res.msg or "Nicht verfuegbar", 13)
		return
	end
	local d = res.data
	local function again()
		later(openEstate)
	end
	if #d.Props == 0 then
		txt(c, "Du besitzt noch keine Wohnung. Apartmenthaeuser: Sawgrass Gardens, Brickell Heights (Midtown), Ocean Drive Residences (Coral Key), Bayfront One (Downtown) - siehe Karte.", 12, T().Muted)
		return
	end
	local sel = estate.Target
	section(c, "Spieler waehlen (Schluessel / Einladung)")
	if #d.Online == 0 then
		txt(c, "Keine anderen Spieler online", 12, T().Muted)
	end
	local pr = row(c)
	for _, pl in ipairs(d.Online) do
		btn(pr, pl.Name, pl.UserId == sel and "primary" or "secondary", function()
			estate.Target = pl.UserId
			openEstate()
		end)
	end
	for _, p in ipairs(d.Props) do
		section(c, p.BuildingName .. "  ·  " .. p.Number)
		local k = card(c)
		title(k, p.TierName, 14)
		txt(k, rentText(p), 11, T().Muted)
		txt(k, "Moebel " .. p.Furniture .. "  ·  Schluessel " .. #p.Keys, 11, T().Muted)
		local r = row(k)
		btn(r, p.Locked and "🔒 Abgeschlossen" or "🔓 Offen", "secondary", function()
			ctx.Request("Property.SetLock", { Prop = p.Id, Locked = not p.Locked })
			again()
		end)
		btn(r, estate.Shop and "Moebel ausblenden" or "Moebel kaufen", "secondary", function()
			estate.Shop = not estate.Shop
			openEstate()
		end)
		if sel then
			btn(r, "Einladen", "primary", function()
				ctx.Request("Property.Invite", { Prop = p.Id, Target = sel })
			end)
			btn(r, "Schluessel geben", "secondary", function()
				ctx.Request("Property.GiveKey", { Prop = p.Id, Target = sel })
				again()
			end)
		end
		for _, key in ipairs(p.Keys) do
			local kc = card(c)
			title(kc, "🔑 " .. key.Name, 13)
			btn(kc, "Schluessel entziehen", "danger", function()
				ctx.Request("Property.RevokeKey", { Prop = p.Id, Target = key.UserId })
				again()
			end, true)
		end
		if d.InsideProp == p.Id or estate.Shop then
			section(c, "Einrichtung")
			local cat = ctx.Request("Property.FurnitureCatalog", nil, true)
			for _, f in ipairs(cat.ok and cat.data or {}) do
				local have = p.Storage[f.Id] or 0
				local fc = card(c)
				title(fc, f.Name, 13)
				txt(fc, (have > 0 and ("Im Lager: " .. have .. "  ·  ") or "") .. money(f.Price), 11, T().Muted)
				local r2 = row(fc)
				btn(r2, "Kaufen", "secondary", function()
					ctx.Request("Property.Furniture", { Do = "Buy", Prop = p.Id, Item = f.Id, TxId = ctx.TxId() })
					again()
				end)
				if have > 0 and d.InsideProp == p.Id then
					btn(r2, "Platzieren", "primary", function()
						ctx.Request("Property.Furniture", { Do = "Place", Item = f.Id })
						again()
					end)
				end
			end
			if d.InsideProp == p.Id and #d.Placed > 0 then
				section(c, "Platzierte Moebel (vor dir neu platzieren)")
				for _, f in ipairs(d.Placed) do
					local fc = card(c)
					title(fc, f.Name .. "  #" .. f.Index, 13)
					local r3 = row(fc)
					btn(r3, "Hierher", "secondary", function()
						ctx.Request("Property.Furniture", { Do = "Move", Index = f.Index })
					end)
					btn(r3, "Drehen", "secondary", function()
						ctx.Request("Property.Furniture", { Do = "Rotate", Index = f.Index })
					end)
					btn(r3, "Einlagern", "danger", function()
						ctx.Request("Property.Furniture", { Do = "Store", Index = f.Index })
						again()
					end, true)
				end
			end
		end
	end
end

-- GARAGE + TUNING -----------------------------------------------------------------------------------------
local garage = { Tab = "Garage" }
local GARAGE_COLOR = Color3.fromRGB(190, 70, 40)
local function openGarage()
	local c = header("Garage", GARAGE_COLOR)
	local function again()
		later(openGarage)
	end
	tabs(c, { { "Garage", "Fahrzeuge" }, { "Tuning", "Tuning" } }, garage.Tab, function(id)
		garage.Tab = id
		openGarage()
	end)
	local owned = ctx.Request("Vehicle.Owned", nil, true)
	if not owned.ok or #owned.data == 0 then
		txt(c, "Keine Fahrzeuge. Autohaeuser: Sawgrass Motors (Sawgrass Park) und Bayfront Prestige (Downtown).", 12, T().Muted)
		return
	end
	if garage.Tab == "Garage" then
		for _, v in ipairs(owned.data) do
			local k = card(c)
			local col = v.Color or { 120, 120, 120 }
			title(k, v.Name, 15)
			local sw = UI().new("Frame", { Size = UDim2.new(1, 0, 0, 4), BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(col[1], col[2], col[3]), Parent = k })
			UI().corner(sw, 2)
			local status = v.Out and (v.Driving and "UNTERWEGS" or "AUSGEPARKT") or "IN DER GARAGE"
			txt(k, "Kennzeichen " .. v.Plate .. "  ·  " .. status .. "  ·  ⛽ " .. tostring(v.Fuel or 100) .. "%", 11, v.Out and T().Warning or T().Success, true)
			txt(k, string.format("%s  ·  Wiederverkauf %s", v.Class or v.Type or "-", money(v.SellValue or 0)), 11, T().Muted)
			if v.Out and v.X then
				txt(k, "Standort: " .. ctx.Config.MapData.DistrictAt(v.X, v.Z), 11, T().Accent)
			end
			local r = row(k)
			if v.Out then
				btn(r, "Orten", "secondary", function()
					if v.X then
						nav(v.X, v.Z, v.Plate)
					else
						ctx.Request("Vehicle.Locate", { Id = v.Id })
					end
				end)
				btn(r, "Einparken", "secondary", function()
					ctx.Request("Vehicle.ParkOwned", { Id = v.Id })
					again()
				end)
				confirmBtn(r, "Abschleppen", "Kostet Geld - sicher?", "danger", function()
					ctx.Request("Vehicle.Recall", { Id = v.Id, TxId = ctx.TxId() })
					again()
				end)
			else
				btn(r, "Ausparken", "primary", function()
					local res = ctx.Request("Vehicle.SpawnOwned", { Id = v.Id })
					if res.ok and res.data then
						nav(res.data.X, res.data.Z, res.data.Label, res.data.Y)
						again()
					end
				end)
				confirmBtn(r, "Verkaufen", "Fuer " .. money(v.SellValue or 0) .. "?", "secondary", function()
					ctx.Request("Vehicle.Sell", { Id = v.Id })
					again()
				end)
			end
			btn(r, "Tuning", "secondary", function()
				garage.Tab, garage.TuneId = "Tuning", v.Id
				openGarage()
			end)
		end
		txt(c, "Ausparken nur mit freiem Parkplatz in der Naehe.", 11, T().Muted)
		return
	end
	-- Tuning
	local info = ctx.Request("Vehicle.TuningInfo", nil, true)
	if not info.ok then
		txt(c, info.msg or "Tuning nicht verfuegbar", 12, T().Muted)
		return
	end
	local veh
	for _, v in ipairs(owned.data) do
		if v.Id == garage.TuneId then
			veh = v
		end
	end
	veh = veh or owned.data[1]
	garage.TuneId = veh.Id
	local vr = row(c)
	for _, v in ipairs(owned.data) do
		btn(vr, v.Name .. "\n" .. v.Plate, v.Id == veh.Id and "primary" or "secondary", function()
			garage.TuneId = v.Id
			openGarage()
		end).Size = UDim2.new(0.5, -3, 0, 40)
	end
	if not info.data.AtShop then
		txt(c, "Umbauten nur in der Werkstatt (Miami Auto Repair) oder im Autohaus - hier nur Vorschau.", 11, T().Warning)
	end
	section(c, "Lackierung  ·  " .. money(info.data.PaintPrice))
	local sw = UI().new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = c })
	UI().new("UIGridLayout", { CellSize = UDim2.fromOffset(26, 26), CellPadding = UDim2.fromOffset(6, 6), Parent = sw })
	for i, p in ipairs(info.data.Paints) do
		local b = UI().new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(p.R, p.G, p.B), Parent = sw })
		UI().corner(b, 13)
		UI().stroke(b, Color3.new(1, 1, 1), 1, 0.6)
		b.MouseButton1Click:Connect(function()
			if ctx.Request("Vehicle.Tune", { Id = veh.Id, Paint = i, TxId = ctx.TxId() }).ok then
				again()
			end
		end)
	end
	for _, cat in ipairs(info.data.Categories) do
		section(c, cat.Title)
		local r = row(c)
		local current = (veh.Tuning and veh.Tuning[cat.Id]) or 1
		for oi, o in ipairs(cat.Options) do
			btn(r, o.Name .. (o.Price > 0 and ("  " .. money(o.Price)) or ""), oi == current and "primary" or "secondary", function()
				if oi ~= current and ctx.Request("Vehicle.Tune", { Id = veh.Id, Category = cat.Id, Option = oi, TxId = ctx.TxId() }).ok then
					again()
				end
			end)
		end
	end
end

-- POLIZEI / FIRE / EMS (Dienst-Dashboard im Handy) --------------------------------------------------------
local factionTab = {}
local function factionApp(kind)
	local isPolice = kind == "Police"
	local function render()
		local res = ctx.Request(kind .. ".Dashboard", nil, true)
		if not res.ok then
			local c = header(isPolice and "Polizei" or "Fire / EMS", Color3.fromRGB(60, 60, 70))
			txt(c, res.msg or "Kein Zugriff", 13)
			return
		end
		local d = res.data
		local f = isPolice and "Police" or d.Faction
		local Factions = ctx.Config.Factions
		local headCol = isPolice and Color3.fromRGB(26, 50, 110) or (f == "Fire" and Color3.fromRGB(150, 40, 30) or Color3.fromRGB(24, 70, 120))
		local c = header(isPolice and "Miami State Police" or d.FactionName, headCol)
		local tab = factionTab[kind] or "Duty"
		local function again()
			later(render)
		end
		local k = card(c)
		title(k, d.RankName .. "  |  " .. d.Callsign, 14)
		txt(k, "Dienstnummer #" .. d.Badge, 11, T().Muted)
		txt(k, d.OnDuty and ("IM DIENST  " .. d.Status) or "AUSSER DIENST", 12, d.OnDuty and T().Success or T().Muted, true)
		local defs = { { "Duty", "Dienst" } }
		if not isPolice then
			table.insert(defs, { "Calls", "Einsaetze" })
		end
		table.insert(defs, { "Ranks", "Raenge" })
		table.insert(defs, { "Staff", "Personal" })
		if isPolice and table.find(d.Permissions or {}, "Police.Supervisor") then
			table.insert(defs, { "Log", "Log" })
		end
		tabs(c, defs, tab, function(id)
			factionTab[kind] = id
			render()
		end)
		if tab == "Duty" then
			local s = card(c)
			local onDuty = 0
			for _, o in ipairs(d.Roster) do
				if o.OnDuty then
					onDuty += 1
				end
			end
			txt(s, "Dienstzeit gesamt: " .. fmtDuration(d.DutySeconds), 12)
			txt(s, "Aktuelle Schicht: " .. (d.OnDuty and fmtDuration(d.CurrentShift) or "-"), 12)
			if isPolice then
				txt(s, "Festnahmen: " .. tostring(d.Arrests) .. "  ·  Strafzettel: " .. tostring(d.Citations), 12)
			else
				txt(s, d.StatALabel .. ": " .. tostring(d.StatA) .. "  ·  " .. d.StatBLabel .. ": " .. tostring(d.StatB), 12)
			end
			txt(s, "Gehalt: " .. money(Factions[f].Ranks[d.Rank].Salary) .. " / 10 Min.", 12, T().Success)
			txt(s, "Im Dienst: " .. onDuty, 12)
			btn(c, d.OnDuty and "Dienst beenden" or "Dienst antreten", d.OnDuty and "danger" or "primary", function()
				if ctx.Request("Job.SetDuty", { On = not d.OnDuty }).ok then
					again()
				end
			end, true).Size = UDim2.new(1, -4, 0, 36)
			if not d.AtStation and not d.OnDuty then
				txt(c, "Dienstantritt nur am Dienst-Terminal der Wache.", 11, T().Warning)
			end
			local cs = input(c, "Rufzeichen", d.Callsign)
			btn(c, "Rufzeichen speichern", "secondary", function()
				if ctx.Request(kind .. ".SetCallsign", { Callsign = cs.Text }).ok then
					again()
				end
			end, true).Size = UDim2.new(1, -4, 0, 32)
			section(c, "Einheitenstatus")
			local r = row(c)
			for _, st in ipairs(ctx.Config.Police.Statuses) do
				btn(r, st.Id .. "  " .. st.Name, d.Status == st.Id and "primary" or "secondary", function()
					if ctx.Request(kind .. ".SetStatus", { Status = st.Id }).ok then
						again()
					end
				end)
			end
			txt(c, isPolice and "Tasten: B Funk  ·  M MDT  ·  X Massnahmen  ·  N Notruf" or "Tasten: B Funk  ·  X Massnahmen am Patienten  ·  N Notruf", 11, T().Muted)
		elseif tab == "Calls" then
			if not d.OnDuty then
				txt(c, "Einsaetze sind nur im Dienst sichtbar.", 12, T().Muted)
				return
			end
			local r = ctx.Request("Dispatch.List", nil, true)
			local data = r.data or { Calls = {} }
			if #data.Calls == 0 then
				txt(c, "Keine offenen Einsaetze.", 12, T().Muted)
			end
			for _, call in ipairs(data.Calls) do
				local ck = card(c)
				title(ck, string.format("#%d  %s", call.Id, call.Name), 13, ctx.Config.Police.PriorityColors[call.Priority])
				txt(ck, ctx.Config.Police.PriorityNames[call.Priority] .. "  ·  " .. call.District, 11, T().Muted)
				txt(ck, call.Desc, 12)
				txt(ck, "Dienste: " .. table.concat(call.Services, "/") .. "  ·  Melder: " .. call.Caller, 11, T().Muted)
				txt(ck, "Status: " .. call.Status .. "  ·  Einheiten: " .. (#call.Units > 0 and table.concat(call.Units, ", ") or "-"), 11, T().Accent)
				local br = row(ck)
				for _, b in ipairs({ { "Uebernehmen", "Dispatch.Attach", "primary" }, { "Vor Ort", "Dispatch.OnScene", "secondary" }, { "Abschliessen", "Dispatch.Close", "secondary" } }) do
					btn(br, b[1], b[3], function()
						if ctx.Request(b[2], { Id = call.Id }).ok then
							again()
						end
					end)
				end
				for _, svc in ipairs({ { "Police", "+ Polizei" }, { "Fire", "+ Feuerwehr" }, { "EMS", "+ Rettung" } }) do
					if not table.find(call.Services, svc[1]) then
						btn(br, svc[2], "secondary", function()
							if ctx.Request("Dispatch.Forward", { Id = call.Id, Service = svc[1] }).ok then
								again()
							end
						end)
					end
				end
			end
		elseif tab == "Ranks" then
			for i, rk in ipairs(Factions[f].Ranks) do
				local rkc = card(c)
				title(rkc, i .. ". " .. rk.Name, 13, i == d.Rank and T().Accent or T().Text)
				txt(rkc, money(rk.Salary) .. " / 10 Min.", 11, T().Success)
			end
		elseif tab == "Staff" then
			for _, o in ipairs(d.Roster) do
				local ok_ = card(c)
				title(ok_, o.Name .. "  (" .. o.Callsign .. ")", 13)
				txt(ok_, o.RankName .. "  ·  " .. (o.OnDuty and o.Status or "10-7"), 11, o.OnDuty and T().Success or T().Muted)
				if d.CanManage or d.CanFire then
					local r = row(ok_)
					if d.CanManage then
						for _, delta in ipairs({ 1, -1 }) do
							btn(r, delta > 0 and "Befoerdern" or "Zurueckstufen", "secondary", function()
								if ctx.Request(isPolice and "Police.SetRank" or "Faction.SetRank", { Target = o.UserId, Rank = o.Rank + delta }).ok then
									again()
								end
							end)
						end
					end
					if d.CanFire then
						confirmBtn(r, "Entlassen", "Wirklich?", "danger", function()
							if ctx.Request(isPolice and "Police.Dismiss" or "Faction.Dismiss", { Target = o.UserId }).ok then
								again()
							end
						end, true)
					end
				end
			end
			if d.CanHire then
				section(c, "Einstellen")
				local players = ctx.Request("Players.List", nil, true).data or {}
				local cand = {}
				for _, p in ipairs(players) do
					if p.Faction ~= f then
						table.insert(cand, p)
					end
				end
				local idx = 0
				local pick
				pick = btn(c, #cand > 0 and "Bewerber waehlen >" or "Keine Bewerber online", "secondary", function()
					if #cand == 0 then
						return
					end
					idx = idx % #cand + 1
					pick.Text = "Bewerber: " .. cand[idx].Name
				end, true)
				pick.Size = UDim2.new(1, -4, 0, 32)
				btn(c, "Als " .. Factions[f].Ranks[1].Name .. " einstellen", "primary", function()
					local cnd = cand[idx]
					if cnd and ctx.Request(isPolice and "Police.SetRank" or "Faction.SetRank", { Target = cnd.UserId, Rank = 1 }).ok then
						again()
					end
				end, true).Size = UDim2.new(1, -4, 0, 32)
			end
		elseif tab == "Log" then
			local r = ctx.Request("Police.Log", nil, true)
			if not r.ok then
				txt(c, r.msg or "Kein Zugriff", 12, T().Muted)
				return
			end
			for _, e in ipairs(r.data) do
				txt(c, string.format("%s  %s  %s -> %s  %s", ctx.Format.time(e.T), e.Kind, e.Actor, e.Target, e.Details), 11, T().Muted)
			end
		end
	end
	return render
end

-- Eine Dienst-App fuer Polizei / Feuerwehr / Rettungsdienst (nur fuer Fraktionsmitglieder sichtbar)
local renderPolice, renderRescue = factionApp("Police"), factionApp("Rescue")
local function myFaction()
	return Players.LocalPlayer:GetAttribute("Faction") or (ctx.Profile and ctx.Profile.Job and ctx.Profile.Job.Faction)
end
local function openDuty()
	local fac = myFaction()
	if fac == "Police" then
		renderPolice()
	elseif fac == "Fire" or fac == "EMS" then
		renderRescue()
	else
		local c = header("Dienst")
		txt(c, "Nur fuer Polizei, Feuerwehr und Rettungsdienst.", 13)
	end
end

-- KONTAKTE (Kontakte + Spieler online in einer App) --------------------------------------------------------
local function openContacts()
	local c = header("Kontakte", Color3.fromRGB(30, 130, 170))
	local function again()
		later(openContacts)
	end
	local list = (ctx.Profile and ctx.Profile.Phone or {}).Contacts or {}
	local saved = {}
	section(c, "Meine Kontakte")
	if #list == 0 then
		txt(c, "Noch keine Kontakte. Fuege unten Spieler mit + hinzu.", 12, T().Muted)
	end
	for _, ct in ipairs(list) do
		saved[ct.UserId] = true
		local online = Players:GetPlayerByUserId(ct.UserId) ~= nil
		local k = card(c)
		title(k, ct.Name, 14)
		txt(k, online and "● online" or "○ offline", 11, online and T().Success or T().Muted, true)
		local r = row(k)
		btn(r, "Nachricht", "primary", function()
			local pc = ctx.Controllers.PhoneComms
			if pc and pc.OpenChat then
				pc.OpenChat(ct.UserId)
			end
		end)
		confirmBtn(r, "Entfernen", "Wirklich?", "danger", function()
			if ctx.Request("Phone.RemoveContact", { UserId = ct.UserId }).ok then
				again()
			end
		end)
	end
	local r = ctx.Request("Phone.Server", nil, true)
	if r.ok then
		local d = r.data
		section(c, string.format("Spieler online  ·  %d / %d", #d.Players, d.MaxPlayers))
		for _, p in ipairs(d.Players) do
			if not p.Self then
				local k = card(c)
				title(k, p.Name, 13)
				txt(k, p.Rank .. " - " .. p.Faction .. (p.OnDuty and " (im Dienst)" or ""), 11, T().Muted)
				if not saved[p.UserId] then
					btn(k, "+ Als Kontakt speichern", "secondary", function()
						if ctx.Request("Phone.AddContact", { UserId = p.UserId }).ok then
							again()
						end
					end, true)
				end
			end
		end
		if #d.Players <= 1 then
			txt(c, "Gerade ist niemand sonst online.", 12, T().Muted)
		end
	end
end

-- Start: Open-Funktionen der Handy-Apps ersetzen ----------------------------------------------------------
-- KRIMINELL (Prompt 15): Sterne, Restzeit, Schwarzgeld, Beutewert, Auszahlungsstatus - nur echte Serverdaten
local crimeConn
local function openCrime()
	local UI, T, F = ctx.UI, ctx.UI.Theme, ctx.Format
	local RED = Color3.fromRGB(120, 24, 36)
	local content = H.appHeader("Kriminell", RED)
	if crimeConn then
		crimeConn:Disconnect()
		crimeConn = nil
	end
	local CrimeC = ctx.Controllers.Crime
	local r = ctx.Request("Crime.Status", nil, true)
	if r.ok and r.data then
		CrimeC.Wanted(ctx, r.data)
	end
	-- Kopf: Sterne
	local head = H.card(content, 92)
	local stars = UI.new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), Font = T.FontBlack, TextSize = 30, TextColor3 = Color3.fromRGB(255, 214, 90), TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = head })
	local lvlName = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 16), Font = T.FontBold, TextSize = 13, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = head })
	local timeLbl = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 16), Font = T.Font, TextSize = 12, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = head })
	-- Zahlen
	local function stat(title)
		local f = H.card(content, 52)
		UI.new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 13), Font = T.FontBold, TextSize = 10, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left, Text = title, Parent = f })
		return UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 20), Font = T.FontBlack, TextSize = 17, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = f })
	end
	local blackLbl = stat("SCHWARZGELD (GESPERRT)")
	local lootLbl = stat("BEUTE IM INVENTAR (SCHAETZWERT)")
	local payLbl = stat("AUSZAHLUNG")
	local totalLbl = stat("BISHER ILLEGAL VERDIENT")
	H.small(content, "Einnahmen waehrend einer Fahndung werden als Schwarzgeld gefuehrt. Erlischt die Fahndung, wird es automatisch aufs Konto gebucht. Bei Festnahme wird es beschlagnahmt. Schmuck und Gold nimmt nur ein Hehler.", 11)
	local ledger = H.card(content, 0)
	ledger.AutomaticSize = Enum.AutomaticSize.Y
	UI.list(ledger, 3)

	local function render()
		if not content.Parent then
			return false
		end
		local w = CrimeC.Get()
		local lvl, max = w.Level or 0, w.MaxLevel or 5
		stars.Text = string.rep("★", lvl) .. string.rep("☆", max - lvl)
		lvlName.Text = lvl > 0 and string.upper(w.Name or "Gesucht") or "KEINE FAHNDUNG"
		lvlName.TextColor3 = lvl > 0 and T.Danger or T.Success
		if lvl == 0 then
			timeLbl.Text = "Du wirst nicht gesucht."
		elseif w.Jailed then
			timeLbl.Text = "In Haft"
		elseif w.Pursued then
			timeLbl.Text = "VERFOLGUNG - Countdown pausiert"
		else
			local s = math.floor(w.Remaining or 0)
			timeLbl.Text = string.format("Fahndung erlischt in %d:%02d%s", s // 60, s % 60, w.Warrant and "  (Haftbefehl: 1 Stern bleibt)" or "")
		end
		blackLbl.Text = F.money(w.BlackMoney or 0)
		blackLbl.TextColor3 = (w.BlackMoney or 0) > 0 and T.Warning or T.Text
		local lootValue, lootCount = 0, 0
		local items = ctx.Profile and ctx.Profile.Inventory and ctx.Profile.Inventory.Items or {}
		for id, n in pairs(items) do
			local def = ctx.Config.Items.Defs[id]
			if def and def.Category == "Loot" and def.Value then
				lootValue += def.Value * n
				lootCount += n
			end
		end
		lootLbl.Text = string.format("%s  (%d Stk.)", F.money(lootValue), lootCount)
		if (w.BlackMoney or 0) == 0 then
			payLbl.Text = "Nichts ausstehend"
			payLbl.TextColor3 = T.Muted
		elseif lvl > 0 then
			payLbl.Text = "Wartet auf Ende der Fahndung"
			payLbl.TextColor3 = T.Warning
		else
			payLbl.Text = "Wird gebucht ..."
			payLbl.TextColor3 = T.Success
		end
		totalLbl.Text = F.money(w.IllegalEarned or 0) .. "   ·   ausgezahlt " .. F.money(w.PaidOut or 0)
		return true
	end
	local function renderLedger()
		ledger:ClearAllChildren()
		UI.pad(ledger, 10)
		UI.list(ledger, 3)
		UI.label(ledger, "LETZTE AKTIVITAETEN", 10, { TextColor3 = T.Muted, Font = T.FontBold })
		local list = ctx.Profile and ctx.Profile.Crime and ctx.Profile.Crime.Ledger or {}
		for i = 1, math.min(6, #list) do
			local e = list[i]
			UI.label(ledger, string.format("%s  %s  %s", os.date("%H:%M", e.T or 0), F.money(e.Amount or 0), tostring(e.Note or e.Kind or "")), 11, { TextColor3 = T.Text, TextTruncate = Enum.TextTruncate.AtEnd })
		end
		if #list == 0 then
			UI.label(ledger, "Noch keine.", 11, { TextColor3 = T.Muted })
		end
	end
	render()
	renderLedger()
	crimeConn = CrimeC.Changed.Event:Connect(function()
		if not render() then
			crimeConn:Disconnect()
			crimeConn = nil
		else
			renderLedger()
		end
	end)
	task.spawn(function()
		while render() do
			task.wait(1)
		end
	end)
end

function PA.Start(c)
	ctx = c
	Phone = ctx.Controllers.Phone
	H = Phone.Helpers
	local replace = {
		Map = openMap,
		Jobs = openJobs,
		Business = function()
			bizSel = nil
			openBusiness()
		end,
		Estate = openEstate,
		CarTrade = openGarage,
		Contacts = openContacts,
	}
	local byId = {}
	for _, app in ipairs(Phone.Apps) do
		if replace[app.Id] then
			app.Open = replace[app.Id]
		end
		byId[app.Id] = app
	end
	-- Zusammengelegt (keine doppelten Apps mehr):
	--   Fahrzeug -> Garage, Server -> Kontakte, Karriere -> Jobs (Reiter), Mitarbeiter -> Firmen (Reiter),
	--   Finanzen -> Bank (Kontostand + Umsaetze), Polizei + Fire/EMS -> Dienst (nur fuer Fraktionen sichtbar)
	byId.Duty = { Id = "Duty", Name = "Dienst", Icon = "🛡", Color = Color3.fromRGB(40, 70, 160), Open = openDuty, Visible = function()
		local f = myFaction()
		return f == "Police" or f == "Fire" or f == "EMS"
	end }
	byId.Crime = { Id = "Crime", Name = "Kriminell", Icon = "🕶", Color = Color3.fromRGB(120, 24, 36), Open = openCrime } -- Prompt 15
	if byId.CarTrade then
		byId.CarTrade.Icon = "🚗"
	end
	if byId.Settings then
		byId.Settings.Name = "Optionen" -- "Einstellungen" passt nicht unter das Symbol
	end
	local ORDER = { "Calls", "Messages", "Contacts", "Bank", "Map", "Emergency", "Crime", "CarTrade", "Lott", "Jobs", "Business", "Estate", "Duty", "Settings", "Help" }
	local newList, used = {}, {}
	for _, id in ipairs(ORDER) do
		if byId[id] then
			table.insert(newList, byId[id])
			used[id] = true
		end
	end
	-- unbekannte (spaeter hinzugefuegte) Apps behalten, ausser den zusammengelegten
	local removed = { Vehicles = true, Server = true, Career = true, Employees = true, Finances = true, PoliceApp = true, RescueApp = true }
	for _, app in ipairs(Phone.Apps) do
		if not used[app.Id] and not removed[app.Id] then
			table.insert(newList, app)
		end
	end
	table.clear(Phone.Apps)
	for _, app in ipairs(newList) do
		table.insert(Phone.Apps, app)
	end
end

return PA
