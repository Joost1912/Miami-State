-- Schritt 40 (Update 4): Gastronomie aus der Welt entfernen.
-- * Imbisswagen (Downtown) -> ServerStorage.Backup_Update4 (nicht geloescht).
-- * Kassen der Cafes, Baeckerei, Diner, Cuban Cafe sowie Maison Azure, Bayfront Kitchen, Skyline 52: keine Interaktion mehr
--   (Tag "Interactable" weg, Originalwerte als Attribute gemerkt). Gebaeude/Innenraeume bleiben stehen.
-- * Bueros der geschlossenen Gastro-Unternehmen: keine Interaktion mehr.
-- * Kartenmarker der Gastronomie (MapPOI-Teile) werden entfernt (Karte filtert zusaetzlich clientseitig).
-- Idempotent.
return function()
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local Shops = require(game:GetService("ReplicatedStorage").MiamiShared.Config.Shops)
	local Work = require(game:GetService("ReplicatedStorage").MiamiShared.Config.Work)
	local backup = ServerStorage:FindFirstChild("Backup_Update4") or Instance.new("Folder")
	backup.Name = "Backup_Update4"
	backup.Parent = ServerStorage
	local carts, registers, offices, pois = 0, 0, 0, 0

	local street = workspace.Map:FindFirstChild("Prompt12") and workspace.Map.Prompt12:FindFirstChild("DowntownStreetLife")
	for _, m in ipairs(street and street:GetChildren() or {}) do
		if m.Name:match("^FoodCart") then
			m:SetAttribute("OrigPath", m:GetFullName())
			m.Parent = backup
			carts += 1
		end
	end
	local closed = {}
	for _, b in ipairs(Work.Businesses) do
		if b.Closed then
			closed[b.Id] = true
		end
	end
	local function disable(inst)
		inst:SetAttribute("FoodRemoved", true)
		inst:SetAttribute("OrigInteractType", inst:GetAttribute("InteractType"))
		inst:SetAttribute("InteractType", nil)
		CollectionService:RemoveTag(inst, "Interactable")
		local pr = inst:FindFirstChild("InteractPrompt", true)
		if pr then
			pr:Destroy()
		end
	end
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:IsDescendantOf(workspace) then
			local t = i:GetAttribute("InteractType")
			if t == "Shop" and not Shops.Catalogs[i:GetAttribute("ShopId") or ""] then
				disable(i)
				registers += 1
			elseif t == "BusinessOffice" and closed[i:GetAttribute("BusinessId") or ""] then
				disable(i)
				offices += 1
			end
		end
	end
	-- Kartenmarker (MapPOI-Teile) der Gastronomie
	local removed = {}
	for _, n in ipairs(Shops.RemovedFood) do
		removed[n] = true
	end
	for _, d in ipairs(workspace.Map:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "MapPOI" then
			local m = d.Parent
			local name = d:GetAttribute("POIName") or d:GetAttribute("StoreName") or (m and m:GetAttribute("StoreName"))
			local cat = d:GetAttribute("POICategory") or d:GetAttribute("Category")
			if (name and removed[name]) or cat == "Restaurant" then
				d:SetAttribute("OrigPath", d:GetFullName())
				d.Parent = backup
				pois += 1
			end
		end
	end
	return string.format("Imbisswagen %d, Kassen %d, Bueros %d, Kartenmarker %d entfernt", carts, registers, offices, pois)
end
