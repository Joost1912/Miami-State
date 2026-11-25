-- Stadtkarte (Taste V / Handy-App "Karte") und Navigation.
-- Gemeinsame Datenquelle fuer Karte und Minimap: MapGeo (generiert aus der Welt, Schritt 22) + MapData.
-- Navigation: Routensuche (A*) im Strassengraph, Neuberechnung bei Abweichung, Zielmarker in der Welt.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local M = {}
local ctxRef
local screen, viewport, canvas, routeLayer, playerDot, info, scaleObj
local zoom, pan = 1, Vector2.zero
local BASE = 0.25 -- Pixel pro Stud im Kartenmassstab 1
local renderConn
local nearbyLayer

-- Farben (Kartenstil, dunkel)
local COL = {
	Water = Color3.fromRGB(16, 38, 58), Land = Color3.fromRGB(30, 36, 44), Green = Color3.fromRGB(38, 70, 48),
	Lot = Color3.fromRGB(48, 52, 60), Street = Color3.fromRGB(150, 156, 170), Highway = Color3.fromRGB(240, 196, 90),
	Building = Color3.fromRGB(64, 72, 88), Tall = Color3.fromRGB(84, 96, 120), Route = Color3.fromRGB(80, 200, 255),
}

-- Farben der grossen Karte (V)
local ATLAS = {
	Water = Color3.fromRGB(13, 38, 60), Land = Color3.fromRGB(29, 33, 41), Green = Color3.fromRGB(40, 72, 54),
	Street = Color3.fromRGB(150, 158, 172), Highway = Color3.fromRGB(240, 196, 92), Casing = Color3.fromRGB(13, 16, 22),
	Building = Color3.fromRGB(47, 54, 66), Tall = Color3.fromRGB(62, 71, 88),
}

-- Geometrie ------------------------------------------------------------------------------------------
local function geo()
	return ctxRef.Config.MapGeo
end
local function bounds()
	return ctxRef.Config.MapData.Bounds
end
function M.ToMap(x, z, s)
	local B = bounds()
	return Vector2.new((x - B.X0) * s, (z - B.Z0) * s)
end

-- Rechteck (Weltmitte, Breite lokal X, Laenge lokal Z, Drehung um Y in Grad) als Frame
local function rect(parent, cx, cz, w, l, rot, color, s, z)
	local r = rot % 180
	local frameRot = 0
	if r < 4 or r > 176 then
		-- achsparallel
	elseif math.abs(r - 90) < 4 then
		w, l = l, w
	else
		frameRot = -rot
	end
	local p = M.ToMap(cx, cz, s)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(p.X, p.Y)
	f.Size = UDim2.fromOffset(math.max(1, w * s), math.max(1, l * s))
	f.Rotation = frameRot
	f.BackgroundColor3 = color
	f.ZIndex = z
	f.Parent = parent
	return f
end

