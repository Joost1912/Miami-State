-- Street-Controller (Prompt 15): Taste F (Schlag/Zerstoeren), Ausdauer/Sprint, Snackautomat, PD-Waffenschrank,
-- Naehe-Kartenmarker.
-- * F: Ist gerade eine F-Interaktion sichtbar (Fahrzeug, Dealer ...), uebernimmt diese die Taste. Sonst Schlag auf das
--   naechste intakte zerstoerbare Objekt in Reichweite (Request "Melee.Strike", Server prueft Abstand/Takt/Zustand).
--   Steht man dagegen vor einer Tuer, oeffnet F die Tuer (gewohnte Interaktion bleibt erhalten). Sonst Schlag ins Leere.
-- * Hinweis "[F] Zuschlagen" mit Haltbarkeitsbalken ueber Vitrinen/Automaten in der Naehe.
-- * Sprint mit Shift: Ausdauer sinkt, erholt sich im Gehen; "Rush Energy" fuellt sie (Push "Stamina").
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local St = {}
local ctxRef
local player = Players.LocalPlayer
local shown = {} -- sichtbare ProximityPrompts
local hint, hintBar, hintTarget
local vendWin, armoryWin

local SPRINT, WALK = 24, 16
local stamina, sprinting, lastDrain = 1, false, 0

function St.Close() end

local function root()
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function blocked()
	if player:GetAttribute("Cuffed") or player:GetAttribute("Jailed") or player:GetAttribute("Carried") or player:GetAttribute("Injury") == "Unconscious" then
		return true
	end
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return not h or h.Health <= 0 or h.SeatPart ~= nil
end

-- naechstes intaktes zerstoerbares Objekt (Abstand zur Scheibe)
local function nearestDestructible(range)
	local r = root()
	if not r then
		return nil
	end
	local best, bestD
	for _, m in ipairs(CollectionService:GetTagged("Destructible")) do
		if m:IsA("Model") and m:GetAttribute("State") ~= "Broken" and m:IsDescendantOf(workspace) then
			local g = m:FindFirstChild("Glass", true)
			if g then
				local rel = g.CFrame:PointToObjectSpace(r.Position)
				local half = g.Size / 2
				local cp = g.CFrame:PointToWorldSpace(Vector3.new(math.clamp(rel.X, -half.X, half.X), math.clamp(rel.Y, -half.Y, half.Y), math.clamp(rel.Z, -half.Z, half.Z)))
				local d = Vector3.new(cp.X - r.Position.X, 0, cp.Z - r.Position.Z).Magnitude
				if d <= range and math.abs(cp.Y - r.Position.Y) < 6 and (not bestD or d < bestD) then
					best, bestD = m, d
				end
			end
		end
	end
	return best, bestD
end

local function shownWithKey(key)
	for pr in pairs(shown) do
		if pr.Parent and pr.Enabled and pr.KeyboardKeyCode == key then
			return pr
		end
	end
	return nil
end

local function shownDoor()
	for pr in pairs(shown) do
		local inst = pr.Parent
		if inst and pr.Enabled and inst:GetAttribute("InteractType") == "Door" then
			return pr
		end
	end
	return nil
end

local function shake()
	local cam = workspace.CurrentCamera
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	task.spawn(function()
		for i = 1, 4 do
			hum.CameraOffset = Vector3.new(math.random(-10, 10) / 100, math.random(-10, 10) / 100, 0) * (5 - i)
			task.wait(0.03)
		end
		hum.CameraOffset = Vector3.zero
	end)
	return cam
end

local busy = false
local function strike()
	if busy or blocked() then
		return
	end
	-- sichtbare F-Interaktion (Fahrzeug einsteigen, Dealer ...) hat Vorrang
	if shownWithKey(Enum.KeyCode.F) then
		return
	end
	local reach = ctxRef.Config.Crime.Melee.Reach
	local target = nearestDestructible(reach + 0.5)
	if not target then
		local door = shownDoor()
		if door then
			door:InputHoldBegin()
			task.delay(0.05, function()
				door:InputHoldEnd()
			end)
			return
		end
	end
	busy = true
	task.spawn(function()
		local res = ctxRef.Request("Melee.Strike", { Target = target }, true)
		busy = false
		if res.ok and res.data and res.data.Hit then
			shake()
			if res.data.Broken then
				ctxRef.UI.toast("Scheibe zerbrochen!", "warning")
			end
		elseif not res.ok and res.msg then
			ctxRef.UI.toast(res.msg, "error")
		end
	end)
