-- Schritt 67: Beachclub und Tankstelle Sunshine raus (gesichert in ServerStorage.Backup_Rework), dort ein kleiner Park.
-- Der Sueden wird ein Hafen: Kai mit Containerbruecken und Schiff, Containerlager statt der zweiten Hallenreihe,
-- Hafenbueros an den Depot-Terminals, Yachthafen im Osten. Neubau in workspace.Map.Harbor (idempotent).
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.8
	local rng = Random.new(6700)
	local map = workspace.Map
	local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)

	local backup = ServerStorage:FindFirstChild("Backup_Rework") or Instance.new("Folder")
	backup.Name = "Backup_Rework"
	backup.Parent = ServerStorage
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
		inst:SetAttribute("OrigPath", inst:GetFullName())
		inst.Parent = backup
	end
	local function dropRects(list, x0, x1, z0, z1)
		for i = #list, 1, -1 do
			local r = list[i]
			if r[1] > x0 and r[1] < x1 and r[2] > z0 and r[2] < z1 then
				table.remove(list, i)
			end
		end
	end

	-- 1) Beachclub und Tankstelle ---------------------------------------------------------------------------------------
	for _, n in ipairs({ "Beachclub", "Tankstelle1" }) do
		local s = map.Sites:FindFirstChild(n)
		if s then
			stash(s)
		end
	end
	if map:FindFirstChild("BeachAccess") then
		stash(map.BeachAccess)
	end
	for _, f in ipairs({ map.Blocks, map.Roads }) do
		for _, c in ipairs(f:GetChildren()) do
			if c:IsA("BasePart") and math.abs(c.Position.X + 340) < 2 and ((c.Name == "Driveway" and math.abs(c.Position.Z - 510) < 2) or (c.Name == "DriveRamp" and math.abs(c.Position.Z - 547) < 2)) then
				stash(c)
			end
		end
	end
	dropRects(Data.Lots, -345, -335, 505, 515)

	local old = map:FindFirstChild("Harbor")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Harbor"
	local function P(name, size, cf, color, mat, o)
		return Kit.part(root, name, size, cf, color, mat or M.SmoothPlastic, o)
	end
	local function flat(name, x0, x1, z0, z1, top, h, color, mat, o)
		return P(name, Vector3.new(x1 - x0, h, z1 - z0), CFrame.new((x0 + x1) / 2, top - h / 2, (z0 + z1) / 2), color, mat, o)
	end

	-- kleiner Park am frueheren Tankstellenplatz
	local px0, px1, pz0, pz1 = -418, -262, 362, 472
	local mx, mz = (px0 + px1) / 2, (pz0 + pz1) / 2
	flat("ParkEdge", px0 - 1, px1 + 1, pz0 - 1, pz1 + 1, G + 0.22, 0.5, rgb(206, 202, 192), M.Concrete, DECOR)
	flat("ParkLawn", px0, px1, pz0, pz1, G + 0.28, 0.5, rgb(88, 144, 76), M.Grass, DECOR)
	flat("ParkPath", mx - 3, mx + 3, pz0, pz1, G + 0.31, 0.2, rgb(216, 204, 176), M.Sandstone, DECOR)
	flat("ParkPath", px0, px1, mz - 3, mz + 3, G + 0.31, 0.2, rgb(216, 204, 176), M.Sandstone, DECOR)
	for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		Kit.palm(root, Vector3.new(mx + c[1] * 44, G + 0.3, mz + c[2] * 30), rng:NextInteger(17, 24))
		P("Bench", Vector3.new(7, 1.2, 2), CFrame.new(mx + c[1] * 12, G + 0.95, mz + c[2] * 6), rgb(150, 112, 78), M.WoodPlanks, DECOR)
	end
	table.insert(Data.GreenMap, { mx, mz, px1 - px0, pz1 - pz0, 0 })

	-- 2) Containerlager statt zweiter Hallenreihe ---------------------------------------------------------------------
	local markers = {}
	for _, tag in ipairs({ "Interactable", "VehicleParkSpot", "WorkVehiclePad", "TruckDrop", "ConstructionPoint", "ParkedCar", "GarageEntrance", "LottStation" }) do
		for _, x in ipairs(CollectionService:GetTagged(tag)) do
			if x:IsDescendantOf(map) then
				local p = x:IsA("BasePart") and x.Position or (x:IsA("Model") and x:GetPivot().Position)
				if p and p.Z > 560 and p.Y < 300 then
					table.insert(markers, p)
				end
			end
		end
	end
	local function clear(x0, x1, z0, z1)
		for _, p in ipairs(markers) do
			if p.X > x0 - 8 and p.X < x1 + 8 and p.Z > z0 - 8 and p.Z < z1 + 8 then
				return false
			end
		end
		return true
	end
	local yards = {}
	for _, m in ipairs(map.Buildings:GetChildren()) do
		if m.Name:match("^Warehouse") then
			local c, s = m:GetBoundingBox()
			if c.Z > 700 then
				table.insert(yards, { X = c.X, Z = c.Z, W = s.X, D = s.Z })
				stash(m)
			end
		end
	end
	if #yards > 0 then
		ServerStorage:SetAttribute("HarborYards", HttpService:JSONEncode(yards))
	else
		yards = HttpService:JSONDecode(ServerStorage:GetAttribute("HarborYards") or "[]")
	end
	dropRects(Data.Buildings, -1070, 180, 735, 820)
	local OFFICE = { rgb(236, 238, 238), rgb(214, 226, 230), rgb(240, 228, 208), rgb(200, 212, 216) }
	for i, y in ipairs(yards) do
		local doorZ = y.Z - y.D / 2 - 4
		local oz = doorZ + 17
		local cf = CFrame.new(y.X, G, oz)
		P("PortOffice", Vector3.new(46, 15, 24), cf * CFrame.new(0, 7.5, 0), OFFICE[(i - 1) % #OFFICE + 1], M.Concrete)
		P("PortOfficeRoof", Vector3.new(48, 1, 26), cf * CFrame.new(0, 15.4, 0), rgb(60, 68, 78), M.Metal)
		P("PortOfficeGlass", Vector3.new(38, 6, 0.3), cf * CFrame.new(0, 9, -12.1), rgb(60, 92, 108), M.Glass, { decor = true, refl = 0.2 })
		P("PortOfficeDoor", Vector3.new(6, 7.5, 0.3), cf * CFrame.new(0, 3.75, -12.1), rgb(46, 52, 60), M.SmoothPlastic, DECOR)
		table.insert(Data.Buildings, { math.floor(y.X), math.floor(oz), 46, 24, 0, 16 })
		for _, rz in ipairs({ y.Z - 22, y.Z + 12 }) do
			for x = y.X - y.W / 2 + 4, y.X + y.W / 2 - 88, 92 do
				local office = rz < oz + 16 and x < y.X + 28 and x + 86 > y.X - 28
				if not office and clear(x, x + 86, rz, rz + 27) then
					Kit.containerBlock(root, "Stack", CFrame.new(x + 10, G + 0.05, rz + 4), 4, 3, 3, rng)
				end
			end
		end
		task.wait()
	end

	-- 3) Kai -----------------------------------------------------------------------------------------------------------
	local QX0, QX1, QZ0, QZ1 = -1065, 330, 869, 1000
	flat("Quay", QX0, QX1, QZ0, QZ1, G, 7, rgb(146, 148, 150), M.Concrete)
	flat("QuayEdge", QX0, QX1, QZ1 - 1.2, QZ1 + 0.6, G + 0.5, 3, rgb(236, 196, 60), M.Concrete, DECOR)
	flat("QuayLane", QX0 + 6, QX1 - 6, QZ0 + 2, QZ0 + 34, G + 0.03, 0.1, rgb(70, 72, 78), M.Asphalt, DECOR)
	for x = QX0 + 20, QX1 - 14, 34 do
		P("Bollard", Vector3.new(1.8, 2.4, 1.8), CFrame.new(x, G + 1.2, QZ1 - 3), rgb(40, 44, 50), M.Metal)
	end
	for _, x in ipairs({ -640, -330, 30 }) do
		local h = G + 0.04 - 0.2
		local c = Vector3.new(x, 0.2 + h / 2, 853)
		Kit.wedge(root, "QuayRamp", Vector3.new(32, h, 4), CFrame.lookAt(c, c - Vector3.zAxis), rgb(54, 56, 62), M.Asphalt)
		flat("QuayGate", x - 16, x + 16, 855, 870, G + 0.05, 0.2, rgb(70, 72, 78), M.Asphalt)
	end
	for x = QX0 + 24, QX1 - 110, 118 do
		for _, z in ipairs({ 910, 950 }) do
			if not (x < 40 and x + 96 > 20 and false) then
				Kit.containerBlock(root, "QuayStack", CFrame.new(x, G, z), 4, 3, 4, rng)
			end
		end
		task.wait()
	end
	for i, x in ipairs({ -720, -470, -220 }) do
		Kit.stsCrane(root, "PortCrane_" .. i, CFrame.lookAt(Vector3.new(x, G, 972), Vector3.new(x, G, 973)), { color = i == 2 and rgb(40, 120, 170) or rgb(200, 52, 44) })
	end
	Kit.rtgCrane(root, "YardCrane", CFrame.new(-870, G, 930) * CFrame.Angles(0, math.rad(90), 0), 46)
	Kit.cargoShip(root, "MV_Biscayne_Star", CFrame.lookAt(Vector3.new(-470, 4, 1044), Vector3.new(-469, 4, 1044)), 420, 62, { seed = 8 })

	-- 4) Yachthafen ----------------------------------------------------------------------------------------------------
	flat("MarinaWalk", 340, 770, 869, 879, G, 1.4, rgb(164, 124, 88), M.WoodPlanks)
	local STRIPES = { rgb(40, 150, 190), rgb(214, 70, 90), rgb(30, 50, 90), rgb(232, 170, 60) }
	for x = 370, 750, 76 do
		flat("Pier", x - 4, x + 4, 879, 975, G, 1.2, rgb(164, 124, 88), M.WoodPlanks)
		for z = 894, 960, 32 do
			P("PierPost", Vector3.new(1, 7, 1), CFrame.new(x + 4.4, -1, z), rgb(110, 84, 62), M.Wood)
		end
		for _, s in ipairs({ -1, 1 }) do
			local z = 925 + s * 12
			local cf = CFrame.lookAt(Vector3.new(x + s * 19, 1, z), Vector3.new(x + s * 19, 1, z + 10))
			if rng:NextNumber() < 0.55 then
				Kit.yacht(root, "Yacht", cf, rng:NextInteger(36, 46), { stripe = STRIPES[rng:NextInteger(1, #STRIPES)] })
			else
				Kit.motorboat(root, "Motorboat", cf, rng:NextInteger(20, 26), STRIPES[rng:NextInteger(1, #STRIPES)])
			end
		end
		task.wait()
	end
	root.Parent = map
	table.insert(Data.Lots, { (QX0 + QX1) / 2, (QZ0 + QZ1) / 2, QX1 - QX0, QZ1 - QZ0, 0 })
	ServerStorage.NewCityData.Value = HttpService:JSONEncode(Data)
	local n = 0
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return string.format("Beachclub und Tankstelle gesichert, Hafen gebaut (%d Teile, %d Lagerflaechen)", n, #yards)
end
