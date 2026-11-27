-- Schritt 64: Laden-Eingaenge uebernehmen und Kartendaten (MapGeo) aus dem Plan der neuen Stadt erzeugen.
-- MapGeo wird in Studio gesetzt und ueber den Sync-Dienst ins Repository geschrieben.
return function()
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local RS = game:GetService("ReplicatedStorage")
	local ServerStorage = game:GetService("ServerStorage")
	local Data = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	local cfg = RS.MiamiShared.Config
	local Shops = require(cfg.Shops:Clone())
	local map = workspace.Map
	local gameplay = map.Gameplay
	local G0 = 0.8
	local out = {}

	-- 1) Laden-Eingaenge: je Ladenname mit Sortiment genau ein Eingang an einer freien Ladenfront ------------------------
	local usedPos = {}
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:IsDescendantOf(map) then
			local p = i:IsA("BasePart") and i.Position or i:GetPivot().Position
			if p.Y < 300 then
				table.insert(usedPos, p)
			end
		end
	end
	local doors = {}
	for _, d in ipairs(Data.Doors) do
		if d.D ~= "ind" and d.D ~= "res" then
			local free = true
			for _, p in ipairs(usedPos) do
				if (p.X - d.X) ^ 2 + (p.Z - d.Z) ^ 2 < 22 * 22 then
					free = false
					break
				end
			end
			if free then
				table.insert(doors, d)
			end
		end
	end
	local rng = Random.new(6400)
	for i = #doors, 2, -1 do
		local j = rng:NextInteger(1, i)
		doors[i], doors[j] = doors[j], doors[i]
	end
	local have, moved, dropped = {}, 0, 0
	for _, e in ipairs(CollectionService:GetTagged("StoreEntrance")) do
		if e:IsDescendantOf(map) then
			have[e:GetAttribute("StoreName") or ""] = true
		end
	end
	local oldMap = _G.MiamiOldMap
	-- die alte Map haengt ausserhalb der Welt: GetTagged findet sie dort nicht
	for _, e in ipairs(oldMap and oldMap:GetDescendants() or {}) do
		if e:IsA("BasePart") and CollectionService:HasTag(e, "StoreEntrance") then
			local name = e:GetAttribute("StoreName")
			local known = name and Shops.ByName and Shops.ByName[name]
			if known and not have[name] then
				local d = table.remove(doors)
				if d then
					have[name] = true
					e.CFrame = CFrame.lookAlong(Vector3.new(d.X, G0 + e.Size.Y / 2, d.Z), Vector3.new(d.LX, 0, d.LZ))
					e.Parent = gameplay
					moved += 1
					local p = Instance.new("Part")
					p.Name = "StoreSign"
					p.Size = Vector3.new(math.clamp(#name * 1.7, 10, math.max(10, d.W - 6)), 2.6, 0.2)
					p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
					p.Color = Color3.fromRGB(18, 22, 30)
					p.CFrame = CFrame.lookAlong(Vector3.new(d.X - d.LX * 2.9, d.SY, d.Z - d.LZ * 2.9), Vector3.new(d.LX, 0, d.LZ))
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
					t.TextColor3 = ({ Color3.new(1, 1, 1), Color3.fromRGB(90, 230, 255), Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 120, 190) })[rng:NextInteger(1, 4)]
					t.Text = name:upper()
					t.Parent = g
					p.Parent = gameplay
				else
					dropped += 1
				end
			end
		end
	end
	table.insert(out, string.format("Laden-Eingaenge: %d uebernommen, %d ohne Platz", moved, dropped))

	-- 2) Kartenmarker -----------------------------------------------------------------------------------------------------
	local poi, seen = {}, {}
	local function add(cat, name, x, z)
		local k = cat .. name .. math.floor(x / 8) .. math.floor(z / 8)
		if not seen[k] then
			seen[k] = true
			table.insert(poi, { cat, name, math.floor(x), math.floor(z) })
		end
	end
	add("Police", "Miami State Police HQ", -20, -44)
	add("Hospital", "Miami General Hospital", -20, -348)
	add("Fire", "Fire Station 1", -35, 490)
	add("Bank", "MIAMI STATE BANK", -340, 298)
	add("Jeweler", "Miami Gold Jewelers", 544, 26)
	add("Dealership", "Sawgrass Motors", -780, 500)
	add("Port", "Port Meridian", -470, 930)
	add("Home", "Villa Del Mar", -790, -648)
	add("Gas", "Tankstelle South Beach", 1570, 270)
	add("Gas", "Tankstelle Port", 618, 700)
	add("Leisure", "South Beach", 1990, 0)
	local CAT = { Tuning = "Workshop", WorkDepot = "Jobs", JobCenter = "Jobs", Property = "Home", Garage = "Parking" }
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:IsDescendantOf(map) then
			local p = i:IsA("BasePart") and i.Position or i:GetPivot().Position
			if p.Y < 300 then
				local t = i:GetAttribute("InteractType")
				local name = tostring(i:GetAttribute("ObjectText") or "")
				if t == "ATM" then
					add("Bank", "Geldautomat", p.X, p.Z)
				elseif t == "VenueDoor" and i:GetAttribute("Side") == "Out" then
					if name:find("PRESTIGE") then
						add("Dealership", "Bayfront Prestige", p.X, p.Z)
					elseif name:find("SOCIAL") or name:find("FITNESS") then
						add("Leisure", name, p.X, p.Z)
					else
						add("Club", name, p.X, p.Z)
					end
				elseif t == "Dealer" and name == "Miami Motor Gallery" then
					add("Dealership", name, p.X, p.Z)
				elseif t == "Shop" then
					if name:find("Suncoast") or name:find("Everglades") then
						add("Guns", name, p.X, p.Z)
					elseif not name:find("Jewelers") then
						add("Shop", name, p.X, p.Z)
					end
				elseif CAT[t] then
					add(CAT[t], name, p.X, p.Z)
				end
			end
		end
	end
	for _, e in ipairs(CollectionService:GetTagged("StoreEntrance")) do
		if e:IsDescendantOf(map) and e:IsA("BasePart") and e:GetAttribute("StoreName") then
			add("Shop", e:GetAttribute("StoreName"), e.Position.X, e.Position.Z)
		end
	end

	-- 3) MapGeo -----------------------------------------------------------------------------------------------------------
	local function list(t)
		local rows = {}
		for _, r in ipairs(t) do
			local c = {}
			for k, v in ipairs(r) do
				c[k] = type(v) == "string" and string.format("%q", v) or tostring(math.floor(v + 0.5))
			end
			table.insert(rows, "{" .. table.concat(c, ",") .. "}")
		end
		return "{" .. table.concat(rows, ",") .. "}"
	end
	-- Gebaeude aus der echten Welt (nicht aus dem Plan): Grundriss jedes Gebaeudemodells, Hoehe fuer die Farbe
	local footprints = {}
	local function footprint(m)
		local mn, mx, top = Vector3.one * 1e9, -Vector3.one * 1e9, -1e9
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 0.9 and p.Size.Y > 2 and p.Name ~= "DriveRamp" then
				local c, s = p.CFrame, p.Size
				local e = Vector3.new(
					math.abs(c.XVector.X) * s.X + math.abs(c.YVector.X) * s.Y + math.abs(c.ZVector.X) * s.Z,
					math.abs(c.XVector.Y) * s.X + math.abs(c.YVector.Y) * s.Y + math.abs(c.ZVector.Y) * s.Z,
					math.abs(c.XVector.Z) * s.X + math.abs(c.YVector.Z) * s.Y + math.abs(c.ZVector.Z) * s.Z
				) / 2
				mn, mx = mn:Min(c.Position - e), mx:Max(c.Position + e)
			end
		end
		if mn.X < 1e8 and mx.Y > 8 and (mx.X - mn.X) * (mx.Z - mn.Z) > 150 and (mx.X - mn.X) < 330 and (mx.Z - mn.Z) < 330 then
			table.insert(footprints, { (mn.X + mx.X) / 2, (mn.Z + mx.Z) / 2, mx.X - mn.X, mx.Z - mn.Z, 0, mx.Y })
		end
	end
	for _, fn in ipairs({ "Buildings", "VariedBuildings", "CityInfill", "Infill", "Neighborhood", "PortTerminal" }) do
		local f = map:FindFirstChild(fn)
		for _, c in ipairs(f and f:GetChildren() or {}) do
			if c:IsA("Model") and c.Name ~= "Palm" and c.Name ~= "Tree" and not c.Name:match("^Container") then
				footprint(c)
			end
		end
	end
	for _, site in ipairs(map.Sites:GetChildren()) do
		for _, c in ipairs(site:GetChildren()) do
			if c:IsA("Model") and (c.Name:match("Building") or c.Name:match("^Store_") or c.Name:match("Showroom") or c.Name:match("HQ") or c.Name:match("^Gas")) then
				footprint(c)
			end
		end
	end
	local src = table.concat({
		"-- Generiert von Schritt 64_CityData aus dem Plan der neuen Stadt - nicht von Hand bearbeiten.",
		"local G = {}",
		"G.Roads = " .. list(Data.Roads),
		"G.Buildings = " .. list(#footprints > 50 and footprints or Data.Buildings),
		"G.Lots = " .. list(Data.Lots),
		"G.Green = " .. list(Data.GreenMap),
		"G.POI = " .. list(poi),
		"G.Nodes = " .. list(Data.Nodes),
		"G.Edges = " .. list(Data.Edges),
		"return G",
		"",
	}, "\n")
	cfg.MapGeo.Source = src
	local dense = cfg:FindFirstChild("MapDense")
	if dense then
		dense:Destroy()
	end
	local ok, err = pcall(function()
		HttpService:PostAsync("http://localhost:34872/save?path=Shared/Config/MapGeo.luau", src, Enum.HttpContentType.TextPlain)
	end)
	table.insert(out, string.format("Karte: %d Strassen, %d Gebaeude, %d Marker, %d Knoten | Repo: %s", #Data.Roads, #footprints, #poi, #Data.Nodes, ok and "gespeichert" or tostring(err)))
	return table.concat(out, "\n")
end
