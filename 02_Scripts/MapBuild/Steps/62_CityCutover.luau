-- Schritt 62: Wechsel auf die neue Stadt. Formt das Gelaende neu, setzt ServerStorage.NewCity in die Welt, versetzt die
-- vorhandenen Grossmodelle und verteilt alle Spielpunkte (per Tag) auf neue Ladenfronten, Gehwege und Parkplaetze.
-- Die alte Map wird nur aus der Welt genommen (_G.MiamiOldMap); Rueckweg: Place-Version "BACKUP alte Map vor Stadtneubau".
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local G = 0.8
	local old = workspace:FindFirstChild("Map")
	assert(old and old:FindFirstChild("Districts"), "Alte Map nicht gefunden oder Wechsel schon erfolgt")
	local city = ServerStorage:FindFirstChild("NewCity")
	assert(city, "Zuerst Schritt 61 ausfuehren")
	local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	local rng = Random.new(6200)
	local report = {}

	local newMap = Instance.new("Folder")
	newMap.Name = "Map_New"
	local sites, gameplay, interiors = Instance.new("Folder"), Instance.new("Folder"), Instance.new("Folder")
	sites.Name, gameplay.Name, interiors.Name = "Sites", "Gameplay", "Interiors"
	sites.Parent, gameplay.Parent, interiors.Parent = newMap, newMap, newMap
	local spawnFolder = Instance.new("Folder")
	spawnFolder.Name = "SpawnPoints"
	spawnFolder.Parent = newMap
	local vehSpawns = Instance.new("Folder")
	vehSpawns.Name = "VehicleSpawns"
	vehSpawns.Parent = spawnFolder

	local function translate(inst, d)
		if inst:IsA("Model") then
			inst:PivotTo(inst:GetPivot() + d)
		elseif inst:IsA("BasePart") then
			inst.CFrame += d
			for _, c in ipairs(inst:GetChildren()) do
				if c:IsA("BasePart") or c:IsA("Model") or c:IsA("Folder") then
					translate(c, d)
				end
			end
		else
			for _, c in ipairs(inst:GetChildren()) do
				translate(c, d)
			end
		end
	end
	local function posOf(inst)
		if inst:IsA("BasePart") then
			return inst.Position
		elseif inst:IsA("Model") then
			return inst:GetPivot().Position
		end
	end
	local function findIn(parent, name)
		return parent:FindFirstChild(name, true)
	end

	-- 1) Grossmodelle -------------------------------------------------------------------------------------------------
	local release = CollectionService:GetTagged("JailRelease")[1]
	if release then
		release.Parent = old.Assets48
	end
	local GROUPS = {
		{ "Polizei", Vector3.new(102.5, 0.5, -41), { old.PoliceStation, old.Assets45 } },
		{ "Krankenhaus", Vector3.new(160, 0.5, 363), { old.Hospital, old.Assets49 } },
		{ "Feuerwache", Vector3.new(90, 0.5, -8), { old.FireStation, old.Assets46 } },
		{ "Gefaengnis", Vector3.new(1090, 0, 1204), { old.Assets48 } },
		{ "Autohaus", Vector3.new(1913, 0.5, -366), { old.Assets44:FindFirstChild("Showroom_SawgrassMotors") }, { -2840, -2540, 660, 930 } },
		{ "Einkaufszeile", Vector3.new(2600, 0.5, 1030), { old.Assets44:FindFirstChild("MarketSquare") }, { -2965, -2790, -970, -835 } },
		{ "Bank", Vector3.new(355, 0.5, 59), { findIn(old, "Store_MIAMISTATEBANK") }, { -176, -134, -310, -258 } },
		{ "Juwelier", Vector3.new(776, 0.5, 591), { findIn(old, "Store_MIAMIGOLDJEWELERS") }, { -285, -246, -564, -522 } },
		{ "Tankstelle1", Vector3.new(1260, 0.4, 1533), { findIn(old, "GasStation_SunshineFuel"), findIn(old, "Gas_GasStation_SunshineFuel") }, { -1690, -1510, -1175, -1050 } },
		{ "Tankstelle2", Vector3.new(2448, 0.4, 771), { findIn(old, "GasStation_BayFuel_Causeway"), findIn(old, "Gas_GasStation_BayFuel_Causeway") }, { -2235, -2050, -155, 15 } },
		{ "Tankstelle3", Vector3.new(2761, 0.4, 1546), { findIn(old, "GasStation_SunshineFuel_Sawgrass"), findIn(old, "Gas_GasStation_SunshineFuel_Sawgrass") }, { -2270, -2015, -955, -735 } },
		{ "Beachclub", Vector3.new(-1720, 0, 502), { old.Assets50 } },
	}
	local rigid = {}
	for _, g in ipairs(GROUPS) do
		local holder = Instance.new("Folder")
		holder.Name = g[1]
		holder.Parent = sites
		g.Holder = holder
		for _, r in pairs(g[3]) do
			translate(r, g[2])
			table.insert(rigid, r)
			if r.Parent ~= old or true then
				r.Parent = holder
			end
		end
		task.wait()
	end
	local function inRigid(inst)
		for _, r in ipairs(rigid) do
			if inst == r or inst:IsDescendantOf(r) then
				return true
			end
		end
		return false
	end
	-- Innenraeume (hoch ueber der Stadt) bleiben, wo sie sind
	for _, n in ipairs({ "Assets47" }) do
		if old:FindFirstChild(n) then
			old[n].Parent = interiors
		end
	end
	local p10in = old:FindFirstChild("Prompt10") and old.Prompt10:FindFirstChild("Interiors")
	if p10in then
		p10in.Parent = interiors
	end

	-- 2) Plaetze ---------------------------------------------------------------------------------------------------------
	local function shuffled(t)
		local c = table.clone(t)
		for i = #c, 2, -1 do
			local j = rng:NextInteger(1, i)
			c[i], c[j] = c[j], c[i]
		end
		return c
	end
	local doors, walk, parks, court, green = shuffled(Data.Doors), {}, shuffled(Data.Parks), shuffled(Data.Court), shuffled(Data.Green)
	for _, w in ipairs(shuffled(Data.Walk)) do
		local free = true
		for _, r in ipairs({ { -480, -180, -560, -20 } }) do
			if false and w.X > r[1] then
				free = false
			end
		end
		if free then
			table.insert(walk, w)
		end
	end
	local function takeDoor(prefs)
		for _, want in ipairs(prefs) do
			for i, d in ipairs(doors) do
				if d.D == want then
					return table.remove(doors, i)
				end
			end
		end
		return table.remove(doors)
	end
	local walkUsed = {}
	local function takeWalk(minGap)
		for i, w in ipairs(walk) do
			local ok = true
			for _, u in ipairs(walkUsed) do
				if (u.X - w.X) ^ 2 + (u.Z - w.Z) ^ 2 < minGap * minGap then
					ok = false
					break
				end
			end
			if ok then
				table.remove(walk, i)
				table.insert(walkUsed, w)
				return w
			end
		end
	end
	local function cycle(list)
		local i = 0
		return function()
			if #list == 0 then
				return nil
			end
			i = i % #list + 1
			return list[i]
		end
	end
	local nextCourt, nextGreen = cycle(court), cycle(green)
	local doorCycle = cycle(shuffled(Data.Doors))

	local function placeAt(inst, x, z, lx, lz, groundY)
		local look = Vector3.new(lx or 0, 0, lz or -1)
		if look.Magnitude < 0.5 then
			look = -Vector3.zAxis
		end
		if inst:IsA("Model") then
			local c, s = inst:GetBoundingBox()
			local dy = inst:GetPivot().Y - (c.Y - s.Y / 2)
			inst:PivotTo(CFrame.lookAlong(Vector3.new(x, (groundY or G) + dy, z), look))
		else
			inst.CFrame = CFrame.lookAlong(Vector3.new(x, (groundY or G) + inst.Size.Y / 2, z), look)
		end
		inst.Parent = gameplay
	end

	local function storeSign(door, text)
		local w = math.clamp(#text * 1.7, 10, math.max(10, door.W - 6))
		local p = Instance.new("Part")
		p.Name = "StoreSign"
		p.Size = Vector3.new(w, 2.6, 0.2)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Color = rgb(18, 22, 30)
		p.Material = Enum.Material.SmoothPlastic
		-- Vorderseite zeigt zur Strasse
		p.CFrame = CFrame.lookAlong(Vector3.new(door.X - door.LX * 2.9, door.SY, door.Z - door.LZ * 2.9), Vector3.new(door.LX, 0, door.LZ))
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 28
		g.MaxDistance = 220
		g.LightInfluence = 0
		g.Parent = p
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.94, 0.82)
		t.Position = UDim2.fromScale(0.03, 0.09)
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = ({ rgb(255, 255, 255), rgb(90, 230, 255), rgb(255, 214, 120), rgb(255, 120, 190) })[rng:NextInteger(1, 4)]
		t.Text = text:upper()
		t.Parent = g
		p.Parent = gameplay
	end

	-- 3) Punkte per Tag verteilen -----------------------------------------------------------------------------------------
	local function rootFor(inst)
		local a = inst
		local found = inst
		while a and a ~= old do
			if a:IsA("Model") then
				local n = a.Name
				if n:match("^SpawnPad_") or n:match("^BusStop_") or n:match("^LottStation") or a.Parent == old:FindFirstChild("Vending_P15") or n:find("Court") or n:find("Hoop") then
					found = a
				end
			end
			a = a.Parent
		end
		return found
	end
	local done, doorByName = {}, {}
	local function regionMove(inst, root)
		local p = posOf(root)
		if not p then
			return false
		end
		for _, g in ipairs(GROUPS) do
			local r = g[4]
			if r and p.X >= r[1] and p.X <= r[2] and p.Z >= r[3] and p.Z <= r[4] then
				translate(root, g[2])
				root.Parent = g.Holder
				return true
			end
		end
		return false
	end
	local SKIP_TEXT = { ["MAISON AZURE"] = true, ["BAYFRONT KITCHEN"] = true, ["SKYLINE 52"] = true }
	local counts = {}
	local function count(k)
		counts[k] = (counts[k] or 0) + 1
	end

	local function beside(inst, door, off)
		local rx, rz = -door.LZ, door.LX
		placeAt(inst, door.X + rx * off, door.Z + rz * off, door.LX, door.LZ)
	end
	local ATMs = {}
	for _, a in ipairs(old.Assets42.ATMs:GetChildren()) do
		table.insert(ATMs, a)
	end
	local function nearestATM(p)
		local best, bd, bi
		for i, a in ipairs(ATMs) do
			local d = (a:GetPivot().Position - p).Magnitude
			if not bd or d < bd then
				best, bd, bi = a, d, i
			end
		end
		if best and bd < 12 then
			table.remove(ATMs, bi)
			return best
		end
	end

	-- Reihenfolge: benannte Orte zuerst, damit Bueros und Garagen daneben landen
	local ORDER = { "VenueDoor", "Property", "Shop", "JobCenter", "Dealer", "Tuning", "WorkDepot", "Fence", "Garage", "BusinessOffice", "ATM", "Activity" }
	local byType = {}
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:IsDescendantOf(old) and not inRigid(i) then
			local t = i:GetAttribute("InteractType")
			byType[t] = byType[t] or {}
			table.insert(byType[t], i)
		end
	end
	local PREF = {
		Shop = { "biz", "down" }, Dealer = { "biz" }, Tuning = { "ind", "biz" }, WorkDepot = { "ind" }, Fence = { "ind" },
		JobCenter = { "down" }, Property = { "down", "night", "res" }, Garage = { "down", "biz" },
	}
	for _, t in ipairs(ORDER) do
		for _, i in ipairs(byType[t] or {}) do
			local p = posOf(i)
			if p and p.Y < 300 and i:IsDescendantOf(old) then
				local text = tostring(i:GetAttribute("ObjectText") or "")
				if SKIP_TEXT[text] then
					count("Gastro ausgelassen")
				elseif t == "ATM" then
					local vis = nearestATM(p)
					local w = takeWalk(70)
					if w then
						local d = Vector3.new(w.X, G + i.Size.Y / 2, w.Z) - i.Position
						placeAt(i, w.X, w.Z, w.LX, w.LZ)
						if vis then
							vis:PivotTo(CFrame.lookAlong(Vector3.new(w.X, vis:GetPivot().Y + d.Y, w.Z), Vector3.new(w.LX, 0, w.LZ)))
							vis.Parent = gameplay
						end
						count("ATM")
					end
				elseif regionMove(i, i) then
					count(t .. " (mit Gebaeude)")
				elseif t == "Activity" then
					local root = rootFor(i)
					if root ~= i then
						if not root:GetAttribute("Moved62") then
							root:SetAttribute("Moved62", true)
							local w = nextGreen()
							if w then
								placeAt(root, w.X, w.Z, 0, -1, G + 0.1)
							end
						end
					else
						local w = nextGreen()
						if w then
							placeAt(i, w.X, w.Z, 0, -1, G + 0.1)
						end
					end
					count("Activity")
				elseif t == "VenueDoor" and i:GetAttribute("Side") ~= "Out" then
					count("VenueDoor innen uebersprungen")
				else
					local base = text:gsub(" Garage$", ""):gsub(" Service$", "")
					local d = doorByName[base]
					if d and (t == "Garage" or t == "BusinessOffice" or t == "Tuning") then
						d.Offs = (d.Offs or 0) + 1
						beside(i, d, (d.Offs % 2 == 1 and 1 or -1) * (5 + 2 * math.floor((d.Offs + 1) / 2)))
					else
						local pref = PREF[t]
						if text:find("ECLIPSE") or text:find("NEONROOM") or text:find("PULSE") or text:find("SOCIAL") then
							pref = { "night" }
						end
						d = takeDoor(pref or { "biz", "down" })
						placeAt(i, d.X, d.Z, d.LX, d.LZ)
						if #text > 2 then
							storeSign(d, base)
							doorByName[base] = d
						end
					end
					count(t)
				end
			end
		end
		task.wait()
	end

	-- Automaten, Scooter, Haltestellen auf Gehwege
	for _, m in ipairs(old.Vending_P15:GetChildren()) do
		local w = takeWalk(40)
		if w and m:IsA("Model") then
			placeAt(m, w.X, w.Z, w.LX, w.LZ)
			count("Automat")
		end
	end
	for _, m in ipairs(old.LottStations:GetChildren()) do
		local w = takeWalk(110)
		if w and m:IsA("Model") then
			placeAt(m, w.X - w.LX * 0, w.Z - w.LZ * 0, w.LX, w.LZ)
			count("Scooter-Station")
		end
	end
	local function moveTag(tag, slotFn, ground)
		for _, x in ipairs(CollectionService:GetTagged(tag)) do
			if x:IsDescendantOf(old) and not inRigid(x) then
				local root = rootFor(x)
				if not done[root] then
					done[root] = true
					if not regionMove(x, root) then
						local s = slotFn()
						if s then
							placeAt(root, s.X, s.Z, s.LX or (s.Yaw and -math.sin(math.rad(s.Yaw))) or 0, s.LZ or (s.Yaw and -math.cos(math.rad(s.Yaw))) or -1, ground)
							count(tag)
						else
							count(tag .. " ohne Platz")
						end
					end
				end
			end
		end
		task.wait()
	end
	local function park()
		return table.remove(parks)
	end
	local function kerb()
		local w = takeWalk(30)
		return w and { X = w.X + w.LX * 5, Z = w.Z + w.LZ * 5, LX = w.LX, LZ = w.LZ }
	end
	moveTag("VehicleSpawnPad", park, G + 0.05)
	moveTag("WorkVehiclePad", park, G + 0.05)
	moveTag("TestDrivePad", park, G + 0.05)
	moveTag("ParkedCar", park, G + 0.1)
	moveTag("VehicleParkSpot", park, G + 0.05)
	moveTag("BusStop", kerb)
	moveTag("TruckDrop", kerb)
	moveTag("WorkDock", function()
		local d = takeDoor({ "ind" })
		return d and { X = d.X + d.LX * 8, Z = d.Z + d.LZ * 8, LX = d.LX, LZ = d.LZ }
	end, G + 0.05)
	moveTag("ConstructionPoint", nextCourt, G + 0.05)
	moveTag("MeetingPoint", nextGreen)
	moveTag("GarageEntrance", nextCourt)
	moveTag("FireSpot_Building", doorCycle)
	moveTag("FireSpot_Rescue", doorCycle)
	moveTag("FireSpot_Dumpster", nextCourt)
	moveTag("FireSpot_Brush", nextGreen)
	moveTag("FireSpot_Vehicle", park)

	-- Spawnpunkt mitten in Downtown
	local sl = old.SpawnPoints:FindFirstChild("SpawnLocation")
	if sl then
		sl.CFrame = CFrame.new(-30, G + sl.Size.Y / 2, 140)
		sl.Parent = spawnFolder
	end
	for _, c in ipairs(gameplay:GetChildren()) do
		if c.Name:match("^SpawnPad_") then
			c.Parent = vehSpawns
		end
	end

	-- 4) Gelaende: Insel mit Strand im Osten, sonst Meer ----------------------------------------------------------------
	local T = workspace.Terrain
	local Mat = Enum.Material
	for x = -4400, 3500, 512 do
		for z = -3500, 3300, 512 do
			T:FillBlock(CFrame.new(x + 256, 30, z + 256), Vector3.new(516, 72, 516), Mat.Air)
			T:FillBlock(CFrame.new(x + 256, -22, z + 256), Vector3.new(516, 32, 516), Mat.Water)
			T:FillBlock(CFrame.new(x + 256, -46, z + 256), Vector3.new(516, 16, 516), Mat.Sand)
		end
		task.wait()
	end
	local function landRect(x0, x1, z0, z1, top, mat)
		local h = top + 44
		T:FillBlock(CFrame.new((x0 + x1) / 2, top - h / 2, (z0 + z1) / 2), Vector3.new(x1 - x0, h, z1 - z0), mat)
	end
	for i, s in ipairs({ { 64, -7 }, { 48, -4.5 }, { 32, -2.5 }, { 18, -1 } }) do
		landRect(-1140 - s[1], 1090 + s[1], -905 - s[1], 905 + s[1], s[2], Mat.Sand)
		task.wait()
	end
	landRect(-1140, 1090, -905, 905, -0.1, Mat.Sand)
	landRect(-1125, 826, -890, 890, -0.05, Mat.Ground)

	-- Neue Stadt in die Welt
	for _, c in ipairs(city:GetChildren()) do
		c.Parent = newMap
	end
	city:Destroy()
	_G.MiamiOldMap = old
	old.Parent = nil
	newMap.Name = "Map"
	newMap.Parent = workspace

	-- Beachclub: tiefere Ebenen freilegen
	local bc = sites.Beachclub:FindFirstChild("Assets50")
	local club = bc and bc:FindFirstChild("BeachClub")
	if club then
		local cf, s = club:GetBoundingBox()
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { club }
		for x = cf.X - s.X / 2, cf.X + s.X / 2, 4 do
			for z = cf.Z - s.Z / 2, cf.Z + s.Z / 2, 4 do
				local hit = workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -70, 0), rp)
				if hit and hit.Position.Y < 0.5 and hit.Position.Y > -25 then
					T:FillBlock(CFrame.new(x, (hit.Position.Y + 8) / 2, z), Vector3.new(4, 8 - hit.Position.Y, 4), Mat.Air)
				end
			end
			task.wait()
		end
	end
	local keys = {}
	for k, v in pairs(counts) do
		table.insert(keys, k .. "=" .. v)
	end
	table.sort(keys)
	local result = "Wechsel fertig. " .. table.concat(keys, ", ")
	ServerStorage:SetAttribute("CityStatus", "FERTIG " .. result)
	return result
end
