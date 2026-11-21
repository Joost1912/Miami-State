-- Schritt 39 (Update 3): Map verkleinern.
-- Sawgrass Park ist ueberdimensioniert (mehr als die Haelfte des Festlands, ohne Spielfunktionen am Rand).
-- * West: alles westlich der Cypress Ave (X < -3640) - Glades Rd, die westlichsten Strassenabschnitte, Haeuser, Deko.
-- * Nord: westlich des Highways (X < -720) alles noerdlich der Mango Ln (Z < -2085) - Seagrape Ln, oberste Hausreihen,
--   leere Flaechen von Coconut Heights. Der Highway (H1) fuehrt danach wie ein Damm uebers Wasser.
-- Die Objekte wandern nach ServerStorage.Backup_MapCompact (Attribut OrigPath) - nichts wird geloescht.
-- Das Gelaende dort wird Meer mit flachem Sandstrand; an der neuen Kueste steht eine niedrige Ufermauer mit Gelaender
-- (Fahrzeuge fahren nicht ins Wasser) und Palmen. Jobs (Werkstatt, Baufirma), Autohaeuser, Laeden, Stationen bleiben.
-- Idempotent: workspace.Map.Coast39 wird neu gebaut; bereits gesicherte Objekte werden nicht erneut angefasst.
return function(Kit)
	local ServerStorage = game:GetService("ServerStorage")
	local Terrain = workspace.Terrain
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }

	local WEST_X = -3640 -- Kuestenlinie West (Oberkante Strand)
	local NORTH_Z = -2085 -- Kuestenlinie Nord
	local NORTH_X1 = -720 -- Nord-Schnitt bis kurz vor den Highway (leeres Gelaende in Sawgrass + Coconut Heights)
	local SOUTH_Z = 2320 -- Suedende von Sawgrass
	local WATER_Y = -8 -- Wasserspiegel wie in der Bucht

	local function inCut(x, z)
		return x < WEST_X or (x < NORTH_X1 and z < NORTH_Z)
	end

	local backup = ServerStorage:FindFirstChild("Backup_MapCompact") or Instance.new("Folder")
	backup.Name = "Backup_MapCompact"
	backup.Parent = ServerStorage

	local KEEP = { BoundaryWall = true, Coast39 = true, SpawnPoints = true, PoliceStation = true, FireStation = true, Hospital = true }
	local moved, spanning = 0, {}
	local function stash(inst)
		inst:SetAttribute("OrigPath", inst:GetFullName())
		inst.Parent = backup
		moved += 1
	end
	local function process(container)
		for _, c in ipairs(container:GetChildren()) do
			if KEEP[c.Name] then
				continue
			end
			if c:IsA("Folder") then
				process(c)
			elseif c:IsA("Model") then
				local ok, cf, sz = pcall(c.GetBoundingBox, c)
				if ok then
					if math.max(sz.X, sz.Z) > 700 then
						process(c) -- grosses Sammelmodell: einzeln entscheiden
					elseif inCut(cf.Position.X, cf.Position.Z) then
						stash(c)
					end
				end
			elseif c:IsA("BasePart") then
				if inCut(c.Position.X, c.Position.Z) then
					if math.max(c.Size.X, c.Size.Z) > 700 then
						table.insert(spanning, c:GetFullName())
					else
						stash(c)
					end
				end
			end
		end
	end
	process(workspace.Map)

	-- Gelaende: Meer + Strand ---------------------------------------------------------------------------------------
	local function fill(x0, x1, y0, y1, z0, z1, mat)
		local size = Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0))
		if size.X < 1 or size.Y < 1 or size.Z < 1 then
			return
		end
		-- in Abschnitten (Studio bleibt reaktionsfaehig)
		local za, zb = math.min(z0, z1), math.max(z0, z1)
		local z = za
		while z < zb do
			local z2 = math.min(zb, z + 800)
			Terrain:FillBlock(CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z + z2) / 2), Vector3.new(size.X, size.Y, z2 - z), mat)
			z = z2
			task.wait()
		end
	end
	local X_FAR, Z_FAR, Z_END = -4900, -3400, 3100
	-- West: alles oberhalb weg, dann Wasser
	fill(X_FAR, WEST_X - 60, -36, 80, Z_FAR, Z_END, M.Air) -- Wasser fuellt nur leere Voxel: erst ausraeumen
	fill(X_FAR, WEST_X - 60, -48, -36, Z_FAR, Z_END, M.Sand) -- Meeresgrund
	fill(X_FAR, WEST_X - 60, -36, WATER_Y, Z_FAR, Z_END, M.Water)
	-- Nord
	fill(WEST_X - 60, NORTH_X1 - 20, -36, 80, Z_FAR, NORTH_Z - 60, M.Air)
	fill(WEST_X - 60, NORTH_X1 - 20, -48, -36, Z_FAR, NORTH_Z - 60, M.Sand)
	fill(WEST_X - 60, NORTH_X1 - 20, -36, WATER_Y, Z_FAR, NORTH_Z - 60, M.Water)
	task.wait()
	-- Strand: 60 Studs breiter Streifen, faellt von Gelaendehoehe (~0) auf -12 ab (Stufen je 4 Studs)
	for i = 0, 14 do
		local top = -0.4 - i * 0.8
		-- West (nur entlang des Festlands)
		local xa, xb = WEST_X - i * 4 - 4, WEST_X - i * 4
		fill(xa, xb, top, 80, Z_FAR, Z_END, M.Air)
		fill(xa, xb, -40, top, NORTH_Z - 60 + 0, SOUTH_Z + 400, M.Sand)
		if top < WATER_Y then
			fill(xa, xb, top, WATER_Y, NORTH_Z - 60, SOUTH_Z + 400, M.Water)
		end
		-- Nord
		local za, zb = NORTH_Z - i * 4 - 4, NORTH_Z - i * 4
		fill(WEST_X - 60, NORTH_X1 - 20, top, 80, za, zb, M.Air)
		fill(WEST_X - 60, NORTH_X1 - 20, -40, top, za, zb, M.Sand)
		if top < WATER_Y then
			fill(WEST_X - 60, NORTH_X1 - 20, top, WATER_Y, za, zb, M.Water)
		end
	end
	-- Ostrand des Nord-Schnitts (an der Heights West Ave bleibt Land): Strand faellt nach Westen ins Wasser ab
	for i = 0, 14 do
		local top = -0.4 - i * 0.8
		local xb = NORTH_X1 - 20 - i * 4
		fill(xb - 4, xb, top, 80, Z_FAR, NORTH_Z - 60, M.Air)
		fill(xb - 4, xb, -40, top, Z_FAR, NORTH_Z - 60, M.Sand)
		if top < WATER_Y then
			fill(xb - 4, xb, top, WATER_Y, Z_FAR, NORTH_Z - 60, M.Water)
		end
	end
	task.wait()

	-- Ufermauer mit Gelaender + Palmen ---------------------------------------------------------------------------------
	local old = workspace.Map:FindFirstChild("Coast39")
	if old then
		old:Destroy()
	end
	local coast = Instance.new("Folder")
	coast.Name = "Coast39"
	local WALL = rgb(214, 206, 190)
	local function wallRun(p0, p1)
		local mid = (p0 + p1) / 2
		local len = (p1 - p0).Magnitude
		local cf = CFrame.lookAt(mid, p1)
		Kit.part(coast, "SeaWall", Vector3.new(0.9, 1.4, len), cf * CFrame.new(0, 0.7, 0), WALL, M.Concrete)
		Kit.part(coast, "WallCap", Vector3.new(1.2, 0.2, len), cf * CFrame.new(0, 1.5, 0), rgb(236, 230, 218), M.Concrete, DECOR)
		Kit.part(coast, "Rail", Vector3.new(0.18, 0.18, len), cf * CFrame.new(0, 3.2, 0), rgb(200, 204, 210), M.Metal, DECOR)
		for k = 0, math.floor(len / 8) do
			Kit.part(coast, "RailPost", Vector3.new(0.16, 1.7, 0.16), cf * CFrame.new(0, 2.4, -len / 2 + k * 8), rgb(200, 204, 210), M.Metal, DECOR)
		end
	end
	local function groundY(x, z)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { coast }
		local hit = workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -120, 0), rp)
		return hit and hit.Position.Y or 0
	end
	-- Abschnitte von 200 Studs (folgen der Gelaendehoehe)
	local function run(ax, az, bx, bz)
		local steps = math.max(1, math.floor(((Vector2.new(bx, bz) - Vector2.new(ax, az)).Magnitude) / 200))
		for s = 0, steps - 1 do
			local t0, t1 = s / steps, (s + 1) / steps
			local x0, z0 = ax + (bx - ax) * t0, az + (bz - az) * t0
			local x1, z1 = ax + (bx - ax) * t1, az + (bz - az) * t1
			wallRun(Vector3.new(x0, groundY(x0, z0), z0), Vector3.new(x1, groundY(x1, z1), z1))
		end
	end
	run(WEST_X + 2, SOUTH_Z, WEST_X + 2, NORTH_Z + 2)
	run(WEST_X + 2, NORTH_Z + 2, NORTH_X1 - 2, NORTH_Z + 2)
	run(NORTH_X1 - 2, NORTH_Z + 2, NORTH_X1 - 2, -2460) -- Ostende am Highway-Streifen
	-- Palmen am Strand
	local palms = 0
	for z = NORTH_Z + 40, SOUTH_Z - 20, 46 do
		Kit.palm(coast, Vector3.new(WEST_X - 10, groundY(WEST_X - 10, z), z), 18 + (z % 7), z)
		palms += 1
	end
	for x = WEST_X + 40, NORTH_X1 - 20, 46 do
		Kit.palm(coast, Vector3.new(x, groundY(x, NORTH_Z - 10), NORTH_Z - 10), 18 + (x % 7), x)
		palms += 1
	end
	coast.Parent = workspace.Map

	local rep = string.format("%d Objekte gesichert, Kueste mit Mauer + %d Palmen", moved, palms)
	if #spanning > 0 then
		rep ..= " | uebergrosse Teile im Schnitt belassen: " .. table.concat(spanning, ", ")
	end
	return rep
end
