-- Schritt 74: Vier unterschiedliche Hafenhallen statt vier gleicher, Hoefe und Tankstellenblock dichter bebaut,
-- deutlich weniger Strassenlaternen. Alte Teile wandern nach ServerStorage.Backup_Update6. Neubau: workspace.Map.Infill.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.8
	local map = workspace.Map
	local assets = ServerStorage.CityAssets
	local rng = Random.new(7400)

	local backup = ServerStorage:FindFirstChild("Backup_Update6") or Instance.new("Folder")
	backup.Name = "Backup_Update6"
	backup.Parent = ServerStorage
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
		inst.Parent = backup
	end

	local old = map:FindFirstChild("Infill")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Infill"
	root.Parent = map

	local function box(parent, name, x0, x1, y0, y1, z0, z1, color, mat, o)
		return Kit.part(parent, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, mat or M.SmoothPlastic, o)
	end
	-- Rolltore an der Hofseite (+Z)
	local function docks(m, x0, x1, z, n, frame, door)
		for i = 1, n do
			local x = x0 + (x1 - x0) * (i - 0.5) / n
			box(m, "DockFrame", x - 7, x + 7, G, G + 13, z, z + 0.3, frame, M.Metal, DECOR)
			box(m, "DockDoor", x - 6, x + 6, G, G + 12, z + 0.3, z + 0.45, door, M.DiamondPlate, DECOR)
			box(m, "DockBumper", x - 6.5, x + 6.5, G, G + 1, z + 0.45, z + 1, rgb(240, 190, 50), M.SmoothPlastic, DECOR)
		end
	end
	local function label(m, x, y, z, w, h, text, bg, fg)
		local p = Kit.part(m, "HallSign", Vector3.new(w, h, 0.25), CFrame.lookAlong(Vector3.new(x, y, z), Vector3.zAxis), bg, M.SmoothPlastic, DECOR)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 18
		g.MaxDistance = 260
		g.LightInfluence = 0.4
		g.Parent = p
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.94, 0.8)
		t.Position = UDim2.fromScale(0.03, 0.1)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.TextColor3 = fg
		t.Text = text
		t.Parent = g
	end

	-- Halle 1: helles Kuehlhaus mit Technik auf dem Dach und niedrigem Buerotrakt
	local function coldStore(m, x0, x1, z0, z1)
		local split = x1 - 52
		local white, blue = rgb(226, 232, 236), rgb(36, 104, 170)
		box(m, "Body", x0, split, G, 34, z0, z1, white, M.Metal)
		for x = x0 + 6, split - 4, 6 do
			box(m, "Panel", x - 0.12, x + 0.12, G, 34, z1, z1 + 0.1, rgb(190, 198, 204), M.SmoothPlastic, DECOR)
		end
		box(m, "Band", x0, split, 24, 27, z1, z1 + 0.2, blue, M.SmoothPlastic, DECOR)
		box(m, "Office", split, x1, G, 19, z0 + 18, z1, rgb(70, 82, 96), M.Concrete)
		for f = 0, 1 do
			box(m, "OfficeGlass", split + 3, x1 - 3, G + 2.5 + f * 8.6, G + 7.5 + f * 8.6, z1, z1 + 0.15, rgb(120, 180, 205), M.Glass, DECOR)
		end
		for i = 0, 3 do
			local x = x0 + 22 + i * ((split - x0 - 44) / 3)
			box(m, "RoofUnit", x - 8, x + 8, 34, 39, z0 + 18, z0 + 34, rgb(170, 176, 182), M.Metal)
		end
		docks(m, x0 + 4, split - 4, z1, 5, rgb(60, 70, 82), rgb(206, 214, 220))
		label(m, (x0 + split) / 2, 30.5, z1 + 0.35, 58, 5, "SEABREEZE COLD STORAGE", blue, Color3.new(1, 1, 1))
	end
	-- Halle 2: Backstein mit Sheddach
	local function sawtooth(m, x0, x1, z0, z1)
		local brick = rgb(140, 72, 56)
		box(m, "Body", x0, x1, G, 21, z0, z1, brick, M.Brick)
		box(m, "Plinth", x0 - 0.2, x1 + 0.2, G, G + 3, z0 - 0.2, z1 + 0.2, rgb(82, 80, 80), M.Concrete, DECOR)
		local n = 7
		local step = (x1 - x0) / n
		for i = 0, n - 1 do
			local cx = x0 + (i + 0.5) * step
			Kit.wedge(m, "ShedRoof", Vector3.new(z1 - z0, 11, step), CFrame.new(cx, 26.5, (z0 + z1) / 2) * CFrame.Angles(0, math.rad(90), 0), rgb(72, 78, 86), M.Metal)
		end
		docks(m, x0 + 34, x1 - 6, z1, 7, rgb(50, 50, 54), rgb(36, 96, 84))
		box(m, "SmallDoor", x0 + 10, x0 + 16, G, G + 8, z1, z1 + 0.2, rgb(38, 42, 48), M.Metal, DECOR)
		label(m, (x0 + x1) / 2, 18, z1 + 0.25, 62, 4.6, "ATLANTIC FREIGHT WORKS", rgb(24, 28, 34), rgb(255, 214, 120))
	end
	-- Halle 3: kurze Halle mit Silobatterie
	local function silo(m, x0, x1, z0, z1)
		local split = x0 + (x1 - x0) * 0.62
		box(m, "Body", x0, split, G, 25, z0, z1, rgb(196, 184, 160), M.Concrete)
		box(m, "RoofEdge", x0 - 0.4, split + 0.4, 25, 26.4, z0 - 0.4, z1 + 0.4, rgb(110, 100, 86), M.Metal)
		docks(m, x0 + 4, split - 4, z1, 4, rgb(96, 88, 74), rgb(190, 96, 44))
		label(m, (x0 + split) / 2, 21, z1 + 0.25, 48, 4.4, "GULF GRAIN & CARGO", rgb(190, 96, 44), Color3.new(1, 1, 1))
		local d = 25
		for ix = 0, 1 do
			for iz = 0, 2 do
				local x, z = split + 15 + ix * (d + 2), z0 + 14 + iz * (d + 2)
				if x + d / 2 <= x1 + 6 then
					local h = 40 + (ix + iz) % 3 * 5
					local c = Kit.part(m, "Silo", Vector3.new(h, d, d), CFrame.new(x, G + h / 2, z) * CFrame.Angles(0, 0, math.rad(90)), rgb(206, 208, 206), M.Metal)
					c.Shape = Enum.PartType.Cylinder
					local cap = Kit.part(m, "SiloCap", Vector3.new(1.4, d + 1, d + 1), CFrame.new(x, G + h, z) * CFrame.Angles(0, 0, math.rad(90)), rgb(120, 124, 128), M.Metal, DECOR)
					cap.Shape = Enum.PartType.Cylinder
				end
			end
		end
	end
	-- Halle 4: zwei versetzte Stahlhallen mit Satteldach
	local function gabled(m, x0, x1, z0, z1)
		local mid = x0 + (x1 - x0) * 0.56
		local function bay(a, b, h, color, door, n, text)
			box(m, "Body", a, b, G, h, z0, z1, color, M.DiamondPlate)
			local rise = 9
			local cx, w = (a + b) / 2, (b - a) / 2
			Kit.wedge(m, "GableRoof", Vector3.new(z1 - z0 + 1.5, rise, w), CFrame.new(cx - w / 2, h + rise / 2, (z0 + z1) / 2) * CFrame.Angles(0, math.rad(-90), 0), rgb(44, 52, 60), M.Metal)
			Kit.wedge(m, "GableRoof", Vector3.new(z1 - z0 + 1.5, rise, w), CFrame.new(cx + w / 2, h + rise / 2, (z0 + z1) / 2) * CFrame.Angles(0, math.rad(90), 0), rgb(44, 52, 60), M.Metal)
			docks(m, a + 4, b - 4, z1, n, rgb(34, 40, 46), door)
			label(m, cx, h - 2.8, z1 + 0.25, math.min(50, (b - a) * 0.6), 3.8, text, rgb(20, 24, 30), Color3.new(1, 1, 1))
		end
		bay(x0, mid, 25, rgb(48, 126, 132), rgb(226, 230, 232), 4, "KEY MARINE SUPPLY")
		bay(mid, x1, 18, rgb(214, 150, 58), rgb(58, 64, 72), 3, "PIER 4 TOOLS")
	end

	local kinds = {
		{ "Warehouse_256", coldStore },
		{ "Warehouse_258", sawtooth },
		{ "Warehouse_260", silo },
		{ "Warehouse_262", gabled },
	}
	for _, k in ipairs(kinds) do
		local w = map.Buildings:FindFirstChild(k[1]) or backup:FindFirstChild(k[1]) -- wiederholbar: Masse aus dem Backup
		if w then
			local c, s = w:GetBoundingBox()
			local m = Instance.new("Model")
			m.Name = "Port_" .. k[1]
			m:SetAttribute("X0", c.X - s.X / 2)
			m:SetAttribute("X1", c.X + s.X / 2)
			m:SetAttribute("Z0", c.Z - s.Z / 2)
			m:SetAttribute("Z1", c.Z + s.Z / 2 - 0.6)
			if w.Parent ~= backup then
				stash(w)
			end
			m.Parent = root
		end
		local m = root:FindFirstChild("Port_" .. k[1])
		if m then
			k[2](m, m:GetAttribute("X0"), m:GetAttribute("X1"), m:GetAttribute("Z0"), m:GetAttribute("Z1"))
		end
		task.wait()
	end

	-- Freie-Flaeche-Pruefung: nur stehende Objekte zaehlen, nicht Boden
	local params = OverlapParams.new()
	params.RespectCanCollide = false
	local markers = {}
	for _, tag in ipairs({ "Interactable", "VehicleParkSpot", "WorkVehiclePad", "TruckDrop", "ConstructionPoint", "ParkedCar", "GarageEntrance", "LottStation", "FuelPump", "CarWash", "ShopEntrance", "FireSpot_Dumpster", "FireSpot_Building", "FireSpot_Rescue", "FireSpot_Vehicle" }) do
		for _, x in ipairs(CollectionService:GetTagged(tag)) do
			if x:IsDescendantOf(map) then
				local p = x:IsA("BasePart") and x.Position or (x:IsA("Model") and x:GetPivot().Position)
				if p and p.Y < 300 and p.Z > 560 then
					table.insert(markers, p)
				end
			end
		end
	end
	local function free(x0, x1, z0, z1)
		for _, p in ipairs(markers) do
			if p.X > x0 - 3 and p.X < x1 + 3 and p.Z > z0 - 3 and p.Z < z1 + 3 then
				return false
			end
		end
		local hits = workspace:GetPartBoundsInBox(CFrame.new((x0 + x1) / 2, 7, (z0 + z1) / 2), Vector3.new(x1 - x0, 11, z1 - z0), params)
		for _, h in ipairs(hits) do
			-- Infill wird beim erneuten Lauf neu aufgebaut; kleine Strassenmoebel duerfen nicht blockieren
			if h.Size.Y > 1.5 and h.Name ~= "SecurityFence" and h.Size.Magnitude > 6 then
				_G.InfillBlocked = (_G.InfillBlocked or "") .. " " .. h.Parent.Name .. "/" .. h.Name
				return false
			end
		end
		return true
	end

	-- Container in die Hoefe
	local templates = assets.Containers:GetChildren()
	local last
	local placed = 0
	local function container(x, y, z)
		local t
		repeat
			t = templates[rng:NextInteger(1, #templates)]
		until t ~= last or #templates < 2
		last = t
		local n = t:Clone()
		n.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, math.pi / 2, 0)
		n.CanCollide = true
		n.Parent = root
		placed += 1
	end
	local XS = { -1080, -780, -480, -200, 140 }
	local HX = { 15, 15, 15, 15, 24 }
	for c = 1, 4 do
		local x0, x1 = XS[c] + HX[c] + 16, XS[c + 1] - HX[c + 1] - 16
		for x = x0, x1 - 56, 66 do
			for _, z in ipairs({ 748, 786 }) do
				if free(x, x + 54, z, z + 33) then
					for i = 0, 1 do
						for j = 0, 2 do
							for t = 1, rng:NextInteger(1, 3) do
								container(x + (i + 0.5) * 27, G + 5.05 + (t - 1) * 10, z + (j + 0.5) * 11)
							end
						end
					end
				end
			end
			task.wait()
		end
	end

	-- Tankstellenblock: Randbebauung mit verschiedenen Gebaeuden, Zufahrt bleibt frei
	local B = assets.Buildings
	local built, lastName = 0, nil
	local function building(names, x, z, yaw)
		for _ = 1, #names do
			local name = table.remove(names, 1)
			table.insert(names, name)
			local t = B:FindFirstChild(name)
			if t and name ~= lastName then
				local w, d = t:GetAttribute("W"), t:GetAttribute("D")
				if yaw % 180 ~= 0 then
					w, d = d, w
				end
				if free(x - w / 2, x + w / 2, z - d / 2, z + d / 2) then
					local n = t:Clone()
					n.Name = "Infill_" .. name
					n:PivotTo(CFrame.new(x, G, z) * CFrame.Angles(0, math.rad(yaw), 0))
					n.Parent = root
					table.insert(markers, Vector3.new(x, 1, z))
					lastName = name
					built += 1
					return w
				end
			end
		end
	end
	-- feste Zuordnung: niedrige, fertige Gebaeude, keine zwei gleichen nebeneinander
	for _, e in ipairs({ { "Row_3", 526 }, { "NYCorner", 590 }, { "Own_9", 668 }, { "Row_3", 736 } }) do
		building({ e[1] }, e[2], 613, 180)
		lastName = nil
	end
	for _, e in ipairs({ { "Row_3", 577 }, { "NYCorner", 668 }, { "Own_3", 722 } }) do
		building({ e[1] }, e[2], 787, 0)
		lastName = nil
	end
	task.wait()

	-- Laternen: nur noch eine je ca. 95 Studs, Kreuzungen zuerst
	local XN, ZN = { -1080, -780, -480, -200, 140, 460, 780, 1440, 1700, 1960 }, { -840, -560, -360, -280, -180, 0, 180, 280, 360, 560, 840 }
	local function toCross(p)
		local dx, dz = math.huge, math.huge
		for _, x in ipairs(XN) do
			dx = math.min(dx, math.abs(p.X - x))
		end
		for _, z in ipairs(ZN) do
			dz = math.min(dz, math.abs(p.Z - z))
		end
		return dx + dz
	end
	local lamps = {}
	for _, f in ipairs({ map.StreetProps, map:FindFirstChild("SouthBeach"), map:FindFirstChild("Neighborhood") }) do
		if f then
			for _, c in ipairs(f:GetChildren()) do
				if c.Name == "StreetLight" and c:IsA("Model") then
					table.insert(lamps, { c, c:GetPivot().Position })
				end
			end
		end
	end
	table.sort(lamps, function(a, b)
		return toCross(a[2]) < toCross(b[2])
	end)
	local kept, removed = {}, 0
	local holder = backup:FindFirstChild("Lamps") or Instance.new("Folder")
	holder.Name = "Lamps"
	holder.Parent = backup
	for i, e in ipairs(lamps) do
		local near = false
		for _, k in ipairs(kept) do
			if (k - e[2]).Magnitude < 95 then
				near = true
				break
			end
		end
		if near then
			for _, d in ipairs({ e[1], unpack(e[1]:GetDescendants()) }) do
				local tags = CollectionService:GetTags(d)
				if #tags > 0 then
					d:SetAttribute("OrigTags", table.concat(tags, ","))
					for _, t in ipairs(tags) do
						CollectionService:RemoveTag(d, t)
					end
				end
			end
			e[1].Parent = holder
			removed += 1
		else
			table.insert(kept, e[2])
		end
		if i % 60 == 0 then
			task.wait()
		end
	end
	return string.format("Hallen 4 neu, %d Container, %d Gebaeude am Tankstellenblock, Laternen: %d bleiben, %d entfernt", placed, built, #kept, removed)
end
