-- Schritt 53: Lange Lichtstreifen an bestehenden Gebaeuden werden zu einzelnen Fensterfeldern.
-- Jedes Feld schaltet der Tag-Nacht-Regler (Tag NightWindow) unabhaengig: mal Licht an, mal aus.
-- Die alten Streifen liegen in ServerStorage.Backup_Windows53 (Attribut OrigPath, OrigTags). Idempotent: Neue Felder
-- heissen "WindowPane" und werden nicht erneut geteilt; bereits gesicherte Streifen werden nicht angefasst.
return function()
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local backup = ServerStorage:FindFirstChild("Backup_Windows53") or Instance.new("Folder")
	backup.Name = "Backup_Windows53"
	backup.Parent = ServerStorage
	local rng = Random.new(5300)
	local MAX_PANES = 3
	local strips = {}
	for _, p in ipairs(CollectionService:GetTagged("NightWindow")) do
		if p:IsA("BasePart") and p.Name == "LitWindow" and p:IsDescendantOf(workspace) and not p:FindFirstAncestor("CityDense") and math.max(p.Size.X, p.Size.Z) > 12 then
			table.insert(strips, p)
		end
	end
	local made = 0
	for n, p in ipairs(strips) do
		local alongX = p.Size.X >= p.Size.Z
		local len = alongX and p.Size.X or p.Size.Z
		local bay = rng:NextNumber(6.5, 8.5)
		local slots = math.floor(len / bay)
		local count = math.min(MAX_PANES, rng:NextInteger(1, math.max(1, math.min(slots, MAX_PANES))))
		local used = {}
		for _ = 1, count do
			local s = rng:NextInteger(1, math.max(1, slots))
			if not used[s] then
				used[s] = true
				local off = -len / 2 + (s - 0.5) * (len / math.max(1, slots))
				local q = p:Clone()
				q.Name = "WindowPane"
				q.Size = alongX and Vector3.new(bay - 2, p.Size.Y, p.Size.Z) or Vector3.new(p.Size.X, p.Size.Y, bay - 2)
				q.CFrame = p.CFrame * (alongX and CFrame.new(off, 0, 0) or CFrame.new(0, 0, off))
				q.Transparency = 1
				q.Parent = p.Parent
				CollectionService:AddTag(q, "NightWindow")
				made += 1
			end
		end
		p:SetAttribute("OrigPath", p:GetFullName())
		p:SetAttribute("OrigTags", "NightWindow")
		CollectionService:RemoveTag(p, "NightWindow")
		p.Parent = backup
		if n % 300 == 0 then
			task.wait()
		end
	end
	return string.format("%d Lichtstreifen in %d einzelne Fenster geteilt", #strips, made)
end
