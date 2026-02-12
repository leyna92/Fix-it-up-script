local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local vehiclesFolder = Workspace:WaitForChild("Vehicles")

-- ===== SETTINGS =====
local UI_NAME = "JunkyardHubUI"
local ESP_NAME = "JunkESP"
local TAG_NAME = "JunkChanceTag"

-- Tag height dynamic (farther -> higher) with cap
local DIST_MIN = 12
local DIST_MAX = 220
local BASE_OFFSET = 3.2
local MAX_OFFSET = 12

-- Teleport offset (spawn slightly above car)
local TP_OFFSET = Vector3.new(6, 3, 0)

-- Pulse refresh
local PULSE_INTERVAL = 3
local PULSE_OFF_TIME = 0.2

-- AutoTP
local AUTOTP_REFRESH = 0.8
local AUTOTP_COOLDOWN = 2.5

-- ===== Cleanup if rerun =====
local old = playerGui:FindFirstChild(UI_NAME)
if old then old:Destroy() end

-- ===== Helpers =====
local function fmtChance(chance)
	if type(chance) ~= "number" then return "?" end
	local s = string.format("%.2f", chance):gsub("0+$",""):gsub("%.$","")
	return s .. "%"
end

local function chanceTierColor(chance)
	if type(chance) ~= "number" then
		return Color3.fromRGB(160,160,160)
	end
	if chance >= 20 then
		return Color3.fromRGB(160,160,160) -- gris
	elseif chance >= 12 then
		return Color3.fromRGB(90, 255, 150) -- vert
	elseif chance >= 7 then
		return Color3.fromRGB(80, 170, 255) -- bleu
	elseif chance >= 3 then
		return Color3.fromRGB(180, 80, 255) -- violet
	elseif chance >= 1 then
		return Color3.fromRGB(255, 215, 0) -- jaune
	else
		return Color3.fromRGB(255, 90, 90) -- rouge
	end
end

local function computeOffset(dist)
	if dist <= DIST_MIN then return BASE_OFFSET end
	if dist >= DIST_MAX then return MAX_OFFSET end
	local t = (dist - DIST_MIN) / (DIST_MAX - DIST_MIN)
	return BASE_OFFSET + (MAX_OFFSET - BASE_OFFSET) * t
end

local function getCarCFrame(model: Instance)
	if model and model:IsA("Model") then
		local ok, cf = pcall(function()
			return model:GetPivot()
		end)
		if ok and typeof(cf) == "CFrame" then
			return cf
		end
	end
	return nil
end

local function teleportToModel(model: Instance)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local cf = getCarCFrame(model)
	if not cf then return end

	-- TP à côté (offset monde, simple)
	hrp.CFrame = CFrame.new(cf.Position + TP_OFFSET)
end

local function isJunkyardModel(model)
	return model
		and model:IsA("Model")
		and model:GetAttribute("Junkyard") == true
end

local function notify(title, text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title,
			Text = text,
			Duration = 3
		})
	end)
end

-- ===== UI (600x400) =====
local gui = Instance.new("ScreenGui")
gui.Name = UI_NAME
gui.ResetOnSpawn = false
gui.Parent = playerGui

local main = Instance.new("Frame")
main.Parent = gui
main.Size = UDim2.new(0, 600, 0, 400)
main.Position = UDim2.new(0.5, -300, 0.5, -200)
main.BackgroundColor3 = Color3.fromRGB(120,120,120)
main.BackgroundTransparency = 0.55
main.BorderSizePixel = 0
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 18)

local stroke = Instance.new("UIStroke", main)
stroke.Thickness = 1
stroke.Transparency = 0.55
stroke.Color = Color3.fromRGB(255,255,255)

local grad = Instance.new("UIGradient", main)
grad.Rotation = 90
grad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.00),
	NumberSequenceKeypoint.new(1, 0.18),
})

local header = Instance.new("Frame", main)
header.Size = UDim2.new(1,0,0,50)
header.BackgroundTransparency = 1

