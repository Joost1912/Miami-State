-- Schritt 88: Automatische Map-Korrektur.
-- * Gebaeude, die in eine Fahrbahn ragen, werden zurueckgesetzt (Zufahrtsrampen zaehlen nicht).
-- * Ineinander steckende Gebaeude werden auseinandergeschoben, notfalls das neuere entfernt.
-- * Palmen und Baeume, die in Gebaeuden stecken, werden entfernt. Schwebende Deko wird auf den Boden gesetzt.
-- Alles Entfernte liegt in ServerStorage.Backup_Update9.
return function()
	local CollectionService = game:GetService("CollectionService")
	local HttpService = game:GetService("HttpService")
	local ServerStorage = game:GetService("ServerStorage")
	local map = workspace.Map
	local backup = ServerStorage.Backup_Update9
	local D = HttpService:JSONDecode(ServerStorage.NewCityData.Value)
	local XS, ZS, HX, HZ = D.XS, D.ZS, D.HX, D.HZ
	local report = {}

	local function stash(inst)
		local all = inst:GetDescendants()
		table.insert(all, inst)
		for _, d in ipairs(all) do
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
	local IGNORE = { DriveRamp = 1, Driveway = 1, DriveFront = 1, DriveRear = 1, DriveStaff = 1, DriveVisitor = 1, EMSDrive = 1, GasDrive = 1, GasRamp = 1 }
	local function extent(m)
		local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 0.9 and p.Size.Y > 0.6 and not IGNORE[p.Name] then
				local c, s = p.CFrame, p.Size
				local e = Vector3.new(
					math.abs(c.XVector.X) * s.X + math.abs(c.YVector.X) * s.Y + math.abs(c.ZVector.X) * s.Z,
					0,
					math.abs(c.XVector.Z) * s.X + math.abs(c.YVector.Z) * s.Y + math.abs(c.ZVector.Z) * s.Z
				) / 2
				mn, mx = mn:Min(c.Position - e), mx:Max(c.Position + e)
			end
		end
		return mn, mx
	end
	local function hasGameplay(m)
		for _, d in ipairs(m:GetDescendants()) do
			if #CollectionService:GetTags(d) > 0 then
				return true
			end
		end
		return #CollectionService:GetTags(m) > 0
	end
	-- Fahrbahnbaender
	local bands = {}
	for i = 1, 7 do
		table.insert(bands, { axis = "X", a = XS[i] - HX[i], b = XS[i] + HX[i], lo = ZS[1] - HZ[1], hi = ZS[7] + HZ[7], skip = i == 2 and { 280, 560 } or nil })
		table.insert(bands, { axis = "Z", a = ZS[i] - HZ[i], b = ZS[i] + HZ[i], lo = XS[1] - HX[1], hi = XS[7] + HX[7] })
	end
	local function intrusion(mn, mx)
		for _, bd in ipairs(bands) do
			local c0, c1, o0, o1 = mn.X, mx.X, mn.Z, mx.Z
			if bd.axis == "Z" then
				c0, c1, o0, o1 = mn.Z, mx.Z, mn.X, mx.X
			end
			local skip = bd.skip and o0 >= bd.skip[1] - 1 and o1 <= bd.skip[2] + 1
			if not skip and c1 > bd.a + 0.5 and c0 < bd.b - 0.5 and o1 > bd.lo and o0 < bd.hi then
				-- Richtung weg von der Strassenmitte
				local mid = (bd.a + bd.b) / 2
				local center = (c0 + c1) / 2
				local push = center >= mid and (bd.b + 1 - c0) or (bd.a - 1 - c1)
				return bd.axis, push
			end
		end
	end

	local movable = {}
	for _, fn in ipairs({ "Buildings", "VariedBuildings", "CityInfill", "Infill" }) do
		local f = map:FindFirstChild(fn)
		for _, c in ipairs(f and f:GetChildren() or {}) do
			if c:IsA("Model") and not hasGameplay(c) then
				table.insert(movable, c)
			end
		end
	end
	-- 1) Strassen frei machen
	local fixed, removed = 0, 0
	for _, m in ipairs(movable) do
		local mn, mx = extent(m)
		if mn.X < 1e8 then
			local axis, push = intrusion(mn, mx)
			if axis and math.abs(push) < 30 then
				local d = axis == "X" and Vector3.new(push, 0, 0) or Vector3.new(0, 0, push)
				m:PivotTo(m:GetPivot() + d)
				local mn2, mx2 = extent(m)
				if intrusion(mn2, mx2) then
					m:PivotTo(m:GetPivot() - d)
					stash(m)
					removed += 1
					table.insert(report, "entfernt (Strasse): " .. m.Name)
				else
					fixed += 1
					table.insert(report, string.format("verschoben %.1f: %s", push, m.Name))
				end
			elseif axis then
				stash(m)
				removed += 1
				table.insert(report, "entfernt (Strasse): " .. m.Name)
			end
		end
	end
	task.wait()
	-- 2) Ueberlappende Gebaeude
	local all = {}
	for _, fn in ipairs({ "Buildings", "VariedBuildings", "CityInfill", "Infill", "Neighborhood" }) do
		local f = map:FindFirstChild(fn)
		for _, c in ipairs(f and f:GetChildren() or {}) do
			if c:IsA("Model") and c.Parent then
				local mn, mx = extent(c)
				-- nur Gebaeude vergleichen (Palmenkronen und Baeume sind keine Gebaeude)
				if mn.X < 1e8 and (mx.X - mn.X) * (mx.Z - mn.Z) > 300 and c.Name ~= "Palm" and c.Name ~= "Tree" then
					table.insert(all, { m = c, mn = mn, mx = mx, rank = (fn == "Buildings" or fn == "Neighborhood") and 0 or 1 })
				end
			end
		end
	end
	for _, s in ipairs(map.Sites:GetChildren()) do
		for _, c in ipairs(s:GetChildren()) do
			if c:IsA("Model") then
				local mn, mx = extent(c)
				if mn.X < 1e8 then
					table.insert(all, { m = c, mn = mn, mx = mx, rank = -1 })
				end
			end
		end
	end
	local overl = 0
	for i = 1, #all do
		for j = i + 1, #all do
			local a, b = all[i], all[j]
			if a.m.Parent and b.m.Parent and a.m ~= b.m and not a.m:IsAncestorOf(b.m) and not b.m:IsAncestorOf(a.m) then
				local ox = math.min(a.mx.X, b.mx.X) - math.max(a.mn.X, b.mn.X)
				local oz = math.min(a.mx.Z, b.mx.Z) - math.max(a.mn.Z, b.mn.Z)
				-- kleine Ueberschneidungen bis 6 Studs sind aneinander gebaute Fassaden, kein Fehler
				if ox > 6 and oz > 6 and a.m.Parent ~= backup and b.m.Parent ~= backup then
					-- das weniger wichtige Gebaeude weicht aus
					local loser, other = a, b
					if a.rank < b.rank then
						loser, other = b, a
					end
					if loser.rank >= 0 and not hasGameplay(loser.m) then
						local lc, oc = (loser.mn + loser.mx) / 2, (other.mn + other.mx) / 2
						local d
						if ox < oz then
							d = Vector3.new((lc.X >= oc.X and 1 or -1) * (ox + 1.5), 0, 0)
						else
							d = Vector3.new(0, 0, (lc.Z >= oc.Z and 1 or -1) * (oz + 1.5))
						end
						loser.m:PivotTo(loser.m:GetPivot() + d)
						local mn2, mx2 = extent(loser.m)
						local bad = intrusion(mn2, mx2)
						for _, o in ipairs(all) do
							if not bad and o ~= loser and o.m.Parent and o.m ~= other.m then
								local x2 = math.min(mx2.X, o.mx.X) - math.max(mn2.X, o.mn.X)
								local z2 = math.min(mx2.Z, o.mx.Z) - math.max(mn2.Z, o.mn.Z)
								if x2 > 3 and z2 > 3 then
									bad = true
								end
							end
						end
						if bad then
							loser.m:PivotTo(loser.m:GetPivot() - d)
							stash(loser.m)
							table.insert(report, "entfernt (Ueberlappung): " .. loser.m.Name)
						else
							loser.mn, loser.mx = mn2, mx2
							table.insert(report, string.format("auseinander %.0f: %s", d.Magnitude, loser.m.Name))
						end
						overl += 1
					end
				end
			end
		end
		if i % 40 == 0 then
			task.wait()
		end
	end
	task.wait()
	-- 3) Pflanzen und Laternen in Gebaeuden
	local params = OverlapParams.new()
	params.RespectCanCollide = false
	local greens = 0
	local houses = {}
	for _, e in ipairs(all) do
		if e.m.Parent then
			table.insert(houses, e)
		end
	end
	for _, fn in ipairs({ "CityGreen", "StreetProps", "CityInfill", "BayfrontPark", "GasBlock", "Harbor" }) do
		local f = map:FindFirstChild(fn)
		for _, c in ipairs(f and f:GetChildren() or {}) do
			if (c.Name == "Palm" or c.Name == "Tree") and c:IsA("Model") then
				local p = c:GetPivot().Position
				for _, h in ipairs(houses) do
					if h.m ~= c and h.m.Parent ~= backup and p.X > h.mn.X + 0.5 and p.X < h.mx.X - 0.5 and p.Z > h.mn.Z + 0.5 and p.Z < h.mx.Z - 0.5 then
						stash(c)
						greens += 1
						break
					end
				end
				if c.Parent and fn == "CityInfill" and c.Name == "Palm" and p.X < -399 and p.X > -403 and p.Z > 300 and p.Z < 420 then
					stash(c)
					greens += 1
				end
			end
		end
	end
	-- 4) Schwebende Deko auf den Boden
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { map.Roads, map.Blocks, workspace.Terrain }
	local grounded = 0
	for _, fn in ipairs({ "StreetProps", "CityGreen", "Gameplay" }) do
		local f = map:FindFirstChild(fn)
		for _, c in ipairs(f and f:GetChildren() or {}) do
			if c:IsA("Model") and #CollectionService:GetTags(c) == 0 then
				local low = math.huge
				for _, p in ipairs(c:GetDescendants()) do
					if p:IsA("BasePart") and p.Transparency < 0.9 then
						low = math.min(low, p.Position.Y - p.Size.Y / 2)
					end
				end
				local pv = c:GetPivot().Position
				if low < math.huge and low < 30 then
					local hit = workspace:Raycast(Vector3.new(pv.X, low + 0.5, pv.Z), Vector3.new(0, -12, 0), rp)
					if hit and low - hit.Position.Y > 0.6 then
						c:PivotTo(c:GetPivot() - Vector3.new(0, low - hit.Position.Y, 0))
						grounded += 1
					end
				end
			end
		end
	end
	table.insert(report, 1, string.format("Strasse: %d verschoben, %d entfernt | Ueberlappungen: %d | Pflanzen in Gebaeuden: %d | schwebende Deko: %d", fixed, removed, overl, greens, grounded))
	return table.concat(report, "\n")
end
