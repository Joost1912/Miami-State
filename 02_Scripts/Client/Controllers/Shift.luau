-- Schichtfenster am Empfang der Wache (Polizei, EMS, Feuerwehr): Abteilung waehlen -> Details -> Schicht starten.
-- Im Dienst: aktuelle Schicht + "Schicht beenden". Der Server prueft alles erneut (JobService.StartShift/EndShift).
local Sh = {}
local screen
local ctxRef

function Sh.Close()
	if screen then
		screen:Destroy()
		screen = nil
	end
end

local function render(info, page)
	local ctx = ctxRef
	local UI, T, F = ctx.UI, ctx.UI.Theme, ctx.Format
	Sh.Close()
	screen = UI.screen("MiamiShift", 20)
	local _, content = UI.window(screen, info.Name .. " - Schicht", UDim2.fromOffset(700, 540), function()
		Sh.Close()
		ctx.Closed("Shift")
	end)

	-- Kopfzeile: Rang und Fortschritt
	local head = UI.new("Frame", { BackgroundColor3 = T.Panel2, Size = UDim2.new(1, 0, 0, 64), Parent = content })
	UI.corner(head, 10)
	UI.pad(head, 12)
	UI.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = info.Color, Size = UDim2.new(0, 3, 1, 0), Position = UDim2.new(0, -6, 0, 0), Parent = head })
	UI.label(head, info.RankName .. "  ·  " .. info.Short, 18, { Font = T.FontBlack, Size = UDim2.new(0.6, 0, 0, 22) })
	local nextTxt = info.NextRank and string.format("Naechste Befoerderung: %s ab %d Dienststunden", info.NextRank, info.NextHours) or "Hoehere Raenge vergibt die Leitung"
	UI.label(head, string.format("%.1f Dienststunden  ·  %s", info.Hours, nextTxt), 12, { TextColor3 = T.Muted, Position = UDim2.new(0, 0, 0, 24), Size = UDim2.new(1, 0, 0, 16) })
	UI.label(head, F.money(info.Salary) .. " / 10 Min.", 16, { Font = T.FontBold, TextColor3 = T.Success, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.4, 0, 0, 22) })

	local body = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 76), Size = UDim2.new(1, 0, 1, -76), Parent = content })

	local function request(action, payload)
		local res = ctx.Request(action, payload)
		if res.ok then
			local again = ctx.Request("Job.ShiftInfo", { Faction = info.Faction }, true)
			if again.ok and again.data and screen then
				render(again.data, nil)
			end
		end
		return res
	end

	-- Im Dienst: aktuelle Schicht + beenden ----------------------------------------------------------------
	if info.OnShift then
		local dep
		for _, x in ipairs(info.Departments) do
			if x.Id == info.Department then
				dep = x
			end
		end
		local card = UI.new("Frame", { BackgroundColor3 = T.Bg, Size = UDim2.new(1, 0, 0, 150), Parent = body })
		UI.corner(card, 12)
		UI.stroke(card, (dep and dep.Color) or info.Color)
		UI.pad(card, 16)
		UI.label(card, "IM DIENST", 12, { Font = T.FontBold, TextColor3 = T.Success })
		UI.label(card, ((dep and (dep.Icon .. "  " .. dep.Name)) or info.Name), 24, { Font = T.FontBlack, Position = UDim2.new(0, 0, 0, 20), Size = UDim2.new(1, 0, 0, 30) })
		UI.label(card, "Uniform und Dienstausruestung sind ausgegeben. Beim Schichtende wird alles wieder eingezogen, Rang und Dienstzeit bleiben gespeichert.", 13, { TextColor3 = T.Muted, Position = UDim2.new(0, 0, 0, 58), Size = UDim2.new(1, 0, 0, 40) })
		UI.label(card, "Beenden kannst du die Schicht hier am Empfang oder jederzeit im Berufe-Menue (J) bzw. in der Handy-App.", 12, { TextColor3 = T.Muted, Position = UDim2.new(0, 0, 0, 100), Size = UDim2.new(1, 0, 0, 30) })
		local stop = UI.button(body, "SCHICHT BEENDEN", "danger", { Position = UDim2.new(0.5, -130, 0, 170), Size = UDim2.fromOffset(260, 46), TextSize = 16 })
		stop.MouseButton1Click:Connect(function()
			request("Job.EndShift")
		end)
		return
	end

	-- Detailseite einer Abteilung ---------------------------------------------------------------------------
	if page then
		local dep = page
		local back = UI.button(body, "<  Zurueck", "secondary", { Size = UDim2.fromOffset(110, 30), TextSize = 13 })
		back.MouseButton1Click:Connect(function()
			render(info, nil)
		end)
		local left = UI.new("Frame", { BackgroundColor3 = T.Bg, Position = UDim2.new(0, 0, 0, 40), Size = UDim2.new(0.5, -6, 1, -100), Parent = body })
		UI.corner(left, 12)
		UI.pad(left, 14)
		UI.list(left, 6)
		UI.label(left, dep.Icon .. "  " .. dep.Name, 22, { Font = T.FontBlack, TextColor3 = dep.Color })
		UI.label(left, dep.Desc, 13, { AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0) })
		UI.label(left, dep.Plain and "Kleidung: eigene Kleidung, Dienstmarke am Guertel" or "Kleidung: Dienstuniform wird gestellt", 12, { TextColor3 = T.Muted })
		UI.label(left, "Voraussetzung: " .. (dep.MinRank <= 1 and "keine" or ("Rang " .. dep.MinRankName)), 12, { TextColor3 = T.Muted })
		local right = UI.new("Frame", { BackgroundColor3 = T.Bg, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 40), Size = UDim2.new(0.5, -6, 1, -100), Parent = body })
		UI.corner(right, 12)
		UI.pad(right, 14)
		UI.list(right, 6)
		UI.label(right, "SO LAEUFT DIE SCHICHT", 12, { Font = T.FontBold, TextColor3 = T.Muted })
		for _, line in ipairs({
			"• Gehalt: " .. F.money(info.Salary) .. " alle 10 Minuten im Dienst",
			"• Uniform, Funk und Ausruestung gibt es sofort",
			"• Dienstfahrzeuge in der Garage der Wache",
			"• Schicht beenden: hier am Empfang oder jederzeit im Menue (J)",
			"• Rang und Dienstzeit bleiben nach der Schicht gespeichert",
		}) do
			UI.label(right, line, 13, { AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0) })
		end
		if info.OtherShift then
			UI.label(body, "Du bist gerade im Dienst bei " .. info.OtherShift .. " - beende zuerst diese Schicht.", 13, { TextColor3 = T.Warning, Position = UDim2.new(0, 0, 1, -82) })
		end
		local start = UI.button(body, dep.Unlocked and "SCHICHT STARTEN" or ("AB RANG " .. string.upper(dep.MinRankName)), dep.Unlocked and "primary" or "secondary", {
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(280, 46), TextSize = 16 })
		start.MouseButton1Click:Connect(function()
			if dep.Unlocked then
				local res = request("Job.StartShift", { Faction = info.Faction, Department = dep.Id })
				if res.ok then
					Sh.Close()
					ctx.Closed("Shift")
				end
			end
		end)
		return
	end

	-- Abteilungsauswahl -----------------------------------------------------------------------------------------
	UI.label(body, "ABTEILUNG AUSWAEHLEN", 12, { Font = T.FontBold, TextColor3 = T.Muted })
	local grid = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 26), Size = UDim2.new(1, 0, 1, -26), Parent = body })
	UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(200, 250), CellPadding = UDim2.fromOffset(14, 14), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	for i, dep in ipairs(info.Departments) do
		local card = UI.new("TextButton", { LayoutOrder = i, AutoButtonColor = false, Text = "", BackgroundColor3 = T.Bg, Parent = grid })
		UI.corner(card, 12)
		local st = UI.stroke(card, dep.Unlocked and dep.Color or T.Stroke)
		local top = UI.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = dep.Color, BackgroundTransparency = dep.Unlocked and 0.15 or 0.7, Size = UDim2.new(1, 0, 0, 150), Parent = card })
		UI.corner(top, 12)
		UI.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 0.55), Parent = top })
		UI.new("TextLabel", { BackgroundTransparency = 1, Text = dep.Icon, TextSize = 72, Font = T.Font, Size = UDim2.fromScale(1, 1), TextTransparency = dep.Unlocked and 0 or 0.5, Parent = top })
		if not dep.Unlocked then
			UI.new("TextLabel", { BackgroundTransparency = 1, Text = "🔒", TextSize = 26, Font = T.Font, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(30, 30), Parent = top })
		end
		UI.label(card, dep.Name, 17, { Font = T.FontBlack, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 0, 0, 160), Size = UDim2.new(1, 0, 0, 24), TextColor3 = dep.Unlocked and T.Text or T.Muted })
		UI.label(card, dep.MinRank <= 1 and "Frei" or ((dep.Unlocked and "" or "ab ") .. dep.MinRankName), 13, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 0, 0, 188), Size = UDim2.new(1, 0, 0, 18), TextColor3 = dep.Unlocked and T.Success or T.Warning })
		UI.label(card, dep.Plain and "ohne Uniform" or "mit Uniform", 11, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 0, 0, 212), Size = UDim2.new(1, 0, 0, 16), TextColor3 = T.Muted })
		card.MouseEnter:Connect(function()
			st.Thickness = 2
		end)
		card.MouseLeave:Connect(function()
			st.Thickness = 1
		end)
		card.MouseButton1Click:Connect(function()
			render(info, dep)
		end)
	end
end

function Sh.Open(ctx, info)
	ctxRef = ctx
	if not info then
		return
	end
	render(info, nil)
end

return Sh