local title = Instance.new("TextLabel", header)
title.Position = UDim2.new(0,16,0,0)
title.Size = UDim2.new(1,-240,1,0)
title.BackgroundTransparency = 1
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "JUNKYARD"
title.TextColor3 = Color3.fromRGB(20,20,20)
title.Font = Enum.Font.GothamBold
title.TextSize = 18

local function makeHeaderBtn(text, xRight)
	local b = Instance.new("TextButton", header)
	b.Size = UDim2.new(0, 110, 0, 30)
	b.Position = UDim2.new(1, xRight, 0.5, -15)
	b.BackgroundColor3 = Color3.fromRGB(35,35,35)
	b.BackgroundTransparency = 0.20
	b.BorderSizePixel = 0
	b.TextColor3 = Color3.fromRGB(245,245,245)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 10)
	return b
end

local espBtn = makeHeaderBtn("ESP: OFF", -56 - 118 - 118)
local autoBtn = makeHeaderBtn("AutoTP: OFF", -56 - 118)

local closeBtn = Instance.new("TextButton", header)
closeBtn.Size = UDim2.new(0,44,0,30)
closeBtn.Position = UDim2.new(1,-56,0.5,-15)
closeBtn.BackgroundColor3 = Color3.fromRGB(40,40,40)
closeBtn.BackgroundTransparency = 0.15
closeBtn.BorderSizePixel = 0
closeBtn.Text = "✕"
closeBtn.TextColor3 = Color3.fromRGB(255,230,230)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 16
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 10)

-- Dropdown AutoTP
local dropdown = Instance.new("Frame", header)
dropdown.Visible = false
dropdown.ZIndex = 50
dropdown.Size = UDim2.new(0, 140, 0, 110)
dropdown.Position = UDim2.new(1, -56 - 118, 0, 46)
dropdown.BackgroundColor3 = Color3.fromRGB(30,30,30)
dropdown.BackgroundTransparency = 0.05
dropdown.BorderSizePixel = 0
Instance.new("UICorner", dropdown).CornerRadius = UDim.new(0, 12)
local ddStroke = Instance.new("UIStroke", dropdown)
ddStroke.Thickness = 1
ddStroke.Transparency = 0.6
ddStroke.Color = Color3.fromRGB(255,255,255)

local ddLayout = Instance.new("UIListLayout", dropdown)
ddLayout.Padding = UDim.new(0, 6)
ddLayout.SortOrder = Enum.SortOrder.LayoutOrder
ddLayout.VerticalAlignment = Enum.VerticalAlignment.Center
ddLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

local function makeDDOption(text)
	local o = Instance.new("TextButton", dropdown)
	o.Size = UDim2.new(1, -14, 0, 30)
	o.BackgroundColor3 = Color3.fromRGB(45,45,45)
	o.BackgroundTransparency = 0.05
	o.BorderSizePixel = 0
	o.Text = text
	o.TextColor3 = Color3.fromRGB(245,245,245)
	o.Font = Enum.Font.GothamBold
	o.TextSize = 13
	o.ZIndex = 51
	Instance.new("UICorner", o).CornerRadius = UDim.new(0, 10)
	return o
end

local optOff = makeDDOption("OFF")
local opt1 = makeDDOption("< 1%")
local opt2 = makeDDOption("< 2%")

local body = Instance.new("Frame", main)
body.Position = UDim2.new(0, 16, 0, 58)
body.Size = UDim2.new(1, -32, 1, -74)
body.BackgroundColor3 = Color3.fromRGB(30,30,30)
body.BackgroundTransparency = 0.15
body.BorderSizePixel = 0
Instance.new("UICorner", body).CornerRadius = UDim.new(0, 14)
local bodyStroke = Instance.new("UIStroke", body)
bodyStroke.Thickness = 1
bodyStroke.Transparency = 0.7
bodyStroke.Color = Color3.fromRGB(255,255,255)

local list = Instance.new("ScrollingFrame", body)
list.Position = UDim2.new(0, 14, 0, 14)
list.Size = UDim2.new(1, -28, 1, -28)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.CanvasSize = UDim2.new(0,0,0,0)

local layout = Instance.new("UIListLayout", list)
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder

