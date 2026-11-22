-- Ladenmenue (Prompt 08): EIN Menue fuer alle Geschaefte (Supermarkt, Werkzeug, Waffenladen, Langwaffenhaendler,
-- Kleidung, Juwelier ...). Aussehen je Laden ueber Katalogfelder (Icon, Farbe, Kind). Eigene ScreenGui "MiamiStore".
-- Preise/Sperren werden nur angezeigt - abgerechnet und geprueft wird ausschliesslich auf dem Server.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local S = {}
local screen, conn
local ctxRef, shop
local state = { Tab = "Shop", Cat = "Alle" }

local CAT_ICON = { Weapons = "🎯", Ammo = "📦", Gear = "🧰", Documents = "📄", Food = "🥪", Medical = "🩹", Tools = "🔧", Misc = "🛍", Valuables = "💎", Keys = "🔑" }
local SLOT_ICON = { Top = "👕", Bottom = "👖", Shoes = "👟", Hat = "🧢", Glasses = "🕶" }

function S.Close()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if screen then
		screen:Destroy()
		screen = nil
	end
	shop = nil
end

-- Knopf in Ladenfarbe (UI.button setzt beim Hover die Standardfarbe zurueck -> eigener Hover)
local function colorButton(parent, text, color, props)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local b = UI.new("TextButton", { AutoButtonColor = false, BackgroundColor3 = color, Text = text, TextColor3 = T.Bg, Font = T.FontBold, TextSize = 13, Size = UDim2.new(1, 0, 0, 36), Parent = parent })
	UI.corner(b, 8)
	b.MouseEnter:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.15) }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = color }):Play()
	end)
	for k, v in pairs(props or {}) do
		b[k] = v
	end
	return b
end

local function isClothing()
	return shop and shop.Kind == "Clothing"
end

local function defOf(id)
	if isClothing() then
		return ctxRef.Config.Clothing.Defs[id]
	end
	return ctxRef.Config.Items.Defs[id]
end

local function catOf(id)
	local d = defOf(id)
	if not d then
		return "Misc"
	end
	return isClothing() and d.Slot or d.Category
end

local function catName(c)
	if isClothing() then
		for _, s in ipairs(ctxRef.Config.Clothing.Slots) do
			if s.Id == c then
				return s.Name
			end
		end
	end
	for _, x in ipairs(ctxRef.Config.Items.Categories) do
		if x.Id == c then
			return x.Name
		end
	end
	return c
end

local function refresh()
	if not shop then
		return
	end
	local r = ctxRef.Request("Shop.Info", { ShopId = shop.ShopId }, true)
	if r.ok and r.data then
		shop = r.data
		S.Render()
	end
end

