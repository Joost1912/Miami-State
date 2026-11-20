-- Schritt 35 (Prompt 15): nur die im System-Umbau geaenderten/neuen Skripte installieren (Quelltext ersetzen bzw. neu anlegen).
-- Bestehende Skripte, die hier nicht aufgefuehrt sind, bleiben unangetastet (kein Komplett-Neuinstallieren wie Schritt 18).
return function()
	local HttpService = game:GetService("HttpService")
	local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
	local SPS = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
	local BASE = "http://localhost:34872/"
	local shared = RS.MiamiShared
	local cfg = shared.Config
	local server = SSS.MiamiServer
	local services = server.Services
	local client = SPS.MainClient
	local controllers = client.Controllers

	local list = {
		{ cfg, "Crime", "ModuleScript", "Shared/Config/Crime.luau" },
		{ cfg, "Items", "ModuleScript", "Shared/Config/Items.luau" },
		{ cfg, "Shops", "ModuleScript", "Shared/Config/Shops.luau" },
		{ cfg, "Police", "ModuleScript", "Shared/Config/Police.luau" },
		{ cfg, "MapData", "ModuleScript", "Shared/Config/MapData.luau" },
		{ server, "Main", "Script", "Server/Main.server.luau" },
		{ client, nil, "LocalScript", "Client/MainClient.client.luau" },
	}
	for _, s in ipairs({ "CrimeService", "DataService", "InteractionService", "JusticeService", "PoliceService", "ShopService", "WantedService", "WeaponService", "DealerService", "DestructionService", "MapPingService", "VendingService" }) do
		table.insert(list, { services, s, "ModuleScript", "Server/Services/" .. s .. ".luau" })
	end
	for _, c in ipairs({ "Crime", "Street", "CityMap", "Minimap", "Traffic", "Phone", "PhoneApps", "Hud", "MDT", "Shop" }) do
		table.insert(list, { controllers, c, "ModuleScript", "Client/Controllers/" .. c .. ".luau" })
	end
	local done, created = 0, {}
	for _, e in ipairs(list) do
		local parent, name, class, path = e[1], e[2], e[3], e[4]
		local source = HttpService:GetAsync(BASE .. path, true)
		local inst = name and parent:FindFirstChild(name) or (name == nil and parent)
		if not inst then
			inst = Instance.new(class)
			inst.Name = name
			inst.Source = source
			inst.Parent = parent
			table.insert(created, name)
		else
			inst.Source = source
		end
		done += 1
	end
	return string.format("%d Skripte aktualisiert, neu: %s", done, #created > 0 and table.concat(created, ", ") or "-")
end
