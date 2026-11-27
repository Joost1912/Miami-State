-- Schritt 84: Neues Miami General Medical Center. Getrennte Wege: Patienten vorn, Rettungswagen mit eigener Zufahrt zur Notaufnahme,
-- Personal auf dem Westparkplatz, Hubschrauber auf dem Dach. Vorhandene Spielpunkte (Dienst, Ausruestung, Garage, Betten) bleiben.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G, FLOOR, CEIL = 0.8, 1.5, 15.5
	local map = workspace.Map
	local site = map.Sites.Krankenhaus
	local backup = ServerStorage.Backup_Update8

	local function untag(inst)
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
	end
	local function stash(inst)
		untag(inst)
		inst.Parent = backup
	end
	local function posOf(c)
		if c:IsA("BasePart") then
			return c.Position
		elseif c:IsA("Model") then
			return c:GetPivot().Position
		end
	end

	local gameplay = site:FindFirstChild("MDGameplay")
	if not gameplay then
		gameplay = Instance.new("Folder")
		gameplay.Name = "MDGameplay"
		gameplay.Parent = site
		local function keep(x)
			if x:IsDescendantOf(site) and not x:IsDescendantOf(gameplay) then
				x.Parent = gameplay
			end
		end
		for _, tag in ipairs({ "EMSGarageSpawn", "EMSGaragePark", "HospitalBed", "HospitalRespawn" }) do
			for _, x in ipairs(CollectionService:GetTagged(tag)) do
				keep(x)
			end
		end
		for _, x in ipairs(CollectionService:GetTagged("Interactable")) do
			if x:IsDescendantOf(site) and x:GetAttribute("InteractType") ~= "Door" then
				keep(x)
			end
		end
		for _, n in ipairs({ "Hospital", "Assets49", "NewFacade" }) do
			local c = site:FindFirstChild(n)
			if c then
				c.Name = "OldMD_" .. n
				stash(c)
			end
		end
		local X0, X1, Z0, Z1 = -186, 118, -546, -294
		for _, c in ipairs(map.CityGreen:GetChildren()) do
			local p = posOf(c)
			if p and p.X > X0 and p.X < X1 and p.Z > Z0 and p.Z < Z1 then
				stash(c)
			end
		end
		for _, c in ipairs(map.StreetProps:GetChildren()) do
			if c.Name == "Palm" then
				local p = posOf(c)
				if p and p.X > X0 and p.X < X1 and p.Z > Z0 and p.Z < Z1 then
					stash(c)
				end
			end
		end
		for _, c in ipairs(map.Blocks:GetChildren()) do
			if c:IsA("BasePart") and (c.Name == "Driveway" or c.Name == "DriveRamp" or c.Name == "Parking" or c.Name == "ParkLine") then
				local p = c.Position
				if p.X > X0 and p.X < X1 and p.Z > Z0 and p.Z < Z1 then
					stash(c)
				end
			end
		end
	end
	local old = site:FindFirstChild("MDBuilding")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Model")
	root.Name = "MDBuilding"

	local function B(name, x0, x1, y0, y1, z0, z1, color, mat, o)
		return Kit.part(root, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, mat or M.SmoothPlastic, o)
	end
	local function label(name, x, y, z, w, h, text, bg, fg, south, ppm)
		local cf = CFrame.new(x, y, z)
		if south then
			cf = cf * CFrame.Angles(0, math.pi, 0)
		end
		local p = Kit.part(root, name, Vector3.new(w, h, 0.18), cf, bg or Color3.new(), M.SmoothPlastic, DECOR)
		if not bg then
			p.Transparency = 1
		end
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = ppm or 26
		g.MaxDistance = 260
		g.LightInfluence = 0.2
		g.Parent = p
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.94, 0.8)
		t.Position = UDim2.fromScale(0.03, 0.1)
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = fg or Color3.new(1, 1, 1)
		t.Text = text
		t.Parent = g
		return p
	end
	local WALL, TEAL, RED, STEEL, DARK = rgb(240, 243, 243), rgb(0, 132, 142), rgb(214, 38, 48), rgb(150, 156, 162), rgb(46, 52, 60)
	local WHITE, GLASS, TILE, MINT = rgb(246, 247, 247), rgb(120, 184, 196), rgb(222, 228, 228), rgb(196, 226, 222)
	local DOORH = 10
	local function wallX(z, x0, x1, doors, color)
		table.sort(doors or {}, function(a, b)
			return a[1] < b[1]
		end)
		local cur = x0
		for _, d in ipairs(doors or {}) do
			local a, b = d[1] - d[2] / 2, d[1] + d[2] / 2
			if a > cur then
				B("Wall", cur, a, FLOOR, CEIL, z - 0.3, z + 0.3, color or WALL)
			end
			B("WallHead", a, b, FLOOR + DOORH, CEIL, z - 0.3, z + 0.3, color or WALL)
			B("DoorFrame", a - 0.25, a + 0.05, FLOOR, FLOOR + DOORH, z - 0.42, z + 0.42, TEAL, M.Metal, DECOR)
			B("DoorFrame", b - 0.05, b + 0.25, FLOOR, FLOOR + DOORH, z - 0.42, z + 0.42, TEAL, M.Metal, DECOR)
			B("DoorFrame", a - 0.25, b + 0.25, FLOOR + DOORH - 0.1, FLOOR + DOORH + 0.2, z - 0.42, z + 0.42, TEAL, M.Metal, DECOR)
			cur = b
		end
		if cur < x1 then
			B("Wall", cur, x1, FLOOR, CEIL, z - 0.3, z + 0.3, color or WALL)
		end
	end
	local function wallZ(x, z0, z1, doors, color)
		table.sort(doors or {}, function(a, b)
			return a[1] < b[1]
		end)
		local cur = z0
		for _, d in ipairs(doors or {}) do
			local a, b = d[1] - d[2] / 2, d[1] + d[2] / 2
			if a > cur then
				B("Wall", x - 0.3, x + 0.3, FLOOR, CEIL, cur, a, color or WALL)
			end
			B("WallHead", x - 0.3, x + 0.3, FLOOR + DOORH, CEIL, a, b, color or WALL)
			cur = b
		end
		if cur < z1 then
			B("Wall", x - 0.3, x + 0.3, FLOOR, CEIL, cur, z1, color or WALL)
		end
	end
	local function lamp(x, z, range)
		local p = B("CeilingLight", x - 3.2, x + 3.2, CEIL - 0.12, CEIL, z - 0.7, z + 0.7, rgb(250, 254, 255), M.Neon, DECOR)
		local l = Instance.new("SurfaceLight")
		l.Face = Enum.NormalId.Bottom
		l.Range, l.Brightness, l.Angle, l.Shadows = range or 24, 1.3, 130, false
		l.Parent = p
	end
	local function floor(x0, x1, z0, z1, color, mat)
		B("RoomFloor", x0, x1, FLOOR - 0.06, FLOOR + 0.03, z0, z1, color, mat or M.SmoothPlastic, DECOR)
	end
	local function plant(x, z)
		B("Pot", x - 1.1, x + 1.1, FLOOR, FLOOR + 1.9, z - 1.1, z + 1.1, rgb(226, 228, 228), M.SmoothPlastic)
		for _, e in ipairs({ { 0, 3.6, 0, 2.5 }, { 0.7, 3, 0.4, 1.7 }, { -0.7, 3.1, -0.3, 1.7 } }) do
			local b = Kit.part(root, "Shrub", Vector3.one * e[4], CFrame.new(x + e[1], FLOOR + e[2], z + e[3]), rgb(52, 120, 76), M.Grass, DECOR)
			b.Shape = Enum.PartType.Ball
		end
	end
	local function chairs(x0, x1, z)
		for x = x0, x1 - 2, 2.8 do
			B("WaitSeat", x, x + 2.2, FLOOR + 1.5, FLOOR + 1.85, z - 1, z + 1, TEAL, M.SmoothPlastic)
			B("WaitBack", x, x + 2.2, FLOOR + 1.85, FLOOR + 3.7, z + 0.85, z + 1, TEAL, M.SmoothPlastic, DECOR)
		end
		B("WaitRail", x0, x1 - 0.6, FLOOR, FLOOR + 1.5, z - 0.2, z + 0.2, STEEL, M.Metal, DECOR)
	end
	local function desk(x, z, faceS)
		B("Desk", x - 3.4, x + 3.4, FLOOR + 2.6, FLOOR + 2.9, z - 1.6, z + 1.6, rgb(232, 232, 228))
		for _, sx in ipairs({ -3, 3 }) do
			B("DeskLeg", x + sx - 0.15, x + sx + 0.15, FLOOR, FLOOR + 2.6, z - 1.4, z + 1.4, STEEL, M.Metal, DECOR)
		end
		local s = faceS and 1 or -1
		B("Monitor", x - 1.1, x + 1.1, FLOOR + 3.2, FLOOR + 4.6, z - s * 0.9 - 0.08, z - s * 0.9 + 0.08, rgb(18, 22, 28), M.SmoothPlastic, DECOR)
		B("MonitorGlow", x - 1, x + 1, FLOOR + 3.3, FLOOR + 4.5, z - s * 0.8 - 0.02, z - s * 0.8 + 0.02, rgb(70, 200, 200), M.Neon, DECOR)
		B("ChairSeat", x - 1, x + 1, FLOOR + 1.5, FLOOR + 1.8, z + s * 2.2 - 1, z + s * 2.2 + 1, rgb(46, 60, 66), M.Fabric)
		B("ChairBack", x - 1, x + 1, FLOOR + 1.8, FLOOR + 3.6, z + s * 3.2 - 0.12, z + s * 3.2 + 0.12, rgb(46, 60, 66), M.Fabric, DECOR)
	end
	-- Krankenbett, Kopfende Richtung -Z
	local function bed(x, z)
		B("BedFrame", x - 2, x + 2, FLOOR + 1, FLOOR + 1.6, z - 4, z + 4, STEEL, M.Metal)
		B("Mattress", x - 1.8, x + 1.8, FLOOR + 1.6, FLOOR + 2.3, z - 3.8, z + 3.8, rgb(244, 246, 248), M.Fabric)
		B("Blanket", x - 1.85, x + 1.85, FLOOR + 2.3, FLOOR + 2.45, z - 1, z + 3.8, TEAL, M.Fabric, DECOR)
		B("Pillow", x - 1.3, x + 1.3, FLOOR + 2.3, FLOOR + 2.8, z - 3.7, z - 2.3, WHITE, M.Fabric, DECOR)
		B("HeadBoard", x - 2.1, x + 2.1, FLOOR + 1, FLOOR + 4, z - 4.2, z - 4, rgb(200, 206, 210), M.SmoothPlastic)
		for _, s in ipairs({ -1, 1 }) do
			for _, t in ipairs({ -1, 1 }) do
				B("BedLeg", x + s * 1.7 - 0.12, x + s * 1.7 + 0.12, FLOOR, FLOOR + 1, z + t * 3.5 - 0.12, z + t * 3.5 + 0.12, DARK, M.Metal, DECOR)
			end
		end
		-- Monitor und Infusion
		B("VitalPole", x + 3, x + 3.2, FLOOR, FLOOR + 6.4, z - 3.4, z - 3.2, STEEL, M.Metal, DECOR)
		B("VitalScreen", x + 2.5, x + 3.7, FLOOR + 5, FLOOR + 6, z - 3.5, z - 3.1, rgb(18, 22, 28), M.SmoothPlastic, DECOR)
		B("VitalLine", x + 2.6, x + 3.6, FLOOR + 5.45, FLOOR + 5.55, z - 3.11, z - 3.08, rgb(70, 240, 150), M.Neon, DECOR)
		return CFrame.new(x, FLOOR + 3, z)
	end
	local function shelf(x0, x1, z0, z1, color)
		for y = FLOOR + 0.2, FLOOR + 8, 2.6 do
			B("Shelf", x0, x1, y, y + 0.16, z0, z1, STEEL, M.Metal)
		end
		for _, x in ipairs({ x0, x1 - 0.2 }) do
			B("ShelfPost", x, x + 0.2, FLOOR, FLOOR + 8.2, z0, z1, DARK, M.Metal, DECOR)
		end
		local rng = Random.new(math.floor(x0 * 7 + z0))
		for y = FLOOR + 0.36, FLOOR + 7.5, 2.6 do
			for x = x0 + 0.5, x1 - 1.3, 1.4 do
				if rng:NextNumber() > 0.2 then
					B("Box", x, x + 1.1, y, y + rng:NextNumber(0.8, 1.6), z0 + 0.25, z1 - 0.25, color or ({ WHITE, MINT, rgb(180, 210, 236) })[rng:NextInteger(1, 3)], M.SmoothPlastic, DECOR)
				end
			end
		end
	end
	local function cross(x, y, z, size, south)
		local k = size
		local dz = south and 0.1 or -0.1
		B("Cross", x - 0.33 * k, x + 0.33 * k, y - k, y + k, z, z + dz * 2, RED, M.Neon, DECOR)
		B("Cross", x - k, x + k, y - 0.33 * k, y + 0.33 * k, z, z + dz * 2, RED, M.Neon, DECOR)
	end

	local X0, X1, ZB, ZF = -130, 70, -500, -370
	---------------------------------------------------------------------------------------------------------------------
	-- Grundstueck
	---------------------------------------------------------------------------------------------------------------------
	local ASPHALT, PAVE, GRASS, LINE = rgb(60, 62, 68), rgb(220, 218, 210), rgb(84, 136, 72), rgb(236, 236, 230)
	local T = G + 0.07
	local function ramp(c, w, dir)
		Kit.wedge(root, "DriveRamp", Vector3.new(w, T - 0.2, 4), CFrame.lookAt(c, c + dir), rgb(54, 56, 62), M.Asphalt)
	end
	-- Besucherparkplatz vorn mit Vorfahrt
	B("VisitorLot", -130, 62, T - 0.2, T, -352, -304, ASPHALT, M.Asphalt)
	B("DropOff", -44, 8, T - 0.2, T, -370, -352, ASPHALT, M.Asphalt)
	B("DriveVisitor", -44, -20, T - 0.2, T, -304, -296, ASPHALT, M.Asphalt)
	ramp(Vector3.new(-32, 0.2 + (T - 0.2) / 2, -294), 24, Vector3.zAxis)
	for x = -126, 60, 10.5 do
		if x < -50 or x > -14 then
			B("BayLine", x - 0.14, x + 0.14, T + 0.01, T + 0.04, -316, -304, LINE, M.SmoothPlastic, DECOR)
		end
		B("BayLine", x - 0.14, x + 0.14, T + 0.01, T + 0.04, -352, -340, LINE, M.SmoothPlastic, DECOR)
	end
	for _, e in ipairs({ { -130, -46, -364, -352 }, { 12, 62, -364, -352 } }) do
		B("BedEdge", e[1] - 0.4, e[2] + 0.4, G, G + 0.5, e[3] - 0.4, e[4] + 0.4, rgb(176, 174, 168), M.Concrete)
		B("Lawn", e[1], e[2], G + 0.5, G + 0.56, e[3], e[4], GRASS, M.Grass, DECOR)
	end
	for _, x in ipairs({ -118, -96, -74, -56, 24, 42, 58 }) do
		Kit.palm(root, Vector3.new(x, G + 0.5, -358), 22 + (x % 4), x)
	end
	B("Median", -128, 60, G, G + 0.45, -332, -324, rgb(176, 174, 168), M.Concrete)
	B("MedianGrass", -127.4, 59.4, G + 0.45, G + 0.5, -331.4, -324.6, GRASS, M.Grass, DECOR)
	for x = -118, 54, 24 do
		if x < -50 or x > -14 then
			Kit.tree(root, Vector3.new(x, G + 0.45, -328), x)
		end
	end
	B("MedianGap", -46, -18, T - 0.2, G + 0.52, -332.5, -323.5, ASPHALT, M.Asphalt)
	-- Rettungszufahrt: eigene Einfahrt an der Ostseite direkt zur Notaufnahme
	B("EMSLane", 72, 112, T - 0.2, T, -470, -304, ASPHALT, M.Asphalt)
	B("EMSDrive", 80, 104, T - 0.2, T, -304, -296, ASPHALT, M.Asphalt)
	ramp(Vector3.new(92, 0.2 + (T - 0.2) / 2, -294), 24, Vector3.zAxis)
	B("EMSPaint", 73, 75, T + 0.01, T + 0.04, -470, -304, RED, M.SmoothPlastic, DECOR)
	for z = -366, -316, 12.5 do
		B("AmbuBay", 92, 111, T + 0.01, T + 0.04, z - 0.14, z + 0.14, rgb(240, 196, 70), M.SmoothPlastic, DECOR)
	end
	label("EMSOnly", 93, G + 4.4, -302, 13, 2.2, "NUR RETTUNGSDIENST", RED, Color3.new(1, 1, 1), true, 30)
	B("EMSOnlyPost", 92.8, 93.2, G, G + 3.4, -302.2, -301.8, STEEL, M.Metal, DECOR)
	-- Personalparkplatz im Westen
	B("StaffLot", -178, -136, T - 0.2, T, -525, -318, ASPHALT, M.Asphalt)
	B("DriveStaff", -186, -178, T - 0.2, T, -432, -408, ASPHALT, M.Asphalt)
	ramp(Vector3.new(-188, 0.2 + (T - 0.2) / 2, -420), 24, -Vector3.xAxis)
	for z = -522, -322, 11 do
		B("StaffLine", -178, -162, T + 0.01, T + 0.04, z - 0.14, z + 0.14, LINE, M.SmoothPlastic, DECOR)
		B("StaffLine", -152, -136, T + 0.01, T + 0.04, z - 0.14, z + 0.14, LINE, M.SmoothPlastic, DECOR)
	end
	label("StaffSign", -146, G + 4.2, -316.6, 15, 2, "PERSONAL", TEAL, Color3.new(1, 1, 1), true, 30)
	B("StaffPost", -146.2, -145.8, G, G + 3.2, -316.8, -316.4, STEEL, M.Metal, DECOR)
	-- Rueckseite als Gruenflaeche mit Patientengarten
	B("GardenEdge", -130, 70, G, G + 0.45, -540, -506, rgb(176, 174, 168), M.Concrete)
	B("Garden", -129.4, 69.4, G + 0.45, G + 0.5, -539.4, -506.6, GRASS, M.Grass, DECOR)
	B("GardenPath", -129.4, 69.4, G + 0.5, G + 0.54, -525, -520, rgb(226, 214, 190), M.Cobblestone, DECOR)
	for x = -116, 60, 19 do
		if math.floor(x) % 2 == 0 then
			Kit.palm(root, Vector3.new(x, G + 0.5, -532), 21 + (x % 5), x)
		else
			Kit.tree(root, Vector3.new(x, G + 0.5, -513), x)
		end
	end
	for _, e in ipairs({ { -120, -366 }, { 62, -366 }, { 106, -440 }, { -172, -340 }, { -172, -500 } }) do
		B("LightPole", e[1] - 0.3, e[1] + 0.3, G, G + 22, e[2] - 0.3, e[2] + 0.3, STEEL, M.Metal)
		local l = B("Lamp", e[1] - 2.6, e[1] + 2.6, G + 22, G + 22.4, e[2] - 0.8, e[2] + 0.8, rgb(250, 250, 240), M.SmoothPlastic, DECOR)
		local pl = Instance.new("PointLight")
		pl.Range, pl.Brightness, pl.Shadows, pl.Enabled = 42, 1.3, false, false
		pl.Parent = l
		CollectionService:AddTag(l, "StreetLamp")
	end
	task.wait()

	---------------------------------------------------------------------------------------------------------------------
	-- Rohbau
	---------------------------------------------------------------------------------------------------------------------
	B("Foundation", X0 - 4, X1 + 2, 0.2, FLOOR, ZB - 4, ZF + 0.5, rgb(190, 190, 186), M.Concrete)
	B("Apron", -44, 8, 0.2, FLOOR, ZF + 0.5, ZF + 5, rgb(214, 212, 204), M.Concrete)
	B("Ceiling", X0, X1, CEIL, CEIL + 0.5, ZB, ZF, rgb(244, 245, 245))
	B("UpperWing", X0, X1, CEIL + 0.5, 32, ZB + 0.3, ZF - 0.3, rgb(214, 218, 220), M.Concrete)
	B("Roof", X0 - 1.2, X1 + 1.2, 32, 33, ZB - 1.2, ZF + 1.2, rgb(196, 200, 204), M.Concrete)
	-- Hoher Bettenturm in der Mitte
	local TX0, TX1, TZ0, TZ1 = -66, 34, -470, -392
	B("Tower", TX0, TX1, 33, 66, TZ0, TZ1, WHITE, M.SmoothPlastic)
	B("TowerRoof", TX0 - 1, TX1 + 1, 66, 67, TZ0 - 1, TZ1 + 1, rgb(190, 196, 200), M.Concrete)
	for y = 36, 62, 6.2 do
		B("TowerBand", TX0 - 0.1, TX1 + 0.1, y, y + 3.4, TZ1, TZ1 + 0.14, rgb(70, 150, 170), M.Glass, DECOR)
		B("TowerBand", TX0 - 0.1, TX1 + 0.1, y, y + 3.4, TZ0 - 0.14, TZ0, rgb(70, 150, 170), M.Glass, DECOR)
		B("TowerBand", TX0 - 0.14, TX0, y, y + 3.4, TZ0, TZ1, rgb(70, 150, 170), M.Glass, DECOR)
		B("TowerBand", TX1, TX1 + 0.14, y, y + 3.4, TZ0, TZ1, rgb(70, 150, 170), M.Glass, DECOR)
	end
	for x = TX0 + 8, TX1 - 2, 9 do
		B("TowerFin", x - 0.3, x + 0.3, 33, 66, TZ1, TZ1 + 0.5, WHITE, M.SmoothPlastic, DECOR)
	end
	label("TowerName", (TX0 + TX1) / 2, 62.8, TZ1 + 0.6, 72, 5.4, "MIAMI GENERAL", TEAL, Color3.new(1, 1, 1), true, 20)
	cross(TX1 + 0.3 - 12, 46, TZ1 + 0.6, 6, true)
	-- Heliport auf dem Turm
	local hx, hz = (TX0 + TX1) / 2, (TZ0 + TZ1) / 2
	local pad = Kit.part(root, "Helipad", Vector3.new(0.5, 58, 58), CFrame.new(hx, 67.3, hz) * CFrame.Angles(0, 0, math.rad(90)), rgb(62, 66, 74), M.Concrete, DECOR)
	pad.Shape = Enum.PartType.Cylinder
	local padRing = Kit.part(root, "HelipadRing", Vector3.new(0.45, 60, 60), CFrame.new(hx, 67.26, hz) * CFrame.Angles(0, 0, math.rad(90)), rgb(240, 196, 70), M.SmoothPlastic, DECOR)
	padRing.Shape = Enum.PartType.Cylinder
	B("HeliH", hx - 10, hx - 6, 67.54, 67.6, hz - 14, hz + 14, WHITE, M.SmoothPlastic, DECOR)
	B("HeliH", hx + 6, hx + 10, 67.54, 67.6, hz - 14, hz + 14, WHITE, M.SmoothPlastic, DECOR)
	B("HeliH", hx - 6, hx + 6, 67.54, 67.6, hz - 2, hz + 2, WHITE, M.SmoothPlastic, DECOR)
	-- Aussenwaende
	B("OuterW", X0 - 0.6, X0, FLOOR, 32, ZB, -419.5, WHITE)
	B("OuterW", X0 - 0.6, X0, FLOOR, 32, -414.5, ZF, WHITE)
	B("OuterWHead", X0 - 0.6, X0, FLOOR + DOORH, 32, -419.5, -414.5, WHITE)
	B("OuterE", X1, X1 + 0.6, FLOOR, 32, ZB, -427, WHITE)
	B("OuterE", X1, X1 + 0.6, FLOOR, 32, -403, ZF, WHITE)
	B("OuterEHead", X1, X1 + 0.6, FLOOR + 11, 32, -427, -403, WHITE)
	B("OuterB", X0, X1, FLOOR, 32, ZB - 0.6, ZB, WHITE)
	for x = X0 + 5, X1 - 9, 12.5 do
		B("RearWindow", x, x + 8.6, 18.5, 29, ZB - 0.72, ZB - 0.6, rgb(70, 150, 170), M.Glass, DECOR)
		if x < -56 or x > 12 then
			B("FrontWindow", x, x + 8.6, 18.5, 29, ZF + 0.6, ZF + 0.74, rgb(70, 150, 170), M.Glass, DECOR)
		end
	end
	for z = ZB + 6, ZF - 12, 12.5 do
		B("SideWin", X0 - 0.72, X0 - 0.6, 18.5, 29, z, z + 8.6, rgb(70, 150, 170), M.Glass, DECOR)
		B("SideWin", X1 + 0.6, X1 + 0.72, 18.5, 29, z, z + 8.6, rgb(70, 150, 170), M.Glass, DECOR)
	end
	-- Front
	local function glassRun(x0, x1)
		local g = B("FrontGlass", x0, x1, FLOOR + 1, CEIL, ZF - 0.05, ZF + 0.1, GLASS, M.Glass)
		g.Transparency = 0.45
		B("FrontSill", x0, x1, FLOOR, FLOOR + 1, ZF - 0.1, ZF + 0.25, TEAL, M.Metal)
		local n = math.max(1, math.floor((x1 - x0) / 7))
		for i = 0, n do
			local x = x0 + (x1 - x0) * i / n
			B("Mullion", x - 0.22, x + 0.22, FLOOR, CEIL, ZF - 0.1, ZF + 0.3, rgb(210, 214, 216), M.Metal)
		end
	end
	glassRun(X0, -26)
	glassRun(-14, X1)
	B("FrontUpper", X0, X1, CEIL, 32, ZF, ZF + 0.6, WHITE)
	B("TealBand", X0, X1, CEIL + 0.5, CEIL + 1.5, ZF + 0.6, ZF + 0.78, TEAL, M.SmoothPlastic, DECOR)
	label("MainName", -20, 24.6, ZF + 0.8, 62, 6, "MIAMI GENERAL MEDICAL CENTER", TEAL, Color3.new(1, 1, 1), true, 22)
	cross(-62, 24.6, ZF + 0.78, 3.4, true)
	cross(22, 24.6, ZF + 0.78, 3.4, true)
	for _, x in ipairs({ -27, -13 }) do
		B("Portal", x - 0.8, x + 0.8, FLOOR, CEIL - 2.6, ZF, ZF + 2, TEAL, M.Metal)
	end
	B("EntryCanopy", -44, 8, CEIL - 3, CEIL - 2, ZF, ZF + 18, rgb(240, 242, 242))
	B("EntryCanopyEdge", -44.2, 8.2, CEIL - 3.2, CEIL - 2.9, ZF + 17.8, ZF + 18.2, TEAL, M.Neon, DECOR)
	B("EntryLight", -40, 4, CEIL - 3.1, CEIL - 3, ZF + 2, ZF + 16, rgb(255, 250, 240), M.Neon, DECOR)
	for _, x in ipairs({ -43, 7 }) do
		B("EntryPost", x - 0.45, x + 0.45, G, CEIL - 3, ZF + 16.6, ZF + 17.5, STEEL, M.Metal)
	end
	label("Eingang", -20, CEIL - 1.4, ZF + 18.25, 22, 1.7, "HAUPTEINGANG", nil, TEAL, true, 30)
	-- Notaufnahme an der Ostseite mit Rampe und Vordach
	B("ERFloorRamp", X1 + 0.6, 74, 0.2, FLOOR, -428, -402, rgb(214, 212, 204), M.Concrete)
	B("ERCanopy", X1, 108, CEIL - 2.4, CEIL - 1.2, -440, -390, rgb(240, 242, 242))
	B("ERCanopyEdge", 107.6, 108.2, CEIL - 3, CEIL - 0.8, -440.3, -389.7, RED, M.Neon, DECOR)
	B("ERCanopyEdge", X1, 108.2, CEIL - 3, CEIL - 0.8, -390.3, -389.7, RED, M.Neon, DECOR)
	for _, z in ipairs({ -438, -392 }) do
		B("ERPost", 106.4, 107.4, G, CEIL - 2.4, z - 0.5, z + 0.5, STEEL, M.Metal)
	end
	label("ERSign", 89, CEIL - 1.8, -389.5, 34, 2.4, "NOTAUFNAHME", RED, Color3.new(1, 1, 1), true, 26)
	-- Schild auch fuer Fahrer von Sueden/Osten
	local er2 = label("ERSide", X1 + 0.8, 24.5, -415, 38, 5.2, "NOTAUFNAHME", RED, Color3.new(1, 1, 1), false, 20)
	er2.CFrame = CFrame.new(X1 + 0.8, 24.5, -415) * CFrame.Angles(0, -math.pi / 2, 0)
	for _, s in ipairs({ -1, 1 }) do
		local dz = 0
		B("ERDoor", X1 - 0.1, X1 + 0.1, FLOOR + 11, FLOOR + 11.6, -415 + s * 12 - 0.4 + dz, -415 + s * 12 + 0.4, TEAL, M.Metal, DECOR)
	end
	task.wait()

	---------------------------------------------------------------------------------------------------------------------
	-- Innenraum
	---------------------------------------------------------------------------------------------------------------------
	local C1A, C1B, C2A, C2B = -424, -410, -476, -462
	floor(X0, X1, C1A, C1B, TILE, M.Marble)
	floor(X0, X1, C2A, C2B, TILE, M.Marble)
	for _, z in ipairs({ C1A + 1, C1B - 1.6, C2A + 1, C2B - 1.6 }) do
		B("GuideLine", X0, X1, FLOOR + 0.03, FLOOR + 0.06, z, z + 0.6, TEAL, M.SmoothPlastic, DECOR)
	end
	B("GuideRed", X0 + 72, X1, FLOOR + 0.06, FLOOR + 0.09, C1B - 3, C1B - 2.4, RED, M.SmoothPlastic, DECOR)
	floor(-28, -16, C2B, C1A, TILE, M.Marble)
	-- Reihe A
	floor(-56, 10, C1B, ZF, rgb(234, 236, 234), M.Marble)
	floor(-112, -56, C1B, ZF, MINT, M.SmoothPlastic)
	floor(X0, -112, C1B, ZF, rgb(226, 224, 216), M.WoodPlanks)
	floor(10, X1, C1B, ZF, rgb(206, 226, 226), M.SmoothPlastic)
	wallZ(-112, C1B, ZF, {})
	wallZ(-56, C1B, ZF, { { -390, 12 } })
	wallZ(10, C1B, ZF, {})
	wallX(C1B, X0, X1, { { -121, 6 }, { -84, 6 }, { -22, 12 }, { 40, 12 } })
	-- Reihe B
	wallX(C1A, X0, X1, { { -113, 6 }, { -79, 6 }, { -45, 6 }, { -22, 12 }, { 1, 6 }, { 44, 10 } })
	for _, x in ipairs({ -96, -62, -28, -16, 18 }) do
		wallZ(x, C2B, C1A, {})
	end
	floor(X0, -62, C2B, C1A, rgb(214, 232, 230), M.SmoothPlastic)
	floor(-62, -28, C2B, C1A, rgb(224, 232, 240), M.SmoothPlastic)
	floor(-16, 18, C2B, C1A, rgb(224, 232, 240), M.SmoothPlastic)
	floor(18, X1, C2B, C1A, rgb(176, 214, 210), M.SmoothPlastic)
	-- Reihe C
	wallX(C2B, X0, X1, { { -22, 12 } })
	wallX(C2A, X0, X1, { { -120, 6 }, { -100, 6 }, { -80, 6 }, { -60, 6 }, { -35, 6 }, { -5, 6 }, { 25, 6 }, { 55, 6 } })
	for _, x in ipairs({ -110, -90, -70, -50, -20, 10, 40 }) do
		wallZ(x, ZB, C2A, {})
	end
	floor(X0, -50, ZB, C2A, rgb(232, 236, 234), M.SmoothPlastic)
	floor(-50, -20, ZB, C2A, rgb(196, 176, 150), M.WoodPlanks)
	floor(-20, 10, ZB, C2A, rgb(190, 200, 208), M.Slate)
	floor(10, 40, ZB, C2A, rgb(150, 116, 86), M.WoodPlanks)
	floor(40, X1, ZB, C2A, rgb(170, 176, 182), M.Concrete)
	local function sign(x, z, text, south, color)
		label("RoomSign", x, FLOOR + DOORH + 1.3, z, math.max(8, #text * 0.82), 1.5, text, color or TEAL, Color3.new(1, 1, 1), south, 34)
	end
	sign(-121, C1B + 0.42, "AERZTE")
	sign(-84, C1B + 0.42, "WARTEBEREICH")
	sign(40, C1B + 0.42, "NOTAUFNAHME", false, RED)
	sign(-113, C1A + 0.42, "BEHANDLUNG 1", true)
	sign(-79, C1A + 0.42, "BEHANDLUNG 2", true)
	sign(-45, C1A + 0.42, "UNTERSUCHUNG 1", true)
	sign(1, C1A + 0.42, "UNTERSUCHUNG 2", true)
	sign(44, C1A + 0.42, "OP-BEREICH", true, RED)
	sign(-22, C2B + 0.42, "STATION", true)
	for i, x in ipairs({ -120, -100, -80, -60 }) do
		sign(x, C2A + 0.42, "ZIMMER " .. i, true)
	end
	sign(-35, C2A + 0.42, "PERSONAL", true)
	sign(-5, C2A + 0.42, "UMKLEIDE", true)
	sign(25, C2A + 0.42, "LEITUNG", true)
	sign(55, C2A + 0.42, "LAGER", true)
	for x = X0 + 12, X1 - 8, 26 do
		lamp(x, (C1A + C1B) / 2, 22)
		lamp(x, (C2A + C2B) / 2, 22)
	end
	for _, e in ipairs({ { -22, -380 }, { -22, -398 }, { -84, -390 }, { -121, -390 }, { 40, -382 }, { 40, -400 }, { -113, -443 }, { -79, -443 }, { -45, -443 }, { 1, -443 }, { 44, -443 }, { -120, -488 }, { -100, -488 }, { -80, -488 }, { -60, -488 }, { -35, -488 }, { -5, -488 }, { 25, -488 }, { 55, -488 } }) do
		lamp(e[1], e[2], 24)
	end
	task.wait()

	-- Empfang
	B("Reception", -40, -6, FLOOR, FLOOR + 3.8, -405, -402, TEAL, M.SmoothPlastic)
	B("ReceptionTop", -40.4, -5.6, FLOOR + 3.8, FLOOR + 4.1, -405.4, -401.6, WHITE, M.Marble)
	label("ReceptionSign", -23, FLOOR + 2, -401.9, 22, 1.7, "EMPFANG & ANMELDUNG", nil, Color3.new(1, 1, 1), true, 28)
	desk(-32, -407.4, true)
	desk(-14, -407.4, true)
	plant(-52, -374)
	plant(6, -374)
	plant(-52, -406)
	plant(6, -406)
	cross(-23, 11.8, C1B + 0.36, 1.6, true)
	-- Wartebereich
	for _, z in ipairs({ -378, -388, -398 }) do
		chairs(-108, -86, z)
		chairs(-82, -60, z)
	end
	plant(-108, -406)
	B("InfoScreen", -100, -68, 6, 11, C1B + 0.32, C1B + 0.42, rgb(20, 40, 48), M.SmoothPlastic, DECOR)
	label("InfoText", -84, 8.5, C1B + 0.45, 28, 3.2, "BITTE MELDEN SIE SICH AM EMPFANG", nil, rgb(120, 230, 220), true, 28)
	-- Aerztebuero vorn
	desk(-121, -394, false)
	desk(-121, -380, false)
	shelf(-129, -116, -409, -407)
	-- Notaufnahme: Trauma-Betten mit Vorhaengen
	local beds = {}
	for i, x in ipairs({ 18, 32, 46, 60 }) do
		table.insert(beds, bed(x, -380))
		if i < 4 then
			local c = B("Curtain", x + 6.6, x + 6.8, FLOOR, 12, ZF - 18, ZF - 1, rgb(160, 214, 210), M.Fabric)
			c.CanCollide = false
			c.Transparency = 0.15
		end
	end
	B("TriageDesk", 16, 30, FLOOR, FLOOR + 3.4, -408, -405, WHITE, M.SmoothPlastic)
	B("CartMed", 58, 64, FLOOR, FLOOR + 3.6, -408, -404, RED, M.Metal)
	-- Behandlungs- und Untersuchungsraeume
	for _, x in ipairs({ -113, -79 }) do
		table.insert(beds, bed(x, -445))
		B("MedCabinet", x - 12, x - 6, FLOOR + 5, FLOOR + 9, C2B + 0.32, C2B + 1.5, WHITE, M.SmoothPlastic)
		B("Sink", x + 6, x + 11, FLOOR + 2.6, FLOOR + 3.2, C2B + 0.32, C2B + 2.3, rgb(214, 220, 224), M.Metal)
		B("SinkBase", x + 6, x + 11, FLOOR, FLOOR + 2.6, C2B + 0.32, C2B + 2.1, WHITE)
	end
	for _, x in ipairs({ -45, 1 }) do
		table.insert(beds, bed(x - 6, -445))
		desk(x + 7, -446, false)
		B("Scanner", x - 14, x - 11, FLOOR, FLOOR + 7, C1A - 4, C1A - 1, rgb(226, 232, 236))
		B("ScannerScreen", x - 13.6, x - 11.4, FLOOR + 5, FLOOR + 6.6, C1A - 4.05, C1A - 3.98, rgb(70, 200, 200), M.Neon, DECOR)
	end
	-- OP-Saal
	B("ORTable", 40, 48, FLOOR + 2.6, FLOOR + 3.2, -450, -436, rgb(60, 110, 120), M.Metal)
	B("ORBase", 42.5, 45.5, FLOOR, FLOOR + 2.6, -446, -440, STEEL, M.Metal)
	local or1 = Kit.part(root, "ORLamp", Vector3.new(0.5, 7, 7), CFrame.new(44, 11.2, -443) * CFrame.Angles(0, 0, math.rad(90)), rgb(250, 252, 252), M.Neon, DECOR)
	or1.Shape = Enum.PartType.Cylinder
	local sl = Instance.new("SpotLight")
	sl.Face, sl.Range, sl.Angle, sl.Brightness = Enum.NormalId.Left, 16, 80, 2.2
	sl.Parent = or1
	B("ORArm", 43.8, 44.2, 11.4, CEIL, -443.2, -442.8, STEEL, M.Metal, DECOR)
	for _, x in ipairs({ 24, 62 }) do
		B("ORMachine", x - 3, x + 3, FLOOR, FLOOR + 7.5, -456, -450, rgb(214, 220, 224), M.Metal)
		B("ORScreen", x - 2.4, x + 2.4, FLOOR + 5, FLOOR + 7, -449.98, -449.9, rgb(70, 240, 170), M.Neon, DECOR)
	end
	B("ORInstr", 52, 60, FLOOR + 3, FLOOR + 3.3, -436, -432, STEEL, M.Metal)
	B("ORInstrLeg", 55.6, 56.4, FLOOR, FLOOR + 3, -434.4, -433.6, DARK, M.Metal, DECOR)
	-- Patientenzimmer
	for _, x in ipairs({ -120, -100, -80, -60 }) do
		table.insert(beds, bed(x - 4, -490))
		table.insert(beds, bed(x + 4, -490))
	end
	-- Personal, Umkleide, Leitung, Lager
	B("StaffTable", -42, -28, FLOOR + 2.6, FLOOR + 3, -492, -484, rgb(232, 232, 228))
	B("StaffLeg", -36, -34, FLOOR, FLOOR + 2.6, -489, -487, STEEL, M.Metal, DECOR)
	B("Kitchen", -49, -21, FLOOR, FLOOR + 3.4, ZB + 0.2, ZB + 3, rgb(204, 210, 214), M.SmoothPlastic)
	for x = -18, 7, 2.2 do
		B("Locker", x, x + 2.1, FLOOR, FLOOR + 7.6, ZB + 0.2, ZB + 2.4, TEAL, M.Metal)
	end
	B("Bench", -16, 6, FLOOR + 1.3, FLOOR + 1.7, -488, -485, rgb(226, 226, 222), M.Wood)
	desk(25, -490, true)
	shelf(12, 22, ZB + 0.3, ZB + 2.1)
	shelf(28, 38, ZB + 0.3, ZB + 2.1)
	for z = ZB + 1, C2A - 5, 6 do
		shelf(42, 54, z, z + 2.4)
		shelf(57, 69, z, z + 2.4)
	end
	root.Parent = site
	task.wait()

	-- Spielpunkte einsetzen ---------------------------------------------------------------------------------------------
	local function byType(t)
		for _, x in ipairs(CollectionService:GetTagged("Interactable")) do
			if x:IsDescendantOf(gameplay) and x:GetAttribute("InteractType") == t then
				return x
			end
		end
	end
	local function put(x, cf)
		if not x then
			return
		end
		if x:IsA("Model") then
			x:PivotTo(cf)
		else
			x.CFrame = cf
			x.Transparency = 1
			for _, c in ipairs(x:GetChildren()) do
				if c:IsA("BasePart") then
					c.Transparency = 1
				end
			end
		end
	end
	-- Dienstterminals in der Rettungswache hinter der Notaufnahme
	local function terminal(z, color)
		B("Terminal", 69.0, 70, FLOOR, FLOOR + 6, z - 1.4, z + 1.4, DARK, M.Metal)
		B("TerminalScreen", 68.9, 69, FLOOR + 3, FLOOR + 5.4, z - 1.1, z + 1.1, color, M.Neon, DECOR)
	end
	terminal(C1B + 10, rgb(70, 220, 220))
	terminal(C1A - 5, rgb(70, 220, 220))
	terminal(C1A - 10, rgb(240, 90, 90))
	-- Dienstantritt direkt vor dem Empfang in der Lobby
	B("DutyTerminal", -48.2, -45.8, FLOOR, FLOOR + 6, -403.4, -400.6, DARK, M.Metal)
	B("DutyScreen", -48, -46, FLOOR + 3, FLOOR + 5.4, -400.6, -400.5, rgb(70, 220, 220), M.Neon, DECOR)
	put(byType("EMSDuty"), CFrame.new(-47, FLOOR + 4, -400))
	put(byType("EMSDispatch"), CFrame.new(68.4, FLOOR + 4, C1B + 10))
	put(byType("EMSEquipment"), CFrame.new(68.4, FLOOR + 4, C1A - 5))
	put(byType("EMSGarage"), CFrame.new(68.4, FLOOR + 4, C1A - 10))
	local bedParts = {}
	for _, x in ipairs(CollectionService:GetTagged("HospitalBed")) do
		if x:IsDescendantOf(gameplay) then
			table.insert(bedParts, x)
		end
	end
	for i, x in ipairs(bedParts) do
		local cf = beds[((i - 1) % #beds) + 1]
		if x:IsA("Model") then
			x:PivotTo(cf)
		else
			x.CFrame = cf
			x.Transparency = 1
			x.CanCollide = false
		end
	end
	for _, r in ipairs(CollectionService:GetTagged("HospitalRespawn")) do
		if r:IsDescendantOf(gameplay) then
			r.CFrame = CFrame.new(-22, FLOOR + 0.6, -392)
			r.Transparency, r.CanCollide = 1, false
		end
	end
	local Y = T + 3.3
	local spawns = {}
	for _, s in ipairs(CollectionService:GetTagged("EMSGarageSpawn")) do
		if s:IsDescendantOf(gameplay) then
			table.insert(spawns, s)
		end
	end
	table.sort(spawns, function(a, b)
		return a.Name < b.Name
	end)
	for i, s in ipairs(spawns) do
		s.CFrame = CFrame.lookAlong(Vector3.new(101, Y, -360 + (i - 1) * 25), -Vector3.xAxis)
	end
	for _, s in ipairs(CollectionService:GetTagged("EMSGaragePark")) do
		if s:IsDescendantOf(gameplay) then
			s.CFrame = CFrame.lookAlong(Vector3.new(101, Y, -323), -Vector3.xAxis)
		end
	end
	-- Automat und Lotto stehen nicht mehr im Gebaeude
	local moved = {}
	local nx = -120
	for _, c in ipairs(map.Gameplay:GetChildren()) do
		local p = posOf(c)
		if p and p.X > X0 - 8 and p.X < 112 and p.Z > ZB - 8 and p.Z < -300 and p.Y < 40 and c:IsA("Model") then
			c:PivotTo(CFrame.lookAlong(Vector3.new(nx, p.Y, -300.5), Vector3.zAxis))
			nx += 14
			table.insert(moved, c.Name)
		end
	end
	return string.format("MD neu: %d Teile, %d Bettpunkte, %d Fahrzeugpunkte, versetzt: %s", #root:GetDescendants(), #bedParts, #spawns, table.concat(moved, ", "))
end
