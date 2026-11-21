-- Schritt 65: Nacharbeit der neuen Stadt (nach 61-64 ausfuehren).
-- * Strassenlampen: das Modell "Road Light" liegt im Asset flach -> aufrichten, Ausleger zur Fahrbahn drehen.
-- * Teile mit gesperrten Roblox-Assets aus dem Autohaus entfernen.
-- * Holzsteg von der Promenade zum Beachclub.
-- Idempotent: aufgerichtete Lampen tragen das Attribut Upright; der Steg wird neu gebaut.
return function(Kit)
	local rgb = Color3.fromRGB
	local M = Enum.Material
	local map = workspace.Map
	local G = 0.8
	local XS = { -1080, -780, -480, -200, 140, 460, 780 }
	local ZS = { -840, -560, -280, 0, 280, 560, 840 }

	local fixed = 0
	for n, m in ipairs(map.StreetProps:GetChildren()) do
		if m.Name == "StreetLight" and m:IsA("Model") and not m:GetAttribute("Upright") then
			local lamp, pole = m:FindFirstChild("Lamp", true), nil
			local parts = {}
			for _, p in ipairs(m:GetDescendants()) do
				if p:IsA("BasePart") then
					table.insert(parts, p)
					if p ~= lamp and (not pole or p.Size.X > pole.Size.X) then
						pole = p
					end
				end
			end
			local px, pz = m:GetPivot().X, m:GetPivot().Z
			local a = pole.CFrame.XVector
			local e1, e2 = pole.Position + a * pole.Size.X / 2, pole.Position - a * pole.Size.X / 2
			local base, up
			if (e1 - lamp.Position).Magnitude > (e2 - lamp.Position).Magnitude then
				base, up = e1, -a
			else
				base, up = e2, a
			end
			local axis = up:Cross(Vector3.yAxis)
			local angle = math.acos(math.clamp(up:Dot(Vector3.yAxis), -1, 1))
			local R = axis.Magnitude > 1e-3 and CFrame.fromAxisAngle(axis.Unit, angle) or CFrame.identity
			local T = CFrame.new(px, G, pz) * R * CFrame.new(-base)
			local head = (T * lamp.CFrame).Position - Vector3.new(px, G, pz)
			-- naechste Strasse bestimmt die Richtung des Auslegers
			local bestD, tx, tz = math.huge, 0, 1
			for _, x in ipairs(XS) do
				if math.abs(x - px) < bestD then
					bestD, tx, tz = math.abs(x - px), x > px and 1 or -1, 0
				end
			end
			for _, z in ipairs(ZS) do
				if math.abs(z - pz) < bestD then
					bestD, tx, tz = math.abs(z - pz), 0, z > pz and 1 or -1
				end
			end
			local yaw = math.atan2(tx, tz) - math.atan2(head.X, head.Z)
			local Y = CFrame.new(px, G, pz) * CFrame.Angles(0, yaw, 0) * CFrame.new(-px, -G, -pz)
			local final = Y * T
			for _, p in ipairs(parts) do
				p.CFrame = final * p.CFrame
			end
			m.WorldPivot = CFrame.new(px, G, pz)
			m:SetAttribute("Upright", true)
			fixed += 1
		end
		if n % 300 == 0 then
			task.wait()
		end
	end

	local removed = 0
	for _, d in ipairs(map.Sites.Autohaus:GetDescendants()) do
		if d:IsA("MeshPart") and (d.MeshId .. d.TextureID):find("732076077") or (d:IsA("MeshPart") and (d.MeshId .. d.TextureID):find("9656392268")) then
			d:Destroy()
			removed += 1
		end
	end

	local old = map:FindFirstChild("BeachAccess")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "BeachAccess"
	local WOOD, EDGE = rgb(150, 112, 78), rgb(196, 196, 190)
	local a0, a1 = Vector3.new(824, 0.6, -300), Vector3.new(893, 4.65, -300)
	local cf = CFrame.lookAt((a0 + a1) / 2, a1)
	local len = (a1 - a0).Magnitude
	Kit.part(f, "BeachPath", Vector3.new(18, 0.5, len), cf, WOOD, M.WoodPlanks)
	for _, s in ipairs({ -1, 1 }) do
		Kit.part(f, "BeachRail", Vector3.new(0.6, 2.6, len), cf * CFrame.new(s * 8.7, 1.5, 0), EDGE, M.Concrete)
	end
	f.Parent = map
	return string.format("%d Lampen aufgerichtet, %d gesperrte Teile entfernt, Steg gebaut", fixed, removed)
end