end

-- Hinweis ueber zerstoerbaren Objekten -------------------------------------------------------------------------
local function buildHint()
	local UI, T = ctxRef.UI, ctxRef.UI.Theme
	hint = Instance.new("BillboardGui")
	hint.Name = "MiamiStrikeHint"
	hint.Size = UDim2.fromOffset(150, 40)
	hint.StudsOffset = Vector3.new(0, 1.8, 0)
	hint.AlwaysOnTop = true
	hint.Enabled = false
	hint.Parent = player:WaitForChild("PlayerGui")
	local box = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.25, Parent = hint })
	UI.corner(box, 8)
	UI.stroke(box, T.Stroke, 1, 0.4)
	local key = UI.new("TextLabel", { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = T.Text, Font = T.FontBlack, TextSize = 13, TextColor3 = T.Bg, Text = "F", Parent = box })
	UI.corner(key, 5)
	UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(34, 4), Size = UDim2.new(1, -40, 0, 22), Font = T.FontBold, TextSize = 12, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = "Zuschlagen", Parent = box })
	local bg = UI.new("Frame", { Position = UDim2.new(0, 34, 1, -10), Size = UDim2.new(1, -42, 0, 4), BackgroundColor3 = T.Panel2, BorderSizePixel = 0, Parent = box })
	UI.corner(bg, 2)
	hintBar = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Danger, BorderSizePixel = 0, Parent = bg })
	UI.corner(hintBar, 2)
end

local function updateHint()
	if not hint then
		return
	end
	local m = (not blocked() and ctxRef.Entered and not ctxRef.OpenMenu) and nearestDestructible(ctxRef.Config.Crime.Melee.Reach + 2) or nil
	if m ~= hintTarget then
		hintTarget = m
		hint.Adornee = m and m:FindFirstChild("Glass", true) or nil
	end
	hint.Enabled = m ~= nil
	if m then
		local maxH = m:GetAttribute("MaxHealth") or 3
		hintBar.Size = UDim2.fromScale(math.clamp((m:GetAttribute("Health") or maxH) / maxH, 0, 1), 1)
	end
end

-- Ausdauer / Sprint -------------------------------------------------------------------------------------------
local function setSprint(on)
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not h then
		return
	end
	-- nur eigene Werte anfassen (Handschellen/Verletzung setzen andere Geschwindigkeiten serverseitig)
	if on and h.WalkSpeed == WALK then
		h.WalkSpeed = SPRINT
	elseif not on and h.WalkSpeed == SPRINT then
		h.WalkSpeed = WALK
	end
	sprinting = on
end

local function staminaStep(dt)
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local moving = h and h.MoveDirection.Magnitude > 0.1
	local wants = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and moving and not blocked() and ctxRef.Entered
	if wants and stamina > 0 then
		stamina = math.max(0, stamina - dt / 7)
		lastDrain = os.clock()
		if not sprinting then
			setSprint(true)
		end
	else
		if sprinting then
			setSprint(false)
		end
		if os.clock() - lastDrain > 1.2 then
			stamina = math.min(1, stamina + dt / 9)
		end
	end
	if stamina <= 0 and sprinting then
		setSprint(false)
	end
	local fill = ctxRef.Controllers.Hud.StaminaFill
	if fill then
		fill.Size = UDim2.fromScale(stamina, 1)
	end
end

function St.Stamina(_, data)
	stamina = math.clamp(stamina + ((type(data) == "table" and data.Refill) or 1), 0, 1)
	ctxRef.UI.toast("Ausdauer aufgefuellt", "success")
end