-- Artikel-Karte
local function itemCard(grid, entry)
	local UI, T, F = ctxRef.UI, ctxRef.UI.Theme, ctxRef.Format
	local def = defOf(entry.Id)
	if not def then
		return
	end
	local accent = shop.Color or T.Accent
	local card = UI.new("Frame", { BackgroundColor3 = T.Panel2, Parent = grid })
	UI.corner(card, 12)
	UI.stroke(card, entry.Locked and T.Stroke or accent, 1, entry.Locked and 0 or 0.55)
	UI.pad(card, 10)
	-- Symbol / Farbmuster
	local swatch = UI.new("TextLabel", { Size = UDim2.fromOffset(40, 40), BackgroundColor3 = isClothing() and def.Color or accent, BackgroundTransparency = isClothing() and 0 or 0.75, Font = T.FontBold, TextSize = 22, Text = isClothing() and "" or (CAT_ICON[def.Category] or "🛍"), TextColor3 = T.Text, Parent = card })
	UI.corner(swatch, 10)
	if isClothing() then
		UI.stroke(swatch, Color3.new(1, 1, 1), 1, 0.7)
		UI.new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = SLOT_ICON[def.Slot] or "", TextSize = 18, Font = T.FontBold, TextTransparency = 0.25, Parent = swatch })
	end
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -48, 0, 20), Font = T.FontBold, TextSize = 14, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = def.Name, Parent = card })
	local priceText = F.money(entry.Price) .. ((entry.Pack or 1) > 1 and ("  /  " .. entry.Pack .. " Stk.") or "")
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(48, 20), Size = UDim2.new(1, -48, 0, 18), Font = T.FontBlack, TextSize = 15, TextColor3 = T.Success, TextXAlignment = Enum.TextXAlignment.Left, Text = priceText, Parent = card })
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 30), Font = T.Font, TextSize = 11, TextColor3 = T.Muted, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = entry.Locked and "" or (def.Desc or catName(catOf(entry.Id))), Parent = card })
	if entry.Locked then
		local lock = UI.new("TextLabel", { BackgroundColor3 = T.Bg, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 30), Font = T.FontBold, TextSize = 11, TextColor3 = entry.Locked == "Bereits gekauft" and T.Success or T.Warning, TextWrapped = true, Text = (entry.Locked == "Bereits gekauft" and "✓ " or "🔒 ") .. entry.Locked, Parent = card })
		UI.corner(lock, 8)
		return
	end
	local stackOne = isClothing() or (def.Stack == 1)
	local row = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 30), Parent = card })
	UI.list(row, 5, true)
	local count = 1
	if not stackOne then
		local cnt = UI.button(row, "1x", "secondary", { Size = UDim2.new(0.22, -4, 1, 0), TextSize = 12 })
		cnt.MouseButton1Click:Connect(function()
			count = count % 5 + 1
			cnt.Text = count .. "x"
		end)
	end
	local w = stackOne and 0.5 or 0.39
	-- Prompt 15: Schwarzmarkt (Dealer) nimmt nur Bargeld
	local methods = shop.CashOnly and { { "Cash", "NUR BAR" } } or { { "Cash", "BAR" }, { "Bank", "KARTE" } }
	if shop.CashOnly then
		w = stackOne and 1 or 0.78
	end
	for i, m in ipairs(methods) do
		local b = (i == 1) and colorButton(row, m[2], accent, { Size = UDim2.new(w, -4, 1, 0), TextSize = 12 })
			or UI.button(row, m[2], "secondary", { Size = UDim2.new(w, -4, 1, 0), TextSize = 12 })
		b.Name = "Buy" .. m[1] .. "_" .. entry.Id
		b.MouseButton1Click:Connect(function()
			local res = ctxRef.Request("Shop.Buy", { ShopId = shop.ShopId, ItemId = entry.Id, Count = count, Method = m[1], TxId = ctxRef.TxId() })
			if res.ok then
				refresh()
			end
		end)
	end
end

-- Kleidung: Umkleide (gekaufte Teile an-/ablegen)
local function renderWardrobe(body)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local W = ctxRef.Profile.Wardrobe or { Owned = {}, Current = {} }
	local list = UI.scroll(body)
	UI.list(list, 10)
	UI.label(list, "Gekaufte Kleidung anziehen. Waehle ein Teil pro Bereich - Aenderungen gelten sofort.", 12, { TextColor3 = T.Muted })
	for _, slot in ipairs(ctxRef.Config.Clothing.Slots) do
		local owned = {}
		for _, id in ipairs(W.Owned) do
			local d = ctxRef.Config.Clothing.Defs[id]
			if d and d.Slot == slot.Id then
				table.insert(owned, id)
			end
		end
		local sec = UI.new("Frame", { BackgroundColor3 = T.Panel2, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = list })
		UI.corner(sec, 10)
		UI.pad(sec, 10)
		UI.list(sec, 6)
		UI.label(sec, (SLOT_ICON[slot.Id] or "") .. "  " .. slot.Name:upper(), 12, { Font = T.FontBlack, TextColor3 = shop.Color or T.Accent })
		local chips = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = sec })
		UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(150, 30), CellPadding = UDim2.fromOffset(6, 6), Parent = chips })
		if #owned == 0 then
			UI.label(sec, "Noch nichts gekauft.", 12, { TextColor3 = T.Muted })
		end
		for _, id in ipairs(owned) do
			local d = ctxRef.Config.Clothing.Defs[id]
			local on = W.Current[slot.Id] == id
			local b = on and colorButton(chips, "✓ " .. d.Name, shop.Color or T.Accent, { TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd })
				or UI.button(chips, d.Name, "secondary", { TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd })
			b.Name = "Wear_" .. id
			local sw = UI.new("Frame", { Size = UDim2.fromOffset(6, 18), Position = UDim2.new(0, 4, 0.5, -9), BackgroundColor3 = d.Color, Parent = b })
			UI.corner(sw, 3)
			b.MouseButton1Click:Connect(function()
				local sel = { [slot.Id] = on and false or id }
				ctxRef.Request("Clothing.Wear", { Selection = sel })
			end)
		end
	end
	local reset = UI.button(list, "EIGENE KLEIDUNG (ROBLOX-AVATAR) ANZIEHEN", "secondary", { Size = UDim2.new(1, -6, 0, 36), TextSize = 12 })
	reset.MouseButton1Click:Connect(function()
		ctxRef.Request("Clothing.Reset")
	end)
