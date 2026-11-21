-- Schritt 61: Neue Stadt MIAMI STATE (eigener Entwurf). Baut Strassen, Stadtteile und Gebaeude nach festem Plan in
-- ServerStorage.NewCity; die bestehende Map bleibt dabei unberuehrt. Schritt 62 setzt die Stadt in die Welt.
-- Stadtteile: Downtown (Mitte), Business, Nightlife/Ocean Drive (Osten), Residential (Westen), Industrie/Hafen (Sueden).
-- Plandaten (Stellplaetze, Ladenfronten, Kartengeometrie) liegen als JSON in ServerStorage.NewCityData.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local InsertService = game:GetService("InsertService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local rng = Random.new(6100)
	local G = 0.8 -- Oberkante Gehweg/Grundstueck
	local WALK = 12

	local old = ServerStorage:FindFirstChild("NewCity")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "NewCity"
	local function sub(n)
		local f = Instance.new("Folder")
		f.Name = n
		f.Parent = root
		return f
	end
	local fRoads, fProps, fLots, fBuild = sub("Roads"), sub("StreetProps"), sub("Blocks"), sub("Buildings")

	-- Stadtplan -------------------------------------------------------------------------------------------------------
	local XS = { -1080, -780, -480, -200, 140, 460, 780 }
	local ZS = { -840, -560, -280, 0, 280, 560, 840 }
	local HX = { 15, 15, 15, 15, 24, 15, 18 }
	local HZ = { 15, 15, 15, 24, 15, 15, 15 }
	local NX = { "Sawgrass Rd", "Cypress Ave", "Coconut Ave", "Meridian Ave", "Biscayne Blvd", "Palmetto Ave", "Ocean Drive" }
	local NZ = { "North Shore Rd", "Bayview St", "Hibiscus St", "Flamingo Blvd", "Marlin St", "Harbor St", "Port Rd" }
	-- Bloecke: Spalte 1-6 (West -> Ost), Zeile 1-6 (Nord -> Sued)
	local PLAN = {
		{ "house", "apt", "apt", "park", "tower", "night" },
		{ "house", "apt", "mixed", "site", "tower", "night" },
		{ "house", "apt", "biz", "site", "tower", "night" },
		{ "house", "apt", "biz", "tower", "tower", "biz" },
		{ "site", "site", "biz", "site", "biz", "biz" },
		{ "ind", "ind", "ind", "ind", "ind", "ind" },
	}
	-- Reservierte Flaechen fuer vorhandene Modelle
	local RESERVE = {
		{ -350, -224, 27, 253 }, -- Einkaufszeile
		{ 176, 244, -253, -180 }, -- Bank
		{ 487, 540, 27, 80 }, -- Juwelier
		{ -420, -255, 355, 500 }, -- Tankstelle 1
		{ 210, 400, 610, 825 }, -- Tankstelle 2
		{ 490, 750, 590, 825 }, -- Tankstelle 3
	}
	local function reserved(x0, x1, z0, z1)
		for _, r in ipairs(RESERVE) do
			if x0 < r[2] and x1 > r[1] and z0 < r[4] and z1 > r[3] then
				return r
			end
		end
	end
	-- Die Nebenstrasse zwischen Spalte 1 und 2 entfaellt in Zeile 5: dort steht das Autohaus auf einem Grossgrundstueck
	local function edgeRemovedV(ix, r)
		return ix == 2 and r == 5
	end

	local Data = { Doors = {}, Walk = {}, Parks = {}, Yard = {}, Green = {}, Court = {}, Buildings = {}, Roads = {}, Lots = {}, GreenMap = {}, Nodes = {}, Edges = {} }
	local function dist(x, z)
		if x > 620 and z < 280 then
			return "night"
		elseif z > 560 then
			return "ind"
		elseif x < -480 then
			return "res"
		elseif z > 0 or x < -200 or x > 460 then
			return "biz"
		end
		return "down"
	end

	local function P(parent, name, size, cf, color, mat, o)
		return Kit.part(parent, name, size, cf, color, mat or M.SmoothPlastic, o)
	end
	local function flat(parent, name, x0, x1, z0, z1, top, h, color, mat, o)
		return P(parent, name, Vector3.new(x1 - x0, h, z1 - z0), CFrame.new((x0 + x1) / 2, top - h / 2, (z0 + z1) / 2), color, mat, o)
	end

	-- Fahrbahn ---------------------------------------------------------------------------------------------------------
	local ASPHALT, WALKC, CURB, PAINT, POLE = rgb(54, 56, 62), rgb(198, 194, 184), rgb(150, 150, 146), rgb(236, 236, 230), rgb(46, 50, 56)
	flat(fRoads, "RoadBase", XS[1] - HX[1], XS[7] + HX[7], ZS[1] - HZ[1], ZS[7] + HZ[7], 0.2, 1, ASPHALT, M.Asphalt)
	local function dash(x0, z0, x1, z1, w)
		local dx, dz = x1 - x0, z1 - z0
		local l = math.sqrt(dx * dx + dz * dz)
		if l < 1 then
			return
		end
		P(fRoads, "Marking", Vector3.new(math.abs(dx) > 0 and l or w, 0.03, math.abs(dz) > 0 and l or w), CFrame.new((x0 + x1) / 2, 0.215, (z0 + z1) / 2), PAINT, M.SmoothPlastic, DECOR)
	end
	local isBlvdX = { [5] = true, [7] = false }
	-- V = Nord-Sued-Strasse bei XS[i], H = Ost-West-Strasse bei ZS[j]
	local function roadSegment(vertical, c, a, b, half, blvd)
		local at = function(u, s)
			if vertical then
				return c + u, s
			end
			return s, c + u
		end
		local a2, b2 = a + 15, b - 15
		-- Mittelinsel oder Mittellinie
		if blvd and b2 - a2 > 40 then
			local x, z = at(0, (a2 + b2) / 2)
			local sz = vertical and Vector3.new(5, 0.6, b2 - a2 - 12) or Vector3.new(b2 - a2 - 12, 0.6, 5)
			P(fRoads, "Median", sz, CFrame.new(x, 0.5, z), CURB, M.Concrete)
			P(fRoads, "MedianGrass", sz - Vector3.new(1, 0.5, 1) * 1, CFrame.new(x, 0.82, z), rgb(82, 132, 70), M.Grass, DECOR)
			for s = a2 + 20, b2 - 16, 34 do
				local px, pz = at(0, s)
				Kit.palm(fProps, Vector3.new(px, 0.85, pz), rng:NextInteger(18, 25))
			end
			for s = a2 + 8, b2 - 12, 20 do
				for _, l in ipairs({ -half / 2 - 1, half / 2 + 1 }) do
					local x0, z0 = at(l, s)
					local x1, z1 = at(l, s + 9)
					dash(x0, z0, x1, z1, 0.35)
				end
			end
		else
			for s = a2 + 4, b2 - 8, 18 do
				local x0, z0 = at(0, s)
				local x1, z1 = at(0, s + 8)
				dash(x0, z0, x1, z1, 0.35)
			end
		end
		-- Haltelinien (Rechtsverkehr) und Fussgaengerueberwege
		local function stop(s, side)
			local x0, z0 = at(side * 1, s)
			local x1, z1 = at(side * (half - 1), s)
			P(fRoads, "StopLine", vertical and Vector3.new(math.abs(x1 - x0), 0.03, 1.1) or Vector3.new(1.1, 0.03, math.abs(z1 - z0)), CFrame.new((x0 + x1) / 2, 0.215, (z0 + z1) / 2), PAINT, M.SmoothPlastic, DECOR)
		end
		stop(a2 + 2, vertical and 1 or -1)
		stop(b2 - 2, vertical and -1 or 1)
		for _, s0 in ipairs({ a2 - 6, b2 + 6 }) do
			for u = -half + 1.5, half - 1.5, 3 do
				local x, z = at(u, s0)
				P(fRoads, "Crosswalk", vertical and Vector3.new(1.5, 0.03, 8) or Vector3.new(8, 0.03, 1.5), CFrame.new(x, 0.215, z), PAINT, M.SmoothPlastic, DECOR)
			end
		end
	end
	local nodeId = {}
	local function node(ix, iz)
		local k = ix * 10 + iz
		if not nodeId[k] then
			table.insert(Data.Nodes, { XS[ix], ZS[iz] })
			nodeId[k] = #Data.Nodes
		end
		return nodeId[k]
	end
	for ix = 1, 7 do
		for r = 1, 6 do
			if not edgeRemovedV(ix, r) then
				local a, b = ZS[r] + HZ[r], ZS[r + 1] - HZ[r + 1]
				roadSegment(true, XS[ix], a - 15, b + 15, HX[ix], ix == 5)
				table.insert(Data.Edges, { node(ix, r), node(ix, r + 1) })
				table.insert(Data.Roads, { XS[ix], (ZS[r] + ZS[r + 1]) / 2, HX[ix] * 2, ZS[r + 1] - ZS[r] + HZ[r], 0, ix == 5 and "Highway" or "Street" })
			end
		end
		task.wait()
	end
	for iz = 1, 7 do
		for c = 1, 6 do
			local a, b = XS[c] + HX[c], XS[c + 1] - HX[c + 1]
			roadSegment(false, ZS[iz], a - 15, b + 15, HZ[iz], iz == 4)
			table.insert(Data.Edges, { node(c, iz), node(c + 1, iz) })
			table.insert(Data.Roads, { (XS[c] + XS[c + 1]) / 2, ZS[iz], XS[c + 1] - XS[c] + HX[c], HZ[iz] * 2, 0, iz == 4 and "Highway" or "Street" })
		end
		task.wait()
	end

	-- Ampeln, Schilder --------------------------------------------------------------------------------------------------
	local function signal(cx, cz, approach, hx, hz)
		local yaw = ({ S = 0, N = 180, E = 90, W = -90 })[approach]
		local base = CFrame.new(cx, G, cz) * CFrame.Angles(0, math.rad(yaw), 0)
		local hA, hB = (approach == "S" or approach == "N") and hx or hz, (approach == "S" or approach == "N") and hz or hx
		local m = Instance.new("Model")
		m.Name = "Signal_" .. approach
		m:SetAttribute("Approach", approach)
		local px, pz = hA + 2.6, hB + 2.6
		P(m, "Pole", Vector3.new(0.9, 21, 0.9), base * CFrame.new(px, 10.5, pz), POLE, M.Metal)
		P(m, "Arm", Vector3.new(hA + 3, 0.45, 0.45), base * CFrame.new(px - (hA + 3) / 2, 20, pz), POLE, M.Metal, DECOR)
		for _, f in ipairs({ 0.34, 0.74 }) do
			local hx2 = px - (hA + 3) * f
			P(m, "Head", Vector3.new(1.5, 4.3, 1.1), base * CFrame.new(hx2, 17.6, pz), rgb(24, 25, 28), M.SmoothPlastic, DECOR)
			for i, l in ipairs({ { "Red", rgb(255, 50, 44) }, { "Yellow", rgb(255, 196, 40) }, { "Green", rgb(70, 255, 130) } }) do
				local q = P(m, l[1], Vector3.new(0.92, 0.92, 0.2), base * CFrame.new(hx2, 18.95 - (i - 1) * 1.35, pz + 0.62), l[2], M.Neon, DECOR)
				q.Transparency = 0.85
			end
		end
		CollectionService:AddTag(m, "TrafficSignal")
		m.Parent = fProps
	end
	local function textSign(name, size, cf, text, bg, fg)
		local p = P(fProps, name, size, cf, bg, M.SmoothPlastic, DECOR)
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local g = Instance.new("SurfaceGui")
			g.Face = face
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = 30
			g.MaxDistance = 90
			g.LightInfluence = 0.6
			g.Parent = p
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, 1)
			t.Font = Enum.Font.GothamBold
			t.TextScaled = true
			t.TextColor3 = fg
			t.Text = text
			t.Parent = g
		end
		return p
	end
	for ix = 1, 7 do
		for iz = 1, 7 do
			local x, z, hx, hz = XS[ix], ZS[iz], HX[ix], HZ[iz]
			local major = ix == 5 or iz == 4 or ix == 7
			local inner = ix > 1 and ix < 7 and iz > 1 and iz < 7
			if major and (inner or (ix == 7 and iz > 1 and iz < 7)) and not (ix == 2 and (iz == 5 or iz == 6)) then
				for _, a in ipairs({ "N", "S", "E", "W" }) do
					if not (ix == 7 and a == "E") then
						signal(x, z, a, hx, hz)
					end
				end
			elseif inner then
				for _, s in ipairs({ -1, 1 }) do
					local px, pz = x + s * (hx + 2.4), z - s * (hz + 2.4)
					P(fProps, "StopPole", Vector3.new(0.3, 8, 0.3), CFrame.new(px, G + 4, pz), rgb(170, 172, 176), M.Metal, DECOR)
					textSign("StopSign", Vector3.new(2.6, 2.6, 0.12), CFrame.new(px, G + 8.4, pz) * CFrame.Angles(0, s > 0 and 0 or math.pi, 0), "STOP", rgb(196, 30, 36), Color3.new(1, 1, 1))
				end
			end
			if ix < 7 or iz < 7 then
				local px, pz = x + hx + 2.2, z + hz + 2.2
				P(fProps, "NamePole", Vector3.new(0.28, 11, 0.28), CFrame.new(px, G + 5.5, pz), rgb(170, 172, 176), M.Metal, DECOR)
				textSign("StreetName", Vector3.new(8, 1.3, 0.1), CFrame.new(px + 4, G + 10.6, pz), NX[ix], rgb(24, 96, 62), Color3.new(1, 1, 1))
				textSign("StreetName", Vector3.new(8, 1.3, 0.1), CFrame.new(px, G + 9.1, pz + 4) * CFrame.Angles(0, math.rad(90), 0), NZ[iz], rgb(24, 96, 62), Color3.new(1, 1, 1))
			end
		end
		task.wait()
	end

	-- Strassenlampen: dein Modell "Road Light" ---------------------------------------------------------------------------
	local holder = InsertService:LoadAsset(8809280143)
	for _, d in ipairs(holder:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	local lampT = holder:FindFirstChild("RoadLight")
	lampT.Parent = nil
	holder:Destroy()
	local glow, tallest
	for _, p in ipairs(lampT:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored, p.CanTouch, p.CastShadow = true, false, false
			p.CanCollide, p.CanQuery = false, false
			if p.Material == M.Neon then
				glow = p
			elseif not tallest or p.Size.X > tallest.Size.X then
				tallest = p
			end
		end
	end
	tallest.CanCollide, tallest.CanQuery = true, true
	local cf0, s0 = lampT:GetBoundingBox()
	local pole0 = Vector3.new(tallest.Position.X, cf0.Y - s0.Y / 2, tallest.Position.Z)
	lampT.PrimaryPart = tallest
	lampT.WorldPivot = CFrame.new(pole0)
	local armYaw = math.atan2((glow.Position - pole0).X, (glow.Position - pole0).Z)
	glow.Name = "Lamp"
	local pl = Instance.new("PointLight")
	pl.Range, pl.Brightness, pl.Color, pl.Shadows, pl.Enabled = 44, 1.5, rgb(255, 222, 176), false, false
	pl.Parent = glow
	lampT:ScaleTo(0.74)
	local function lamp(x, z, towardX, towardZ)
		local m = lampT:Clone()
		local yaw = math.atan2(towardX, towardZ) - armYaw
		m:PivotTo(CFrame.new(x, G, z) * CFrame.Angles(0, yaw, 0))
		CollectionService:AddTag(m:FindFirstChild("Lamp", true), "StreetLamp")
		m.Name = "StreetLight"
		m.Parent = fProps
	end

	-- Gebaeude -----------------------------------------------------------------------------------------------------------
	local LIT = { rgb(255, 214, 150), rgb(255, 236, 200), rgb(255, 196, 120), rgb(214, 232, 255) }
	local PALETTE = {
		down = {
			{ body = rgb(226, 228, 228), body2 = rgb(238, 238, 234), trim = rgb(66, 74, 84), glass = rgb(40, 68, 86), awning = rgb(46, 56, 84) },
			{ body = rgb(120, 136, 150), body2 = rgb(142, 156, 168), trim = rgb(224, 228, 230), glass = rgb(34, 66, 90), awning = rgb(32, 142, 156) },
			{ body = rgb(214, 198, 174), body2 = rgb(196, 180, 158), trim = rgb(238, 230, 216), glass = rgb(50, 76, 92), awning = rgb(120, 48, 52) },
			{ body = rgb(52, 66, 82), body2 = rgb(70, 86, 102), trim = rgb(214, 220, 226), glass = rgb(30, 60, 82), awning = rgb(214, 170, 70) },
		},
		biz = {
			{ body = rgb(238, 222, 200), body2 = rgb(250, 240, 226), trim = rgb(72, 80, 90), glass = rgb(44, 66, 80), awning = rgb(196, 62, 72) },
			{ body = rgb(206, 216, 220), body2 = rgb(232, 236, 236), trim = rgb(46, 92, 112), glass = rgb(42, 66, 80), awning = rgb(40, 130, 150) },
			{ body = rgb(226, 190, 164), body2 = rgb(246, 226, 208), trim = rgb(252, 248, 240), glass = rgb(46, 66, 78), awning = rgb(232, 150, 60) },
		},
		res = {
			{ body = rgb(246, 232, 206), body2 = rgb(252, 246, 232), trim = rgb(255, 255, 250), glass = rgb(46, 66, 80), awning = rgb(52, 130, 120) },
			{ body = rgb(190, 222, 214), body2 = rgb(238, 246, 240), trim = rgb(250, 250, 246), glass = rgb(42, 66, 76), awning = rgb(226, 150, 70) },
			{ body = rgb(240, 200, 182), body2 = rgb(250, 232, 220), trim = rgb(255, 252, 244), glass = rgb(46, 64, 76), awning = rgb(190, 70, 80) },
			{ body = rgb(214, 214, 232), body2 = rgb(238, 238, 248), trim = rgb(252, 252, 250), glass = rgb(44, 62, 78), awning = rgb(80, 90, 150) },
		},
		night = {
			{ body = rgb(238, 176, 158), body2 = rgb(248, 226, 208), trim = rgb(252, 248, 240), glass = rgb(42, 62, 76), awning = rgb(32, 142, 156), neon = rgb(255, 70, 170) },
			{ body = rgb(150, 208, 204), body2 = rgb(236, 244, 238), trim = rgb(248, 248, 244), glass = rgb(40, 66, 76), awning = rgb(232, 148, 64), neon = rgb(60, 230, 255) },
			{ body = rgb(246, 222, 150), body2 = rgb(252, 244, 216), trim = rgb(255, 252, 244), glass = rgb(44, 64, 78), awning = rgb(206, 66, 80), neon = rgb(255, 120, 60) },
			{ body = rgb(206, 176, 226), body2 = rgb(240, 228, 246), trim = rgb(252, 250, 252), glass = rgb(44, 58, 80), awning = rgb(110, 60, 160), neon = rgb(180, 110, 255) },
		},
	}
	local FACE = {
		S = CFrame.new(0, 0, 0.5), N = CFrame.Angles(0, math.pi, 0), O = CFrame.Angles(0, math.pi / 2, 0), W = CFrame.Angles(0, -math.pi / 2, 0),
	}
	local count = 0
	local function building(cx, cz, w, d, st)
		count += 1
		local m = Instance.new("Model")
		m.Name = (st.kind or "Building") .. "_" .. count
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local base = CFrame.new(cx, G, cz)
		local F, GH, FH = st.floors, st.ground or 14, st.floorH or 11
		local H = GH + F * FH
		local spand = st.spandrel or 3.3
		P(m, "Core", Vector3.new(w - 2.6, H, d - 2.6), base * CFrame.new(0, H / 2, 0), st.glass, M.Glass, { refl = 0.22 })
		P(m, "Roof", Vector3.new(w + 0.6, 1.6, d + 0.6), base * CFrame.new(0, H + 0.4, 0), st.trim, M.Concrete)
		P(m, "RoofDeck", Vector3.new(w - 3, 0.3, d - 3), base * CFrame.new(0, H + 1.3, 0), rgb(116, 118, 122), M.Concrete, DECOR)
		for _ = 1, st.tower and 3 or 2 do
			P(m, "RoofUnit", Vector3.new(rng:NextInteger(4, 9), 3.4, rng:NextInteger(4, 8)), base * CFrame.new(rng:NextNumber(-w / 3, w / 3), H + 3, rng:NextNumber(-d / 3, d / 3)), rgb(170, 172, 176), M.Metal, DECOR)
		end
		local faces = {
			{ "S", CFrame.new(0, 0, d / 2), w }, { "N", CFrame.new(0, 0, -d / 2) * FACE.N, w },
			{ "O", CFrame.new(w / 2, 0, 0) * FACE.O, d }, { "W", CFrame.new(-w / 2, 0, 0) * FACE.W, d },
		}
		local bayW = st.bay or 10
		local paneP = st.paneP or 0.34
		for _, f in ipairs(faces) do
			if not st.hide or not st.hide[f[1]] then
				local cf, len = base * f[2], f[3]
				local bays = math.max(2, math.floor(len / bayW))
				local bay = len / bays
				local function at(u, y, o)
					return cf * CFrame.new(u, y, o)
				end
				for b = 0, bays do
					local pw = (b == 0 or b == bays) and 2.2 or (st.pier or 1.4)
					P(m, "Pier", Vector3.new(pw, H - GH, 1.3), at(-len / 2 + b * bay, GH + (H - GH) / 2, -0.65), st.body, M.Concrete, DECOR)
				end
				for fl = 0, F do
					P(m, "Spandrel", Vector3.new(len, spand, 1.15), at(0, GH + fl * FH, -0.58), st.body2, M.Concrete, DECOR)
					if fl < F then
						local y = GH + (fl + 0.56) * FH
						for b = 1, bays do
							if rng:NextNumber() < paneP then
								local p = P(m, "LitWindow", Vector3.new(bay - 2, FH - spand - 0.5, 0.1), at(-len / 2 + (b - 0.5) * bay, y, -1.2), LIT[rng:NextInteger(1, #LIT)], M.Neon, DECOR)
								p.Transparency = 1
								CollectionService:AddTag(p, "NightWindow")
							end
						end
						if st.balcony and f[1] == st.front then
							for b = 1, bays, 2 do
								local u = -len / 2 + (b - 0.5) * bay
								P(m, "Balcony", Vector3.new(bay - 0.6, 0.5, 4), at(u, GH + fl * FH + 1.5, 2), st.trim, M.Concrete, DECOR)
								P(m, "Rail", Vector3.new(bay - 0.6, 3, 0.15), at(u, GH + fl * FH + 3.2, 3.9), rgb(190, 220, 228), M.Glass, { decor = true, transp = 0.45 })
							end
						end
					end
				end
				P(m, "ShopGlass", Vector3.new(len - 2, GH - 5, 0.2), at(0, (GH - 5) / 2 + 0.8, -1), rgb(92, 122, 136), M.Glass, { decor = true, transp = 0.18, refl = 0.2 })
				P(m, "ShopBase", Vector3.new(len, 1, 1.3), at(0, 0.5, -0.65), st.trim, M.Concrete, DECOR)
				for b = 0, bays, 2 do
					P(m, "ShopPier", Vector3.new(1.6, GH, 1.4), at(-len / 2 + b * bay, GH / 2, -0.6), st.body2, M.Concrete, DECOR)
				end
				P(m, "SignBand", Vector3.new(len, 3, 1.5), at(0, GH - 1.5, -0.55), st.trim, M.Concrete, DECOR)
				P(m, "Cornice", Vector3.new(len + 1.4, 1.1, 1.4), at(0, H - 0.7, 0.2), st.trim, M.Concrete, DECOR)
				if f[1] == st.front then
					P(m, "Awning", Vector3.new(len - 4, 0.45, 5), at(0, GH - 3.9, 2.4) * CFrame.Angles(math.rad(10), 0, 0), st.awning, M.Fabric, DECOR)
					if st.neon then
						P(m, "NeonEdge", Vector3.new(len + 0.4, 0.3, 0.3), at(0, H - 2.4, 1.1), st.neon, M.Neon, DECOR)
						CollectionService:AddTag(P(m, "NeonBand", Vector3.new(len - 2, 0.25, 0.25), at(0, GH + 0.4, 0.3), st.neon, M.Neon, DECOR), "NightAccent")
					end
					local door = at(0, 0, 3.2)
					table.insert(Data.Doors, { X = door.X, Y = G, Z = door.Z, LX = cf.LookVector.X * -1, LZ = cf.LookVector.Z * -1, D = dist(cx, cz), W = len, SY = G + GH - 1.5 })
				end
			end
		end
		m.Parent = fBuild
		table.insert(Data.Buildings, { math.floor(cx), math.floor(cz), math.floor(w), math.floor(d), 0, math.floor(H) })
		table.insert(Data.Yard, { X = cx + w / 2 - 2, Z = cz + d / 2 - 2, K = "b" })
		return m
	end

	local function house(cx, cz, front)
		count += 1
		local m = Instance.new("Model")
		m.Name = "House_" .. count
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local yaw = ({ S = 0, N = math.pi, O = math.pi / 2, W = -math.pi / 2 })[front]
		local base = CFrame.new(cx, G, cz) * CFrame.Angles(0, yaw, 0)
		local pal = PALETTE.res[rng:NextInteger(1, #PALETTE.res)]
		local roofC = ({ rgb(176, 96, 72), rgb(150, 84, 66), rgb(92, 100, 112), rgb(196, 120, 88) })[rng:NextInteger(1, 4)]
		local w, d, h = rng:NextInteger(30, 36), rng:NextInteger(26, 30), 11
		P(m, "Body", Vector3.new(w, h, d), base * CFrame.new(0, h / 2, -4), pal.body, M.Concrete)
		P(m, "Plinth", Vector3.new(w + 0.5, 1, d + 0.5), base * CFrame.new(0, 0.5, -4), pal.trim, M.Concrete, DECOR)
		local rh = 6
		Kit.wedge(m, "RoofA", Vector3.new(w + 2, rh, d / 2 + 1), base * CFrame.new(0, h + rh / 2, -4 - d / 4 - 0.5), roofC, M.Slate)
		Kit.wedge(m, "RoofB", Vector3.new(w + 2, rh, d / 2 + 1), base * CFrame.new(0, h + rh / 2, -4 + d / 4 + 0.5) * CFrame.Angles(0, math.pi, 0), roofC, M.Slate)
		local z = -4 + d / 2 + 0.1
		for _, u in ipairs({ -w / 3, w / 3 }) do
			P(m, "WindowFrame", Vector3.new(6.6, 5.6, 0.3), base * CFrame.new(u, 6, z), pal.trim, M.SmoothPlastic, DECOR)
			P(m, "Window", Vector3.new(5.6, 4.6, 0.32), base * CFrame.new(u, 6, z), pal.glass, M.Glass, DECOR)
			if rng:NextNumber() < 0.5 then
				local q = P(m, "LitWindow", Vector3.new(5.2, 4.2, 0.1), base * CFrame.new(u, 6, z + 0.2), LIT[rng:NextInteger(1, #LIT)], M.Neon, DECOR)
				q.Transparency = 1
				CollectionService:AddTag(q, "NightWindow")
			end
		end
		P(m, "Door", Vector3.new(4, 7.4, 0.3), base * CFrame.new(0, 3.9, z), pal.awning, M.SmoothPlastic, DECOR)
		P(m, "PorchRoof", Vector3.new(9, 0.5, 4), base * CFrame.new(0, 8.4, z + 2), pal.trim, M.Concrete, DECOR)
		for _, u in ipairs({ -4, 4 }) do
			P(m, "PorchPost", Vector3.new(0.5, 7.6, 0.5), base * CFrame.new(u, 4.4, z + 3.6), pal.trim, M.SmoothPlastic, DECOR)
		end
		P(m, "Lawn", Vector3.new(44, 0.12, 52), base * CFrame.new(0, 0.06, -2), rgb(92, 142, 78), M.Grass, DECOR)
		P(m, "Walkway", Vector3.new(4, 0.14, 16), base * CFrame.new(0, 0.1, 17), rgb(206, 200, 188), M.Concrete, DECOR)
		P(m, "Driveway", Vector3.new(11, 0.15, 22), base * CFrame.new(w / 2 - 2, 0.11, 14), rgb(120, 122, 126), M.Concrete, DECOR)
		m.Parent = fBuild
		table.insert(Data.Buildings, { math.floor(cx), math.floor(cz), w, d, 0, 17 })
		local door = base * CFrame.new(0, 0, z + 4)
		local out = base.LookVector * -1
		table.insert(Data.Doors, { X = door.X, Y = G, Z = door.Z, LX = out.X, LZ = out.Z, D = "res", W = 8, SY = G + 9 })
		local park = base * CFrame.new(w / 2 - 2, 0, 16)
		table.insert(Data.Parks, { X = park.X, Y = G + 0.2, Z = park.Z, Yaw = math.deg(yaw) })
	end

	local function warehouse(cx, cz, w, d, front)
		count += 1
		local m = Instance.new("Model")
		m.Name = "Warehouse_" .. count
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local yaw = front == "N" and math.pi or 0
		local base = CFrame.new(cx, G, cz) * CFrame.Angles(0, yaw, 0)
		local H = rng:NextInteger(24, 32)
		local wall = ({ rgb(178, 184, 190), rgb(136, 150, 160), rgb(196, 188, 170), rgb(120, 134, 130) })[rng:NextInteger(1, 4)]
		P(m, "Body", Vector3.new(w, H, d), base * CFrame.new(0, H / 2, 0), wall, M.DiamondPlate)
		P(m, "RoofEdge", Vector3.new(w + 1.2, 1.4, d + 1.2), base * CFrame.new(0, H + 0.4, 0), rgb(70, 76, 84), M.Metal)
		P(m, "BaseBand", Vector3.new(w + 0.4, 4, d + 0.4), base * CFrame.new(0, 2, 0), rgb(82, 88, 96), M.Concrete, DECOR)
		P(m, "Stripe", Vector3.new(w + 0.3, 1.2, d + 0.3), base * CFrame.new(0, H - 4, 0), ({ rgb(214, 120, 44), rgb(40, 130, 160), rgb(190, 60, 60) })[rng:NextInteger(1, 3)], M.SmoothPlastic, DECOR)
		local z = d / 2 + 0.2
		for u = -w / 2 + 18, w / 2 - 16, 26 do
			P(m, "DockDoor", Vector3.new(15, 15, 0.4), base * CFrame.new(u, 7.5, z), rgb(226, 228, 228), M.DiamondPlate, DECOR)
			P(m, "DockFrame", Vector3.new(17, 1, 0.6), base * CFrame.new(u, 15.5, z), rgb(236, 190, 50), M.SmoothPlastic, DECOR)
			P(m, "DockLight", Vector3.new(2.4, 0.5, 1), base * CFrame.new(u, 17.4, z + 0.5), rgb(255, 228, 180), M.Neon, DECOR)
		end
		for u = -w / 2 + 8, w / 2 - 6, 14 do
			P(m, "Skylight", Vector3.new(9, 2, 0.3), base * CFrame.new(u, H - 8, z), rgb(70, 100, 116), M.Glass, DECOR)
		end
		m.Parent = fBuild
		table.insert(Data.Buildings, { math.floor(cx), math.floor(cz), w, d, 0, H })
		local door = base * CFrame.new(0, 0, z + 4)
		local out = base.LookVector * -1
		table.insert(Data.Doors, { X = door.X, Y = G, Z = door.Z, LX = out.X, LZ = out.Z, D = "ind", W = 20, SY = G + 20 })
	end

	-- Grundstuecke ------------------------------------------------------------------------------------------------------
	local function block(x0, x1, z0, z1)
		local R = 8
		local top, h = G, 0.7
		flat(fLots, "Sidewalk", x0 + R, x1 - R, z0, z1, top, h, WALKC, M.Concrete)
		flat(fLots, "Sidewalk", x0, x0 + R, z0 + R, z1 - R, top, h, WALKC, M.Concrete)
		flat(fLots, "Sidewalk", x1 - R, x1, z0 + R, z1 - R, top, h, WALKC, M.Concrete)
		for _, c in ipairs({ { x0 + R, z0 + R }, { x1 - R, z0 + R }, { x0 + R, z1 - R }, { x1 - R, z1 - R } }) do
			P(fLots, "SidewalkCorner", Vector3.new(h, R * 2, R * 2), CFrame.new(c[1], top - h / 2, c[2]) * CFrame.Angles(0, 0, math.rad(90)), WALKC, M.Concrete, { shape = Enum.PartType.Cylinder })
		end
		flat(fLots, "Curb", x0 + R, x1 - R, z0, z0 + 0.6, top + 0.02, 0.74, CURB, M.Concrete, DECOR)
		flat(fLots, "Curb", x0 + R, x1 - R, z1 - 0.6, z1, top + 0.02, 0.74, CURB, M.Concrete, DECOR)
		flat(fLots, "Curb", x0, x0 + 0.6, z0 + R, z1 - R, top + 0.02, 0.74, CURB, M.Concrete, DECOR)
		flat(fLots, "Curb", x1 - 0.6, x1, z0 + R, z1 - R, top + 0.02, 0.74, CURB, M.Concrete, DECOR)
		for x = x0 + 30, x1 - 20, 84 do
			for _, s in ipairs({ { z0 + 2.2, 1 }, { z1 - 2.2, -1 } }) do
				lamp(x, s[1], 0, -s[2])
			end
		end
		for z = z0 + 54, z1 - 40, 84 do
			for _, s in ipairs({ { x0 + 2.2, 1 }, { x1 - 2.2, -1 } }) do
				lamp(s[1], z, -s[2], 0)
			end
		end
		for x = x0 + 20, x1 - 16, 22 do
			table.insert(Data.Walk, { X = x, Z = z0 + WALK - 3, LX = 0, LZ = -1 })
			table.insert(Data.Walk, { X = x, Z = z1 - WALK + 3, LX = 0, LZ = 1 })
		end
		for z = z0 + 20, z1 - 16, 22 do
			table.insert(Data.Walk, { X = x0 + WALK - 3, Z = z, LX = -1, LZ = 0 })
			table.insert(Data.Walk, { X = x1 - WALK + 3, Z = z, LX = 1, LZ = 0 })
		end
	end

	local function ramp(x, z, dirX, dirZ, width)
		local h = G + 0.04 - 0.2
		local toLot = Vector3.new(dirX, 0, dirZ)
		local c = Vector3.new(x, 0.2 + h / 2, z) - toLot * 2
		Kit.wedge(fRoads, "DriveRamp", Vector3.new(width, h, 4), CFrame.lookAt(c, c - toLot), ASPHALT, M.Asphalt)
	end
	local function drive(x0, x1, z0, z1)
		flat(fLots, "Driveway", x0, x1, z0, z1, G + 0.05, 0.2, rgb(70, 72, 78), M.Asphalt)
		table.insert(Data.Lots, { (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0, 0 })
	end
	local function parkingRows(x0, x1, z0, z1)
		flat(fLots, "Parking", x0, x1, z0, z1, G + 0.05, 0.2, rgb(66, 68, 74), M.Asphalt)
		table.insert(Data.Lots, { (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0, 0 })
		for _, row in ipairs({ { z0 + 9, 0 }, { z1 - 9, 180 } }) do
			if z1 - z0 >= 44 then
				local n = 0
				for x = x0 + 8, x1 - 6, 11 do
					P(fLots, "ParkLine", Vector3.new(0.3, 0.03, 16), CFrame.new(x, G + 0.07, row[1]), PAINT, M.SmoothPlastic, DECOR)
					if x + 11 <= x1 - 6 then
						n += 1
						table.insert(Data.Parks, { X = x + 5.5, Y = G + 0.2, Z = row[1], Yaw = row[2] })
					end
				end
			end
		end
	end

	local function row(axis, a, b, c, depth, front, kind, pal, hideEnds, opts)
		local cur = a
		while cur < b - 18 do
			local w = rng:NextInteger(opts.minW, opts.maxW)
			if b - cur - w < opts.minW then
				w = b - cur
			end
			local x0, x1, z0, z1
			if axis == "X" then
				x0, x1, z0, z1 = cur, cur + w, c - depth / 2, c + depth / 2
			else
				x0, x1, z0, z1 = c - depth / 2, c + depth / 2, cur, cur + w
			end
			local r = reserved(x0 - 3, x1 + 3, z0 - 3, z1 + 3)
			if r then
				cur = (axis == "X" and r[2] or r[4]) + 4
			else
				local st = table.clone(pal[rng:NextInteger(1, #pal)])
				st.kind, st.front = kind, front
				st.floors = rng:NextInteger(opts.minF, opts.maxF)
				st.balcony = opts.balcony and rng:NextNumber() < 0.6
				st.paneP = opts.paneP
				st.bay = opts.bay
				local hide = {}
				if axis == "X" then
					if cur > a + 1 then
						hide.W = true
					end
					if cur + w < b - 1 then
						hide.O = true
					end
				else
					if cur > a + 1 then
						hide.N = true
					end
					if cur + w < b - 1 then
						hide.S = true
					end
				end
				st.hide = hide
				building((x0 + x1) / 2, (z0 + z1) / 2, x1 - x0 - 0.2, z1 - z0 - 0.2, st)
				cur += w
			end
		end
	end

	local OPT = {
		apt = { minW = 40, maxW = 62, minF = 3, maxF = 6, balcony = true, paneP = 0.36, bay = 10 },
		biz = { minW = 34, maxW = 58, minF = 2, maxF = 5, balcony = false, paneP = 0.3, bay = 10 },
		mixed = { minW = 36, maxW = 58, minF = 3, maxF = 7, balcony = true, paneP = 0.32, bay = 10 },
		night = { minW = 38, maxW = 60, minF = 3, maxF = 6, balcony = true, paneP = 0.42, bay = 10 },
	}

	local function perimeter(x0, x1, z0, z1, kind, pal, opt)
		local ix0, ix1, iz0, iz1 = x0 + WALK, x1 - WALK, z0 + WALK, z1 - WALK
		local D = rng:NextInteger(46, 56)
		local gateX = (ix0 + ix1) / 2
		local gate = 13
		row("X", ix0, gateX - gate, iz0 + D / 2, D, "N", kind, pal, true, opt)
		row("X", gateX + gate, ix1, iz0 + D / 2, D, "N", kind, pal, true, opt)
		row("X", ix0, ix1, iz1 - D / 2, D, "S", kind, pal, true, opt)
		row("Z", iz0 + D + 1, iz1 - D - 1, ix0 + D / 2, D, "W", kind, pal, true, opt)
		row("Z", iz0 + D + 1, iz1 - D - 1, ix1 - D / 2, D, "O", kind, pal, true, opt)
		if not reserved(gateX - gate, gateX + gate, iz0, iz0 + D) then
			drive(gateX - gate + 1, gateX + gate - 1, z0, iz0 + D + 2)
			ramp(gateX, z0, 0, 1, 2 * gate - 2)
		end
		local cx0, cx1, cz0, cz1 = ix0 + D + 2, ix1 - D - 2, iz0 + D + 2, iz1 - D - 2
		if cx1 - cx0 > 40 and cz1 - cz0 > 40 and not reserved(cx0, cx1, cz0, cz1) then
			parkingRows(cx0, cx1, cz0, cz1)
			for _, c in ipairs({ { cx0 + 3, cz0 + 3 }, { cx1 - 3, cz1 - 3 } }) do
				table.insert(Data.Court, { X = c[1], Z = c[2] })
			end
		end
	end

	local function towers(x0, x1, z0, z1)
		local ix0, ix1, iz0, iz1 = x0 + WALK, x1 - WALK, z0 + WALK, z1 - WALK
		local mx, mz = (ix0 + ix1) / 2, (iz0 + iz1) / 2
		local cells = { { ix0, mx - 7, iz0, mz - 7, "N" }, { mx + 7, ix1, iz0, mz - 7, "N" }, { ix0, mx - 7, mz + 7, iz1, "S" }, { mx + 7, ix1, mz + 7, iz1, "S" } }
		for _, c in ipairs(cells) do
			if not reserved(c[1], c[2], c[3], c[4]) then
				local st = table.clone(PALETTE.down[rng:NextInteger(1, #PALETTE.down)])
				st.kind, st.front, st.tower = "Tower", c[5], true
				st.floors = rng:NextInteger(11, 26)
				st.ground, st.floorH = 18, 11
				st.bay, st.paneP, st.pier = 13, 0.2, 1.8
				local w, d = c[2] - c[1] - rng:NextInteger(0, 16), c[4] - c[3] - rng:NextInteger(0, 12)
				local cx = (c[1] < mx) and c[1] + w / 2 or c[2] - w / 2
				local cz = (c[5] == "N") and c[3] + d / 2 or c[4] - d / 2
				building(cx, cz, w, d, st)
			end
		end
		flat(fLots, "Plaza", mx - 7, mx + 7, iz0, iz1, G + 0.04, 0.15, rgb(214, 208, 196), M.Slate, DECOR)
		flat(fLots, "Plaza", ix0, ix1, mz - 7, mz + 7, G + 0.04, 0.15, rgb(214, 208, 196), M.Slate, DECOR)
		table.insert(Data.Green, { X = mx, Z = mz })
		for _, s in ipairs({ -1, 1 }) do
			Kit.palm(fProps, Vector3.new(mx + s * 5, G, mz + s * 40), 18)
		end
	end

	local function park(x0, x1, z0, z1)
		local ix0, ix1, iz0, iz1 = x0 + WALK, x1 - WALK, z0 + WALK, z1 - WALK
		flat(fLots, "Lawn", ix0, ix1, iz0, iz1, G + 0.08, 0.2, rgb(88, 144, 76), M.Grass)
		table.insert(Data.GreenMap, { (ix0 + ix1) / 2, (iz0 + iz1) / 2, ix1 - ix0, iz1 - iz0, 0 })
		local mx, mz = (ix0 + ix1) / 2, (iz0 + iz1) / 2
		flat(fLots, "Path", mx - 4, mx + 4, iz0, iz1, G + 0.11, 0.2, rgb(216, 204, 176), M.Sandstone, DECOR)
		flat(fLots, "Path", ix0, ix1, mz - 4, mz + 4, G + 0.11, 0.2, rgb(216, 204, 176), M.Sandstone, DECOR)
		P(fLots, "Fountain", Vector3.new(1.6, 26, 26), CFrame.new(mx, G + 0.9, mz) * CFrame.Angles(0, 0, math.rad(90)), rgb(226, 222, 212), M.Marble, { shape = Enum.PartType.Cylinder })
		P(fLots, "FountainWater", Vector3.new(0.2, 22, 22), CFrame.new(mx, G + 1.65, mz) * CFrame.Angles(0, 0, math.rad(90)), rgb(70, 190, 220), M.Glass, { decor = true, transp = 0.2, refl = 0.3, shape = Enum.PartType.Cylinder })
		for i = 1, 22 do
			local x, z = rng:NextNumber(ix0 + 8, ix1 - 8), rng:NextNumber(iz0 + 8, iz1 - 8)
			if math.abs(x - mx) > 12 and math.abs(z - mz) > 12 then
				Kit.palm(fProps, Vector3.new(x, G + 0.1, z), rng:NextInteger(16, 26))
				table.insert(Data.Green, { X = x + 4, Z = z + 4 })
			end
		end
	end

	local function industrial(x0, x1, z0, z1)
		local ix0, ix1, iz0, iz1 = x0 + WALK, x1 - WALK, z0 + WALK, z1 - WALK
		flat(fLots, "Yard", ix0, ix1, iz0, iz1, G + 0.05, 0.2, rgb(92, 94, 98), M.Concrete)
		table.insert(Data.Lots, { (ix0 + ix1) / 2, (iz0 + iz1) / 2, ix1 - ix0, iz1 - iz0, 0 })
		local h = (iz1 - iz0) / 2
		for i, s in ipairs({ "N", "S" }) do
			local d = rng:NextInteger(70, 82)
			local cz = s == "N" and iz0 + d / 2 + 1 or iz1 - d / 2 - 1
			if not reserved(ix0, ix1, cz - d / 2, cz + d / 2) then
				local w = math.floor(ix1 - ix0 - rng:NextInteger(8, 60))
				-- Tore zeigen in den Hof
				warehouse((ix0 + ix1) / 2 + (i == 1 and -1 or 1) * (ix1 - ix0 - w) / 2, cz, w, d, s == "N" and "S" or "N")
			end
		end
		local gx = (ix0 + ix1) / 2
		if not reserved(gx - 15, gx + 15, z1 - WALK, z1) then
			drive(gx - 15, gx + 15, iz1 - 2, z1)
			ramp(gx, z1, 0, -1, 30)
		end
		for x = ix0 + 14, ix1 - 14, 18 do
			table.insert(Data.Parks, { X = x, Y = G + 0.2, Z = (iz0 + iz1) / 2, Yaw = 90 })
			table.insert(Data.Court, { X = x, Z = (iz0 + iz1) / 2 + 12 })
		end
	end

	local function houses(x0, x1, z0, z1)
		local ix0, ix1, iz0, iz1 = x0 + WALK, x1 - WALK, z0 + WALK, z1 - WALK
		flat(fLots, "Gardens", ix0, ix1, iz0, iz1, G + 0.03, 0.1, rgb(100, 148, 84), M.Grass)
		table.insert(Data.GreenMap, { (ix0 + ix1) / 2, (iz0 + iz1) / 2, ix1 - ix0, iz1 - iz0, 0 })
		for x = ix0 + 26, ix1 - 22, 48 do
			house(x, iz0 + 28, "N")
			house(x, iz1 - 28, "S")
		end
		for z = iz0 + 84, iz1 - 80, 50 do
			house(ix0 + 28, z, "W")
			house(ix1 - 28, z, "O")
		end
		for _ = 1, 6 do
			Kit.palm(fProps, Vector3.new(rng:NextNumber(ix0 + 70, ix1 - 70), G + 0.05, rng:NextNumber(iz0 + 70, iz1 - 70)), rng:NextInteger(16, 22))
		end
		table.insert(Data.Court, { X = (ix0 + ix1) / 2, Z = (iz0 + iz1) / 2 })
	end

	-- Stadt aufbauen -----------------------------------------------------------------------------------------------------
	for r = 1, 6 do
		for c = 1, 6 do
			if not (c == 2 and r == 5) then
				local cEnd = (c == 1 and r == 5) and 2 or c
				local x0, x1 = XS[c] + HX[c], XS[cEnd + 1] - HX[cEnd + 1]
				local z0, z1 = ZS[r] + HZ[r], ZS[r + 1] - HZ[r + 1]
				block(x0, x1, z0, z1)
				local k = PLAN[r][c]
				if k == "house" then
					houses(x0, x1, z0, z1)
				elseif k == "tower" then
					towers(x0, x1, z0, z1)
				elseif k == "park" then
					park(x0, x1, z0, z1)
				elseif k == "ind" then
					industrial(x0, x1, z0, z1)
				elseif k == "apt" then
					perimeter(x0, x1, z0, z1, "Apartments", PALETTE.res, OPT.apt)
				elseif k == "biz" then
					perimeter(x0, x1, z0, z1, "Commercial", PALETTE.biz, OPT.biz)
				elseif k == "mixed" then
					perimeter(x0, x1, z0, z1, "Mixed", PALETTE.biz, OPT.mixed)
				elseif k == "night" then
					perimeter(x0, x1, z0, z1, "Hotel", PALETTE.night, OPT.night)
				end
				ServerStorage:SetAttribute("CityStatus", string.format("Block %d/%d, %d Gebaeude", (r - 1) * 6 + c, 36, count))
				task.wait()
			end
		end
	end

	-- Zufahrten der vorhandenen Grossgebaeude
	local SITES = {
		{ -21.5, 4.5, -50, -24, 0, -1, 26, -8.5, -24 }, -- Polizei Haupteinfahrt
		{ 40, 116, -114, -88, -1, 0, 26, 116, -101 }, -- Polizei Hof
		{ -34, 29, 530, 545, 0, -1, 63, -2.5, 545 }, -- Feuerwache
		{ -35, 15, -345, -295, 0, -1, 50, -10, -295 }, -- Krankenhaus
		{ -800, -760, 490, 545, 0, -1, 40, -780, 545 }, -- Autohaus
		{ -232, -215, 157, 183, -1, 0, 26, -215, 170 }, -- Einkaufszeile
		{ -355, -325, 475, 545, 0, -1, 30, -340, 545 }, -- Tankstelle 1
		{ 290, 320, 775, 825, 0, -1, 30, 305, 825 }, -- Tankstelle 2
		{ 600, 636, 800, 825, 0, -1, 36, 618, 825 }, -- Tankstelle 3
	}
	for _, s in ipairs(SITES) do
		drive(s[1], s[2], s[3], s[4])
		ramp(s[8], s[9], -s[5] * 0 + (s[5] ~= 0 and s[5] or 0), s[6], s[7])
	end
	parkingRows(-930, -632, 492, 535)
	parkingRows(-100, 80, -345, -310)

	-- Strandpromenade (Ocean Drive) --------------------------------------------------------------------------------------
	flat(fLots, "Promenade", XS[7] + HX[7], XS[7] + HX[7] + 24, ZS[1] - HZ[1], ZS[7] + HZ[7], G, 0.7, rgb(222, 208, 180), M.Concrete)
	flat(fLots, "PromenadeWood", XS[7] + HX[7] + 10, XS[7] + HX[7] + 22, ZS[1] - HZ[1], ZS[7] + HZ[7], G + 0.06, 0.2, rgb(164, 124, 88), M.WoodPlanks, DECOR)
	flat(fLots, "Promenade", XS[1] - HX[1] - 14, XS[1] - HX[1], ZS[1] - HZ[1], ZS[7] + HZ[7], G, 0.7, WALKC, M.Concrete)
	flat(fLots, "Promenade", XS[1] - HX[1], XS[7] + HX[7], ZS[1] - HZ[1] - 14, ZS[1] - HZ[1], G, 0.7, WALKC, M.Concrete)
	flat(fLots, "Promenade", XS[1] - HX[1], XS[7] + HX[7], ZS[7] + HZ[7], ZS[7] + HZ[7] + 14, G, 0.7, WALKC, M.Concrete)
	for z = ZS[1] + 16, ZS[7] - 10, 42 do
		Kit.palm(fProps, Vector3.new(XS[7] + HX[7] + 5, G, z), rng:NextInteger(20, 28))
	end
	for z = ZS[1] + 40, ZS[7] - 30, 84 do
		lamp(XS[7] + HX[7] + 2.2, z, -1, 0)
	end
	for x = XS[1] + 20, XS[7] - 20, 22 do
		table.insert(Data.Walk, { X = x, Z = ZS[7] + HZ[7] + 6, LX = 0, LZ = 1 })
	end

	Data.XS, Data.ZS, Data.HX, Data.HZ = XS, ZS, HX, HZ
	local v = ServerStorage:FindFirstChild("NewCityData") or Instance.new("StringValue")
	v.Name = "NewCityData"
	v.Value = HttpService:JSONEncode(Data)
	v.Parent = ServerStorage
	root.Parent = ServerStorage
	local parts = 0
	for i, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			parts += 1
		end
		if i % 30000 == 0 then
			task.wait()
		end
	end
	local result = string.format("%d Gebaeude, %d Teile, Tueren %d, Parkplaetze %d, Gehwegpunkte %d", count, parts, #Data.Doors, #Data.Parks, #Data.Walk)
	ServerStorage:SetAttribute("CityStatus", "FERTIG " .. result)
	return result
end
