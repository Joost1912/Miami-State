-- Schritt 44: Autohaus und Einkaufszeile aus den eigenen Creator-Store-Modellen.
-- * Autohaus (Sawgrass Motors): neues Showroom-Gebaeude am alten Standort. Kauf-, Tuning- und Garagen-Terminal ziehen
--   vor die neue Fassade, Probefahrt und Autotreffen bleiben.
-- * Einkaufszeile "Market Square": ersetzt das Freshway-Gebaeude am Sawgrass Center; der Laden-Marker bleibt aktiv.
-- Aus den Modellen entfallen Skripte, Klick-/Prompt-Objekte und Fahrzeugsitze. Alte Teile -> ServerStorage.Backup_Assets44.
-- Idempotent: Neubau in workspace.Map.Assets44; bereits gesicherte Teile werden nicht erneut angefasst.
return function()
	local InsertService = game:GetService("InsertService")
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local DEALER, MALL = 126068829880986, 7190567675
	local map = workspace.Map

	local backup = ServerStorage:FindFirstChild("Backup_Assets44") or Instance.new("Folder")
	backup.Name = "Backup_Assets44"
	backup.Parent = ServerStorage
	local root = map:FindFirstChild("Assets44")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Assets44"
	root.Parent = map

	-- wiederholter Lauf: fruehere Kuerzungen zuruecknehmen
	local allParts = {}
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("BasePart") and not d:IsDescendantOf(map.Roads) then
			if d:GetAttribute("OrigSize") then
				d.Size = d:GetAttribute("OrigSize")
				d.Position = d:GetAttribute("OrigPos")
				d:SetAttribute("OrigSize", nil)
				d:SetAttribute("OrigPos", nil)
			end
			table.insert(allParts, d)
		end
	end

	local KEEP_TAGS = { "Interactable", "ShopEntrance", "StoreEntrance", "TestDrivePad", "FuelPump", "Destructible" }
	local function isKept(inst)
		for _, t in ipairs(KEEP_TAGS) do
			if CollectionService:HasTag(inst, t) then
				return true
			end
		end
		return false
	end
	local function hasKept(m)
		if isKept(m) then
			return true
		end
		for _, d in ipairs(m:GetDescendants()) do
			if isKept(d) then
				return true
			end
		end
		return false
	end
	local stashed, clipped = 0, 0
	local function stash(inst)
		if inst.Parent and not inst:IsDescendantOf(backup) then
			inst:SetAttribute("OrigPath", inst:GetFullName())
			inst.Parent = backup
			stashed += 1
		end
	end
	local function protected(p)
		return p:IsDescendantOf(map.Roads) or p:IsDescendantOf(root) or (map:FindFirstChild("Assets42") and p:IsDescendantOf(map.Assets42)) or (map:FindFirstChild("Assets43") and p:IsDescendantOf(map.Assets43))
	end
	-- kleinstes sinnvolles Objekt zu einem Teil (Palme, Bank ...), grosse Sammelmodelle werden nie als Ganzes bewegt
	local function objectOf(p)
		local best = p
		local m = p.Parent
		while m and m ~= map and m:IsA("Model") do
			local _, sz = m:GetBoundingBox()
			if math.max(sz.X, sz.Z) > 90 or hasKept(m) then
				break
			end
			best = m
			m = m.Parent
		end
		return best
	end
	-- achsparallele Teile, die nur teilweise im Baufeld liegen, am Rand kuerzen
	local function clip(p, f)
		local _, yaw = p.CFrame:ToOrientation()
		if math.abs(math.sin(yaw)) > 0.01 or math.abs(p.CFrame.UpVector.Y) < 0.99 then
			return false
		end
		local a, b = p.Position - p.Size / 2, p.Position + p.Size / 2
		if math.min(b.X, f.X1) - math.max(a.X, f.X0) < 0.5 or math.min(b.Z, f.Z1) - math.max(a.Z, f.Z0) < 0.5 then
			return false
		end
		local changed = false
		if a.X < f.X0 and b.X > f.X0 and b.X <= f.X1 then
			b = Vector3.new(f.X0, b.Y, b.Z)
			changed = true
		elseif b.X > f.X1 and a.X < f.X1 and a.X >= f.X0 then
			a = Vector3.new(f.X1, a.Y, a.Z)
			changed = true
		elseif a.Z < f.Z0 and b.Z > f.Z0 and b.Z <= f.Z1 then
			b = Vector3.new(b.X, b.Y, f.Z0)
			changed = true
		elseif b.Z > f.Z1 and a.Z < f.Z1 and a.Z >= f.Z0 then
			a = Vector3.new(a.X, a.Y, f.Z1)
			changed = true
		end
		if changed then
			p:SetAttribute("OrigSize", p:GetAttribute("OrigSize") or p.Size)
			p:SetAttribute("OrigPos", p:GetAttribute("OrigPos") or p.Position)
			p.Size = b - a
			p.Position = (a + b) / 2
			clipped += 1
		end
		return changed
	end
	local function groundAt(x, z)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { root, backup }
		-- Start unterhalb von Vordaechern, sonst zaehlt das Dach als Boden
		local hit = workspace:Raycast(Vector3.new(x, 10, z), Vector3.new(0, -40, 0), rp)
		return hit and hit.Position.Y or 1
	end
	-- Baufeld freiraeumen: Bodenflaechen bleiben, alles darauf wird gesichert oder am Rand gekuerzt
	local function clear(f, floorY, keepGround)
		for _, p in ipairs(allParts) do
			local r = p.CFrame
			local s = p.Size / 2
			local hx = math.abs(r.XVector.X) * s.X + math.abs(r.YVector.X) * s.Y + math.abs(r.ZVector.X) * s.Z
			local hz = math.abs(r.XVector.Z) * s.X + math.abs(r.YVector.Z) * s.Y + math.abs(r.ZVector.Z) * s.Z
			local touches = p.Position.X + hx > f.X0 and p.Position.X - hx < f.X1 and p.Position.Z + hz > f.Z0 and p.Position.Z - hz < f.Z1 and p.Position.Y + p.Size.Y / 2 > floorY - 1 and p.Position.Y < floorY + 50
			if touches and p.Parent and p:IsDescendantOf(map) and not protected(p) and not isKept(p) then
				local top = p.Position.Y + p.Size.Y / 2
				local big = math.max(p.Size.X, p.Size.Z) > 80
				local inside = p.Position.X > f.X0 and p.Position.X < f.X1 and p.Position.Z > f.Z0 and p.Position.Z < f.Z1
				if top <= floorY + 0.7 and (big or keepGround) then
					-- grosse Bodenplatte bleibt liegen
				elseif big and clip(p, f) then
					-- gekuerzt
				elseif inside then
					stash(objectOf(p))
				end
			end
		end
	end
	local function prepare(id)
		local h = InsertService:LoadAsset(id)
		for _, d in ipairs(h:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("ClickDetector") or d:IsA("ProximityPrompt") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Camera") or d:IsA("TouchTransmitter") or d:IsA("Sound") then
				d:Destroy()
			elseif d:IsA("VehicleSeat") or d:IsA("Seat") then
				d.Disabled = true
				d.Anchored = true
				d.CanTouch = false
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanTouch = false
			end
		end
		return h
	end
	-- Fassade per Strahl von aussen finden
	local function wallFrom(model, origin, dir)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { model }
		local hit = workspace:Raycast(origin, dir, rp)
		return hit and hit.Position or nil
	end

	local report = {}
	-------------------------------------------------------------------------------------------------------------------
	-- Autohaus
	-------------------------------------------------------------------------------------------------------------------
	do
		local dealer = map:FindFirstChild("SawgrassMotorsDealer", true)
		local oldBuilding = map:FindFirstChild("SawgrassMotors", true)
		if oldBuilding and oldBuilding:IsA("Model") and oldBuilding.Name == "SawgrassMotors" then
			stash(oldBuilding)
		end
		local h = prepare(DEALER)
		local cf, sz = h:GetBoundingBox()
		local cx, backZ = -2693, 672
		local f = { X0 = cx - sz.X / 2, X1 = cx + sz.X / 2, Z0 = backZ, Z1 = backZ + sz.Z }
		local y = groundAt(cx, f.Z1 + 25)
		-- Funktionspunkte vorher merken, damit sie beim Raeumen nicht mitwandern
		local movers = {}
		for _, n in ipairs({ "TuneKiosk", "GarageKiosk", "TuneInteract", "GarageInteract", "DealerInteract" }) do
			local c = dealer:FindFirstChild(n)
			if c then
				table.insert(movers, c)
				c.Parent = root
			end
		end
		clear(f, y)
		local target = Vector3.new(cx, y + sz.Y / 2 + 0.02, backZ + sz.Z / 2)
		h:PivotTo(h:GetPivot() + (target - cf.Position))
		h.Name = "Showroom_SawgrassMotors"
		h.Parent = root
		local wall = wallFrom(h, Vector3.new(cx, y + 6, f.Z1 + 5), Vector3.new(0, 0, -sz.Z - 10))
		local frontZ = wall and wall.Z or f.Z1 - 20
		-- fremden Schriftzug des Modells durch den Spielnamen ersetzen, echte Automarken nicht als Objektnamen fuehren
		local BRANDS = { Chevy = true, Supra = true, bugatti = true, Volvo = true, Moostang = true, GTR = true, Hellcat = true, ["lego f40"] = true }
		local minX, maxX, minY, maxY, signZ = math.huge, -math.huge, math.huge, -math.huge, frontZ
		for _, d in ipairs(h:GetDescendants()) do
			if d:IsA("Model") and BRANDS[d.Name] then
				d.Name = "ShowCar"
			elseif d:IsA("BasePart") and math.abs(d.Position.Z - frontZ) < 2.5 and d.Position.X > -2670 and d.Position.X < -2604
				and d.Position.Y > y + 21 and d.Position.Y < y + 29 and math.max(d.Size.X, d.Size.Y) < 8 then
				minX, maxX = math.min(minX, d.Position.X - d.Size.X / 2), math.max(maxX, d.Position.X + d.Size.X / 2)
				minY, maxY = math.min(minY, d.Position.Y - d.Size.Y / 2), math.max(maxY, d.Position.Y + d.Size.Y / 2)
				signZ = math.max(signZ, d.Position.Z + math.min(d.Size.Z, 1) / 2)
				d:Destroy()
			end
		end
		if minX < maxX then
			local sign = Instance.new("Part")
			sign.Name = "SawgrassMotorsSign"
			sign.Anchored, sign.CanCollide, sign.CanQuery, sign.CanTouch, sign.CastShadow = true, false, false, false, false
			sign.Transparency = 1
			sign.Size = Vector3.new(maxX - minX + 4, maxY - minY + 1, 0.1)
			sign.CFrame = CFrame.lookAlong(Vector3.new((minX + maxX) / 2, (minY + maxY) / 2, signZ + 0.15), Vector3.zAxis)
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 25
			gui.LightInfluence = 0.4
			gui.MaxDistance = 500
			gui.Parent = sign
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Font = Enum.Font.GothamBold
			label.TextScaled = true
			label.TextColor3 = Color3.fromRGB(240, 228, 214)
			label.Text = "SAWGRASS MOTORS"
			label.Parent = gui
			sign.Parent = h
		end
		-- gleichbleibender Versatz: Terminals stehen wie zuvor nebeneinander, jetzt vor der Fassade
		local refZ = 766
		if dealer:GetAttribute("KioskRefZ") then
			refZ = dealer:GetAttribute("KioskRefZ")
		end
		local dz = (frontZ + 7) - refZ
		for _, c in ipairs(movers) do
			local p = c:IsA("Model") and c:GetPivot() or c.CFrame
			local yNow = p.Position.Y
			local _ = yNow
			if c:IsA("Model") then
				c:PivotTo(p + Vector3.new(0, 0, dz))
			else
				c.CFrame = p + Vector3.new(0, 0, dz)
			end
			c.Parent = dealer
		end
		dealer:SetAttribute("KioskRefZ", frontZ + 7)
		local marker = map.ServiceSites:FindFirstChild("Dealership_Showroom")
		if marker then
			marker.Position = Vector3.new(cx, marker.Position.Y, frontZ + 7)
		end
		table.insert(report, string.format("Autohaus: Boden %.1f, Fassade z=%.0f", y, frontZ))
		task.wait()
	end

	-------------------------------------------------------------------------------------------------------------------
	-- Einkaufszeile
	-------------------------------------------------------------------------------------------------------------------
	do
		local center = map:FindFirstChild("SawgrassCenter", true)
		local store = center and center:FindFirstChild("Store_FRESHWAYMARKET")
		local marker
		if store then
			for _, d in ipairs(store:GetDescendants()) do
				if d:IsA("BasePart") and (CollectionService:HasTag(d, "StoreEntrance") or CollectionService:HasTag(d, "ShopEntrance")) then
					marker = d
				end
			end
		end
		local h = prepare(MALL)
		local cf, sz = h:GetBoundingBox()
		local x0, z0 = -2941, -940
		local f = { X0 = x0, X1 = x0 + sz.X, Z0 = z0, Z1 = z0 + sz.Z }
		local y = math.max(groundAt(f.X1 + 8, f.Z1 + 8), groundAt(f.X1 - 10, f.Z1 + 6))
		if store then
			for _, c in ipairs(store:GetChildren()) do
				if c ~= marker and not isKept(c) then
					stash(c)
				end
			end
		end
		clear(f, y)
		local target = Vector3.new(x0 + sz.X / 2, y + sz.Y / 2 + 0.03, z0 + sz.Z / 2)
		h:PivotTo(h:GetPivot() + (target - cf.Position))
		h.Name = "MarketSquare"
		h.Parent = root
		-- echte Marken raus (Getraenke, Videothek-Logos); Schilder bekommen eigene Namen je nach Laden dahinter
		local kinds = {
			["Grocery Aisle"] = { "FRESHWAY MARKET", Color3.fromRGB(40, 150, 80) },
			WashingMachine = { "SUNSHINE LAUNDRY", Color3.fromRGB(50, 130, 210) },
			VHSPlayer = { "PALM VIDEO", Color3.fromRGB(150, 70, 190) },
			DragonExpressTableSet = { "ZU VERMIETEN", Color3.fromRGB(90, 94, 104) },
		}
		local sum = {}
		for _, d in ipairs(h:GetDescendants()) do
			if d:IsA("Model") then
				if d.Name:find("Pepsi") or d.Name:find("Coke") then
					d:Destroy()
				elseif kinds[d.Name] then
					local e = sum[d.Name] or { P = Vector3.zero, N = 0 }
					e.P += d:GetPivot().Position
					e.N += 1
					sum[d.Name] = e
				end
			end
		end
		local function paint(gui, text, color)
			gui:ClearAllChildren()
			local bg = Instance.new("Frame")
			bg.Size = UDim2.fromScale(1, 1)
			bg.BorderSizePixel = 0
			bg.BackgroundColor3 = color
			bg.Parent = gui
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Position = UDim2.fromScale(0.04, 0.12)
			l.Size = UDim2.fromScale(0.92, 0.76)
			l.Font = Enum.Font.GothamBlack
			l.TextScaled = true
			l.TextColor3 = Color3.new(1, 1, 1)
			l.Text = text
			l.Parent = bg
		end
		local byImage = {}
		local outdoor, pairsList = {}, {}
		for _, d in ipairs(h:GetDescendants()) do
			if d:IsA("BasePart") and d.Name == "OutdoorSign" then
				table.insert(outdoor, d)
				for k, e in pairs(sum) do
					local c = e.P / e.N
					table.insert(pairsList, { D = (Vector3.new(c.X, 0, c.Z) - Vector3.new(d.Position.X, 0, d.Position.Z)).Magnitude, Sign = d, Kind = k })
				end
			end
		end
		table.sort(pairsList, function(a, b)
			return a.D < b.D
		end)
		local usedSign, usedKind = {}, {}
		local grocerySign
		for _, x in ipairs(pairsList) do
			if not usedSign[x.Sign] and not usedKind[x.Kind] then
				usedSign[x.Sign], usedKind[x.Kind] = true, true
				if x.Kind == "Grocery Aisle" then
					grocerySign = x.Sign
				end
				local gui = x.Sign:FindFirstChildWhichIsA("SurfaceGui")
				if gui then
					local img = gui:FindFirstChildWhichIsA("ImageLabel", true)
					local r = { nil, kinds[x.Kind][1], kinds[x.Kind][2] }
					if img then
						byImage[img.Image] = r
					end
					gui.MaxDistance = 0
					paint(gui, r[2], r[3])
				end
			end
		end
		-- gleiche Bilder auf der Werbesaeule
		for _, d in ipairs(h:GetDescendants()) do
			if d:IsA("ImageLabel") and byImage[d.Image] then
				local gui = d:FindFirstAncestorWhichIsA("SurfaceGui")
				local r = byImage[d.Image]
				if gui then
					gui.MaxDistance = 0
					paint(gui, r[2], r[3])
				end
			end
		end
		-- Vordach, Saeulen und Einkaufswagen direkt vor der neuen Zeile
		clear({ X0 = x0 - 4, X1 = f.X1, Z0 = f.Z1, Z1 = f.Z1 + 40 }, y, true) -- Parkplatz-Linien bleiben
		local midZ = grocerySign and grocerySign.Position.Z or (z0 + sz.Z * 0.6) -- Marker direkt vor dem Freshway-Laden
		local wall = wallFrom(h, Vector3.new(f.X1 + 4, y + 5, midZ), Vector3.new(-sz.X - 8, 0, 0))
		if marker then
			local wx = wall and wall.X or (x0 + 30)
			marker.Position = Vector3.new(wx + 5, y + 0.8, midZ)
		end
		table.insert(report, string.format("Einkaufszeile: Boden %.1f, Fassade x=%.0f, Marker %s", y, wall and wall.X or 0, tostring(marker ~= nil)))
	end
	table.insert(report, string.format("%d alte Objekte gesichert, %d gekuerzt", stashed, clipped))
	return table.concat(report, " | ")
end
