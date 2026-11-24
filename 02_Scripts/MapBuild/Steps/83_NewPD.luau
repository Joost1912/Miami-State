-- Schritt 83: Neues Miami State Police Department. Zentral am Boulevard-Kreuz, von dort sind alle Stadtteile schnell erreichbar.
-- Vorn Haupteingang und Lobby, dahinter zwei Flure mit allen Dienstraeumen, hinten Arrestzellen, gesicherter Hof und Garage.
-- Vorhandene Spielpunkte (Dienst, MDT, Leitstelle, Waffenkammer, Garage, Booking, Zellen) werden weiterverwendet.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G, FLOOR, CEIL = 0.8, 1.5, 15.5
	local map = workspace.Map
	local site = map.Sites.Polizei
	local backup = ServerStorage:FindFirstChild("Backup_Update8") or Instance.new("Folder")
	backup.Name = "Backup_Update8"
	backup.Parent = ServerStorage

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

	-- Spielpunkte herausloesen, altes Gebaeude sichern ---------------------------------------------------------------
	local gameplay = site:FindFirstChild("PDGameplay")
	if not gameplay then
		gameplay = Instance.new("Folder")
		gameplay.Name = "PDGameplay"
		gameplay.Parent = site
		local function keep(inst)
			if inst:IsDescendantOf(site) and not inst:IsDescendantOf(gameplay) then
				inst.Parent = gameplay
			end
		end
		for _, tag in ipairs({ "PoliceGarageSpawn", "PoliceGaragePark", "PoliceBooking" }) do
			for _, x in ipairs(CollectionService:GetTagged(tag)) do
				keep(x)
			end
		end
		for _, x in ipairs(CollectionService:GetTagged("Interactable")) do
			if x:IsDescendantOf(site) then
				local t = x:GetAttribute("InteractType")
				if t == "PoliceArmory" then
					keep(x)
				elseif t and t ~= "Door" then
					keep(x)
				end
			end
		end
		for _, n in ipairs({ "PoliceStation", "Assets45", "NewFacade" }) do
			local c = site:FindFirstChild(n)
			if c then
				c.Name = "OldPD_" .. n
				stash(c)
			end
		end
		-- Baufeld im Block leeren
		local X0, X1, Z0, Z1 = -186, 118, -266, -24
		for _, n in ipairs({ "CityGreen" }) do
			for _, c in ipairs(map[n]:GetChildren()) do
				local p = posOf(c)
				if p and p.X > X0 and p.X < X1 and p.Z > Z0 and p.Z < Z1 then
					stash(c)
				end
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
	local old = site:FindFirstChild("PDBuilding")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Model")
	root.Name = "PDBuilding"

	-- Baukasten ---------------------------------------------------------------------------------------------------------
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
	local WALL, TRIM, NAVY, STEEL, DARK = rgb(232, 234, 236), rgb(70, 78, 92), rgb(24, 44, 82), rgb(128, 134, 142), rgb(34, 38, 46)
	local WOOD, BLUE, STONE, GLASS = rgb(112, 80, 56), rgb(44, 120, 240), rgb(214, 210, 200), rgb(108, 152, 176)
	local DOORH = 10
	-- Wand entlang X mit Tueroeffnungen { Mitte, Breite }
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
			B("DoorFrame", a - 0.25, a + 0.05, FLOOR, FLOOR + DOORH, z - 0.42, z + 0.42, DARK, M.Metal, DECOR)
			B("DoorFrame", b - 0.05, b + 0.25, FLOOR, FLOOR + DOORH, z - 0.42, z + 0.42, DARK, M.Metal, DECOR)
			B("DoorFrame", a - 0.25, b + 0.25, FLOOR + DOORH - 0.1, FLOOR + DOORH + 0.2, z - 0.42, z + 0.42, DARK, M.Metal, DECOR)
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
			B("DoorFrame", x - 0.42, x + 0.42, FLOOR, FLOOR + DOORH, a - 0.25, a + 0.05, DARK, M.Metal, DECOR)
			B("DoorFrame", x - 0.42, x + 0.42, FLOOR, FLOOR + DOORH, b - 0.05, b + 0.25, DARK, M.Metal, DECOR)
			cur = b
		end
		if cur < z1 then
			B("Wall", x - 0.3, x + 0.3, FLOOR, CEIL, cur, z1, color or WALL)
		end
	end
	local function lamp(x, z, range)
		local p = B("CeilingLight", x - 3.2, x + 3.2, CEIL - 0.12, CEIL, z - 0.7, z + 0.7, rgb(255, 250, 240), M.Neon, DECOR)
		local l = Instance.new("SurfaceLight")
		l.Face = Enum.NormalId.Bottom
		l.Range, l.Brightness, l.Angle, l.Shadows = range or 24, 1.25, 130, false
		l.Parent = p
	end
	local function floor(x0, x1, z0, z1, color, mat)
		B("RoomFloor", x0, x1, FLOOR - 0.06, FLOOR + 0.03, z0, z1, color, mat or M.SmoothPlastic, DECOR)
	end
	local function desk(x, z, faceS)
		B("Desk", x - 3.4, x + 3.4, FLOOR + 2.6, FLOOR + 2.9, z - 1.6, z + 1.6, WOOD, M.Wood)
		for _, sx in ipairs({ -3, 3 }) do
			B("DeskLeg", x + sx - 0.15, x + sx + 0.15, FLOOR, FLOOR + 2.6, z - 1.4, z + 1.4, DARK, M.Metal, DECOR)
		end
		local s = faceS and 1 or -1
		B("Monitor", x - 1.1, x + 1.1, FLOOR + 3.2, FLOOR + 4.6, z - s * 0.9 - 0.08, z - s * 0.9 + 0.08, rgb(16, 18, 24), M.SmoothPlastic, DECOR)
		B("MonitorGlow", x - 1, x + 1, FLOOR + 3.3, FLOOR + 4.5, z - s * 0.8 - 0.02, z - s * 0.8 + 0.02, rgb(70, 140, 220), M.Neon, DECOR)
		B("MonitorFoot", x - 0.1, x + 0.1, FLOOR + 2.9, FLOOR + 3.2, z - s * 0.9 - 0.1, z - s * 0.9 + 0.1, DARK, M.Metal, DECOR)
		B("ChairSeat", x - 1, x + 1, FLOOR + 1.5, FLOOR + 1.8, z + s * 2.2 - 1, z + s * 2.2 + 1, rgb(30, 32, 38), M.Fabric)
		B("ChairBack", x - 1, x + 1, FLOOR + 1.8, FLOOR + 3.6, z + s * 3.2 - 0.12, z + s * 3.2 + 0.12, rgb(30, 32, 38), M.Fabric, DECOR)
	end
	local function bench(x0, x1, z)
		B("Bench", x0, x1, FLOOR + 1.3, FLOOR + 1.7, z - 1, z + 1, rgb(40, 58, 92), M.Fabric)
		B("BenchLeg", x0 + 0.3, x1 - 0.3, FLOOR, FLOOR + 1.3, z - 0.3, z + 0.3, STEEL, M.Metal, DECOR)
	end
	local function plant(x, z)
		B("Pot", x - 1.1, x + 1.1, FLOOR, FLOOR + 1.9, z - 1.1, z + 1.1, DARK, M.Concrete)
		for _, e in ipairs({ { 0, 3.6, 0, 2.5 }, { 0.7, 3, 0.4, 1.7 }, { -0.7, 3.1, -0.3, 1.7 } }) do
			local b = Kit.part(root, "Shrub", Vector3.one * e[4], CFrame.new(x + e[1], FLOOR + e[2], z + e[3]), rgb(46, 104, 62), M.Grass, DECOR)
			b.Shape = Enum.PartType.Ball
		end
	end
	local function lockers(x0, x1, z, deep)
		for x = x0, x1 - 2, 2.2 do
			B("Locker", x, x + 2.1, FLOOR, FLOOR + 7.6, z, z + deep, rgb(60, 78, 110), M.Metal)
			B("LockerHandle", x + 1.7, x + 1.85, FLOOR + 3.6, FLOOR + 4.5, deep > 0 and z - 0.04 or z + 0.02, deep > 0 and z or z + 0.06, rgb(210, 212, 216), M.Metal, DECOR)
		end
	end
	local function shelf(x0, x1, z0, z1)
		for y = FLOOR + 0.2, FLOOR + 8, 2.6 do
			B("Shelf", x0, x1, y, y + 0.16, z0, z1, STEEL, M.Metal)
		end
		for _, x in ipairs({ x0, x1 - 0.2 }) do
			B("ShelfPost", x, x + 0.2, FLOOR, FLOOR + 8.2, z0, z1, DARK, M.Metal, DECOR)
		end
		local rng = Random.new(math.floor(x0 * 13 + z0))
		for y = FLOOR + 0.36, FLOOR + 7.5, 2.6 do
			for x = x0 + 0.5, x1 - 1.4, 1.5 do
				if rng:NextNumber() > 0.25 then
					B("Box", x, x + 1.2, y, y + rng:NextNumber(0.9, 1.7), z0 + 0.25, z1 - 0.25, ({ rgb(176, 148, 108), rgb(196, 170, 128), rgb(86, 104, 130) })[rng:NextInteger(1, 3)], M.Cardboard, DECOR)
				end
			end
		end
	end

	-- Aussenmasse
	local X0, X1, ZB, ZF = -140, 60, -205, -70
	---------------------------------------------------------------------------------------------------------------------
	-- Grundstueck
	---------------------------------------------------------------------------------------------------------------------
	local ASPHALT, PAVE, GRASS, WHITE = rgb(60, 62, 68), rgb(206, 202, 192), rgb(82, 132, 70), rgb(236, 236, 230)
	local T = G + 0.07
	B("PatrolLot", 68, 110, T - 0.2, T, -258, -36, ASPHALT, M.Asphalt)
	B("StaffLot", -180, -148, T - 0.2, T, -246, -46, ASPHALT, M.Asphalt)
	B("RearYard", -146, 68, T - 0.2, T, -258, -211, ASPHALT, M.Asphalt)
	B("Forecourt", -146, 66, G - 0.05, G + 0.08, -64, -32, PAVE, M.Cobblestone)
	-- Zufahrten
	local function ramp(c, w, dir)
		local h = T - 0.2
		Kit.wedge(root, "DriveRamp", Vector3.new(w, h, 4), CFrame.lookAt(c, c + dir), rgb(54, 56, 62), M.Asphalt)
	end
	B("DriveFront", 68, 88, T - 0.2, T, -36, -26, ASPHALT, M.Asphalt)
	ramp(Vector3.new(78, 0.2 + (T - 0.2) / 2, -24), 20, Vector3.zAxis)
	B("DriveRear", 68, 88, T - 0.2, T, -264, -258, ASPHALT, M.Asphalt)
	ramp(Vector3.new(78, 0.2 + (T - 0.2) / 2, -266), 20, -Vector3.zAxis)
	B("DriveStaff", -186, -180, T - 0.2, T, -150, -128, ASPHALT, M.Asphalt)
	ramp(Vector3.new(-188, 0.2 + (T - 0.2) / 2, -139), 22, -Vector3.xAxis)
	-- Markierungen: Streifenwagen
	for z = -202, -62, 12 do
		B("BayLine", 90, 108, T + 0.01, T + 0.04, z - 0.14, z + 0.14, WHITE, M.SmoothPlastic, DECOR)
	end
	for z = -240, -56, 11 do
		B("StaffLine", -178, -162, T + 0.01, T + 0.04, z - 0.14, z + 0.14, WHITE, M.SmoothPlastic, DECOR)
	end
	for x = -130, 60, 22 do
		B("YardLine", x - 0.14, x + 0.14, T + 0.01, T + 0.04, -222, -212, rgb(240, 196, 70), M.SmoothPlastic, DECOR)
	end
	-- Gruen und Vorplatz
	for _, e in ipairs({ { -146, -60, -56, -36 }, { -6 + 22, 62, -56, -36 } }) do
		B("LawnEdge", e[1] - 0.4, e[2] + 0.4, G, G + 0.5, e[3] - 0.4, e[4] + 0.4, rgb(176, 174, 168), M.Concrete)
		B("Lawn", e[1], e[2], G + 0.5, G + 0.56, e[3], e[4], GRASS, M.Grass, DECOR)
	end
	for _, e in ipairs({ { -130, -46 }, { -102, -46 }, { -74, -46 }, { 28, -46 }, { 48, -46 } }) do
		Kit.palm(root, Vector3.new(e[1], G + 0.5, e[2]), 24 + (e[1] % 3), e[1])
	end
	for x = -56, 12, 8.5 do
		if math.abs(x + 20) > 11 then
			B("Bollard", x - 0.45, x + 0.45, G, G + 3, -35.5, -34.6, DARK, M.Metal)
			B("BollardLed", x - 0.47, x + 0.47, G + 2.5, G + 2.75, -35.52, -34.58, BLUE, M.Neon, DECOR)
		end
	end
	-- Fahnen
	for i, x in ipairs({ -44, 4 }) do
		B("FlagBase", x - 1, x + 1, G, G + 0.8, -55, -53, STEEL, M.Concrete)
		local pole = Kit.part(root, "FlagPole", Vector3.new(36, 0.42, 0.42), CFrame.new(x, G + 18, -54) * CFrame.Angles(0, 0, math.rad(90)), rgb(214, 216, 220), M.Metal)
		pole.Shape = Enum.PartType.Cylinder
		B("Flag", x + 0.25, x + 8, G + 29.5, G + 34.5, -54.05, -53.95, i == 1 and NAVY or rgb(206, 50, 54), M.Fabric, DECOR)
		B("FlagBand", x + 0.25, x + 8, G + 31.4, G + 32.6, -54.08, -53.92, WHITE, M.Fabric, DECOR)
	end
	-- Gesicherter Hof: Zaun, Schranken
	local function fence(ax, az, bx, bz)
		local a, b = Vector3.new(ax, G + 5, az), Vector3.new(bx, G + 5, bz)
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local f = Kit.part(root, "SecurityFence", Vector3.new(len, 10, 0.18), CFrame.fromMatrix((a + b) / 2, dir, Vector3.yAxis, dir:Cross(Vector3.yAxis)), rgb(120, 126, 134), M.DiamondPlate)
		f.Transparency = 0.45
		for i = 0, math.floor(len / 14) do
			local p = a + dir * math.min(len, i * 14)
			B("FencePost", p.X - 0.3, p.X + 0.3, G, G + 11, p.Z - 0.3, p.Z + 0.3, DARK, M.Metal)
		end
	end
	fence(-146, -211, -146, -258)
	fence(-146, -258, 68, -258)
	fence(88, -258, 110, -258)
	fence(110, -258, 110, -36)
	fence(88, -36, 110, -36)
	local function barrier(x, z)
		B("BarrierPost", x - 0.7, x + 0.7, G, G + 3.8, z - 0.7, z + 0.7, rgb(236, 190, 60), M.Metal)
		for i = 0, 3 do
			B("BarrierArm", x + 0.7 + i * 4.3, x + 5 + i * 4.3, G + 3.3, G + 3.8, z - 0.15, z + 0.15, i % 2 == 0 and rgb(206, 44, 48) or WHITE, M.SmoothPlastic, DECOR)
		end
	end
	barrier(69, -37)
	barrier(69, -257)
	-- Flutlicht
	for _, e in ipairs({ { 104, -210 }, { 104, -90 }, { -176, -210 }, { -176, -80 }, { -130, -255 }, { 40, -255 } }) do
		B("LightPole", e[1] - 0.35, e[1] + 0.35, G, G + 26, e[2] - 0.35, e[2] + 0.35, STEEL, M.Metal)
		local l = B("Lamp", e[1] - 3, e[1] + 3, G + 26, G + 26.4, e[2] - 0.9, e[2] + 0.9, rgb(255, 244, 220), M.SmoothPlastic, DECOR)
		local pl = Instance.new("PointLight")
		pl.Range, pl.Brightness, pl.Color, pl.Shadows, pl.Enabled = 46, 1.4, rgb(255, 244, 222), false, false
		pl.Parent = l
		CollectionService:AddTag(l, "StreetLamp")
	end
	task.wait()

	---------------------------------------------------------------------------------------------------------------------
	-- Rohbau
	---------------------------------------------------------------------------------------------------------------------
	B("Foundation", X0 - 6, X1 + 6, 0.2, FLOOR, ZB - 6, ZF + 6, rgb(170, 168, 162), M.Concrete)
	B("Steps", -44, 4, 0.2, 1.15, ZF + 6, ZF + 9, rgb(190, 186, 178), M.Concrete)
	B("Ceiling", X0, X1, CEIL, CEIL + 0.5, ZB, ZF, rgb(238, 238, 236))
	B("UpperFloor", X0, X1, CEIL + 0.5, 33.6, ZB + 0.3, ZF - 0.3, rgb(120, 126, 136), M.Concrete)
	B("Roof", X0 - 1.5, X1 + 1.5, 33.6, 34.6, ZB - 1.5, ZF + 1.5, rgb(70, 76, 86), M.Concrete)
	B("Parapet", X0 - 1.5, X1 + 1.5, 34.6, 36, ZF + 0.5, ZF + 1.5, STONE, M.Limestone)
	B("Parapet", X0 - 1.5, X1 + 1.5, 34.6, 36, ZB - 1.5, ZB - 0.5, STONE, M.Limestone)
	B("Parapet", X0 - 1.5, X0 - 0.5, 34.6, 36, ZB - 1.5, ZF + 1.5, STONE, M.Limestone)
	B("Parapet", X1 + 0.5, X1 + 1.5, 34.6, 36, ZB - 1.5, ZF + 1.5, STONE, M.Limestone)
	for _, e in ipairs({ { -90, -130 }, { -40, -160 }, { 20, -110 } }) do
		B("RoofUnit", e[1] - 7, e[1] + 7, 34.6, 38.6, e[2] - 5, e[2] + 5, rgb(160, 166, 172), M.Metal)
	end
	-- Aussenwaende
	B("OuterW", X0 - 0.6, X0, FLOOR, 33.6, ZB, -119.5, STONE, M.Limestone)
	B("OuterW", X0 - 0.6, X0, FLOOR, 33.6, -114.5, ZF, STONE, M.Limestone)
	B("OuterWHead", X0 - 0.6, X0, FLOOR + DOORH, 33.6, -119.5, -114.5, STONE, M.Limestone)
	B("OuterE", X1, X1 + 0.6, FLOOR, 33.6, ZB, -119.5, STONE, M.Limestone)
	B("OuterE", X1, X1 + 0.6, FLOOR, 33.6, -114.5, ZF, STONE, M.Limestone)
	B("OuterEHead", X1, X1 + 0.6, FLOOR + DOORH, 33.6, -119.5, -114.5, STONE, M.Limestone)
	B("OuterB", X0, X1, FLOOR, 33.6, ZB - 0.6, ZB, STONE, M.Limestone) -- geschlossen: dahinter liegen die Zellen
	-- Fensterbaender an Seiten und Rueckseite
	for z = ZB + 8, ZF - 12, 13 do
		if z < -124 or z > -110 then
			for _, sx in ipairs({ X0 - 0.72, X1 + 0.6 }) do
				B("SideWindow", sx, sx + 0.12, 19, 30, z, z + 8.6, rgb(52, 84, 116), M.Glass, DECOR)
			end
		end
	end
	for x = X0 + 6, X1 - 10, 13 do
		B("RearWindow", x, x + 8.6, 19, 30, ZB - 0.72, ZB - 0.6, rgb(52, 84, 116), M.Glass, DECOR)
	end
	-- Hauptfassade: Glas unten, Naturstein mit Fensterband oben, Eingangsturm in der Mitte
	local FZ = ZF
	local function glassRun(x0, x1)
		local g = B("FrontGlass", x0, x1, FLOOR + 1, CEIL, FZ - 0.05, FZ + 0.1, GLASS, M.Glass)
		g.Transparency = 0.45
		B("FrontSill", x0, x1, FLOOR, FLOOR + 1, FZ - 0.1, FZ + 0.25, DARK, M.Metal)
		local n = math.max(1, math.floor((x1 - x0) / 7))
		for i = 0, n do
			local x = x0 + (x1 - x0) * i / n
			B("Mullion", x - 0.25, x + 0.25, FLOOR, CEIL, FZ - 0.1, FZ + 0.3, DARK, M.Metal)
		end
	end
	glassRun(X0, -26)
	glassRun(-14, X1)
	B("FrontUpper", X0, -50, CEIL, 33.6, FZ, FZ + 0.6, STONE, M.Limestone)
	B("FrontUpper", 10, X1, CEIL, 33.6, FZ, FZ + 0.6, STONE, M.Limestone)
	for x = X0 + 5, X1 - 9, 12.5 do
		if x < -56 or x > 12 then
			B("FrontWindow", x, x + 8.6, 19, 30, FZ + 0.6, FZ + 0.74, rgb(48, 78, 110), M.Glass, DECOR)
			B("WindowSill", x - 0.3, x + 8.9, 18.6, 19, FZ + 0.6, FZ + 1, rgb(190, 186, 176), M.Limestone, DECOR)
		end
	end
	B("BlueBand", X0, X1, CEIL + 0.5, CEIL + 1.1, FZ + 0.6, FZ + 0.76, BLUE, M.Neon, DECOR)
	-- Eingangsturm
	B("TowerGlass", -50, 10, CEIL, 41, FZ + 0.2, FZ + 0.5, rgb(66, 110, 146), M.Glass)
	for x = -50, 10.1, 7.5 do
		B("TowerFin", x - 0.3, x + 0.3, CEIL, 41.5, FZ + 0.2, FZ + 1.4, NAVY, M.Metal)
	end
	for y = 20, 40, 6.5 do
		B("TowerRail", -50, 10, y - 0.15, y + 0.15, FZ + 0.4, FZ + 0.9, NAVY, M.Metal, DECOR)
	end
	B("TowerTop", -51.5, 11.5, 41.5, 43, FZ - 22, FZ + 2, NAVY, M.Metal)
	B("TowerBack", -50, 10, 33.6, 41.5, FZ - 21, FZ, rgb(120, 126, 136), M.Concrete)
	B("TowerSide", -50.3, -50, 33.6, 41.5, FZ - 21, FZ + 0.5, STONE, M.Limestone)
	B("TowerSide", 10, 10.3, 33.6, 41.5, FZ - 21, FZ + 0.5, STONE, M.Limestone)
	label("PDSign", -20, 37.4, FZ + 1.55, 56, 6.2, "POLICE DEPARTMENT", NAVY, Color3.new(1, 1, 1), true, 22)
	label("PDSign2", -20, 25, FZ + 1.5, 40, 3.2, "MIAMI STATE POLICE", NAVY, rgb(240, 208, 120), true, 26)
	-- Portal und Vordach
	for _, x in ipairs({ -27, -13 }) do
		B("Portal", x - 1, x + 1, FLOOR, CEIL - 2.6, FZ, FZ + 2.4, NAVY, M.Metal)
	end
	B("Canopy", -38, -2, CEIL - 3, CEIL - 2, FZ, FZ + 12, NAVY, M.Metal)
	B("CanopyLed", -36, -4, CEIL - 3.1, CEIL - 3, FZ + 1, FZ + 11, rgb(255, 246, 228), M.Neon, DECOR)
	for _, x in ipairs({ -37, -3 }) do
		B("CanopyPost", x - 0.4, x + 0.4, FLOOR, CEIL - 3, FZ + 10.8, FZ + 11.6, STEEL, M.Metal)
	end
	label("Monument", 34, G + 3.4, -35.7, 18, 4.2, "MIAMI STATE POLICE", NAVY, Color3.new(1, 1, 1), true, 24)
	B("MonumentBase", 24, 44, G, G + 6, -37.2, -36, STONE, M.Limestone)
	task.wait()

	---------------------------------------------------------------------------------------------------------------------
	-- Innenraum
	---------------------------------------------------------------------------------------------------------------------
	local C1A, C1B = -124, -110 -- Hauptflur
	local C2A, C2B = -174, -160 -- Zellenflur
	floor(X0, X1, C1A, C1B, rgb(176, 180, 186), M.Slate)
	B("FlurStripe", X0, X1, FLOOR + 0.03, FLOOR + 0.06, C1A + 0.8, C1A + 1.6, NAVY, M.SmoothPlastic, DECOR)
	B("FlurStripe", X0, X1, FLOOR + 0.03, FLOOR + 0.06, C1B - 1.6, C1B - 0.8, NAVY, M.SmoothPlastic, DECOR)
	floor(X0, X1, C2A, C2B, rgb(150, 154, 160), M.Slate)
	floor(-20, -8, C2B, C1A, rgb(176, 180, 186), M.Slate)
	-- Reihe A (vorn)
	floor(-50, 10, C1B, ZF, rgb(226, 224, 216), M.Marble)
	B("LobbyInlay", -36, -4, FLOOR + 0.03, FLOOR + 0.06, -96, -78, NAVY, M.SmoothPlastic, DECOR)
	B("LobbyInlayIn", -34.6, -5.4, FLOOR + 0.06, FLOOR + 0.08, -94.6, -79.4, rgb(214, 212, 204), M.Marble, DECOR)
	floor(-100, -50, C1B, ZF, rgb(120, 134, 152), M.Fabric)
	floor(X0, -100, C1B, ZF, rgb(150, 138, 120), M.WoodPlanks)
	floor(10, X1, C1B, ZF, rgb(52, 58, 70), M.Fabric)
	wallZ(-100, C1B, ZF, {})
	wallZ(-50, C1B, ZF, { { -90, 10 } })
	wallZ(10, C1B, ZF, {})
	wallX(C1B, X0, X1, { { -120, 6 }, { -75, 6 }, { -20, 12 }, { 35, 6 } })
	-- Reihe B
	wallX(C1A, X0, X1, { { -122, 6 }, { -86, 6 }, { -44, 8 }, { -14, 12 }, { 8, 6 }, { 42, 6 } })
	for _, x in ipairs({ -104, -68, 24 }) do
		wallZ(x, C2B, C1A, {})
	end
	wallZ(-20, C2B, C1A, {})
	wallZ(-8, C2B, C1A, {})
	floor(X0, -104, C2B, C1A, rgb(92, 96, 104), M.DiamondPlate)
	floor(-104, -68, C2B, C1A, rgb(166, 176, 186), M.Slate)
	floor(-68, -20, C2B, C1A, rgb(70, 84, 112), M.Fabric)
	floor(-8, 24, C2B, C1A, rgb(120, 134, 152), M.Fabric)
	floor(24, X1, C2B, C1A, rgb(116, 84, 60), M.WoodPlanks)
	-- Reihe C
	wallX(C2B, X0, X1, { { -14, 12 } })
	wallX(C2A, X0, -60, { { -122, 6 }, { -90, 5 }, { -70, 5 } })
	wallZ(-104, ZB, C2A, {})
	wallZ(-80, ZB, C2A, {})
	wallZ(-60, ZB, C2A, {})
	floor(X0, -104, ZB, C2A, rgb(120, 124, 130), M.Slate)
	floor(-104, -60, ZB, C2A, rgb(150, 150, 150), M.Concrete)
	floor(-60, X1, ZB, C2A, rgb(136, 140, 146), M.Concrete)
	-- Schilder ueber den Tueren
	local function sign(x, z, text, south)
		label("RoomSign", x, FLOOR + DOORH + 1.3, z, math.max(9, #text * 0.82), 1.5, text, rgb(52, 64, 86), Color3.new(1, 1, 1), south, 34)
	end
	sign(-120, C1B + 0.42, "BUEROS", false)
	sign(-75, C1B + 0.42, "WARTEBEREICH", false)
	sign(35, C1B + 0.42, "LEITSTELLE", false)
	sign(-122, C1A + 0.42, "WAFFENKAMMER", true)
	sign(-86, C1A + 0.42, "UMKLEIDE", true)
	sign(-44, C1A + 0.42, "BESPRECHUNG", true)
	sign(8, C1A + 0.42, "DIENSTSTELLE", true)
	sign(42, C1A + 0.42, "POLICE CHIEF", true)
	sign(-14, C2B + 0.42, "ARRESTZELLEN", true)
	sign(-122, C2A + 0.42, "BEWEISMITTEL", true)
	sign(-90, C2A + 0.42, "VERHOER 1", true)
	sign(-70, C2A + 0.42, "VERHOER 2", true)
	-- Licht
	for x = X0 + 12, X1 - 8, 26 do
		lamp(x, (C1A + C1B) / 2, 22)
		lamp(x, (C2A + C2B) / 2, 22)
	end
	for _, e in ipairs({ { -20, -80 }, { -20, -98 }, { -75, -90 }, { -120, -90 }, { 35, -90 }, { -122, -142 }, { -86, -142 }, { -44, -142 }, { 8, -142 }, { 42, -142 }, { -122, -190 }, { -92, -190 }, { -70, -190 }, { -30, -190 }, { 30, -190 } }) do
		lamp(e[1], e[2], 26)
	end
	task.wait()

	-- Lobby und Empfang
	B("Reception", -36, -4, FLOOR, FLOOR + 3.8, -103, -100, NAVY, M.Metal)
	B("ReceptionTop", -36.4, -3.6, FLOOR + 3.8, FLOOR + 4.1, -103.4, -99.6, rgb(232, 230, 224), M.Marble)
	local rg = B("ReceptionGlass", -36, -4, FLOOR + 4.1, FLOOR + 7.6, -101.6, -101.45, rgb(190, 220, 232), M.Glass)
	rg.Transparency = 0.65
	label("ReceptionSign", -20, FLOOR + 2, -99.9, 18, 1.6, "EMPFANG", nil, Color3.new(1, 1, 1), true, 30)
	desk(-28, -106.5, true)
	desk(-12, -106.5, true)
	label("Wappen", -20, 11, C1B + 0.45, 18, 2.6, "TO PROTECT AND SERVE", NAVY, rgb(240, 208, 120), true, 30)
	plant(-46, -74)
	plant(6, -74)
	plant(-46, -106)
	plant(6, -106)
	-- Wartebereich
	for _, z in ipairs({ -78, -88, -98 }) do
		bench(-96, -80, z)
		bench(-72, -56, z)
	end
	plant(-96, -106)
	B("InfoBoard", -90, -60, 5, 11, C1B + 0.32, C1B + 0.42, rgb(40, 58, 92), M.SmoothPlastic, DECOR)
	-- Bueros vorn
	for _, e in ipairs({ { -130, -96 }, { -112, -96 }, { -130, -80 }, { -112, -80 } }) do
		desk(e[1], e[2], false)
	end
	shelf(-138, -128, -109, -107)
	plant(-104, -74)
	-- Leitstelle
	for x = 18, 54, 12 do
		desk(x, -80, false)
		desk(x, -98, true)
	end
	B("WallScreen", 13, 58, 7, 14, ZF - 0.35, ZF - 0.25, rgb(14, 18, 26), M.SmoothPlastic, DECOR)
	for i = 0, 3 do
		B("ScreenTile", 14.5 + i * 11, 24.5 + i * 11, 7.6, 13.4, ZF - 0.42, ZF - 0.35, ({ rgb(36, 96, 170), rgb(32, 120, 104), rgb(60, 72, 150), rgb(36, 96, 170) })[i + 1], M.Neon, DECOR)
	end
	-- Waffenkammer
	for z = -156, -130, 6.5 do
		B("WeaponRack", X0 + 0.4, X0 + 2, FLOOR, FLOOR + 9, z, z + 5.5, DARK, M.Metal)
		for y = FLOOR + 2, FLOOR + 8, 2 do
			B("RackGun", X0 + 2, X0 + 2.3, y, y + 0.5, z + 0.5, z + 5, rgb(22, 24, 28), M.Metal, DECOR)
		end
	end
	B("ArmoryCounter", -126, -106, FLOOR, FLOOR + 3.4, -142, -139, STEEL, M.DiamondPlate)
	-- Umkleide
	lockers(-102, -70, C2B + 0.35, 2.2)
	lockers(-102, -92, C1A - 2.5, 2.2)
	lockers(-80, -70, C1A - 2.5, 2.2)
	bench(-100, -72, -146)
	-- Besprechung
	B("BriefTable", -60, -28, FLOOR + 2.6, FLOOR + 3, -148, -138, WOOD, M.Wood)
	for _, x in ipairs({ -58, -30 }) do
		B("BriefLeg", x - 0.4, x + 0.4, FLOOR, FLOOR + 2.6, -147, -139, DARK, M.Metal, DECOR)
	end
	for x = -57, -31, 5.2 do
		for _, s in ipairs({ -1, 1 }) do
			local cz = -143 + s * 7
			B("BriefChair", x - 1, x + 1, FLOOR + 1.5, FLOOR + 1.8, cz - 1, cz + 1, rgb(30, 32, 38), M.Fabric)
			B("BriefChairBack", x - 1, x + 1, FLOOR + 1.8, FLOOR + 3.6, cz + s - 0.12, cz + s + 0.12, rgb(30, 32, 38), M.Fabric, DECOR)
		end
	end
	B("BriefScreen", -60, -28, 6, 12.5, C2B + 0.32, C2B + 0.42, rgb(226, 230, 234), M.SmoothPlastic, DECOR)
	-- Dienststelle (Grossraum)
	for _, x in ipairs({ -1, 16 }) do
		for _, z in ipairs({ -152, -138 }) do
			desk(x, z, false)
		end
	end
	plant(21, -163 + 6)
	-- Chefbuero
	desk(42, -150, true)
	B("ChiefRug", 30, 54, FLOOR + 0.03, FLOOR + 0.06, -148, -132, rgb(30, 42, 72), M.Fabric, DECOR)
	shelf(26, 40, C2B + 0.4, C2B + 2.2)
	shelf(46, 58, C2B + 0.4, C2B + 2.2)
	bench(32, 52, -134)
	plant(56, -128)
	label("ChiefPlate", 42, 11.4, C2B + 0.42, 16, 2, "CHIEF OF POLICE", NAVY, rgb(240, 208, 120), true, 30)
	-- Beweismittel
	for z = ZB + 2, C2A - 5, 6.5 do
		shelf(X0 + 2, X0 + 16, z, z + 2.6)
		shelf(-122, -106, z, z + 2.6)
	end
	-- Verhoerraeume
	for _, x in ipairs({ -92, -70 }) do
		B("InterTable", x - 4.5, x + 4.5, FLOOR + 2.6, FLOOR + 2.95, -192, -186, rgb(120, 124, 130), M.Metal)
		B("InterLeg", x - 0.4, x + 0.4, FLOOR, FLOOR + 2.6, -190, -188, DARK, M.Metal, DECOR)
		for _, s in ipairs({ -1, 1 }) do
			B("InterChair", x - 1, x + 1, FLOOR + 1.5, FLOOR + 1.8, -189 + s * 5 - 1, -189 + s * 5 + 1, rgb(30, 32, 38), M.Metal)
			B("InterChairBack", x - 1, x + 1, FLOOR + 1.8, FLOOR + 3.8, -189 + s * 6, -189 + s * 6 + 0.2, rgb(30, 32, 38), M.Metal, DECOR)
		end
		local mir = B("Mirror", x - 5, x + 5, 6, 11, ZB + 0.05, ZB + 0.15, rgb(150, 178, 190), M.Glass, DECOR)
		mir.Reflectance = 0.35
	end
	task.wait()

	-- Arrestzellen: acht einzelne Zellen, je mit Gitter, Pritsche und Toilette
	local cellW = 15
	local cells = {}
	for _, x in ipairs(CollectionService:GetTagged("JailCell")) do
		if x:IsDescendantOf(map) then
			table.insert(cells, x)
		end
	end
	table.sort(cells, function(a, b)
		return (a:GetAttribute("Cell") or 0) < (b:GetAttribute("Cell") or 0)
	end)
	local cellsF = site:FindFirstChild("PDCells")
	if not cellsF then
		cellsF = Instance.new("Folder")
		cellsF.Name = "PDCells"
		cellsF.Parent = site
	end
	for i = 0, 7 do
		local a, b = -60 + i * cellW, -60 + (i + 1) * cellW
		wallZ(b, ZB, C2A, {}, rgb(196, 198, 200))
		for x = a + 0.7, b - 0.5, 0.95 do
			B("CellBar", x - 0.09, x + 0.09, FLOOR, CEIL, C2A - 0.09, C2A + 0.09, rgb(46, 48, 54), M.Metal)
		end
		B("CellRail", a, b, FLOOR + 5, FLOOR + 5.3, C2A - 0.16, C2A + 0.16, rgb(46, 48, 54), M.Metal)
		B("CellRail", a, b, CEIL - 0.5, CEIL - 0.2, C2A - 0.16, C2A + 0.16, rgb(46, 48, 54), M.Metal)
		B("Bunk", a + 1, a + 9, FLOOR, FLOOR + 2, ZB + 0.6, ZB + 4.4, rgb(60, 72, 96), M.Fabric)
		B("Toilet", b - 3.4, b - 1.2, FLOOR, FLOOR + 1.8, ZB + 0.8, ZB + 3, rgb(226, 228, 230), M.SmoothPlastic)
		label("CellNo", (a + b) / 2, FLOOR + 11.6, C2A + 0.14, 3, 1.4, tostring(i + 1), rgb(52, 64, 86), Color3.new(1, 1, 1), true, 30)
		for k = 1, 2 do
			local c = cells[i * 2 + k]
			if c then
				c.CFrame = CFrame.new(a + (k == 1 and 4.5 or 10.5), FLOOR + 0.1, -183)
				c.Transparency, c.CanCollide = 1, false
				c.Parent = cellsF
			end
		end
	end
	for _, r in ipairs(CollectionService:GetTagged("JailRelease")) do
		if r:IsDescendantOf(map) then
			r.CFrame = CFrame.new(-20, G + 0.2, -48)
			r.Transparency, r.CanCollide = 1, false
			r.Parent = gameplay
		end
	end
	local trakt = map:FindFirstChild("Zellentrakt")
	if trakt then
		stash(trakt)
	end
	-- Booking-Tresen im Zellenflur
	B("BookingDesk", -56, -40, FLOOR, FLOOR + 3.6, -163.2, -161, NAVY, M.Metal)
	B("BookingTop", -56.3, -39.7, FLOOR + 3.6, FLOOR + 3.9, -163.5, -160.7, rgb(226, 224, 218), M.Marble)
	B("HeightChart", 40, 46, FLOOR, 11, C2B - 0.4, C2B - 0.32, rgb(226, 228, 230), M.SmoothPlastic, DECOR)
	task.wait()

	-- Garage im gesicherten Hof -----------------------------------------------------------------------------------------
	local GX0, GX1, GZ0, GZ1 = -70, 62, -256, -226
	B("GarageBody", GX0, GX1, G, 18, GZ0, GZ0 + 1, STONE, M.Limestone)
	B("GarageSide", GX0, GX0 + 1, G, 18, GZ0, GZ1, STONE, M.Limestone)
	B("GarageSide", GX1 - 1, GX1, G, 18, GZ0, GZ1, STONE, M.Limestone)
	B("GarageRoof", GX0 - 1, GX1 + 1, 18, 19, GZ0 - 1, GZ1 + 1, rgb(70, 76, 86), M.Concrete)
	B("GarageBand", GX0, GX1, 15, 18, GZ1 - 0.3, GZ1, NAVY, M.Metal)
	B("GarageFloor", GX0, GX1, T, T + 0.04, GZ0, GZ1, rgb(120, 122, 126), M.Concrete, DECOR)
	local bays = 6
	local bw = (GX1 - GX0) / bays
	for i = 1, bays - 1 do
		B("GaragePier", GX0 + i * bw - 0.7, GX0 + i * bw + 0.7, G, 15, GZ1 - 2, GZ1, STONE, M.Limestone)
		B("BayWall", GX0 + i * bw - 0.15, GX0 + i * bw + 0.15, G, 9, GZ0, GZ1 - 2, rgb(200, 202, 204))
	end
	for i = 0, bays - 1 do
		local x = GX0 + (i + 0.5) * bw
		B("RollUp", x - bw / 2 + 1, x + bw / 2 - 1, 12.6, 15, GZ1 - 0.5, GZ1 - 0.2, rgb(214, 218, 222), M.DiamondPlate, DECOR)
		label("BayNo", x, 16.5, GZ1 + 0.05, 5, 1.5, "BAY " .. (i + 1), nil, Color3.new(1, 1, 1), true, 30)
	end
	label("GarageSign", (GX0 + GX1) / 2, 19.9, GZ1 + 0.1, 30, 1.8, "POLICE MOTOR POOL", NAVY, Color3.new(1, 1, 1), true, 26)
	root.Parent = site
	task.wait()

	-- Spielpunkte einsetzen ---------------------------------------------------------------------------------------------
	local function byType(t)
		local list = {}
		for _, x in ipairs(CollectionService:GetTagged("Interactable")) do
			if x:IsDescendantOf(gameplay) and x:GetAttribute("InteractType") == t then
				table.insert(list, x)
			end
		end
		return list
	end
	local placed = {}
	local function put(x, cf)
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
		placed[#placed + 1] = x.Name
	end
	local y = FLOOR + 3.6
	for i, m in ipairs(byType("PoliceMDT")) do
		put(m, CFrame.new(i == 1 and -1 or 16, y, -138))
	end
	for _, d in ipairs(byType("PoliceDispatch")) do
		put(d, CFrame.new(30, y, -80))
	end
	for _, d in ipairs(byType("PoliceDuty")) do
		B("DutyTerminal", -70.8, -68.4, FLOOR, FLOOR + 6, -132, -129, DARK, M.Metal).Parent = root
		B("DutyScreen", -71, -70.8, FLOOR + 3, FLOOR + 5.4, -131.6, -129.4, rgb(70, 160, 240), M.Neon, DECOR).Parent = root
		put(d, CFrame.new(-71.4, FLOOR + 4, -130.5))
	end
	for _, d in ipairs(byType("PoliceGarage")) do
		B("GarageTerminal", 61.2, 63.2, FLOOR, FLOOR + 5.4, -124, -121.6, DARK, M.Metal).Parent = root
		B("GarageScreen", 63.2, 63.3, FLOOR + 2.6, FLOOR + 4.8, -123.6, -122, rgb(70, 160, 240), M.Neon, DECOR).Parent = root
		put(d, CFrame.new(63.6, FLOOR + 3.6, -122.8))
	end
	for _, d in ipairs(byType("PoliceArmory")) do
		local holder = d:FindFirstAncestorWhichIsA("Model")
		put(d, CFrame.new(-116, FLOOR + 4.4, -140.5))
		if holder then
			placed[#placed + 1] = "Armory:" .. holder.Name
		end
	end
	for _, b in ipairs(CollectionService:GetTagged("PoliceBooking")) do
		if b:IsDescendantOf(site) then
			b.CFrame = CFrame.new(-48, FLOOR + 0.2, -167)
			b.Transparency = 1
			b.CanCollide = false
		end
	end
	local spawns = {}
	for _, s in ipairs(CollectionService:GetTagged("PoliceGarageSpawn")) do
		if s:IsDescendantOf(site) then
			table.insert(spawns, s)
		end
	end
	table.sort(spawns, function(a, b)
		return a.Name < b.Name
	end)
	local Y = T + 3.3
	for i, s in ipairs(spawns) do
		s.CFrame = CFrame.lookAlong(Vector3.new(99, Y, -81 - (i - 1) * 24), -Vector3.xAxis)
	end
	for _, s in ipairs(CollectionService:GetTagged("PoliceGaragePark")) do
		if s:IsDescendantOf(site) then
			-- Mitte des Streifenwagen-Parkplatzes: der Einpark-Radius (70) deckt alle Stellplaetze ab
			s.CFrame = CFrame.lookAlong(Vector3.new(99, Y, -130), -Vector3.xAxis)
		end
	end
	return string.format("PD neu: %d Teile, %d Zellenpunkte, %d Fahrzeugpunkte, gesetzt: %s", #root:GetDescendants(), #cells, #spawns, table.concat(placed, ", "))
end
