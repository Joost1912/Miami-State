-- Schritt 81: Apotheke, Elektronik, Sport-, Buch-, Blumen-, Spielwaren- und Surfladen entfernen.
-- Eingaenge, Schilder und Kassen wandern nach ServerStorage.Backup_Update7. Die Gebaeude selbst bleiben stehen.
return function()
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local map = workspace.Map
	local backup = ServerStorage.Backup_Update7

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

	local NAMES = {}
	for _, n in ipairs({ "CAREPLUS PHARMACY", "VOLT ELECTRONICS", "PRO SPORTS", "BOOK NOOK", "BAYSIDE BOOKS", "FLOWER SHOP", "FLORIDA FLOWERS", "TOY BOX", "SURF & SUN" }) do
		NAMES[n] = true
	end
	local SHOPIDS = { Pharmacy = 1, Electronics = 1, Sports = 1, Books = 1, Florist = 1, Toys = 1, Surf = 1 }

	local doors = 0
	for _, e in ipairs(CollectionService:GetTagged("StoreEntrance")) do
		if e:IsDescendantOf(map) and NAMES[e:GetAttribute("StoreName") or ""] then
			stash(e)
			doors += 1
		end
	end
	local signs = 0
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("TextLabel") and NAMES[string.upper(d.Text)] then
			local part = d:FindFirstAncestorWhichIsA("BasePart")
			if part and part:IsDescendantOf(map) then
				-- nur echte Schilder entfernen, nie eine Hauswand mit aufgesetztem Text
				if part.Name == "StoreSign" or math.min(part.Size.X, part.Size.Y, part.Size.Z) < 0.6 then
					stash(part)
				else
					local g = d:FindFirstAncestorWhichIsA("SurfaceGui")
					if g then
						stash(g)
					end
				end
				signs += 1
			end
		end
	end
	local regs = 0
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:IsDescendantOf(map) and i:GetAttribute("InteractType") == "Shop" and SHOPIDS[i:GetAttribute("ShopId") or ""] then
			stash(i)
			regs += 1
		end
	end
	local left = {}
	for _, e in ipairs(CollectionService:GetTagged("StoreEntrance")) do
		if e:IsDescendantOf(map) then
			table.insert(left, tostring(e:GetAttribute("StoreName")))
		end
	end
	table.sort(left)
	return string.format("%d Eingaenge, %d Schilder, %d Kassen entfernt. Uebrig: %s", doors, signs, regs, table.concat(left, ", "))
end
