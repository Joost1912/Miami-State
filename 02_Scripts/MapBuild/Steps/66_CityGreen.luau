-- Schritt 66: Freie Betonflaechen um die Grossgebaeude begruenen. Gefunden werden nur leere Gehweg-Flaechen im Blockinneren;
-- Zufahrten, Parkplaetze, Spielpunkte und Gehwege bleiben frei. Ergebnis: workspace.Map.CityGreen (idempotent).
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local map = workspace.Map
	local G, CELL, EDGE = 0.8, 8, 15
	local rng = Random.new(6600)
	local old = map:FindFirstChild("CityGreen")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "CityGreen"
	local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	local kept = {}
	for _, g in ipairs(Data.GreenMap) do
		if not g.Dress then
			table.insert(kept, g)
		end
	end

	-- alles Aufragende und alle Spielpunkte als Sperrraster
	local HASH = 8
	local solid = {}
	local function mark(x0, x1, z0, z1)
		for i = math.floor(x0 / HASH), math.floor(x1 / HASH) do
			for j = math.floor(z0 / HASH), math.floor(z1 / HASH) do
				solid[i * 100000 + j] = true
			end
		end
	end
	for n, p in ipairs(map:GetDescendants()) do
		if p:IsA("BasePart") and not p:FindFirstAncestor("Interiors") and p.Position.Y < 300 then
			local top, bottom = p.Position.Y + p.Size.Y / 2, p.Position.Y - p.Size.Y / 2
			if top > 1.05 and bottom < 26 and p.Transparency < 0.95 then
				local c, s = p.CFrame, p.Size / 2
				local ex = math.abs(c.XVector.X) * s.X + math.abs(c.YVector.X) * s.Y + math.abs(c.ZVector.X) * s.Z
				local ez = math.abs(c.XVector.Z) * s.X + math.abs(c.YVector.Z) * s.Y + math.abs(c.ZVector.Z) * s.Z
				if ex < 400 and ez < 400 then
					mark(p.Position.X - ex - 2, p.Position.X + ex + 2, p.Position.Z - ez - 2, p.Position.Z + ez + 2)
				end
			end
		end
		if n % 20000 == 0 then
			task.wait()
		end
	end
	for _, tag in ipairs({ "Interactable", "StoreEntrance", "ShopEntrance", "VehicleSpawnPad", "VehicleParkSpot", "WorkVehiclePad", "TestDrivePad", "PoliceGarageSpawn", "PoliceGaragePark", "FireGarageSpawn", "FireGaragePark", "EMSGarageSpawn", "EMSGaragePark", "HospitalRespawn", "JailRelease", "BusStop", "TruckDrop", "ConstructionPoint", "WorkDock", "MeetingPoint", "FuelPump", "CarWash" }) do
		for _, x in ipairs(CollectionService:GetTagged(tag)) do
			if x:IsDescendantOf(map) then
				local p = x:IsA("BasePart") and x.Position or (x:IsA("Model") and x:GetPivot().Position)
				if p and p.Y < 300 then
					mark(p.X - 14, p.X + 14, p.Z - 14, p.Z + 14)
				end
			end
		end
	end

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { map }
	local function free(x, z)
		if solid[math.floor(x / HASH) * 100000 + math.floor(z / HASH)] then
			return false
		end
		local hit = workspace:Raycast(Vector3.new(x, 26, z), Vector3.new(0, -30, 0), rp)
		return hit ~= nil and hit.Instance.Name == "Sidewalk" and math.abs(hit.Position.Y - G) < 0.08
	end

	local XS, ZS, HX, HZ = Data.XS, Data.ZS, Data.HX, Data.HZ
	local patches, trees = 0, 0
	for r = 1, 6 do
		for c = 1, 6 do
			if not (c == 2 and r == 5) then
				local cEnd = (c == 1 and r == 5) and 2 or c
				local x0, x1 = XS[c] + HX[c] + EDGE, XS[cEnd + 1] - HX[cEnd + 1] - EDGE
				local z0, z1 = ZS[r] + HZ[r] + EDGE, ZS[r + 1] - HZ[r + 1] - EDGE
				local nx, nz = math.floor((x1 - x0) / CELL), math.floor((z1 - z0) / CELL)
				local grid = {}
				for i = 0, nx - 1 do
					for j = 0, nz - 1 do
						if free(x0 + (i + 0.5) * CELL, z0 + (j + 0.5) * CELL) then
							grid[i * 1000 + j] = true
						end
					end
				end
				for i = 0, nx - 1 do
					for j = 0, nz - 1 do
						if grid[i * 1000 + j] then
							local w = 0
							while grid[(i + w) * 1000 + j] do
								w += 1
							end
							local h = 1
							while true do
								local ok = true
								for a = i, i + w - 1 do
									if not grid[a * 1000 + j + h] then
										ok = false
										break
									end
								end
								if not ok then
									break
								end
								h += 1
							end
							for a = i, i + w - 1 do
								for b = j, j + h - 1 do
									grid[a * 1000 + b] = nil
								end
							end
							if w >= 3 and h >= 3 then
								patches += 1
								local px0, pz0 = x0 + i * CELL + 1.5, z0 + j * CELL + 1.5
								local pw, ph = w * CELL - 3, h * CELL - 3
								local cx, cz = px0 + pw / 2, pz0 + ph / 2
								Kit.part(root, "PlanterEdge", Vector3.new(pw + 1.2, 0.5, ph + 1.2), CFrame.new(cx, G + 0.2, cz), rgb(206, 202, 192), M.Concrete, { decor = true })
								Kit.part(root, "Lawn", Vector3.new(pw, 0.5, ph), CFrame.new(cx, G + 0.27, cz), rgb(88, 144, 76), M.Grass, { decor = true })
								table.insert(kept, { cx, cz, pw, ph, 0, Dress = true })
								for _, s in ipairs({ -1, 1 }) do
									if ph >= 30 then
										Kit.part(root, "Hedge", Vector3.new(pw - 4, 2.6, 2.2), CFrame.new(cx, G + 1.7, cz + s * (ph / 2 - 2)), rgb(52, 104, 58), M.Grass, { decor = true })
									end
								end
								local n = math.clamp(math.floor(pw * ph / 700), 1, 7)
								for _ = 1, n do
									Kit.palm(root, Vector3.new(rng:NextNumber(px0 + 5, px0 + pw - 5), G + 0.5, rng:NextNumber(pz0 + 6, pz0 + ph - 6)), rng:NextInteger(15, 24))
									trees += 1
								end
							end
						end
					end
				end
				task.wait()
			end
		end
	end
	root.Parent = map
	Data.GreenMap = kept
	ServerStorage.NewCityData.Value = HttpService:JSONEncode(Data)
	return string.format("%d Gruenflaechen, %d Palmen", patches, trees)
end
