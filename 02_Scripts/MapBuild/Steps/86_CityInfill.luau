-- Schritt 86: Stadtplanung. Freie Flaechen bekommen einen Zweck: Grove Financial rund um die Bank, Geschaeftshaus und Stadtplatz
-- auf dem alten Bankgrundstueck, Randbebauung an Feuerwache und Coconut Grove. Keine zwei gleichen Gebaeude nebeneinander.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.8
	local map = workspace.Map
	local assets = ServerStorage.CityAssets.Buildings
	local backup = ServerStorage.Backup_Update8
	local rng = Random.new(8600)

	local old = map:FindFirstChild("CityInfill")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "CityInfill"
	root.Parent = map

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
	local function B(name, x0, x1, y0, y1, z0, z1, color, mat, o)
		return Kit.part(root, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, mat or M.SmoothPlastic, o)
	end
	local function clearGreen(x0, x1, z0, z1)
		for _, n in ipairs({ "CityGreen", "StreetProps", "Harbor" }) do
			local f = map:FindFirstChild(n)
			for _, c in ipairs(f and f:GetChildren() or {}) do
				local p = posOf(c)
				local tree = c.Name == "Palm" or c.Name == "Tree" or c.Name == "Hedge" or c.Name == "Lawn" or c.Name == "PlanterEdge" or c.Name == "Bench"
				if tree and p and p.X > x0 and p.X < x1 and p.Z > z0 and p.Z < z1 then
					stash(c)
				end
			end
		end
	end
	-- Spielpunkte duerfen nie ueberbaut werden
	local markers = {}
	for _, tag in ipairs(CollectionService:GetAllTags()) do
		if tag ~= "StreetLamp" and tag ~= "TrafficSignal" and tag ~= "FireSpot_Brush" and not string.match(tag, "^Assistant") then
			for _, x in ipairs(CollectionService:GetTagged(tag)) do
				if x:IsDescendantOf(map) then
					local p = posOf(x)
					if p and p.Y < 200 then
						table.insert(markers, p)
					end
				end
			end
		end
	end
	local report = {}
	local params = OverlapParams.new()
	params.RespectCanCollide = false
	params.FilterType = Enum.RaycastFilterType.Exclude
	local lastName
	local function place(name, x, z, yaw)
		local t = assets:FindFirstChild(name)
		if not t or name == lastName then
			table.insert(report, name .. ": uebersprungen")
			return false
		end
		local w, d = t:GetAttribute("W"), t:GetAttribute("D")
		if yaw % 180 ~= 0 then
			w, d = d, w
		end
		for _, p in ipairs(markers) do
			if p.X > x - w / 2 - 1 and p.X < x + w / 2 + 1 and p.Z > z - d / 2 - 1 and p.Z < z + d / 2 + 1 then
				table.insert(report, name .. ": Spielpunkt im Weg")
				return false
			end
		end
		clearGreen(x - w / 2 - 3, x + w / 2 + 3, z - d / 2 - 3, z + d / 2 + 3)
		local hits = workspace:GetPartBoundsInBox(CFrame.new(x, 8, z), Vector3.new(w, 12, d), params)
		for _, h in ipairs(hits) do
			if h.Size.Y > 3 and not h:IsDescendantOf(map.Blocks) and h.Name ~= "Fence" then
				table.insert(report, name .. ": belegt durch " .. h.Parent.Name .. "/" .. h.Name)
				return false
			end
		end
		local m = t:Clone()
		m.Name = "City_" .. name
		m:PivotTo(CFrame.new(x, G, z) * CFrame.Angles(0, math.rad(yaw), 0))
		m.Parent = root
		lastName = name
		table.insert(report, name .. " ok")
		return true
	end
	local function ramp(c, w, dir, top)
		Kit.wedge(root, "DriveRamp", Vector3.new(w, top - 0.2, 4), CFrame.lookAt(c, c + dir), rgb(54, 56, 62), M.Asphalt)
	end
	local ASPHALT, LINE, GRASS, CURB, PAVE = rgb(62, 64, 70), rgb(236, 236, 230), rgb(84, 136, 72), rgb(176, 174, 168), rgb(216, 212, 200)
	local T = G + 0.07
	local function lawn(x0, x1, z0, z1)
		B("BedCurb", x0 - 0.4, x1 + 0.4, G, G + 0.42, z0 - 0.4, z1 + 0.4, CURB, M.Concrete)
		B("BedGrass", x0, x1, G + 0.42, G + 0.48, z0, z1, GRASS, M.Grass, DECOR)
	end
	local function bench(x, z, yaw)
		local cf = CFrame.new(x, G, z) * CFrame.Angles(0, math.rad(yaw), 0)
		Kit.part(root, "Bench", Vector3.new(6, 0.35, 1.6), cf * CFrame.new(0, 1.6, 0), rgb(150, 104, 66), M.WoodPlanks)
		Kit.part(root, "BenchBack", Vector3.new(6, 1.4, 0.2), cf * CFrame.new(0, 2.5, 0.75), rgb(150, 104, 66), M.WoodPlanks, DECOR)
		Kit.part(root, "BenchLeg", Vector3.new(4.6, 1.5, 0.35), cf * CFrame.new(0, 0.75, 0), rgb(60, 64, 70), M.Metal, DECOR)
	end

	---------------------------------------------------------------------------------------------------------------------
	-- Grove Financial: Bankblock
	---------------------------------------------------------------------------------------------------------------------
	-- Lieferhof hinter der Bank mit Zufahrt von Osten: zweiter Fluchtweg bei einem Ueberfall
	B("BankLot", -402, -258, T - 0.2, T, 424, 466, ASPHALT, M.Asphalt)
	B("BankAlley", -280, -258, T - 0.2, T, 298, 424, ASPHALT, M.Asphalt)
	ramp(Vector3.new(-269, 0.2 + (T - 0.2) / 2, 295), 22, -Vector3.zAxis, T)
	for x = -398, -262, 11 do
		B("LotLine", x - 0.14, x + 0.14, T + 0.01, T + 0.04, 452, 466, LINE, M.SmoothPlastic, DECOR)
	end
	B("AlleyDash", -269.2, -268.8, T + 0.01, T + 0.04, 300, 424, rgb(240, 196, 70), M.SmoothPlastic, DECOR)
	B("BankWallS", -404, -256, G, G + 3.4, 467, 468, rgb(196, 192, 184), M.Brick)
	lastName = nil
	place("Office4F", -405, 513, 0)
	place("Own_5", -315, 516, 0)
	lastName = nil
	place("Row_3", -436, 328, -90)
	place("NYCorner", -436, 396, -90)
	-- Gruener Rand um die Bank
	lawn(-402, -400, 300, 420)
	for z = 310, 415, 21 do
		Kit.palm(root, Vector3.new(-401, G + 0.42, z), rng:NextNumber(20, 26), z)
	end
	task.wait()

	---------------------------------------------------------------------------------------------------------------------
	-- Altes Bankgrundstueck: Geschaeftshaus und kleiner Stadtplatz
	---------------------------------------------------------------------------------------------------------------------
	clearGreen(166, 268, -262, -130)
	lastName = nil
	place("Office4F", 213, -214, -90)
	B("CityPlaza", 168, 262, G - 0.02, G + 0.06, -162, -134, PAVE, M.Cobblestone, DECOR)
	lawn(172, 200, -158, -140)
	lawn(232, 258, -158, -140)
	for _, x in ipairs({ 178, 194, 238, 252 }) do
		Kit.palm(root, Vector3.new(x, G + 0.42, -149), rng:NextNumber(20, 25), x)
	end
	bench(216, -156, 180)
	bench(216, -138, 0)
	local basin = Kit.part(root, "PlazaBasin", Vector3.new(1.1, 13, 13), CFrame.new(216, G + 0.55, -147) * CFrame.Angles(0, 0, math.rad(90)), rgb(200, 196, 186), M.Concrete)
	basin.Shape = Enum.PartType.Cylinder
	local water = Kit.part(root, "PlazaWater", Vector3.new(0.1, 11.4, 11.4), CFrame.new(216, G + 1.12, -147) * CFrame.Angles(0, 0, math.rad(90)), rgb(90, 170, 200), M.Glass, DECOR)
	water.Shape = Enum.PartType.Cylinder
	water.Transparency = 0.25
	task.wait()

	---------------------------------------------------------------------------------------------------------------------
	-- Feuerwache und Coconut Grove: Randbebauung, die Einsatzwege bleiben frei
	---------------------------------------------------------------------------------------------------------------------
	lastName = nil
	place("Own_9", -128, 322, 180)
	place("Own_5", 72, 330, 180)
	lastName = nil
	place("Row_1", -1016, 356, 90)
	place("Own_6", -1016, 470, 90)
	return table.concat(report, " | ")
end