-- Drag main
do
	local dragging = false
	local dragStart, startPos
	local moveConn
	header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = main.Position
			if moveConn then moveConn:Disconnect() end
			moveConn = UserInputService.InputChanged:Connect(function(i)
				if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
					local delta = i.Position - dragStart
					main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
				end
			end)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			if moveConn then moveConn:Disconnect(); moveConn = nil end
		end
	end)
end

-- ===== Core state =====
local stopped = false
local espEnabled = false
local autoThreshold = nil -- nil/off, 1 or 2

local modelConns = {} -- [Model] = {connections}
local tags = {}       -- [Model] = BillboardGui
local rows = {}       -- [Model] row data

-- ===== ESP/Tag =====
local function ensureESP(model)
	local h = model:FindFirstChild(ESP_NAME)
	if not h then
		h = Instance.new("Highlight")
		h.Name = ESP_NAME
		h.FillTransparency = 0.35
		h.OutlineTransparency = 0
		h.OutlineColor = Color3.fromRGB(255,255,255)
		h.Parent = model
	end
	return h
end

local function ensureTag(model)
	local tag = model:FindFirstChild(TAG_NAME)
	if not tag then
		tag = Instance.new("BillboardGui")
		tag.Name = TAG_NAME
		tag.Size = UDim2.new(0, 120, 0, 36)
		tag.AlwaysOnTop = true
		tag.MaxDistance = 2000
		tag.LightInfluence = 0

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Label"
		lbl.Parent = tag
		lbl.Size = UDim2.new(1,0,1,0)
		lbl.BackgroundTransparency = 1
		lbl.TextColor3 = Color3.fromRGB(255,255,255)
		lbl.TextStrokeTransparency = 0
		lbl.Font = Enum.Font.GothamBold
		lbl.TextScaled = true

		tag.Parent = model
	end

	local adornee = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if adornee then tag.Adornee = adornee end

	tags[model] = tag
	return tag
end

local function removeESPAndTag(model)
	local h = model:FindFirstChild(ESP_NAME)
	if h then h:Destroy() end
	local t = model:FindFirstChild(TAG_NAME)
	if t then t:Destroy() end
	tags[model] = nil
end

local function applyESPAndTag(model)
	if stopped then return end

	if not isJunkyardModel(model) then
		removeESPAndTag(model)
		return
	end
	if not espEnabled then
		removeESPAndTag(model)
		return
	end

	local chance = model:GetAttribute("SpawnChance")
	local color = chanceTierColor(chance)

	local h = ensureESP(model)
	h.Enabled = true
	h.FillColor = color

	local tag = ensureTag(model)
	tag.Enabled = true
	local lbl = tag:FindFirstChild("Label")
	if lbl then
		lbl.Text = fmtChance(chance)
	end
end

-- ===== UI rows =====
local function clearList()
	for _, child in ipairs(list:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end
	rows = {}
end

local function setRowHover(rowFrame, on)
	rowFrame.BackgroundTransparency = on and 0.02 or 0.10
end

local function makeRow(model, chance)
	local row = Instance.new("Frame")
	row.Parent = list
	row.Size = UDim2.new(1, 0, 0, 44)
	row.BackgroundColor3 = Color3.fromRGB(38,38,38)
	row.BackgroundTransparency = 0.10
	row.BorderSizePixel = 0
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 12)

	local btn = Instance.new("TextButton")
	btn.Parent = row
	btn.Size = UDim2.new(1,0,1,0)
	btn.BackgroundTransparency = 1
	btn.BorderSizePixel = 0
	btn.Text = ""

	local txt = Instance.new("TextLabel")
	txt.Parent = row
	txt.Position = UDim2.new(0, 12, 0, 0)
	txt.Size = UDim2.new(0, 90, 1, 0)
	txt.BackgroundTransparency = 1
	txt.TextXAlignment = Enum.TextXAlignment.Left
	txt.Text = fmtChance(chance)
	txt.TextColor3 = Color3.fromRGB(245,245,245)
	txt.Font = Enum.Font.GothamBold
	txt.TextSize = 14

	local barBg = Instance.new("Frame")
	barBg.Parent = row
	barBg.Position = UDim2.new(0, 108, 0.5, -6)
	barBg.Size = UDim2.new(1, -120, 0, 12)
	barBg.BackgroundColor3 = Color3.fromRGB(25,25,25)
	barBg.BackgroundTransparency = 0.15
	barBg.BorderSizePixel = 0
	Instance.new("UICorner", barBg).CornerRadius = UDim.new(1,0)

	local fill = Instance.new("Frame")
	fill.Parent = barBg
	fill.BackgroundColor3 = chanceTierColor(chance)
	fill.BorderSizePixel = 0
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1,0)

	local pct = (type(chance) == "number") and math.clamp(chance / 50, 0, 1) or 0
	fill.Size = UDim2.new(pct, 0, 1, 0)

	btn.MouseButton1Click:Connect(function()
		if stopped then return end
		if model and model.Parent then teleportToModel(model) end
	end)

	btn.MouseEnter:Connect(function() setRowHover(row, true) end)
	btn.MouseLeave:Connect(function() setRowHover(row, false) end)

	rows[model] = { row = row, txt = txt, fill = fill }
