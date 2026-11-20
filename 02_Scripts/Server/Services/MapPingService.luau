-- MapPingService (Prompt 15): temporaere Kartenmarker NUR fuer Spieler in der Naehe (Dealer, Essensautomaten).
-- Quellen registrieren sich mit Source(kind, fn, radius); fn() liefert { {Kind, Id, X, Z, Name}, ... }.
-- Alle 2 s wird je Spieler die Liste der Orte im Umkreis berechnet und nur bei Aenderung privat gepusht ("NearbyPOI").
-- Entfernte Orte verschwinden dadurch automatisch von Minimap und Stadtkarte. Positionen weiter entfernter Dealer
-- erreichen den Client nie.
local Players = game:GetService("Players")

local MapPingService = {}
local S
local sources = {} -- [kind] = { Fn, Radius }
local lastSent = {} -- [player] = Schluessel der letzten Liste

function MapPingService.Init(services)
	S = services
end

function MapPingService.Source(kind, fn, radius)
	sources[kind] = { Fn = fn, Radius = radius or 150 }
end

local function compute(player)
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not r then
		return {}, ""
	end
	local list, keys = {}, {}
	for _, src in pairs(sources) do
		local ok, entries = pcall(src.Fn)
		if ok and entries then
			for _, e in ipairs(entries) do
				local dx, dz = e.X - r.Position.X, e.Z - r.Position.Z
				if dx * dx + dz * dz <= src.Radius * src.Radius then
					table.insert(list, { Kind = e.Kind, Id = e.Id, X = math.floor(e.X), Z = math.floor(e.Z), Name = e.Name })
					table.insert(keys, e.Kind .. e.Id .. (e.Name or ""))
				end
			end
		end
	end
	table.sort(keys)
	return list, table.concat(keys, "|")
end

-- sofort neu berechnen (z.B. nach Standortwechsel eines Dealers)
function MapPingService.Refresh(player)
	local list, key = compute(player)
	if lastSent[player] ~= key then
		lastSent[player] = key
		S.Push(player, "NearbyPOI", list)
	end
end

function MapPingService.Start()
	Players.PlayerRemoving:Connect(function(p)
		lastSent[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			for _, p in ipairs(Players:GetPlayers()) do
				MapPingService.Refresh(p)
			end
		end
	end)
end

return MapPingService
