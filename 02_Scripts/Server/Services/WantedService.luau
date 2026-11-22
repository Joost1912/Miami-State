-- WantedService (Prompt 09, Umbau Prompt 15): Fahndungssterne 0-5 und Schwarzgeld - ausschliesslich serverseitig.
-- * Record.WantedLevel = Sterne, Record.WantedRemaining = verbleibende Countdown-Sekunden (gespeichert).
--   Record.Wanted (bool) bleibt fuer bestehende Systeme synchron.
-- * Straftaten addieren Sterne (Config.Crime.Stars) und starten den Countdown neu (Dauer je Sternzahl).
-- * Countdown laeuft nur, solange der Spieler online, nicht in Haft und NICHT aktiv verfolgt wird
--   (Polizist im Dienst im Umkreis mit Sichtlinie -> Regel "Pause" oder "Reset", Config.Crime.Pursuit).
-- * Ablauf: alle Sterne weg -> Schwarzgeld wird in EINER atomaren Profilaenderung aufs Konto gebucht (kein Doppelauszahlen,
--   auch nach Neuverbindung korrekt, da Countdown und Schwarzgeld im Profil liegen).
-- * Festnahme: Sterne 0, Schwarzgeld beschlagnahmt (JusticeService ruft Arrest auf).
-- * Vertraulichkeit: eigener Status per privatem Push "Wanted"; die Polizei im Dienst bekommt per privatem Push
--   "WantedMarkers" die gesuchten Spieler (Sterne ueber dem Kopf, nur lokal bei Polizisten). Keine oeffentlichen Attribute.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("MiamiShared")
local Crime = require(Shared.Config.Crime)

local WantedService = {}
local S
local pursued = {} -- [player] = os.clock() der letzten Sichtung durch Polizei
local lastSaved = {} -- [player] = os.clock()
local lastPush = {}

function WantedService.Init(services)
	S = services
end

local function duration(level)
	local l = Crime.WantedLevels[level]
	return l and l.Duration or 300
end

local function hasActiveWarrant(d)
	for _, w in ipairs(d.Record.Warrants) do
		if w.Active then
			return true
		end
	end
	return false
end

function WantedService.Level(player)
	local d = S.DataService.Get(player)
	return d and (d.Record.WantedLevel or 0) or 0
end

function WantedService.IsPursued(player)
	local t = pursued[player]
	return t ~= nil and os.clock() - t <= Crime.Pursuit.GraceSeconds
end

-- Schwarzgeld und Status (fuer HUD und App "KRIMINELL")
function WantedService.Status(player)
	local d = S.DataService.Get(player)
	if not d then
		return nil
	end
	local lvl = d.Record.WantedLevel or 0
	return {
		Level = lvl, MaxLevel = Crime.MaxWantedLevel, Name = Crime.WantedLevels[lvl].Name, Reason = d.Record.WantedReason,
		Remaining = lvl > 0 and math.max(0, math.floor(d.Record.WantedRemaining or 0)) or 0,
		Duration = duration(lvl), Pursued = lvl > 0 and WantedService.IsPursued(player), Jailed = player:GetAttribute("Jailed") == true,
		Warrant = hasActiveWarrant(d), BlackMoney = d.Crime.BlackMoney or 0, Episode = d.Crime.BlackEpisode or 0,
		PaidOut = d.Crime.BlackPaidOut or 0, IllegalEarned = d.Crime.IllegalEarned or 0,
		PayoutReady = lvl == 0, -- ohne Sterne wird sofort gutgeschrieben
	}
end

function WantedService.PushState(player)
	if typeof(player) ~= "Instance" or not player.Parent then
		return
	end
	local st = WantedService.Status(player)
	if st then
		lastPush[player] = os.clock()
		S.Push(player, "Wanted", st)
	end
end

