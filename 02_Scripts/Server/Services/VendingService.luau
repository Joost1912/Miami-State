-- VendingService (Prompt 15): Essensautomaten - kaufen, aufbrechen, zuruecksetzen. Alles serverseitig.
-- * Automat = Model mit Tag "Destructible" + DKind "Vending". Kinder: "Glass" (Scheibe), "StatusLight" (gruen/rot),
--   "Slots" (Folder mit 6 Fach-Parts "Slot1".."Slot6"). Sortiment je Automat zufaellig 2-6 Produkte (Config.Crime.Vending).
-- * Kaufen: Interaktion "Vending" (E) -> Menue (Push "OpenVending"), Kauf per Request "Vending.Buy" (Serverpreis, Bargeld/Konto).
-- * Aufbrechen: F-Schlaege (DestructionService) -> Scheibe bricht, Leuchte rot, Produkte einzeln entnehmen (Interaktion
--   "VendingTake" am Fach), PD-Meldung, 1 Stern. 5 Minuten gesperrt, danach Scheibe ganz, Leuchte gruen, neues Sortiment.
-- * Kartenmarker nur in der Naehe: MapPings (Push "NearbyPOI") ueber VendingService.Positions().
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("MiamiShared")
local Crime = require(Shared.Config.Crime)
local Items = require(Shared.Config.Items)

local VendingService = {}
local S
local CFG = Crime.Vending
local rng = Random.new()
local lastBuy = setmetatable({}, { __mode = "k" })

local GREEN = Color3.fromRGB(60, 230, 110)
local RED = Color3.fromRGB(255, 50, 60)

function VendingService.Init(services)
	S = services
end

local function machines()
	local list = {}
	for _, m in ipairs(CollectionService:GetTagged("Destructible")) do
		if m:GetAttribute("DKind") == "Vending" and m:IsDescendantOf(workspace) then
			table.insert(list, m)
		end
	end
	return list
end

local function productDef(id)
	for _, p in ipairs(CFG.Products) do
		if p.Id == id then
			return p
		end
	end
	return nil
end

local function setLight(m, on)
	local l = m:FindFirstChild("StatusLight", true)
	if l then
		l.Color = on and GREEN or RED
		local pl = l:FindFirstChildOfClass("PointLight")
		if pl then
			pl.Color = l.Color
		end
	end
	m:SetAttribute("Working", on)
	-- Kaufen nur, wenn der Automat funktioniert (sonst ueberdeckt der Kauf-Prompt die Faecher)
	local panel = m:FindFirstChild("Panel")
	local pr = panel and panel:FindFirstChild("InteractPrompt")
	if pr then
		pr.Enabled = on
	end
end

local function slots(m)
	local f = m:FindFirstChild("Slots")
	local list = {}
	for i = 1, 6 do
		local s = f and f:FindFirstChild("Slot" .. i)
		if s then
			table.insert(list, s)
		end
	end
	return list
end

-- Produktbild im Fach (kleine Teile in der Farbe des Produkts)
local COLORS = {
	Cookie = Color3.fromRGB(170, 120, 70), CandyBar = Color3.fromRGB(120, 60, 40), Chips = Color3.fromRGB(240, 190, 40),
	Pretzel = Color3.fromRGB(190, 130, 60), RushEnergy = Color3.fromRGB(40, 90, 200), Soda = Color3.fromRGB(220, 40, 50),
	WaterBottle = Color3.fromRGB(160, 210, 240), IcedCoffee = Color3.fromRGB(110, 80, 60),
}
local function fillSlot(slot, id)
	for _, c in ipairs(slot:GetChildren()) do
		if c.Name == "Product" then
			c:Destroy()
		end
	end
	slot:SetAttribute("ItemId", id)
	slot:SetAttribute("Taken", id == nil)
	local pr0 = slot:FindFirstChild("InteractPrompt")
	if pr0 then
		pr0.Enabled = false -- leeres/neu befuelltes Fach: Entnahme erst nach dem Aufbrechen
	end
	if not id then
		return
	end
	local can = id == "RushEnergy" or id == "Soda" or id == "WaterBottle" or id == "IcedCoffee"
	for k = -1, 1 do
		local p = Instance.new("Part")
		p.Name = "Product"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Color = COLORS[id] or Color3.new(1, 1, 1)
		p.Material = can and Enum.Material.Metal or Enum.Material.SmoothPlastic
		if can then
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(0.9, 0.42, 0.42)
			p.CFrame = slot.CFrame * CFrame.new(k * 0.55, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90))
		else
			p.Size = Vector3.new(0.5, 0.75, 0.16)
			p.CFrame = slot.CFrame * CFrame.new(k * 0.55, 0.1, 0)
		end
		p.Parent = slot
	end
	local pr = slot:FindFirstChild("InteractPrompt")
	if pr then
		pr.Enabled = false
	end
