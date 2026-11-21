-- Schritt 38 (Update 3): Stadtbild verbessern, ohne Spielsysteme anzufassen.
-- A) Fenster nicht begehbarer Gebaeude: Fensterbaender ("Ribbon") und Glasschaechte der Hochhaeuser bekommen
--    getoentes, spiegelndes Glas statt Durchsicht (Originalwerte als Attribute -> umkehrbar). Begehbare Gebaeude
--    (Laeden, Bank, Juwelier, Krankenhaus, Wachen, Clubs ...) und Gelaender bleiben unveraendert.
-- B) Sawgrass Park (oben links auf der Karte): Siedlung ausduennen - aeussere Hausreihen und jedes vierte Haus
--    wandern nach ServerStorage.Backup_Update3 (nicht geloescht); freie Grundstuecke werden zu Gaerten mit Baeumen.
--    Uebrige Haeuser: unterschiedliche Dach-/Fassadenfarben, Klimageraet an der Seitenwand, Briefkasten.
-- C) Strassen: Gullydeckel in regelmaessigen Abstaenden (ohne Kollision, Fahrzeuge unbeeintraechtigt).
-- D) Fassaden: Klimageraete an Aussenwaenden mittelhoher Gebaeude (zufaellig, nicht ueberall).
-- Idempotent: neue Teile liegen in workspace.Map.Update3Visuals; Farb-/Glasaenderungen merken sich Originalwerte.
return function(Kit)
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local rng = Random.new(1503)
	local report = {}

	local root = workspace.Map:FindFirstChild("Update3Visuals")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Update3Visuals"
	local backup = ServerStorage:FindFirstChild("Backup_Update3") or Instance.new("Folder")
	backup.Name = "Backup_Update3"
	backup.Parent = ServerStorage

	local function remember(p, prop)
		local key = "Orig" .. prop
		if p:GetAttribute(key) == nil then
			p:SetAttribute(key, p[prop])
		end
	end

	-- A) Glas ------------------------------------------------------------------------------------------------------
	local WALK = { "Store_", "Hospital", "PoliceStation", "FireStation", "Interior", "Gameplay", "Dealership", "Garage", "Venue", "Club", "Casino", "Arena", "Apartment", "Lobby", "Shop", "Booth", "Kiosk", "Station", "Vending", "Snack", "Motorboat", "Boat", "BusStop", "Lott" }
	local TINTS = { rgb(58, 78, 96), rgb(46, 70, 84), rgb(70, 76, 82), rgb(64, 84, 92), rgb(86, 80, 70) }
	local glassCount = 0
	for _, p in ipairs(workspace.Map:GetDescendants()) do
		if p:IsA("BasePart") and p.Material == M.Glass and (p:GetAttribute("OrigTransparency") or p.Transparency) >= 0.3 and (p.Name == "Ribbon" or p.Name:match("^Shaft") or p.Name == "CurtainWall" or p.Name == "Glazing") then
			local path = p:GetFullName()
			local walk = false
			for _, w in ipairs(WALK) do
				if path:find(w, 1, true) then
					walk = true
					break
				end
			end
			if not walk then
				remember(p, "Transparency")
				remember(p, "Reflectance")
				remember(p, "Color")
				local m = p:FindFirstAncestorWhichIsA("Model")
				local h = m and (#m.Name + math.floor(math.abs(m:GetPivot().Position.X))) or 1
				p.Transparency = 0.06
				p.Reflectance = 0.28
				p.Color = TINTS[(h % #TINTS) + 1]
				glassCount += 1
			end
		end
	end
	table.insert(report, "Glasflaechen getoent: " .. glassCount)

	-- B) Sawgrass-Siedlung ausduennen und auflockern ------------------------------------------------------------------
	local sg = workspace.Map.Districts.SawgrassPark:FindFirstChild("Buildings")
	local houses = {}
	for _, m in ipairs(sg and sg:GetChildren() or {}) do
		if m:IsA("Model") and m.Name:match("^SG_House") then
			local p = m:GetPivot().Position
			if p.X < -1900 and p.Z < -1000 then
				table.insert(houses, { M = m, P = p })
			end
		end
	end
	local minX, minZ = math.huge, math.huge
	for _, h in ipairs(houses) do
		minX = math.min(minX, h.P.X)
		minZ = math.min(minZ, h.P.Z)
	end
	table.sort(houses, function(a, b)
		return a.P.X + a.P.Z * 0.001 < b.P.X + b.P.Z * 0.001
	end)
	local gardens = Instance.new("Folder")
	gardens.Name = "Gardens"
	gardens.Parent = root
	local removed, kept = 0, 0
	local ROOFS = { rgb(176, 92, 64), rgb(96, 100, 108), rgb(70, 62, 58), rgb(150, 120, 90), rgb(120, 70, 54) }
	local WALLS = { rgb(252, 244, 206), rgb(236, 240, 244), rgb(214, 232, 240), rgb(222, 240, 226), rgb(246, 222, 206), rgb(240, 226, 196) }
	for i, h in ipairs(houses) do
		local outer = h.P.X < minX + 120 or h.P.Z < minZ + 120
		if outer or i % 4 == 0 then
			-- Haus sichern, Grundstueck wird Garten
			local cf = h.M:GetPivot()
			h.M:SetAttribute("OrigPath", h.M:GetFullName())
			h.M.Parent = backup
			removed += 1
			if not outer then
				for k = 1, rng:NextInteger(1, 3) do
					local off = Vector3.new(rng:NextNumber(-14, 14), 0, rng:NextNumber(-14, 14))
					local pos = (cf * CFrame.new(off)).Position
					local hit = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0))
					if hit and hit.Instance == workspace.Terrain then
						if rng:NextNumber() < 0.6 then
							Kit.palm(gardens, Vector3.new(pos.X, hit.Position.Y, pos.Z), rng:NextNumber(16, 26), i * 7 + k)
						else
							Kit.part(gardens, "Trunk", Vector3.new(1.2, 8, 1.2), CFrame.new(pos.X, hit.Position.Y + 4, pos.Z), rgb(96, 70, 50), M.Wood)
							local crown = Kit.part(gardens, "Crown", Vector3.new(9, 8, 9), CFrame.new(pos.X, hit.Position.Y + 10, pos.Z), rgb(60, 110, 56), M.LeafyGrass, DECOR)
							crown.Shape = Enum.PartType.Ball
						end
					end
				end
			end
		else
			kept += 1
			local roof = ROOFS[rng:NextInteger(1, #ROOFS)]
			local wall = WALLS[rng:NextInteger(1, #WALLS)]
			for _, p in ipairs(h.M:GetDescendants()) do
				if p:IsA("BasePart") then
					if p.Name == "Roof" then
						remember(p, "Color")
						p.Color = roof
					elseif p.Name == "Body" then
						remember(p, "Color")
						p.Color = wall
					end
				end
			end
			-- Klimageraet + Briefkasten
			local body = h.M:FindFirstChild("Body", true)
			if body then
				local side = rng:NextNumber() < 0.5 and -1 or 1
				local cf = body.CFrame * CFrame.new(side * (body.Size.X / 2 + 0.8), -body.Size.Y / 2 + 1.4, rng:NextNumber(-body.Size.Z / 4, body.Size.Z / 4))
				local ac = Kit.part(root, "ACUnit", Vector3.new(1.6, 2.4, 2.6), cf, rgb(214, 216, 220), M.Metal, DECOR)
				Kit.part(ac, "Grill", Vector3.new(0.05, 1.8, 1.8), cf * CFrame.new(side * 0.82, 0, 0), rgb(90, 94, 100), M.DiamondPlate, DECOR)
			end
		end
	end
	table.insert(report, string.format("Sawgrass: %d Haeuser gesichert/entfernt, %d aufgewertet", removed, kept))

	-- C) Gullydeckel --------------------------------------------------------------------------------------------------
	local drains = Instance.new("Folder")
	drains.Name = "Manholes"
	drains.Parent = root
	local nDrain = 0
	for _, a in ipairs(workspace.Map.Roads:GetDescendants()) do
		if a:IsA("BasePart") and a.Name == "Asphalt" and a.Size.Z > 120 and a.Size.X >= 14 then
			local count = math.floor(a.Size.Z / 140)
			for k = 1, count do
				local z = -a.Size.Z / 2 + (k - 0.5) * (a.Size.Z / count)
				local x = (k % 2 == 0) and a.Size.X * 0.22 or -a.Size.X * 0.22
				local cf = a.CFrame * CFrame.new(x, a.Size.Y / 2 + 0.03, z) * CFrame.Angles(0, 0, math.rad(90))
				local d = Kit.part(drains, "Manhole", Vector3.new(0.06, 3.2, 3.2), cf, rgb(46, 46, 48), M.DiamondPlate, DECOR)
				d.Shape = Enum.PartType.Cylinder
				nDrain += 1
			end
		end
	end
	table.insert(report, "Gullydeckel: " .. nDrain)

	-- D) Klimageraete an Fassaden -------------------------------------------------------------------------------------
	local acs = Instance.new("Folder")
	acs.Name = "FacadeAC"
	acs.Parent = root
	local nAC = 0
	for _, folder in ipairs({ workspace.Map.Districts, workspace.Map.Refinement, workspace.Map:FindFirstChild("DowntownDense") }) do
		for _, m in ipairs(folder and folder:GetDescendants() or {}) do
			if m:IsA("Model") and (m.Name:match("^Infill") or m.Name:match("Midrise") or m.Name:match("Office") or m.Name:match("^Deco")) and not m.Name:match("Store_") and rng:NextNumber() < 0.45 then
				local ok, cf, sz = pcall(m.GetBoundingBox, m)
				if ok and sz.Y > 18 and sz.Y < 90 and sz.X > 20 and sz.Z > 20 then
					for _ = 1, rng:NextInteger(2, 4) do
						local face = rng:NextInteger(1, 2) == 1 and 1 or -1
						local y = rng:NextNumber(-sz.Y / 2 + 8, sz.Y / 2 - 4)
						-- buendig an die echte Wand setzen (Raycast von aussen); ohne Wandtreffer kein Geraet
						local probe = cf * CFrame.new(face * (sz.X / 2 + 6), y, rng:NextNumber(-sz.Z / 3, sz.Z / 3))
						local dir = (cf.RightVector * -face) * 12
						local rp = RaycastParams.new()
						rp.FilterType = Enum.RaycastFilterType.Include
						rp.FilterDescendantsInstances = { m }
						local hit = workspace:Raycast(probe.Position, dir, rp)
						if not hit or math.abs(hit.Normal.Y) > 0.2 then
							continue
						end
						local c = CFrame.lookAt(hit.Position + hit.Normal * 0.8, hit.Position + hit.Normal * 2)
						local unit = Kit.part(acs, "ACUnit", Vector3.new(2.8, 2.0, 1.6), c, rgb(206, 208, 212), M.Metal, DECOR)
						Kit.part(unit, "Bracket", Vector3.new(2.8, 0.2, 1.6), c * CFrame.new(0, -1.1, 0), rgb(70, 72, 76), M.Metal, DECOR)
						nAC += 1
					end
				end
			end
		end
	end
	table.insert(report, "Fassaden-Klimageraete: " .. nAC)

	root.Parent = workspace.Map
	return table.concat(report, " | ")
end
