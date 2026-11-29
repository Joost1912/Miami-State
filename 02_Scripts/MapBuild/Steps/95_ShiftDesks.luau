-- Schritt 95: Schicht-Empfang in Polizeiwache und Krankenhaus.
-- Hinter dem Empfangstresen steht ein Mitarbeiter (verankertes NPC), davor der Prompt "Schicht" (Tag "Interactable",
-- InteractType "ShiftDesk", Attribut Faction). Die Feuerwache nutzt ihr Dienst-Terminal (JobService akzeptiert beides).
-- Wiederholbar: alte Empfangs-NPCs/Prompts werden ersetzt.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local Players = game:GetService("Players")
	local rgb = Color3.fromRGB
	local report = {}

	local DESKS = {
		{ Faction = "Police", Site = "Polizei", Building = "PDBuilding", Object = "Polizeischicht", Name = "Empfang Polizei",
			Torso = rgb(28, 40, 78), Legs = rgb(20, 26, 48), Cap = rgb(20, 26, 48) },
		{ Faction = "EMS", Site = "Krankenhaus", Building = "MDBuilding", Object = "Rettungsdienst-Schicht", Name = "Empfang Rettungsdienst",
			Torso = rgb(236, 240, 246), Legs = rgb(40, 46, 60), Cap = nil },
	}

	for _, cfg in ipairs(DESKS) do
		local site = workspace.Map.Sites:FindFirstChild(cfg.Site)
		local bld = site and site:FindFirstChild(cfg.Building)
		local top = bld and bld:FindFirstChild("ReceptionTop")
		if not top then
			table.insert(report, cfg.Faction .. ": kein Empfang")
			continue
		end
		local folder = site:FindFirstChild("ShiftDesk") or Instance.new("Folder")
		folder:ClearAllChildren()
		folder.Name = "ShiftDesk"
		folder.Parent = site
		-- Lobby-Seite: Richtung des Dienst-Terminals (steht in der Lobby vor dem Empfang)
		local lobbyDir = Vector3.new(0, 0, 1)
		for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
			if i:GetAttribute("InteractType") == cfg.Faction .. "Duty" and i:IsDescendantOf(site) then
				local dz = i.Position.Z - top.Position.Z
				lobbyDir = Vector3.new(0, 0, dz >= 0 and 1 or -1)
			end
		end
		local floorY = top.Position.Y - top.Size.Y / 2 - 3.8
		local depth = math.min(top.Size.X, top.Size.Z)
		local center = Vector3.new(top.Position.X, floorY, top.Position.Z)
		-- Mitarbeiter hinter dem Tresen
		local behind = center - lobbyDir * (depth / 2 + 1.6)
		local ok, npc = pcall(function()
			local desc = Instance.new("HumanoidDescription")
			local skin = rgb(176, 124, 92)
			desc.HeadColor = skin
			desc.LeftArmColor, desc.RightArmColor, desc.TorsoColor = cfg.Torso, cfg.Torso, cfg.Torso
			desc.LeftLegColor, desc.RightLegColor = cfg.Legs, cfg.Legs
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		if ok and npc then
			npc.Name = cfg.Name
			for _, p in ipairs(npc:GetDescendants()) do
				if p:IsA("BasePart") then
					p.Anchored = true
					p.CanCollide = false
				end
			end
			npc:FindFirstChildOfClass("Humanoid").DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			npc:ScaleTo(1.3) -- Tresen ist 4 Studs hoch: so ist der Oberkoerper zu sehen
			local _, size = npc:GetBoundingBox()
			npc:PivotTo(CFrame.lookAt(behind + Vector3.new(0, size.Y / 2, 0), behind + Vector3.new(0, size.Y / 2, 0) + lobbyDir))
			-- Muetze (Polizei) aus einfachen Teilen
			if cfg.Cap then
				local head = npc:FindFirstChild("Head")
				if head then
					local cap = Instance.new("Part")
					cap.Name = "Cap"
					cap.Size = Vector3.new(1.3, 0.42, 1.4) * 1.3
					cap.Color = cfg.Cap
					cap.Material = Enum.Material.Fabric
					cap.Anchored, cap.CanCollide, cap.CanQuery = true, false, false
					cap.CFrame = head.CFrame * CFrame.new(0, head.Size.Y / 2 + 0.12, 0)
					cap.Parent = npc
				end
			end
			npc.Parent = folder
		end
		-- Prompt auf der Lobby-Seite des Tresens
		local spot = Instance.new("Part")
		spot.Name = "ShiftPrompt"
		spot.Size = Vector3.new(2, 2, 1)
		spot.Transparency = 1
		spot.Anchored, spot.CanCollide, spot.CanTouch, spot.CanQuery = true, false, false, false
		spot.CFrame = CFrame.new(center + lobbyDir * (depth / 2 + 0.4) + Vector3.new(0, 5.2, 0))
		spot:SetAttribute("InteractType", "ShiftDesk")
		spot:SetAttribute("Faction", cfg.Faction)
		spot:SetAttribute("InteractText", "Schicht beginnen / beenden")
		spot:SetAttribute("ObjectText", cfg.Object)
		spot:SetAttribute("Range", 10)
		spot.Parent = folder
		CollectionService:AddTag(spot, "Interactable")
		table.insert(report, string.format("%s: Empfang bei %.0f/%.0f", cfg.Faction, center.X, center.Z))
	end
	return "Schicht-Empfang: " .. table.concat(report, ", ")
end