-- Zeichnet die statischen Ebenen in einen Container (Massstab s). opts.minimal = Minimap (weniger Ebenen)
function M.Build(container, s, opts)
	opts = opts or {}
	local A = opts.atlas and ATLAS or nil
	local G, D = geo(), ctxRef.Config.MapData
	local B = bounds()
	container.Size = UDim2.fromOffset((B.X1 - B.X0) * s, (B.Z1 - B.Z0) * s)
	container.BackgroundColor3 = A and A.Water or COL.Water
	container.BackgroundTransparency = (opts.clean and not A) and 1 or (A and 0.22 or 0)
	-- Festland (alles westlich der Bucht) und Inseln als Landflaeche, Palmetto Bay bleibt Wasser
	-- Update 3: Festland aus MapData.LandRects (nach dem Kuestenschnitt), sonst ein Rechteck bis zur Bucht
	for _, L in ipairs(D.LandRects or { { X0 = B.X0, X1 = 1000, Z0 = B.Z0, Z1 = B.Z1 } }) do
		local land = rect(container, (L.X0 + L.X1) / 2, (L.Z0 + L.Z1) / 2, L.X1 - L.X0, L.Z1 - L.Z0, 0, COL.Land, s, 1)
		land.Name = "Mainland"
		if opts.clean then
			land.BackgroundColor3, land.BackgroundTransparency = A and A.Land or Color3.fromRGB(34, 38, 46), A and 0.12 or 0.45
		end
	end
	for _, d in ipairs(D.Districts) do
		if d.Name ~= "Palmetto Bay" and d.X0 >= 1000 then
			local f = rect(container, (d.X0 + d.X1) / 2, (d.Z0 + d.Z1) / 2, d.X1 - d.X0, d.Z1 - d.Z0, 0, COL.Land, s, 1)
			f.Name = "District"
			if opts.clean then
				f.BackgroundColor3, f.BackgroundTransparency = A and A.Land or Color3.fromRGB(34, 38, 46), A and 0.12 or 0.45
			end
		end
	end
	if not G then
		return
	end
	-- Grosse Karte: nur Land, duenne Strassen und Markierungen (keine Gebaeude- und Gruenflaechen)
	for _, g in ipairs(G.Green) do
		local f = rect(container, g[1], g[2], g[3], g[4], g[5], A and A.Green or COL.Green, s, 2)
		if opts.clean then
			f.BackgroundTransparency = A and 0.25 or 0.55
		end
	end
	if not opts.clean then -- Update 3: saubere Karte ohne Parkplatzflaechen
		for _, g in ipairs(G.Lots) do
			rect(container, g[1], g[2], g[3], g[4], g[5], COL.Lot, s, 2)
		end
	end
	for _, g in ipairs(G.Roads) do
		local col = (g[6] == "Highway" or g[6] == "Ramp") and (A and A.Highway or COL.Highway) or (A and A.Street or (opts.clean and Color3.fromRGB(196, 200, 208) or COL.Street))
		local rw, rl = g[3], g[4]
		if A then
			-- einheitlich duenne Linien statt echter Strassenbreite
			local thin = (g[6] == "Highway" or g[6] == "Ramp") and 13 or 8
			if rw <= rl then
				rw = math.min(rw, thin)
			else
				rl = math.min(rl, thin)
			end
			-- dunkle Kontur unter jeder Strasse: wirkt wie ein modernes Navigationsgeraet
			local cw, cl = rw + (rw <= rl and 7 or 7), rl + 7
			rect(container, g[1], g[2], cw, cl, g[5], A.Casing, s, 3)
		end
		rect(container, g[1], g[2], rw, rl, g[5], col, s, (g[6] == "Highway" or g[6] == "Ramp") and 5 or 4)
	end
	-- Gebaeude als ruhige Grundrisse (hohe Gebaeude etwas heller), wie bei einem Navi
	for _, g in ipairs(G.Buildings) do
		if not opts.minimal or g[3] * g[4] > 900 then
			local f = rect(container, g[1], g[2], g[3], g[4], g[5], (g[6] or 0) > 60 and (A and A.Tall or COL.Tall) or (A and A.Building or COL.Building), s, A and 2 or 5)
			if opts.clean then
				f.BackgroundTransparency = A and 0 or 0.7
			end
			if A then
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(0, 1)
				c.Parent = f
			end
		end
	end
	if not opts.minimal then
		for _, d in ipairs(D.Districts) do
			local p = M.ToMap((d.X0 + d.X1) / 2, (d.Z0 + d.Z1) / 2, s)
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.AnchorPoint = Vector2.new(0.5, 0.5)
			t.Position = UDim2.fromOffset(p.X, p.Y)
			t.Size = UDim2.fromOffset(300, 30)
			t.Font = Enum.Font.GothamBlack
			t.TextSize = A and 12 or (opts.clean and 18 or 22)
			t.TextColor3 = opts.clean and Color3.fromRGB(220, 224, 232) or d.Color
			t.TextTransparency = A and 0.62 or (opts.clean and 0.62 or 0.35)
			t.TextStrokeTransparency = 0.6
			t.Text = d.Name:upper()
			t.ZIndex = 6
			t.Name = "DistrictLabel"
			t.Parent = container
		end
	end
end

-- Marker-Symbol (Emoji im farbigen Kreis)
function M.Icon(parent, cat, size, z)
	local f = Instance.new("TextButton")
	f.AutoButtonColor = false
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = cat.Color
	f.Text = cat.Icon
	f.TextSize = math.floor(size * 0.62)
	f.Font = Enum.Font.GothamBold
	f.TextColor3 = Color3.new(1, 1, 1)
	f.ZIndex = z or 20
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = f
	local st = Instance.new("UIStroke")
	st.Color = Color3.new(1, 1, 1)
	st.Thickness = 1.5
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = f
	f.Parent = parent
	return f
end

-- Prompt 15: Naehe-Marker (Push "NearbyPOI"). Liste ersetzt jeweils die vorige; Minimap + Stadtkarte zeichnen neu.
M.Nearby = {}
M.NearbyChanged = Instance.new("BindableEvent")
function M.SetNearby(list)
	M.Nearby = type(list) == "table" and list or {}
	M.NearbyChanged:Fire()
end
function M.DrawNearby(layer, s, size, z, onClick, counterScale)
	layer:ClearAllChildren()
	local cats = ctxRef and ctxRef.Config.MapData.NearbyCategories or {}
	for _, e in ipairs(M.Nearby) do
		local cat = cats[e.Kind]
		if cat then
			local pos = M.ToMap(e.X, e.Z, s)
			local ic = M.Icon(layer, cat, size, z)
			ic.Position = UDim2.fromOffset(pos.X, pos.Y)
			if onClick then
				ic.MouseButton1Click:Connect(function()
					onClick(e, cat)
				end)
			else
				ic.Active = false
			end
			if counterScale then
				local sc = Instance.new("UIScale")
				sc.Name = "Counter"
				sc.Scale = counterScale
				sc.Parent = ic
			end
		end
	end
end