end

local function rebuildList()
	clearList()

	local arr = {}
	for _, m in ipairs(vehiclesFolder:GetChildren()) do
		if isJunkyardModel(m) then
			table.insert(arr, {model = m, chance = m:GetAttribute("SpawnChance")})
		end
	end

	table.sort(arr, function(a,b)
		local ca = (type(a.chance) == "number") and a.chance or 1e9
		local cb = (type(b.chance) == "number") and b.chance or 1e9
		return ca < cb
	end)

	if #arr == 0 then
		local empty = Instance.new("Frame", list)
		empty.Size = UDim2.new(1,0,0,40)
		empty.BackgroundTransparency = 1
		local lbl = Instance.new("TextLabel", empty)
		lbl.Size = UDim2.new(1,0,1,0)
		lbl.BackgroundTransparency = 1
		lbl.Text = "Aucune voiture Junkyard détectée."
		lbl.TextColor3 = Color3.fromRGB(230,230,230)
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 14
	else
		for _, item in ipairs(arr) do
			makeRow(item.model, item.chance)
		end
	end

	task.defer(function()
		list.CanvasSize = UDim2.new(0,0,0,layout.AbsoluteContentSize.Y + 10)
	end)
end

-- ===== Model hook =====
local function hookModel(model)
	if modelConns[model] then return end
	modelConns[model] = {}

	table.insert(modelConns[model], model.AttributeChanged:Connect(function(attr)
		if attr == "Junkyard" or attr == "SpawnChance" then
			applyESPAndTag(model)
			rebuildList()
		end
	end))

	table.insert(modelConns[model], model.DescendantAdded:Connect(function(desc)
		if desc:IsA("BasePart") then
			applyESPAndTag(model)
		end
	end))

	applyESPAndTag(model)
end

local function unhookModel(model)
	local arr = modelConns[model]
	if arr then
		for _, c in ipairs(arr) do pcall(function() c:Disconnect() end) end
	end
	modelConns[model] = nil
	tags[model] = nil
	rows[model] = nil
end

-- init
for _, m in ipairs(vehiclesFolder:GetChildren()) do
	if m:IsA("Model") then hookModel(m) end
end
rebuildList()

local addedConn = vehiclesFolder.ChildAdded:Connect(function(child)
	if child:IsA("Model") then
		hookModel(child)
		rebuildList()
	end
end)

local removedConn = vehiclesFolder.ChildRemoved:Connect(function(child)
	if child:IsA("Model") then
		removeESPAndTag(child)
		unhookModel(child)
		rebuildList()
	end
end)

-- Tag height
local renderConn = RunService.RenderStepped:Connect(function()
	if stopped or not espEnabled then return end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	for _, tag in pairs(tags) do
		if tag and tag.Parent and tag.Adornee then
			local dist = (hrp.Position - tag.Adornee.Position).Magnitude
			tag.StudsOffset = Vector3.new(0, computeOffset(dist), 0)
		end
	end
end)

-- ===== ESP toggle =====
local function updateEspBtn()
	espBtn.Text = espEnabled and "ESP: ON" or "ESP: OFF"
	espBtn.BackgroundTransparency = espEnabled and 0.05 or 0.20
