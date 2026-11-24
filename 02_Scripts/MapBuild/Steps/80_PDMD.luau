-- Schritt 80: Neues Aussenbild fuer Polizei und Krankenhaus. Raeume, Tueren, Terminals und Spawnpunkte bleiben unveraendert.
-- Polizei: dunkle Marine-Fassade, heller Naturstein, blaue Lichtbaender. Krankenhaus: weiss-petrol, rotes Kreuz, Notaufnahme, Heliport.
-- Originale liegen in ServerStorage.Backup_Update7.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local DECOR = { decor = true }
	local G = 0.8
	local map = workspace.Map
	local backup = ServerStorage.Backup_Update7
	local rng = Random.new(8000)

	local function keepCopy(model, name)
		if backup:FindFirstChild(name) then
			return
		end
		local c = model:Clone()
		local all = c:GetDescendants()
		table.insert(all, c)
		for _, d in ipairs(all) do
			local tags = CollectionService:GetTags(d)
			if #tags > 0 then
				d:SetAttribute("OrigTags", table.concat(tags, ","))
				for _, t in ipairs(tags) do
					CollectionService:RemoveTag(d, t)
				end
			end
		end
		c.Name = name
		c.Parent = backup
	end
	local function bounds(model)
		local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 0.95 then
				local c, s = p.CFrame, p.Size
				local e = Vector3.new(
					math.abs(c.XVector.X) * s.X + math.abs(c.YVector.X) * s.Y + math.abs(c.ZVector.X) * s.Z,
					math.abs(c.XVector.Y) * s.X + math.abs(c.YVector.Y) * s.Y + math.abs(c.ZVector.Y) * s.Z,
					math.abs(c.XVector.Z) * s.X + math.abs(c.YVector.Z) * s.Y + math.abs(c.ZVector.Z) * s.Z
				) / 2
				mn, mx = mn:Min(c.Position - e), mx:Max(c.Position + e)
			end
		end
		return mn, mx
	end
	-- Nur die aeussere Huelle umfaerben: Teile am Rand der Gebaeudebox oder auf dem Dach
	local function skin(model, rules)
		if model:GetAttribute("Skinned") then
			return 0
		end
		local mn, mx = bounds(model)
		local n = 0
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 0.5 and p.Material ~= M.Glass and p.Material ~= M.Neon then
				local c, h = p.Position, p.Size.Magnitude / 2
				local atEdge = c.X - h < mn.X + 2.5 or c.X + h > mx.X - 2.5 or c.Z - h < mn.Z + 2.5 or c.Z + h > mx.Z - 2.5
				local onRoof = c.Y > mx.Y - 12 and math.max(p.Size.X, p.Size.Z) > 12
				if (atEdge or onRoof) and math.max(p.Size.X, p.Size.Y, p.Size.Z) > 3 then
					local col = p.Color
					local v = math.max(col.R, col.G, col.B)
					local red = col.R > col.G * 1.22 and col.R > col.B * 1.22
					if onRoof and v > 0.55 then
						p.Color = rules.Roof
						n += 1
					elseif red then
						p.Color, p.Material = rules.Brick, rules.BrickMat
						n += 1
					elseif v > 0.78 then
						p.Color = rules.Light
						n += 1
					elseif v < 0.35 and rules.Dark then
						p.Color = rules.Dark
						n += 1
					end
				end
			end
		end
		model:SetAttribute("Skinned", true)
		return n
	end
	local function kit(parent)
		local B = {}
		function B.box(name, x0, x1, y0, y1, z0, z1, color, mat, o)
			return Kit.part(parent, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, mat or M.SmoothPlastic, o)
		end
		function B.text(name, x, y, z, w, h, text, bg, fg, font)
			-- Vorderseite zur Strasse (+Z): Teil um 180 Grad gedreht, damit die SurfaceGui sicher sichtbar ist
			local p = Kit.part(parent, name, Vector3.new(w, h, 0.25), CFrame.new(x, y, z) * CFrame.Angles(0, math.pi, 0), bg or Color3.new(), M.SmoothPlastic, DECOR)
			if not bg then
				p.Transparency = 1
			end
			local g = Instance.new("SurfaceGui")
			g.Face = Enum.NormalId.Front
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = 24
			g.MaxDistance = 320
			g.LightInfluence = 0.15
			g.Parent = p
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(0.96, 0.84)
			t.Position = UDim2.fromScale(0.02, 0.08)
			t.Font = font or Enum.Font.GothamBlack
			t.TextScaled = true
			t.TextColor3 = fg
			t.Text = text
			t.Parent = g
			return p
		end
		function B.planter(x, z, w)
			B.box("Planter", x - w / 2, x + w / 2, G, G + 2, z - 2, z + 2, rgb(70, 74, 82), M.Concrete)
			B.box("PlanterSoil", x - w / 2 + 0.3, x + w / 2 - 0.3, G + 2, G + 2.08, z - 1.7, z + 1.7, rgb(70, 52, 38), M.Ground, DECOR)
			for i = 1, math.floor(w / 2.4) do
				local b = Kit.part(parent, "Shrub", Vector3.one * rng:NextNumber(2.2, 3), CFrame.new(x - w / 2 + i * 2.4 - 0.9, G + 3.1, z), rgb(48, 108, 62), M.Grass, DECOR)
				b.Shape = Enum.PartType.Ball
			end
		end
		function B.flag(x, z, color, color2)
			B.box("FlagBase", x - 1, x + 1, G, G + 0.8, z - 1, z + 1, rgb(90, 94, 100), M.Concrete)
			local pole = Kit.part(parent, "FlagPole", Vector3.new(32, 0.45, 0.45), CFrame.new(x, G + 16, z) * CFrame.Angles(0, 0, math.rad(90)), rgb(210, 212, 216), M.Metal)
			pole.Shape = Enum.PartType.Cylinder
			B.box("Flag", x + 0.25, x + 7.2, G + 26.5, G + 31, z - 0.05, z + 0.05, color, M.Fabric, DECOR)
			B.box("FlagStripe", x + 0.25, x + 7.2, G + 28, G + 29.5, z - 0.07, z + 0.07, color2, M.Fabric, DECOR)
		end
		return B
	end

	---------------------------------------------------------------------------------------------------------------------
	-- POLIZEI
	---------------------------------------------------------------------------------------------------------------------
	local pdSite = map.Sites.Polizei
	local hq = pdSite.Assets45:FindFirstChild("PoliceHQ")
	keepCopy(hq, "Old_PoliceHQ")
	local pdN = skin(hq, { Roof = rgb(52, 58, 68), Brick = rgb(214, 208, 196), BrickMat = M.Limestone, Light = rgb(30, 42, 66), Dark = rgb(22, 30, 46) })
	local bld = pdSite.PoliceStation:FindFirstChild("Building")
	if bld then
		pdN += skin(bld, { Roof = rgb(52, 58, 68), Brick = rgb(214, 208, 196), BrickMat = M.Limestone, Light = rgb(30, 42, 66), Dark = rgb(22, 30, 46) })
	end
	local oldP = pdSite:FindFirstChild("NewFacade")
	if oldP then
		oldP:Destroy()
	end
	local pd = Instance.new("Folder")
	pd.Name = "NewFacade"
	local p = kit(pd)
	local mn, mx = bounds(hq)
	local FZ = mx.Z + 0.25
	local BLUE, WHITE = rgb(40, 130, 255), Color3.new(1, 1, 1)
	local CX = (mn.X + math.min(mx.X, 40)) / 2
	-- Schriftzug und Lichtbaender
	-- Schriftzug am vorhandenen Vordach austauschen
	for _, d in ipairs(hq:GetDescendants()) do
		if d:IsA("TextLabel") then
			if string.find(string.upper(d.Text), "POLICE DEPARTMENT", 1, true) then
				d.Text = "MIAMI STATE POLICE"
				d.TextColor3 = WHITE
			elseif d.Text == "0000" then
				d.Text = "911"
				d.TextColor3 = WHITE
			end
		end
	end
	-- Aussenwaende: dunkle Bildtexturen raus, klare Marine-/Natursteinflaechen
	for _, part in ipairs(hq:GetDescendants()) do
		if part:IsA("BasePart") and part.Material == M.Concrete and part.BrickColor.Name == "Smoky grey" and part.Size.Magnitude > 12 then
			for _, tx in ipairs(part:GetChildren()) do
				if tx:IsA("Texture") then
					tx:Destroy()
				end
			end
			if part.Position.X < -12 then
				part.Color = rgb(52, 76, 112)
			else
				part.Color, part.Material = rgb(214, 208, 196), M.Limestone
			end
		end
	end
	-- Fassadenfarben aufhellen: Marine statt fast schwarz
	for _, root in ipairs({ hq, bld }) do
		if root then
			for _, part in ipairs(root:GetDescendants()) do
				if part:IsA("BasePart") then
					if part.Color == rgb(30, 42, 66) then
						part.Color = rgb(58, 86, 128)
					elseif part.Color == rgb(22, 30, 46) then
						part.Color = rgb(40, 60, 92)
					elseif part.Color == rgb(52, 58, 68) then
						part.Color = rgb(112, 120, 132)
					end
					-- grosse Aussenwaende: Backstein wird Naturstein, fast schwarze Flaechen werden Marine
					if part.Size.Y > 8 and math.max(part.Size.X, part.Size.Z) > 10 then
						local c = part.Color
						if part.Material == M.Brick or (c.R > c.G * 1.2 and c.R > c.B * 1.2) then
							part.Color, part.Material = rgb(214, 208, 196), M.Limestone
						elseif math.max(c.R, c.G, c.B) < 0.28 then
							part.Color = rgb(52, 76, 112)
						end
					end
				end
			end
		end
	end
	-- Vorplatz
	for _, e in ipairs({ { CX - 34, FZ + 7, 22 }, { CX + 34, FZ + 7, 22 } }) do
		p.planter(e[1], e[2], e[3])
	end
	for x = CX - 62, CX + 62, 10 do
		if math.abs(x - CX) > 16 then
			p.box("Bollard", x - 0.45, x + 0.45, G, G + 3, FZ + 13, FZ + 13.9, rgb(24, 32, 48), M.Metal)
			p.box("BollardLed", x - 0.47, x + 0.47, G + 2.5, G + 2.75, FZ + 12.98, FZ + 13.92, BLUE, M.Neon, DECOR)
		end
	end
	p.flag(CX - 14, FZ + 10, rgb(30, 70, 150), WHITE)
	p.flag(CX + 14, FZ + 10, rgb(214, 60, 60), WHITE)
	pd.Parent = pdSite
	task.wait()

	---------------------------------------------------------------------------------------------------------------------
	-- KRANKENHAUS
	---------------------------------------------------------------------------------------------------------------------
	local mdSite = map.Sites.Krankenhaus
	local mg = mdSite.Assets49:FindFirstChild("MiamiGeneral")
	keepCopy(mg, "Old_MiamiGeneral")
	local RULES = { Roof = rgb(214, 218, 220), Brick = rgb(240, 242, 242), BrickMat = M.SmoothPlastic, Light = rgb(242, 244, 244) }
	local mdN = skin(mg, RULES)
	local mb = mdSite.Hospital:FindFirstChild("Building")
	if mb then
		mdN += skin(mb, RULES)
	end
	local oldM = mdSite:FindFirstChild("NewFacade")
	if oldM then
		oldM:Destroy()
	end
	local md = Instance.new("Folder")
	md.Name = "NewFacade"
	local h = kit(md)
	local a, b = bounds(mg)
	local Z2 = b.Z + 0.25
	local MX = (a.X + b.X) / 2
	local TEAL, RED = rgb(0, 140, 150), rgb(220, 40, 48)
	-- echte Vorderwand des Hauptgebaeudes per Strahl suchen (der Eingangsbereich ragt weit nach vorn)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { mg }
	local wallZ
	for _, x in ipairs({ MX - 45, MX + 45, MX - 55, MX + 55 }) do
		local hit = workspace:Raycast(Vector3.new(x, b.Y - 6, b.Z + 20), Vector3.new(0, 0, -(b.Z - a.Z) - 40), rp)
		if hit and (not wallZ or hit.Position.Z > wallZ) then
			wallZ = hit.Position.Z
		end
	end
	wallZ = (wallZ or Z2) + 0.2
	-- rote Fassadenteile werden Petrol, passend zum Krankenhaus
	for _, part in ipairs(mg:GetDescendants()) do
		if part:IsA("BasePart") and math.max(part.Size.X, part.Size.Y, part.Size.Z) > 5 then
			local c = part.Color
			if c.R > c.G * 1.5 and c.R > c.B * 1.5 then
				part.Color = TEAL
				for _, tx in ipairs(part:GetChildren()) do
					if tx:IsA("Texture") then
						tx:Destroy()
					end
				end
			end
		end
	end
	-- rote Kreuze links und rechts an der Hauptfassade
	for _, cxx in ipairs({ MX - 44, MX + 44 }) do
		local hit = workspace:Raycast(Vector3.new(cxx, b.Y - 7, b.Z + 20), Vector3.new(0, 0, -(b.Z - a.Z) - 40), rp)
		local cz = (hit and hit.Position.Z or wallZ) + 0.2
		h.box("CrossBack", cxx - 5, cxx + 5, b.Y - 12, b.Y - 2, cz, cz + 0.15, WHITE, M.SmoothPlastic, DECOR)
		h.box("Cross", cxx - 1.3, cxx + 1.3, b.Y - 11, b.Y - 3, cz + 0.15, cz + 0.3, RED, M.Neon, DECOR)
		h.box("Cross", cxx - 4, cxx + 4, b.Y - 8.3, b.Y - 5.7, cz + 0.15, cz + 0.3, RED, M.Neon, DECOR)
	end
	-- Heliport auf dem Dach
	local hx, hz = MX, a.Z + 30
	local pad = Kit.part(md, "Helipad", Vector3.new(0.4, 34, 34), CFrame.new(hx, b.Y + 0.25, hz) * CFrame.Angles(0, 0, math.rad(90)), rgb(60, 64, 72), M.Concrete, DECOR)
	pad.Shape = Enum.PartType.Cylinder
	h.box("HeliH", hx - 6, hx - 3.6, b.Y + 0.45, b.Y + 0.5, hz - 8, hz + 8, WHITE, M.SmoothPlastic, DECOR)
	h.box("HeliH", hx + 3.6, hx + 6, b.Y + 0.45, b.Y + 0.5, hz - 8, hz + 8, WHITE, M.SmoothPlastic, DECOR)
	h.box("HeliH", hx - 4, hx + 4, b.Y + 0.45, b.Y + 0.5, hz - 1.2, hz + 1.2, WHITE, M.SmoothPlastic, DECOR)
	md.Parent = mdSite
	return string.format("PD %d Teile neu gefaerbt (Box %.0f..%.0f / %.0f..%.0f), MD %d Teile (Box %.0f..%.0f / %.0f..%.0f)", pdN, mn.X, mx.X, mn.Z, mx.Z, mdN, a.X, b.X, a.Z, b.Z)
end
