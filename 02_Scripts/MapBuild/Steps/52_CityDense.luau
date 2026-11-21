-- Schritt 52: Stadt verdichten. Leere Parkplatz- und Betonflaechen bekommen Gebaeude an den Strassenfronten.
-- Bestehende Gebaeude, Strassen, Parks, Spielmarker und Fahrzeuge bleiben unberuehrt; zwischen Neubauten bleiben
-- Durchfahrten frei. Fenster sind Einzelfelder (Tag NightWindow), die der Tag-Nacht-Regler unabhaengig schaltet.
-- Ergebnis: workspace.Map.CityDense (idempotent), Kartendaten im generierten Modul Config.MapDense.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local CELL = 10
	local MAX_BUILDINGS = 340

	local old = workspace.Map:FindFirstChild("CityDense")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "CityDense"

	local BODIES = {
		rgb(236, 226, 210), rgb(244, 214, 196), rgb(196, 222, 216), rgb(226, 206, 222), rgb(240, 232, 200), rgb(208, 214, 226),
		rgb(232, 186, 164), rgb(170, 200, 206), rgb(220, 220, 214), rgb(190, 176, 164), rgb(150, 160, 174), rgb(246, 240, 230),
	}
	local TRIMS = { rgb(250, 248, 242), rgb(70, 76, 88), rgb(214, 208, 196), rgb(52, 110, 128), rgb(176, 88, 76) }
	local AWNINGS = { rgb(214, 70, 84), rgb(40, 150, 170), rgb(240, 176, 60), rgb(60, 120, 90), rgb(46, 56, 84) }
	local GLASS = { rgb(44, 62, 78), rgb(38, 54, 64), rgb(56, 78, 92) }
	local LIT = { rgb(255, 214, 150), rgb(255, 236, 200), rgb(255, 196, 120), rgb(205, 230, 255) }

	-- Sperrzonen: Vorfelder und Zufahrten der Dienstgebaeude, Hafen und Autohaus-Kundenbereich bleiben frei
	local KEEP = {
		{ -200, -30, -20, 180 }, { -220, -30, 395, 570 }, { -300, -90, -890, -620 }, { -2965, -2790, -970, -835 },
		{ -2840, -2540, 660, 1000 }, { -2460, -2420, 880, 920 }, { 1000, 3000, -3000, 2800 },
	}
	local function kept(x, z)
		for _, k in ipairs(KEEP) do
			if x >= k[1] and x <= k[2] and z >= k[3] and z <= k[4] then
				return true
			end
		end
		return false
	end

	-- Raster aller aufragenden Objekte (auch ohne Kollision/Raycast, z. B. Laternen und Baeume)
	local HASH = 16
	local solid = {}
	local function mark(x0, x1, z0, z1)
		for i = math.floor(x0 / HASH), math.floor(x1 / HASH) do
			for j = math.floor(z0 / HASH), math.floor(z1 / HASH) do
				solid[i * 100000 + j] = true
			end
		end
	end
	for n, p in ipairs(workspace.Map:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 0.95 and p.Size.Y > 1.6 then
			local bottom = p.Position.Y - p.Size.Y / 2
			-- Bodenplatten (Oberkante unter 2.2) zaehlen nicht als Hindernis
			if bottom < 26 and p.Position.Y + p.Size.Y / 2 > 2.2 then
				local c, s = p.CFrame, p.Size / 2
				local ex = math.abs(c.XVector.X) * s.X + math.abs(c.YVector.X) * s.Y + math.abs(c.ZVector.X) * s.Z
				local ez = math.abs(c.XVector.Z) * s.X + math.abs(c.YVector.Z) * s.Y + math.abs(c.ZVector.Z) * s.Z
				if ex < 500 and ez < 500 then
					mark(p.Position.X - ex, p.Position.X + ex, p.Position.Z - ez, p.Position.Z + ez)
				end
			end
		end
		if n % 20000 == 0 then
			task.wait()
		end
	end
	for _, tag in ipairs({ "VehicleSpawnPad", "VehicleParkSpot", "FuelPump", "ParkedCar", "Interactable", "StoreEntrance", "ShopEntrance", "Vehicle", "PoliceGarageSpawn", "FireGarageSpawn", "EMSGarageSpawn", "LottStation" }) do
		for _, inst in ipairs(CollectionService:GetTagged(tag)) do
			if inst:IsDescendantOf(workspace) then
				local p = inst:IsA("BasePart") and inst.Position or (inst:IsA("Model") and inst:GetPivot().Position)
				if p then
					mark(p.X - 18, p.X + 18, p.Z - 18, p.Z + 18)
				end
			end
		end
	end
	for _, f in ipairs({ workspace.Map:FindFirstChild("ServiceSites"), workspace.Map:FindFirstChild("SpawnPoints") }) do
		for _, p in ipairs(f and f:GetDescendants() or {}) do
			if p:IsA("BasePart") then
				mark(p.Position.X - 30, p.Position.X + 30, p.Position.Z - 30, p.Position.Z + 30)
			end
		end
	end
	local function blockedAt(x, z)
		return solid[math.floor(x / HASH) * 100000 + math.floor(z / HASH)] == true
	end

	-- Bebaubare Flaechen: grosse, flache Grundstuecke ueber Fahrbahnhoehe
	local lots = {}
	for n, p in ipairs(workspace.Map:GetDescendants()) do
		if p:IsA("BasePart") and (p.Name:match("^Lot_") or p.Name == "Asphalt") and p.Size.X >= 120 and p.Size.Z >= 120 and p.Size.Y < 3 then
			local top = p.Position.Y + p.Size.Y / 2
			if top >= 0.5 and top < 1.3 and p.Name ~= "Lot_Garage" and p.Name ~= "Lot_Retail" then
				table.insert(lots, p)
			end
		end
		if n % 30000 == 0 then
			task.wait()
		end
	end
	table.sort(lots, function(a, b)
		return a.Size.X * a.Size.Z > b.Size.X * b.Size.Z
	end)
	local rp = RaycastParams.new()
	rp.IgnoreWater = false
	local function buildable(x, z)
		if kept(x, z) or blockedAt(x, z) then
			return nil
		end
		local hit = workspace:Raycast(Vector3.new(x, 30, z), Vector3.new(0, -40, 0), rp)
		if not hit or hit.Instance == workspace.Terrain then
			return nil
		end
		local n = hit.Instance.Name
		if not (n:match("^Lot_") or n == "Asphalt") or hit.Position.Y < 0.5 or hit.Position.Y > 1.3 then
			return nil
		end
		return hit.Position.Y
	end

	-- Gebaeude ------------------------------------------------------------------------------------------------------
	local mapData, total, partCount = {}, 0, 0
	local function building(folder, cx, cz, w, d, ground, rng, front)
		total += 1
		local downtown = cx > -520 and cx < 1000
		local floors = downtown and rng:NextInteger(5, 10) or rng:NextInteger(2, 5)
		local baseH, floorH = 13, 11
		local H = baseH + floors * floorH
		local body, trim = BODIES[rng:NextInteger(1, #BODIES)], TRIMS[rng:NextInteger(1, #TRIMS)]
		local glass = GLASS[rng:NextInteger(1, #GLASS)]
		local m = Instance.new("Model")
		m.Name = string.format("Dense_%d_%d", cx, cz)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local base = CFrame.new(cx, ground, cz)
		local function at(x, y, z)
			return base * CFrame.new(x, y, z)
		end
		Kit.part(m, "Body", Vector3.new(w, H, d), at(0, H / 2, 0), body, M.SmoothPlastic)
		Kit.part(m, "Roof", Vector3.new(w + 1.2, 1.4, d + 1.2), at(0, H + 0.7, 0), trim, M.Concrete)
		Kit.part(m, "RoofDeck", Vector3.new(w - 2, 0.3, d - 2), at(0, H + 1.5, 0), rgb(120, 122, 126), M.Concrete, DECOR)
		Kit.part(m, "BaseBand", Vector3.new(w + 0.6, 1, d + 0.6), at(0, baseH, 0), trim, M.Concrete, DECOR)
		for _ = 1, rng:NextInteger(1, 3) do
			Kit.part(m, "RoofUnit", Vector3.new(rng:NextInteger(4, 8), 3, rng:NextInteger(4, 8)), at(rng:NextNumber(-w / 3, w / 3), H + 3, rng:NextNumber(-d / 3, d / 3)), rgb(166, 168, 172), M.Metal, DECOR)
		end
		-- vier Fassaden: Fensterband je Etage, Pfeiler dazwischen, einzelne Lichtfelder
		local faces = {
			{ len = w, cf = function(a, y, o) return at(a, y, -(d / 2 + o)) end, size = function(l, h, t) return Vector3.new(l, h, t) end, side = "N" },
			{ len = w, cf = function(a, y, o) return at(a, y, d / 2 + o) end, size = function(l, h, t) return Vector3.new(l, h, t) end, side = "S" },
			{ len = d, cf = function(a, y, o) return at(-(w / 2 + o), y, a) end, size = function(l, h, t) return Vector3.new(t, h, l) end, side = "W" },
			{ len = d, cf = function(a, y, o) return at(w / 2 + o, y, a) end, size = function(l, h, t) return Vector3.new(t, h, l) end, side = "O" },
		}
		for _, f in ipairs(faces) do
			local bays = math.max(2, math.floor(f.len / 9))
			local bay = f.len / bays
			-- Erdgeschoss
			Kit.part(m, "Storefront", f.size(f.len - 2, baseH - 4, 0.3), f.cf(0, baseH / 2 - 0.5, 0.1), rgb(60, 82, 96), M.Glass, { decor = true, transp = 0.1, refl = 0.15 })
			if f.side == front then
				local aw = AWNINGS[rng:NextInteger(1, #AWNINGS)]
				Kit.part(m, "Awning", f.size(f.len - 4, 0.6, 4), f.cf(0, baseH - 1.6, 2), aw, M.Fabric, DECOR)
			end
			for fl = 1, floors do
				local y = baseH + (fl - 0.5) * floorH
				Kit.part(m, "WindowBand", f.size(f.len - 1.5, 6.4, 0.2), f.cf(0, y, 0.05), glass, M.Glass, { decor = true, refl = 0.2 })
				for b = 1, bays do
					if rng:NextNumber() < 0.27 then
						local p = Kit.part(m, "LitWindow", f.size(bay - 2.6, 5.4, 0.12), f.cf(-f.len / 2 + (b - 0.5) * bay, y, 0.2), LIT[rng:NextInteger(1, #LIT)], M.Neon, DECOR)
						p.Transparency = 1
						CollectionService:AddTag(p, "NightWindow")
					end
				end
			end
			for b = 1, bays - 1 do
				Kit.part(m, "Pilaster", f.size(1.3, H - baseH, 0.5), f.cf(-f.len / 2 + b * bay, baseH + (H - baseH) / 2, 0.2), body:Lerp(trim, 0.25), M.SmoothPlastic, DECOR)
			end
		end
		partCount += #m:GetChildren()
		m.Parent = folder
		table.insert(mapData, { math.floor(cx), math.floor(cz), w, d, 0, math.floor(H) })
	end

	local SIZES = { { 70, 46 }, { 46, 70 }, { 60, 40 }, { 40, 60 }, { 50, 40 }, { 40, 50 }, { 40, 30 }, { 30, 40 } }
	local BIG = { { 90, 60 }, { 60, 90 }, { 80, 50 }, { 50, 80 } }
	local lotsUsed = 0
	for li, lot in ipairs(lots) do
		if total >= MAX_BUILDINGS then
			break
		end
		local rng = Random.new(5200 + li * 17)
		local x0 = lot.Position.X - lot.Size.X / 2 + 3
		local z0 = lot.Position.Z - lot.Size.Z / 2 + 3
		local nx, nz = math.floor((lot.Size.X - 6) / CELL), math.floor((lot.Size.Z - 6) / CELL)
		local grid, cand = {}, {}
		for i = 0, nx - 1 do
			for j = 0, nz - 1 do
				local y = buildable(x0 + (i + 0.5) * CELL, z0 + (j + 0.5) * CELL)
				if y then
					grid[i * 10000 + j] = y
					table.insert(cand, { i, j, math.min(i, j, nx - 1 - i, nz - 1 - j) })
				end
			end
			if i % 12 == 0 then
				task.wait()
			end
		end
		-- Reihenfolge von der Strassenkante nach innen: Blockrand zuerst
		table.sort(cand, function(a, b)
			if a[3] ~= b[3] then
				return a[3] < b[3]
			end
			return a[1] * 1000 + a[2] < b[1] * 1000 + b[2]
		end)
		local limit = math.min(20, math.floor(#cand * 100 * 0.42 / 2400))
		local folder, n = nil, 0
		for _, c in ipairs(cand) do
			if n >= limit or total >= MAX_BUILDINGS then
				break
			end
			if c[3] <= 16 and grid[c[1] * 10000 + c[2]] then
				-- im Blockinneren zuerst grosse Baukoerper: fuellt mehr Flaeche mit weniger Teilen
				local list = {}
				if c[3] >= 4 then
					for _, s in ipairs(BIG) do
						table.insert(list, s)
					end
				end
				local start = rng:NextInteger(1, #SIZES)
				for t = 0, #SIZES - 1 do
					table.insert(list, SIZES[(start + t - 1) % #SIZES + 1])
				end
				for _, sz in ipairs(list) do
					local cw, cd = sz[1] / CELL, sz[2] / CELL
					local ok, ground = true, 0
					for a = c[1], c[1] + cw - 1 do
						for b = c[2], c[2] + cd - 1 do
							local y = grid[a * 10000 + b]
							if not y then
								ok = false
								break
							end
							ground = math.max(ground, y)
						end
						if not ok then
							break
						end
					end
					if ok then
						-- Durchfahrt: 2 Zellen (20 Studs) Abstand zum naechsten Neubau
						for a = c[1] - 2, c[1] + cw + 1 do
							for b = c[2] - 2, c[2] + cd + 1 do
								grid[a * 10000 + b] = nil
							end
						end
						if not folder then
							folder = Instance.new("Folder")
							folder.Name = "Block_" .. li
							folder.Parent = root
						end
						local cx, cz = x0 + (c[1] + cw / 2) * CELL, z0 + (c[2] + cd / 2) * CELL
						local dists = { N = c[2], S = nz - c[2] - cd, W = c[1], O = nx - c[1] - cw }
						local front, bd = "N", math.huge
						for k, v in pairs(dists) do
							if v < bd then
								front, bd = k, v
							end
						end
						building(folder, cx, cz, sz[1] - 2, sz[2] - 2, ground, rng, front)
						n += 1
						break
					end
				end
			end
		end
		if n > 0 then
			lotsUsed += 1
		end
		ServerStorage:SetAttribute("DenseStatus52", string.format("%d/%d Flaechen, %d Gebaeude", li, #lots, total))
		task.wait()
	end
	root.Parent = workspace.Map

	-- Kartendaten als generiertes Modul (wie MapGeo)
	local cfg = ReplicatedStorage.MiamiShared.Config
	local mod = cfg:FindFirstChild("MapDense") or Instance.new("ModuleScript")
	mod.Name = "MapDense"
	local rows = {}
	for _, b in ipairs(mapData) do
		table.insert(rows, "{" .. table.concat(b, ",") .. "}")
	end
	mod.Source = "-- Generiert von Schritt 52_CityDense: Grundrisse der Verdichtung fuer Karte und Minimap\nreturn { Buildings = {" .. table.concat(rows, ",") .. "} }\n"
	mod.Parent = cfg
	local result = string.format("%d Gebaeude auf %d Flaechen, %d Teile", total, lotsUsed, partCount)
	ServerStorage:SetAttribute("DenseStatus52", "FERTIG " .. result)
	return result
end