-- Linienzug (Route) als duenne gedrehte Frames
function M.DrawPolyline(layer, points, s, color, width, z)
	layer:ClearAllChildren()
	for i = 1, #points - 1 do
		local a, b = M.ToMap(points[i].X, points[i].Z, s), M.ToMap(points[i + 1].X, points[i + 1].Z, s)
		local d = b - a
		local len = d.Magnitude
		if len > 0.5 then
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
			f.Size = UDim2.fromOffset(len + width, width)
			f.Rotation = math.deg(math.atan2(d.Y, d.X))
			f.BackgroundColor3 = color
			f.ZIndex = z or 15
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = f
			f.Parent = layer
		end
	end
end

-- Navigation -------------------------------------------------------------------------------------------
local Nav = { Target = nil, Label = nil, Route = {}, Changed = Instance.new("BindableEvent") }
M.Nav = Nav
local adj, comp, mainComp
local worldMarker

local function buildGraph()
	if adj then
		return
	end
	local G = geo()
	adj, comp = {}, {}
	if not G then
		return
	end
	for i = 1, #G.Nodes do
		adj[i] = {}
	end
	for _, e in ipairs(G.Edges) do
		local a, b = G.Nodes[e[1]], G.Nodes[e[2]]
		local w = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
		table.insert(adj[e[1]], { e[2], w })
		table.insert(adj[e[2]], { e[1], w })
	end
	-- Zusammenhangskomponenten (Routen nur innerhalb einer Komponente)
	local sizes, id = {}, 0
	for i = 1, #G.Nodes do
		if not comp[i] then
			id += 1
			local stack, n = { i }, 0
			comp[i] = id
			while #stack > 0 do
				local v = table.remove(stack)
				n += 1
				for _, e in ipairs(adj[v]) do
					if not comp[e[1]] then
						comp[e[1]] = id
						table.insert(stack, e[1])
					end
				end
			end
			sizes[id] = n
		end
	end
	local best = 0
	for cid, n in pairs(sizes) do
		if n > best then
			best, mainComp = n, cid
		end
	end
end

local function nearestNode(x, z, wantComp)
	local G = geo()
	local best, bd
	for i, n in ipairs(G.Nodes) do
		if not wantComp or comp[i] == wantComp then
			local d = (n[1] - x) ^ 2 + (n[2] - z) ^ 2
			if not bd or d < bd then
				best, bd = i, d
			end
		end
	end
	return best, bd and math.sqrt(bd) or math.huge
end

local function astar(s, t)
	local G = geo()
	local nodes = G.Nodes
	local function h(i)
		return math.sqrt((nodes[i][1] - nodes[t][1]) ^ 2 + (nodes[i][2] - nodes[t][2]) ^ 2)
	end
	local open, g, came, closed = { s }, { [s] = 0 }, {}, {}
	local f = { [s] = h(s) }
	local guard = 0
	while #open > 0 and guard < 20000 do
		guard += 1
		local bi, bv = 1, f[open[1]]
		for i = 2, #open do
			if f[open[i]] < bv then
				bi, bv = i, f[open[i]]
			end
		end
		local v = table.remove(open, bi)
		if v == t then
			local path = { t }
			while came[path[1]] do
				table.insert(path, 1, came[path[1]])
			end
			return path
		end
		closed[v] = true
		for _, e in ipairs(adj[v]) do
			local w = e[1]
			if not closed[w] then
				local ng = g[v] + e[2]
				if not g[w] or ng < g[w] then
					if not g[w] then
						table.insert(open, w)
					end
					g[w], came[w], f[w] = ng, v, ng + h(w)
				end
			end
		end
	end
	return nil
end

local function rootPos()
	local c = Players.LocalPlayer.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return r and r.Position
end

local function computeRoute()
	local from = rootPos()
	if not from or not Nav.Target then
		Nav.Route = {}
		return
	end
	buildGraph()
	local G = geo()
	local route = { Vector3.new(from.X, 0, from.Z) }
	if G and #G.Nodes > 0 then
		local tNode = nearestNode(Nav.Target.X, Nav.Target.Z, nil)
		local sNode = nearestNode(from.X, from.Z, comp[tNode])
		local path = (sNode and tNode) and astar(sNode, tNode)
		if path then
			for _, i in ipairs(path) do
				table.insert(route, Vector3.new(G.Nodes[i][1], 0, G.Nodes[i][2]))
			end
		end
	end
	table.insert(route, Vector3.new(Nav.Target.X, 0, Nav.Target.Z))
	Nav.Route = route
	Nav.Changed:Fire()
end