-- Profil schreiben: Sterne + Countdown (+ optional Schwarzgeld-Ausgang)
-- mode: nil | "Payout" (Schwarzgeld aufs Konto) | "Confiscate" (Schwarzgeld beschlagnahmt)
local function write(player, level, remaining, reason, mode)
	local old, paid, seized = 0, 0, 0
	local ok = S.DataService.Mutate(player, "WantedLevel", function(d)
		old = d.Record.WantedLevel or 0
		d.Record.WantedLevel = level
		d.Record.WantedRemaining = level > 0 and math.max(0, remaining or duration(level)) or 0
		d.Record.WantedUntil = level > 0 and (os.time() + d.Record.WantedRemaining) or 0 -- Anzeige/Altsysteme
		d.Record.Wanted = level > 0
		if level > 0 and reason and reason ~= "" then
			d.Record.WantedReason = reason
		elseif level == 0 then
			d.Record.WantedReason = ""
		end
		if level == 0 then
			local amount = d.Crime.BlackMoney or 0
			if mode == "Payout" and amount > 0 then
				-- atomar: Schwarzgeld weg, Konto gutgeschrieben, Umsatz vermerkt
				d.Crime.BlackMoney = 0
				d.Crime.BlackPaidOut = (d.Crime.BlackPaidOut or 0) + amount
				d.Money.Bank += amount
				table.insert(d.Money.History, 1, { T = os.time(), K = "Gutschrift Konto", A = amount, N = "Schwarzgeld ausgezahlt (Fahndung beendet)", Cash = d.Money.Cash, Bank = d.Money.Bank })
				while #d.Money.History > 60 do
					table.remove(d.Money.History)
				end
				paid = amount
			elseif mode == "Confiscate" and amount > 0 then
				d.Crime.BlackMoney = 0
				seized = amount
			end
			d.Crime.BlackEpisode = 0
		end
	end)
	if ok then
		if old ~= level and S.Log then
			S.Log("WantedLevel", nil, player, string.format("%d -> %d Sterne %s", old, level, reason or mode or ""))
		end
		WantedService.PushState(player)
	end
	return ok, old, paid, seized
end

-- Sterne setzen (intern / Polizei)
function WantedService.Set(player, level, reason, actor)
	level = math.clamp(math.floor(level or 0), 0, Crime.MaxWantedLevel)
	if level == 0 then
		return WantedService.Clear(player, actor)
	end
	local ok = write(player, level, duration(level), reason)
	return ok
end

-- mindestens auf level anheben (MDT-Fahndung, Haftbefehl). Erneuert den Countdown.
function WantedService.Raise(player, level, reason, actor)
	local cur = WantedService.Level(player)
	return WantedService.Set(player, math.max(cur, level), reason, actor)
end

-- Straftat: Sterne addieren (Config.Crime.Stars[crimeId]), Countdown neu
function WantedService.Crime(player, crimeId, reason)
	local add = Crime.Stars[crimeId] or 1
	local cur = WantedService.Level(player)
	local new = math.min(Crime.MaxWantedLevel, cur + add)
	write(player, new, duration(new), reason or crimeId)
	if cur == 0 then
		S.Push(player, "Notify", { Text = string.format("Du wirst gesucht: %d Stern%s", new, new == 1 and "" or "e"), Kind = "warning" })
	end
	return new
end

-- Fahndung aufheben (Ablauf/Polizei): Schwarzgeld wird ausgezahlt
function WantedService.Clear(player, actor)
	local _, old, paid = write(player, 0, 0, nil, "Payout")
	if paid > 0 then
		S.Push(player, "Notify", { Text = string.format("Fahndung beendet - $%d Schwarzgeld aufs Konto gebucht", paid), Kind = "success" })
		if S.Log then
			S.Log("BlackMoney", actor, player, "ausgezahlt $" .. paid)
		end
	end
	return true, old, paid
end

-- Festnahme: Sterne 0, Schwarzgeld beschlagnahmt. Rueckgabe: Sterne vor der Festnahme, beschlagnahmter Betrag
function WantedService.Arrest(player, officer)
	local _, old, _, seized = write(player, 0, 0, nil, "Confiscate")
	pursued[player] = nil
	if seized > 0 and S.Log then
		S.Log("BlackMoney", officer, player, "beschlagnahmt $" .. seized)
	end
	return old, seized
end

-- Illegale Einnahme: mit Sternen -> Schwarzgeld (zurueckgehalten), ohne Sterne -> direkt aufs Konto
function WantedService.AddIllegalIncome(player, amount, note)
	amount = math.floor(amount or 0)
	if amount <= 0 then
		return 0, "none"
	end
	local held = false
	local ok = S.DataService.Mutate(player, "IllegalIncome", function(d)
		d.Crime.IllegalEarned = (d.Crime.IllegalEarned or 0) + amount
		table.insert(d.Crime.Ledger, 1, { T = os.time(), Kind = "Einnahme", Amount = amount, Note = note or "" })
		while #d.Crime.Ledger > 30 do
			table.remove(d.Crime.Ledger)
		end
		if (d.Record.WantedLevel or 0) > 0 then
			held = true
			d.Crime.BlackMoney = (d.Crime.BlackMoney or 0) + amount
			d.Crime.BlackEpisode = (d.Crime.BlackEpisode or 0) + amount
		else
			d.Money.Bank += amount
			table.insert(d.Money.History, 1, { T = os.time(), K = "Gutschrift Konto", A = amount, N = note or "Einnahme", Cash = d.Money.Cash, Bank = d.Money.Bank })
			while #d.Money.History > 60 do
				table.remove(d.Money.History)
			end
		end
	end)
	if not ok then
		return 0, "error"
	end
	WantedService.PushState(player)
	return amount, held and "black" or "bank"
