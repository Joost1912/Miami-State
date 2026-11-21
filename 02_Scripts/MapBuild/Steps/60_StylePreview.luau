-- Schritt 60: Musterkreuzung fuer den Neubau der Stadt (eigener Miami-Stil). Steht isoliert auf Y = 4000 in
-- workspace.CityPreview und veraendert die bestehende Map nicht. Fassaden haben echte Tiefe: Pfeiler und BrUestungen
-- vor zurueckgesetzten Fenstern, jedes Fenster kann einzeln leuchten (Tag "PreviewWindow").
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local Y0 = 4000
	local rng = Random.new(6000)
	local old = workspace:FindFirstChild("CityPreview")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "CityPreview"
	local function P(name, size, cf, color, mat, o, parent)
		return Kit.part(parent or root, name, size, cf, color, mat or M.SmoothPlastic, o)
	end
	local function W(x, y, z)
		return CFrame.new(x, Y0 + y, z)
	end

	-- Strassen ------------------------------------------------------------------------------------------------------
	local ROAD_X, ROAD_Z, EXT = 15, 24, 210 -- halbe Breite Nebenstrasse (N-S), halbe Breite Boulevard (O-W)
	local ASPHALT, WALK, CURB, PAINT = rgb(54, 56, 62), rgb(196, 192, 182), rgb(150, 150, 146), rgb(236, 236, 230)
	P("Road", Vector3.new(EXT * 2, 1, EXT * 2), W(0, -0.3, 0), ASPHALT, M.Asphalt)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local R = 9
			local x0, z0 = ROAD_X, ROAD_Z
			local lx, lz = EXT - x0, EXT - z0
			P("Sidewalk", Vector3.new(lx - R, 0.7, lz), W(sx * (x0 + R + (lx - R) / 2), 0.55, sz * (z0 + lz / 2)), WALK, M.Concrete)
			P("Sidewalk", Vector3.new(R, 0.7, lz - R), W(sx * (x0 + R / 2), 0.55, sz * (z0 + R + (lz - R) / 2)), WALK, M.Concrete)
			P("SidewalkCorner", Vector3.new(0.7, R * 2, R * 2), W(sx * (x0 + R), 0.55, sz * (z0 + R)) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(0, 0, 0), WALK, M.Concrete, { shape = Enum.PartType.Cylinder })
			P("Curb", Vector3.new(lx - R, 0.74, 0.7), W(sx * (x0 + R + (lx - R) / 2), 0.55, sz * (z0 + 0.35)), CURB, M.Concrete, DECOR)
			P("Curb", Vector3.new(0.7, 0.74, lz - R), W(sx * (x0 + 0.35), 0.55, sz * (z0 + R + (lz - R) / 2)), CURB, M.Concrete, DECOR)
			-- Gehwegplatten-Fugen entlang des Boulevards
			for x = x0 + R + 10, EXT - 4, 10 do
				P("Joint", Vector3.new(0.12, 0.03, 13), W(sx * x, 0.92, sz * (z0 + 7)), rgb(160, 158, 150), M.SmoothPlastic, DECOR)
			end
		end
	end
	-- Markierung Boulevard: Mittelinsel, Spuren, Haltelinien
	for _, s in ipairs({ -1, 1 }) do
		local mid = s * (ROAD_X + 22 + (EXT - ROAD_X - 22) / 2)
		P("Median", Vector3.new(EXT - ROAD_X - 22, 0.6, 5), W(mid, 0.5, 0), CURB, M.Concrete)
		P("MedianGrass", Vector3.new(EXT - ROAD_X - 23, 0.1, 4), W(mid, 0.85, 0), rgb(82, 132, 70), M.Grass, DECOR)
		for x = ROAD_X + 34, EXT - 8, 22 do
			Kit.palm(root, Vector3.new(s * x, Y0 + 0.9, 0), 22)
			for _, l in ipairs({ -1, 1 }) do
				P("LaneDash", Vector3.new(8, 0.03, 0.35), W(s * (x - 11), 0.22, l * 13.5), PAINT, M.SmoothPlastic, DECOR)
			end
		end
		P("StopLine", Vector3.new(1.2, 0.03, ROAD_Z - 3), W(s * (ROAD_X + 16), 0.22, -s * (ROAD_Z + 3) / 2), PAINT, M.SmoothPlastic, DECOR)
		P("StopLine", Vector3.new(ROAD_X - 1, 0.03, 1.2), W(s * (ROAD_X - 1) / 2, 0.22, -s * (ROAD_Z + 16)), PAINT, M.SmoothPlastic, DECOR)
		for x = -ROAD_X + 1.5, ROAD_X - 1.5, 3 do
			P("Crosswalk", Vector3.new(1.5, 0.03, 9), W(x, 0.22, s * (ROAD_Z + 7)), PAINT, M.SmoothPlastic, DECOR)
		end
		for z = -ROAD_Z + 1.5, ROAD_Z - 1.5, 3 do
			P("Crosswalk", Vector3.new(9, 0.03, 1.5), W(s * (ROAD_X + 7), 0.22, z), PAINT, M.SmoothPlastic, DECOR)
		end
		for z = ROAD_Z + 30, EXT - 6, 18 do
			P("CenterDash", Vector3.new(0.35, 0.03, 8), W(0, 0.22, s * z), PAINT, M.SmoothPlastic, DECOR)
		end
	end
	-- Ampelmasten und Laternen
	local POLE = rgb(46, 50, 56)
	for _, c in ipairs({ { -1, -1 }, { 1, 1 } }) do
		local x, z = c[1] * (ROAD_X + 3), c[2] * (ROAD_Z + 3)
		P("SignalPole", Vector3.new(0.9, 20, 0.9), W(x, 10.9, z), POLE, M.Metal)
		P("SignalArm", Vector3.new(0.5, 0.5, ROAD_Z + 6), W(x, 19.5, z - c[2] * (ROAD_Z + 6) / 2), POLE, M.Metal, DECOR)
		for _, off in ipairs({ 0.55, 0.85 }) do
			local hz = z - c[2] * (ROAD_Z + 6) * off
			P("SignalHead", Vector3.new(1.5, 4.2, 1.2), W(x, 17.2, hz), rgb(24, 25, 28), M.SmoothPlastic, DECOR)
			for i, col in ipairs({ rgb(90, 20, 20), rgb(90, 74, 16), rgb(70, 255, 130) }) do
				P("SignalLamp", Vector3.new(0.2, 0.9, 0.9), W(x - c[1] * 0.8, 18.5 - (i - 1) * 1.3, hz), col, i == 3 and M.Neon or M.SmoothPlastic, DECOR)
			end
		end
	end
	for x = 70, EXT - 10, 62 do
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local px, pz = sx * x, sz * (ROAD_Z + 2.4)
				P("LampPole", Vector3.new(0.7, 24, 0.7), W(px, 12.9, pz), POLE, M.Metal)
				P("LampArm", Vector3.new(0.35, 0.35, 7), W(px, 24.6, pz - sz * 3.5), POLE, M.Metal, DECOR)
				P("LampHead", Vector3.new(1.4, 0.4, 3), W(px, 24.4, pz - sz * 7), rgb(255, 232, 190), M.SmoothPlastic, DECOR)
			end
		end
	end

	-- Gebaeude mit Fassadentiefe ---------------------------------------------------------------------------------------
	local LIT = { rgb(255, 214, 150), rgb(255, 236, 200), rgb(255, 196, 120), rgb(214, 232, 255) }
	local function building(cx, cz, w, d, st)
		local m = Instance.new("Model")
		m.Name = st.name
		local base = W(cx, 0.9, cz)
		local F, GH, FH = st.floors, st.ground or 14, st.floorH or 11
		local H = GH + F * FH
		P("Core", Vector3.new(w - 2.6, H, d - 2.6), base * CFrame.new(0, H / 2, 0), st.glass, M.Glass, { refl = 0.25 }, m)
		P("Roof", Vector3.new(w + 0.6, 1.6, d + 0.6), base * CFrame.new(0, H + 0.4, 0), st.trim, M.Concrete, nil, m)
		P("RoofDeck", Vector3.new(w - 3, 0.3, d - 3), base * CFrame.new(0, H + 1.3, 0), rgb(116, 118, 122), M.Concrete, DECOR, m)
		for _ = 1, 3 do
			P("RoofUnit", Vector3.new(rng:NextInteger(4, 9), 3.4, rng:NextInteger(4, 8)), base * CFrame.new(rng:NextNumber(-w / 3, w / 3), H + 3, rng:NextNumber(-d / 3, d / 3)), rgb(170, 172, 176), M.Metal, DECOR, m)
		end
		local faces = {
			{ CFrame.new(0, 0, d / 2), w, "S" }, { CFrame.new(0, 0, -d / 2) * CFrame.Angles(0, math.pi, 0), w, "N" },
			{ CFrame.new(w / 2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), d, "O" }, { CFrame.new(-w / 2, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), d, "W" },
		}
		for _, f in ipairs(faces) do
			local cf, len = base * f[1], f[2]
			local bays = math.max(2, math.floor(len / (st.bay or 9)))
			local bay = len / bays
			local function at(u, y, o)
				return cf * CFrame.new(u, y, o)
			end
			-- Pfeiler und Bruestungen liegen vor dem zurueckgesetzten Fensterkern
			for b = 0, bays do
				local pw = (b == 0 or b == bays) and 2.2 or (st.pier or 1.4)
				P("Pier", Vector3.new(pw, H - GH, 1.3), at(-len / 2 + b * bay, GH + (H - GH) / 2, -0.65), st.body, M.Plaster or M.Concrete, DECOR, m)
			end
			for fl = 0, F do
				P("Spandrel", Vector3.new(len, st.spandrel or 3.4, 1.15), at(0, GH + fl * FH, -0.58), st.body2 or st.body, M.Concrete, DECOR, m)
				if fl < F then
					local y = GH + (fl + 0.56) * FH
					for b = 1, bays do
						local u = -len / 2 + (b - 0.5) * bay
						P("Mullion", Vector3.new(0.22, FH - (st.spandrel or 3.4), 0.2), at(u, y, -1.05), st.frame, M.Metal, DECOR, m)
						if rng:NextNumber() < 0.46 then
							local p = P("Pane", Vector3.new(bay - 1.9, FH - (st.spandrel or 3.4) - 0.5, 0.1), at(u, y, -1.2), LIT[rng:NextInteger(1, #LIT)], M.Neon, DECOR, m)
							p.Transparency = 1
							CollectionService:AddTag(p, "PreviewWindow")
						end
					end
					P("Sill", Vector3.new(len - 2, 0.3, 0.5), at(0, GH + fl * FH + (st.spandrel or 3.4) / 2 + 0.05, -0.15), st.trim, M.Concrete, DECOR, m)
					if st.balcony and fl % 1 == 0 and f[3] == st.front then
						for b = 1, bays, 2 do
							local u = -len / 2 + (b - 0.5) * bay
							P("Balcony", Vector3.new(bay - 0.6, 0.5, 4), at(u, GH + fl * FH + 1.5, 2), st.trim, M.Concrete, DECOR, m)
							P("Rail", Vector3.new(bay - 0.6, 3, 0.15), at(u, GH + fl * FH + 3.2, 3.9), rgb(190, 220, 228), M.Glass, { decor = true, transp = 0.45 }, m)
						end
					end
				end
			end
			-- Erdgeschoss: Schaufenster, Pfeiler, Schildband, Vordach
			P("ShopGlass", Vector3.new(len - 2, GH - 5, 0.2), at(0, (GH - 5) / 2 + 0.8, -1), rgb(92, 122, 136), M.Glass, { decor = true, transp = 0.2, refl = 0.2 }, m)
			P("ShopBase", Vector3.new(len, 1, 1.3), at(0, 0.5, -0.65), st.trim, M.Concrete, DECOR, m)
			for b = 0, bays, 2 do
				P("ShopPier", Vector3.new(1.6, GH, 1.4), at(-len / 2 + b * bay, GH / 2, -0.6), st.body2 or st.body, M.Concrete, DECOR, m)
			end
			P("SignBand", Vector3.new(len, 3, 1.5), at(0, GH - 1.5, -0.55), st.trim, M.Concrete, DECOR, m)
			if f[3] == st.front then
				P("Awning", Vector3.new(len - 3, 0.5, 5), at(0, GH - 3.6, 2.2) * CFrame.Angles(math.rad(-10), 0, 0), st.awning, M.Fabric, DECOR, m)
			end
			P("Cornice", Vector3.new(len + 1.4, 1.1, 1.4), at(0, H - 0.7, 0.2), st.trim, M.Concrete, DECOR, m)
		end
		if st.neon then
			for _, f in ipairs({ faces[1] }) do
				P("NeonEdge", Vector3.new(f[2] + 0.6, 0.3, 0.3), base * f[1] * CFrame.new(0, H - 2.2, 1.1), st.neon, M.Neon, DECOR, m)
			end
		end
		m.Parent = root
		return m
	end

	local STYLES = {
		{ name = "DecoCoral", floors = 4, body = rgb(238, 176, 158), body2 = rgb(248, 226, 208), trim = rgb(252, 248, 240), glass = rgb(42, 62, 76), frame = rgb(240, 240, 236), awning = rgb(32, 142, 156), front = "S", neon = rgb(255, 80, 170) },
		{ name = "ModernWhite", floors = 7, body = rgb(238, 238, 234), body2 = rgb(226, 228, 228), trim = rgb(70, 78, 88), glass = rgb(36, 60, 72), frame = rgb(60, 66, 74), awning = rgb(46, 56, 84), front = "S", balcony = true, pier = 1 },
		{ name = "TealCondo", floors = 5, body = rgb(150, 208, 204), body2 = rgb(236, 244, 238), trim = rgb(248, 248, 244), glass = rgb(40, 66, 76), frame = rgb(236, 240, 238), awning = rgb(232, 148, 64), front = "S", balcony = true },
		{ name = "SandOffice", floors = 9, body = rgb(214, 198, 174), body2 = rgb(196, 180, 158), trim = rgb(236, 228, 214), glass = rgb(50, 76, 92), frame = rgb(66, 70, 76), awning = rgb(120, 48, 52), front = "S", pier = 1.8, bay = 8 },
		{ name = "DecoYellow", floors = 3, body = rgb(246, 222, 150), body2 = rgb(252, 244, 216), trim = rgb(255, 252, 244), glass = rgb(44, 64, 78), frame = rgb(244, 240, 228), awning = rgb(206, 66, 80), front = "S", neon = rgb(60, 230, 255) },
	}
	local i = 0
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local x = ROAD_X + 16
			for _, w in ipairs({ 46, 38, 54, 36 }) do
				i += 1
				local st = table.clone(STYLES[(i - 1) % #STYLES + 1])
				st.front = sz > 0 and "N" or "S"
				local d = 62
				if x + w <= EXT - 6 then
					building(sx * (x + w / 2), sz * (ROAD_Z + 16 + d / 2), w, d, st)
				end
				x += w
			end
		end
	end
	root.Parent = workspace
	local n = 0
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return string.format("Musterkreuzung: %d Gebaeude, %d Teile", i, n)
end