local function placeWorldMarker()
	if worldMarker then
		worldMarker:Destroy()
		worldMarker = nil
	end
	if not Nav.Target then
		return
	end
	-- Zielmarkierung: schmaler Lichtstrahl nach oben, dezenter Schein und ein pulsierender Ring am Boden
	local TweenService = game:GetService("TweenService")
	local BEAM = Color3.fromRGB(120, 215, 255)
	local groundY = Nav.Target.Y
	if not groundY then
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { Players.LocalPlayer.Character }
		local hit = Workspace:Raycast(Vector3.new(Nav.Target.X, 260, Nav.Target.Z), Vector3.new(0, -300, 0), rp)
		groundY = hit and hit.Position.Y or 0.8
	end
	local p = Instance.new("Part")
	p.Name = "MiamiNavTarget"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(10, 0.05, 10)
	p.Position = Vector3.new(Nav.Target.X, groundY + 0.12, Nav.Target.Z)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a1.Position = Vector3.new(0, 340, 0)
	a0.Parent, a1.Parent = p, p
	local function beam(width, near, far)
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.FaceCamera = true
		b.Width0, b.Width1 = width, width
		b.Segments = 1
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Color = ColorSequence.new(BEAM)
		b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, near), NumberSequenceKeypoint.new(0.7, (near + far) / 2), NumberSequenceKeypoint.new(1, 1) })
		b.Parent = p
		return b
	end
	beam(0.55, 0.05, 0.55)
	local glow = beam(2.6, 0.78, 0.94)
	local s = Instance.new("SurfaceGui")
	s.Face = Enum.NormalId.Top
	s.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	s.PixelsPerStud = 24
	s.LightInfluence = 0
	s.Parent = p
	local function ring(size)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(size, size)
		f.BackgroundTransparency = 1
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = f
		local st = Instance.new("UIStroke")
		st.Color = BEAM
		st.Thickness = 3
		st.Parent = f
		f.Parent = s
		return f, st
	end
	ring(0.26)
	local pulse, pst = ring(0.3)
	local info = TweenInfo.new(1.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1)
	TweenService:Create(pulse, info, { Size = UDim2.fromScale(0.96, 0.96) }):Play()
	TweenService:Create(pst, info, { Transparency = 1 }):Play()
	TweenService:Create(glow, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Width0 = 3.6, Width1 = 3.6 }):Play()
	-- kleine, ruhige Beschriftung ohne Flaeche
	local bb = Instance.new("BillboardGui")
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromOffset(190, 22)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	bb.Parent = p
	local t = Instance.new("TextLabel")
	t.Name = "Label"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamMedium
	t.TextSize = 12
	t.TextColor3 = Color3.fromRGB(235, 248, 255)
	t.TextStrokeColor3 = Color3.fromRGB(6, 12, 20)
	t.TextStrokeTransparency = 0.35
	t.Text = Nav.Label or "Ziel"
	t.Parent = bb
	p.Parent = Workspace
	worldMarker = p
end

function Nav.SetTarget(x, z, label, y)
	Nav.Target = { X = x, Y = y, Z = z }
	Nav.Label = label
	computeRoute()
	placeWorldMarker()
	Nav.Changed:Fire()
	if ctxRef then
		ctxRef.UI.toast("Navigation: " .. tostring(label or "Wegpunkt"), "info")
	end
end

function Nav.Clear(silent)
	Nav.Target, Nav.Label, Nav.Route = nil, nil, {}
	placeWorldMarker()
	Nav.Changed:Fire()
	if ctxRef and not silent then
		ctxRef.UI.toast("Navigation beendet", "info")
	end
end

function Nav.Distance()
	local p = rootPos()
	if not p or not Nav.Target then
		return nil
	end
	return (Vector3.new(Nav.Target.X, p.Y, Nav.Target.Z) - p).Magnitude
end

-- Abweichung von der Route / Ankunft (alle 1.2 s)
local function navTick()
	if not Nav.Target then
		return
	end
	local p = rootPos()
	if not p then
		return
	end
	local dist = Nav.Distance()
	if dist and dist < 25 then
		Nav.Clear(true)
		ctxRef.UI.toast("Ziel erreicht", "success")
		return
	end
	-- vorderste Routenpunkte, die erreicht sind, entfernen
	local r = Nav.Route
	local flat = Vector3.new(p.X, 0, p.Z)
	local changed = false
	while #r > 2 and (r[2] - flat).Magnitude < 35 do
		table.remove(r, 1)
		changed = true
	end
	if #r >= 2 then
		r[1] = flat
		-- Abstand zum naechsten Segment
		local a, b = r[1], r[2]
		local off = (b - a).Magnitude
		if off > 160 and #r > 2 then
			-- deutlich vom Weg abgekommen: neu berechnen
			computeRoute()
			return
		end
	end
	if changed then
		Nav.Changed:Fire()
	end
	if worldMarker then
		worldMarker.BillboardGui.Label.Text = string.format("%s  %d m", Nav.Label or "Ziel", math.floor(dist * 0.28))
	end
end

