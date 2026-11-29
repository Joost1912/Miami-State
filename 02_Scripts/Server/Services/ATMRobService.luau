-- ATMRobService: Geldautomaten aufbrechen. Alles serverseitig, nutzt CrimeService/WantedService (kein eigenes Geldsystem).
-- * Jeder Geldautomat (Tag "Interactable", InteractType "ATM") bekommt einen zweiten Punkt "ATMRobSpot" (Taste G halten).
-- * Voraussetzungen: Crime.ATM.Item (Brechstange) im Inventar, nicht im Dienst/Polizei, genug Polizei im Dienst,
--   persoenliche Abklingzeit (Profil Crime.Cooldowns.ATM).
-- * Erfolg: Bargeld als Schwarzgeld (WantedService.AddIllegalIncome), Fahndungssterne, Einsatz in der Leitstelle.
--   Der Automat ist danach Crime.ATM.ResetSeconds ausser Betrieb (kein Bankzugriff, Anzeige "AUSSER BETRIEB").
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("MiamiShared")
local Crime = require(Shared.Config.Crime)

local A = Crime.ATM
local ATMRobService = {}
local S
local rng = Random.new()
local atms = {} -- [ATM-Interaktionsteil] = { Spot, Screen = {TextLabel -> Originaltext}, BrokenUntil, Token }
local recent = {} -- zuletzt aufgebrochene Automaten fuer die Polizei-Liste

function ATMRobService.Init(services)
	S = services
end

local function root(p)
	return p.Character and p.Character:FindFirstChild("HumanoidRootPart")
end

local function prompt(part)
	return part and part:FindFirstChild("InteractPrompt")
end

-- sichtbares Automatenmodell (ATM_Model) direkt an der Interaktionsflaeche
local function screenLabels(atm)
	local list = {}
	local best, bestD
	for _, m in ipairs(atm.Parent:GetChildren()) do
		if m:IsA("Model") and m.Name == "ATM_Model" then
			local d = (m:GetPivot().Position - atm.Position).Magnitude
			if d < 4 and (not bestD or d < bestD) then
				best, bestD = m, d
			end
		end
	end
	local display = best and best:FindFirstChild("Display", true)
	for _, d in ipairs(display and display:GetDescendants() or {}) do
		if d:IsA("TextLabel") then
			list[d] = { Text = d.Text, Color = d.TextColor3 }
		end
	end
	return list
end

local function setBroken(atm, broken)
	local e = atms[atm]
	if not e then
		return
	end
	atm:SetAttribute("InteractType", broken and "ATMBroken" or "ATM")
	local p = prompt(atm)
	if p then
		p.Enabled = not broken
	end
	local rp = prompt(e.Spot)
	if rp then
		rp.Enabled = not broken
	end
	local first = true
	for lbl, orig in pairs(e.Screen) do
		if broken then
			lbl.Text = first and "AUSSER BETRIEB" or ""
			lbl.TextColor3 = Color3.fromRGB(255, 70, 60)
			first = false
		else
			lbl.Text = orig.Text
			lbl.TextColor3 = orig.Color
		end
	end
	e.BrokenUntil = broken and (os.time() + A.ResetSeconds) or 0
end

local function burst(at)
	local a = Instance.new("Attachment")
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxassetid://7216979305" -- Funken (aus dem Bohrer-Modell)
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 210, 120))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(0.25, 0)
	pe.Speed = NumberRange.new(8, 14)
	pe.SpreadAngle = Vector2.new(60, 60)
	pe.Lifetime = NumberRange.new(0.3, 0.6)
	pe.Enabled = false
	pe.Parent = a
	local cash = Instance.new("ParticleEmitter")
	cash.Color = ColorSequence.new(Color3.fromRGB(120, 200, 120))
	cash.Size = NumberSequence.new(0.35)
	cash.Speed = NumberRange.new(4, 8)
	cash.SpreadAngle = Vector2.new(45, 45)
	cash.Acceleration = Vector3.new(0, -14, 0)
	cash.Lifetime = NumberRange.new(0.8, 1.2)
	cash.Rotation = NumberRange.new(0, 360)
	cash.RotSpeed = NumberRange.new(-200, 200)
	cash.Enabled = false
	cash.Parent = a
	pe:Emit(30)
	cash:Emit(18)
	task.delay(2, function()
		a:Destroy()
	end)
end