end

-- Kleidung: Outfits speichern / anziehen / loeschen
local function renderOutfits(body)
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	local W = ctxRef.Profile.Wardrobe or { Outfits = {}, Current = {} }
	local list = UI.scroll(body)
	UI.list(list, 8)
	UI.label(list, "Speichere deine aktuelle Kleidung als Outfit und wechsle spaeter mit einem Klick.", 12, { TextColor3 = T.Muted })
	for i = 1, ctxRef.Config.Clothing.MaxOutfits do
		local o = W.Outfits[i]
		local filled = o and next(o) ~= nil
		local row = UI.new("Frame", { BackgroundColor3 = T.Panel2, Size = UDim2.new(1, -6, 0, 58), Parent = list })
		UI.corner(row, 10)
		UI.pad(row, 10)
		UI.new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(0.5, 0, 0, 18), Font = T.FontBlack, TextSize = 14, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = "OUTFIT " .. i, Parent = row })
		local parts = {}
		for _, slot in ipairs(ctxRef.Config.Clothing.Slots) do
			local d = filled and ctxRef.Config.Clothing.Defs[o[slot.Id] or ""]
			if d then
				table.insert(parts, d.Name)
			end
		end
		UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(0.55, 0, 0, 16), Font = T.Font, TextSize = 11, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = filled and table.concat(parts, ", ") or "leer", Parent = row })
		local btns = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(0.44, 0, 0, 30), Parent = row })
		UI.list(btns, 5, true)
		local function btn(text, style, action)
			local b = UI.button(btns, text, style, { Size = UDim2.new(1 / 3, -4, 1, 0), TextSize = 11 })
			b.MouseButton1Click:Connect(function()
				ctxRef.Request(action, { Index = i })
			end)
			return b
		end
		btn("SPEICHERN", "secondary", "Clothing.SaveOutfit").Name = "Save_" .. i
		local wear = btn("ANZIEHEN", "primary", "Clothing.WearOutfit")
		wear.Name = "WearOutfit_" .. i
		local del = btn("LOESCHEN", "danger", "Clothing.DeleteOutfit")
		del.Name = "Delete_" .. i
		if not filled then
			-- leerer Platz: nur Speichern (Knoepfe bleiben an ihrer Position)
			for _, b in ipairs({ wear, del }) do
				b.Active, b.AutoButtonColor, b.BackgroundTransparency, b.TextTransparency = false, false, 1, 1
			end
		end
	end
end