-- Grosse Karte (V): breites Fenster in der Bildschirmmitte, schlichte Markierungen, keine Legende.
-- Ein Klick auf einen Ort oder die Karte setzt sofort die Markierung mit Route; erneuter Klick auf das Ziel entfernt sie.
local panel, minZoom, fillZoom, lastZoom, viewSize = nil, 1, 1, nil, Vector2.new(800, 500)
local scaleBar, scaleText
local markers, counters, districts = {}, {}, {}
local statusBar, statusText
local ZOOM_MAX = 6
local LEVEL1 = { Police = true, Hospital = true, Fire = true, Dealership = true, Port = true, Jeweler = true, Gas = true }
local GLYPH = {
	Police = "P", Hospital = "+", Fire = "F", Bank = "$", Gas = "T", Dealership = "A", Workshop = "R", Port = "H",
	Jeweler = "J", Guns = "G", Club = "C", Shop = "S", Parking = "P", Jobs = "B", Home = "W", Leisure = "L",
}

local function levelOf(p, cat)
	if p[2] == "Geldautomat" then
		return 3
	end
	if LEVEL1[cat.Id] or cat.Id == "Bank" or tostring(p[2]):find("Jobcenter", 1, true) then
		return 1
	end
	return ctxRef.Config.MapData.IsDetail(p) and 3 or 2
end

-- Symbole bleiben unabhaengig vom Zoom gleich gross; Namen weichen einander aus
local function refreshMarkers()
	local k = 1 / zoom
	for _, c in ipairs(counters) do
		c.Scale = k
	end
	if nearbyLayer then
		for _, ic in ipairs(nearbyLayer:GetChildren()) do
			local c = ic:FindFirstChild("Counter")
			if c then
				c.Scale = k
			end
		end
	end
	local r = zoom / fillZoom
	local boxes = {}
	local function free(x0, y0, x1, y1)
		for _, b in ipairs(boxes) do
			if x0 < b[3] and x1 > b[1] and y0 < b[4] and y1 > b[2] then
				return false
			end
		end
		return true
	end
	for _, m in ipairs(markers) do
		m.Icon.Visible = m.Level == 1 or (m.Level == 2 and r >= 1.35) or (m.Level == 3 and r >= 3)
		if m.Icon.Visible then
			local h = m.Size / 2 + 1
			table.insert(boxes, { m.X * zoom - h, m.Y * zoom - h, m.X * zoom + h, m.Y * zoom + h })
		end
	end
	for _, m in ipairs(markers) do
		local want = m.Label and m.Icon.Visible and (m.Level == 1 or (m.Level == 2 and r >= 1.7) or (m.Level == 3 and r >= 4.5))
		m.LabelShown = false
		if m.Label then
			m.Label.Visible = false
		end
		if want then
			local x, y, gap = m.X * zoom, m.Y * zoom, m.Size / 2 + 4
			if free(x + gap, y - 8, x + gap + m.LabelW, y + 8) then
				m.Label.AnchorPoint = Vector2.new(0, 0.5)
				m.Label.Position = UDim2.new(1, 4, 0.5, 0)
				m.Label.TextXAlignment = Enum.TextXAlignment.Left
				m.Label.Visible, m.LabelShown = true, true
				table.insert(boxes, { x + gap, y - 8, x + gap + m.LabelW, y + 8 })
			elseif free(x - gap - m.LabelW, y - 8, x - gap, y + 8) then
				m.Label.AnchorPoint = Vector2.new(1, 0.5)
				m.Label.Position = UDim2.new(0, -4, 0.5, 0)
				m.Label.TextXAlignment = Enum.TextXAlignment.Right
				m.Label.Visible, m.LabelShown = true, true
				table.insert(boxes, { x - gap - m.LabelW, y - 8, x - gap, y + 8 })
			end
		end
	end
	-- Stadtteilnamen nur, wo sie keine Markierung verdecken
	for _, d in ipairs(districts) do
		local x, y = d.X * zoom, d.Y * zoom
		d.Label.Visible = free(x - d.W / 2, y - 9, x + d.W / 2, y + 9)
	end
end

function M.Close()
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	if screen then
		screen.Enabled = false
	end
end

local function applyView()
	if not canvas then
		return
	end
	scaleObj.Scale = zoom
	local B = bounds()
	local w, h = (B.X1 - B.X0) * BASE * zoom, (B.Z1 - B.Z0) * BASE * zoom
	local function axis(p, size, view)
		if size <= view then
			return (view - size) / 2
		end
		return math.clamp(p, view - size, 0)
	end
	pan = Vector2.new(axis(pan.X, w, viewSize.X), axis(pan.Y, h, viewSize.Y))
	canvas.Position = UDim2.fromOffset(pan.X, pan.Y)
	if scaleBar then
		-- Massstab: runde Meterzahl, die 60 bis 140 Pixel breit ist (1 Stud = 0.28 m)
		local pxPerM = BASE * zoom / 0.28
		local meters = 50
		for _, m in ipairs({ 50, 100, 200, 250, 500, 1000 }) do
			if m * pxPerM >= 60 then
				meters = m
				break
			end
			meters = m
		end
		scaleBar.Size = UDim2.fromOffset(meters * pxPerM, 3)
		scaleText.Text = meters >= 1000 and (meters / 1000 .. " km") or (meters .. " m")
	end
	if zoom ~= lastZoom then
		lastZoom = zoom
		refreshMarkers()
	end