end

local function setEsp(state)
	espEnabled = state
	updateEspBtn()
	for _, m in ipairs(vehiclesFolder:GetChildren()) do
		if m:IsA("Model") then applyESPAndTag(m) end
	end
end

espBtn.MouseButton1Click:Connect(function()
	setEsp(not espEnabled)
end)

-- Force refresh (no blink): re-apply ESP+Tag to every detected junkyard vehicle
task.spawn(function()
	while not stopped do
		if espEnabled then
			for _, m in ipairs(vehiclesFolder:GetChildren()) do
				if isJunkyardModel(m) then
					applyESPAndTag(m) -- recreate if missing + force Enabled=true + update text/color
				end
			end
		end
		task.wait(1) -- ajuste: 0.5 = plus agressif, 1 = stable sans lag
	end
end)


-- ===== AutoTP =====
local lastTp = 0

local function updateAutoBtn()
	local txt = "AutoTP: OFF"
	if autoThreshold == 1 then txt = "AutoTP: <1%" end
	if autoThreshold == 2 then txt = "AutoTP: <2%" end
	autoBtn.Text = txt
end

local function setAutoThreshold(v)
	autoThreshold = v
	updateAutoBtn()
end

local function findBestAutoTarget(threshold)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end

	local best, bestDist = nil, math.huge
	for _, m in ipairs(vehiclesFolder:GetChildren()) do
		if isJunkyardModel(m) then
			local c = m:GetAttribute("SpawnChance")
			if type(c) == "number" and c <= threshold then
				local cf = getCarCFrame(m)
				if cf then
					local d = (hrp.Position - cf.Position).Magnitude
					if d < bestDist then
						bestDist = d
						best = m
					end
				end
			end
		end
	end
	return best
end

task.spawn(function()
	while not stopped do
		if autoThreshold and (os.clock() - lastTp) >= AUTOTP_COOLDOWN then
			local target = findBestAutoTarget(autoThreshold)
			if target then
				lastTp = os.clock()
				teleportToModel(target)
			end
		end
		task.wait(AUTOTP_REFRESH)
	end
end)

-- Dropdown interactions
local function toggleDropdown()
	dropdown.Visible = not dropdown.Visible
end
autoBtn.MouseButton1Click:Connect(toggleDropdown)

optOff.MouseButton1Click:Connect(function()
	setAutoThreshold(nil)
	dropdown.Visible = false
end)
opt1.MouseButton1Click:Connect(function()
	setAutoThreshold(1)
	dropdown.Visible = false
end)
opt2.MouseButton1Click:Connect(function()
	setAutoThreshold(2)
	dropdown.Visible = false
end)

-- Click outside dropdown to close
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 and dropdown.Visible then
		local mousePos = UserInputService:GetMouseLocation()
		local function inGui(guiObj)
			local absPos = guiObj.AbsolutePosition
			local absSize = guiObj.AbsoluteSize
			return mousePos.X >= absPos.X and mousePos.X <= absPos.X + absSize.X
				and mousePos.Y >= absPos.Y and mousePos.Y <= absPos.Y + absSize.Y
		end
		if not inGui(dropdown) and not inGui(autoBtn) then
			dropdown.Visible = false
		end
	end
end)

-- Close = deload everything
closeBtn.MouseButton1Click:Connect(function()
	stopped = true

	pcall(function() addedConn:Disconnect() end)
	pcall(function() removedConn:Disconnect() end)
	pcall(function() renderConn:Disconnect() end)

	for _, m in ipairs(vehiclesFolder:GetChildren()) do
		if m:IsA("Model") then
			removeESPAndTag(m)
			unhookModel(m)
		end
	end

	gui:Destroy()
end)

-- Start states
setEsp(true)
setAutoThreshold(nil)

-- Keybind K minimize
local minimized = false
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.G then
		minimized = not minimized
		if minimized then
			main.Visible = false
			notify("close", "Discord --> leyna92")
		else
			main.Visible = true
			notify("open", "Discord --> leyna92")
		end
	end
end)
