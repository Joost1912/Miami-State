-- Schritt 90: "Villa Del Mar" - abgelegenes Anwesen in der Nordwest-Ecke (Meer an zwei Seiten, nur eine Zufahrt).
-- Store-Modell "GEO HOMES AMAZING HOME" ohne Skripte, dazu Mauer mit Tor, Wachhaus, Kameras, Zufahrt und Gaerten.
-- Vorbereitung fuer einen spaeteren Raub: Site "Villa" mit unsichtbarer Zone VillaZone und Attribut HeistReady.
-- Ausserdem ersetzt der gepruefte Store-Parkplatz zwei schlichte Asphaltflaechen.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.83
	local map = workspace.Map
	local q = ServerStorage.Quarantine
	local backup = ServerStorage:FindFirstChild("Backup_Update10") or Instance.new("Folder")
	backup.Name = "Backup_Update10"
	backup.Parent = ServerStorage
	local report = {}

	local function stash(inst)
		local all = inst:GetDescendants()
		table.insert(all, inst)
		for _, d in ipairs(all) do
			local tags = CollectionService:GetTags(d)
			if #tags > 0 then
				d:SetAttribute("OrigTags", table.concat(tags, ","))
				for _, t in ipairs(tags) do
					CollectionService:RemoveTag(d, t)
				end
			end
		end
		inst.Parent = backup
	end
	local function posOf(c)
		if c:IsA("BasePart") then
			return c.Position
		elseif c:IsA("Model") then
			return c:GetPivot().Position
		end
	end
	local function clean(src)
		local m = src:Clone()
		if m:IsA("Folder") then
			local mm = Instance.new("Model")
			for _, k in ipairs(m:GetChildren()) do
				k.Parent = mm
			end
			m = mm
		end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ClickDetector") or d:IsA("ProximityPrompt") or d:IsA("JointInstance") or d:IsA("VehicleSeat") or d:IsA("Tool") then
				d:Destroy()
			end
		end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanTouch = true, false
			end
		end
		return m
	end
	-- Modell so setzen, dass seine Unterkante auf y liegt und die Mitte auf (x, z).
	-- Unterkante mit gedrehten Teilen richtig rechnen (sonst zaehlt z. B. eine hochkant gedrehte Platte mit voller Laenge
	-- nach unten und das Modell schwebt).
	local function settle(m, x, y, z)
		local cf = m:GetBoundingBox()
		local low = math.huge
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then
				local c, s = p.CFrame, p.Size
				local ey = math.abs(c.XVector.Y) * s.X + math.abs(c.YVector.Y) * s.Y + math.abs(c.ZVector.Y) * s.Z
				low = math.min(low, p.Position.Y - ey / 2)
			end
		end
		m:PivotTo(m:GetPivot() + Vector3.new(x - cf.X, y - low, z - cf.Z))
	end

	---------------------------------------------------------------------------------------------------------------------
	-- Villa Del Mar
	---------------------------------------------------------------------------------------------------------------------
	local X0, X1, Z0, Z1 = -1057, -803, -817, -583 -- Innenflaeche des Blocks
	local oldSite = map.Sites:FindFirstChild("Villa")
	if oldSite then
		oldSite:Destroy()
	end
	if not map:GetAttribute("VillaCleared") then
		for _, fn in ipairs({ "Neighborhood", "CityGreen", "StreetProps" }) do
			local f = map:FindFirstChild(fn)
			for _, c in ipairs(f and f:GetChildren() or {}) do
				local p = posOf(c)
				if p and p.X > X0 - 2 and p.X < X1 + 2 and p.Z > Z0 - 2 and p.Z < Z1 + 2 and c.Name ~= "StreetLight" and c.Name ~= "Signals" then
					stash(c)
				end
			end
		end
		-- Spielpunkte der alten Haeuser im Grundstueck (Brandorte, Parkplaetze) und Automat vor das Tor
		for _, tag in ipairs({ "FireSpot_Building", "FireSpot_Dumpster", "VehicleParkSpot" }) do
			for _, x in ipairs(CollectionService:GetTagged(tag)) do
				local p = x:IsDescendantOf(map) and posOf(x)
				if p and p.X > X0 and p.X < X1 and p.Z > Z0 and p.Z < Z1 then
					stash(x)
				end
			end
		end
		for _, x in ipairs(CollectionService:GetTagged("Destructible")) do
			local p = x:IsDescendantOf(map) and posOf(x)
			if p and p.X > X0 and p.X < X1 and p.Z > Z0 and p.Z < Z1 then
				x:PivotTo(CFrame.lookAlong(Vector3.new(-797, p.Y, -606), Vector3.xAxis))
			end
		end
		map:SetAttribute("VillaCleared", true)
	end

	local site = Instance.new("Folder")
	site.Name = "Villa"
	site:SetAttribute("HeistReady", true)
	site:SetAttribute("DisplayName", "Villa Del Mar")
	local estate = Instance.new("Model")
	estate.Name = "VillaBuilding"
	local function B(name, x0, x1, y0, y1, z0, z1, color, mat, o)
		return Kit.part(estate, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, mat or M.SmoothPlastic, o)
	end
	local house = clean(q.New_Villa)
	house.Name = "Villa"
	house:ScaleTo(1.3) -- grosszuegiges Anwesen statt Einfamilienhaus
	settle(house, -935, G, -700)
	house.Parent = estate

	-- Mauer rundum, Tor auf der Ostseite
	local WALL, CAP, STONE = rgb(240, 236, 226), rgb(214, 206, 190), rgb(196, 184, 160)
	local H = 7
	local GZ, GW = -648, 13 -- Tormitte, halbe Torbreite
	local function wall(x0, x1, z0, z1)
		B("EstateWall", x0, x1, G, G + H, z0, z1, WALL, M.Plaster)
		B("WallCap", x0 - 0.3, x1 + 0.3, G + H, G + H + 0.5, z0 - 0.3, z1 + 0.3, CAP, M.Limestone, DECOR)
	end
	local W0, W1, V0, V1 = X0 + 2, X1 - 2, Z0 + 2, Z1 - 2
	wall(W0, W1, V0 - 0.8, V0)
	wall(W0, W1, V1, V1 + 0.8)
	wall(W0 - 0.8, W0, V0, V1)
	wall(W1, W1 + 0.8, V0, GZ - GW)
	wall(W1, W1 + 0.8, GZ + GW, V1)
	for _, x in ipairs({ W0, W1 }) do
		for z = V0, V1 + 1, 29 do
			B("WallPillar", x - 1.2, x + 1.2, G, G + H + 1.6, z - 1.2, z + 1.2, STONE, M.Limestone)
			B("PillarLamp", x - 0.5, x + 0.5, G + H + 1.6, G + H + 2.4, z - 0.5, z + 0.5, rgb(255, 236, 196), M.Neon, DECOR)
		end
	end
	for _, z in ipairs({ V0, V1 }) do
		for x = W0, W1 + 1, 32 do
			B("WallPillar", x - 1.2, x + 1.2, G, G + H + 1.6, z - 1.2, z + 1.2, STONE, M.Limestone)
		end
	end
	-- Torpfeiler und schmiedeeisernes Tor (geschlossen; fuer den spaeteren Raub als eigenes Teil)
	for _, s in ipairs({ -1, 1 }) do
		B("GatePillar", W1 - 1.8, W1 + 2.6, G, G + 11, GZ + s * GW - 2.2, GZ + s * GW + 2.2, STONE, M.Limestone)
		B("GatePillarCap", W1 - 2.2, W1 + 3, G + 11, G + 11.8, GZ + s * GW - 2.6, GZ + s * GW + 2.6, CAP, M.Limestone, DECOR)
		B("GateLamp", W1 - 0.4, W1 + 1.2, G + 11.8, G + 13.2, GZ + s * GW - 0.8, GZ + s * GW + 0.8, rgb(255, 230, 180), M.Neon, DECOR)
	end
	local gate = Instance.new("Model")
	gate.Name = "VillaGate"
	local IRON = rgb(28, 28, 30)
	for z = GZ - GW + 1.2, GZ + GW - 1, 1.4 do
		Kit.part(gate, "GateBar", Vector3.new(0.22, 8.6, 0.22), CFrame.new(W1 + 0.4, G + 4.6, z), IRON, M.Metal)
	end
	for _, y in ipairs({ G + 1, G + 4.6, G + 8.6 }) do
		Kit.part(gate, "GateRail", Vector3.new(0.3, 0.35, GW * 2 - 2.4), CFrame.new(W1 + 0.4, y, GZ), IRON, M.Metal)
	end
	local gold = Kit.part(gate, "GateCrest", Vector3.new(0.3, 2.2, 2.2), CFrame.new(W1 + 0.6, G + 6.4, GZ) * CFrame.Angles(0, 0, math.rad(90)), rgb(206, 170, 90), M.Metal, DECOR)
	gold.Shape = Enum.PartType.Cylinder
	gate.Parent = estate
	-- Zufahrt: Pflaster vom Tor bis zum Hof, Rampe vom Gehweg auf die Strasse
	local PAVE = rgb(206, 198, 182)
	B("Driveway", -892, W1, G - 0.05, G + 0.06, GZ - 10, GZ + 10, PAVE, M.Pavement, DECOR)
	B("DrivewayOut", W1 + 0.8, -795, 0.75, 0.86, GZ - 10, GZ + 10, PAVE, M.Pavement, DECOR)
	local rc = Vector3.new(-793, 0.2 + 0.31, GZ)
	Kit.wedge(estate, "DriveRamp", Vector3.new(20, 0.62, 4), CFrame.lookAt(rc, rc + Vector3.xAxis), rgb(60, 62, 68), M.Asphalt)
	-- Wachhaus innen am Tor
	B("GuardHouse", W1 - 14, W1 - 4, G, G + 9, GZ + GW + 2, GZ + GW + 10, WALL, M.Plaster)
	B("GuardRoof", W1 - 15, W1 - 3, G + 9, G + 9.8, GZ + GW + 1, GZ + GW + 11, rgb(150, 112, 86), M.Slate)
	local gw = B("GuardWindow", W1 - 4.2, W1 - 3.9, G + 3.4, G + 7, GZ + GW + 3.5, GZ + GW + 8.5, rgb(110, 160, 180), M.Glass, DECOR)
	gw.Transparency = 0.35
	-- Sicherheitskameras auf den Pfeilern (spaeter fuer den Raub nutzbar)
	local cams = Instance.new("Folder")
	cams.Name = "SecurityCameras"
	for _, e in ipairs({ { W1, V0, -1 }, { W1, V1, -1 }, { W0, V0, 1 }, { W0, V1, 1 }, { W1 - 1, GZ - GW - 2.2, -1 } }) do
		local c = Kit.part(cams, "Camera", Vector3.new(1.6, 0.9, 0.9), CFrame.lookAlong(Vector3.new(e[1], G + H + 3, e[2]), Vector3.new(e[3], -0.4, (e[2] > -700) and -1 or 1)), rgb(236, 236, 236), M.SmoothPlastic)
		Kit.part(cams, "CameraLed", Vector3.new(0.18, 0.18, 0.1), c.CFrame * CFrame.new(0.4, 0.2, -0.5), rgb(255, 40, 40), M.Neon, DECOR)
	end
	cams.Parent = estate
	-- Garten: Palmenallee entlang der Zufahrt, Palmen an der Mauer, Hecken
	for x = -880, -812, 17 do
		for _, s in ipairs({ -1, 1 }) do
			Kit.palm(estate, Vector3.new(x, G, GZ + s * 13.5), 26 + (x % 4), x + s)
		end
	end
	for z = V0 + 12, V1 - 12, 28 do
		Kit.palm(estate, Vector3.new(W0 + 7, G, z), 24 + (z % 5), z)
	end
	for x = W0 + 20, W1 - 20, 30 do
		Kit.palm(estate, Vector3.new(x, G, V0 + 7), 24 + (x % 5), x)
		Kit.palm(estate, Vector3.new(x, G, V1 - 7), 24 + (x % 5), -x)
	end
	for _, e in ipairs({ { W1 - 6, V0 + 4, W1 - 2.5, GZ - GW - 3 }, { W1 - 6, GZ + GW + 12, W1 - 2.5, V1 - 4 } }) do
		B("Hedge", e[1], e[3], G, G + 3.2, e[2], e[4], rgb(48, 104, 60), M.Grass)
	end
	-- Namensschild am Tor (aussen)
	local sign = B("VillaSign", W1 + 2.7, W1 + 2.9, G + 5.2, G + 7.4, GZ - GW - 1.6, GZ - GW + 1.6, rgb(26, 26, 30), M.SmoothPlastic, DECOR)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Right
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.Parent = sign
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.92, 0.7)
	t.Position = UDim2.fromScale(0.04, 0.15)
	t.Font = Enum.Font.Garamond
	t.TextScaled = true
	t.TextColor3 = rgb(214, 178, 100)
	t.Text = "VILLA DEL MAR"
	t.Parent = g
	estate.Parent = site
	-- unsichtbare Zone fuer den spaeteren Raub (noch ohne Tag, damit kein bestehendes System reagiert)
	local zone = Instance.new("Part")
	zone.Name = "VillaZone"
	zone.Anchored, zone.CanCollide, zone.CanQuery, zone.CanTouch = true, false, false, false
	zone.Transparency = 1
	zone.Size = Vector3.new(W1 - W0, 34, V1 - V0)
	zone.CFrame = CFrame.new((W0 + W1) / 2, G + 17, (V0 + V1) / 2)
	zone:SetAttribute("HeistId", "Villa")
	zone.Parent = site
	local poi = Instance.new("Part")
	poi.Name = "MapPOI"
	poi.Anchored, poi.CanCollide, poi.CanQuery, poi.CanTouch = true, false, false, false
	poi.Transparency = 1
	poi.Size = Vector3.one
	poi.Position = Vector3.new(-790, 1.5, GZ)
	poi.Parent = site
	site.Parent = map.Sites
	table.insert(report, "Villa Del Mar gebaut")
	task.wait()

	---------------------------------------------------------------------------------------------------------------------
	-- Parkplaetze
	---------------------------------------------------------------------------------------------------------------------
	local old = map:FindFirstChild("StoreParking")
	if old then
		old:Destroy()
	end
	local pf = Instance.new("Folder")
	pf.Name = "StoreParking"
	pf.Parent = map
	-- Beide Hinterhoefe bekommen wieder die alte Asphaltflaeche (das Store-Modell stand dort schraeg und passte nicht)
	for _, at in ipairs({ Vector3.new(-630, 0, -700), Vector3.new(618, 0, -420) }) do
		local stored = backup:FindFirstChild("Lot_" .. at.X .. "_" .. at.Z)
		if stored then
			local half = stored.Size / 2
			local back = { stored }
			for _, l in ipairs(backup:GetChildren()) do
				if l:IsA("BasePart") and l.Name == "ParkLine" and math.abs(l.Position.X - at.X) < half.X and math.abs(l.Position.Z - at.Z) < half.Z then
					table.insert(back, l)
				end
			end
			stored.Name = "Parking"
			for _, inst in ipairs(back) do
				local all = inst:GetDescendants()
				table.insert(all, inst)
				for _, d in ipairs(all) do
					local tags = d:GetAttribute("OrigTags")
					if tags then
						for t in string.gmatch(tags, "[^,]+") do
							CollectionService:AddTag(d, t)
						end
						d:SetAttribute("OrigTags", nil)
					end
				end
				inst.Parent = map.Blocks
			end
			table.insert(report, string.format("alter Parkplatz bei %.0f,%.0f wiederhergestellt (%d Teile)", at.X, at.Z, #back))
		end
	end
	local targets = {} -- kein Store-Parkplatz mehr (Logik bleibt fuer einen passenderen Ort)
	for _, at in ipairs(targets) do
		local lot
		for _, p in ipairs(map.Blocks:GetChildren()) do
			if p:IsA("BasePart") and p.Name == "Parking" and math.abs(p.Position.X - at.X) < 3 and math.abs(p.Position.Z - at.Z) < 3 then
				lot = p
			end
		end
		local stored = backup:FindFirstChild("Lot_" .. at.X .. "_" .. at.Z)
		if lot or stored then
			local size = lot and lot.Size or stored.Size
			local top = lot and (lot.Position.Y + lot.Size.Y / 2) or (stored.Position.Y + stored.Size.Y / 2)
			if lot then
				lot.Name = "Lot_" .. at.X .. "_" .. at.Z
				stash(lot)
				-- Linien des alten Parkplatzes
				for _, l in ipairs(map.Blocks:GetChildren()) do
					if l:IsA("BasePart") and l.Name == "ParkLine" and math.abs(l.Position.X - at.X) < size.X / 2 and math.abs(l.Position.Z - at.Z) < size.Z / 2 then
						stash(l)
					end
				end
			end
			local m = clean(q.New_Parking)
			m.Name = "Parking"
			local _, s = m:GetBoundingBox()
			m:ScaleTo(math.min(size.X / s.X, size.Z / s.Z))
			settle(m, at.X, top - 0.25, at.Z)
			-- Fahrbahnflaeche (groesste flache Platte) knapp ueber den Gehweg heben
			local big
			for _, p in ipairs(m:GetDescendants()) do
				if p:IsA("BasePart") and (not big or p.Size.X * p.Size.Z > big.Size.X * big.Size.Z) then
					big = p
				end
			end
			if big then
				m:PivotTo(m:GetPivot() + Vector3.new(0, (top + 0.04) - (big.Position.Y + big.Size.Y / 2), 0))
			end
			-- Laternen: Licht fuer die Nacht ueber das bestehende Tag-System
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
					local pl = Instance.new("PointLight")
					pl.Range, pl.Brightness, pl.Color, pl.Shadows, pl.Enabled = 26, 1.2, rgb(255, 240, 214), false, false
					pl.Parent = d
					CollectionService:AddTag(d, "StreetLamp")
				end
			end
			m.Parent = pf
			table.insert(report, string.format("Parkplatz bei %.0f,%.0f ersetzt", at.X, at.Z))
		end
	end
	return table.concat(report, " | ")
end