end

local function centerOn(x, z)
	local p = M.ToMap(x, z, BASE) * zoom
	pan = viewSize / 2 - p
	applyView()
end

local function setZoom(nz, focus)
	local old = zoom
	zoom = math.clamp(nz, minZoom, ZOOM_MAX)
	focus = focus or viewSize / 2
	-- Punkt unter dem Mauszeiger bleibt stehen
	pan = focus - (focus - pan) * (zoom / old)
	applyView()
end

-- Breites Fenster: fuellt die Bildschirmbreite deutlich mehr aus; Herauszoomen zeigt die ganze Stadt
local function layout()
	local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local B = bounds()
	local h = math.floor(vp.Y * 0.84)
	local w = math.floor(math.min(vp.X * 0.86, h * 1.65))
	panel.Size = UDim2.fromOffset(w + 10, h + 10)
	viewport.Size = UDim2.fromOffset(w, h)
	viewSize = Vector2.new(w, h)
	fillZoom = w / ((B.X1 - B.X0) * BASE)
	minZoom = math.min(fillZoom, h / ((B.Z1 - B.Z0) * BASE))
end

local function isTarget(x, z)
	return Nav.Target ~= nil and math.abs(Nav.Target.X - x) < 3 and math.abs(Nav.Target.Z - z) < 3
end

-- Direktes Markieren: Klick setzt das Ziel, Klick auf das aktuelle Ziel nimmt es wieder weg
local function markTarget(x, z, label, y)
	if isTarget(x, z) then
		Nav.Clear(true)
	else
		Nav.SetTarget(x, z, label, y)
	end
end

local function updateStatus()
	if not statusBar then
		return
	end
	statusBar.Visible = Nav.Target ~= nil
	if Nav.Target then
		local d = Nav.Distance()
		statusText.Text = string.format("%s   ·   %s", tostring(Nav.Label or "Wegpunkt"), d and (math.floor(d * 0.28) .. " m") or "")
	end
end

