-- VillaHeistService: Einbruch in die Villa Del Mar (Weltobjekte aus Bauschritt 91_VillaHeist). Alles serverseitig.
-- * Tagsueber ist das Anwesen abgeschlossen und bewacht: Tor, Glasfronten und Haustuer lassen sich nicht oeffnen.
-- * Nachts (Crime.Villa.ArmedFrom..ArmedTo, Spieluhr) ist die Alarmanlage scharf und ein Einbruch moeglich:
--   1. Tor aufbrechen (E halten, leise)
--   2. ins Haus: Glasfront einschlagen (F, DestructionService, DKind "VillaGlass") oder Sprengsatz an der Haustuer
--      -> Alarm, Einsatz in der Leitstelle, Fahndungssterne
--   3. Tresore knacken (E halten) und die Beute einzeln einpacken (Bargeld als Schwarzgeld, Wertsachen ins Inventar)
-- * Nach dem Alarm (6 Min.) wird die Villa gesichert: Tor/Tuer zu, Scheiben neu, Personen vor das Tor gebracht.
--   Die Tresore bleiben bis zum Ablauf der Abklingzeit leer.
-- * Oeffentlicher Status: ReplicatedStorage.MiamiCrime.Villa (Armed, State, Alarm, Beutestand) fuer HUD und Lampen.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("MiamiShared")
local Crime = require(Shared.Config.Crime)
local Items = require(Shared.Config.Items)

local V = Crime.Villa
local ALARM_SECONDS = 360
local VillaHeistService = {}
local S
local site
local rng = Random.new()
-- State: "Secured" (zu) | "Open" (Tor aufgebrochen, noch kein Alarm) | "Fuse" (Sprengsatz scharf) | "Alarm" | "Cooldown"
local villa = { State = "Secured", Crew = {}, CallId = nil, BreachAt = 0, CooldownUntil = 0, GateOpen = false, DoorOpen = false }
local closed = {} -- [Model] = CFrame im geschlossenen Zustand

function VillaHeistService.Init(services)
	S = services
end

local function root(p)
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart")
end

local function armed()
	local t = Lighting.ClockTime
	if V.ArmedFrom > V.ArmedTo then
		return t >= V.ArmedFrom or t < V.ArmedTo
	end
	return t >= V.ArmedFrom and t < V.ArmedTo
end
VillaHeistService.Armed = armed

local function notify(player, text, kind)
	S.Push(player, "Notify", { Text = text, Kind = kind or "error" })
end

local function part(name)
	return site and site:FindFirstChild(name, true)
end

local function inBox(player, box, margin)
	local r = root(player)
	if not r or not box then
		return false
	end
	local rel = box.CFrame:PointToObjectSpace(r.Position)
	local h = box.Size / 2 + Vector3.new(margin or 0, 4, margin or 0)
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z
end

local function tagged(tag)
	local list = {}
	for _, x in ipairs(CollectionService:GetTagged(tag)) do
		if site and x:IsDescendantOf(site) then
			table.insert(list, x)
		end
	end
	return list
end

