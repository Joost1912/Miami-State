-- Schritt 45: Polizeirevier aus dem eigenen Creator-Store-Modell.
-- * Neues Gebaeude auf der Ostseite des alten Standorts, Eingang nach Sueden (Parkplatz), Garagentore nach Osten (Stellplaetze).
-- * Der Zellentrakt (westlich X = -205.5) bleibt als gesicherter Anbau bestehen: Zellen, Booking, Holding, Umkleide.
-- * Alle Terminals (Dienst, MDT, Waffenkammer, Leitstelle, Garage) ziehen ins neue Gebaeude.
-- Alte Teile -> ServerStorage.Backup_Assets45 (Attribut OrigPath, gekuerzte Teile: OrigSize/OrigPos).
-- Idempotent: Neubau in workspace.Map.Assets45; bereits gesicherte Teile werden nicht erneut angefasst.
return function()
	local InsertService = game:GetService("InsertService")
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local PD = 13441086000
	local LIMIT = -205.5 -- Ostkante des Zellentrakts
	local CX, CZ = -126, -59 -- Mitte des neuen Gebaeudes
	local BOTTOM = -0.6 -- Innenboden liegt damit auf Y 0.4
	local FLOOR = 0.4
	local ROT = CFrame.Angles(0, math.rad(90), 0) -- Modell-Eingang (-X) zeigt nach +Z

	local station = workspace.Map.PoliceStation
	local building, interior, gameplay = station.Building, station.Interior, station.Gameplay
	local backup = ServerStorage:FindFirstChild("Backup_Assets45") or Instance.new("Folder")
	backup.Name = "Backup_Assets45"
	backup.Parent = ServerStorage
	local root = workspace.Map:FindFirstChild("Assets45")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Assets45"
	root.Parent = workspace.Map

	local stashed, clipped = 0, 0
	local function stash(inst)
		inst:SetAttribute("OrigPath", inst:GetFullName())
		local tags = CollectionService:GetTags(inst)
		if #tags > 0 then
			inst:SetAttribute("OrigTags", table.concat(tags, ","))
			for _, t in ipairs(tags) do
				CollectionService:RemoveTag(inst, t)
			end
		end
		inst.Parent = backup
		stashed += 1
	end

	-- Modell vorbereiten ---------------------------------------------------------------------------------------------
	local holder = InsertService:LoadAsset(PD)
	local model = holder:GetChildren()[1]
	for _, d in ipairs(holder:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("ClickDetector")
			or d:IsA("ProximityPrompt") or d:IsA("Camera") or d:IsA("TouchTransmitter") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("Seat") then
			d.Disabled = true
			d.Anchored, d.CanTouch = true, false
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanTouch = true, false
		end
	end
	-- Tueren des Modells sind Kulisse ohne Mechanik: begehbar machen, damit alle Raeume erreichbar bleiben
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "Door" or d:FindFirstAncestor("Door")) then
			d.CanCollide = false
		end
	end
	local cf, size = model:GetBoundingBox()
	model.WorldPivot = cf
	model.Name = "PoliceHQ"
	model:PivotTo(CFrame.new(CX, BOTTOM + size.Y / 2, CZ) * ROT)
	model.Parent = root
	holder:Destroy()

	-- Zellentrakt schliessen: Personaltuer mit ihren Wandstuecken auf die neue Ostkante ------------------------------------
	local door = gameplay:FindFirstChild("Staff Door Locker")
	if door and not door:GetAttribute("Moved45") then
		door:PivotTo(door:GetPivot() + Vector3.new(-20, 0, 0))
		door:SetAttribute("Moved45", true)
		for _, p in ipairs(building:GetChildren()) do
			if p:IsA("BasePart") and math.abs(p.Position.X + 186) < 0.8 and math.abs(p.Position.Z + 46) < 13 then
				p.Position += Vector3.new(-20, 0, 0)
				p:SetAttribute("Moved45", true)
			end
		end
	end
	if not building:FindFirstChild("AnnexWall") then
		local ref
		for _, p in ipairs(building:GetChildren()) do
			if p.Name == "Wall" and math.abs(p.Position.X + 206) < 0.8 then
				ref = p
				break
			end
		end
		local w = ref:Clone()
		w.Name = "AnnexWall"
		w.Size = Vector3.new(1, 18, 10)
		w.CFrame = CFrame.new(-206, 9, -71)
		w.Parent = building
	end

	-- Altbau oestlich des Zellentrakts sichern ----------------------------------------------------------------------------
	local KEEP = { Floor = true, GarageFloor = true, PoliceArmory_P15 = true }
	local function handle(c)
		if KEEP[c.Name] or CollectionService:HasTag(c, "Interactable") then
			return
		end
		if c:IsA("BasePart") then
			local r, h = c.CFrame, c.Size / 2
			local ex = math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z
			local a, b = c.Position.X - ex, c.Position.X + ex
			if b <= LIMIT + 0.01 then
				return
			elseif a >= LIMIT - 0.01 or math.abs(r.XVector.X) < 0.99 then
				stash(c)
			else
				if not c:GetAttribute("OrigSize") then
					c:SetAttribute("OrigSize", c.Size)
					c:SetAttribute("OrigPos", c.Position)
				end
				c.Size = Vector3.new(LIMIT - a, c.Size.Y, c.Size.Z)
				c.Position = Vector3.new((a + LIMIT) / 2, c.Position.Y, c.Position.Z)
				clipped += 1
			end
		elseif c:IsA("Model") then
			if c:GetPivot().X > LIMIT then
				stash(c)
			end
		end
	end
	for _, f in ipairs({ building, interior }) do
		for _, c in ipairs(f:GetChildren()) do
			handle(c)
		end
	end
	for _, n in ipairs({ "Interrogation 1", "Interrogation 2", "Lobby Security Door", "Offices Door", "Garage Door", "Dispatch Door", "Briefing Door" }) do
		local d = gameplay:FindFirstChild(n)
		if d then
			stash(d)
		end
	end

	-- Terminals ins neue Gebaeude (Modellkoordinaten lx/lz -> Welt) ----------------------------------------------------------
	local function world(lx, lz)
		return Vector3.new(CX + lz, FLOOR, CZ - lx)
	end
	local EAST_OF_WEST_WALL = ROT:VectorToWorldSpace(Vector3.xAxis)
	local function place(inst, lx, lz, look)
		local p = world(lx, lz)
		if inst:IsA("Model") then
			local _, s = inst:GetBoundingBox()
			inst:PivotTo(CFrame.lookAlong(Vector3.new(p.X, FLOOR + s.Y / 2, p.Z), look))
		else
			inst.CFrame = CFrame.lookAlong(Vector3.new(p.X, FLOOR + inst.Size.Y / 2, p.Z), look)
		end
	end
	local mdtSlots = { { -42, -34 }, { -42, -44 } }
	local nMdt, nTerm = 0, 0
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:IsA("BasePart") and i:IsDescendantOf(station) then
			local t = i:GetAttribute("InteractType")
			if t == "PoliceDuty" then
				place(i, -42, -39, EAST_OF_WEST_WALL)
				nTerm += 1
			elseif t == "PoliceMDT" then
				nMdt += 1
				local s = mdtSlots[nMdt]
				if s then
					place(i, s[1], s[2], EAST_OF_WEST_WALL)
					nTerm += 1
				end
			elseif t == "PoliceDispatch" then
				place(i, -16, -50, ROT:VectorToWorldSpace(Vector3.zAxis))
				nTerm += 1
			elseif t == "PoliceGarage" then
				place(i, 2, 40, EAST_OF_WEST_WALL)
				nTerm += 1
			end
		end
	end
	local armory = interior:FindFirstChild("PoliceArmory_P15")
	if armory then
		place(armory, -38, -57, ROT:VectorToWorldSpace(Vector3.zAxis))
		nTerm += 1
	end
	local release = gameplay:FindFirstChild("JailRelease")
	if release then
		release.Position = Vector3.new(-118, release.Position.Y, -2)
	end
	return string.format("Revier gebaut, %d Terminals versetzt, %d alte Objekte gesichert, %d gekuerzt", nTerm, stashed, clipped)
end
