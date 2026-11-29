-- CrimeService (Prompt 09, Umbau Prompt 15): Juwelier, Bank, Hehler, Polizei-Meldungen. Alles serverseitig.
-- * Juwelier: Vitrinen (Tag "Destructible", DKind "JewelCase") mit F einschlagen (DestructionService) -> Schmuckstuecke
--   (Tag "JewelItem", Attribut ItemId) einzeln entnehmen -> jedes Stueck einmal, eigenes Beute-Item. Vitrine 10 Min. gesperrt,
--   danach Glas + Schmuck zurueck. Erste zerbrochene Vitrine: Fahndungssterne + PD-Meldung (nur Polizei im Dienst).
-- * Bank: Tresorbohrer (Item VaultDrill, Schwarzmarkt) an der Tresortuer ansetzen -> stiller Alarm -> Tresor offen -> Beute einzeln:
--   Bargeld (Schwarzgeld), Goldbarren, Schmuck. Alarm, Einsatz in der Leitstelle, Sterne. Tresor nach Abklingzeit zurueck.
-- * Hehler: kauft Beute (Config.Items Value, Abschlag Crime.Fence.Cut, Stundenlimit). Erloes ueber WantedService:
--   mit Sternen als Schwarzgeld zurueckgehalten, ohne Sterne direkt aufs Konto.
-- * Oeffentlicher Tatort-Status: ReplicatedStorage.MiamiCrime.<Id> (Attribute, fuer Alarmlampen und Polizei-HUD).
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("MiamiShared")
local Crime = require(Shared.Config.Crime)
local Items = require(Shared.Config.Items)

local CrimeService = {}
local S
local folder
local testMinPolice = nil
local lastAction = setmetatable({}, { __mode = "k" })
local lastAlert = {} -- [key] = os.clock()
local activities = {}
local bank = { State = "Ready", Crew = {}, CallId = nil }
local jeweler = { CallId = nil, BrokenAt = 0 }
local rng = Random.new()
local lootAllowed -- unten definiert, gilt fuer Bank, Juwelier und Villa
local openVault -- unten definiert (Sprengsatz und Bohrer)
local drillRig, drillToken -- sichtbarer Bohrer-Staender vor der Tresortuer (Klon aus ServerStorage.HeistProps)
local providers = { Active = {}, Inside = {}, Reset = {} } -- weitere Tatorte (z. B. VillaHeistService)

function CrimeService.Init(services)
	S = services
end

local function root(p)
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart")
end

local function policeOnDuty()
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if S.JobService.IsInFaction(p, "Police", true) then
			n += 1
		end
	end
	return n
end
CrimeService.PoliceOnDuty = policeOnDuty

local function minPolice(n)
	if testMinPolice ~= nil then
		return testMinPolice
	end
	return n or 0
end

-- Wer darf Straftaten begehen? (keine Einsatzkraefte im Dienst, keine Polizisten, nicht gefesselt/in Haft/bewusstlos)
function CrimeService.Eligible(player)
	local d = S.DataService.Get(player)
	if not d or not d.Character.Created then
		return false, "Profil nicht geladen"
	end
	if d.Job.Faction == "Police" then
		return false, "Als Polizist nicht moeglich"
	end
	if d.Job.OnDuty then
		return false, "Nicht im Dienst moeglich"
	end
	if player:GetAttribute("Cuffed") or player:GetAttribute("Jailed") or player:GetAttribute("Injury") == "Unconscious" then
		return false, "Nicht moeglich"
	end
	return true
end

local function ledger(player, kind, amount, note)
	S.DataService.Mutate(player, "CrimeLedger", function(d)
		table.insert(d.Crime.Ledger, 1, { T = os.time(), Kind = kind, Amount = amount, Note = note or "" })
		while #d.Crime.Ledger > 30 do
			table.remove(d.Crime.Ledger)
		end
	end)
end

-- Polizei-Meldung: Einsatz in der Leitstelle + Funk + privater Hinweis an Polizei im Dienst (mit Ort und Uhrzeit)
function CrimeService.Alert(key, category, name, pos, desc, cooldown)
	local last = lastAlert[key]
	if last and os.clock() - last < (cooldown or 60) then
		return nil
	end
	lastAlert[key] = os.clock()
	local MapData = require(Shared.Config.MapData)
	local district = MapData.DistrictAt(pos.X, pos.Z)
	local call = S.DispatchService.CreateSystemCall(category, pos, desc, nil, { "Police" }, name)
	local stamp = os.date("!%H:%M", os.time() - 4 * 3600) -- Miami (UTC-4)
	S.RadioService.Broadcast("PD1", string.format("ALLE EINHEITEN: %s - %s (%s Uhr)%s", name, district, stamp, call and (" - Einsatz #" .. call.Id) or ""))
	for _, p in ipairs(Players:GetPlayers()) do
		if S.JobService.IsInFaction(p, "Police", true) then
			S.Push(p, "CrimeAlert", { Name = name, District = district, X = pos.X, Z = pos.Z, Time = stamp, CallId = call and call.Id, Desc = desc })
		end
	end
	return call
end

-- Oeffentlicher Status (Alarmlampen, Polizei-HUD) ------------------------------------------------------------
local function status(id)
	local f = folder:FindFirstChild(id)
	if not f then
		f = Instance.new("Folder")
		f.Name = id
		f.Parent = folder
	end
	return f
end

-- Juwelier ------------------------------------------------------------------------------------------------------
local function itemsOf(case)
	local list = {}
	local holder = case:FindFirstChild("Items")
	for _, p in ipairs(holder and holder:GetChildren() or {}) do
		if p:IsA("BasePart") and p:GetAttribute("ItemId") then
			table.insert(list, p)
		end
	end
	return list