-- Dealer: Liste mit Suche links, Details rechts. Kauf ueber Shop.Buy, Verkauf ueber den bestehenden Hehler (Crime.Fence).
local WEAPON_CLASS = { Handgun = "Pistole", SMG = "Maschinenpistole", Shotgun = "Schrotflinte", Rifle = "Gewehr" }
local function renderDealer(content)
	local UI, T, F = ctxRef.UI, ctxRef.UI.Theme, ctxRef.Format
	local accent = shop.Color or T.Accent
	local ROW, ROW_ON = Color3.fromRGB(30, 33, 41), accent:Lerp(Color3.fromRGB(30, 33, 41), 0.45)
	local OWNED = Color3.fromRGB(34, 96, 62)
	state.Mode = state.Mode or "Buy"
	state.Search = state.Search or ""
	state.Count = state.Count or 1
	local function text(parent, value, size, color, font, props)
		local l = UI.new("TextLabel", { BackgroundTransparency = 1, Text = value, TextSize = size, TextColor3 = color or T.Text, Font = font or T.Font, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = parent })
		for k, v in pairs(props or {}) do
			l[k] = v
		end
		return l
	end
	local left = UI.new("Frame", { Name = "DealerList", BackgroundTransparency = 1, Size = UDim2.new(0.42, -6, 1, 0), Parent = content })
	local right = UI.new("Frame", { Name = "DealerDetail", BackgroundColor3 = Color3.fromRGB(24, 27, 34), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.58, -6, 1, 0), Parent = content })
	UI.corner(right, 8)
	UI.pad(right, 16)
	-- Kaufen / Verkaufen
	local modes = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Parent = left })
	UI.list(modes, 6, true)
	for _, d in ipairs({ { "Buy", "KAUFEN" }, { "Sell", "VERKAUFEN" } }) do
		local on = state.Mode == d[1]
		local b = on and colorButton(modes, d[2], accent, { Size = UDim2.new(0.5, -3, 1, 0), TextSize = 12, TextColor3 = Color3.new(1, 1, 1) })
			or UI.button(modes, d[2], "secondary", { Size = UDim2.new(0.5, -3, 1, 0), TextSize = 12 })
		b.Name = "Mode_" .. d[1]
		b.MouseButton1Click:Connect(function()
			if state.Mode ~= d[1] then
				state.Mode, state.Sel, state.Count = d[1], nil, 1
				if d[1] == "Sell" then
					local r = ctxRef.Request("Crime.FenceOffer", nil, true)
					state.Offer = r.ok and r.data or { Items = {} }
				end
				S.Render()
			end
		end)
	end
	local search = UI.new("TextBox", { Name = "Search", Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = ROW, ClearTextOnFocus = false, PlaceholderText = "Suchen ...", PlaceholderColor3 = T.Muted, Text = state.Search, TextColor3 = T.Text, Font = T.Font, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Parent = left })
	UI.corner(search, 6)
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = search })
	local list = UI.new("ScrollingFrame", { Name = "Rows", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 1, -80), ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = left })
	UI.list(list, 4)

	local function entries()
		local out = {}
		if state.Mode == "Buy" then
			for _, e in ipairs(shop.Items) do
				local def = defOf(e.Id)
				if def then
					table.insert(out, { Id = e.Id, Name = def.Name, Def = def, Entry = e, Price = e.Price, Owned = e.Locked == "Bereits gekauft" })
				end
			end
		else
			for _, it in ipairs((state.Offer or {}).Items or {}) do
				table.insert(out, { Id = it.Id, Name = it.Name, Def = ctxRef.Config.Items.Defs[it.Id], Offer = it, Price = it.Net })
			end
		end
		return out
	end

	local function drawDetail(e)
		right:ClearAllChildren()
		UI.corner(right, 8)
		UI.pad(right, 16)
		if not e then
			text(right, state.Mode == "Buy" and "Wähle links einen Artikel." or "Keine Beute dabei.", 14, T.Muted, T.Font, { Size = UDim2.new(1, 0, 0, 24) })
			return
		end
		local def = e.Def
		local art = UI.new("TextLabel", { Name = "Art", Size = UDim2.new(1, 0, 0, 104), BackgroundColor3 = Color3.fromRGB(16, 18, 24), Text = CAT_ICON[def.Category] or "💰", TextSize = 50, Font = T.FontBold, Parent = right })
		UI.corner(art, 6)
		text(right, def.Name, 21, T.Text, T.FontBlack, { Position = UDim2.fromOffset(0, 114), Size = UDim2.new(1, 0, 0, 26) })
		text(right, def.Desc or "", 12, T.Muted, T.Font, { Position = UDim2.fromOffset(0, 142), Size = UDim2.new(1, 0, 0, 34), TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top })
		local stats = {}
		if def.Weapon then
			local ammo = ctxRef.Config.Items.Defs[def.Weapon.Ammo]
			stats = { { "Typ", WEAPON_CLASS[def.Weapon.Class] or def.Weapon.Class }, { "Magazin", tostring(def.Weapon.Mag) }, { "Munition", ammo and ammo.Name or "-" } }
		elseif e.Offer then
			stats = { { "Im Besitz", tostring(e.Offer.Count) }, { "Marktwert", F.money(e.Offer.Value) }, { "Du bekommst", F.money(e.Offer.Net) } }
		else
			local have = ((ctxRef.Profile.Inventory or {}).Items or {})[e.Id] or 0
			stats = { { "Packung", (e.Entry.Pack or 1) .. " Stk." }, { "Im Besitz", tostring(have) } }
		end
		local box = UI.new("Frame", { Name = "Stats", Position = UDim2.fromOffset(0, 182), Size = UDim2.new(1, 0, 0, #stats * 25 + 12), BackgroundColor3 = Color3.fromRGB(16, 18, 24), Parent = right })
		UI.corner(box, 6)
		for i, st in ipairs(stats) do
			local y = 6 + (i - 1) * 25
			text(box, st[1], 13, T.Muted, T.Font, { Position = UDim2.fromOffset(12, y), Size = UDim2.new(0.45, -12, 0, 25) })
			text(box, st[2], 13, T.Text, T.FontBold, { Position = UDim2.new(0.45, 0, 0, y), Size = UDim2.new(0.55, -12, 0, 25), TextXAlignment = Enum.TextXAlignment.Right })
		end
		local foot = UI.new("Frame", { Name = "Actions", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 76), Parent = right })
		if state.Mode == "Buy" then
			local stackOne = def.Stack == 1
			local count = stackOne and 1 or state.Count
			text(foot, F.money(e.Price * count), 22, T.Success, T.FontBlack, { Size = UDim2.new(0.6, 0, 0, 30) })
			if not stackOne then
				local c = UI.button(foot, count .. "x", "secondary", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(52, 28), TextSize = 12 })
				c.MouseButton1Click:Connect(function()
					state.Count = state.Count % 5 + 1
					drawDetail(e)
				end)
			end
			local locked = e.Entry.Locked
			local buy = colorButton(foot, locked and tostring(locked) or "KAUFEN  ·  NUR BAR", locked and Color3.fromRGB(70, 74, 84) or accent, { Name = "BuySelected", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 38), TextColor3 = Color3.new(1, 1, 1), TextSize = 14 })
			if not locked then
				buy.MouseButton1Click:Connect(function()
					local res = ctxRef.Request("Shop.Buy", { ShopId = shop.ShopId, ItemId = e.Id, Count = count, Method = "Cash", TxId = ctxRef.TxId() })
					if res.ok then
						refresh()
					end
				end)
			end
		else
			text(foot, F.money(e.Offer.Net * e.Offer.Count), 22, T.Success, T.FontBlack, { Size = UDim2.new(1, 0, 0, 30) })
			local function sell(id)
				if ctxRef.Request("Crime.Fence", id and { ItemId = id } or {}).ok then
					local r = ctxRef.Request("Crime.FenceOffer", nil, true)
					state.Offer = r.ok and r.data or { Items = {} }
					state.Sel = nil
					S.Render()
				end
			end
			local one = colorButton(foot, "VERKAUFEN", accent, { Name = "SellSelected", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(0.5, -3, 0, 38), TextColor3 = Color3.new(1, 1, 1), TextSize = 13 })
			one.MouseButton1Click:Connect(function()
				sell(e.Id)
			end)
			local all = UI.button(foot, "ALLES", "secondary", { Name = "SellAll", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.new(0.5, -3, 0, 38), TextSize = 13 })
			all.MouseButton1Click:Connect(function()
				sell(nil)
			end)
		end
	end

	local function drawList()
		for _, c in ipairs(list:GetChildren()) do
			if c:IsA("GuiButton") then
				c:Destroy()
			end
		end
		local q = string.lower(state.Search)
		local first, selected
		for i, e in ipairs(entries()) do
			if q == "" or string.find(string.lower(e.Name), q, 1, true) then
				first = first or e
				local on = state.Sel == e.Id
				if on then
					selected = e
				end
				local row = UI.new("TextButton", { Name = "Row_" .. e.Id, AutoButtonColor = false, LayoutOrder = i, Text = "", Size = UDim2.new(1, -8, 0, 46), BackgroundColor3 = on and ROW_ON or (e.Owned and OWNED or ROW), Parent = list })
				UI.corner(row, 6)
				local ic = UI.new("TextLabel", { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Color3.fromRGB(16, 18, 24), Text = CAT_ICON[e.Def.Category] or "💰", TextSize = 18, Font = T.FontBold, Parent = row })
				UI.corner(ic, 5)
				text(row, e.Name, 13, T.Text, T.FontBold, { Position = UDim2.fromOffset(48, 6), Size = UDim2.new(1, -56, 0, 17) })
				text(row, e.Owned and "Im Besitz" or F.money(e.Price), 12, e.Owned and Color3.fromRGB(160, 240, 190) or T.Success, T.Font, { Position = UDim2.fromOffset(48, 24), Size = UDim2.new(1, -56, 0, 15) })
				row.MouseButton1Click:Connect(function()
					state.Sel, state.Count = e.Id, 1
					drawList()
				end)
			end
		end
		if not selected and first then
			state.Sel = first.Id
			return drawList()
		end
		drawDetail(selected)
	end
	search:GetPropertyChangedSignal("Text"):Connect(function()
		state.Search = search.Text
		state.Sel = nil
		drawList()
	end)
	drawList()
