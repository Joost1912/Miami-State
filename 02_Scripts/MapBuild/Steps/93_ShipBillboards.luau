-- Schritt 93: Neues Containerschiff im Hafen + MIAMI-STATE-Werbetafeln an den Hauptstrassen.
-- * Store-Modell "Stud-Boot-Paket V1" (Quarantaene, ohne Skripte): "Alabama Class Container Ship" ersetzt das einfache
--   Schiff MV_Biscayne_Star an der Kaimauer (altes Schiff ins Backup). Aufbauten liegen in der Luecke zwischen zwei Kraenen.
-- * Store-Modell "Bild-Werbeeinheit 2": nur der Rahmen wird genutzt. Roblox-Werbemodul (AdGui) und Paketverknuepfung
--   werden entfernt, stattdessen zeigt die Flaeche das Spiel-Thumbnail (beidseitig, nachts leuchtend).
-- Wiederholbar: baut Schiff und Tafeln jedes Mal neu.
return function(Kit)
	local ServerStorage = game:GetService("ServerStorage")
	-- Spiel-Thumbnail (Experience-Infoseite, Bild-Asset 112200110247615) ueber den Vorschaudienst: laedt zuverlaessig
	local IMAGE = "rbxthumb://type=Asset&id=112200110247615&w=768&h=432"
	local map = workspace.Map
	local q = ServerStorage.Quarantine
	local backup = ServerStorage:FindFirstChild("Backup_Update12") or Instance.new("Folder")
	backup.Name = "Backup_Update12"
	backup.Parent = ServerStorage
	local report = {}

	local function clean(m)
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ClickDetector") or d:IsA("ProximityPrompt") or d:IsA("JointInstance") or d:IsA("Seat") or d:IsA("VehicleSeat") or d:IsA("PackageLink") or d.ClassName == "AdGui" then
				d:Destroy()
			elseif d:IsA("TextBox") then
				-- Eingabefelder in Schildern -> reine Beschriftung
				local l = Instance.new("TextLabel")
				for _, prop in ipairs({ "Name", "Text", "Size", "Position", "AnchorPoint", "Font", "TextColor3", "TextScaled", "TextSize", "TextWrapped", "BackgroundTransparency", "BackgroundColor3", "TextXAlignment", "TextYAlignment", "Rotation", "ZIndex" }) do
					pcall(function()
						l[prop] = d[prop]
					end)
				end
				l.Parent = d.Parent
				d:Destroy()
			end
		end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanTouch = true, false
			end
		end
		return m
	end
	local function extentY(p)
		local c, s = p.CFrame, p.Size
		return math.abs(c.XVector.Y) * s.X + math.abs(c.YVector.Y) * s.Y + math.abs(c.ZVector.Y) * s.Z
	end
	local function lowest(m)
		local low = math.huge
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then
				low = math.min(low, p.Position.Y - extentY(p) / 2)
			end
		end
		return low
	end

	---------------------------------------------------------------------------------------------------------------------
	-- Containerschiff
	---------------------------------------------------------------------------------------------------------------------
	local harbor = map.Harbor
	local oldShip = harbor:FindFirstChild("MV_Biscayne_Star")
	if oldShip then
		oldShip.Parent = backup
	end
	local prev = harbor:FindFirstChild("ContainerShip")
	if prev then
		prev:Destroy()
	end
	local src = q.New_BoatPack:FindFirstChild("Alabama Class Container Ship *Loaded*", true)
	local ship = clean(src:Clone())
	ship.Name = "ContainerShip"
	-- keine echte Reederei: Logo (Stern + Quadrat) raus, Schriftzug auf die spielinterne Spedition
	local LOGO = { ["rbxassetid://4796872331"] = true, ["rbxassetid://1195495135"] = true }
	for _, d in ipairs(ship:GetDescendants()) do
		if d:IsA("Decal") and LOGO[d.Texture] then
			d:Destroy()
		elseif (d:IsA("TextLabel") or d:IsA("TextBox")) and d.Text:upper():find("MAERSK") then
			d.Text = "MERIDIAN FREIGHT"
		end
	end
	for _, d in ipairs(ship:GetDescendants()) do
		if d.Name:upper():find("MAERSK") then
			d.Name = "HullName"
		end
	end
	-- 80 %: so bleiben Decks-Kraene und Container unter den Kranauslegern (Laufkatze ab y=87)
	ship:ScaleTo(0.8)
	-- Laengsachse = Rumpf, Richtung zu den Aufbauten
	local hcf, hsize = ship.Hull:GetBoundingBox()
	local axis = (hsize.Z >= hsize.X) and hcf.LookVector or hcf.RightVector
	axis = Vector3.new(axis.X, 0, axis.Z).Unit
	local sup = ship.Superstructure:GetBoundingBox()
	if (sup.Position - hcf.Position):Dot(axis) < 0 then
		axis = -axis
	end
	local supDist = (sup.Position - hcf.Position):Dot(axis)
	-- Ziel: Kaimauer z=1000, Rumpf 80 breit -> Mittellinie z=1043; Aufbauten bei x=-595 (zwischen Kran 1 und 2)
	local QUAY, KEEL = 1000, -14
	local halfBeam = math.min(hsize.X, hsize.Z) / 2
	local target = Vector3.new(-595 + supDist, 0, QUAY + 3 + halfBeam)
	local from = CFrame.lookAlong(Vector3.new(hcf.X, 0, hcf.Z), axis)
	local to = CFrame.lookAlong(target, -Vector3.xAxis)
	ship:PivotTo(to * from:Inverse() * ship:GetPivot())
	ship:PivotTo(ship:GetPivot() + Vector3.new(0, KEEL - lowest(ship.Hull), 0))
	ship.Parent = harbor
	-- Greifer der Hafenkraene ueber die Containerstapel heben (hingen sonst mitten in der Ladung)
	local cont = ship:FindFirstChild("Containers")
	local ccf, csize = cont:GetBoundingBox()
	local clear = ccf.Y + csize.Y / 2 + 4
	for _, crane in ipairs(harbor:GetChildren()) do
		if crane.Name:match("^PortCrane") then
			local sp = crane:FindFirstChild("Spreader", true)
			if sp then
				sp.Position = Vector3.new(sp.Position.X, clear + sp.Size.Y / 2, sp.Position.Z)
			end
		end
	end
	local scf, ssize = ship:GetBoundingBox()
	table.insert(report, string.format("Containerschiff %.0f Studs lang bei x=%.0f z=%.0f", math.max(ssize.X, ssize.Z), scf.X, scf.Z))
	task.wait()

	---------------------------------------------------------------------------------------------------------------------
	-- Werbetafeln
	---------------------------------------------------------------------------------------------------------------------
	local old = map:FindFirstChild("Billboards")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Billboards"
	folder.Parent = map
	local SCALE = 1.2 -- Bildflaeche ca. 19 x 11 Studs
	local proto = Instance.new("Model")
	for _, c in ipairs(q.New_AdUnit:GetChildren()) do
		if not c:IsA("PackageLink") then
			local k = c:Clone()
			if k then
				k.Parent = proto
			end
		end
	end
	clean(proto)
	proto:ScaleTo(SCALE)
	local screen = proto:FindFirstChild("ADpart")
	screen.Name = "Screen"
	-- duenne Rueckwand des Store-Modells liegt direkt vor der Bildflaeche und verdeckt sie -> weg
	for _, p in ipairs(proto:GetDescendants()) do
		if p:IsA("BasePart") and p ~= screen and p.Size.Z < 0.4 and math.abs(p.Size.X - screen.Size.X) < 0.5 and math.abs(p.Size.Y - screen.Size.Y) < 0.5 then
			p:Destroy()
		end
	end
	screen.Color = Color3.fromRGB(10, 10, 12)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local g = Instance.new("SurfaceGui")
		g.Name = "Poster" .. face.Name
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 24
		g.LightInfluence = 0.15
		g.Brightness = 1.4
		g.MaxDistance = 600
		g.Parent = screen
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = IMAGE
		img.ScaleType = Enum.ScaleType.Stretch
		img.Parent = g
	end
	for _, p in ipairs(proto:GetDescendants()) do
		if p:IsA("BasePart") and p ~= screen and p.Color == Color3.fromRGB(163, 162, 165) then
			p.Color = Color3.fromRGB(40, 42, 48)
			p.Material = Enum.Material.Metal
		end
	end
	-- Lage der Werbeflaeche relativ zur Modell-Unterkante
	local liftY = screen.Position.Y - lowest(proto)
	local width = screen.Size.X + 6

	local rayP = RaycastParams.new()
	rayP.FilterType = Enum.RaycastFilterType.Exclude
	rayP.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Vehicles") }
	local boxP = OverlapParams.new()
	boxP.FilterType = Enum.RaycastFilterType.Exclude
	boxP.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Vehicles") }
	local BAD = { "Road", "Lane", "Cross", "Stripe", "Line", "Parking", "Drive", "Rail", "Water", "Quay", "Curb", "Sidewalk", "Walk" }
	local walkOK = false -- nur fuer Orte ohne Gruenflaechen (breite Promenade)
	local function ground(pos)
		local r = workspace:Raycast(Vector3.new(pos.X, 80, pos.Z), Vector3.new(0, -100, 0), rayP)
		if not r or r.Position.Y < 0.5 or r.Position.Y > 1.4 or r.Instance == workspace.Terrain then
			return nil
		end
		for _, b in ipairs(BAD) do
			if r.Instance.Name:find(b) and not (walkOK and (b == "Sidewalk" or b == "Walk")) then
				return nil
			end
		end
		return r.Position.Y
	end
	local function fits(pos, normal)
		local right = normal:Cross(Vector3.yAxis)
		local g0 = ground(pos)
		if not g0 or not ground(pos + right * width / 2) or not ground(pos - right * width / 2) then
			return nil
		end
		-- auf der Promenade: rundherum genug Platz zum Vorbeigehen
		if walkOK and not (ground(pos + normal * 10) and ground(pos - normal * 10) and ground(pos + right * (width / 2 + 8)) and ground(pos - right * (width / 2 + 8))) then
			return nil
		end
		local cf = CFrame.lookAlong(Vector3.new(pos.X, g0 + 10, pos.Z), normal)
		for _, p in ipairs(workspace:GetPartBoundsInBox(cf, Vector3.new(width + 2, 18, 4), boxP)) do
			if p.CanCollide or p.Name:find("Palm") or p.Name:find("Frond") or p.Name:find("Leaf") or p.Name:find("Tree") then
				return nil
			end
		end
		return g0
	end
	-- Hauptachsen: {Mittelpunkt, Strassenrichtung, Name}
	local spots = {
		{ Vector3.new(-640, 0, 0), Vector3.xAxis, "Boulevard Coconut Grove" },
		{ Vector3.new(140, 0, -600), Vector3.zAxis, "Boulevard Downtown Sued" },
		{ Vector3.new(140, 0, 640), Vector3.zAxis, "Boulevard Richtung Hafen" },
		{ Vector3.new(1520, 0, 0), Vector3.xAxis, "Brueckenende South Beach", true },
	}
	local n = 0
	for _, s in ipairs(spots) do
		local done = false
		walkOK = s[4] == true
		for _, off in ipairs(walkOK and { 48, 56, 64, 72 } or { 36, 42, 48, 30, 56, 64, 72, 84, 96 }) do
			for shift = 0, 260, 10 do
				for _, sh in ipairs({ shift, -shift }) do
					for _, side in ipairs({ 1, -1 }) do
						if not done then
							local across = s[2]:Cross(Vector3.yAxis) * side
							local pos = s[1] + s[2] * sh + across * off
							local normal = -across -- Werbeflaeche schaut zur Strasse
							local g0 = fits(pos, normal)
							if g0 then
								local b = proto:Clone()
								b.Name = "Billboard"
								local scr = b.Screen
								local want = CFrame.lookAlong(Vector3.new(pos.X, g0 + liftY, pos.Z), normal)
								b:PivotTo(want * scr.CFrame:Inverse() * b:GetPivot())
								b.Parent = folder
								n += 1
								done = true
								table.insert(report, string.format("Tafel %s (%.0f, %.0f)", s[3], pos.X, pos.Z))
							end
						end
					end
				end
			end
		end
		if not done then
			table.insert(report, "kein Platz: " .. s[3])
		end
	end
	proto:Destroy()
	return table.concat(report, " | ")
end
