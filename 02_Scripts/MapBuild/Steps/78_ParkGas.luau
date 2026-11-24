-- Schritt 78: Bayfront Park neu (gepruefter Basketballplatz und Brunnen aus dem Creator Store, ohne Skripte) und
-- Tankstellenblock aufgeraeumt: klare Zufahrten, Gruenstreifen, Reifenservice statt zufaellig verteilter Hochhaeuser.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.8
	local map = workspace.Map
	local backup = ServerStorage.Backup_Update7
	local q = ServerStorage.Quarantine
	local rng = Random.new(7800)

	local function stash(inst)
		for _, d in ipairs({ inst, unpack(inst:GetDescendants()) }) do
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
	local STRIP = { "LuaSourceContainer", "Sound", "ProximityPrompt", "ClickDetector", "Camera", "JointInstance", "WeldConstraint", "Humanoid", "Tool" }
	local function clean(name)
		local c = q[name]:Clone()
		for _, d in ipairs(c:GetDescendants()) do
			for _, k in ipairs(STRIP) do
				if d:IsA(k) then
					d:Destroy()
					break
				end
			end
		end
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanTouch = true, false
			end
		end
		return c
	end
	local function posOf(c)
		if c:IsA("BasePart") then
			return c.Position
		elseif c:IsA("Model") then
			return c:GetPivot().Position
		end
	end

	---------------------------------------------------------------------------------------------------------------------
	-- PARK
	---------------------------------------------------------------------------------------------------------------------
	local old = map:FindFirstChild("BayfrontPark")
	if old then
		old:Destroy()
	end
	local park = Instance.new("Folder")
	park.Name = "BayfrontPark"
	local X0, X1, Z0, Z1 = -172, 104, -813, -587
	local CX, CZ = -34, -700
	local function P(name, size, cf, color, mat, o)
		return Kit.part(park, name, size, cf, color, mat or M.SmoothPlastic, o)
	end
	local function flat(name, x0, x1, z0, z1, top, h, color, mat, o)
		return P(name, Vector3.new(x1 - x0, h, z1 - z0), CFrame.new((x0 + x1) / 2, top - h / 2, (z0 + z1) / 2), color, mat, o)
	end
	local court = map.Gameplay:FindFirstChild("BayfrontCourt")
	local hoops = {}
	if court then
		for _, c in ipairs(court:GetChildren()) do
			if c.Name == "HoopsInteract" then
				table.insert(hoops, c)
			else
				stash(c)
			end
		end
	end
	for _, c in ipairs(map.Blocks:GetChildren()) do
		if (c.Name == "Fountain" or c.Name == "FountainWater") and (c.Position - Vector3.new(CX, c.Position.Y, CZ)).Magnitude < 30 then
			stash(c)
		end
	end
	-- Palmen im Baufeld von Platz und Plaza weg
	local CC = Vector3.new(-105, 0, -760)
	for _, c in ipairs(map.StreetProps:GetChildren()) do
		if c.Name == "Palm" then
			local p = posOf(c)
			if p and p.X > X0 and p.X < X1 and p.Z > Z0 - 20 and p.Z < Z1 + 20 then
				local inCourt = math.abs(p.X - CC.X) < 68 and math.abs(p.Z - CC.Z) < 46
				local inPlaza = (Vector3.new(p.X, 0, p.Z) - Vector3.new(CX, 0, CZ)).Magnitude < 42
				local onWalk = p.Z > Z1 - 2 or p.Z < Z0 + 2 or p.X < X0 + 2 or p.X > X1 - 2
				if inCourt or inPlaza or onWalk then
					stash(c)
				end
			end
		end
	end

	-- Wege heller, mit Einfassung
	local STONE, EDGE = rgb(226, 214, 190), rgb(150, 142, 128)
	local TOP = G + 0.18
	flat("PathEdge", X0, X1, CZ - 6, CZ + 6, TOP - 0.02, 0.1, EDGE, M.Concrete, DECOR)
	flat("PathEdge", CX - 6, CX + 6, Z0, Z1, TOP - 0.02, 0.1, EDGE, M.Concrete, DECOR)
	flat("Path", X0, X1, CZ - 5, CZ + 5, TOP, 0.1, STONE, M.Cobblestone, DECOR)
	flat("Path", CX - 5, CX + 5, Z0, Z1, TOP, 0.1, STONE, M.Cobblestone, DECOR)
	-- Plaza mit Brunnen
	local plaza = P("Plaza", Vector3.new(0.14, 76, 76), CFrame.new(CX, TOP + 0.02, CZ) * CFrame.Angles(0, 0, math.rad(90)), STONE, M.Cobblestone, DECOR)
	plaza.Shape = Enum.PartType.Cylinder
	local ring = P("PlazaRing", Vector3.new(0.12, 79, 79), CFrame.new(CX, TOP, CZ) * CFrame.Angles(0, 0, math.rad(90)), EDGE, M.Concrete, DECOR)
	ring.Shape = Enum.PartType.Cylinder
	local fountain = clean("Fountain_A")
	fountain.Name = "ParkFountain"
	local fc, fs = fountain:GetBoundingBox()
	fountain:PivotTo(fountain:GetPivot() + (Vector3.new(CX, TOP + 0.05 + fs.Y / 2, CZ) - fc.Position))
	fountain.Parent = park

	-- Basketballplatz
	local bb = clean("Court_A")
	bb.Name = "ParkCourt"
	local bc, bs = bb:GetBoundingBox()
	local yaw = bs.Z > bs.X and CFrame.Angles(0, math.pi / 2, 0) or CFrame.new()
	bb:PivotTo(CFrame.new(CC.X, G + 0.3 + bs.Y / 2, CC.Z) * yaw * bc:ToObjectSpace(bb:GetPivot()))
	bb.Parent = park
	local b2, s2 = bb:GetBoundingBox()
	local minY = math.huge
	for _, d in ipairs(bb:GetDescendants()) do
		if d:IsA("BasePart") then
			minY = math.min(minY, d.Position.Y - d.Size.Y / 2)
		end
	end
	bb:PivotTo(bb:GetPivot() + Vector3.new(0, G + 0.12 - minY, 0))
	local long = math.max(s2.X, s2.Z) / 2
	for i, h in ipairs(hoops) do
		h.CFrame = CFrame.new(CC.X + (i == 1 and -1 or 1) * (long - 14), G + 2.7, CC.Z)
		h.Transparency = 1
		h.CanCollide = false
	end
	-- Umrandung aus Hecken statt Zaunresten
	local HEDGE = rgb(52, 108, 62)
	local cw, cd = math.max(s2.X, s2.Z) / 2 + 4, math.min(s2.X, s2.Z) / 2 + 4
	flat("CourtHedge", CC.X - cw, CC.X - 6, CC.Z + cd, CC.Z + cd + 2, G + 2.6, 2.6, HEDGE, M.Grass)
	flat("CourtHedge", CC.X + 6, CC.X + cw, CC.Z + cd, CC.Z + cd + 2, G + 2.6, 2.6, HEDGE, M.Grass)
	flat("CourtHedge", CC.X - cw, CC.X + cw, CC.Z - cd - 2, CC.Z - cd, G + 2.6, 2.6, HEDGE, M.Grass)
	flat("CourtEntry", CC.X - 5, CC.X + 5, CC.Z + cd, CZ - 5, TOP, 0.1, STONE, M.Cobblestone, DECOR)
	task.wait()

	-- Blumenbeete um die Plaza
	local FLOWERS = { rgb(236, 84, 120), rgb(250, 196, 70), rgb(240, 240, 236), rgb(176, 96, 220), rgb(240, 120, 60) }
	for _, q2 in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		local bx, bz = CX + q2[1] * 34, CZ + q2[2] * 34
		local bed = P("FlowerBed", Vector3.new(16, 0.7, 16), CFrame.new(bx, G + 0.45, bz) * CFrame.Angles(0, math.rad(45), 0), rgb(84, 60, 44), M.Ground, DECOR)
		P("BedEdge", Vector3.new(17, 0.45, 17), bed.CFrame * CFrame.new(0, -0.1, 0), EDGE, M.Concrete, DECOR)
		for _ = 1, 42 do
			local u, v = rng:NextNumber(-7, 7), rng:NextNumber(-7, 7)
			local f = P("Flower", Vector3.one * rng:NextNumber(1.3, 2), bed.CFrame * CFrame.new(u, 0.8, v), FLOWERS[rng:NextInteger(1, #FLOWERS)], M.SmoothPlastic, DECOR)
			f.Shape = Enum.PartType.Ball
		end
	end
	task.wait()

	-- Spielplatz, Picknick, Baeume
	pcall(function()
		Kit.playground(park, Vector3.new(38, G, -650))
	end)
	for _, e in ipairs({ { 58, -760 }, { 82, -745 }, { 40, -780 }, { 70, -790 } }) do
		local cf = CFrame.new(e[1], G, e[2]) * CFrame.Angles(0, rng:NextNumber(0, 3), 0)
		P("PicnicTop", Vector3.new(7, 0.3, 3), cf * CFrame.new(0, 2.7, 0), rgb(150, 104, 66), M.WoodPlanks)
		P("PicnicLeg", Vector3.new(5, 2.6, 0.4), cf * CFrame.new(0, 1.3, 0), rgb(90, 64, 44), M.Wood)
		for _, s in ipairs({ -1, 1 }) do
			P("PicnicSeat", Vector3.new(7, 0.25, 1.1), cf * CFrame.new(0, 1.5, s * 2.5), rgb(150, 104, 66), M.WoodPlanks)
		end
	end
	local spots = {}
	for _, e in ipairs({ { 20, -780 }, { 92, -795 }, { 96, -725 }, { 18, -725 }, { -160, -675 }, { -130, -640 }, { -95, -665 }, { -150, -605 }, { -70, -610 }, { -86, -640 }, { 18, -610 }, { 92, -610 }, { 92, -668 } }) do
		table.insert(spots, e)
	end
	for i, e in ipairs(spots) do
		local p = Vector3.new(e[1], G, e[2])
		if i % 3 == 0 then
			Kit.palm(park, p, rng:NextNumber(20, 28), i)
		else
			Kit.tree(park, p, i)
		end
	end
	-- Hecke am Aussenrand mit Durchgaengen an den Wegen
	local function hedgeLine(a, b, fixed, alongX)
		local cur = a
		for _, gap in ipairs({ alongX and CX or CZ }) do
			if alongX then
				flat("OuterHedge", cur, gap - 9, fixed - 1, fixed + 1, G + 2, 2, HEDGE, M.Grass)
			else
				flat("OuterHedge", fixed - 1, fixed + 1, cur, gap - 9, G + 2, 2, HEDGE, M.Grass)
			end
			cur = gap + 9
		end
		if alongX then
			flat("OuterHedge", cur, b, fixed - 1, fixed + 1, G + 2, 2, HEDGE, M.Grass)
		else
			flat("OuterHedge", fixed - 1, fixed + 1, cur, b, G + 2, 2, HEDGE, M.Grass)
		end
	end
	hedgeLine(X0 + 2, X1 - 2, Z1 - 3, true)
	hedgeLine(X0 + 2, X1 - 2, Z0 + 3, true)
	hedgeLine(Z0 + 5, Z1 - 5, X0 + 3, false)
	hedgeLine(Z0 + 5, Z1 - 5, X1 - 3, false)
	park.Parent = map
	task.wait()

	---------------------------------------------------------------------------------------------------------------------
	-- TANKSTELLENBLOCK
	---------------------------------------------------------------------------------------------------------------------
	local infill = map:FindFirstChild("Infill")
	if infill then
		for _, c in ipairs(infill:GetChildren()) do
			if c:IsA("Model") and c.Name:match("^Infill_") then
				local p = c:GetPivot().Position
				if p.X > 480 and p.X < 780 and p.Z > 570 and p.Z < 830 then
					stash(c)
				end
			end
		end
	end
	local oldG = map:FindFirstChild("GasBlock")
	if oldG then
		oldG:Destroy()
	end
	local gas = Instance.new("Folder")
	gas.Name = "GasBlock"
	local function GP(name, size, cf, color, mat, o)
		return Kit.part(gas, name, size, cf, color, mat or M.SmoothPlastic, o)
	end
	local function gf(name, x0, x1, z0, z1, top, h, color, mat, o)
		return GP(name, Vector3.new(x1 - x0, h, z1 - z0), CFrame.new((x0 + x1) / 2, top - h / 2, (z0 + z1) / 2), color, mat, o)
	end
	local st = map.Sites.Tankstelle3.GasStation_SunshineFuel_Sawgrass
	local ASPHALT, GRASS, CURB = rgb(62, 64, 70), rgb(82, 132, 70), rgb(176, 174, 168)
	local fc2 = st:FindFirstChild("Forecourt")
	if fc2 then
		fc2.Size = Vector3.new(216, fc2.Size.Y, 193)
		fc2.CFrame = CFrame.new(634, fc2.Position.Y, 718.5)
		fc2.Color, fc2.Material = ASPHALT, M.Asphalt
	end
	local T = G + 0.26
	-- Gruenstreifen
	local beds = { { 498, 586, 592, 622 }, { 644, 742, 592, 622 }, { 498, 526, 622, 812 }, { 640, 690, 760, 812 } }
	for _, b in ipairs(beds) do
		gf("LotCurb", b[1] - 0.6, b[2] + 0.6, b[3] - 0.6, b[4] + 0.6, T + 0.24, 0.4, CURB, M.Concrete)
		gf("LotGrass", b[1], b[2], b[3], b[4], T + 0.27, 0.1, GRASS, M.Grass, DECOR)
	end
	for _, e in ipairs({ { 512, 640 }, { 512, 690 }, { 512, 740 }, { 512, 790 }, { 520, 607 }, { 560, 607 }, { 664, 607 }, { 700, 607 }, { 654, 786 }, { 676, 786 } }) do
		Kit.palm(gas, Vector3.new(e[1], T + 0.3, e[2]), rng:NextNumber(20, 27), e[1] + e[2])
	end
	for _, e in ipairs({ { 500, 584, 604 }, { 646, 716, 618 } }) do
		gf("LotHedge", e[1], e[2], e[3] - 1.2, e[3] + 1.2, T + 2.2, 2, rgb(52, 108, 62), M.Grass)
	end
	-- Einfahrt von der Nordstrasse direkt vor die Zapfsaeulen
	gf("GasDriveN", 588, 642, 575, 624, G + 0.08, 0.2, ASPHALT, M.Asphalt)
	local h = G + 0.06 - 0.2
	local ramp = Vector3.new(615, 0.2 + h / 2, 572)
	Kit.wedge(gas, "GasRampN", Vector3.new(54, h, 6), CFrame.lookAt(ramp, ramp + Vector3.new(0, 0, -1)), rgb(54, 56, 62), M.Asphalt)
	-- Fahrspuren
	local WHITE = rgb(236, 236, 230)
	for x = 530, 726, 13 do
		if x < 596 or x > 640 then
			GP("LotBay", Vector3.new(0.35, 0.03, 15), CFrame.new(x, T + 0.03, 628), WHITE, M.SmoothPlastic, DECOR)
		end
	end
	for z = 716, 806, 12 do
		GP("LaneDash", Vector3.new(0.4, 0.03, 6), CFrame.new(618, T + 0.03, z), rgb(236, 190, 60), M.SmoothPlastic, DECOR)
	end
	-- Reifenservice als flacher, fertiger Abschluss nach Sueden
	local tire = Instance.new("Model")
	tire.Name = "TireService"
	local function TP(name, x0, x1, y0, y1, z0, z1, color, mat, o)
		return Kit.part(tire, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, mat or M.SmoothPlastic, o)
	end
	local TX0, TX1, TZ0, TZ1 = 530, 598, 762, 812
	TP("Body", TX0, TX1, G, 17, TZ0, TZ1, rgb(232, 228, 218), M.Concrete)
	TP("Roof", TX0 - 1, TX1 + 1, 17, 18, TZ0 - 1, TZ1 + 1, rgb(46, 74, 96), M.Metal)
	TP("Band", TX0, TX1, 13, 16.6, TZ0 - 0.2, TZ0, rgb(226, 120, 40), M.SmoothPlastic, DECOR)
	for i = 0, 2 do
		local x = TX0 + 4 + i * 15
		TP("BayFrame", x, x + 13, G, 12, TZ0 - 0.2, TZ0, rgb(46, 74, 96), M.Metal, DECOR)
		TP("BayDoor", x + 0.6, x + 12.4, G, 11.4, TZ0 - 0.3, TZ0 - 0.2, rgb(206, 212, 216), M.DiamondPlate, DECOR)
	end
	TP("OfficeGlass", TX1 - 16, TX1 - 3, G + 2, 11, TZ0 - 0.2, TZ0, rgb(120, 180, 205), M.Glass, DECOR)
	local sign = Kit.part(tire, "TireSign", Vector3.new(44, 3.2, 0.2), CFrame.lookAlong(Vector3.new((TX0 + TX1) / 2, 14.8, TZ0 - 0.35), -Vector3.zAxis), rgb(226, 120, 40), M.SmoothPlastic, DECOR)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 24
	g.MaxDistance = 220
	g.Parent = sign
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.96, 0.84)
	l.Position = UDim2.fromScale(0.02, 0.08)
	l.Font = Enum.Font.GothamBlack
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Text = "SAWGRASS TIRE & AUTO"
	l.Parent = g
	tire.Parent = gas
	gas.Parent = map
	return string.format("Park: Platz %.0fx%.0f, %d Wurfpunkte. Tankstellenblock fertig", s2.X, s2.Z, #hoops)
end
