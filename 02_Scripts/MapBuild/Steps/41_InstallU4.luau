-- Schritt 41 (Update 4): nur die geaenderten Skripte installieren; das ersetzte Item-Wheel wird entfernt.
return function()
	local HttpService = game:GetService("HttpService")
	local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
	local SPS = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
	local BASE = "http://localhost:34872/"
	local cfg = RS.MiamiShared.Config
	local server = SSS.MiamiServer
	local services = server.Services
	local client = SPS.MainClient
	local controllers = client.Controllers

	local list = {
		{ server, "Main", "Server/Main.server.luau" },
		{ client, nil, "Client/MainClient.client.luau" },
	}
	for _, c in ipairs({ "Shops", "Items", "Crime", "Work", "MapData" }) do
		table.insert(list, { cfg, c, "Shared/Config/" .. c .. ".luau" })
	end
	for _, s in ipairs({ "DataService", "VendingService", "BusinessService", "InteractionService" }) do
		table.insert(list, { services, s, "Server/Services/" .. s .. ".luau" })
	end
	for _, c in ipairs({ "Inventory", "CityMap", "Login", "WeaponHud" }) do
		table.insert(list, { controllers, c, "Client/Controllers/" .. c .. ".luau" })
	end
	local n = 0
	for _, e in ipairs(list) do
		local inst = e[2] and e[1]:FindFirstChild(e[2]) or (e[2] == nil and e[1])
		if inst then
			inst.Source = HttpService:GetAsync(BASE .. e[3], true)
			n += 1
		end
	end
	-- ersetztes Item-Wheel (Update 3) entfernen - das neue Inventar uebernimmt TAB
	local removed = "-"
	local wheel = controllers:FindFirstChild("ItemWheel")
	if wheel then
		wheel:Destroy()
		removed = "ItemWheel"
	end
	return string.format("%d Skripte aktualisiert, entfernt: %s", n, removed)
end
