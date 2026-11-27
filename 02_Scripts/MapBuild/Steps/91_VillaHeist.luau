-- Schritt 91: Villa Del Mar als Raub-Ort (Logik: Server/Services/VillaHeistService). Laeuft nach 90_VillaParking
-- (der Schritt 90 baut die Villa jedes Mal frisch aus dem Store-Modell, daher sind diese Aenderungen wiederholbar).
-- * Haus dicht: duenne Glasflaechen fest, Innentueren offen, Haustuer (Doppeltuer) zu
-- * Einbruchstellen: zwei Glasfronten zur Poolterrasse (Destructible "VillaGlass"), Sprengpunkt an der Haustuer
-- * Torschloss zum Aufbrechen (Tor faehrt dann in die Mauer), unsichtbare Sperre ueber Mauer und Tor
-- * Tresore mit einzelner Beute, Alarmlampen, Warnschild, Zonen fuer HUD/Polizei/Login
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local Crime = require(game:GetService("ReplicatedStorage").MiamiShared.Config.Crime:Clone())
	local V = Crime.Villa
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.83
	local site = workspace.Map.Sites.Villa
	local estate = site.VillaBuilding
	local house = estate.Villa
	local geo = house:FindFirstChild("GEO HOMES AMAZING HOME") or house
	local report = {}
	for _, n in ipairs({ "VillaHeist", "VillaHouseZone", "VillaExit" }) do
		local old = site:FindFirstChild(n)
		if old then
			old:Destroy()
		end
	end
	local heist = Instance.new("Folder")
	heist.Name = "VillaHeist"
	heist.Parent = site

	local function interact(p, kind, text, object, hold, range)
		p:SetAttribute("InteractType", kind)
		p:SetAttribute("InteractText", text)
		p:SetAttribute("ObjectText", object)
		p:SetAttribute("HoldDuration", hold)
		p:SetAttribute("Range", range)
		CollectionService:AddTag(p, "Interactable")
	end
	local function glassy(p)
		return p:IsA("BasePart") and p.Name ~= "Leafs" and (p.Material == M.Glass or (p.Transparency > 0.2 and p.Transparency < 0.9))
	end

	-- Hausrahmen (das Store-Modell ist gedreht): Drehung der groessten Bodenplatte
	local floorPart
	for _, p in ipairs(geo:GetDescendants()) do
		if p:IsA("BasePart") and p.Size.Y < 2 and p.Position.Y < 4 and (not floorPart or p.Size.X * p.Size.Z > floorPart.Size.X * floorPart.Size.Z) then
			floorPart = p
		end
	end
	local _, rotY = floorPart.CFrame:ToOrientation()
	local hcf, hsize = house:GetBoundingBox()
	local HF = CFrame.new(hcf.Position) * CFrame.Angles(0, rotY, 0)
	local FLOOR = floorPart.Position.Y + floorPart.Size.Y / 2

	-- 1) Glas fest, Einbruch-Glasfronten -----------------------------------------------------------------------------
	local entries = {}
	for _, p in ipairs(geo:GetDescendants()) do
		if glassy(p) then
			local s = p.Size
			local thin = math.min(s.X, s.Y, s.Z)
			local big = s.X * s.Y * s.Z / thin
			if thin < 0.6 then
				-- urspruenglich begehbare Glasflaechen bis zum Boden = Terrassentueren -> Einbruchstellen
				local ey = math.abs(p.CFrame.XVector.Y) * s.X + math.abs(p.CFrame.YVector.Y) * s.Y + math.abs(p.CFrame.ZVector.Y) * s.Z
				if not p.CanCollide and big > 100 and p.Position.Y - ey / 2 < FLOOR + 1.5 then
					table.insert(entries, p)
				end
				p.CanCollide = true
			end
		end
	end
	for i, p in ipairs(entries) do
		local m = Instance.new("Model")
		m.Name = "VillaGlass" .. i
		m:SetAttribute("DKind", "VillaGlass")
		m:SetAttribute("MaxHealth", V.WindowHealth)
		p.Name = "Glass"
		p.Material = M.Glass
		p.Color = rgb(168, 206, 222)
		p.Transparency = 0.45
		p.Reflectance = 0.08
		p.CanQuery = true
		m.Parent = geo
		p.Parent = m
		CollectionService:AddTag(m, "Destructible")
	end
	table.insert(report, #entries .. " Glasfronten")

	-- 2) Tueren: Doppeltuer vorne bleibt zu, Innentueren stehen offen ---------------------------------------------------
	local doors, front = {}, {}
	for _, d in ipairs(geo:GetDescendants()) do
		if d:IsA("Model") and d.Name == "Door" and d.Parent.Name ~= "Door" then
			table.insert(doors, d)
		end
	end
	-- Haustuer = die zwei nebeneinanderliegenden Fluegel hinter dem Vordach (Eingang zur Zufahrt)
	local PORCH = Vector3.new(-935, FLOOR + 5, -693)
	local bestD
	for _, a in ipairs(doors) do
		for _, b in ipairs(doors) do
			local pa, pb = a:GetPivot().Position, b:GetPivot().Position
			if a ~= b and (pa - pb).Magnitude < 6 then
				local dd = ((pa + pb) / 2 - PORCH).Magnitude
				if not bestD or dd < bestD then
					front, bestD = { a, b }, dd
				end
			end
		end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local opened = 0
	for _, d in ipairs(doors) do
		if d ~= front[1] and d ~= front[2] then
			local c = d:GetPivot()
			local _, size = d:GetBoundingBox()
			local best, bestN
			params.FilterDescendantsInstances = { d }
			for _, edge in ipairs({ size.Z / 2 - 0.1, -(size.Z / 2 - 0.1) }) do
				for _, deg in ipairs({ 88, -88 }) do
					local hinge = c * CFrame.new(0, 0, edge)
					local t = hinge * CFrame.Angles(0, math.rad(deg), 0) * hinge:ToObjectSpace(c)
					local n = #workspace:GetPartBoundsInBox(t, size * Vector3.new(0.6, 0.7, 0.85), params)
					if not bestN or n < bestN then
						best, bestN = t, n
					end
				end
			end
			d:PivotTo(best)
			opened += 1
		end
	end
	table.insert(report, opened .. " Innentueren offen")

	-- Hauszone (gedrehter Kasten ums Haus) und Sprengpunkt an der Haustuer
	local hz = Instance.new("Part")
	hz.Name = "VillaHouseZone"
	hz.Anchored, hz.CanCollide, hz.CanQuery, hz.CanTouch, hz.Transparency = true, false, false, false, 1
	local lmin, lmax = Vector3.one * 1e9, -Vector3.one * 1e9
	for _, p in ipairs(geo:GetDescendants()) do
		if p:IsA("BasePart") and p.Position.Y < FLOOR + 30 then
			local l = HF:PointToObjectSpace(p.Position)
			lmin, lmax = lmin:Min(l), lmax:Max(l)
		end
	end
	hz.Size = Vector3.new(lmax.X - lmin.X, 30, lmax.Z - lmin.Z)
	hz.CFrame = HF * CFrame.new((lmin.X + lmax.X) / 2, 0, (lmin.Z + lmax.Z) / 2) + Vector3.new(0, FLOOR + 15 - HF.Y, 0)
	hz.Parent = site

	local mid = (front[1]:GetPivot().Position + front[2]:GetPivot().Position) / 2
	local normal = front[1]:GetPivot().XVector * Vector3.new(1, 0, 1)
	normal = normal.Unit
	if normal:Dot(mid - hz.Position) < 0 then
		normal = -normal
	end
	for _, d in ipairs(front) do
		CollectionService:AddTag(d, "VillaFrontDoor")
	end
	local plantPos = Vector3.new(mid.X, FLOOR + 3.4, mid.Z) + normal * 0.9
	local plant = Kit.part(heist, "VillaDoorPlant", Vector3.new(2, 2, 0.4), CFrame.lookAlong(plantPos, -normal), rgb(0, 0, 0), M.SmoothPlastic, DECOR)
	plant.Transparency = 1
	interact(plant, "VillaBomb", "Sprengsatz anbringen", "Haustuer Villa Del Mar", V.PlantHold, 8)

	-- 3) Tor: Schloss am Tor (faehrt mit), Torweg, Sperre ueber Mauer und Tor -----------------------------------------
	local gate = estate.VillaGate
	local gc = gate:GetBoundingBox()
	gate:SetAttribute("SlideZ", -24) -- faehrt in die suedliche Mauer
	local lock = Kit.part(gate, "VillaGateLock", Vector3.new(0.6, 1.4, 1.1), CFrame.new(gc.Position.X + 0.55, G + 4.6, gc.Position.Z + 2), rgb(36, 36, 40), M.Metal)
	Kit.part(gate, "LockPlate", Vector3.new(0.1, 0.5, 0.5), lock.CFrame * CFrame.new(0.33, 0.2, 0), rgb(206, 170, 90), M.Metal, DECOR)
	interact(lock, "VillaGate", "Tor aufbrechen", "Villa Del Mar - nur nachts", V.GateHold, 9)
	local W0, W1, V0, V1 = -1055, -805, -815, -585
	local GZ, GW = -648, 13
	local TOP = G + 24
	local function barrier(x0, x1, y0, z0, z1)
		local b = Kit.part(heist, "VillaBarrier", Vector3.new(x1 - x0, TOP - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + TOP) / 2, (z0 + z1) / 2), rgb(0, 0, 0), M.SmoothPlastic)
		b.Transparency, b.CanQuery, b.CastShadow = 1, false, false
	end
	barrier(W0 - 0.8, W1 + 0.8, G + 7.4, V0 - 0.8, V0)
	barrier(W0 - 0.8, W1 + 0.8, G + 7.4, V1, V1 + 0.8)
	barrier(W0 - 0.8, W0, G + 7.4, V0, V1)
	barrier(W1, W1 + 0.8, G + 7.4, V0, GZ - GW)
	barrier(W1, W1 + 0.8, G + 7.4, GZ + GW, V1)
	barrier(W1 - 0.2, W1 + 1, G + 9.3, GZ - GW, GZ + GW)
	local exit = Kit.part(site, "VillaExit", Vector3.new(2, 1, 2), CFrame.lookAlong(Vector3.new(-792, 1.2, GZ), Vector3.xAxis), rgb(0, 0, 0), M.SmoothPlastic, DECOR)
	exit.Transparency = 1
	-- Warnschild am noerdlichen Torpfeiler
	local sign = Kit.part(heist, "VillaWarnSign", Vector3.new(0.2, 2.4, 3.4), CFrame.new(W1 + 2.8, G + 6.2, GZ + GW), rgb(20, 22, 28), M.SmoothPlastic, DECOR)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Right
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.4
	sg.Parent = sign
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(0.9, 0.84)
	tl.Position = UDim2.fromScale(0.05, 0.08)
	tl.Font = Enum.Font.GothamBold
	tl.TextScaled = true
	tl.TextColor3 = rgb(236, 236, 236)
	tl.Text = string.format("PRIVATGRUNDSTUECK\nAlarmanlage aktiv %d-%d Uhr", V.ArmedFrom, V.ArmedTo)
	tl.Parent = sg

	-- Zone fuer Raub-HUD (Tag erst hier, damit kein System vorher darauf reagiert)
	local zone = site.VillaZone
	CollectionService:AddTag(zone, "HeistZone")

	-- 4) Alarmlampen: Haustuer, Glasfronten, Torpfeiler ----------------------------------------------------------------
	local function lamp(pos)
		local l = Kit.part(heist, "VillaAlarmLight", Vector3.new(0.7, 0.7, 0.7), CFrame.new(pos), rgb(110, 20, 24), M.SmoothPlastic, DECOR)
		l.Shape = Enum.PartType.Ball
		l:SetAttribute("HeistId", "Villa")
		local pl = Instance.new("PointLight")
		pl.Color, pl.Range, pl.Brightness, pl.Enabled = rgb(255, 40, 40), 18, 2.5, false
		pl.Parent = l
		CollectionService:AddTag(l, "HeistAlarmLight")
	end
	local side = normal:Cross(Vector3.yAxis)
	lamp(plantPos + normal * 0.4 + Vector3.new(0, 5.2, 0) + side * 4)
	lamp(plantPos + normal * 0.4 + Vector3.new(0, 5.2, 0) - side * 4)
	for _, m in ipairs(geo:GetChildren()) do
		if m:GetAttribute("DKind") == "VillaGlass" then
			local g = m.Glass
			local s = g.Size
			local ax = (s.X <= s.Y and s.X <= s.Z) and g.CFrame.XVector or ((s.Y <= s.Z) and g.CFrame.YVector or g.CFrame.ZVector)
			if ax:Dot(g.Position - hz.Position) < 0 then
				ax = -ax
			end
			lamp(g.Position + ax * 0.8 + Vector3.new(0, 6.2, 0))
		end
	end
	lamp(Vector3.new(W1 - 2.6, G + 9.6, GZ - GW))
	lamp(Vector3.new(W1 - 2.6, G + 9.6, GZ + GW))

	-- 5) Tresore: an Waenden in verschiedenen Raeumen des Erdgeschosses --------------------------------------------------
	local STEEL, DARK, GOLD = rgb(104, 110, 120), rgb(44, 46, 52), rgb(206, 170, 90)
	local W, H, D, T = 3.8, 5, 3.2, 0.3
	local function buildSafe(cf, n)
		local safe = Instance.new("Model")
		safe.Name = "VillaSafe"
		local function P(parent, name, size, l, color, mat, o)
			return Kit.part(parent, name, size, cf * l, color, mat, o)
		end
		local y0 = -H / 2
		P(safe, "SafePlinth", Vector3.new(W + 0.3, 0.3, D + 0.3), CFrame.new(0, y0 - 0.15, 0), DARK, M.Metal)
		P(safe, "SafeBack", Vector3.new(W, H, T), CFrame.new(0, 0, D / 2 - T / 2), STEEL, M.DiamondPlate)
		P(safe, "SafeSide", Vector3.new(T, H, D), CFrame.new(-W / 2 + T / 2, 0, 0), STEEL, M.DiamondPlate)
		P(safe, "SafeSide", Vector3.new(T, H, D), CFrame.new(W / 2 - T / 2, 0, 0), STEEL, M.DiamondPlate)
		P(safe, "SafeTop", Vector3.new(W, T, D), CFrame.new(0, H / 2 - T / 2, 0), STEEL, M.DiamondPlate)
		P(safe, "SafeBottom", Vector3.new(W, T, D), CFrame.new(0, y0 + T / 2, 0), STEEL, M.DiamondPlate)
		P(safe, "SafeInner", Vector3.new(W - 2 * T - 0.02, H - 2 * T - 0.02, 0.05), CFrame.new(0, 0, D / 2 - T - 0.03), rgb(120, 24, 30), M.Fabric, DECOR)
		P(safe, "SafeShelf", Vector3.new(W - 2 * T, 0.14, D - T - 0.1), CFrame.new(0, 0.1, 0.05), DARK, M.Metal, DECOR)
		-- Tuer (Model mit Scharnier links): Platte, Zahlenschloss, Griff, Goldrand
		local door = Instance.new("Model")
		door.Name = "SafeDoor"
		door:SetAttribute("HalfWidth", W / 2)
		local fz = -D / 2 - 0.2
		P(door, "DoorSlab", Vector3.new(W, H, 0.4), CFrame.new(0, 0, fz), STEEL, M.Metal)
		P(door, "DoorTrim", Vector3.new(W - 0.5, H - 0.5, 0.06), CFrame.new(0, 0, fz - 0.22), GOLD, M.Metal, DECOR)
		P(door, "DoorFace", Vector3.new(W - 0.7, H - 0.7, 0.06), CFrame.new(0, 0, fz - 0.25), STEEL, M.Metal, DECOR)
		local dial = P(door, "SafeLock", Vector3.new(0.3, 1.2, 1.2), CFrame.new(0.55, 0.7, fz - 0.4) * CFrame.Angles(0, math.rad(90), 0), DARK, M.Metal, DECOR)
		dial.Shape = Enum.PartType.Cylinder
		local ring = P(door, "DialRing", Vector3.new(0.2, 1.45, 1.45), CFrame.new(0.55, 0.7, fz - 0.32) * CFrame.Angles(0, math.rad(90), 0), GOLD, M.Metal, DECOR)
		ring.Shape = Enum.PartType.Cylinder
		P(door, "Handle", Vector3.new(0.2, 1.4, 0.2), CFrame.new(0.55, -0.8, fz - 0.6) * CFrame.Angles(0, 0, math.rad(45)), rgb(200, 200, 206), M.Metal, DECOR)
		P(door, "Handle", Vector3.new(1.4, 0.2, 0.2), CFrame.new(0.55, -0.8, fz - 0.6) * CFrame.Angles(0, 0, math.rad(45)), rgb(200, 200, 206), M.Metal, DECOR)
		P(door, "HandleHub", Vector3.new(0.4, 0.4, 0.3), CFrame.new(0.55, -0.8, fz - 0.5), GOLD, M.Metal, DECOR)
		for _, hy in ipairs({ H / 2 - 0.9, -H / 2 + 0.9 }) do
			P(door, "Hinge", Vector3.new(0.3, 0.7, 0.3), CFrame.new(-W / 2 - 0.1, hy, fz), DARK, M.Metal, DECOR)
		end
		door.WorldPivot = cf * CFrame.new(0, 0, fz)
		door.Parent = safe
		interact(dial, "VillaSafe", "Tresor knacken", "Wandtresor", V.SafeHold, 8)
		-- Beute: unten zwei Geldbuendel, oben eine Schatulle mit Wertsachen
		local function loot(kind, l, size, color, text)
			local p = P(safe, kind == "Cash" and "CashStack" or "Valuables", size, l, color, kind == "Cash" and M.SmoothPlastic or M.Fabric, DECOR)
			p:SetAttribute("LootType", kind)
			interact(p, "VillaLoot", "Einpacken", text, V.LootHold, 7)
			CollectionService:AddTag(p, "VillaLoot")
			if kind == "Cash" then
				Kit.part(p, "Band", Vector3.new(0.22, size.Y + 0.02, size.Z + 0.02), cf * l, rgb(236, 226, 196), M.SmoothPlastic, DECOR)
			else
				Kit.part(p, "Lid", Vector3.new(size.X + 0.04, 0.08, size.Z + 0.04), cf * l * CFrame.new(0, size.Y / 2, 0), GOLD, M.Metal, DECOR)
			end
			return p
		end
		local cy = y0 + T + 0.3
		loot("Cash", CFrame.new(-0.75, cy, 0.2), Vector3.new(1.2, 0.6, 0.8), rgb(92, 150, 92), "Bargeld")
		loot("Cash", CFrame.new(0.75, cy, 0.2), Vector3.new(1.2, 0.6, 0.8), rgb(92, 150, 92), "Bargeld")
		loot("Valuable", CFrame.new(0, 0.1 + 0.07 + 0.35, 0.2), Vector3.new(1.4, 0.7, 0.9), rgb(110, 18, 30), "Wertsachen")
		safe:SetAttribute("Index", n)
		CollectionService:AddTag(safe, "VillaSafe")
		safe.Parent = heist
		return safe
	end

	local dirs = { HF.XVector, -HF.XVector, HF.ZVector, -HF.ZVector }
	-- Schlafzimmer, Wohnzimmer-Wand, Kueche, Garage, Flur (Draufsicht des Erdgeschosses)
	local candidates = { { -922, -737 }, { -990, -708 }, { -955, -737 }, { -952, -652 }, { -928, -716 }, { -966, -684 }, { -960, -705 } }
	local placed = {}
	local oparams = OverlapParams.new()
	oparams.FilterType = Enum.RaycastFilterType.Exclude
	oparams.FilterDescendantsInstances = { heist, site.VillaZone, hz }
	for _, xz in ipairs(candidates) do
		if #placed >= 4 then
			break
		end
		local o = Vector3.new(xz[1], FLOOR + 3, xz[2])
		local down = workspace:Raycast(o + Vector3.new(0, 2, 0), Vector3.new(0, -6, 0))
		if down and math.abs(down.Position.Y - FLOOR) < 0.6 then
			local hit, dir
			for _, d in ipairs(dirs) do
				local r = workspace:Raycast(o, d * 14)
				if r and r.Instance.CanCollide and r.Instance.Transparency < 0.3 and (not hit or (r.Position - o).Magnitude < (hit.Position - o).Magnitude) then
					hit, dir = r, d
				end
			end
			if hit then
				local c = hit.Position - dir * (D / 2 + 0.3)
				local cf = CFrame.lookAlong(Vector3.new(c.X, FLOOR + 0.3 + H / 2, c.Z), -dir)
				local far = true
				for _, q in ipairs(placed) do
					if (q - c).Magnitude < 10 then
						far = false
					end
				end
				local free = #workspace:GetPartBoundsInBox(cf * CFrame.new(0, 0, -1.2), Vector3.new(W + 0.4, H - 1, D + 2.4), oparams) == 0
				if far and free then
					buildSafe(cf, #placed + 1)
					table.insert(placed, c)
				end
			end
		end
	end
	table.insert(report, #placed .. " Tresore")
	return "Villa-Raub: " .. table.concat(report, ", ")
end
