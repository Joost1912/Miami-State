-- Schritt 42: eigene Creator-Store-Modelle (kleine Objekte) einbauen. Nur die Optik wird uebernommen, alle Skripte,
-- Gelenke und Hitboxen der Modelle entfallen; die Spiellogik bleibt in den bestehenden Systemen.
-- * Goldbarren / Bargeld: sichtbare Beute im Banktresor (Interaktion bleibt an GoldStack* / MoneyStacks).
-- * Geldautomat: neue Optik an allen 12 Standorten. Der alte Body bleibt unsichtbar als Interaktionspunkt.
-- * Strassenlampe: neue Optik fuer alle Modelle "StreetLight". Das Teil "Lamp" (Licht, Tag StreetLamp) bleibt erhalten.
-- Idempotent. Sicherung des Stands davor: Studio-Version 116; alte Automaten-Details in ServerStorage.Backup_Assets42.
return function()
	local InsertService = game:GetService("InsertService")
	local CollectionService = game:GetService("CollectionService")
	local ServerStorage = game:GetService("ServerStorage")
	local GOLD, CASH, ATM, LAMP = 133071893713929, 4559341798, 80978357564945, 8809280143

	local backup = ServerStorage:FindFirstChild("Backup_Assets42") or Instance.new("Folder")
	backup.Name = "Backup_Assets42"
	backup.Parent = ServerStorage
	local root = workspace.Map:FindFirstChild("Assets42")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Assets42"
	root.Parent = workspace.Map

	local function clean(inst)
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Camera") then
				d:Destroy()
			end
		end
	end
	local function decor(p)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	end
	local function meshOf(id)
		local holder = InsertService:LoadAsset(id)
		clean(holder)
		local m = holder:FindFirstChildWhichIsA("BasePart", true)
		m.Parent = nil
		holder:Destroy()
		decor(m)
		return m
	end

	-- Gold + Bargeld -----------------------------------------------------------------------------------------------
	local goldT, cashT = meshOf(GOLD), meshOf(CASH)
	local goldSize, cashSize = goldT.Size * 0.3, cashT.Size * 0.65
	local nGold, nCash = 0, 0
	for _, spot in ipairs(CollectionService:GetTagged("BankLoot")) do
		if spot:IsDescendantOf(workspace) then
			local kind = spot:GetAttribute("LootType")
			if kind == "Gold" or kind == "Cash" then
				for _, c in ipairs(spot:GetChildren()) do
					if c:IsA("BasePart") then
						c:Destroy()
					end
				end
				spot.Transparency = 1
				spot:SetAttribute("OrigTransp", nil)
				local bottom = spot.CFrame * CFrame.new(0, -spot.Size.Y / 2, 0)
				if kind == "Gold" then
					for layer, count in ipairs({ 4, 3, 2 }) do
						for i = 1, count do
							local b = goldT:Clone()
							b.Name = "Bar"
							b.Size = goldSize
							b.CFrame = bottom * CFrame.new((i - (count + 1) / 2) * (goldSize.Z + 0.03), goldSize.Y * (layer - 0.5), 0) * CFrame.Angles(0, math.rad(90), 0)
							b.Parent = spot
							nGold += 1
						end
					end
				else
					for layer = 1, 4 do
						for ix = -1, 1, 2 do
							for iz = -1, 1, 2 do
								local b = cashT:Clone()
								b.Name = "Bundle"
								b.Size = cashSize
								b.CFrame = bottom * CFrame.new(ix * (cashSize.X / 2 + 0.03), cashSize.Y * (layer - 0.5), iz * (cashSize.Z / 2 + 0.03))
								b.Parent = spot
								nCash += 1
							end
						end
					end
				end
			end
		end
	end

	-- Geldautomaten ---------------------------------------------------------------------------------------------------
	local atmHolder = InsertService:LoadAsset(ATM)
	clean(atmHolder)
	local atmT = atmHolder:FindFirstChild("ATM")
	local hit = atmT:FindFirstChild("Hitbox")
	if hit then
		hit:Destroy()
	end
	for _, d in ipairs(atmT:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			d.CastShadow = false
		elseif d:IsA("SurfaceGui") then
			d.Active = false
			d.LightInfluence = 0
			d.MaxDistance = 45 -- im Modell nur 5 Studs: Anzeige blieb sonst schwarz
			d.Brightness = 1
			if d.Parent.Name == "Screen" then
				-- eigene Anzeige statt der Attrappen-Knoepfe des Modells
				d:ClearAllChildren()
				d.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
				d.CanvasSize = Vector2.new(400, 300)
				local bg = Instance.new("Frame")
				bg.Size = UDim2.fromScale(1, 1)
				bg.BorderSizePixel = 0
				bg.BackgroundColor3 = Color3.fromRGB(12, 44, 78)
				bg.Parent = d
				for _, t in ipairs({ { "MIAMI STATE", 0.14, 0.3, Color3.fromRGB(64, 224, 255), Enum.Font.GothamBlack }, { "BANK", 0.42, 0.2, Color3.new(1, 1, 1), Enum.Font.GothamBold }, { "Taste E", 0.72, 0.15, Color3.fromRGB(190, 205, 220), Enum.Font.GothamMedium } }) do
					local l = Instance.new("TextLabel")
					l.BackgroundTransparency = 1
					l.Position = UDim2.fromScale(0.06, t[2])
					l.Size = UDim2.fromScale(0.88, t[3])
					l.Font = t[5]
					l.TextScaled = true
					l.TextColor3 = t[4]
					l.Text = t[1]
					l.Parent = bg
				end
				-- eigene Anzeigeflaeche knapp vor dem Bildschirm des Modells
				local screenPart = d.Parent
				local display = Instance.new("Part")
				display.Name = "Display"
				display.Size = Vector3.new(screenPart.Size.X * 0.9, screenPart.Size.Y * 0.88, 0.02)
				display.CFrame = screenPart.CFrame * CFrame.new(0, 0, -(screenPart.Size.Z / 2 + 0.03))
				display.Color = Color3.fromRGB(12, 44, 78)
				display.Material = Enum.Material.SmoothPlastic
				decor(display)
				display.Parent = screenPart.Parent
				d.Parent = display
			end
		elseif d:IsA("TextButton") then
			d.Active, d.AutoButtonColor, d.Selectable = false, false, false
			d.Text = d.Name == "DepositBtn" and "EINZAHLEN" or "ABHEBEN"
		elseif d:IsA("TextLabel") and d.Name == "HeaderText" then
			d.Text = "MIAMI STATE BANK"
		elseif d:IsA("TextLabel") and d.Name == "DescText" then
			d.Text = "Taste E: Geldautomat benutzen"
		end
	end
	local _, atmSize = atmT:GetBoundingBox()
	local atmFolder = Instance.new("Folder")
	atmFolder.Name = "ATMs"
	atmFolder.Parent = root
	local nAtm = 0
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:GetAttribute("InteractType") == "ATM" and i:IsA("BasePart") and i:IsDescendantOf(workspace) then
			local look, pos = i.CFrame.LookVector, i.Position
			local isBank = i.Parent and i.Parent.Parent and i.Parent.Parent.Name == "Store_MIAMISTATEBANK"
			if isBank then
				-- Ostwand der Schalterhalle: an der Westwand versperrte die Sitzbank den Automaten
				look = -Vector3.xAxis
				pos = Vector3.new(-141.46, i.Position.Y, -274)
				i.Position = pos
			end
			-- Automat am Sawgrass Center stand frueher auf dem Vordach: auf den Gehweg darunter setzen
			if i.Position.Y > 12 then
				local below = workspace:Raycast(Vector3.new(pos.X, 12, pos.Z), Vector3.new(0, -20, 0))
				if below then
					i.Position = Vector3.new(pos.X, below.Position.Y + i.Size.Y / 2, pos.Z)
				end
			end
			local y = i.Position.Y - i.Size.Y / 2 + atmSize.Y / 2
			local c = atmT:Clone()
			c.Name = "ATM_Model"
			c:PivotTo(CFrame.lookAlong(Vector3.new(pos.X, y, pos.Z), look))
			c.Parent = atmFolder
			-- alter Koerper bleibt als unsichtbarer Interaktionspunkt, Details werden gesichert
			i.Transparency = 1
			i.CanCollide = false
			for _, s in ipairs(i:GetChildren()) do
				if s:IsA("SurfaceGui") or s:IsA("Decal") then
					s.Enabled = false
				end
			end
			if not isBank and i.Parent:IsA("Model") then
				for _, part in ipairs(i.Parent:GetChildren()) do
					if part ~= i and part:IsA("BasePart") then
						part:SetAttribute("OrigPath", part:GetFullName())
						part.Parent = backup
					end
				end
			end
			nAtm += 1
		end
	end
	atmHolder:Destroy()

	-- Strassenlampen --------------------------------------------------------------------------------------------------
	local lampHolder = InsertService:LoadAsset(LAMP)
	clean(lampHolder)
	local lampModel = lampHolder:FindFirstChild("RoadLight")
	local cf0, size0 = lampModel:GetBoundingBox()
	local bottomY = cf0.Position.Y - size0.Y / 2
	local tallest, glow
	local pieces = {}
	for _, p in ipairs(lampModel:GetDescendants()) do
		if p:IsA("BasePart") then
			if p.Material == Enum.Material.Neon then
				glow = p
			else
				table.insert(pieces, p)
				if not tallest or p.Size.X > tallest.Size.X then
					tallest = p
				end
			end
		end
	end
	local origin = CFrame.new(tallest.Position.X, bottomY, tallest.Position.Z)
	local nLamp = 0
	local function convert(m)
		local arm, pole, lamp = m:FindFirstChild("Arm"), m:FindFirstChild("Pole"), m:FindFirstChild("Lamp")
		if not arm or not pole or not lamp or m:GetAttribute("AssetLamp") then
			return
		end
		local h = pole.Size.X
		local base = arm.CFrame * CFrame.new(0, -(h - 0.4), 4.5)
		local s = h / size0.Y
		for _, p in ipairs(pieces) do
			local rel = origin:ToObjectSpace(p.CFrame)
			local n = p:Clone()
			n:ClearAllChildren()
			n.Name = p == tallest and "Pole" or "LampPart"
			n.Size = p.Size * s
			n.CFrame = base * (CFrame.new(rel.Position * s) * rel.Rotation)
			decor(n)
			if p == tallest then
				n.CanCollide, n.CanQuery = true, true
			end
			n.Parent = m
		end
		local relGlow = origin:ToObjectSpace(glow.CFrame)
		lamp.Size = glow.Size * s
		lamp.CFrame = base * (CFrame.new(relGlow.Position * s) * relGlow.Rotation)
		for _, old in ipairs({ arm, pole, m:FindFirstChild("Head") }) do
			old:Destroy()
		end
		m:SetAttribute("AssetLamp", true)
		nLamp += 1
		if nLamp % 40 == 0 then
			task.wait()
		end
	end
	for _, l in ipairs(CollectionService:GetTagged("StreetLamp")) do
		local m = l.Parent
		if m and m.Name == "StreetLight" and m:IsA("Model") and m:IsDescendantOf(workspace) then
			convert(m)
		end
	end
	lampHolder:Destroy()
	return string.format("Goldbarren %d, Geldbuendel %d, Automaten %d, Lampen %d", nGold, nCash, nAtm, nLamp)
end