local function buildScreen()
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local D = ctxRef.Config.MapData
	screen = UI.screen("MiamiCityMap", 25)
	local dim = UI.new("TextButton", { AutoButtonColor = false, Modal = true, Text = "", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 6, 10), BackgroundTransparency = 0.45, Parent = screen })
	dim.MouseButton1Click:Connect(function()
		-- nur ein Klick ausserhalb des Kartenfensters schliesst die Karte
		local m = UserInputService:GetMouseLocation() - Vector2.new(0, game:GetService("GuiService"):GetGuiInset().Y)
		local a, b = panel.AbsolutePosition, panel.AbsolutePosition + panel.AbsoluteSize
		if m.X >= a.X and m.X <= b.X and m.Y >= a.Y and m.Y <= b.Y then
			return
		end
		M.Close()
		ctxRef.Closed("CityMap")
	end)
	panel = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(9, 11, 16), BackgroundTransparency = 0.04, Active = true, Parent = screen })
	UI.corner(panel, 14)
	UI.stroke(panel, Color3.fromRGB(60, 70, 88), 1, 0.45)
	viewport = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true, Active = true, Parent = panel })
	UI.corner(viewport, 11)
	canvas = UI.new("Frame", { BorderSizePixel = 0, Parent = viewport })
	-- Kopfzeile wie bei einem Navigationsgeraet
	local head = UI.new("Frame", { Name = "GpsHead", Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(330, 44), BackgroundColor3 = Color3.fromRGB(9, 11, 16), BackgroundTransparency = 0.12, ZIndex = 35, Active = true, Parent = panel })
	UI.corner(head, 9)
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(13, 6), Size = UDim2.new(1, -24, 0, 17), Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left, Text = "MIAMI STATE GPS", ZIndex = 36, Parent = head })
	UI.new("TextLabel", { Name = "Hint", BackgroundTransparency = 1, Position = UDim2.fromOffset(13, 23), Size = UDim2.new(1, -24, 0, 14), Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = Color3.fromRGB(165, 176, 192), TextXAlignment = Enum.TextXAlignment.Left, Text = "Ort anklicken für Route  ·  Mausrad zum Zoomen", ZIndex = 36, Parent = head })
	scaleObj = UI.new("UIScale", { Parent = canvas })
	M.Build(canvas, BASE, { clean = true, atlas = true })
	for _, c in ipairs(canvas:GetChildren()) do
		if c.Name == "DistrictLabel" then
			table.insert(counters, UI.new("UIScale", { Parent = c }))
			table.insert(districts, { Label = c, X = c.Position.X.Offset, Y = c.Position.Y.Offset, W = #c.Text * 8.5 })
		end
	end
	routeLayer = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 15, Parent = canvas })
	local poiLayer = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = canvas })
	local G = ctxRef.Config.MapGeo
	for _, p in ipairs(G and G.POI or {}) do
		local cat = D.Category(p[1])
		local level = levelOf(p, cat)
		local size = level == 1 and 18 or (level == 2 and 15 or 11)
		local pos = M.ToMap(p[3], p[4], BASE)
		local ic = UI.new("TextButton", {
			AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(pos.X, pos.Y), Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = cat.Color, Font = Enum.Font.GothamBlack, TextSize = math.floor(size * 0.68), TextColor3 = Color3.fromRGB(12, 14, 18),
			Text = GLYPH[cat.Id] or "•", Visible = level == 1, ZIndex = 20 + (3 - level), Parent = poiLayer,
		})
		UI.corner(ic, 4)
		table.insert(counters, UI.new("UIScale", { Parent = ic }))
		local label, labelW
		if p[2] ~= "Geldautomat" then
			local short = (tostring(p[2]):gsub("%s*%b()", ""))
			labelW = #short * 6.3 + 6
			label = UI.new("TextLabel", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 4, 0.5, 0), Size = UDim2.fromOffset(labelW, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = cat.Color:Lerp(Color3.new(1, 1, 1), 0.25), TextStrokeColor3 = Color3.fromRGB(8, 10, 14), TextStrokeTransparency = 0.35, TextXAlignment = Enum.TextXAlignment.Left, Text = short, Visible = false, ZIndex = 24, Parent = ic })
		end
		local m = { Icon = ic, Label = label, LabelW = labelW, X = pos.X, Y = pos.Y, Level = level, Size = size, LabelShown = false }
		ic.MouseEnter:Connect(function()
			if label then
				label.Visible = true
			end
		end)
		ic.MouseLeave:Connect(function()
			if label then
				label.Visible = m.LabelShown
			end
		end)
		ic.MouseButton1Click:Connect(function()
			markTarget(p[3], p[4], (tostring(p[2]):gsub("%s*%b()", "")))
		end)
		table.insert(markers, m)
	end
	table.sort(markers, function(a, b)
		return a.Level < b.Level
	end)
	-- temporaere Orte in der Naehe (Dealer, Snackautomaten) - nur was der Server schickt
	nearbyLayer = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 21, Parent = canvas })
	local function drawNearby()
		M.DrawNearby(nearbyLayer, BASE, 18, 21, function(e, cat)
			markTarget(e.X, e.Z, e.Name or cat.Name)
		end, 1 / zoom)
	end
	drawNearby()
	M.NearbyChanged.Event:Connect(drawNearby)
	-- Spielerposition mit Blickrichtung
	playerDot = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 30, Parent = canvas })
	UI.corner(playerDot, 11)
	UI.stroke(playerDot, COL.Route, 3, 0)
	UI.new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1, Font = T.FontBlack, TextSize = 12, TextColor3 = Color3.fromRGB(16, 60, 84), Text = "▲", ZIndex = 31, Parent = playerDot })
	table.insert(counters, UI.new("UIScale", { Parent = playerDot }))
	-- Zielmarkierung: heller Ring, legt sich auch um ein angeklicktes Symbol
	local targetRing = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Visible = false, ZIndex = 19, Parent = canvas })
	UI.corner(targetRing, 13)
	UI.stroke(targetRing, Color3.fromRGB(120, 215, 255), 2, 0)
	table.insert(counters, UI.new("UIScale", { Parent = targetRing }))
	local function redrawRoute()
		M.DrawPolyline(routeLayer, Nav.Route, BASE, Color3.fromRGB(120, 215, 255), 3, 15)
		targetRing.Visible = Nav.Target ~= nil
		if Nav.Target then
			local p = M.ToMap(Nav.Target.X, Nav.Target.Z, BASE)
			targetRing.Position = UDim2.fromOffset(p.X, p.Y)
		end
		updateStatus()
	end
	Nav.Changed.Event:Connect(redrawRoute)

	-- schlanke Bedienelemente direkt auf der Karte
	local BG = Color3.fromRGB(13, 16, 22)
	local function ctrl(parent, text, pos, size, textSize)
		local b = UI.new("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = pos, Size = size, AutoButtonColor = true, BackgroundColor3 = BG, BackgroundTransparency = 0.1, Font = Enum.Font.GothamMedium, TextSize = textSize or 17, TextColor3 = T.Text, Text = text, ZIndex = 35, Parent = parent })
		UI.corner(b, 8)
		return b
	end
	ctrl(panel, "X", UDim2.new(1, -15, 0, 15), UDim2.fromOffset(32, 32), 13).MouseButton1Click:Connect(function()
		M.Close()
		ctxRef.Closed("CityMap")
	end)
	ctrl(panel, "+", UDim2.new(1, -15, 1, -119), UDim2.fromOffset(32, 32)).MouseButton1Click:Connect(function()
		setZoom(zoom * 1.4)
	end)
	ctrl(panel, "−", UDim2.new(1, -15, 1, -83), UDim2.fromOffset(32, 32)).MouseButton1Click:Connect(function()
		setZoom(zoom / 1.4)
	end)
	ctrl(panel, "◎", UDim2.new(1, -15, 1, -47), UDim2.fromOffset(32, 32), 15).MouseButton1Click:Connect(function()
		local p = rootPos()
		if p then
			setZoom(math.max(zoom, fillZoom * 2.2))
			centerOn(p.X, p.Z)
		end
	end)
	-- Kompass und Massstab unten links
	local compass = UI.new("TextLabel", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 15, 1, -15), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = BG, BackgroundTransparency = 0.1, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.fromRGB(255, 96, 96), Text = "N", ZIndex = 35, Parent = panel })
	UI.corner(compass, 16)
	local scaleBox = UI.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 56, 1, -15), Size = UDim2.fromOffset(170, 32), BackgroundTransparency = 1, ZIndex = 35, Parent = panel })
	scaleBar = UI.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -6), Size = UDim2.fromOffset(80, 3), BackgroundColor3 = Color3.fromRGB(230, 234, 240), BorderSizePixel = 0, ZIndex = 36, Parent = scaleBox })
	scaleText = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 16), Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = Color3.fromRGB(220, 226, 234), TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.6, Text = "", ZIndex = 36, Parent = scaleBox })
	-- Ziel-Leiste unten mittig: nur sichtbar, wenn eine Markierung gesetzt ist
	statusBar = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -15), Size = UDim2.fromOffset(340, 36), BackgroundColor3 = BG, BackgroundTransparency = 0.08, Visible = false, Active = true, ZIndex = 35, Parent = panel })
	UI.corner(statusBar, 9)
	local dot = UI.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = COL.Route, ZIndex = 36, Parent = statusBar })
	UI.corner(dot, 4)
	statusText = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -66, 1, 0), Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 36, Parent = statusBar })
	local clear = UI.new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(28, 28), AutoButtonColor = true, BackgroundColor3 = Color3.fromRGB(38, 42, 52), Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = T.Text, Text = "X", ZIndex = 36, Parent = statusBar })
	UI.corner(clear, 7)
	clear.MouseButton1Click:Connect(function()
		Nav.Clear(true)
	end)
	redrawRoute()

	-- Eingabe: Zoom (Mausrad), Ziehen, Klick setzt sofort einen Wegpunkt
	local dragging, dragStart, panStart, moved = false, nil, nil, false
	viewport.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, moved = true, false
			dragStart, panStart = Vector2.new(input.Position.X, input.Position.Y), pan
		end
	end)
	viewport.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			local m = UserInputService:GetMouseLocation() - viewport.AbsolutePosition - Vector2.new(0, game:GetService("GuiService"):GetGuiInset().Y)
			setZoom(zoom * (input.Position.Z > 0 and 1.25 or 0.8), m)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
			if delta.Magnitude > 4 then
				moved = true
			end
			if moved then
				pan = panStart + delta
				applyView()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved and screen and screen.Enabled then
				local local2 = Vector2.new(input.Position.X, input.Position.Y) - viewport.AbsolutePosition - pan
				local B = bounds()
				Nav.SetTarget(local2.X / (BASE * zoom) + B.X0, local2.Y / (BASE * zoom) + B.Z0, "Wegpunkt")
			end
		end
	end)
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if screen and screen.Enabled then
				layout()
				zoom = math.max(zoom, minZoom)
				lastZoom = nil
				applyView()
			end
		end)
	end
