-- Schritt 89: Gepruefte Store-Modelle (ohne Skripte) fuer mehr Abwechslung:
-- * "Modern Deutsches Building" (Glasfassade) und "City Office Building" ersetzen einzelne Kastenbauten gleicher Groesse.
--   Nie zwei gleiche nebeneinander, nie auf Grundstuecken mit Spielpunkten.
-- * Hydranten an den Blockecken.
-- Ersetzte Gebaeude liegen in ServerStorage.Backup_Update9.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local map = workspace.Map
	local q = ServerStorage.Quarantine
	local assets = ServerStorage.CityAssets
	local backup = ServerStorage.Backup_Update9
	local D = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	local G = 0.8

	local function clean(src)
		local m = src:Clone()
		if m:IsA("Folder") then
			local mm = Instance.new("Model")
			for _, k in ipairs(m:GetChildren()) do
				k.Parent = mm
			end
			m = mm
		end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("JointInstance") or d:IsA("Seat") then
				d:Destroy()
			end
		end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanTouch = true, false
			end
		end
		-- auf Boden und Mitte normieren
		local cf, s = m:GetBoundingBox()
		m.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, s.Y / 2, 0))
		m:SetAttribute("W", s.X)
		m:SetAttribute("D", s.Z)
		m:SetAttribute("H", s.Y)
		return m
	end
	-- Vorlagen dauerhaft in CityAssets ablegen
	local B = assets.Buildings
	for _, e in ipairs({ { "Bld_ST4", "GlassResidence" }, { "Bld_Office", "GlassOffice" } }) do
		if not B:FindFirstChild(e[2]) and q:FindFirstChild(e[1]) then
			local m = clean(q[e[1]])
			m.Name = e[2]
			m:PivotTo(CFrame.new(0, 0, 0))
			m.Parent = B
		end
	end
	local P = assets.Props
	if not P:FindFirstChild("Hydrant") and q:FindFirstChild("Prop_Hydrant") then
		local h = clean(q.Prop_Hydrant)
		-- nur der eigentliche Hydrant (Paket enthaelt mehrere nebeneinander)
		local parts = {}
		for _, d in ipairs(h:GetDescendants()) do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
		table.sort(parts, function(a, b)
			return a.Position.Z < b.Position.Z
		end)
		local first = parts[1].Position.Z
		for _, d in ipairs(parts) do
			if d.Position.Z > first + 4 then
				d:Destroy()
			end
		end
		local cf, s = h:GetBoundingBox()
		h.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, s.Y / 2, 0))
		h.Name = "Hydrant"
		h:PivotTo(CFrame.new())
		h.Parent = P
	end

	-- Licht-Tags (Fenster bei Nacht) sind keine Spielpunkte
	local LIGHT = { NightWindow = true, NightAccent = true, StreetLamp = true }
	local function gameplayTag(x)
		for _, t in ipairs(CollectionService:GetTags(x)) do
			if not LIGHT[t] then
				return true
			end
		end
		return false
	end
	local function hasGameplay(m)
		if gameplayTag(m) then
			return true
		end
		for _, d in ipairs(m:GetDescendants()) do
			if gameplayTag(d) then
				return true
			end
		end
		return false
	end
	-- Kandidaten: alte Kastenbauten (Tower/Apartments/Commercial/Mixed) ohne Spielpunkte
	local cands = {}
	for _, m in ipairs(map.Buildings:GetChildren()) do
		if m:IsA("Model") and (m.Name:match("^Apartments_") or m.Name:match("^Commercial_") or m.Name:match("^Mixed_")) and not hasGameplay(m) then
			local cf, s = m:GetBoundingBox()
			if s.Y < 160 then
				table.insert(cands, { m = m, c = cf.Position, s = s })
			end
		end
	end
	table.sort(cands, function(a, b)
		return a.c.X * 7 + a.c.Z < b.c.X * 7 + b.c.Z
	end)
	local placed, used = 0, {}
	local report = {}
	local function nearSame(name, p)
		for _, u in ipairs(used) do
			if u.n == name and (u.p - p).Magnitude < 260 then
				return true
			end
		end
		return false
	end
	local plan = { "GlassResidence", "GlassOffice" }
	local k = 0
	for _, c in ipairs(cands) do
		if placed >= 10 then
			break
		end
		k += 1
		local name = plan[(k % 2) + 1]
		local t = B:FindFirstChild(name)
		if t then
			local w, d = t:GetAttribute("W"), t:GetAttribute("D")
			-- auf die Grundflaeche skalieren (0.6 bis 1.1), eine Drehung um 90 Grad erlaubt
			local k0 = math.min((c.s.X + 2) / w, (c.s.Z + 2) / d)
			local k90 = math.min((c.s.X + 2) / d, (c.s.Z + 2) / w)
			local yaw, kk = 0, k0
			if k90 > k0 then
				yaw, kk = 90, k90
			end
			kk = math.min(kk, 1.1)
			if kk >= 0.6 and not nearSame(name, c.c) then
				local n = t:Clone()
				n:ScaleTo(kk)
				n.Name = "Store_" .. name
				-- Front zur naechsten Strasse ausrichten
				local nearest, best = 0, math.huge
				for _, x in ipairs(D.XS) do
					if math.abs(c.c.X - x) < best then
						best, nearest = math.abs(c.c.X - x), (c.c.X > x and -90 or 90)
					end
				end
				for _, z in ipairs(D.ZS) do
					if math.abs(c.c.Z - z) < best then
						best, nearest = math.abs(c.c.Z - z), (c.c.Z > z and 180 or 0)
					end
				end
				n:PivotTo(CFrame.new(c.c.X, G, c.c.Z) * CFrame.Angles(0, math.rad(yaw == 90 and 90 or 0), 0))
				local old = c.m
				local all = old:GetDescendants()
				table.insert(all, old)
				old.Parent = backup
				n.Parent = map.Buildings
				table.insert(used, { n = name, p = c.c })
				placed += 1
				table.insert(report, string.format("%s -> %s (%.0f,%.0f)", old.Name, name, c.c.X, c.c.Z))
			end
		end
	end
	task.wait()

	-- Hydranten an allen Blockecken (auf dem Gehweg, nicht auf Zufahrten)
	local old = map:FindFirstChild("Hydrants")
	if old then
		old:Destroy()
	end
	local hf = Instance.new("Folder")
	hf.Name = "Hydrants"
	local hyd = P:FindFirstChild("Hydrant")
	local hn = 0
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { map.Blocks }
	local XS, ZS, HX, HZ = D.XS, D.ZS, D.HX, D.HZ
	if hyd then
		for c = 1, 6 do
			for r = 1, 6 do
				local x = XS[c] + HX[c] + 5
				local z = ZS[r] + HZ[r] + 9
				local hit = workspace:Raycast(Vector3.new(x, 20, z), Vector3.new(0, -30, 0), rp)
				if hit and hit.Instance.Name:match("Sidewalk") then
					local h = hyd:Clone()
					h:PivotTo(CFrame.new(x, hit.Position.Y, z))
					h.Parent = hf
					hn += 1
				end
			end
		end
	end
	hf.Parent = map
	table.insert(report, 1, string.format("%d Gebaeude ersetzt, %d Hydranten", placed, hn))
	return table.concat(report, "\n")
end