local function rob(player, spot)
	local atm = spot:FindFirstChild("ATMRef") and spot.ATMRef.Value
	local e = atm and atms[atm]
	if not e then
		return
	end
	local r = root(player)
	if not r or (r.Position - spot.Position).Magnitude > 10 then
		return
	end
	if e.BrokenUntil > os.time() then
		return S.Push(player, "Notify", { Text = "Der Automat ist schon leer", Kind = "error" })
	end
	local ok, why = S.CrimeService.Eligible(player)
	if not ok then
		return S.Push(player, "Notify", { Text = why, Kind = "error" })
	end
	if S.CrimeService.PoliceOnDuty() < S.CrimeService.MinPolice(A.MinPolice) then
		return S.Push(player, "Notify", { Text = string.format("Zu wenig Polizei im Dienst (%d noetig)", S.CrimeService.MinPolice(A.MinPolice)), Kind = "error" })
	end
	if S.InventoryService.Count(player, A.Item) < 1 then
		return S.Push(player, "Notify", { Text = "Du brauchst eine Brechstange (Baumarkt)", Kind = "error" })
	end
	local d = S.DataService.Get(player)
	local cd = d.Crime.Cooldowns.ATM or 0
	if cd > os.time() then
		return S.Push(player, "Notify", { Text = string.format("Du musst noch %d Min. warten", math.ceil((cd - os.time()) / 60)), Kind = "error" })
	end
	-- atomar: Automat zuerst sperren, dann auszahlen
	setBroken(atm, true)
	S.DataService.Mutate(player, "ATMCooldown", function(dd)
		dd.Crime.Cooldowns.ATM = os.time() + A.PlayerCooldown
	end)
	local amount = math.floor(rng:NextInteger(A.Cash[1], A.Cash[2]) / 10) * 10
	S.WantedService.Crime(player, "ATM", "Geldautomat aufgebrochen")
	local got, where = S.WantedService.AddIllegalIncome(player, amount, "Geldautomat")
	S.CrimeService.Ledger(player, "Beute", got, "Geldautomat")
	S.DestructionService.PlaySound(atm, Crime.Sounds.Punch, Crime.Sounds.Volume.Metal, 0.6)
	burst(spot.Position)
	local call = S.CrimeService.Alert("ATM:" .. atm:GetFullName(), A.CallCategory, A.CallName, atm.Position, "Alarm: Geldautomat wurde aufgebrochen", A.AlertCooldown)
	table.insert(recent, { At = os.time(), Pos = atm.Position, CallId = call and call.Id })
	if #recent > 10 then
		table.remove(recent, 1)
	end
	S.Push(player, "Notify", { Text = string.format("+$%d%s aus dem Automaten", got, where == "black" and " Schwarzgeld" or ""), Kind = "warning" })
	S.Log("Heist", player, nil, "Geldautomat $" .. got)
	local token = {}
	e.Token = token
	task.delay(A.ResetSeconds, function()
		if e.Token == token then
			setBroken(atm, false)
		end
	end)
end

local function addATM(atm)
	if atms[atm] or not atm:IsA("BasePart") or not atm:IsDescendantOf(workspace) then
		return
	end
	local spot = Instance.new("Part")
	spot.Name = "ATMRobSpot"
	spot.Size = Vector3.new(1, 1, 1)
	spot.CFrame = atm.CFrame
	spot.Anchored, spot.CanCollide, spot.CanTouch, spot.CanQuery = true, false, false, false
	spot.Transparency = 1
	spot:SetAttribute("InteractType", "ATMRob")
	spot:SetAttribute("InteractText", "Aufbrechen")
	spot:SetAttribute("ObjectText", "Geldautomat")
	spot:SetAttribute("HoldDuration", A.Hold)
	spot:SetAttribute("Range", 7)
	spot:SetAttribute("PromptKey", "G")
	local ref = Instance.new("ObjectValue")
	ref.Name = "ATMRef"
	ref.Value = atm
	ref.Parent = spot
	spot.Parent = atm.Parent
	atms[atm] = { Spot = spot, Screen = screenLabels(atm), BrokenUntil = 0 }
	CollectionService:AddTag(spot, "Interactable")
end

function ATMRobService.Start()
	S.InteractionService.Register("ATMRob", rob)
	for _, i in ipairs(CollectionService:GetTagged("Interactable")) do
		if i:GetAttribute("InteractType") == "ATM" then
			addATM(i)
		end
	end
	S.CrimeService.AddSite({
		Active = function()
			-- juengster Automaten-Einbruch der letzten 3 Minuten
			local last = recent[#recent]
			if last and os.time() - last.At < 180 then
				return { Id = "ATM", Name = "Geldautomat", State = "Aufgebrochen", Crew = 0, CallId = last.CallId, X = last.Pos.X, Z = last.Pos.Z, Since = last.At }
			end
			return nil
		end,
		Inside = function()
			return false
		end,
		Reset = function()
			for atm, e in pairs(atms) do
				e.Token = nil
				setBroken(atm, false)
			end
			table.clear(recent)
		end,
	})
end

function ATMRobService.Count()
	local n, broken = 0, 0
	for _, e in pairs(atms) do
		n += 1
		if e.BrokenUntil > os.time() then
			broken += 1
		end
	end
	return n, broken
end

return ATMRobService
