-- Schritt 69: Bruecke am Ende des Flamingo Blvd ueber die Bucht nach South Beach, einer eigenen Insel mit Art-Deco-Hotels,
-- Wohntuermen, Park, Stellplaetzen und Sandstrand. Ausserdem Sandstrand vor dem Ocean Drive.
-- Neubau in workspace.Map.SouthBeach (idempotent; Plandaten werden nur einmal ergaenzt).
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.8
	local rng = Random.new(6900)
	local map = workspace.Map
	local T = workspace.Terrain
	local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	local old = map:FindFirstChild("SouthBeach")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "SouthBeach"
	local ASPHALT, WALKC, CURB, PAINT, WHITE = rgb(54, 56, 62), rgb(198, 194, 184), rgb(150, 150, 146), rgb(236, 236, 230), rgb(240, 242, 244)
	local function P(name, size, cf, color, mat, o)
		return Kit.part(root, name, size, cf, color, mat or M.SmoothPlastic, o)
	end
	local function flat(name, x0, x1, z0, z1, top, h, color, mat, o)
		return P(name, Vector3.new(x1 - x0, h, z1 - z0), CFrame.new((x0 + x1) / 2, top - h / 2, (z0 + z1) / 2), color, mat, o)
	end
	local function land(x0, x1, z0, z1, top, mat)
		T:FillBlock(CFrame.new((x0 + x1) / 2, (top - 48) / 2, (z0 + z1) / 2), Vector3.new(x1 - x0, top + 48, z1 - z0), mat)
	end

	-- Laternen-Vorlage aus der Stadt
	local lampT
	for _, c in ipairs(map.StreetProps:GetChildren()) do
		if c.Name == "StreetLight" and c:GetAttribute("Upright") then
			lampT = c
			break
		end
	end
	local lampHead = lampT:FindFirstChild("Lamp", true).Position - lampT:GetPivot().Position
	local armYaw = math.atan2(lampHead.X, lampHead.Z)
	local function lamp(x, y, z, tx, tz)
		local m = lampT:Clone()
		m:PivotTo(lampT:GetPivot().Rotation + Vector3.new(x, y, z))
		local yaw = math.atan2(tx, tz) - armYaw
		m:PivotTo(CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * lampT:GetPivot().Rotation)
		m.Parent = root
	end

	-- Gelaende ----------------------------------------------------------------------------------------------------------
	-- Terrain rundet auf 4-Stud-Zellen: es bleibt unter Wasser, die sichtbaren Straende sind glatte Teile
	local IX0, IX1, IZ0, IZ1 = 1425, 1975, -375, 375
	for _, r in ipairs({ { 822, 980, -880, 880 }, { IX0 - 80, IX1 + 190, IZ0 - 80, IZ1 + 80 } }) do
		local c = CFrame.new((r[1] + r[2]) / 2, 0, (r[3] + r[4]) / 2)
		local s = Vector3.new(r[2] - r[1], 0, r[4] - r[3])
		T:FillBlock(c + Vector3.new(0, 6, 0), s + Vector3.new(0, 28, 0), Enum.Material.Air)
		T:FillBlock(c + Vector3.new(0, -4, 0), s + Vector3.new(0, 8, 0), Enum.Material.Water)
		task.wait()
	end
	land(822, 960, -850, 850, -8, Enum.Material.Sand)
	land(IX0 - 40, IX1 + 170, IZ0 - 40, IZ1 + 40, -8, Enum.Material.Sand)
	local SAND = rgb(232, 214, 170)
	local function beach(x0, x1, z0, z1)
		flat("Beach", x0, x1, z0, z1, 0.6, 3, SAND, M.Sand)
		local c = Vector3.new(x1 + 20, -0.25, (z0 + z1) / 2)
		Kit.wedge(root, "BeachSlope", Vector3.new(z1 - z0, 1.7, 40), CFrame.lookAt(c, c + Vector3.xAxis), SAND, M.Sand)
	end
	beach(822, 905, -850, 850)
	beach(IX1 + 16, IX1 + 96, IZ0 - 16, IZ1 + 16)

	-- Bruecke -----------------------------------------------------------------------------------------------------------
	local function span(a, b, width)
		local mid, len = (a + b) / 2, (b - a).Magnitude
		local cf = CFrame.lookAt(mid, b)
		P("BridgeDeck", Vector3.new(width, 1.2, len + 0.6), cf * CFrame.new(0, -0.6, 0), ASPHALT, M.Asphalt)
		P("BridgeBelly", Vector3.new(width - 4, 3, len), cf * CFrame.new(0, -2.6, 0), rgb(214, 214, 210), M.Concrete, DECOR)
		for _, s in ipairs({ -1, 1 }) do
			P("BridgeCurb", Vector3.new(1.6, 1, len + 0.6), cf * CFrame.new(s * (width / 2 - 0.8), 0.45, 0), CURB, M.Concrete)
			P("BridgeRail", Vector3.new(0.5, 3.4, len + 0.6), cf * CFrame.new(s * (width / 2 - 0.25), 2, 0), WHITE, M.Metal)
			local neon = P("BridgeLight", Vector3.new(0.25, 0.25, len), cf * CFrame.new(s * (width / 2 - 0.05), 3.8, 0), rgb(60, 220, 255), M.SmoothPlastic, DECOR)
			CollectionService:AddTag(neon, "NightAccent")
			P("LaneLine", Vector3.new(0.35, 0.03, len - 2), cf * CFrame.new(s * (width / 2 - 3), 0.02, 0), PAINT, M.SmoothPlastic, DECOR)
		end
		P("CenterLine", Vector3.new(0.35, 0.03, len - 2), cf * CFrame.new(-0.4, 0.02, 0), rgb(236, 190, 60), M.SmoothPlastic, DECOR)
		P("CenterLine", Vector3.new(0.35, 0.03, len - 2), cf * CFrame.new(0.4, 0.02, 0), rgb(236, 190, 60), M.SmoothPlastic, DECOR)
	end
	local W = 40
	-- die Auffahrt liegt ueber der Promenade, damit an der Bordsteinkante keine Stufe bleibt
	local pts = { Vector3.new(790, 0.2, 0), Vector3.new(798, 0.88, 0), Vector3.new(824, 0.94, 0), Vector3.new(1000, 15, 0), Vector3.new(1250, 15, 0), Vector3.new(1425, 0.2, 0) }
	for i = 1, #pts - 1 do
		span(pts[i], pts[i + 1], W)
	end
	for x = 880, 1380, 62 do
		local y = x < 1000 and 0.9 + (x - 824) / 176 * 14.1 or (x <= 1250 and 15 or 15 - (x - 1250) / 175 * 14.8)
		for _, s in ipairs({ -1, 1 }) do
			P("BridgePier", Vector3.new(5, y + 18, 5), CFrame.new(x, (y - 18) / 2 - 3, s * 13), rgb(214, 214, 210), M.Concrete)
		end
		P("PierCap", Vector3.new(4.5, 2.6, W - 2), CFrame.new(x, y - 4, 0), rgb(214, 214, 210), M.Concrete, DECOR)
		if (x - 880) % 124 == 0 then
			lamp(x, y + 0.2, W / 2 - 2.4, 0, -1)
			lamp(x, y + 0.2, -W / 2 + 2.4, 0, 1)
		end
	end
	-- zwei weisse Pylone mit Seilen ueber dem Mittelteil
	for _, px in ipairs({ 1040, 1210 }) do
		for _, s in ipairs({ -1, 1 }) do
			P("Pylon", Vector3.new(3, 62, 3), CFrame.new(px, 45, s * (W / 2 + 1.5)), WHITE, M.Concrete)
			for k = 1, 4 do
				for _, dir in ipairs({ -1, 1 }) do
					Kit.beam(root, "Cable", Vector3.new(px, 44 + k * 7, s * (W / 2 + 1.5)), Vector3.new(px + dir * k * 19, 17.5, s * (W / 2 + 0.2)), 0.3, WHITE, M.Metal, DECOR)
				end
			end
		end
		P("PylonBeam", Vector3.new(2.4, 2.4, W + 5), CFrame.new(px, 74, 0), WHITE, M.Concrete)
		CollectionService:AddTag(P("PylonNeon", Vector3.new(0.5, 0.5, W + 2), CFrame.new(px - 1.4, 72, 0), rgb(255, 80, 180), M.SmoothPlastic, DECOR), "NightAccent")
	end
	-- Ampel an der Kreuzung Ocean Drive (Zufahrt von der Bruecke)
	for _, c in ipairs(map.StreetProps:GetChildren()) do
		if c.Name == "Signal_W" and (c:GetBoundingBox().Position - Vector3.new(780, 11, 0)).Magnitude < 60 and not map.StreetProps:FindFirstChild("Signal_E_Bridge") then
			local e = c:Clone()
			e.Name = "Signal_E_Bridge"
			e:SetAttribute("Approach", "E")
			local center = CFrame.new(780, 0, 0)
			for _, p in ipairs(e:GetDescendants()) do
				if p:IsA("BasePart") then
					p.CFrame = center * CFrame.Angles(0, math.pi, 0) * center:ToObjectSpace(p.CFrame)
				end
			end
			e.Parent = map.StreetProps
			break
		end
	end

	-- Insel: Strassen, Bloecke, Gebaeude ---------------------------------------------------------------------------------
	local XS, ZS = { 1440, 1700, 1960 }, { -360, -180, 0, 180, 360 }
	local HX, HZ = 15, { 13, 13, 20, 13, 13 }
	flat("RoadBase", IX0, IX1, IZ0, IZ1, 0.2, 1, ASPHALT, M.Asphalt)
	flat("IslandEdge", IX0 - 16, IX1 + 16, IZ0 - 16, IZ0, G, 1.2, WALKC, M.Concrete)
	flat("IslandEdge", IX0 - 16, IX1 + 16, IZ1, IZ1 + 16, G, 1.2, WALKC, M.Concrete)
	flat("IslandEdge", IX0 - 16, IX0, IZ0, -22, G, 1.2, WALKC, M.Concrete)
	flat("IslandEdge", IX0 - 16, IX0, 22, IZ1, G, 1.2, WALKC, M.Concrete)
	flat("BeachWalk", IX1, IX1 + 16, IZ0, IZ1, G, 1.2, rgb(164, 124, 88), M.WoodPlanks)
	for _, x in ipairs(XS) do
		for r = 1, 4 do
			local a, b = ZS[r] + HZ[r] + 8, ZS[r + 1] - HZ[r + 1] - 8
			for z = a, b - 8, 18 do
				P("Dash", Vector3.new(0.35, 0.03, 8), CFrame.new(x, 0.215, z + 4), PAINT, M.SmoothPlastic, DECOR)
			end
		end
	end
	for _, z in ipairs(ZS) do
		for c = 1, 2 do
			for x = XS[c] + HX + 8, XS[c + 1] - HX - 16, 18 do
				P("Dash", Vector3.new(8, 0.03, 0.35), CFrame.new(x + 4, 0.215, z), PAINT, M.SmoothPlastic, DECOR)
			end
		end
	end
	local BODY = { rgb(248, 214, 196), rgb(176, 226, 218), rgb(250, 232, 170), rgb(226, 206, 240), rgb(250, 244, 232) }
	local ACCENT = { rgb(40, 170, 180), rgb(240, 120, 150), rgb(246, 170, 70), rgb(120, 110, 210) }
	local NEON = { rgb(255, 70, 170), rgb(60, 230, 255), rgb(255, 150, 60), rgb(180, 110, 255) }
	local added = { Buildings = {}, Green = {}, Parks = {} }
	local function reg(x, z, w, d, h)
		table.insert(added.Buildings, { math.floor(x), math.floor(z), math.floor(w), math.floor(d), 0, math.floor(h) })
	end
	local function deco(x, z, w, d, floors, rot)
		local i = rng:NextInteger(1, #BODY)
		Kit.decoBuilding(root, "DecoHotel", Vector3.new(x, G, z), w, d, floors, { rot = rot, color = BODY[i], accent = ACCENT[(i % #ACCENT) + 1], neon = NEON[rng:NextInteger(1, #NEON)] })
		reg(x, z, w, d, floors * 12 + 4)
	end
	local TYPES = { "deco", "condo", "deco", "park", "round", "deco", "condo", "deco" }
	local idx = 0
	for c = 1, 2 do
		for r = 1, 4 do
			idx += 1
			local x0, x1 = XS[c] + HX, XS[c + 1] - HX
			local z0, z1 = ZS[r] + HZ[r], ZS[r + 1] - HZ[r + 1]
			flat("Sidewalk", x0 + 7, x1 - 7, z0, z1, G, 0.7, WALKC, M.Concrete)
			flat("Sidewalk", x0, x0 + 7, z0 + 7, z1 - 7, G, 0.7, WALKC, M.Concrete)
			flat("Sidewalk", x1 - 7, x1, z0 + 7, z1 - 7, G, 0.7, WALKC, M.Concrete)
			for _, q in ipairs({ { x0 + 7, z0 + 7 }, { x1 - 7, z0 + 7 }, { x0 + 7, z1 - 7 }, { x1 - 7, z1 - 7 } }) do
				P("SidewalkCorner", Vector3.new(0.7, 14, 14), CFrame.new(q[1], G - 0.35, q[2]) * CFrame.Angles(0, 0, math.rad(90)), WALKC, M.Concrete, { shape = Enum.PartType.Cylinder })
			end
			for x = x0 + 30, x1 - 20, 78 do
				lamp(x, G, z0 + 2.2, 0, -1)
				lamp(x, G, z1 - 2.2, 0, 1)
			end
			local ix0, ix1, iz0, iz1 = x0 + 11, x1 - 11, z0 + 11, z1 - 11
			local cx, cz = (ix0 + ix1) / 2, (iz0 + iz1) / 2
			local kind = TYPES[idx]
			if kind == "deco" then
				local n = 3
				local bw = (ix1 - ix0 - (n - 1) * 8) / n
				for k = 0, n - 1 do
					local bx = ix0 + bw / 2 + k * (bw + 8)
					deco(bx, iz0 + 24, bw, 40, rng:NextInteger(3, 5), math.pi * 0 + 0)
					deco(bx, iz1 - 24, bw, 40, rng:NextInteger(3, 6), math.pi)
				end
			elseif kind == "condo" then
				local h = rng:NextInteger(110, 170)
				Kit.towerResidential(root, "BeachCondo", Vector3.new(cx - 40, G, cz), 60, 60, h, { seed = 690 + idx, roof = "pool" })
				reg(cx - 40, cz, 66, 66, h)
				flat("PoolDeck", cx + 16, ix1, iz0 + 6, iz1 - 6, G + 0.08, 0.2, rgb(226, 218, 200), M.Limestone, DECOR)
				flat("Pool", cx + 30, ix1 - 14, cz - 20, cz + 20, G + 0.12, 0.2, rgb(70, 205, 235), M.Glass, { decor = true, transp = 0.1, refl = 0.3 })
				for _, s in ipairs({ -1, 1 }) do
					Kit.palm(root, Vector3.new(cx + 22, G, cz + s * 44), rng:NextInteger(18, 26))
				end
			elseif kind == "round" then
				local h = rng:NextInteger(130, 180)
				Kit.towerRound(root, "BeachTower", Vector3.new(cx, G, cz), 64, h, { seed = 690 + idx, crown = NEON[rng:NextInteger(1, #NEON)], spire = 18 })
				reg(cx, cz, 64, 64, h)
				for _, s in ipairs({ -1, 1 }) do
					Kit.palm(root, Vector3.new(cx + s * 72, G, cz + s * 34), rng:NextInteger(18, 26))
					Kit.palm(root, Vector3.new(cx + s * 72, G, cz - s * 34), rng:NextInteger(18, 26))
				end
			else
				flat("ParkLawn", ix0, ix1, iz0, iz1, G + 0.1, 0.2, rgb(88, 144, 76), M.Grass, DECOR)
				flat("ParkPath", cx - 3, cx + 3, iz0, iz1, G + 0.13, 0.15, rgb(216, 204, 176), M.Sandstone, DECOR)
				flat("ParkPath", ix0, ix1, cz - 3, cz + 3, G + 0.13, 0.15, rgb(216, 204, 176), M.Sandstone, DECOR)
				table.insert(added.Green, { cx, cz, ix1 - ix0, iz1 - iz0, 0 })
				for _ = 1, 12 do
					local px, pz = rng:NextNumber(ix0 + 6, ix1 - 6), rng:NextNumber(iz0 + 6, iz1 - 6)
					if math.abs(px - cx) > 7 and math.abs(pz - cz) > 7 then
						Kit.palm(root, Vector3.new(px, G + 0.1, pz), rng:NextInteger(16, 25))
					end
				end
			end
			task.wait()
		end
	end
	-- Parkbuchten am Strand
	for z = -300, 300, 40 do
		if math.abs(z) > 30 then
			local p = P("ParkSpot", Vector3.new(9, 0.1, 16), CFrame.new(IX1 + 8, G + 0.1, z) * CFrame.Angles(0, math.rad(90), 0), rgb(120, 124, 130), M.SmoothPlastic)
			p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = false, false, false, 1
			CollectionService:AddTag(p, "VehicleParkSpot")
		end
	end
	for z = -340, 340, 36 do
		Kit.palm(root, Vector3.new(IX1 + rng:NextNumber(24, 80), 0.6, z + rng:NextNumber(-8, 8)), rng:NextInteger(18, 28))
	end
	for z = -850 + 30, 830, 58 do
		if math.abs(z) > 40 then
			Kit.palm(root, Vector3.new(832 + rng:NextNumber(4, 56), 0.6, z + rng:NextNumber(-10, 10)), rng:NextInteger(18, 27))
		end
	end
	root.Parent = map

	-- Karten- und Routendaten nur einmal ergaenzen
	if not Data.SouthBeach then
		Data.SouthBeach = true
		local function nodeAt(x, z)
			for i, n in ipairs(Data.Nodes) do
				if n[1] == x and n[2] == z then
					return i
				end
			end
			table.insert(Data.Nodes, { x, z })
			return #Data.Nodes
		end
		table.insert(Data.Edges, { nodeAt(780, 0), nodeAt(XS[1], 0) })
		table.insert(Data.Roads, { 1110, 0, 660, W, 0, "Highway" })
		for _, x in ipairs(XS) do
			for r = 1, 4 do
				table.insert(Data.Edges, { nodeAt(x, ZS[r]), nodeAt(x, ZS[r + 1]) })
				table.insert(Data.Roads, { x, (ZS[r] + ZS[r + 1]) / 2, HX * 2, ZS[r + 1] - ZS[r] + 26, 0, "Street" })
			end
		end
		for _, z in ipairs(ZS) do
			for c = 1, 2 do
				table.insert(Data.Edges, { nodeAt(XS[c], z), nodeAt(XS[c + 1], z) })
				table.insert(Data.Roads, { (XS[c] + XS[c + 1]) / 2, z, XS[c + 1] - XS[c] + 30, z == 0 and 40 or 26, 0, z == 0 and "Highway" or "Street" })
			end
		end
		for _, b in ipairs(added.Buildings) do
			table.insert(Data.Buildings, b)
		end
		for _, g in ipairs(added.Green) do
			table.insert(Data.GreenMap, g)
		end
		ServerStorage.NewCityData.Value = HttpService:JSONEncode(Data)
	end
	local n = 0
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return string.format("Bruecke und South Beach gebaut: %d Gebaeude, %d Teile", #added.Buildings, n)
end