-- Snackautomat ----------------------------------------------------------------------------------------------------
function St.Vending(ctx, data)
	local UI, T, F = ctx.UI, ctx.UI.Theme, ctx.Format
	if vendWin then
		vendWin:Destroy()
	end
	vendWin = UI.screen("MiamiVending", 21)
	local _, content = UI.window(vendWin, "Snackautomat", UDim2.fromOffset(420, 420), function()
		vendWin:Destroy()
		vendWin = nil
	end)
	UI.list(content, 8)
	if not data or not data.Working then
		UI.label(content, "Ausser Betrieb - die Scheibe ist eingeschlagen.", 14, { TextColor3 = T.Danger, Font = T.FontBold })
		if data and data.ResetAt and data.ResetAt > 0 then
			UI.label(content, string.format("Reparatur in ca. %d Min.", math.max(1, math.ceil((data.ResetAt - os.time()) / 60))), 12, { TextColor3 = T.Muted })
		end
		return
	end
	local list = UI.scroll(content, { Size = UDim2.new(1, 0, 1, -8) })
	UI.list(list, 6)
	for _, it in ipairs(data.Items or {}) do
		local row = UI.new("Frame", { BackgroundColor3 = T.Panel2, BackgroundTransparency = 0.2, Size = UDim2.new(1, -6, 0, 52), Parent = list })
		UI.corner(row, 10)
		UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -170, 0, 20), Font = T.FontBold, TextSize = 14, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = it.Name .. "   " .. F.money(it.Price), Parent = row })
		UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -170, 0, 18), Font = T.Font, TextSize = 11, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = it.Desc or "", Parent = row })
		for i, m in ipairs({ { "Cash", "BAR" }, { "Bank", "KARTE" } }) do
			local b = UI.button(row, m[2], i == 1 and "primary" or "secondary", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8 - (2 - i) * 74, 0.5, 0), Size = UDim2.fromOffset(68, 30), TextSize = 11 })
			b.MouseButton1Click:Connect(function()
				ctx.Request("Vending.Buy", { ItemId = it.Id, Method = m[1] })
			end)
		end
	end
	if #(data.Items or {}) == 0 then
		UI.label(list, "Leer.", 13, { TextColor3 = T.Muted })
	end
end

-- PD-Waffenschrank --------------------------------------------------------------------------------------------
function St.Armory(ctx, list)
	local UI, T = ctx.UI, ctx.UI.Theme
	if armoryWin then
		armoryWin:Destroy()
	end
	armoryWin = UI.screen("MiamiArmory", 21)
	local _, content, close = UI.window(armoryWin, "Waffenschrank", UDim2.fromOffset(440, 400), function()
		armoryWin:Destroy()
		armoryWin = nil
	end)
	local function render(items)
		content:ClearAllChildren()
		UI.pad(content, 16)
		UI.list(content, 8)
		UI.label(content, "Dienstausruestung - wird bei Dienstende automatisch zurueckgenommen.", 12, { TextColor3 = T.Muted, AutomaticSize = Enum.AutomaticSize.Y })
		for _, it in ipairs(items or {}) do
			local row = UI.new("Frame", { BackgroundColor3 = T.Panel2, BackgroundTransparency = 0.2, Size = UDim2.new(1, 0, 0, 50), Parent = content })
			UI.corner(row, 10)
			UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -140, 0, 20), Font = T.FontBold, TextSize = 14, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, Text = it.Name, Parent = row })
			UI.new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -140, 0, 16), Font = T.Font, TextSize = 11, TextColor3 = it.Allowed and T.Muted or T.Warning, TextXAlignment = Enum.TextXAlignment.Left, Text = it.Allowed and ("ab " .. tostring(it.MinRankName)) or ("Erst ab " .. tostring(it.MinRankName)), Parent = row })
			local label = it.Owned and "AUSGEGEBEN" or (it.Allowed and "ENTNEHMEN" or "GESPERRT")
			local b = UI.button(row, label, (it.Allowed and not it.Owned) and "primary" or "secondary", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(116, 32), TextSize = 11 })
			if it.Allowed and not it.Owned then
				b.MouseButton1Click:Connect(function()
					local r = ctx.Request("Police.Armory", { ItemId = it.Id })
					if r.data then
						render(r.data)
					end
				end)
			end
		end
		local back = UI.button(content, "ALLES ZURUECKGEBEN", "danger", { Size = UDim2.new(1, 0, 0, 36) })
		back.MouseButton1Click:Connect(function()
			local r = ctx.Request("Police.ArmoryReturn", {})
			if r.ok then
				close()
			end
		end)
	end
	render(list)
end

function St.Start(ctx)
	ctxRef = ctx
	ProximityPromptService.PromptShown:Connect(function(pr)
		shown[pr] = true
	end)
	ProximityPromptService.PromptHidden:Connect(function(pr)
		shown[pr] = nil
	end)
	buildHint()
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= Enum.KeyCode.F then
			return
		end
		if not ctx.Entered or ctx.OpenMenu or UserInputService:GetFocusedTextBox() then
			return
		end
		strike()
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		staminaStep(dt)
		acc += dt
		if acc >= 0.2 then
			acc = 0
			updateHint()
		end
	end)
	player.CharacterAdded:Connect(function()
		stamina, sprinting = 1, false
	end)
end

return St
