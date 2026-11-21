-- Schritt 68: Wohnviertel neu. Vier Haustypen (Spanish, Modern, Colonial, Bungalow) auf unterschiedlich breiten Grundstuecken
-- mit Luecken, Gaerten, Einfahrten und Pools; jeder Block hat eine eigene Mitte (Park, Tennis, Apartments, Teich).
-- Alte Haeuser -> ServerStorage.Backup_Rework. Spielpunkte im Blockinneren ziehen auf neue Einfahrten/Haustueren.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G, WALK = 0.8, 12
	local rng = Random.new(6800)
	local map = workspace.Map
	local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	local backup = ServerStorage:FindFirstChild("Backup_Rework")
	local BLOCKS = { { -1065, -795, -825, -575 }, { -1065, -795, -545, -295 }, { -1065, -795, -265, -24 }, { -1065, -795, 24, 265 } }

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
	local function inside(x, z)
		for _, b in ipairs(BLOCKS) do
			if x > b[1] + WALK and x < b[2] - WALK and z > b[3] + WALK and z < b[4] - WALK then
				return true
			end
		end
		return false
	end
	for _, m in ipairs(map.Buildings:GetChildren()) do
		if m.Name:match("^House_") then
			stash(m)
		end
	end
	for _, c in ipairs(map.StreetProps:GetChildren()) do
		if c.Name == "Palm" and c:IsA("Model") then
			local p = c:GetPivot().Position
			if inside(p.X, p.Z) then
				stash(c)
			end
		end
	end
	for i = #Data.Buildings, 1, -1 do
		local b = Data.Buildings[i]
		if inside(b[1], b[2]) then
			table.remove(Data.Buildings, i)
		end
	end
	local old = map:FindFirstChild("Neighborhood")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Neighborhood"

	local LIT = { rgb(255, 214, 150), rgb(255, 236, 200), rgb(255, 196, 120) }
	local GLASS = rgb(44, 66, 80)
	local slots, doors, gardens = {}, {}, {}
	local function P(m, name, size, cf, color, mat, o)
		return Kit.part(m, name, size, cf, color, mat or M.SmoothPlastic, o)
	end
	local function window(m, cf, w, h, frame)
		P(m, "Frame", Vector3.new(w + 0.8, h + 0.8, 0.25), cf, frame, M.SmoothPlastic, DECOR)
		P(m, "Glass", Vector3.new(w, h, 0.3), cf, GLASS, M.Glass, { decor = true, refl = 0.2 })
		if rng:NextNumber() < 0.42 then
			local q = P(m, "LitWindow", Vector3.new(w - 0.3, h - 0.3, 0.1), cf * CFrame.new(0, 0, 0.2), LIT[rng:NextInteger(1, #LIT)], M.Neon, DECOR)
			q.Transparency = 1
			CollectionService:AddTag(q, "NightWindow")
		end
	end
	local function gable(m, base, w, d, h, y, zc, color)
		Kit.wedge(m, "Roof", Vector3.new(w + 2, h, d / 2 + 1), base * CFrame.new(0, y + h / 2, zc - d / 4 - 0.5), color, M.Slate)
		Kit.wedge(m, "Roof", Vector3.new(w + 2, h, d / 2 + 1), base * CFrame.new(0, y + h / 2, zc + d / 4 + 0.5) * CFrame.Angles(0, math.pi, 0), color, M.Slate)
	end

	local SPANISH = { rgb(248, 236, 212), rgb(246, 222, 196), rgb(252, 244, 228) }
	local PASTEL = { rgb(176, 220, 214), rgb(244, 200, 186), rgb(250, 228, 160), rgb(206, 206, 234), rgb(190, 216, 180) }
	local TILE = { rgb(186, 96, 66), rgb(166, 84, 60), rgb(200, 116, 78) }
	local SLATE = { rgb(82, 90, 102), rgb(112, 104, 96), rgb(70, 84, 92) }

	local function home(kind, cx, cz, yaw, lotW)
		local m = Instance.new("Model")
		m.Name = "Home_" .. kind
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local base = CFrame.new(cx, G, cz + 0) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, rng:NextNumber(-3, 3))
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local w = math.clamp(lotW - 20, 28, 46)
		local shift = -side * 4
		local b = base * CFrame.new(shift, 0, 0)
		local d, H = 28, 11
		local front = d / 2 + 0.15
		if kind == "Spanish" then
			local c, roof = SPANISH[rng:NextInteger(1, #SPANISH)], TILE[rng:NextInteger(1, #TILE)]
			P(m, "Body", Vector3.new(w, H, d), b * CFrame.new(0, H / 2, 0), c, M.Plaster)
			gable(m, b, w, d, 5, H, 0, roof)
			P(m, "Entry", Vector3.new(11, 12, 5), b * CFrame.new(0, 6, front + 2.3), c, M.Plaster)
			Kit.wedge(m, "EntryRoof", Vector3.new(12.5, 3, 6), b * CFrame.new(0, 13.5, front + 2.3) * CFrame.Angles(0, -math.pi / 2, 0), roof, M.Slate)
			P(m, "Door", Vector3.new(4.4, 7.4, 0.3), b * CFrame.new(0, 3.7, front + 4.9), rgb(112, 70, 44), M.Wood, DECOR)
			for _, u in ipairs({ -w / 3, w / 3 }) do
				window(m, b * CFrame.new(u, 6, front), 5.2, 5, rgb(120, 76, 50))
			end
		elseif kind == "Modern" then
			local wood = rgb(126, 88, 60)
			H = 10
			P(m, "Body", Vector3.new(w, H, d), b * CFrame.new(0, H / 2, 0), rgb(240, 240, 236), M.Concrete)
			P(m, "Upper", Vector3.new(w * 0.68, 10, d - 3), b * CFrame.new(side * w * 0.14, H + 5, -1), rgb(52, 58, 66), M.Concrete)
			P(m, "RoofSlab", Vector3.new(w + 3, 0.7, d + 3), b * CFrame.new(0, H + 0.2, 0), rgb(232, 232, 228), M.Concrete)
			P(m, "UpperRoof", Vector3.new(w * 0.68 + 2, 0.6, d), b * CFrame.new(side * w * 0.14, H + 10.3, -1), rgb(232, 232, 228), M.Concrete)
			P(m, "WoodPanel", Vector3.new(7, H - 1, 0.3), b * CFrame.new(-side * (w / 2 - 4), H / 2, front), wood, M.WoodPlanks, DECOR)
			window(m, b * CFrame.new(side * 4, 4.8, front), w - 18, 7, rgb(40, 44, 50))
			window(m, b * CFrame.new(side * w * 0.14, H + 5, front - 1.4), w * 0.46, 5.4, rgb(40, 44, 50))
			P(m, "Door", Vector3.new(4, 7.6, 0.3), b * CFrame.new(-side * (w / 2 - 11), 3.8, front), rgb(30, 34, 40), M.SmoothPlastic, DECOR)
		elseif kind == "Colonial" then
			local c = PASTEL[rng:NextInteger(1, #PASTEL)]
			H = 20
			P(m, "Body", Vector3.new(w, H, d), b * CFrame.new(0, H / 2, 0), c, M.WoodPlanks)
			gable(m, b, w, d, 6, H, 0, SLATE[rng:NextInteger(1, #SLATE)])
			P(m, "Balcony", Vector3.new(w - 4, 0.6, 5), b * CFrame.new(0, 10.3, front + 2.5), rgb(250, 250, 246), M.SmoothPlastic)
			P(m, "BalconyRail", Vector3.new(w - 4, 2.6, 0.3), b * CFrame.new(0, 12, front + 4.9), rgb(250, 250, 246), M.SmoothPlastic, DECOR)
			for _, u in ipairs({ -(w / 2 - 3.2), w / 2 - 3.2 }) do
				P(m, "Column", Vector3.new(0.8, 10, 0.8), b * CFrame.new(u, 5, front + 4.6), rgb(250, 250, 246), M.SmoothPlastic)
			end
			P(m, "Door", Vector3.new(4.2, 7.6, 0.3), b * CFrame.new(0, 3.8, front), rgb(44, 70, 90), M.SmoothPlastic, DECOR)
			for _, u in ipairs({ -w / 3, w / 3 }) do
				window(m, b * CFrame.new(u, 5.4, front), 5, 5, rgb(250, 250, 246))
				window(m, b * CFrame.new(u, 15, front), 5, 5, rgb(250, 250, 246))
			end
		else -- Bungalow in L-Form
			local c = PASTEL[rng:NextInteger(1, #PASTEL)]
			local roof = rng:NextNumber() < 0.5 and TILE[rng:NextInteger(1, #TILE)] or SLATE[rng:NextInteger(1, #SLATE)]
			H = 9.5
			P(m, "Body", Vector3.new(w, H, 20), b * CFrame.new(0, H / 2, -4), c, M.Plaster)
			gable(m, b, w, 20, 4.2, H, -4, roof)
			P(m, "Wing", Vector3.new(15, H, 15), b * CFrame.new(side * (w / 2 - 7.5), H / 2, 9), c, M.Plaster)
			P(m, "WingRoof", Vector3.new(16.5, 0.7, 16.5), b * CFrame.new(side * (w / 2 - 7.5), H + 0.3, 9), roof, M.Slate)
			window(m, b * CFrame.new(side * (w / 2 - 7.5), 5.2, 16.65), 7, 4.6, rgb(250, 250, 246))
			window(m, b * CFrame.new(-side * (w / 4), 5.2, 6.15), 6, 4.6, rgb(250, 250, 246))
			P(m, "Door", Vector3.new(4, 7.2, 0.3), b * CFrame.new(-side * 2, 3.6, 6.15), rgb(150, 70, 60), M.SmoothPlastic, DECOR)
			P(m, "Porch", Vector3.new(12, 0.5, 6), b * CFrame.new(-side * 3, 8.6, 9), rgb(250, 250, 246), M.SmoothPlastic, DECOR)
		end
		-- Grundstueck: Einfahrt mit Bordsteinabsenkung, Weg, Pool, Hecke, Baum
		local dx = side * (lotW / 2 - 6.5)
		P(m, "Driveway", Vector3.new(10, 0.2, 35), base * CFrame.new(dx, 0.1, 25.5), rgb(120, 122, 126), M.Concrete)
		local out = base:VectorToWorldSpace(Vector3.zAxis)
		local curb = (base * CFrame.new(dx, 0, 43)).Position
		local h = G + 0.04 - 0.2
		local rc = Vector3.new(curb.X, 0.2 + h / 2, curb.Z) + out * 2
		Kit.wedge(m, "DriveRamp", Vector3.new(10, h, 4), CFrame.lookAt(rc, rc + out), rgb(120, 122, 126), M.Concrete)
		P(m, "Walkway", Vector3.new(3.4, 0.14, 15), base * CFrame.new(shift, 0.1, 23.5), rgb(214, 208, 196), M.Concrete, DECOR)
		if rng:NextNumber() < 0.4 then
			P(m, "PoolDeck", Vector3.new(20, 0.2, 10), base * CFrame.new(shift, 0.12, -22), rgb(226, 218, 200), M.Limestone, DECOR)
			P(m, "Pool", Vector3.new(15, 0.2, 6), base * CFrame.new(shift, 0.2, -22), rgb(70, 205, 235), M.Glass, { decor = true, transp = 0.1, refl = 0.3 })
		end
		P(m, "Hedge", Vector3.new(2, 2.8, 42), base * CFrame.new(-side * (lotW / 2 - 1), 1.4, -6), rgb(52, 104, 58), M.Grass, DECOR)
		m.Parent = root
		if rng:NextNumber() < 0.5 then
			Kit.tree(root, (base * CFrame.new(-side * (lotW / 2 - 8), 0, 24)).Position, rng:NextInteger(1, 9999))
		else
			Kit.palm(root, (base * CFrame.new(-side * (lotW / 2 - 8), 0, 24)).Position, rng:NextInteger(16, 24))
		end
		local pp, dp = (base * CFrame.new(dx, 0.2, 24)).Position, (base * CFrame.new(shift, 0, 20)).Position
		table.insert(slots, { X = pp.X, Y = pp.Y, Z = pp.Z, LX = out.X, LZ = out.Z })
		table.insert(doors, { X = dp.X, Z = dp.Z })
		table.insert(Data.Buildings, { math.floor(cx), math.floor(cz), math.floor(w), d, 0, math.floor(H + 5) })
	end

	local KINDS = { "Spanish", "Modern", "Colonial", "Bungalow" }
	local bag = {}
	local function nextKind()
		if #bag == 0 then
			bag = table.clone(KINDS)
		end
		return table.remove(bag, rng:NextInteger(1, #bag))
	end
	local function garden(x, z)
		table.insert(gardens, { X = x, Z = z })
		for _ = 1, 2 do
			Kit.tree(root, Vector3.new(x + rng:NextNumber(-12, 12), G, z + rng:NextNumber(-14, 14)), rng:NextInteger(1, 9999))
		end
	end
	local function fill(a, b, at, yaw)
		local cur = a
		while cur < b - 48 do
			local lw = rng:NextInteger(52, 74)
			if cur + lw > b then
				lw = math.floor(b - cur)
			end
			if lw < 48 then
				break
			end
			local x, z = at(cur + lw / 2)
			if rng:NextNumber() < 0.16 then
				garden(x, z)
			else
				home(nextKind(), x, z, yaw, lw)
			end
			cur += lw + rng:NextInteger(6, 18)
		end
	end

	for i, B in ipairs(BLOCKS) do
		local ix0, ix1, iz0, iz1 = B[1] + WALK, B[2] - WALK, B[3] + WALK, B[4] - WALK
		fill(ix0 + 2, ix1 - 2, function(u) return u, iz0 + 31 end, math.pi)
		fill(ix0 + 2, ix1 - 2, function(u) return u, iz1 - 31 end, 0)
		fill(iz0 + 66, iz1 - 66, function(u) return ix0 + 31, u end, -math.pi / 2)
		fill(iz0 + 66, iz1 - 66, function(u) return ix1 - 31, u end, math.pi / 2)
		local cx, cz = (ix0 + ix1) / 2, (iz0 + iz1) / 2
		local function plate(name, w, d, color, mat, y)
			return P(root, name, Vector3.new(w, 0.2, d), CFrame.new(cx, G + (y or 0.14), cz), color, mat, DECOR)
		end
		if i == 1 then
			plate("Court", 56, 34, rgb(46, 110, 130), M.Concrete)
			plate("CourtInner", 44, 24, rgb(60, 140, 120), M.Concrete, 0.17)
			P(root, "Net", Vector3.new(0.2, 3, 24), CFrame.new(cx, G + 1.6, cz), rgb(235, 235, 230), M.Fabric, DECOR)
		elseif i == 2 then
			Kit.lowriseApartments(root, "ApartmentCourt", Vector3.new(cx, G, cz), 74, 34, 3, { seed = 68, color = PASTEL[1], accent = rgb(226, 150, 96) })
			table.insert(Data.Buildings, { math.floor(cx), math.floor(cz), 74, 34, 0, 36 })
		elseif i == 3 then
			plate("PondEdge", 50, 30, rgb(212, 204, 186), M.Limestone)
			plate("Pond", 44, 24, rgb(60, 170, 200), M.Glass, 0.18)
			garden(cx - 42, cz)
			garden(cx + 42, cz)
		else
			plate("Plaza", 44, 44, rgb(216, 204, 176), M.Sandstone)
			P(root, "Fountain", Vector3.new(1.4, 18, 18), CFrame.new(cx, G + 0.9, cz) * CFrame.Angles(0, 0, math.rad(90)), rgb(226, 222, 212), M.Marble, { shape = Enum.PartType.Cylinder })
			for _, s in ipairs({ -1, 1 }) do
				Kit.palm(root, Vector3.new(cx + s * 30, G, cz - s * 16), rng:NextInteger(18, 24))
			end
		end
		task.wait()
	end
	root.Parent = map

	-- Spielpunkte aus dem Blockinneren auf neue Plaetze -------------------------------------------------------------------
	local moved = 0
	local si, di, gi = 0, 0, 0
	local function slotFor(tag)
		if tag == "VehicleParkSpot" or tag == "VehicleSpawnPad" or tag == "WorkVehiclePad" or tag == "ParkedCar" or tag == "FireSpot_Vehicle" or tag == "TestDrivePad" then
			si = si % #slots + 1
			return slots[si]
		elseif tag == "FireSpot_Dumpster" or tag == "FireSpot_Brush" then
			if #gardens > 0 then
				gi = gi % #gardens + 1
				return gardens[gi]
			end
		end
		di = di % #doors + 1
		return doors[di]
	end
	for _, tag in ipairs({ "VehicleParkSpot", "VehicleSpawnPad", "WorkVehiclePad", "TestDrivePad", "ParkedCar", "TruckDrop", "FireSpot_Building", "FireSpot_Rescue", "FireSpot_Dumpster", "FireSpot_Brush", "FireSpot_Vehicle" }) do
		for _, x in ipairs(CollectionService:GetTagged(tag)) do
			if x:IsDescendantOf(map) and not x:IsDescendantOf(root) then
				local inst = x
				if x.Parent and x.Parent.Name:match("^SpawnPad_") then
					inst = x.Parent
				end
				local p = inst:IsA("BasePart") and inst.Position or (inst:IsA("Model") and inst:GetPivot().Position)
				if p and inside(p.X, p.Z) then
					local s = slotFor(tag)
					if inst:IsA("Model") then
						inst:PivotTo(CFrame.lookAlong(Vector3.new(s.X, p.Y, s.Z), Vector3.new(s.LX or 0, 0, s.LZ or -1)))
					else
						inst.CFrame = CFrame.lookAlong(Vector3.new(s.X, p.Y, s.Z), Vector3.new(s.LX or 0, 0, s.LZ or -1))
					end
					moved += 1
				end
			end
		end
	end
	ServerStorage.NewCityData.Value = HttpService:JSONEncode(Data)
	return string.format("%d Haeuser in 4 Typen, %d Gaerten, %d Spielpunkte versetzt", #doors, #gardens, moved)
end