end

local function setItemVisible(item, on)
	item:SetAttribute("Taken", not on)
	for _, d in ipairs(item:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Transparency = on and (d:GetAttribute("OrigTransp") or 0) or 1
		end
	end
	item.Transparency = on and (item:GetAttribute("OrigTransp") or 0) or 1
	local pr = item:FindFirstChild("InteractPrompt")
	if pr then
		pr.Enabled = false
	end
end

local function enableTake(case, on)
	for _, it in ipairs(itemsOf(case)) do
		local pr = it:FindFirstChild("InteractPrompt")
		if pr then
			pr.Enabled = on and not it:GetAttribute("Taken")
		end
	end
end

-- Beutestand fuer das Raub-HUD
local function publishJewel()
	local total, taken = 0, 0
	for _, it in ipairs(CollectionService:GetTagged("JewelItem")) do
		if it:IsDescendantOf(workspace) then
			total += 1
			if it:GetAttribute("Taken") then
				taken += 1
			end
		end
	end
	local st = status("Jeweler")
	st:SetAttribute("LootTotal", total)
	st:SetAttribute("LootTaken", taken)
end

function CrimeService.ResetCase(case)
	S.DestructionService.Repair(case)
	for _, it in ipairs(itemsOf(case)) do
		setItemVisible(it, true)
	end
	enableTake(case, false)
	case:SetAttribute("ResetAt", 0)
	publishJewel()
end

local function jewelCanStrike(player, case)
	local ok, why = CrimeService.Eligible(player)
	if not ok then
		return false, why
	end
	if policeOnDuty() < minPolice(Crime.Jeweler.MinPolice) then
		return false, string.format("Zu wenig Polizei im Dienst (%d noetig)", minPolice(Crime.Jeweler.MinPolice))
	end
	return true
end

local function jewelBroken(player, case)
	case:SetAttribute("ResetAt", os.time() + Crime.Jeweler.ResetSeconds)
	enableTake(case, true)
	S.WantedService.Crime(player, "Jeweler", "Juwelierueberfall")
	local g = case:FindFirstChild("Glass", true)
	local pos = g and g.Position or root(player).Position
	local call = CrimeService.Alert("Jeweler", Crime.Jeweler.CallCategory, Crime.Jeweler.CallName, pos,
		"Alarm: Vitrine eingeschlagen - Juwelier wird gerade ausgeraubt", Crime.Jeweler.AlertCooldown)
	if call then
		jeweler.CallId = call.Id
	end
	jeweler.BrokenAt = os.time()
	local st = status("Jeweler")
	st:SetAttribute("Alarm", true)
	st:SetAttribute("State", "Active")
	st:SetAttribute("CallId", jeweler.CallId or 0)
	st:SetAttribute("Since", os.time())
	task.delay(180, function()
		if os.time() - jeweler.BrokenAt >= 179 then
			st:SetAttribute("Alarm", false)
			st:SetAttribute("State", "Ready")
		end
	end)
	-- Sperrzeit serverseitig: Vitrine nach 10 Minuten zuruecksetzen (alle Spieler sehen den neuen Zustand)
	task.delay(Crime.Jeweler.ResetSeconds, function()
		if case.Parent and case:GetAttribute("State") == "Broken" then
			CrimeService.ResetCase(case)
		end
	end)
end

-- Schmuckstueck entnehmen (InteractType "JewelTake")
local function takeJewel(player, item)
	if not lootAllowed(player, item) then
		return
	end
	local case = item:FindFirstAncestorWhichIsA("Model")
	while case and not CollectionService:HasTag(case, "Destructible") do
		case = case.Parent and case.Parent:FindFirstAncestorWhichIsA("Model")
	end
	if not case or case:GetAttribute("State") ~= "Broken" then
		return S.Push(player, "Notify", { Text = "Die Vitrine ist verschlossen", Kind = "error" })
	end
	if item:GetAttribute("Taken") then
		return S.Push(player, "Notify", { Text = "Schon weg", Kind = "error" })
	end
	local ok, why = CrimeService.Eligible(player)
	if not ok then
		return S.Push(player, "Notify", { Text = why, Kind = "error" })
	end
	local id = item:GetAttribute("ItemId")
	local def = Items.Defs[id]
	if not def then
		return
	end
	local d = S.DataService.Get(player)
	local can, err = S.InventoryService.CanAdd(d, id, 1)
	if not can then
		return S.Push(player, "Notify", { Text = err, Kind = "error" })
	end
	-- zuerst als genommen markieren (kein Doppeltes Entnehmen), dann ins Inventar
	setItemVisible(item, false)
	local added = S.InventoryService.Add(player, id, 1, "Juwelier")
	if not added then
		setItemVisible(item, true)
		enableTake(case, true)
		return S.Push(player, "Notify", { Text = "Kein Platz im Inventar", Kind = "error" })
	end
	-- wer Beute nimmt, wird gesucht (mindestens die Sterne fuer den Juwelier)
	if S.WantedService.Level(player) < Crime.Stars.Jeweler then
		S.WantedService.Raise(player, Crime.Stars.Jeweler, "Juwelierueberfall")
	end
	ledger(player, "Beute", def.Value or 0, def.Name)
	publishJewel()
	S.Push(player, "Notify", { Text = def.Name .. " eingesteckt (Wert ca. $" .. (def.Value or 0) .. ")", Kind = "warning" })
	S.Log("Jewel", player, nil, def.Name)
end

-- Bank -----------------------------------------------------------------------------------------------------------
local function bankModel()
	return CollectionService:GetTagged("BankVault")[1]
end

local function bankZone()
	local z = CollectionService:GetTagged("BankVaultZone")[1]
	return z
end

local function inZone(player, zone, margin)
	local r = root(player)
	if not r or not zone then
		return false
	end
	local rel = zone.CFrame:PointToObjectSpace(r.Position)
	local h = zone.Size / 2 + Vector3.new(margin or 0, 6, margin or 0)
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z
end

local function lootSpots()
	local list = {}
	for _, p in ipairs(CollectionService:GetTagged("BankLoot")) do
		if p:IsDescendantOf(workspace) then
			table.insert(list, p)
		end
	end
	return list
end

local function setLoot(p, on)
	p:SetAttribute("Taken", not on)
	for _, d in ipairs(p:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Transparency = on and (d:GetAttribute("OrigTransp") or 0) or 1
		end
	end
	p.Transparency = on and (p:GetAttribute("OrigTransp") or 0) or 1
	local pr = p:FindFirstChild("InteractPrompt")
	if pr then
		pr.Enabled = on and bank.State == "Open" and (not p:GetAttribute("BehindGate") or bank.GateOpen == true)
	end
end

-- Schwenkt ein Modell um seine Scharnierkante (fuer alle sichtbar, serverseitig)
local swingToken = setmetatable({}, { __mode = "k" })
local function swing(model, closed, hingeX, degrees, open, seconds)
	local token = {}
	swingToken[model] = token
	task.spawn(function()
		local hinge = closed * CFrame.new(hingeX, 0, 0)
		local rel = hinge:ToObjectSpace(closed)
		local steps = math.max(1, math.floor(seconds * 20))
		for i = 1, steps do
			if swingToken[model] ~= token then
				return
			end
			local a = i / steps
			a = 1 - (1 - a) ^ 2
			local deg = open and degrees * a or degrees * (1 - a)
			model:PivotTo(hinge * CFrame.Angles(0, math.rad(deg), 0) * rel)
			task.wait(0.05)
		end
	end)
end

local vaultClosed, vaultSign
local function setVaultDoor(open)
	local v = bankModel()
	local door = v and v:FindFirstChild("VaultDoor", true)
	if not door then
		return
	end
	for _, d in ipairs(door:IsA("Model") and door:GetDescendants() or { door }) do
		if d:IsA("BasePart") then
			d.CanCollide = not open
		end
	end
	vaultClosed = vaultClosed or door:GetPivot()
	local hingeX = -(door:GetAttribute("HalfWidth") or 2.55)
	if not vaultSign then
		-- Tuer schwenkt in den Tresorraum hinein
		local zone = bankZone()
		local hinge = vaultClosed * CFrame.new(hingeX, 0, 0)
		local rel = hinge:ToObjectSpace(vaultClosed)
		local plus = (hinge * CFrame.Angles(0, math.rad(95), 0) * rel).Position
		local minus = (hinge * CFrame.Angles(0, math.rad(-95), 0) * rel).Position
		vaultSign = (not zone or (plus - zone.Position).Magnitude < (minus - zone.Position).Magnitude) and 1 or -1
	end
	swing(door, vaultClosed, hingeX, 95 * vaultSign, open, open and 1.4 or 0.1)
end

-- Gitterkaefig im Tresorraum
local gateClosed
local function gateModel()
	for _, g in ipairs(CollectionService:GetTagged("BankCageGate")) do
		if g:IsDescendantOf(workspace) then
			return g
		end
	end
end

local function setGate(open)
	bank.GateOpen = open
	local g = gateModel()
	if not g then
		bank.GateOpen = true -- ohne Kaefig ist die Beute direkt erreichbar
		return
	end
	gateClosed = gateClosed or g:GetPivot()
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "CageLock" then
			d.CanCollide = not open
		end
	end
	swing(g, gateClosed, -g:GetAttribute("HalfWidth"), -100, open, open and 0.9 or 0.1)
	local lock = g:FindFirstChild("CageLock", true)
	local pr = lock and lock:FindFirstChild("InteractPrompt")
	if pr then
		pr.Enabled = not open and bank.State == "Open"
	end
end

local function publishBank()
	local st = status("Bank")
	local total, taken = 0, 0
	for _, p in ipairs(CollectionService:GetTagged("BankLoot")) do
		if p:IsDescendantOf(workspace) then
			total += 1
			if p:GetAttribute("Taken") then
				taken += 1
			end
		end
	end
	st:SetAttribute("LootTotal", total)
	st:SetAttribute("LootTaken", taken)
	st:SetAttribute("GateOpen", bank.GateOpen == true)
	st:SetAttribute("State", bank.State)
	st:SetAttribute("Alarm", bank.State == "Fuse" or bank.State == "Open" or (bank.State == "Drill" and not bank.Silent))
	st:SetAttribute("CallId", bank.CallId or 0)
	st:SetAttribute("FuseAt", bank.FuseAt or 0)
	local n = 0
	for _ in pairs(bank.Crew) do
		n += 1
	end
	st:SetAttribute("CrewCount", n)
	st:SetAttribute("CooldownUntil", bank.CooldownUntil or 0)
	-- Sprengsatz/Bohrer nur anbieten, solange der Tresor zu und bereit ist (nicht waehrend Bohrer/Zuendung/offen)
	local vm = bankModel()
	for _, n in ipairs({ "BombSpot", "DrillSpot" }) do
		local spot = vm and vm:FindFirstChild(n)
		local pr = spot and spot:FindFirstChild("InteractPrompt")
		if pr then
			pr.Enabled = bank.State == "Ready"
		end
	end
end

local function resetBank()
	bank.State, bank.Crew, bank.CallId, bank.FuseAt, bank.Silent = "Ready", {}, nil, nil, nil
	if drillRig then
		drillRig:Destroy()
		drillRig, drillToken = nil, nil
	end
	-- niemand wird im Tresor eingesperrt: Spieler im Raum kommen vor die Tuer
	local zone, v = bankZone(), bankModel()
	local door = v and v:FindFirstChild("VaultDoor", true)
	if zone and door then
		local closed = vaultClosed or door:GetPivot()
		local dir = (closed.Position - zone.Position) * Vector3.new(1, 0, 1)
		local out = closed.Position + dir.Unit * 6
		for _, p in ipairs(Players:GetPlayers()) do
			if inZone(p, zone, 0) and p.Character then
				p.Character:PivotTo(CFrame.new(out.X, closed.Position.Y, out.Z))
			end
		end
	end
	setVaultDoor(false)
	setGate(false)
	for _, p in ipairs(lootSpots()) do
		p:SetAttribute("Taken", false)
		setLoot(p, true)
	end
	publishBank()
end

-- gemeinsame Pruefungen fuer Sprengsatz und Bohrer (false + Meldung an den Spieler, wenn nicht moeglich)
local function bankStartAllowed(player, item, itemText)
	local ok, why = CrimeService.Eligible(player)
	if not ok then
		S.Push(player, "Notify", { Text = why, Kind = "error" })
		return false
	end
	if bank.State ~= "Ready" then
		local text = bank.State == "Cooldown" and string.format("Der Tresor ist leer - in %d Min. wieder gefuellt", math.ceil(((bank.CooldownUntil or 0) - os.time()) / 60))
			or bank.State == "Drill" and "Am Tresor wird bereits gebohrt"
			or "Der Tresor ist bereits offen"
		S.Push(player, "Notify", { Text = text, Kind = "error" })
		return false
	end
	if policeOnDuty() < minPolice(Crime.Bank.MinPolice) then
		S.Push(player, "Notify", { Text = string.format("Zu wenig Polizei im Dienst (%d noetig)", minPolice(Crime.Bank.MinPolice)), Kind = "error" })
		return false
	end
	local d = S.DataService.Get(player)
	local cd = d.Crime.Cooldowns.Bank or 0
	if cd > os.time() then
		S.Push(player, "Notify", { Text = string.format("Du musst noch %d Min. warten", math.ceil((cd - os.time()) / 60)), Kind = "error" })
		return false
	end
	local hours = ((d.Stats.PlayTime or 0) + (player:GetAttribute("SessionStart") and (os.time() - player:GetAttribute("SessionStart")) or 0)) / 3600
	if Crime.Bank.MinPlayHours and hours < Crime.Bank.MinPlayHours and not RunService:IsStudio() then
		S.Push(player, "Notify", { Text = string.format("Erst ab %d Stunde(n) Spielzeit", Crime.Bank.MinPlayHours), Kind = "error" })
		return false
	end
	if S.InventoryService.Count(player, item) < 1 then
		S.Push(player, "Notify", { Text = "Du brauchst " .. itemText .. " (Schwarzmarkt)", Kind = "error" })
		return false
	end
	return true
end

-- Bohrer --------------------------------------------------------------------------------------------------------
local function removeDrillRig()
	drillToken = nil
	if drillRig then
		drillRig:Destroy()
		drillRig = nil
	end
end

local function drillAlarm()
	if bank.State ~= "Drill" or not bank.Silent then
		return
	end
	bank.Silent = false
	local v = bankModel()
	local pos = v and v:GetPivot().Position or Vector3.zero
	local call = CrimeService.Alert("Bank", Crime.Bank.CallCategory, Crime.Bank.CallName, pos, "Stiller Alarm: Erschuetterung an der Tresortuer - es wird gebohrt", 30)
	bank.CallId = call and call.Id
	publishBank()
end

local function startDrill(player, inst)
	if not bankStartAllowed(player, Crime.Bank.DrillItem, "einen Tresorbohrer") then
		return
	end
	bank.State = "Drill"
	local removed = S.InventoryService.Remove(player, Crime.Bank.DrillItem, 1, "Bank")
	if not removed then
		bank.State = "Ready"
		return
	end
	S.DataService.Mutate(player, "BankCooldown", function(dd)
		dd.Crime.Cooldowns.Bank = os.time() + Crime.Bank.PlayerCooldown
	end)
	bank.Crew = { [player] = true }
	bank.Silent = true
	bank.FuseAt = os.time() + Crime.Bank.DrillSeconds
	S.WantedService.Crime(player, "Bank", "Bankueberfall")
	publishBank()
	S.Push(player, "Notify", { Text = string.format("Bohrer laeuft - %d Sekunden. Stiller Alarm nach kurzer Zeit!", Crime.Bank.DrillSeconds), Kind = "warning" })
	S.Log("Heist", player, nil, "Bank: Bohrer angesetzt")
	-- sichtbarer Bohrer mit Funken, Rauch und Geraeusch
	removeDrillRig()
	local props = game:GetService("ServerStorage"):FindFirstChild("HeistProps")
	local tpl = props and props:FindFirstChild("BankDrillRig")
	local token = {}
	drillToken = token
	local count
	if tpl then
		drillRig = tpl:Clone()
		local base = drillRig.PrimaryPart or drillRig:FindFirstChild("RigBase")
		for _, d in ipairs(drillRig:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Smoke") then
				d.Enabled = true
			elseif d:IsA("Sound") then
				d.Looped = true
				d.Playing = true
			end
		end
		-- Polizei im Dienst kann den Bohrer abbauen
		if base then
			base:SetAttribute("InteractType", "BankDrillStop")
			base:SetAttribute("InteractText", "Bohrer abbauen")
			base:SetAttribute("ObjectText", "Tresorbohrer")
			base:SetAttribute("HoldDuration", 4)
			base:SetAttribute("Range", 8)
			base:SetAttribute("PromptKey", "G")
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(90, 30)
			bb.StudsOffset = Vector3.new(0, 9, 0)
			bb.AlwaysOnTop = true
			bb.MaxDistance = 45
			bb.Parent = base
			count = Instance.new("TextLabel")
			count.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
			count.BackgroundTransparency = 0.15
			count.Size = UDim2.fromScale(1, 1)
			count.Font = Enum.Font.GothamBlack
			count.TextSize = 18
			count.TextColor3 = Color3.fromRGB(255, 190, 60)
			count.Parent = bb
		end
		drillRig.Parent = workspace
		if base then
			CollectionService:AddTag(base, "Interactable")
		end
	end
	task.delay(Crime.Bank.SilentAlarm, drillAlarm)
	task.spawn(function()
		local lamp = drillRig and drillRig:FindFirstChild("RigLamp")
		while drillToken == token and bank.State == "Drill" do
			local left = math.max(0, (bank.FuseAt or 0) - os.time())
			if count then
				count.Text = string.format("%d:%02d", left // 60, left % 60)
			end
			if lamp then
				lamp.Transparency = lamp.Transparency == 0 and 0.7 or 0
			end
			if left <= 0 then
				break
			end
			task.wait(0.5)
		end
		if drillToken ~= token or bank.State ~= "Drill" then
			return
		end
		removeDrillRig()
		if bank.Silent then
			drillAlarm()
		end
		S.DestructionService.PlaySound(inst, Crime.Sounds.Punch, Crime.Sounds.Volume.Metal, 0.5)
		openVault("Tresortuer aufgebohrt!")
	end)
end

-- Polizei baut den Bohrer ab: Tresor bleibt zu, Ueberfall gescheitert
local function stopDrill(player)
	if bank.State ~= "Drill" then
		return
	end
	if not S.JobService.IsInFaction(player, "Police", true) then
		return S.Push(player, "Notify", { Text = "Nur die Polizei im Dienst kann den Bohrer abbauen", Kind = "error" })
	end
	removeDrillRig()
	bank.State, bank.Crew, bank.FuseAt, bank.Silent = "Ready", {}, nil, nil
	publishBank()
	S.Push(player, "Notify", { Text = "Bohrer abgebaut - der Tresor ist gesichert", Kind = "success" })
	S.RadioService.Broadcast("DISP", string.format("#%s Miami State Bank: Bohrer sichergestellt, Tresor zu.", tostring(bank.CallId or "-")))
	if bank.CallId then
		S.DispatchService.CloseSystem(bank.CallId, "Bohrer sichergestellt")
		bank.CallId = nil
	end
	S.Log("Heist", player, nil, "Bank: Bohrer abgebaut")
end

local function plantBomb(player, inst)
	if not bankStartAllowed(player, Crime.Bank.BombItem, "einen Sprengsatz") then
		return
	end
	-- atomar: Zustand zuerst setzen (kein doppeltes Ausloesen), dann Sprengsatz verbrauchen
	bank.State = "Fuse"
	local removed = S.InventoryService.Remove(player, Crime.Bank.BombItem, 1, "Bank")
	if not removed then
		bank.State = "Ready"
		return
	end
	S.DataService.Mutate(player, "BankCooldown", function(dd)
		dd.Crime.Cooldowns.Bank = os.time() + Crime.Bank.PlayerCooldown
	end)
	bank.Crew = { [player] = true }
	bank.FuseAt = os.time() + Crime.Bank.FuseSeconds
	S.WantedService.Crime(player, "Bank", "Bankueberfall")
	local call = CrimeService.Alert("Bank", Crime.Bank.CallCategory, Crime.Bank.CallName, inst.Position,
		"Alarm im Tresorraum - Sprengsatz am Tresor", 30)
	bank.CallId = call and call.Id
	publishBank()
	S.Push(player, "Notify", { Text = string.format("Sprengsatz scharf - %d Sekunden! Abstand halten.", Crime.Bank.FuseSeconds), Kind = "warning" })
	S.Log("Heist", player, nil, "Bank: Sprengsatz angebracht")
	-- Zuendung: sichtbarer Sprengsatz an der Tuer mit Countdown
	local beep = Instance.new("Sound")
	beep.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	beep.Volume = Crime.Sounds.Volume.Beep
	beep.RollOffMode = Enum.RollOffMode.InverseTapered
	beep.RollOffMinDistance = 6
	beep.RollOffMaxDistance = 45
	beep.Parent = inst
	local charge = Instance.new("Part")
	charge.Name = "VaultCharge"
	charge.Anchored, charge.CanCollide, charge.CanQuery, charge.CanTouch = true, false, false, false
	charge.Size = Vector3.new(1.8, 1.2, 0.5)
	charge.Color = Color3.fromRGB(44, 46, 50)
	charge.Material = Enum.Material.Metal
	charge.CFrame = inst.CFrame
	charge.Parent = workspace
	local led = Instance.new("Part")
	led.Name = "ChargeLed"
	led.Anchored, led.CanCollide, led.CanQuery, led.CanTouch = true, false, false, false
	led.Size = Vector3.new(0.3, 0.3, 0.56)
	led.Material = Enum.Material.Neon
	led.Color = Color3.fromRGB(255, 40, 40)
	led.CFrame = inst.CFrame * CFrame.new(0.55, 0.3, 0)
	led.Parent = charge
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(70, 30)
	bb.StudsOffset = Vector3.new(0, 1.6, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 40
	bb.Parent = charge
	local count = Instance.new("TextLabel")
	count.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
	count.BackgroundTransparency = 0.15
	count.Size = UDim2.fromScale(1, 1)
	count.Font = Enum.Font.GothamBlack
	count.TextSize = 18
	count.TextColor3 = Color3.fromRGB(255, 70, 70)
	count.Parent = bb
	for i = Crime.Bank.FuseSeconds, 1, -1 do
		inst:SetAttribute("Fuse", i)
		count.Text = string.format("0:%02d", i)
		led.Transparency = 0
		beep:Play()
		task.wait(0.5)
		led.Transparency = 0.8
		task.wait(0.5)
	end
	beep:Destroy()
	charge:Destroy()
	inst:SetAttribute("Fuse", nil)
	local ex = Instance.new("Explosion")
	ex.Position = inst.Position
	ex.BlastPressure = 0
	ex.BlastRadius = 6
	ex.DestroyJointRadiusPercent = 0
	ex.Parent = workspace
	S.DestructionService.PlaySound(inst, Crime.Sounds.Explosion, Crime.Sounds.Volume.Explosion)
	-- Personen direkt am Tresor werden verletzt (ueber MedicalService, nicht toedlich)
	for _, p in ipairs(Players:GetPlayers()) do
		local r = root(p)
		if r and (r.Position - inst.Position).Magnitude < 8 and S.MedicalService then
			S.MedicalService.Damage(p, 30, "Explosion")
		end
	end
	openVault("Tresor gesprengt!")
end

-- Tresor ist offen (nach Sprengung oder Bohrung): Beute frei, Abklingzeit, Ende nach 6 Minuten
openVault = function(radioText)
	setVaultDoor(true)
	bank.State = "Open"
	bank.Silent = false
	setGate(false) -- Kaefig bleibt zu, bis er aufgebrochen wird
	for _, p in ipairs(lootSpots()) do
		setLoot(p, not p:GetAttribute("Taken"))
	end
	publishBank()
	S.RadioService.Broadcast("DISP", string.format("#%s Miami State Bank: %s", tostring(bank.CallId or "-"), radioText))
	-- Abklingzeit: danach Tresor wieder zu und gefuellt
	bank.CooldownUntil = os.time() + Crime.Bank.Cooldown
	task.delay(Crime.Bank.Cooldown, function()
		resetBank()
		if bank.CallId then
			S.DispatchService.CloseSystem(bank.CallId, "Tresor gesichert")
		end
	end)
	-- nach 6 Minuten gilt der Ueberfall als beendet (Alarm aus, Tresor bleibt leer bis zum Reset)
	task.delay(360, function()
		if bank.State == "Open" then
			bank.State = "Cooldown"
			bank.Crew = {}
			for _, p in ipairs(lootSpots()) do
				local pr = p:FindFirstChild("InteractPrompt")
				if pr then
					pr.Enabled = false
				end
			end
			local g = gateModel()
			local lock = g and g:FindFirstChild("CageLock", true)
			local lp = lock and lock:FindFirstChild("InteractPrompt")
			if lp then
				lp.Enabled = false
			end
			publishBank()
		end
	end)
end

-- Gitter im Tresor aufbrechen (E halten)
local function breakGate(player, inst)
	if bank.State ~= "Open" or bank.GateOpen then
		return
	end
	local ok, why = CrimeService.Eligible(player)
	if not ok then
		return S.Push(player, "Notify", { Text = why, Kind = "error" })
	end
	local r = root(player)
	if not r or (r.Position - inst.Position).Magnitude > 12 then
		return
	end
	if not bank.Crew[player] then
		bank.Crew[player] = true
		S.WantedService.Raise(player, Crime.Stars.Bank, "Bankueberfall")
	end
	S.DestructionService.PlaySound(inst, Crime.Sounds.Punch, Crime.Sounds.Volume.Metal, 0.7)
	setGate(true)
	for _, p in ipairs(lootSpots()) do
		setLoot(p, not p:GetAttribute("Taken"))
	end
	publishBank()
	S.Log("Heist", player, nil, "Bank: Gitter aufgebrochen")
end

-- Serverseitig: pro Spieler nur ein Beutestueck je kurzem Zeitfenster und nur aus der Naehe
local lastLoot = setmetatable({}, { __mode = "k" })
lootAllowed = function(player, part)
	local now = os.clock()
	if lastLoot[player] and now - lastLoot[player] < 0.45 then
		return false
	end
	local r = root(player)
	if not r or (r.Position - part.Position).Magnitude > 11 then
		return false
	end
	lastLoot[player] = now
	return true
end

local function takeBankLoot(player, spot)
	if not lootAllowed(player, spot) then
		return
	end
	if bank.State ~= "Open" then
		return S.Push(player, "Notify", { Text = "Der Tresor ist verschlossen", Kind = "error" })
	end
	if spot:GetAttribute("BehindGate") and not bank.GateOpen then
		return S.Push(player, "Notify", { Text = "Das Gitter ist noch verschlossen", Kind = "error" })
	end
	if spot:GetAttribute("Taken") then
		return S.Push(player, "Notify", { Text = "Schon leer", Kind = "error" })
	end
	local ok, why = CrimeService.Eligible(player)
	if not ok then
		return S.Push(player, "Notify", { Text = why, Kind = "error" })
	end
	local kind = spot:GetAttribute("LootType")
	local itemId
	if kind == "Gold" then
		itemId = "GoldBar"
	elseif kind == "Jewel" then
		itemId = Crime.Bank.JewelBox[rng:NextInteger(1, #Crime.Bank.JewelBox)]
	end
	if itemId then
		local can, err = S.InventoryService.CanAdd(S.DataService.Get(player), itemId, 1)
		if not can then
			return S.Push(player, "Notify", { Text = err, Kind = "error" })
		end
	end
	setLoot(spot, false) -- zuerst sperren: jedes Beutestueck genau einmal
	if not bank.Crew[player] then
		bank.Crew[player] = true
		S.WantedService.Raise(player, Crime.Stars.Bank, "Bankueberfall")
	end
	publishBank()
	if kind == "Cash" or kind == "Cart" then
		local range = kind == "Cart" and Crime.Bank.CartBundle or Crime.Bank.CashBundle
		local amount = math.floor(rng:NextInteger(range[1], range[2]) / 10) * 10
		local got, where = S.WantedService.AddIllegalIncome(player, amount, kind == "Cart" and "Banktresor (Geldwagen)" or "Banktresor (Bargeld)")
		S.Push(player, "Notify", { Text = string.format("+$%d%s", got, where == "black" and " Schwarzgeld" or ""), Kind = "warning" })
		S.Log("Heist", player, nil, "Bank Bargeld $" .. got)
	else
		local added = S.InventoryService.Add(player, itemId, 1, "Bank")
		if not added then
			setLoot(spot, true)
			return S.Push(player, "Notify", { Text = "Kein Platz im Inventar", Kind = "error" })
		end
		ledger(player, "Beute", Items.Defs[itemId].Value or 0, Items.Defs[itemId].Name)
		S.Push(player, "Notify", { Text = Items.Defs[itemId].Name .. " eingepackt", Kind = "warning" })
		S.Log("Heist", player, nil, "Bank " .. itemId)
	end
end

-- Hehler -----------------------------------------------------------------------------------------------------------
function CrimeService.FenceOffer(player)
	local d = S.DataService.Get(player)
	if not d then
		return {}
	end
	local list, total = {}, 0
	for id, n in pairs(d.Inventory.Items) do
		local def = Items.Defs[id]
		if def and def.Category == "Loot" and def.Value and n > 0 then
			local net = math.floor(def.Value * (1 - Crime.Fence.Cut))
			table.insert(list, { Id = id, Name = def.Name, Count = n, Value = def.Value, Net = net })
			total += net * n
		end
	end
	table.sort(list, function(a, b)
		return a.Net > b.Net
	end)
	local t = os.time()
	local capLeft = Crime.Fence.HourlyCap
	if t - (d.Crime.CapWindowStart or 0) < 3600 then
		capLeft = Crime.Fence.HourlyCap - (d.Crime.CapEarned or 0)
	end
	return { Items = list, Total = total, Cut = Crime.Fence.Cut, CapLeft = math.max(0, capLeft), Wanted = (d.Record.WantedLevel or 0) > 0 }
end

-- itemId optional: nur diesen Gegenstand verkaufen, sonst alles
function CrimeService.Fence(player, itemId)
	if lastAction[player] and os.clock() - lastAction[player] < 1 then
		return false, "Bitte kurz warten"
	end
	lastAction[player] = os.clock()
	if not S.InteractionService.NearestOfType(player, "Fence", Crime.Fence.Range) and not (S.DealerService and S.DealerService.IsNear(player, 32)) then
		return false, "Kein Hehler in der Naehe"
	end
	local d = S.DataService.Get(player)
	if d.Job.OnDuty then
		return false, "Der Hehler redet nicht mit dir."
	end
	if itemId ~= nil and (typeof(itemId) ~= "string" or not Items.Defs[itemId]) then
		return false, "Ungueltig"
	end
	local t = os.time()
	local windowStart, earned = d.Crime.CapWindowStart or 0, d.Crime.CapEarned or 0
	if t - windowStart >= 3600 then
		windowStart, earned = t, 0
	end
	local capLeft = Crime.Fence.HourlyCap - earned
	if capLeft <= 0 then
		return false, string.format("Der Hehler nimmt erst in %d Min. wieder etwas an", math.ceil((windowStart + 3600 - t) / 60))
	end
	local sell, payout, value = {}, 0, 0
	for id, n in pairs(d.Inventory.Items) do
		local def = Items.Defs[id]
		if def and def.Category == "Loot" and def.Value and n > 0 and (itemId == nil or itemId == id) then
			local net = math.floor(def.Value * (1 - Crime.Fence.Cut))
			local can = math.min(n, math.floor((capLeft - payout) / net))
			if can > 0 then
				sell[id] = can
				payout += can * net
				value += can * def.Value
			end
		end
	end
	if payout <= 0 then
		return false, "Keine passende Beute dabei (oder das Limit ist erreicht)"
	end
	-- Beute entnehmen + Limit buchen in EINEM Mutate
	local ok, err = S.DataService.Mutate(player, "Fence", function(dd)
		for id, n in pairs(sell) do
			if (dd.Inventory.Items[id] or 0) < n then
				return false, "Beute hat sich veraendert"
			end
		end
		for id, n in pairs(sell) do
			local rest = dd.Inventory.Items[id] - n
			dd.Inventory.Items[id] = rest > 0 and rest or nil
		end
		dd.Crime.CapWindowStart, dd.Crime.CapEarned = windowStart, earned + payout
	end)
	if not ok then
		return false, err
	end
	local got, where = S.WantedService.AddIllegalIncome(player, payout, "Hehler")
	if got <= 0 then
		S.DataService.Mutate(player, "FenceRollback", function(dd)
			for id, n in pairs(sell) do
				dd.Inventory.Items[id] = (dd.Inventory.Items[id] or 0) + n
			end
			dd.Crime.CapEarned -= payout
		end)
		return false, "Geschaeft geplatzt"
	end
	S.Log("Fence", player, nil, string.format("$%d (Wert $%d, %s)", payout, value, where))
	if where == "black" then
		return true, string.format("Verkauft fuer $%d - als Schwarzgeld gesperrt, bis die Fahndung endet", payout)
	end
	return true, string.format("Verkauft fuer $%d - aufs Konto gebucht (Wert $%d, %d %% Abschlag)", payout, value, Crime.Fence.Cut * 100)
end

-- Polizei / Status -----------------------------------------------------------------------------------------------
function CrimeService.ActiveForPolice()
	local list = {}
	if bank.State == "Fuse" or bank.State == "Open" or (bank.State == "Drill" and not bank.Silent) then
		local n = 0
		for _ in pairs(bank.Crew) do
			n += 1
		end
		local bm = bankModel()
		local bp = bm and bm:GetPivot().Position or Vector3.zero
		table.insert(list, { Id = "Bank", Name = Crime.Bank.Name, State = bank.State == "Fuse" and "Sprengsatz scharf" or bank.State == "Drill" and "Tresor wird aufgebohrt" or "Tresor offen", Crew = n, CallId = bank.CallId, X = bp.X, Z = bp.Z })
	end
	if os.time() - jeweler.BrokenAt < 180 then
		local jp = Vector3.zero
		for _, m in ipairs(CollectionService:GetTagged("Destructible")) do
			if m:GetAttribute("DKind") == "JewelCase" then
				jp = m:GetPivot().Position
				break
			end
		end
		table.insert(list, { Id = "Jeweler", Name = Crime.Jeweler.Name, State = "Vitrinen eingeschlagen", Crew = 0, CallId = jeweler.CallId, X = jp.X, Z = jp.Z, Since = jeweler.BrokenAt })
	end
	for _, fn in ipairs(providers.Active) do
		local e = fn()
		if e then
			table.insert(list, e)
		end
	end
	return list
end

function CrimeService.IsCrew(player)
	return bank.Crew[player] == true and (bank.State == "Fuse" or bank.State == "Drill" or bank.State == "Open") and inZone(player, bankZone(), 10)
end

-- Im Tresorraum wird keine Login-Position gespeichert (die Tuer kann beim naechsten Betreten zu sein)
function CrimeService.InVault(player)
	if inZone(player, bankZone(), 1) then
		return true
	end
	for _, fn in ipairs(providers.Inside) do
		if fn(player) then
			return true
		end
	end
	return false
end

-- Weitere Tatorte haengen sich hier ein (Polizei-Liste, Login-Schutz, Test-Reset) und nutzen dieselben Helfer
function CrimeService.AddSite(handlers)
	for k, fn in pairs(handlers) do
		table.insert(providers[k], fn)
	end
end
function CrimeService.Status(id)
	return status(id)
end
function CrimeService.MinPolice(n)
	return minPolice(n)
end
function CrimeService.Ledger(...)
	return ledger(...)
end
function CrimeService.LootAllowed(player, part)
	return lootAllowed(player, part)
end

function CrimeService.OnArrest(player)
	bank.Crew[player] = nil
	publishBank()
end

function CrimeService.State(player)
	return { Bank = bank.State, BankCrew = bank.Crew[player] == true, Wanted = S.WantedService.Status(player) }
end

-- Kompatibilitaet (Prompt 09): Abbrechen gibt es im neuen Ablauf nicht mehr
function CrimeService.Cancel()
	return false, "Nichts zum Abbrechen"
end

function CrimeService.Register(id, handler)
	activities[id] = handler
end
function CrimeService.Activity(player, id, ...)
	local h = activities[id]
	if not h or not (Crime.Activities[id] and Crime.Activities[id].Enabled) then
		return false, "Nicht verfuegbar"
	end
	return h(player, ...)
end

-- Studio-Tests
function CrimeService._setTestMinPolice(n)
	testMinPolice = n
end
function CrimeService._resetAll()
	for _, c in ipairs(CollectionService:GetTagged("Destructible")) do
		if c:GetAttribute("DKind") == "JewelCase" then
			CrimeService.ResetCase(c)
		end
	end
	resetBank()
	for _, fn in ipairs(providers.Reset) do
		fn()
	end
	table.clear(lastAlert)
end

function CrimeService.Start()
	folder = ReplicatedStorage:FindFirstChild("MiamiCrime") or Instance.new("Folder")
	folder.Name = "MiamiCrime"
	folder.Parent = ReplicatedStorage
	status("Bank")
	status("Jeweler")
	-- Ausgangszustand der Weltobjekte merken
	for _, tag in ipairs({ "JewelItem", "BankLoot" }) do
		for _, p in ipairs(CollectionService:GetTagged(tag)) do
			for _, d in ipairs(p:GetDescendants()) do
				if d:IsA("BasePart") then
					d:SetAttribute("OrigTransp", d.Transparency)
				end
			end
			p:SetAttribute("OrigTransp", p.Transparency)
		end
	end
	S.DestructionService.RegisterKind("JewelCase", { CanStrike = jewelCanStrike, OnBroken = jewelBroken })
	for _, c in ipairs(CollectionService:GetTagged("Destructible")) do
		if c:GetAttribute("DKind") == "JewelCase" then
			task.defer(CrimeService.ResetCase, c)
		end
	end
	resetBank()
	publishJewel()
	S.InteractionService.Register("JewelTake", takeJewel)
	S.InteractionService.Register("BankGate", breakGate)
	-- Sprengsatz an der Bank abgeschafft: der Tresor geht nur noch mit dem Bohrer auf (plantBomb bleibt fuer spaeter)
	local _ = plantBomb
	S.InteractionService.Register("BankDrill", startDrill)
	S.InteractionService.Register("BankDrillStop", stopDrill)
	S.InteractionService.Register("BankLoot", takeBankLoot)
	S.InteractionService.Register("Fence", function(player)
		S.Push(player, "OpenFence", CrimeService.FenceOffer(player))
	end)
	Players.PlayerRemoving:Connect(function(p)
		bank.Crew[p] = nil
	end)
end

return CrimeService
