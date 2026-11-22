-- Schritt 73: Abwechslung im Stadtbild. Ein Teil der generierten Gebaeude wird durch gepruefte Modelle aus CityAssets ersetzt:
-- passend zum Stadtteil, nie dasselbe Modell direkt nebeneinander. Gebaeude mit Laeden, Terminals oder Eingaengen bleiben.
-- Uebrige Nachbarn bekommen unterschiedliche Fassadenfarben. Alte Gebaeude -> ServerStorage.Backup_Variety (OrigPath).
return function()
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local G = 0.8
	local rng = Random.new(7300)
	local map = workspace.Map
	local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	local cat = ServerStorage.CityAssets.Buildings
	local backup = ServerStorage:FindFirstChild("Backup_Variety") or Instance.new("Folder")
	backup.Name = "Backup_Variety"
	backup.Parent = ServerStorage
	local old = map:FindFirstChild("VariedBuildings")
	if old then
		-- Wiederholung: vorherige Ersetzungen zurueck in den Ausgangszustand
		for _, v in ipairs(old:GetChildren()) do
			local p = v:GetPivot().Position
			for i = #Data.Buildings, 1, -1 do
				local b = Data.Buildings[i]
				if math.abs(b[1] - p.X) < 1.6 and math.abs(b[2] - p.Z) < 1.6 then
					table.remove(Data.Buildings, i)
				end
			end
		end
		old:Destroy()
		for _, m in ipairs(backup:GetChildren()) do
			for _, d in ipairs(m:GetDescendants()) do
				if d:GetAttribute("WasNightWindow") then
					CollectionService:AddTag(d, "NightWindow")
				end
			end
			local core, roof = m:FindFirstChild("Core"), m:FindFirstChild("Roof")
			if core and roof then
				table.insert(Data.Buildings, { math.floor(core.Position.X), math.floor(core.Position.Z), math.floor(roof.Size.X - 0.6), math.floor(roof.Size.Z - 0.6), 0, math.floor(core.Size.Y) })
			end
			for _, t in ipairs((m:GetAttribute("OrigTags") or ""):split(",")) do
				if t ~= "" then
					CollectionService:AddTag(m, t)
				end
			end
			m.Parent = map.Buildings
		end
	end
	for _, m in ipairs(map.Buildings:GetChildren()) do
		local w = m:FindFirstChild("FireWall")
		while w do
			w:Destroy()
			w = m:FindFirstChild("FireWall")
		end
	end
	local root = Instance.new("Folder")
	root.Name = "VariedBuildings"

	local SETS = {
		down = { "Own_1", "Own_4", "Own_8", "Own_10", "Office4F", "Gnome_A", "Own_2" },
		biz = { "ShopFlats", "Row_1", "Row_3", "Own_3", "Own_5", "Own_9", "Own_2", "Own_6", "Office4F", "NYCorner" },
		night = { "Row_3", "Own_3", "Own_9", "ShopFlats", "Own_5", "Row_1" },
		res = { "NYCorner", "Row_1", "Row_3", "ShopFlats", "Own_3", "Own_9", "Own_5" },
	}
	local LIMIT = { NYCorner = 3, Own_6 = 5, Gnome_A = 5, Office4F = 5, Own_3 = 8, Own_8 = 6, Own_10 = 7, Own_1 = 7, Own_4 = 9, Own_2 = 12, Own_9 = 14, Row_1 = 11, Row_3 = 16, ShopFlats = 10, Own_5 = 8 }
	local used, totalParts = {}, 0
	local BUDGET = 30000
	local function zone(x, z)
		if x > 620 and z < 280 then
			return "night"
		elseif x < -480 then
			return "res"
		elseif x > -200 and x < 460 and z < 280 then
			return "down"
		end
		return "biz"
	end

	local markers = {}
	for _, tag in ipairs({ "Interactable", "StoreEntrance", "ShopEntrance", "VehicleParkSpot", "VehicleSpawnPad", "WorkVehiclePad", "LottStation" }) do
		for _, x in ipairs(CollectionService:GetTagged(tag)) do
			if x:IsDescendantOf(map) then
				local p = x:IsA("BasePart") and x.Position or (x:IsA("Model") and x:GetPivot().Position)
				if p and p.Y < 300 then
					table.insert(markers, p)
				end
			end
		end
	end
	for _, s in ipairs(map.Gameplay:GetChildren()) do
		if s.Name == "StoreSign" then
			table.insert(markers, s.Position)
		end
	end

	local slots = {}
	for _, m in ipairs(map.Buildings:GetChildren()) do
		local kind = m.Name:match("^(%a+)_")
		if kind == "Commercial" or kind == "Apartments" or kind == "Mixed" or kind == "Hotel" or kind == "Tower" then
			local core = m:FindFirstChild("Core")
			local roof = m:FindFirstChild("Roof")
			if core and roof then
				local w, d = roof.Size.X - 0.6, roof.Size.Z - 0.6
				local s = { M = m, X = core.Position.X, Z = core.Position.Z, W = w, D = d, H = core.Size.Y, Kind = kind }
				s.X0, s.X1, s.Z0, s.Z1 = s.X - w / 2, s.X + w / 2, s.Z - d / 2, s.Z + d / 2
				for _, p in ipairs(markers) do
					if p.X > s.X0 - 9 and p.X < s.X1 + 9 and p.Z > s.Z0 - 9 and p.Z < s.Z1 + 9 then
						s.Protected = true
						break
					end
				end
				table.insert(slots, s)
			end
		end
	end
	local function touching(a, b)
		local gx = math.max(a.X0 - b.X1, b.X0 - a.X1)
		local gz = math.max(a.Z0 - b.Z1, b.Z0 - a.Z1)
		return gx < 4 and gz < 4
	end
	for _, a in ipairs(slots) do
		a.N = {}
		for _, b in ipairs(slots) do
			if a ~= b and touching(a, b) then
				table.insert(a.N, b)
			end
		end
	end
	local XS, ZS = Data.XS, Data.ZS
	local function streetSide(x0, x1, z0, z1)
		local best, side = math.huge, "N"
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		for _, x in ipairs(XS) do
			if x < cx and x0 - x < best then
				best, side = x0 - x, "W"
			end
			if x > cx and x - x1 < best then
				best, side = x - x1, "O"
			end
		end
		for _, z in ipairs(ZS) do
			if z < cz and z0 - z < best then
				best, side = z0 - z, "N"
			end
			if z > cz and z - z1 < best then
				best, side = z - z1, "S"
			end
		end
		return side
	end
	local function nearModel(s, id)
		for _, n in ipairs(s.N) do
			if n.New == id then
				return true
			end
			for _, nn in ipairs(n.N) do
				if nn.New == id then
					return true
				end
			end
		end
		return false
	end

	local function place(s, id, x0, x1, z0, z1, group)
		local t = cat[id]
		local W, D, parts = t:GetAttribute("W"), t:GetAttribute("D"), t:GetAttribute("Parts")
		local side = streetSide(x0, x1, z0, z1)
		local spanW, spanD = x1 - x0, z1 - z0
		local alongX = side == "N" or side == "S"
		local function fit(a, b)
			return math.min(1, spanW / a, spanD / b)
		end
		local k0, k90 = fit(W, D), fit(D, W)
		local rot, k
		if alongX then
			rot, k = k0 >= k90 and 0 or 90, math.max(k0, k90)
		else
			rot, k = k90 >= k0 and 90 or 0, math.max(k0, k90)
		end
		if k < 0.74 then
			return false
		end
		local fx, fz = (rot == 0 and W or D) * k, (rot == 0 and D or W) * k
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		if side == "N" then
			cz = z0 + fz / 2
		elseif side == "S" then
			cz = z1 - fz / 2
		elseif side == "W" then
			cx = x0 + fx / 2
		else
			cx = x1 - fx / 2
		end
		local yaw = rot
		if side == "S" or side == "O" then
			yaw += 180
		end
		local m = t:Clone()
		if k < 1 then
			m:ScaleTo(k)
		end
		m:PivotTo(CFrame.new(cx, G, cz) * CFrame.Angles(0, math.rad(yaw), 0))
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		m.Name = "Varied_" .. id
		m.Parent = root
		for _, o in ipairs(group) do
			o.New = id
			o.Replaced = true
			local tags = CollectionService:GetTags(o.M)
			if #tags > 0 then
				o.M:SetAttribute("OrigTags", table.concat(tags, ","))
			end
			-- Fenster der gesicherten Gebaeude nicht weiter schalten
			for _, d in ipairs(o.M:GetDescendants()) do
				if CollectionService:HasTag(d, "NightWindow") then
					d:SetAttribute("WasNightWindow", true)
					CollectionService:RemoveTag(d, "NightWindow")
				end
			end
			o.M:SetAttribute("OrigPath", o.M:GetFullName())
			o.M.Parent = backup
			for i = #Data.Buildings, 1, -1 do
				local b = Data.Buildings[i]
				if math.abs(b[1] - o.X) < 1.5 and math.abs(b[2] - o.Z) < 1.5 then
					table.remove(Data.Buildings, i)
				end
			end
		end
		table.insert(Data.Buildings, { math.floor(cx), math.floor(cz), math.floor(fx), math.floor(fz), 0, math.floor(t:GetAttribute("H") * k) })
		used[id] = (used[id] or 0) + 1
		totalParts += parts
		return true
	end

	local order = table.clone(slots)
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local n = 0
	for idx, s in ipairs(order) do
		if not s.Replaced and not s.Protected and totalParts < BUDGET and rng:NextNumber() < (s.Kind == "Tower" and 0.55 or 0.72) then
			local list = table.clone(SETS[s.Kind == "Tower" and "down" or zone(s.X, s.Z)])
			for i = #list, 2, -1 do
				local j = rng:NextInteger(1, i)
				list[i], list[j] = list[j], list[i]
			end
			local done = false
			for _, id in ipairs(list) do
				if (used[id] or 0) < (LIMIT[id] or 6) and not nearModel(s, id) and cat:FindFirstChild(id) then
					if place(s, id, s.X0, s.X1, s.Z0, s.Z1, { s }) then
						done = true
						break
					end
					-- zu breit: mit einem Nachbarn in derselben Reihe zusammenlegen
					for _, o in ipairs(s.N) do
						if not o.Replaced and not o.Protected and o.Kind == s.Kind and (math.abs(o.Z - s.Z) < 5 or math.abs(o.X - s.X) < 5) then
							local x0, x1, z0, z1 = math.min(s.X0, o.X0), math.max(s.X1, o.X1), math.min(s.Z0, o.Z0), math.max(s.Z1, o.Z1)
							if place(s, id, x0, x1, z0, z1, { s, o }) then
								done = true
								break
							end
						end
					end
					if done then
						break
					end
				end
			end
			if done then
				n += 1
			end
		end
		if idx % 6 == 0 then
			task.wait()
		end
	end

	-- Ein Wahrzeichen in Downtown
	local big
	for _, s in ipairs(slots) do
		if s.Kind == "Tower" and not s.Replaced and not s.Protected and (not big or s.W * s.D > big.W * big.D) then
			big = s
		end
	end
	if big then
		local m = cat.LandmarkTower:Clone()
		local k = math.min(0.56, (big.W - 2) / m:GetAttribute("W"))
		m:ScaleTo(k)
		m:PivotTo(CFrame.new(big.X, G, big.Z))
		m.Name = "Varied_Landmark"
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		m.Parent = root
		big.Replaced, big.New = true, "LandmarkTower"
		for _, d in ipairs(big.M:GetDescendants()) do
			if CollectionService:HasTag(d, "NightWindow") then
				d:SetAttribute("WasNightWindow", true)
				CollectionService:RemoveTag(d, "NightWindow")
			end
		end
		big.M:SetAttribute("OrigPath", big.M:GetFullName())
		big.M.Parent = backup
		for i = #Data.Buildings, 1, -1 do
			local b = Data.Buildings[i]
			if math.abs(b[1] - big.X) < 1.5 and math.abs(b[2] - big.Z) < 1.5 then
				table.remove(Data.Buildings, i)
			end
		end
		table.insert(Data.Buildings, { math.floor(big.X), math.floor(big.Z), math.floor(205 * k), math.floor(54 * k), 0, math.floor(647 * k) })
	end
	root.Parent = map

	-- Offene Seitenwaende der Nachbarn schliessen, Nachbarn farblich trennen -----------------------------------------------
	local PAL = {
		{ rgb(238, 222, 200), rgb(250, 240, 226) }, { rgb(206, 216, 220), rgb(232, 236, 236) }, { rgb(226, 190, 164), rgb(246, 226, 208) },
		{ rgb(176, 214, 206), rgb(236, 244, 238) }, { rgb(246, 222, 150), rgb(252, 244, 216) }, { rgb(214, 198, 174), rgb(196, 180, 158) },
		{ rgb(150, 160, 174), rgb(190, 198, 206) }, { rgb(214, 204, 230), rgb(240, 234, 246) }, { rgb(190, 112, 92), rgb(226, 190, 168) }, { rgb(120, 136, 150), rgb(160, 174, 184) },
	}
	local walls = 0
	for _, s in ipairs(slots) do
		if not s.Replaced then
			local banned = {}
			for _, o in ipairs(s.N) do
				if o.Pal then
					banned[o.Pal] = true
				end
			end
			local pick
			for _ = 1, 20 do
				pick = rng:NextInteger(1, #PAL)
				if not banned[pick] then
					break
				end
			end
			s.Pal = pick
			local c = PAL[pick]
			if s.Kind ~= "Tower" then
				for _, p in ipairs(s.M:GetChildren()) do
					if p.Name == "Pier" then
						p.Color = c[1]
					elseif p.Name == "Spandrel" or p.Name == "ShopPier" then
						p.Color = c[2]
					end
				end
			end
			local body = (s.Kind == "Tower") and rgb(200, 204, 210) or c[1]
			local function wall(size, pos)
				local q = Instance.new("Part")
				q.Name = "FireWall"
				q.Size, q.Position, q.Color = size, pos, body
				q.Material = Enum.Material.Concrete
				q.Anchored, q.CanTouch = true, false
				q.Parent = s.M
				walls += 1
			end
			local H = s.H
			for _, o in ipairs(s.N) do
				if o.Replaced then
					if math.abs(o.X1 - s.X0) < 3 and not s.WW then
						s.WW = true
						wall(Vector3.new(0.8, H, s.D), Vector3.new(s.X0 - 0.2, G + H / 2, s.Z))
					elseif math.abs(o.X0 - s.X1) < 3 and not s.WO then
						s.WO = true
						wall(Vector3.new(0.8, H, s.D), Vector3.new(s.X1 + 0.2, G + H / 2, s.Z))
					elseif math.abs(o.Z1 - s.Z0) < 3 and not s.WN then
						s.WN = true
						wall(Vector3.new(s.W, H, 0.8), Vector3.new(s.X, G + H / 2, s.Z0 - 0.2))
					elseif math.abs(o.Z0 - s.Z1) < 3 and not s.WS then
						s.WS = true
						wall(Vector3.new(s.W, H, 0.8), Vector3.new(s.X, G + H / 2, s.Z1 + 0.2))
					end
				end
			end
		end
	end
	ServerStorage.NewCityData.Value = HttpService:JSONEncode(Data)
	local kinds = 0
	for _ in pairs(used) do
		kinds += 1
	end
	return string.format("%d Plaetze neu bebaut mit %d verschiedenen Modellen (%d Teile), %d Gebaeude geschuetzt/erhalten, %d Brandwaende", n, kinds, totalParts, #slots - n, walls)
end