end

function M.Open(ctx)
	ctxRef = ctx
	if not ctx.Config.MapGeo then
		ctx.UI.toast("Kartendaten fehlen (Schritt 22_MapExport ausfuehren)", "error")
		ctx.Closed("CityMap")
		return
	end
	if not screen then
		buildScreen()
	end
	screen.Enabled = true
	-- startet breit und auf den Spieler zentriert; Herauszoomen zeigt die ganze Stadt
	layout()
	zoom, pan, lastZoom = fillZoom, Vector2.zero, nil
	applyView()
	local start = rootPos()
	if start then
		centerOn(start.X, start.Z)
	end
	updateStatus()
	local statusClock = 0
	renderConn = RunService.RenderStepped:Connect(function(dt)
		local c = Players.LocalPlayer.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		if r then
			local p = M.ToMap(r.Position.X, r.Position.Z, BASE)
			playerDot.Position = UDim2.fromOffset(p.X, p.Y)
			local look = Workspace.CurrentCamera.CFrame.LookVector
			playerDot.Rotation = math.deg(math.atan2(look.X, -look.Z))
		end
		statusClock += dt
		if statusClock > 0.5 then
			statusClock = 0
			updateStatus()
		end
	end)
end

-- Navigation laeuft auch bei geschlossener Karte (z.B. waehrend der Fahrt)
function M.Start(ctx)
	ctxRef = ctx
	task.spawn(function()
		while true do
			task.wait(1.2)
			local ok, err = pcall(navTick)
			if not ok then
				warn("[Navigation] " .. tostring(err))
			end
		end
	end)
end

return M
