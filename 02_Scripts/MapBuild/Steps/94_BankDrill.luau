-- Schritt 94: Bank-Bohrer + Geldwagen (Modelle aus "Einbruchssystem", ohne dessen Skripte/Geldsystem).
-- * Vorlage "BankDrillRig" (Staender + 2 Bohrer mit Funken, Rauch, Bohrgeraeusch) in ServerStorage.HeistProps,
--   der CrimeService klont sie beim Bohren vor die Tresortuer.
-- * "DrillSpot" an der Tresortuer: Bohrer ansetzen (Taste G halten), neben dem Sprengsatz-Punkt (E).
-- * 4 Geldwagen vorne im Tresorraum (vor dem Gitter) = zusaetzliche Beute (BankLoot, LootType "Cart").
-- Wiederholbar: alte Teile werden ersetzt.
return function(Kit)
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local src = ServerStorage.Quarantine:FindFirstChild("New_RobberySystem")
	assert(src, "Quarantine.New_RobberySystem fehlt")
	local vault = CollectionService:GetTagged("BankVault")[1]
	assert(vault, "BankVault fehlt")
	local door = vault:FindFirstChild("VaultDoor")
	local doorCF = door:GetPivot() -- Blick -Z: Vorderseite zeigt in den Flur
	local gameplay = vault.Parent
	local report = {}

	local function strip(inst)
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("PackageLink") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
				d:Destroy()
			end
		end
	end
	local function fix(inst)
		for _, d in ipairs(inst:IsA("BasePart") and { inst, unpack(inst:GetDescendants()) } or inst:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanTouch = false
			end
		end
	end

	-- Vorlage Bohrer-Staender ----------------------------------------------------------------------------------
	local props = ServerStorage:FindFirstChild("HeistProps") or Instance.new("Folder")
	props.Name = "HeistProps"
	props.Parent = ServerStorage
	local old = props:FindFirstChild("BankDrillRig")
	if old then
		old:Destroy()
	end
	local rig = Instance.new("Model")
	rig.Name = "BankDrillRig"
	local front = doorCF * CFrame.new(0, 0, -0.9) -- Tuerblatt-Vorderseite (Griffe stehen ca. 1 Stud vor)
	local floorY = doorCF.Position.Y - 5.85
	local STEEL = Color3.fromRGB(70, 74, 82)
	local standZ = 3.6 -- Abstand Staender vor der Tuer (Richtung Flur)
	local base = Kit.part(rig, "RigBase", Vector3.new(7, 0.4, 2.4), CFrame.new((front * CFrame.new(0, 0, -standZ)).Position.X, floorY + 0.2, (front * CFrame.new(0, 0, -standZ)).Position.Z) * front.Rotation, STEEL, Enum.Material.DiamondPlate)
	Kit.part(rig, "RigPost", Vector3.new(0.5, 7.2, 0.5), base.CFrame * CFrame.new(-3, 3.8, 0), STEEL, Enum.Material.Metal)
	Kit.part(rig, "RigPost", Vector3.new(0.5, 7.2, 0.5), base.CFrame * CFrame.new(3, 3.8, 0), STEEL, Enum.Material.Metal)
	Kit.part(rig, "RigBar", Vector3.new(6.5, 0.45, 0.45), base.CFrame * CFrame.new(0, 7.1, 0), STEEL, Enum.Material.Metal)
	Kit.part(rig, "RigBar", Vector3.new(6.5, 0.45, 0.45), base.CFrame * CFrame.new(0, 3.2, 0), STEEL, Enum.Material.Metal)
	-- zwei Bohrer, Spitze zur Tuer: Original zeigt mit der Spitze nach +X (Objektraum: tipRel)
	local proto = src:FindFirstChild("Drill1")
	local tipRel = proto.CFrame:PointToObjectSpace(proto.DrillPart.Position)
	for i, off in ipairs({ Vector3.new(-1.6, 1.9, 0), Vector3.new(1.6, -1.9, 0) }) do
		local d = proto:Clone()
		strip(d)
		d.Name = "Drill" .. i
		d.Transparency = 0 -- im Original bis zum Ansetzen unsichtbar
		-- Welt-Drehung: Original-Spitzenrichtung (+X) -> zur Tuer (Tuer-Rueckseite = doorCF.LookVector * -1 ist der Flur)
		local towardDoor = -front.LookVector -- vom Flur zur Tuer
		-- Welt-Drehung, die +X auf "zur Tuer" abbildet, danach die Original-Ausrichtung
		local rot = CFrame.fromMatrix(Vector3.zero, towardDoor, Vector3.yAxis) * proto.CFrame.Rotation
		local tipTarget = (front * CFrame.new(off.X, off.Y, -0.1)).Position
		local tipWorld = rot * tipRel
		d.CFrame = CFrame.new(tipTarget - tipWorld) * rot
		d.Parent = rig
		local dp = d:FindFirstChild("DrillPart")
		if dp then
			dp.CFrame = CFrame.new(tipTarget)
			local pe = dp:FindFirstChildWhichIsA("ParticleEmitter")
			if pe then
				pe.Enabled = false
			end
			local sm = dp:FindFirstChildWhichIsA("Smoke")
			if sm then
				sm.Enabled = false
			end
			local snd = dp:FindFirstChildWhichIsA("Sound")
			if snd then
				snd.Playing = false
				snd.Volume = 0.35
				snd.RollOffMode = Enum.RollOffMode.InverseTapered
				snd.RollOffMinDistance = 8
				snd.RollOffMaxDistance = 70
			end
		end
		-- Halterung vom Querbalken zum Bohrer
		local holderY = off.Y > 0 and 7.1 or 3.2
		local barPoint = (base.CFrame * CFrame.new(off.X, holderY, 0)).Position
		local mid = (barPoint + (tipTarget - towardDoor * 2.2)) / 2
		local len = (barPoint - (tipTarget - towardDoor * 2.2)).Magnitude
		Kit.part(rig, "RigArm", Vector3.new(0.3, 0.3, math.max(0.5, len)), CFrame.lookAt(mid, barPoint), STEEL, Enum.Material.Metal)
	end
	-- Status-Leuchte + Anker fuer den Countdown
	local lamp = Kit.part(rig, "RigLamp", Vector3.new(0.5, 0.5, 0.5), base.CFrame * CFrame.new(0, 7.6, 0), Color3.fromRGB(255, 170, 40), Enum.Material.Neon)
	lamp.Shape = Enum.PartType.Ball
	for _, p in ipairs(rig:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanTouch = false
			p.CanCollide = p.Name == "RigBase" or p.Name == "RigPost"
		end
	end
	rig.PrimaryPart = base
	rig.Parent = props
	table.insert(report, "Bohrer-Vorlage")

	-- Sprengsatz an der Bank abgeschafft: Punkt "BombSpot" ins Backup (mit Tags), nur noch der Bohrer
	local bomb = vault:FindFirstChild("BombSpot")
	if bomb then
		local backup = ServerStorage:FindFirstChild("Backup_Update12") or Instance.new("Folder")
		backup.Name = "Backup_Update12"
		backup.Parent = ServerStorage
		bomb:SetAttribute("OrigTags", table.concat(CollectionService:GetTags(bomb), ","))
		CollectionService:RemoveTag(bomb, "Interactable")
		bomb.Parent = backup
		table.insert(report, "Sprengsatz-Punkt ins Backup")
	end

	-- Bohr-Punkt an der Tuer -------------------------------------------------------------------------------------
	local oldSpot = vault:FindFirstChild("DrillSpot")
	if oldSpot then
		oldSpot:Destroy()
	end
	local spot = Kit.part(vault, "DrillSpot", Vector3.new(1, 1, 0.2), front * CFrame.new(-2.6, 2.4, -0.2), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, { decor = true })
	spot.Transparency = 1
	spot.CanCollide = false
	spot.CanQuery = false
	spot:SetAttribute("InteractType", "BankDrill")
	spot:SetAttribute("InteractText", "Bohrer ansetzen")
	spot:SetAttribute("ObjectText", "Tresortuer")
	spot:SetAttribute("HoldDuration", 3)
	spot:SetAttribute("Range", 8)
	spot:SetAttribute("PromptKey", "G")
	CollectionService:AddTag(spot, "Interactable")

	-- Geldwagen ---------------------------------------------------------------------------------------------------
	local oldCarts = gameplay:FindFirstChild("BankCashCarts")
	if oldCarts then
		for _, c in ipairs(oldCarts:GetDescendants()) do
			if c:IsA("BasePart") then
				CollectionService:RemoveTag(c, "BankLoot")
				CollectionService:RemoveTag(c, "Interactable")
			end
		end
		oldCarts:Destroy()
	end
	local carts = Instance.new("Folder")
	carts.Name = "BankCashCarts"
	local protoT = src.CashTables:GetChildren()[1]
	local srcFloor = 1.0
	local fl = workspace:Raycast(Vector3.new(-340, 6, 380), Vector3.new(0, -10, 0))
	local vaultFloor = fl and fl.Position.Y or 1.5
	local SPOTS = { Vector3.new(-356, 0, 377.5), Vector3.new(-323, 0, 377.5), Vector3.new(-356, 0, 389.5), Vector3.new(-323, 0, 389.5) }
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { carts }
	for i, at in ipairs(SPOTS) do
		local t = protoT:Clone()
		strip(t)
		local prox = t:FindFirstChild("ProxPart")
		if prox then
			prox:Destroy()
		end
		t.Name = "CashCart" .. i
		-- Original steht in Z-Richtung (pivot gedreht), Laengsseite entlang X
		local pv = t:GetPivot()
		local target = CFrame.new(at.X, pv.Position.Y - srcFloor + vaultFloor, at.Z) * pv.Rotation
		t:PivotTo(target)
		fix(t)
		-- freie Stelle?
		local cf, sz = t:GetBoundingBox()
		local blocked = false
		for _, p in ipairs(workspace:GetPartBoundsInBox(cf + Vector3.new(0, 0.3, 0), sz - Vector3.new(0.2, 0.4, 0.2), op)) do
			if p.CanCollide and not p:IsDescendantOf(t) then
				blocked = p:GetFullName()
				break
			end
		end
		local moneys = t:FindFirstChild("Moneys")
		local mcf, msz = moneys:GetBoundingBox()
		local anchor = Instance.new("Part")
		anchor.Name = "CartCash"
		anchor.Size = msz + Vector3.new(0.2, 0.3, 0.2)
		anchor.CFrame = mcf
		anchor.Anchored, anchor.CanCollide, anchor.CanTouch = true, false, false
		anchor.Transparency = 1
		anchor:SetAttribute("InteractType", "BankLoot")
		anchor:SetAttribute("InteractText", "Geldwagen leeren")
		anchor:SetAttribute("ObjectText", "Tresor")
		anchor:SetAttribute("HoldDuration", 1.5)
		anchor:SetAttribute("Range", 6)
		anchor:SetAttribute("LootType", "Cart")
		moneys.Parent = anchor
		for _, d in ipairs(moneys:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanQuery = false
			end
		end
		anchor.Parent = t
		CollectionService:AddTag(anchor, "BankLoot")
		CollectionService:AddTag(anchor, "Interactable")
		t.Parent = carts
		if blocked then
			table.insert(report, "Wagen " .. i .. " Kollision mit " .. tostring(blocked))
		end
	end
	carts.Parent = gameplay
	table.insert(report, #carts:GetChildren() .. " Geldwagen")
	return "Bank-Bohrer: " .. table.concat(report, ", ")
end
