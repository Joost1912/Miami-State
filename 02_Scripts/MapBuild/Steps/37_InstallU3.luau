-- Schritt 37 (Update 3): nur die in Update 3 geaenderten/neuen Skripte installieren (Quelltext ersetzen bzw. neu anlegen).
-- Bestehende Skripte, die hier nicht aufgefuehrt sind, bleiben unangetastet.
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
		{ server, "Main", "Script", "Server/Main.server.luau" },
		{ SSS, "DayNightController", "Script", "Server/DayNightController.server.luau" },
		{ client, nil, "LocalScript", "Client/MainClient.client.luau" },
	}
	for _, c in ipairs({ "Admin", "Weather", "Lott", "MapData", "MapExtra" }) do
		table.insert(list, { cfg, c, "ModuleScript", "Shared/Config/" .. c .. ".luau" })
	end
	for _, s in ipairs({ "AdminService", "LottService", "MedicalService" }) do
		table.insert(list, { services, s, "ModuleScript", "Server/Services/" .. s .. ".luau" })
	end
	for _, c in ipairs({ "Admin", "ItemWheel", "Lott", "CityMap", "Minimap" }) do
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
