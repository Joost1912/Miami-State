-- Schritt 85: Juwelier-Praesentation (eigene Aufsteller je Schmuckart, hoehere Glasvitrinen, Lichtstimmung) und Basketballplatz am Boden.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.8
	local map = workspace.Map

	-- Basketballplatz: die Spielflaeche ist der Massstab, nicht die Modellbox ---------------------------------------------
	local park = map.BayfrontPark
	local court = park.ParkCourt
	local floorPart
	for _, p in ipairs(court:GetDescendants()) do
		if p:IsA("BasePart") and p.Name == "Court" then
			floorPart = p
		end
	end
	local dy = (G + 0.2) - (floorPart.Position.Y + floorPart.Size.Y / 2)
	if math.abs(dy) > 0.01 then
		court:PivotTo(court:GetPivot() + Vector3.new(0, dy, 0))
	end
	for _, f in ipairs(park:GetChildren()) do
		if f.Name == "Flower" then
			f.Size = Vector3.one * math.clamp(f.Size.X * 0.62, 0.7, 1.2)
		end
	end
	local oldC = park:FindFirstChild("CourtLights")
	if oldC then
		oldC:Destroy()
	end
	local cl = Instance.new("Model")
	cl.Name = "CourtLights"
	local fc = floorPart.CFrame.Position
	local hx, hz = floorPart.Size.Z / 2 + 2, floorPart.Size.X / 2 + 1
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local x, z = fc.X + sx * (hx - 18), fc.Z + sz * hz
			Kit.part(cl, "CourtMast", Vector3.new(0.5, 22, 0.5), CFrame.new(x, G + 11, z), rgb(120, 126, 134), M.Metal)
			local l = Kit.part(cl, "Lamp", Vector3.new(5, 0.4, 1.4), CFrame.new(x, G + 22, z - sz * 0.8), rgb(255, 246, 226), M.SmoothPlastic, DECOR)
			local pl = Instance.new("PointLight")
			pl.Range, pl.Brightness, pl.Color, pl.Shadows, pl.Enabled = 34, 1.3, rgb(255, 244, 222), false, false
			pl.Parent = l
			CollectionService:AddTag(l, "StreetLamp")
		end
	end
	for _, sz in ipairs({ -1, 1 }) do
		local z = fc.Z + sz * (hz + 0.2)
		for _, off in ipairs({ -22, 22 }) do
			if sz == -1 or math.abs(off) > 8 then
				Kit.part(cl, "CourtBench", Vector3.new(11, 0.4, 1.6), CFrame.new(fc.X + off, G + 1.6, z + sz * 1.3), rgb(150, 104, 66), M.WoodPlanks)
				Kit.part(cl, "CourtBenchLeg", Vector3.new(9, 1.4, 0.4), CFrame.new(fc.X + off, G + 0.7, z + sz * 1.3), rgb(70, 74, 82), M.Metal, DECOR)
			end
		end
	end
	cl.Parent = park

	-- Juwelier ----------------------------------------------------------------------------------------------------------
	local jw = map.Sites.Juwelier.Store_MIAMIGOLDJEWELERS
	local cases = jw.Gameplay.JewelCases_P15
	local NAVY, GOLD, CREAM, VELVET = rgb(18, 34, 62), rgb(214, 174, 92), rgb(238, 230, 214), rgb(24, 28, 44)
	local function fit(model, size, cf)
		local _, s = model:GetBoundingBox()
		model:ScaleTo(model:GetScale() * size / math.max(s.X, s.Y, s.Z))
		local c = model:GetBoundingBox()
		model:PivotTo(cf * c:ToObjectSpace(model:GetPivot()))
	end
	local placed = 0
	for _, case in ipairs(cases:GetChildren()) do
		if case:IsA("Model") and case.Name ~= "JewelCase_Safe" then
			for _, c in ipairs(case:GetChildren()) do
				if c.Name == "Stand" or c.Name == "Display" then
					c:Destroy()
				end
			end
			local cf = case.Velvet.CFrame
			local top = case.Velvet.Position.Y + case.Velvet.Size.Y / 2
			-- hoehere Vitrine aus Klarglas mit schmalem Goldrahmen
			local H = 2.9
			local g = case.Glass
			g.Size = Vector3.new(g.Size.X, H, g.Size.Z)
			g.CFrame = CFrame.new(g.Position.X, top + H / 2, g.Position.Z) * g.CFrame.Rotation
			g.Transparency, g.Color, g.Reflectance = 0.84, rgb(226, 240, 246), 0.06
			g:SetAttribute("OrigTransp", 0.84)
			for _, p in ipairs(case:GetChildren()) do
				if p.Name == "Post" then
					p.Size = Vector3.new(p.Size.X, H, p.Size.Z)
					p.CFrame = CFrame.new(p.Position.X, top + H / 2, p.Position.Z) * p.CFrame.Rotation
				elseif p.Name == "Led" then
					p.CFrame = CFrame.new(p.Position.X, top + H - 0.04, p.Position.Z) * p.CFrame.Rotation
					local sl = p:FindFirstChildOfClass("SurfaceLight")
					if sl then
						sl.Range, sl.Brightness, sl.Angle, sl.Color = 7, 1.1, 120, rgb(255, 244, 222)
					end
				elseif p.Name == "CaseTop" then
					p:Destroy()
				end
			end
			-- nur ein schmaler Rahmen oben, die Glasplatte bleibt durchsichtig
			for _, sz in ipairs({ -1, 1 }) do
				Kit.part(case, "CaseTop", Vector3.new(g.Size.X + 0.1, 0.08, 0.12), g.CFrame * CFrame.new(0, H / 2 + 0.04, sz * g.Size.Z / 2), GOLD, M.Metal, DECOR)
			end
			for _, sx in ipairs({ -1, 1 }) do
				Kit.part(case, "CaseTop", Vector3.new(0.12, 0.08, g.Size.Z + 0.1), g.CFrame * CFrame.new(sx * g.Size.X / 2, H / 2 + 0.04, 0), GOLD, M.Metal, DECOR)
			end
			case.Velvet.Color = VELVET
			local function part(name, size, at, color, mat, shape)
				local p = Kit.part(case, "Display", size, at, color, mat or M.Fabric, DECOR)
				if shape then
					p.Shape = shape
				end
				return p
			end
			for _, it in ipairs(case.Items:GetChildren()) do
				local id = it:GetAttribute("ItemId")
				local base = cf.Rotation + Vector3.new(it.Position.X, top, it.Position.Z)
				local UP = CFrame.Angles(0, 0, math.rad(90))
				part("Plate", Vector3.new(0.12, 1.7, 1.7), base * CFrame.new(0, 0.06, 0) * UP, GOLD, M.Metal, Enum.PartType.Cylinder)
				part("PlateIn", Vector3.new(0.14, 1.5, 1.5), base * CFrame.new(0, 0.07, 0) * UP, CREAM, M.Fabric, Enum.PartType.Cylinder)
				local at, size
				if id == "LootNecklace" then
					-- Buestenstaender
					part("Bust", Vector3.new(1.25, 1.45, 0.62), base * CFrame.new(0, 0.86, 0), VELVET)
					part("BustNeck", Vector3.new(0.9, 0.5, 0.5), base * CFrame.new(0, 1.8, 0) * UP, VELVET, M.Fabric, Enum.PartType.Cylinder)
					at, size = base * CFrame.new(0, 1.28, -0.34), 1.3
				elseif id == "LootWatch" then
					-- Uhrenkissen
					part("WatchPost", Vector3.new(0.22, 0.6, 0.22), base * CFrame.new(0, 0.42, 0), GOLD, M.Metal)
					part("WatchPillow", Vector3.new(1.05, 0.82, 0.82), base * CFrame.new(0, 1.05, 0), VELVET, M.Fabric, Enum.PartType.Cylinder)
					at, size = base * CFrame.new(0, 1.12, -0.04), 1.3
				elseif id == "LootBracelet" then
					part("BracePost", Vector3.new(0.2, 0.5, 0.2), base * CFrame.new(0, 0.36, 0), GOLD, M.Metal)
					part("BraceRoll", Vector3.new(1.2, 0.62, 0.62), base * CFrame.new(0, 0.9, 0), CREAM, M.Fabric, Enum.PartType.Cylinder)
					-- Armband aus Goldgliedern um die Rolle
					at = base * CFrame.new(0, 0.9, 0)
					local old = it:FindFirstChild("Visual")
					if old then
						old:Destroy()
					end
					local band = Instance.new("Model")
					band.Name = "Visual"
					for k = 1, 18 do
						local a = k / 18 * math.pi * 2
						local b = Kit.part(band, "Link", Vector3.one * 0.15, at * CFrame.new(0, math.cos(a) * 0.36, math.sin(a) * 0.36), k % 3 == 0 and rgb(240, 240, 246) or GOLD, M.Metal, DECOR)
						b.Shape = Enum.PartType.Ball
					end
					band.Parent = it
					size = nil
				elseif id == "LootEarrings" then
					part("EarPost", Vector3.new(0.14, 1.2, 0.14), base * CFrame.new(0, 0.7, 0), GOLD, M.Metal)
					part("EarBar", Vector3.new(1.3, 0.1, 0.1), base * CFrame.new(0, 1.3, 0), GOLD, M.Metal)
					at, size = base * CFrame.new(0, 0.96, 0), 0.72
				else
					-- Ringkissen
					part("RingCushion", Vector3.new(0.82, 0.5, 0.82), base * CFrame.new(0, 0.34, 0), VELVET)
					part("RingCone", Vector3.new(0.62, 0.42, 0.42), base * CFrame.new(0, 0.8, 0) * UP, GOLD, M.Metal, Enum.PartType.Cylinder)
					at, size = base * CFrame.new(0, 1.14, 0), 0.82
				end
				it.CFrame = at
				local v = it:FindFirstChild("Visual")
				if v and size then
					fit(v, size, at)
				end
				placed += 1
				it:SetAttribute("Range", 5)
			end
		end
	end
	-- Wertschrank: Stuecke auf eigenen Sockeln
	local safe = cases:FindFirstChild("JewelCase_Safe")
	if safe then
		for _, c in ipairs(safe:GetChildren()) do
			if c.Name == "Display" then
				c:Destroy()
			end
		end
		local shelfP = safe:FindFirstChild("Shelf")
		local sy = shelfP.Position.Y + shelfP.Size.Y / 2
		for _, it in ipairs(safe.Items:GetChildren()) do
			local base = CFrame.new(it.Position.X, sy, it.Position.Z)
			Kit.part(safe, "Display", Vector3.new(1.7, 0.5, 1.7), base * CFrame.new(0, 0.25, 0), VELVET, M.Fabric, DECOR)
			local at = base * CFrame.new(0, 1.5, 0)
			it.CFrame = at
			local v = it:FindFirstChild("Visual")
			if v then
				fit(v, 1.9, at)
				placed += 1
			end
		end
	end

	-- Innenraum: Pendelleuchten, Spiegelpaneele, goldene Lichtkante, Beratungsplaetze
	local JF = CFrame.new(544, 0, 57)
	local int = jw.JewelerInterior
	local oldL = int:FindFirstChild("Lux")
	if oldL then
		oldL:Destroy()
	end
	local lux = Instance.new("Model")
	lux.Name = "Lux"
	local function L(name, size, lx, y, lz, color, mat, o)
		return Kit.part(lux, name, size, JF * CFrame.new(lx, y, lz), color, mat or M.SmoothPlastic, o or DECOR)
	end
	for _, e in ipairs({ { -25, -7 }, { -25, 8 }, { 25, -7 }, { 25, 8 }, { -9, 15 }, { 9, 15 }, { -45, 2 } }) do
		for _, o in ipairs({ -4.5, 0, 4.5 }) do
			local lx, lz = e[1], e[2]
			if math.abs(e[1]) == 25 or e[1] == -45 then
				lz += o
			else
				lx += o
			end
			L("PendantCord", Vector3.new(0.06, 3.6, 0.06), lx, 13.7, lz, rgb(30, 30, 34), M.Metal)
			local b = L("Pendant", Vector3.one * 0.85, lx, 11.8, lz, rgb(255, 238, 200), M.Neon)
			b.Shape = Enum.PartType.Ball
		end
		local s = L("PendantLight", Vector3.new(2, 0.05, 2), e[1], 11.3, e[2], rgb(255, 238, 200), M.SmoothPlastic)
		s.Transparency = 1
		local sp = Instance.new("SpotLight")
		sp.Face, sp.Range, sp.Angle, sp.Brightness, sp.Color, sp.Shadows = Enum.NormalId.Bottom, 11, 70, 1.3, rgb(255, 240, 210), false
		sp.Parent = s
	end
	for _, x in ipairs({ -30, 22, -48 }) do
		local m = L("MirrorPanel", Vector3.new(6.4, 7.6, 0.08), x, 8.8, 24.48, rgb(190, 206, 214), M.Glass)
		m.Reflectance = 0.4
		L("MirrorFrame", Vector3.new(6.9, 8.1, 0.06), x, 8.8, 24.54, rgb(214, 174, 92), M.Metal)
	end
	L("LogoGlow", Vector3.new(30, 0.14, 0.14), 0, 15.3, 24.3, rgb(255, 224, 170), M.Neon)
	L("FloorGlowL", Vector3.new(0.12, 0.08, 46), -59.7, 1.62, 0, rgb(255, 214, 150), M.Neon)
	-- Beratungsplatz
	Kit.part(lux, "ConsultTable", Vector3.new(7, 0.3, 3.4), JF * CFrame.new(-49, 4.5, -15), rgb(232, 224, 208), M.Marble)
	Kit.part(lux, "ConsultLeg", Vector3.new(0.5, 2.8, 0.5), JF * CFrame.new(-49, 2.95, -15), rgb(214, 174, 92), M.Metal, DECOR)
	lux.Parent = int
	return string.format("Platz um %.1f korrigiert, %d Schmuckstuecke auf Aufstellern", dy, placed)
end