-- Beute / Status ----------------------------------------------------------------------------------------------------
local function setLoot(p, on)
	p:SetAttribute("Taken", not on)
	for _, d in ipairs(p:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Transparency = on and (d:GetAttribute("OrigTransp") or 0) or 1
		end
	end
	p.Transparency = on and (p:GetAttribute("OrigTransp") or 0) or 1
	local safe = p:FindFirstAncestor("VillaSafe")
	local pr = p:FindFirstChild("InteractPrompt")
	if pr then
		pr.Enabled = on and villa.State == "Alarm" and safe ~= nil and safe:GetAttribute("Open") == true
	end
end

local function publish()
	local st = S.CrimeService.Status("Villa")
	local total, taken = 0, 0
	for _, p in ipairs(tagged("VillaLoot")) do
		total += 1
		if p:GetAttribute("Taken") then
			taken += 1
		end
	end
	local n = 0
	for _ in pairs(villa.Crew) do
		n += 1
	end
	st:SetAttribute("Armed", armed())
	st:SetAttribute("State", villa.State)
	st:SetAttribute("Alarm", villa.State == "Alarm")
	st:SetAttribute("CallId", villa.CallId or 0)
	st:SetAttribute("LootTotal", total)
	st:SetAttribute("LootTaken", taken)
	st:SetAttribute("CrewCount", n)
	st:SetAttribute("GateOpen", villa.GateOpen)
	st:SetAttribute("CooldownUntil", villa.CooldownUntil)
	st:SetAttribute("FuseAt", villa.FuseAt or 0)
end

-- Bewegliche Teile ---------------------------------------------------------------------------------------------------
local moveToken = setmetatable({}, { __mode = "k" })
local function moveTo(model, target, seconds)
	local token = {}
	moveToken[model] = token
	task.spawn(function()
		local from = model:GetPivot()
		local steps = math.max(1, math.floor(seconds * 20))
		for i = 1, steps do
			if moveToken[model] ~= token then
				return
			end
			local a = 1 - (1 - i / steps) ^ 2
			model:PivotTo(from:Lerp(target, a))
			task.wait(0.05)
		end
	end)
end

local function setCollide(model, on)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and not d:GetAttribute("NoCollide") then
			d.CanCollide = on
		end
	end
end

local function setGate(open)
	villa.GateOpen = open
	local g = part("VillaGate")
	if not g then
		return
	end
	closed[g] = closed[g] or g:GetPivot()
	local slide = g:GetAttribute("SlideZ") or -24
	moveTo(g, open and closed[g] * CFrame.new(0, 0, 0) + Vector3.new(0, 0, slide) or closed[g], open and 2.4 or 0.1)
	local lock = part("VillaGateLock")
	local pr = lock and lock:FindFirstChild("InteractPrompt")
	if pr then
		pr.Enabled = not open
	end
end

-- Haustuer: Fluegel schwenken nach innen auf (nach der Sprengung)
local function setDoor(open)
	villa.DoorOpen = open
	local doors = tagged("VillaFrontDoor")
	local zone = part("VillaHouseZone")
	local mid = Vector3.zero
	for _, d in ipairs(doors) do
		closed[d] = closed[d] or d:GetPivot()
		mid += closed[d].Position / #doors
	end
	for _, d in ipairs(doors) do
		local c = closed[d]
		setCollide(d, not open)
		if not open then
			moveTo(d, c, 0.1)
		else
			-- Scharnier an der Aussenkante des Fluegels, Drehrichtung ins Haus
			local _, size = d:GetBoundingBox()
			local hw = size.Z / 2 - 0.1
			local edge = ((c * CFrame.new(0, 0, hw)).Position - mid).Magnitude > ((c * CFrame.new(0, 0, -hw)).Position - mid).Magnitude and hw or -hw
			local hinge = c * CFrame.new(0, 0, edge)
			local rel = hinge:ToObjectSpace(c)
			local best, bestDot
			for _, deg in ipairs({ 100, -100 }) do
				local t = hinge * CFrame.Angles(0, math.rad(deg), 0) * rel
				local dot = zone and (t.Position - c.Position):Dot(zone.Position - c.Position) or 0
				if not bestDot or dot > bestDot then
					best, bestDot = t, dot
				end
			end
			moveTo(d, best, 0.35)
		end
	end
	local plant = part("VillaDoorPlant")
	local pr = plant and plant:FindFirstChild("InteractPrompt")
	if pr then
		pr.Enabled = not open
	end
end

local function setSafe(safe, open)
	safe:SetAttribute("Open", open)
	local door = safe:FindFirstChild("SafeDoor")
	if door then
		closed[door] = closed[door] or door:GetPivot()
		local c = closed[door]
		local hinge = c * CFrame.new(-(door:GetAttribute("HalfWidth") or 1.6), 0, 0)
		local rel = hinge:ToObjectSpace(c)
		moveTo(door, open and (hinge * CFrame.Angles(0, math.rad(105), 0) * rel) or c, open and 1.2 or 0.1)
		setCollide(door, not open)
	end
	local lock = safe:FindFirstChild("SafeLock", true)
	local pr = lock and lock:FindFirstChild("InteractPrompt")
	if pr then
		pr.Enabled = not open and villa.State == "Alarm"
	end
	for _, p in ipairs(safe:GetDescendants()) do
		if CollectionService:HasTag(p, "VillaLoot") then
			setLoot(p, not p:GetAttribute("Taken"))
		end
	end
end

local function refreshPrompts()
	for _, safe in ipairs(tagged("VillaSafe")) do
		local lock = safe:FindFirstChild("SafeLock", true)
		local pr = lock and lock:FindFirstChild("InteractPrompt")
		if pr then
			pr.Enabled = not safe:GetAttribute("Open") and villa.State == "Alarm"
		end
		for _, p in ipairs(safe:GetDescendants()) do
			if CollectionService:HasTag(p, "VillaLoot") then
				setLoot(p, not p:GetAttribute("Taken"))
			end
		end
	end
end

-- Sichern: Tor/Tuer zu, Scheiben neu, niemand bleibt eingeschlossen ---------------------------------------------------
local function secure(refill)
	local zone = part("VillaZone")
	local out = part("VillaExit")
	for _, p in ipairs(Players:GetPlayers()) do
		if zone and out and inBox(p, zone, 0) and p.Character then
			p.Character:PivotTo(out.CFrame + Vector3.new(0, 3, 0))
		end
	end
	setGate(false)
	setDoor(false)
	for _, m in ipairs(tagged("Destructible")) do
		if m:GetAttribute("DKind") == "VillaGlass" then
			S.DestructionService.Repair(m)
		end
	end
	for _, safe in ipairs(tagged("VillaSafe")) do
		if refill then
			for _, p in ipairs(safe:GetDescendants()) do
				if CollectionService:HasTag(p, "VillaLoot") then
					p:SetAttribute("Taken", false)
				end
			end
		end
		setSafe(safe, false)
	end
	villa.Crew = {}
	publish()
end

local function reset()
	villa.State, villa.CallId, villa.FuseAt, villa.CooldownUntil, villa.BreachAt = "Secured", nil, nil, 0, 0
	secure(true)
end

-- Gemeinsame Pruefung fuer jeden Einbruchsschritt
local function canBreak(player, needItemCooldown)
	local ok, why = S.CrimeService.Eligible(player)
	if not ok then
		return false, why
	end
	if villa.State == "Cooldown" then
		return false, string.format("Die Villa ist nach dem Einbruch gesichert - in %d Min. wieder moeglich", math.max(1, math.ceil((villa.CooldownUntil - os.time()) / 60)))
	end
	if not armed() and villa.State ~= "Alarm" then
		return false, string.format("Tagsueber ist das Anwesen bewacht - Einbruch nur nachts (%d-%d Uhr)", V.ArmedFrom, V.ArmedTo)
	end
	if villa.State ~= "Alarm" and S.CrimeService.PoliceOnDuty() < S.CrimeService.MinPolice(V.MinPolice) then
		return false, string.format("Zu wenig Polizei im Dienst (%d noetig)", S.CrimeService.MinPolice(V.MinPolice))
	end
	if needItemCooldown and villa.State ~= "Alarm" then
		local d = S.DataService.Get(player)
		local cd = d.Crime.Cooldowns.Villa or 0
		if cd > os.time() then
			return false, string.format("Du musst noch %d Min. warten", math.ceil((cd - os.time()) / 60))
		end
	end
	return true
end

local function joinCrew(player)
	if not villa.Crew[player] then
		villa.Crew[player] = true
		if S.WantedService.Level(player) < Crime.Stars.Villa then
			S.WantedService.Raise(player, Crime.Stars.Villa, "Einbruch Villa")
		end
	end
end

-- Einbruch ins Haus: Alarm, Einsatz, Sterne (einmal je Einbruch; weitere Taeter werden nur Crew)
local function breach(player, pos, how)
	if villa.State == "Alarm" then
		joinCrew(player)
		publish()
		return
	end
	villa.State = "Alarm"
	villa.BreachAt = os.time()
	villa.CooldownUntil = os.time() + V.Cooldown
	villa.Crew = { [player] = true }
	S.DataService.Mutate(player, "VillaCooldown", function(d)
		d.Crime.Cooldowns.Villa = os.time() + V.PlayerCooldown
	end)
	S.WantedService.Crime(player, "Villa", "Einbruch Villa")
	local call = S.CrimeService.Alert("Villa", V.CallCategory, V.CallName, pos, "Alarmanlage ausgeloest: " .. how, 60)
	villa.CallId = call and call.Id
	refreshPrompts()
	publish()
	notify(player, "Alarm ausgeloest - die Polizei ist unterwegs. Tresore knacken!", "warning")
	S.Log("Heist", player, nil, "Villa: " .. how)
	local token = villa.BreachAt
	-- Ende des Einsatzes: Villa wird gesichert, Tresore bleiben bis zum Ablauf der Abklingzeit leer
	task.delay(ALARM_SECONDS, function()
		if villa.BreachAt == token and villa.State == "Alarm" then
			villa.State = "Cooldown"
			secure(false)
			if villa.CallId then
				S.DispatchService.CloseSystem(villa.CallId, "Villa gesichert")
			end
		end
	end)
	task.delay(V.Cooldown, function()
		if villa.BreachAt == token and villa.State == "Cooldown" then
			reset()
		end
	end)
end

-- Interaktionen ------------------------------------------------------------------------------------------------------
local busy = setmetatable({}, { __mode = "k" })

local function gate(player, inst)
	if villa.GateOpen then
		return
	end
	local ok, why = canBreak(player, true)
	if not ok then
		return notify(player, why)
	end
	local r = root(player)
	if not r or (r.Position - inst.Position).Magnitude > 12 then
		return
	end
	setGate(true)
	if villa.State == "Secured" then
		villa.State = "Open"
	end
	publish()
	notify(player, "Tor aufgebrochen. Die Alarmanlage am Haus ist scharf.", "warning")
	S.Log("Heist", player, nil, "Villa: Tor aufgebrochen")
end

local function plantBomb(player, inst)
	if villa.DoorOpen or villa.State == "Fuse" or busy[inst] then
		return
	end
	local ok, why = canBreak(player, true)
	if not ok then
		return notify(player, why)
	end
	local r = root(player)
	if not r or (r.Position - inst.Position).Magnitude > 10 then
		return
	end
	if S.InventoryService.Count(player, V.BombItem) < 1 then
		return notify(player, "Du brauchst einen Sprengsatz (Schwarzmarkt)")
	end
	busy[inst] = true
	local before = villa.State
	if villa.State ~= "Alarm" then
		villa.State = "Fuse"
	end
	if not S.InventoryService.Remove(player, V.BombItem, 1, "Villa") then
		if villa.State == "Fuse" then
			villa.State = before
		end
		busy[inst] = nil
		return
	end
	villa.FuseAt = os.time() + V.FuseSeconds
	publish()
	notify(player, string.format("Sprengsatz scharf - %d Sekunden! Abstand halten.", V.FuseSeconds), "warning")
	S.Log("Heist", player, nil, "Villa: Sprengsatz an der Haustuer")
	local charge = Instance.new("Part")
	charge.Name = "VillaCharge"
	charge.Anchored, charge.CanCollide, charge.CanQuery, charge.CanTouch = true, false, false, false
	charge.Size = Vector3.new(1.6, 1.1, 0.5)
	charge.Color = Color3.fromRGB(44, 46, 50)
	charge.Material = Enum.Material.Metal
	charge.CFrame = inst.CFrame
	charge.Parent = workspace
	local led = Instance.new("PointLight")
	led.Color, led.Range, led.Brightness = Color3.fromRGB(255, 40, 40), 6, 2
	led.Parent = charge
	local beep = Instance.new("Sound")
	beep.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	beep.Volume = Crime.Sounds.Volume.Beep
	beep.RollOffMode = Enum.RollOffMode.InverseTapered
	beep.RollOffMinDistance, beep.RollOffMaxDistance = 6, 45
	beep.Parent = charge
	for _ = 1, V.FuseSeconds do
		led.Enabled = true
		beep:Play()
		task.wait(0.5)
		led.Enabled = false
		task.wait(0.5)
	end
	charge:Destroy()
	busy[inst] = nil
	local ex = Instance.new("Explosion")
	ex.Position = inst.Position
	ex.BlastPressure, ex.BlastRadius, ex.DestroyJointRadiusPercent = 0, 6, 0
	ex.Parent = workspace
	S.DestructionService.PlaySound(inst, Crime.Sounds.Explosion, Crime.Sounds.Volume.Explosion)
	for _, p in ipairs(Players:GetPlayers()) do
		local pr = root(p)
		if pr and (pr.Position - inst.Position).Magnitude < 8 and S.MedicalService then
			S.MedicalService.Damage(p, 30, "Explosion")
		end
	end
	setDoor(true)
	if villa.State == "Fuse" then
		villa.State = "Open"
	end
	breach(player, inst.Position, "Sprengung an der Haustuer")
end

local function crackSafe(player, lock)
	local safe = lock:FindFirstAncestor("VillaSafe")
	if not safe or safe:GetAttribute("Open") or villa.State ~= "Alarm" then
		return
	end
	local ok, why = S.CrimeService.Eligible(player)
	if not ok then
		return notify(player, why)
	end
	local r = root(player)
	if not r or (r.Position - lock.Position).Magnitude > 10 then
		return
	end
	joinCrew(player)
	S.DestructionService.PlaySound(lock, Crime.Sounds.Punch, Crime.Sounds.Volume.Metal, 0.6)
	setSafe(safe, true)
	publish()
	S.Log("Heist", player, nil, "Villa: Tresor geknackt")
end

local function takeLoot(player, spot)
	if not S.CrimeService.LootAllowed(player, spot) then
		return
	end
	local safe = spot:FindFirstAncestor("VillaSafe")
	if villa.State ~= "Alarm" or not safe or not safe:GetAttribute("Open") then
		return notify(player, "Der Tresor ist verschlossen")
	end
	if spot:GetAttribute("Taken") then
		return notify(player, "Schon leer")
	end
	local ok, why = S.CrimeService.Eligible(player)
	if not ok then
		return notify(player, why)
	end
	local itemId
	if spot:GetAttribute("LootType") ~= "Cash" then
		itemId = V.Valuables[rng:NextInteger(1, #V.Valuables)]
		local can, err = S.InventoryService.CanAdd(S.DataService.Get(player), itemId, 1)
		if not can then
			return notify(player, err)
		end
	end
	setLoot(spot, false) -- zuerst sperren: jedes Beutestueck genau einmal
	joinCrew(player)
	publish()
	if not itemId then
		local amount = math.floor(rng:NextInteger(V.CashBundle[1], V.CashBundle[2]) / 10) * 10
		local got, where = S.WantedService.AddIllegalIncome(player, amount, "Villa (Bargeld)")
		notify(player, string.format("+$%d%s", got, where == "black" and " Schwarzgeld" or ""), "warning")
		S.Log("Heist", player, nil, "Villa Bargeld $" .. got)
	else
		if not S.InventoryService.Add(player, itemId, 1, "Villa") then
			setLoot(spot, true)
			publish()
			return notify(player, "Kein Platz im Inventar")
		end
		S.CrimeService.Ledger(player, "Beute", Items.Defs[itemId].Value or 0, Items.Defs[itemId].Name)
		notify(player, Items.Defs[itemId].Name .. " eingepackt", "warning")
		S.Log("Heist", player, nil, "Villa " .. itemId)
	end
end

-- Glasfront (DestructionService)
local function glassCanStrike(player)
	return canBreak(player, true)
end
local function glassBroken(player, model)
	local g = model:FindFirstChild("Glass", true)
	breach(player, g and g.Position or root(player).Position, "Glasfront eingeschlagen")
end

-- Status / Start -----------------------------------------------------------------------------------------------------
function VillaHeistService.State()
	return villa.State
end

function VillaHeistService.Start()
	site = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Sites") and workspace.Map.Sites:FindFirstChild("Villa")
	if not site or not part("VillaGateLock") then
		warn("[VillaHeist] Villa-Objekte fehlen (Bauschritt 91_VillaHeist)")
		return
	end
	for _, p in ipairs(tagged("VillaLoot")) do
		for _, d in ipairs(p:GetDescendants()) do
			if d:IsA("BasePart") then
				d:SetAttribute("OrigTransp", d.Transparency)
			end
		end
		p:SetAttribute("OrigTransp", p.Transparency)
	end
	for _, m in ipairs(tagged("Destructible")) do
		if m:GetAttribute("DKind") == "VillaGlass" then
			m:SetAttribute("MaxHealth", V.WindowHealth)
			m:SetAttribute("Health", V.WindowHealth)
		end
	end
	S.DestructionService.RegisterKind("VillaGlass", { CanStrike = glassCanStrike, OnBroken = glassBroken })
	S.InteractionService.Register("VillaGate", gate)
	S.InteractionService.Register("VillaBomb", plantBomb)
	S.InteractionService.Register("VillaSafe", crackSafe)
	S.InteractionService.Register("VillaLoot", takeLoot)
	S.CrimeService.AddSite({
		Active = function()
			if villa.State ~= "Alarm" then
				return nil
			end
			local n = 0
			for _ in pairs(villa.Crew) do
				n += 1
			end
			local z = part("VillaHouseZone")
			local p = z and z.Position or Vector3.zero
			return { Id = "Villa", Name = V.Name, State = "Einbruch - Alarm", Crew = n, CallId = villa.CallId, X = p.X, Z = p.Z, Since = villa.BreachAt }
		end,
		Inside = function(player)
			return inBox(player, part("VillaZone"), 0)
		end,
		Reset = reset,
	})
	Players.PlayerRemoving:Connect(function(p)
		villa.Crew[p] = nil
	end)
	reset()
	-- Uhrzeit beobachten: bei Tagesanbruch wird ein offenes (nicht alarmiertes) Anwesen wieder abgeschlossen
	task.spawn(function()
		local last = armed()
		while true do
			task.wait(1)
			local now = armed()
			if now ~= last then
				last = now
				if not now and villa.State == "Open" then
					villa.State = "Secured"
					secure(false)
				end
				publish()
			end
		end
	end)
end

-- Studio-Tests
function VillaHeistService._reset()
	reset()
end

return VillaHeistService
