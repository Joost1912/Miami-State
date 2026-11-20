-- Charaktererstellung (Prompt 16): Menue links, 3D-Vorschau rechts (echte Figur in der Lobby-Kabine).
-- Nur Identitaet (Name, Geschlecht, Geburtsjahr). Aussehen und Outfit = eigener Roblox-Avatar, nicht waehlbar.
-- Alle Optionen aus Config.Appearance / Config.Clothing - die finale Pruefung macht der Server.
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local C = {}
local screen
local ctxRef, opts
local state
local previewToken = 0

function C.Close()
	if screen then
		screen:Destroy()
		screen = nil
	end
end

local function A()
	return ctxRef.Config.Appearance
end

local function schedulePreview()
	previewToken += 1
	local my = previewToken
	task.delay(0.3, function()
		if my == previewToken and screen then
			ctxRef.Request("Character.Preview", { Look = state.Look, Outfit = state.Outfit }, true)
		end
	end)
end

-- Bausteine ------------------------------------------------------------------------------------------------------------
local function section(parent, text)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	UI.label(parent, string.upper(text), 11, { TextColor3 = T.Muted, Font = T.FontBold })
end

-- Auswahl-Chips (Text). getter/setter arbeiten auf state
local function chips(parent, items, isOn, onPick, cell)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local grid = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
	UI.new("UIGridLayout", { CellSize = cell or UDim2.new(1 / 3, -6, 0, 36), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	local btns = {}
	local function paint()
		for i, b in ipairs(btns) do
			local on = isOn(items[i], i)
			b.BackgroundColor3 = on and T.Accent or T.Panel2
			b.TextColor3 = on and T.Bg or T.Text
		end
	end
	for i, it in ipairs(items) do
		local b = UI.new("TextButton", { AutoButtonColor = true, Text = it.Name, Font = T.FontBold, TextSize = 12, TextWrapped = true, LayoutOrder = i, Parent = grid })
		UI.corner(b, 8)
		btns[i] = b
		b.MouseButton1Click:Connect(function()
			onPick(it, i)
			paint()
			schedulePreview()
		end)
	end
	paint()
	return paint
end

-- Farbfelder
local function swatches(parent, colors, isOn, onPick, size)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local grid = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
	UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(size or 36, size or 36), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	local strokes = {}
	local function paint()
		for i, s in ipairs(strokes) do
			s.Transparency = isOn(i) and 0 or 1
		end
	end
	for i, col in ipairs(colors) do
		local b = UI.new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = col, LayoutOrder = i, Parent = grid })
		UI.corner(b, (size or 36) // 2)
		strokes[i] = UI.stroke(b, Color3.new(1, 1, 1), 3, 1)
		b.MouseButton1Click:Connect(function()
			onPick(i)
			paint()
			schedulePreview()
		end)
	end
	paint()
end

-- Reiter ------------------------------------------------------------------------------------------------------------------
local TABS = { { "Identity", "IDENTITAET" } }

local function renderTab(body, tab)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	body:ClearAllChildren()
	local list = UI.scroll(body, { ScrollBarThickness = 3 })
	UI.list(list, 10)
	UI.pad(list, 2)
	local Ap = A()
	if tab == "Identity" then
		section(list, "Vorname")
		local first = UI.input(list, "z.B. Alex", { Text = state.First })
		first:GetPropertyChangedSignal("Text"):Connect(function()
			state.First = first.Text
		end)
		section(list, "Nachname")
		local last = UI.input(list, "z.B. Rivera", { Text = state.Last })
		last:GetPropertyChangedSignal("Text"):Connect(function()
			state.Last = last.Text
		end)
		UI.label(list, "2-16 Buchstaben, keine Zahlen. Der Name wird vom Server und vom Roblox-Filter geprueft.", 11, { TextColor3 = T.Muted, AutomaticSize = Enum.AutomaticSize.Y })
		section(list, "Geschlecht")
		chips(list, Ap.Genders, function(it)
			return state.Gender == it.Id
		end, function(it)
			state.Gender = it.Id
		end)
		section(list, "Geburtsjahr")
		local year = UI.input(list, "1940 - 2008", { Text = tostring(state.BirthYear) })
		year:GetPropertyChangedSignal("Text"):Connect(function()
			state.BirthYear = tonumber(year.Text) or 0
		end)
		section(list, "Aussehen")
		UI.label(list, "Dein Charakter traegt dein normales Roblox-Avatar-Outfit (rechts zu sehen). Weitere Kleidung kannst du spaeter in den Geschaeften kaufen.", 12, { TextColor3 = T.Text, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y })
	elseif tab == "Body" then
		section(list, "Hautton")
		swatches(list, Ap.SkinTones, function(i)
			return state.Look.Skin == i
		end, function(i)
			state.Look.Skin = i
		end, 38)
		section(list, "Koerpermodell")
		chips(list, Ap.BodyTypes, function(it)
			return state.Look.Body == it.Id
		end, function(it)
			state.Look.Body = it.Id
		end, UDim2.new(0.5, -6, 0, 36))
		section(list, "Groesse")
		chips(list, Ap.Heights, function(_, i)
			return state.Look.Height == i
		end, function(_, i)
			state.Look.Height = i
		end)
		section(list, "Statur")
		chips(list, { { Name = "Schlank" }, { Name = "Normal" }, { Name = "Kraeftig" } }, function(_, i)
			return state.Look.Build == i
		end, function(_, i)
			state.Look.Build = i
		end)
	elseif tab == "Hair" then
		section(list, "Frisur")
		chips(list, Ap.HairStyles, function(it)
			return state.Look.Hair == it.Id
		end, function(it)
			state.Look.Hair = it.Id
		end, UDim2.new(0.5, -6, 0, 36))
		section(list, "Haarfarbe")
		local cols = {}
		for _, c in ipairs(Ap.HairColors) do
			table.insert(cols, c.Color)
		end
		swatches(list, cols, function(i)
			return state.Look.HairColor == i
		end, function(i)
			state.Look.HairColor = i
		end, 38)
	elseif tab == "Face" then
		section(list, "Augenbrauen")
		chips(list, Ap.Brows, function(it)
			return state.Look.Brows == it.Id
		end, function(it)
			state.Look.Brows = it.Id
		end, UDim2.new(0.5, -6, 0, 36))
		section(list, "Bart")
		chips(list, Ap.Beards, function(it)
			return state.Look.Beard == it.Id
		end, function(it)
			state.Look.Beard = it.Id
		end, UDim2.new(0.5, -6, 0, 36))
		UI.label(list, "Bart und Augenbrauen haben deine Haarfarbe. Tipp: 'GESICHT' unten rechts zoomt heran.", 11, { TextColor3 = T.Muted, AutomaticSize = Enum.AutomaticSize.Y })
	elseif tab == "Clothes" then
		section(list, "Start-Outfits")
		chips(list, Ap.StarterOutfits, function(it)
			for _, slot in ipairs({ "Top", "Bottom", "Shoes", "Hat", "Glasses" }) do
				if (it[slot] or false) ~= (state.Outfit[slot] or false) then
					return false
				end
			end
			return true
		end, function(it)
			state.Outfit = { Top = it.Top, Bottom = it.Bottom, Shoes = it.Shoes, Hat = it.Hat, Glasses = it.Glasses }
			renderTab(body, tab)
		end, UDim2.new(0.5, -6, 0, 36))
		local Cl = ctxRef.Config.Clothing
		local names = { Top = "Oberteil (T-Shirts, Hemden, Hoodies, Jacken)", Bottom = "Hose", Shoes = "Schuhe", Hat = "Kopfbedeckung", Glasses = "Brille" }
		for _, slot in ipairs({ "Top", "Bottom", "Shoes", "Hat", "Glasses" }) do
			section(list, names[slot])
			local items = {}
			if slot == "Hat" or slot == "Glasses" then
				table.insert(items, { Id = false, Name = "Keine" })
			end
			for _, id in ipairs(Ap.StarterItems[slot]) do
				table.insert(items, { Id = id, Name = Cl.Defs[id].Name })
			end
			chips(list, items, function(it)
				return (state.Outfit[slot] or false) == it.Id
			end, function(it)
				state.Outfit[slot] = it.Id or nil
			end, UDim2.new(0.5, -6, 0, 34))
		end
	end
end

function C.Open(ctx, o)
	ctxRef, opts = ctx, o or {}
	C.Close()
	local UI, T = ctx.UI, ctx.UI.Theme
	state = state or { First = "", Last = "", Gender = nil, BirthYear = 1998 }
	screen = UI.screen("MiamiCharacterCreator", 60)
	local vp = Workspace.CurrentCamera.ViewportSize
	local narrow = vp.X < 700
	local w = narrow and (vp.X - 24) or math.clamp(vp.X * 0.38, 340, 480)
	local panel = UI.new("Frame", { Position = narrow and UDim2.new(0, 12, 0.42, 0) or UDim2.fromOffset(28, 70), Size = narrow and UDim2.new(1, -24, 0.58, -12) or UDim2.new(0, w, 1, -98), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.06, Parent = screen })
	UI.corner(panel, 16)
	UI.stroke(panel, T.Stroke, 1, 0.2)
	UI.pad(panel, 20)
	UI.new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), Font = T.FontBlack, TextSize = 30, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = "MIAMI STATE", Parent = panel })
	local sub = UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 16), Font = T.FontBold, TextSize = 12, TextColor3 = T.Accent, TextXAlignment = Enum.TextXAlignment.Left, Text = "ERSTELLE DEINEN CHARAKTER", Parent = panel })
	UI.new("UIGradient", { Color = ColorSequence.new(T.Accent, T.Accent2), Parent = sub })
	-- Reiterleiste
	local tabs = UI.new("Frame", { Visible = #TABS > 1, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 64), Size = UDim2.new(1, 0, 0, 32), Parent = panel })
	UI.new("UIGridLayout", { CellSize = UDim2.new(1 / #TABS, -4, 1, 0), CellPadding = UDim2.fromOffset(4, 0), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tabs })
	local body = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, #TABS > 1 and 106 or 66), Size = UDim2.new(1, 0, 1, #TABS > 1 and -186 or -146), Parent = panel })
	local tabBtns = {}
	local current = "Identity"
	local function select(id)
		current = id
		for k, b in pairs(tabBtns) do
			b.BackgroundColor3 = (k == id) and T.Accent or T.Panel2
			b.TextColor3 = (k == id) and T.Bg or T.Text
		end
		renderTab(body, id)
	end
	for i, t in ipairs(TABS) do
		local b = UI.new("TextButton", { Name = "Tab_" .. t[1], AutoButtonColor = true, Text = t[2], Font = T.FontBold, TextSize = 11, LayoutOrder = i, Parent = tabs })
		UI.corner(b, 8)
		tabBtns[t[1]] = b
		b.MouseButton1Click:Connect(function()
			select(t[1])
		end)
	end
	-- Fusszeile
	local err = UI.new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -58), Size = UDim2.new(1, 0, 0, 18), Font = T.FontBold, TextSize = 12, TextColor3 = T.Danger, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "", Parent = panel })
	local create = UI.button(panel, "CHARAKTER ERSTELLEN", "primary", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 50), TextSize = 17 })
	UI.new("UIGradient", { Color = ColorSequence.new(T.Accent, T.Accent2), Parent = create })
	local busy = false
	create.MouseButton1Click:Connect(function()
		if busy then
			return
		end
		-- schnelle Vorpruefung (der Server prueft verbindlich)
		local nameOk = function(s)
			return #s >= 2 and #s <= 16 and s:match("^%a[%a%-' ]*%a$") ~= nil
		end
		if not nameOk(state.First) or not nameOk(state.Last) then
			err.Text = "Vor- und Nachname: 2-16 Buchstaben, keine Zahlen"
			select("Identity")
			return
		end
		if not state.Gender then
			err.Text = "Bitte Geschlecht waehlen"
			select("Identity")
			return
		end
		err.Text = ""
		busy = true
		create.Text = "WIRD GESPEICHERT ..."
		local res = ctxRef.Request("Character.Create", {
			FirstName = state.First, LastName = state.Last, Gender = state.Gender, BirthYear = state.BirthYear,
		})
		busy = false
		create.Text = "CHARAKTER ERSTELLEN"
		if res.ok then
			state = nil
			-- auf das gespeicherte Profil warten, dann zur Auswahl
			local t0 = os.clock()
			while not (ctxRef.Profile and ctxRef.Profile.Character.Created) and os.clock() - t0 < 5 do
				task.wait(0.1)
			end
			C.Close()
			if opts.OnCreated then
				opts.OnCreated()
			end
		else
			err.Text = res.msg or "Fehler"
		end
	end)
	ctx.Controllers.Login.ViewControls(screen)
	select(current)
end

return C