end

local function stock(m)
	local n = rng:NextInteger(CFG.MinProducts, CFG.MaxProducts)
	local chosen = {}
	for i = 1, n do
		-- Update 4: nur Cookie und Rush Energy - beide sicher dabei, Rest zufaellig
		local p = (i <= #CFG.Products) and CFG.Products[i] or CFG.Products[rng:NextInteger(1, #CFG.Products)]
		table.insert(chosen, p.Id)
	end
	for i, s in ipairs(slots(m)) do
		fillSlot(s, chosen[i])
		local tag = s:FindFirstChild("Tag")
		if tag and tag:FindFirstChildOfClass("SurfaceGui") then
			local lbl = tag:FindFirstChildOfClass("SurfaceGui"):FindFirstChildOfClass("TextLabel")
			if lbl then
				local def = chosen[i] and productDef(chosen[i])
				lbl.Text = def and string.format("%s  $%d", Items.Defs[def.Id].Name, def.Price) or "-"
			end
		end
	end
	m:SetAttribute("Products", table.concat(chosen, ","))
end

-- Aufgebrochen: die Produkte fallen aus dem Automaten auf den Boden und werden dort mit E aufgehoben
local drops = {} -- [Boden-Teil] = Fach
local function clearDrops(m)
	for part, slot in pairs(drops) do
		if slot:IsDescendantOf(m) then
			drops[part] = nil
			part:Destroy()
		end
	end
end

local function dropFolder()
	local f = workspace:FindFirstChild("VendingDrops")
	if not f then
		f = Instance.new("Folder")
		f.Name = "VendingDrops"
		f.Parent = workspace
	end
	return f
end

local function spawnDrops(m)
	local TweenService = game:GetService("TweenService")
	local pivot = m:GetPivot()
	local front, right = pivot.LookVector, pivot.RightVector
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { m, dropFolder() } -- Produkte landen auf dem Boden, nicht auf Spielern
	for _, pl in ipairs(game:GetService("Players"):GetPlayers()) do
		if pl.Character then
			table.insert(ignore, pl.Character)
		end
	end
	rp.FilterDescendantsInstances = ignore
	for _, slot in ipairs(slots(m)) do
		local id = slot:GetAttribute("ItemId")
		local src = slot:FindFirstChild("Product")
		if id and src and not slot:GetAttribute("Taken") then
			local part = src:Clone()
			for _, c in ipairs(slot:GetChildren()) do
				if c.Name == "Product" then
					c:Destroy()
				end
			end
			part.Name = "VendingDrop"
			part.Size *= 1.15
			part.CFrame = slot.CFrame
			part.CanQuery = true
			part.Parent = dropFolder()
			local at = pivot.Position + front * rng:NextNumber(3.2, 5.4) + right * rng:NextNumber(-2.6, 2.6)
			local hit = workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), rp)
			local y = (hit and hit.Position.Y or (pivot.Position.Y - 3.6)) + math.min(part.Size.Y, part.Size.Z) / 2
			local yaw = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			local rest = part.Shape == Enum.PartType.Cylinder and yaw or (yaw * CFrame.Angles(math.rad(90), 0, 0))
			local target = CFrame.new(at.X, y, at.Z) * rest
			drops[part] = slot
			TweenService:Create(part, TweenInfo.new(0.55, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { CFrame = target }):Play()
			task.delay(0.5, function()
				if part.Parent then
					part:SetAttribute("InteractType", "VendingTake")
					part:SetAttribute("InteractText", "Aufheben")
					part:SetAttribute("ObjectText", Items.Defs[id].Name)
					part:SetAttribute("Range", 7)
					part:SetAttribute("HoldDuration", 0.6)
					CollectionService:AddTag(part, "Interactable")
				end
			end)
			task.wait(0.14)
		end
	end
end

function VendingService.Reset(m)
	clearDrops(m)
	S.DestructionService.Repair(m)
	setLight(m, true)
	stock(m)
	m:SetAttribute("ResetAt", 0)
end

-- Kaufmenue
function VendingService.Offer(player, m)
	local list = {}
	if m:GetAttribute("Working") then
		for _, s in ipairs(slots(m)) do
			local id = s:GetAttribute("ItemId")
			local def = id and productDef(id)
			if def and not s:GetAttribute("Taken") then
				table.insert(list, { Id = id, Name = Items.Defs[id].Name, Price = def.Price, Desc = Items.Defs[id].Desc })
			end
		end
	end
	return { Working = m:GetAttribute("Working") == true, Items = list, ResetAt = m:GetAttribute("ResetAt") or 0 }
end

local function nearestMachine(player, range)
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not r then
		return nil
	end
	local best, bd
	for _, m in ipairs(machines()) do
		local d = (m:GetPivot().Position - r.Position).Magnitude
		if d <= range and (not bd or d < bd) then
			best, bd = m, d
		end
	end
	return best
end

-- Request "Vending.Buy" { ItemId, Method }
-- Kaufanimation (fuer alle sichtbar): ein Produkt faellt aus dem Fach in den Ausgabeschacht, Ton, verschwindet
local function dropAnim(m, slot)
	local src = slot and slot:FindFirstChild("Product")
	if not src then
		return
	end
	local p = src:Clone()
	p.Parent = m
	local tray = m:FindFirstChild("Tray", true)
	local target = tray and tray.CFrame * CFrame.new(0, tray.Size.Y / 2 + 0.2, 0) or (slot.CFrame * CFrame.new(0, -3, 0))
	local TweenService = game:GetService("TweenService")
	local t = TweenService:Create(p, TweenInfo.new(0.55, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { CFrame = target })
	S.DestructionService.PlaySound(slot, "rbxasset://sounds/clickfast.wav", Crime.Sounds.Volume.Vending, 0.8)
	t:Play()
	t.Completed:Wait()
	task.wait(0.8)
	TweenService:Create(p, TweenInfo.new(0.3), { Transparency = 1 }):Play()
	task.wait(0.35)
	p:Destroy()
end

function VendingService.Buy(player, p)
	if typeof(p) ~= "table" or typeof(p.ItemId) ~= "string" then
		return false, "Ungueltig"
	end
	if p.Method ~= "Cash" and p.Method ~= "Bank" then
		return false, "Ungueltige Zahlungsart"
	end
	if lastBuy[player] and os.clock() - lastBuy[player] < 0.6 then
		return false, "Bitte kurz warten"
	end
	lastBuy[player] = os.clock()
	local m = nearestMachine(player, 9)
	if not m then
		return false, "Kein Automat in der Naehe"
	end
	if not m:GetAttribute("Working") then
		return false, "Der Automat ist ausser Betrieb"
	end
	local def = productDef(p.ItemId)
	local offered = false
	local slotOf
	for _, s in ipairs(slots(m)) do
		if s:GetAttribute("ItemId") == p.ItemId and not s:GetAttribute("Taken") then
			offered = true
			slotOf = s
		end
	end
	if not def or not offered then
		return false, "Nicht im Automaten"
	end
	local can, err = S.InventoryService.CanAdd(S.DataService.Get(player), p.ItemId, 1)
	if not can then
		return false, err
	end
	local ok, cerr = S.EconomyService.Charge(player, p.Method, def.Price, "Automat: " .. Items.Defs[p.ItemId].Name)
	if not ok then
		return false, cerr
	end
	local added = S.InventoryService.Add(player, p.ItemId, 1, "Automat")
	if not added then
		S.EconomyService.Credit(player, p.Method, def.Price, "Erstattung Automat")
		return false, "Kein Platz im Inventar"
	end
	task.spawn(dropAnim, m, slotOf)
	return true, Items.Defs[p.ItemId].Name .. " gekauft ($" .. def.Price .. ")"
end

-- Aufbrechen ---------------------------------------------------------------------------------------------------------
local function canStrike(player, m)
	local ok, why = S.CrimeService.Eligible(player)
	if not ok then
		return false, why
	end
	if not m:GetAttribute("Working") then
		return false, "Der Automat ist bereits aufgebrochen"
	end
	return true
end

local function onBroken(player, m)
	setLight(m, false)
	m:SetAttribute("ResetAt", os.time() + CFG.ResetSeconds)
	task.spawn(spawnDrops, m)
	S.WantedService.Crime(player, "Vending", "Automat aufgebrochen")
	S.CrimeService.Alert("Vending:" .. m:GetFullName(), CFG.CallCategory, CFG.CallName, m:GetPivot().Position,
		"Ein Essensautomat wird gerade aufgebrochen", CFG.AlertCooldown)
	-- serverseitige Sperrzeit, danach fuer alle Spieler zurueckgesetzt
	task.delay(CFG.ResetSeconds, function()
		if m.Parent and m:GetAttribute("State") == "Broken" then
			VendingService.Reset(m)
		end
	end)
end

local function takeProduct(player, inst)
	local slot = drops[inst]
	if not slot then
		return -- Produkte liegen nach dem Aufbrechen auf dem Boden; bereits aufgehoben
	end
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not r or (r.Position - inst.Position).Magnitude > 12 then
		return
	end
	local m = slot:FindFirstAncestorWhichIsA("Model")
	while m and m:GetAttribute("DKind") ~= "Vending" do
		m = m.Parent and m.Parent:FindFirstAncestorWhichIsA("Model")
	end
	if not m or m:GetAttribute("State") ~= "Broken" then
		return
	end
	local id = slot:GetAttribute("ItemId")
	if not id or slot:GetAttribute("Taken") then
		return S.Push(player, "Notify", { Text = "Das Fach ist leer", Kind = "error" })
	end
	local can, err = S.InventoryService.CanAdd(S.DataService.Get(player), id, 1)
	if not can then
		return S.Push(player, "Notify", { Text = err, Kind = "error" })
	end
	-- sofort austragen (kein doppeltes Aufheben), bei vollem Inventar bleibt das Produkt liegen
	drops[inst] = nil
	slot:SetAttribute("Taken", true)
	local added = S.InventoryService.Add(player, id, 1, "Automat (aufgebrochen)")
	if not added then
		drops[inst] = slot
		slot:SetAttribute("Taken", false)
		return S.Push(player, "Notify", { Text = "Kein Platz im Inventar", Kind = "error" })
	end
	inst:Destroy()
end

-- Positionen fuer Kartenmarker in der Naehe
function VendingService.Positions()
	local list = {}
	for _, m in ipairs(machines()) do
		local p = m:GetPivot().Position
		table.insert(list, { Kind = "Vending", Id = m:GetFullName(), X = p.X, Z = p.Z, Name = m:GetAttribute("Working") and "Snackautomat" or "Automat (ausser Betrieb)" })
	end
	return list
end

-- Wirkung der Produkte (Inventar "Benutzen"): HealPct = Anteil Lebenspunkte, Stamina = Ausdauer auffuellen (Client)
local function registerUse()
	S.InventoryService.RegisterUse("Vend", function(player, def)
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not h or h.Health <= 0 then
			return nil, "Nicht moeglich"
		end
		if player:GetAttribute("Injury") == "Unconscious" then
			return nil, "Du bist bewusstlos"
		end
		if def.Stamina then
			S.Push(player, "Stamina", { Refill = def.Stamina })
			if not def.HealPct then
				return true, def.Name .. ": Ausdauer aufgefuellt"
			end
		end
		local heal = math.floor(h.MaxHealth * (def.HealPct or 0.1) + 0.5)
		if S.MedicalService and S.MedicalService.Heal then
			S.MedicalService.Heal(player, heal, h.MaxHealth)
		else
			h.Health = math.min(h.MaxHealth, h.Health + heal)
		end
		return true, string.format("%s gegessen (+%d HP%s)", def.Name, heal, def.Stamina and string.format(", +%d %% Ausdauer", def.Stamina * 100) or "")
	end)
end

function VendingService.Start()
	registerUse()
	S.DestructionService.RegisterKind("Vending", { CanStrike = canStrike, OnBroken = onBroken })
	S.InteractionService.Register("Vending", function(player, inst)
		local m = inst:FindFirstAncestorWhichIsA("Model")
		while m and m:GetAttribute("DKind") ~= "Vending" do
			m = m.Parent and m.Parent:FindFirstAncestorWhichIsA("Model")
		end
		if m then
			S.Push(player, "OpenVending", VendingService.Offer(player, m))
		end
	end)
	S.InteractionService.Register("VendingTake", takeProduct)
	for _, m in ipairs(machines()) do
		task.defer(VendingService.Reset, m)
	end
	CollectionService:GetInstanceAddedSignal("Destructible"):Connect(function(m)
		if m:GetAttribute("DKind") == "Vending" then
			task.defer(VendingService.Reset, m)
		end
	end)
	if S.MapPingService then
		S.MapPingService.Source("Vending", VendingService.Positions, Crime.Vending.ShowRadius)
	end
end

return VendingService