end

function S.Render()
	if not screen or not shop then
		return
	end
	local UI, T, F = ctxRef.UI, ctxRef.UI.Theme, ctxRef.Format
	local content = screen:FindFirstChild("Body", true)
	if shop.Kind == "Dealer" then
		-- Tippen in der Suche nicht durch Geld-Updates unterbrechen
		local box = content:FindFirstChild("Search", true)
		if box and box:IsFocused() then
			return
		end
		content:ClearAllChildren()
		UI.pad(content, 12)
		return renderDealer(content)
	end
	content:ClearAllChildren()
	UI.pad(content, 16)
	local accent = shop.Color or T.Accent
	-- Kopf: Untertitel, Geldbeutel
	local head = UI.new("Frame", { BackgroundColor3 = T.Panel2, Size = UDim2.new(1, 0, 0, 54), Parent = content })
	UI.corner(head, 12)
	UI.new("UIGradient", { Rotation = 0, Color = ColorSequence.new(accent:Lerp(T.Panel2, 0.55), T.Panel2), Parent = head })
	UI.pad(head, 10)
	local icon = UI.new("TextLabel", { Size = UDim2.fromOffset(34, 34), BackgroundColor3 = accent, Font = T.FontBold, TextSize = 20, Text = shop.Icon or "🛍", Parent = head })
	UI.corner(icon, 17)
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -230, 1, 0), Font = T.FontBold, TextSize = 13, TextColor3 = T.Text, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Text = shop.Subtitle or "", Parent = head })
	local p = ctxRef.Profile
	UI.new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(180, 18), Font = T.FontBlack, TextSize = 15, TextColor3 = T.Success, TextXAlignment = Enum.TextXAlignment.Right, Text = "Bar " .. F.money(p.Money.Cash), Parent = head })
	UI.new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 18), Size = UDim2.fromOffset(180, 16), Font = T.FontBold, TextSize = 12, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Right, Text = "Konto " .. F.money(p.Money.Bank), Parent = head })
	-- Prompt 16: Friseur (Frisur, Haarfarbe, Augenbrauen, Bart) - Server prueft Ort, Auswahl und Bezahlung
	if shop.Kind == "Barber" then
		local Ap = ctxRef.Config.Appearance
		local cur = p.Character.Appearance or {}
		state.Barber = state.Barber or {
			Hair = cur.V == 2 and cur.Hair or Ap.Default.Hair, HairColor = cur.V == 2 and cur.HairColor or Ap.Default.HairColor,
			Brows = cur.V == 2 and cur.Brows or Ap.Default.Brows, Beard = cur.V == 2 and cur.Beard or Ap.Default.Beard,
		}
		local sel = state.Barber
		local list = UI.scroll(content, { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 1, -110) })
		UI.list(list, 8)
		if cur.V ~= 2 then
			UI.label(list, "Hinweis: Dein Charakter nutzt noch den Roblox-Avatar. Mit dem ersten Friseurbesuch wechselst du auf das MIAMI-STATE-Aussehen (Hautton, Groesse und Statur bleiben, Kleidung aus deiner Garderobe).", 12, { TextColor3 = T.Warning, AutomaticSize = Enum.AutomaticSize.Y })
		end
		local function group(title, items, key, isColor)
			UI.label(list, title:upper(), 11, { TextColor3 = T.Muted, Font = T.FontBold })
			local grid = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = list })
			UI.new("UIGridLayout", { CellSize = isColor and UDim2.fromOffset(34, 34) or UDim2.new(0.25, -6, 0, 32), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
			for i, it in ipairs(items) do
				local val = isColor and i or it.Id
				local on = sel[key] == val
				local b = UI.new("TextButton", { AutoButtonColor = true, LayoutOrder = i, Text = isColor and "" or it.Name, Font = T.FontBold, TextSize = 11, TextWrapped = true,
					BackgroundColor3 = isColor and it.Color or (on and accent or T.Panel2), TextColor3 = on and T.Bg or T.Text, Parent = grid })
				UI.corner(b, isColor and 17 or 8)
				if isColor then
					UI.stroke(b, Color3.new(1, 1, 1), 3, on and 0 or 1)
				end
				b.MouseButton1Click:Connect(function()
					sel[key] = val
					S.Render()
				end)
			end
		end
		group("Frisur", Ap.HairStyles, "Hair")
		group("Haarfarbe", Ap.HairColors, "HairColor", true)
		group("Augenbrauen", Ap.Brows, "Brows")
		group("Bart", Ap.Beards, "Beard")
		local row = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 40), Parent = content })
		UI.list(row, 8, true)
		for i, m in ipairs({ { "Cash", "BAR" }, { "Bank", "KARTE" } }) do
			local b = (i == 1) and colorButton(row, string.format("%s  %s", m[2], F.money(Ap.BarberPrice)), accent, { Size = UDim2.new(0.5, -4, 1, 0), TextSize = 14 })
				or UI.button(row, string.format("%s  %s", m[2], F.money(Ap.BarberPrice)), "secondary", { Size = UDim2.new(0.5, -4, 1, 0), TextSize = 14 })
			b.MouseButton1Click:Connect(function()
				ctxRef.Request("Barber.Apply", { Hair = sel.Hair, HairColor = sel.HairColor, Brows = sel.Brows, Beard = sel.Beard, Method = m[1] })
			end)
		end
		return
	end
	-- Reiter
	local tabs = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 30), Parent = content })
	UI.list(tabs, 6, true)
	local defs = {}
	if isClothing() then
		defs = { { "Shop", "KAUFEN" }, { "Wardrobe", "UMKLEIDE" }, { "Outfits", "OUTFITS" } }
	elseif shop.Info then
		defs = { { "Shop", shop.Kind == "Jeweler" and "AUSSTELLUNG" or "SORTIMENT" }, { "Info", "INFO" } }
	end
	for _, d in ipairs(defs) do
		local on = state.Tab == d[1]
		local b = on and colorButton(tabs, d[2], accent, { Size = UDim2.fromOffset(120, 30), TextSize = 12 })
			or UI.button(tabs, d[2], "secondary", { Size = UDim2.fromOffset(120, 30), TextSize = 12 })
		b.Name = "Tab_" .. d[1]
		b.MouseButton1Click:Connect(function()
			state.Tab = d[1]
			S.Render()
		end)
	end
	local topOff = (#defs > 0) and 100 or 62
	local body = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, topOff), Size = UDim2.new(1, 0, 1, -topOff), Parent = content })
	if state.Tab == "Wardrobe" then
		return renderWardrobe(body)
	elseif state.Tab == "Outfits" then
		return renderOutfits(body)
	elseif state.Tab == "Info" then
		local box = UI.new("Frame", { BackgroundColor3 = T.Panel2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = body })
		UI.corner(box, 12)
		UI.pad(box, 14)
		UI.list(box, 8)
		UI.label(box, (shop.Icon or "") .. "  " .. (shop.Title or ""):upper(), 16, { Font = T.FontBlack, TextColor3 = accent })
		UI.label(box, shop.Info or "", 13, { AutomaticSize = Enum.AutomaticSize.Y })
		return
	end
	-- Kategorie-Filter
	local cats, seen = { "Alle" }, {}
	for _, e in ipairs(shop.Items) do
		local c = catOf(e.Id)
		if not seen[c] then
			seen[c] = true
			table.insert(cats, c)
		end
	end
	if not seen[state.Cat] then
		state.Cat = "Alle"
	end
	local filter = UI.new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 28), ScrollBarThickness = 0, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.X, Parent = body })
	UI.list(filter, 6, true)
	if #cats > 2 then
		for _, c in ipairs(cats) do
			local on = state.Cat == c
			local b = UI.button(filter, c == "Alle" and "Alle" or catName(c), "secondary", { Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, TextSize = 11, BackgroundColor3 = on and accent:Lerp(T.Panel2, 0.4) or T.Panel2 })
			UI.pad(b, 8)
			b.MouseButton1Click:Connect(function()
				state.Cat = c
				S.Render()
			end)
		end
	end
	local gy = (#cats > 2) and 36 or 0
	local grid = UI.scroll(body, { Position = UDim2.fromOffset(0, gy), Size = UDim2.new(1, 0, 1, -gy) })
	local vp = Workspace.CurrentCamera.ViewportSize
	local cols = vp.X < 700 and 2 or 3
	UI.new("UIGridLayout", { CellSize = UDim2.new(1 / cols, -8, 0, 128), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	for _, e in ipairs(shop.Items) do
		if state.Cat == "Alle" or catOf(e.Id) == state.Cat then
			itemCard(grid, e)
		end
	end
end

function S.Open(ctx, data)
	ctxRef = ctx
	S.Close()
	shop = data
	if not shop or not shop.ShopId then
		return
	end
	-- optional direkt mit Reiter oeffnen (z.B. "Wardrobe" / "Outfits" / "Info")
	state = { Tab = data.Tab or "Shop", Cat = "Alle" }
	local UI = ctx.UI
	screen = UI.screen("MiamiStore", 20)
	local vp = Workspace.CurrentCamera.ViewportSize
	local w = math.min(840, vp.X - 24)
	local h = math.min(580, vp.Y - 40)
	local _, content = UI.window(screen, shop.Title or "Laden", UDim2.fromOffset(w, h), function()
		S.Close()
		ctx.Closed("Shop")
	end)
	content.Name = "Body"
	S.Render()
	-- Geld/Kleidung aendern sich -> neu zeichnen (Sperren holt refresh() nach Kaeufen)
	conn = ctx.ProfileChanged:Connect(function()
		if screen then
			S.Render()
		end
	end)
	-- Laden verlassen -> Menue schliessen
	local token = {}
	S._token = token
	task.spawn(function()
		while screen and S._token == token do
			task.wait(1)
			local r = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
			if r and S._origin and (r.Position - S._origin).Magnitude > 30 then
				S.Close()
				ctx.Closed("Shop")
			end
		end
	end)
	local r = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	S._origin = r and r.Position
end

return S