end

-- Liste fuer das MDT (nur Polizei, Pruefung im Aufrufer)
function WantedService.List()
	local list = {}
	local MapData = require(Shared.Config.MapData)
	for _, p in ipairs(Players:GetPlayers()) do
		local d = S.DataService.Get(p)
		if d and (d.Record.WantedLevel or 0) > 0 then
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			table.insert(list, {
				UserId = p.UserId, Name = d.Character.FirstName .. " " .. d.Character.LastName, Level = d.Record.WantedLevel,
				LevelName = Crime.WantedLevels[d.Record.WantedLevel].Name, Reason = d.Record.WantedReason,
				Until = d.Record.WantedUntil, Remaining = d.Record.WantedRemaining, Warrant = hasActiveWarrant(d),
				Pursued = WantedService.IsPursued(p),
				District = root and MapData.DistrictAt(root.Position.X, root.Position.Z) or "unbekannt",
			})
		end
	end
	table.sort(list, function(a, b)
		return a.Level > b.Level
	end)
	return list
end

-- Verfolgung erkennen: Polizist im Dienst im Umkreis, optional mit Sichtlinie
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function seenByPolice(player, officers)
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not r then
		return false
	end
	for _, o in ipairs(officers) do
		local orr = o.Character and o.Character:FindFirstChild("HumanoidRootPart")
		if orr and (orr.Position - r.Position).Magnitude <= Crime.Pursuit.Radius then
			if not Crime.Pursuit.LineOfSight then
				return true
			end
			rayParams.FilterDescendantsInstances = { player.Character, o.Character, workspace:FindFirstChild("Vehicles") }
			local from = orr.Position + Vector3.new(0, 1.5, 0)
			local to = r.Position + Vector3.new(0, 1.5, 0)
			local hit = workspace:Raycast(from, to - from, rayParams)
			if not hit or hit.Instance.Transparency > 0.6 then
				return true
			end
		end
	end
	return false
end

function WantedService.Start()
	S.DataService.ProfileLoaded:Connect(function(player)
		task.delay(2, WantedService.PushState, player)
	end)
	Players.PlayerRemoving:Connect(function(p)
		pursued[p], lastSaved[p], lastPush[p] = nil, nil, nil
	end)
	-- Countdown (1 Hz). Der Fortschritt steht im Profil (alle 10 s gesichert, bei Stufenwechsel sofort).
	local markerTick = 0
	task.spawn(function()
		while true do
			task.wait(1)
			markerTick += 1
			local officers = {}
			for _, p in ipairs(Players:GetPlayers()) do
				if S.JobService.IsInFaction(p, "Police", true) then
					table.insert(officers, p)
				end
			end
			local markers = {}
			for _, p in ipairs(Players:GetPlayers()) do
				local d = S.DataService.Get(p)
				local lvl = d and (d.Record.WantedLevel or 0) or 0
				if lvl > 0 and not p:GetAttribute("Jailed") then
					table.insert(markers, { UserId = p.UserId, Stars = lvl })
					local wasPursued = WantedService.IsPursued(p)
					if seenByPolice(p, officers) then
						pursued[p] = os.clock()
					end
					local isPursued = WantedService.IsPursued(p)
					local robbing = S.CrimeService and S.CrimeService.IsCrew and S.CrimeService.IsCrew(p)
					local remaining = d.Record.WantedRemaining or duration(lvl)
					if isPursued or robbing then
						if Crime.Pursuit.Rule == "Reset" then
							remaining = duration(lvl)
						end
					else
						remaining -= 1
					end
					if remaining <= 0 then
						if hasActiveWarrant(d) then
							-- aktiver Haftbefehl haelt mindestens einen Stern
							write(p, 1, duration(1), d.Record.WantedReason)
						else
							WantedService.Clear(p, nil)
						end
					else
						d.Record.WantedRemaining = remaining -- Laufzeitwert; dauerhaft gesichert in festen Abstaenden
						if not lastSaved[p] or os.clock() - lastSaved[p] >= 10 then
							lastSaved[p] = os.clock()
							S.DataService.Mutate(p, "WantedTick", function(dd)
								dd.Record.WantedRemaining = remaining
								dd.Record.WantedUntil = os.time() + remaining
							end)
						end
						if wasPursued ~= isPursued or not lastPush[p] or os.clock() - lastPush[p] >= 5 then
							WantedService.PushState(p)
						end
					end
				end
			end
			-- Polizei im Dienst: Liste der Gesuchten (privat), alle 3 s
			if markerTick % 3 == 0 then
				for _, o in ipairs(officers) do
					S.Push(o, "WantedMarkers", markers)
				end
			end
		end
	end)
end

return WantedService
