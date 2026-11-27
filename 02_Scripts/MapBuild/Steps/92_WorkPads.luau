-- Schritt 92: Fahrzeugplaetze der Jobs (Tag "WorkVehiclePad", JobId) direkt neben das jeweilige Depot-Terminal legen.
-- Beim Stadtumbau (Schritt 62) wurden die Plaetze ueber die ganze Karte verteilt - Job-Fahrzeuge erschienen dadurch
-- hunderte Studs vom Depot entfernt. Alte Plaetze kommen ins Backup (mit Tags), die neuen liegen nebeneinander
-- auf freiem Hofpflaster ("Yard") mit der Ausfahrt zur freien Seite. Wiederholbar.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local Work = require(game:GetService("ReplicatedStorage").MiamiShared.Config.Work:Clone())
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local map = workspace.Map
	local backup = ServerStorage:FindFirstChild("Backup_Update11") or Instance.new("Folder")
	backup.Name = "Backup_Update11"
	backup.Parent = ServerStorage
	local COUNT = { Taxi = 3, Delivery = 3, Bus = 2, Trucker = 3, Mechanic = 2 }
	local LEN = { Taxi = 22, Delivery = 22, Bus = 30, Trucker = 26, Mechanic = 24 }
	local report = {}

	-- alte Plaetze sichern (inkl. Tags), eigener Ordner fuer die neuen
	for _, p in ipairs(CollectionService:GetTagged("WorkVehiclePad")) do
		if p:IsDescendantOf(map) and not (map:FindFirstChild("WorkPads") and p:IsDescendantOf(map.WorkPads)) then
			p:SetAttribute("OrigTags", table.concat(CollectionService:GetTags(p), ","))
			CollectionService:RemoveTag(p, "WorkVehiclePad")
			p.Parent = backup
		end
	end
	local old = map:FindFirstChild("WorkPads")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "WorkPads"
	folder.Parent = map

	local depots = {}
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:IsDescendantOf(map) and i:GetAttribute("InteractType") == "WorkDepot" then
			depots[i:GetAttribute("JobId")] = i:IsA("BasePart") and i.Position or i:GetPivot().Position
		end
	end

	local rayP = RaycastParams.new()
	rayP.FilterType = Enum.RaycastFilterType.Exclude
	local vehicles = workspace:FindFirstChild("Vehicles")
	rayP.FilterDescendantsInstances = { folder, vehicles }
	local boxP = OverlapParams.new()
	boxP.FilterType = Enum.RaycastFilterType.Exclude
	boxP.FilterDescendantsInstances = { folder, vehicles }
	local taken = {} -- bereits vergebene Flaechen (CFrame, Groesse)

	local function onYard(pos)
		local r = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -40, 0), rayP)
		return r and r.Instance.Name == "Yard" and math.abs(r.Position.Y - 0.8) < 0.3
	end
	-- Platz gueltig: alle Ecken auf Hofpflaster, nichts Festes im Fahrzeugvolumen, Abstand zu anderen Plaetzen
	local function valid(cf, len)
		for _, o in ipairs({ Vector3.zero, Vector3.new(-6, 0, -len / 2), Vector3.new(6, 0, -len / 2), Vector3.new(-6, 0, len / 2), Vector3.new(6, 0, len / 2) }) do
			if not onYard(cf * o) then
				return false
			end
		end
		for _, p in ipairs(workspace:GetPartBoundsInBox(cf + Vector3.new(0, 5, 0), Vector3.new(13, 9, len + 2), boxP)) do
			if p.CanCollide and p.Transparency < 1 then
				return false
			end
		end
		for _, t in ipairs(taken) do
			local rel = t[1]:PointToObjectSpace(cf.Position)
			if math.abs(rel.X) < 12.5 and math.abs(rel.Z) < (t[2] + len) / 2 + 1 then
				return false
			end
		end
		return true
	end
	-- Ausfahrt: die der vier Richtungen mit der laengsten freien Strecke vor dem Fahrzeug
	local function freeAhead(pos, dir)
		local r = workspace:Raycast(pos + Vector3.new(0, 3, 0), dir * 80, rayP)
		return r and (r.Position - pos).Magnitude or 80
	end

	local DIRS = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
	for jobId, n in pairs(COUNT) do
		local job = Work.Jobs and Work.Jobs[jobId] or Work[jobId]
		local depot = depots[jobId]
		if depot then
			local len = LEN[jobId]
			local color = job and job.Color or rgb(200, 200, 200)
			local placed = {}
			local function put(cf)
				local pad = Kit.part(folder, "VehiclePad", Vector3.new(11, 0.12, len), cf, color, M.SmoothPlastic, { decor = true })
				pad.Transparency = 0.55
				pad:SetAttribute("JobId", jobId)
				CollectionService:AddTag(pad, "WorkVehiclePad")
				for _, sx in ipairs({ -1, 1 }) do
					Kit.part(folder, "PadLine", Vector3.new(0.4, 0.14, len), cf * CFrame.new(sx * 6, 0.01, 0), rgb(240, 240, 240), M.SmoothPlastic, { decor = true })
				end
				table.insert(taken, { cf, len })
				table.insert(placed, cf)
			end
			-- erster Platz: naechste gueltige Stelle zum Terminal (mind. 12 Studs Abstand), Reihe daneben
			local first
			for r = 16, 110, 4 do
				for a = 0, 345, 15 do
					local c = Vector3.new(depot.X + math.cos(math.rad(a)) * r, 0.86, depot.Z + math.sin(math.rad(a)) * r)
					for _, axis in ipairs({ Vector3.zAxis, Vector3.xAxis }) do
						local cf = CFrame.lookAlong(c, axis)
						if valid(cf, len) then
							-- Blickrichtung zur freien Seite
							local best, bestD = axis, -1
							for _, d in ipairs({ axis, -axis }) do
								local f = freeAhead(c, d)
								if f > bestD then
									best, bestD = d, f
								end
							end
							first = CFrame.lookAlong(c, best)
							break
						end
					end
					if first then
						break
					end
				end
				if first then
					break
				end
			end
			if first then
				put(first)
				local side = first.RightVector * 14
				local k = 1
				while #placed < n and k <= 6 do
					for _, s in ipairs({ 1, -1 }) do
						local cf = first + side * k * s
						if #placed < n and valid(cf, len) then
							put(cf)
						end
					end
					k += 1
				end
				-- Reihe zu kurz: weitere Plaetze in gleicher Ausrichtung in der Naehe
				for r = 16, 80, 4 do
					for a = 0, 345, 15 do
						if #placed < n then
							local cf = CFrame.lookAlong(Vector3.new(depot.X + math.cos(math.rad(a)) * r, 0.86, depot.Z + math.sin(math.rad(a)) * r), first.LookVector)
							if valid(cf, len) then
								put(cf)
							end
						end
					end
				end
			end
			table.insert(report, string.format("%s %d/%d (%.0f Studs)", jobId, #placed, n, first and (first.Position - depot) .Magnitude or -1))
		else
			table.insert(report, jobId .. " ohne Depot")
		end
	end
	return "Job-Fahrzeugplaetze: " .. table.concat(report, ", ")
end
