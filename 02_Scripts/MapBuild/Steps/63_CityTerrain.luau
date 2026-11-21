-- Schritt 63: Gelaende der neuen Stadt. Die Stadt liegt auf einer Insel mit Sandstrand, ringsum Meer.
-- Der Boden unter Strassen und Grundstuecken liegt bewusst tiefer, damit das Terrain nichts ueberdeckt.
return function()
	local T = workspace.Terrain
	local Mat = Enum.Material
	for x = -4400, 3500, 512 do
		for z = -3500, 3300, 512 do
			local c = Vector3.new(x + 256, 0, z + 256)
			T:FillBlock(CFrame.new(c + Vector3.new(0, 32, 0)), Vector3.new(516, 144, 516), Mat.Air)
			T:FillBlock(CFrame.new(c + Vector3.new(0, -52, 0)), Vector3.new(516, 24, 516), Mat.Sand)
			T:FillBlock(CFrame.new(c + Vector3.new(0, -20, 0)), Vector3.new(516, 40, 516), Mat.Water)
		end
		task.wait()
	end
	local function land(x0, x1, z0, z1, top, mat)
		local bottom = -48
		T:FillBlock(CFrame.new((x0 + x1) / 2, (top + bottom) / 2, (z0 + z1) / 2), Vector3.new(x1 - x0, top - bottom, z1 - z0), mat)
	end
	-- sanft ins Wasser abfallender Strand
	for _, s in ipairs({ { 72, -9 }, { 54, -6 }, { 36, -4 }, { 18, -2 } }) do
		land(-1130 - s[1], 1100 + s[1], -895 - s[1], 895 + s[1], s[2], Mat.Sand)
		task.wait()
	end
	land(-1130, 1100, -895, 895, -0.6, Mat.Sand)
	land(-1112, 822, -872, 872, -3.2, Mat.Ground)

	-- Beachclub: tiefere Ebenen freilegen
	local holder = workspace.Map.Sites:FindFirstChild("Beachclub")
	local club = holder and holder:FindFirstChild("BeachClub", true)
	if club then
		local cf, s = club:GetBoundingBox()
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { club }
		for x = cf.X - s.X / 2, cf.X + s.X / 2, 4 do
			for z = cf.Z - s.Z / 2, cf.Z + s.Z / 2, 4 do
				local hit = workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -70, 0), rp)
				if hit and hit.Position.Y < 0.5 and hit.Position.Y > -25 then
					T:FillBlock(CFrame.new(x, (hit.Position.Y + 8) / 2, z), Vector3.new(4, 8 - hit.Position.Y, 4), Mat.Air)
				end
			end
			task.wait()
		end
	end
	game:GetService("ServerStorage"):SetAttribute("CityStatus", "FERTIG Gelaende")
	return "Gelaende neu geformt"
end
