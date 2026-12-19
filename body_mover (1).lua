-- Редактор частей тела: R6, R15 (Motor6D и AnimationConstraint). Видно только тебе.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Http = game:GetService("HttpService")
local player = Players.LocalPlayer
local FILE = "body_mover.json"

local reps = {} -- замены частей из бандлов: группа -> id аутфита
local extras, extrasN = {}, 0 -- созданные части: {n=имя, p=родитель, src=что клонируем, l=название}
local offsets, poses = {}, {} -- offsets: сустав -> CFrame (сдвиг + поворот)
local function pack(t)
	local r = {}
	for n, cf in pairs(t) do r[n] = {cf:GetComponents()} end
	return r
end
local function unpackPose(t)
	local r = {}
	for n, v in pairs(t) do r[n] = CFrame.new(table.unpack(v)) end
	return r
end
pcall(function()
	if isfile and isfile(FILE) then
		local d = Http:JSONDecode(readfile(FILE))
		offsets, poses = unpackPose(d.current or d), d.poses or {}
		extras = d.extras or {}
		reps = d.reps or {}
		for _, e in ipairs(extras) do extrasN = math.max(extrasN, tonumber(e.n:sub(2)) or 0) end
	end
end)
local function store()
	pcall(function() writefile(FILE, Http:JSONEncode({current = pack(offsets), poses = poses, extras = extras, reps = reps})) end)
end

-- возвращает: что менять, свойство, опорная часть, двигаемая часть
local function findJoint(name)
	local char = player.Character
	if not char then return end
	local motor
	for _, d in ipairs(char:GetDescendants()) do
		if d.Name == name then
			if d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
				return d.Attachment0, "CFrame", d.Attachment0.Parent, d.Attachment1.Parent, d.Attachment1, "CFrame"
			elseif d:IsA("Motor6D") and d.Part0 and d.Part1 then
				motor = d
			end
		end
	end
	if motor then return motor, "C0", motor.Part0, motor.Part1, motor, "C1" end
end

local function apply(name)
	if name:sub(1, 2) == "T:" then -- сдвиг центра части, чтобы она росла в одну сторону
		local _, _, _, _, o1, p1 = findJoint(name:sub(3))
		if o1 then
			local o = o1:GetAttribute("OrigC1")
			if not o then o = o1[p1] o1:SetAttribute("OrigC1", o) end
			o1[p1] = CFrame.new(o.Position - offsets[name].Position) * o.Rotation
		end
		return
	end
	if name:sub(1, 2) == "S:" then -- растяжение: множитель размера = 1 + сдвиг
		local _, _, _, part = findJoint(name:sub(3))
		if part then
			local o = part:GetAttribute("OrigSize")
			if not o then o = part.Size part:SetAttribute("OrigSize", o) end
			part.Size = o * (Vector3.one + offsets[name].Position)
		end
		return
	end
	local obj, prop = findJoint(name)
	if not obj then return end
	local orig = obj:GetAttribute("OrigC0")
	if not orig then
		orig = obj[prop]
		obj:SetAttribute("OrigC0", orig)
	end
	local off = offsets[name] or CFrame.identity
	obj[prop] = CFrame.new(orig.Position + off.Position) * off.Rotation * orig.Rotation
end

local function applyAll()
	for n in pairs(offsets) do apply(n) end
end

local parent = (gethui and gethui()) or player:WaitForChild("PlayerGui")
local old = parent:FindFirstChild("BodyMover")
if old then old:Destroy() end

local function new(class, props, to)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = to
	return o
end
local function round(o, r) new("UICorner", {CornerRadius = UDim.new(0, r)}, o) end

local gui = new("ScreenGui", {Name = "BodyMover", ResetOnSpawn = false}, parent)
local main = new("Frame", {Size = UDim2.fromOffset(340, 405), AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -60, 0, 5), BackgroundTransparency = 1}, gui)
local uiScale = new("UIScale", {}, main)
local function fit() -- меню всегда влезает по высоте экрана
	local h = gui.AbsoluteSize.Y
	if h > 0 then uiScale.Scale = math.min(1, (h - 10) / 405) end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()

local function button(text, x, y, w, h, color, to)
	local b = new("TextButton", {Text = text, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 14}, to or main)
	round(b, 8)
	return b
end

local DARK = Color3.fromRGB(35, 35, 40)
local HINT = "Выберите часть тела,\nчтобы начать позировать!"
local info = new("TextLabel", {Position = UDim2.fromOffset(20, 4), Size = UDim2.fromOffset(300, 40),
	BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.3,
	Font = Enum.Font.GothamBold, TextSize = 14}, main)
local rotBtn = button("Крутить", 134, 284, 72, 44, DARK)
local moveBtn = button("Двигать", 56, 284, 72, 44, DARK)
local sizeBtn = button("Тянуть", 212, 284, 72, 44, DARK)
local stepBtn = button("", 110, 334, 120, 28, DARK)
local reset = button("Сбросить", 56, 368, 106, 32, Color3.fromRGB(235, 80, 80))
local save = button("Применить", 178, 368, 106, 32, Color3.fromRGB(50, 190, 100))
local open = button("Тело", 10, 4, 80, 36, DARK, gui)
local posesBtn = button("Сохраненные\nпозы", 10, 44, 96, 40, DARK, gui)
local list = new("ScrollingFrame", {Position = UDim2.fromOffset(115, 68), Size = UDim2.fromOffset(140, 150), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false}, gui)

local BLUE = Color3.fromRGB(20, 120, 210)
local handles = new("Handles", {Style = Enum.HandlesStyle.Movement, Color3 = BLUE, Visible = false}, gui)
local arcs = new("ArcHandles", {Color3 = BLUE, Visible = false}, gui)
local sizeH = new("Handles", {Style = Enum.HandlesStyle.Resize, Color3 = Color3.fromRGB(240, 140, 30), Visible = false}, gui)
local selected, selName, outline, startT, startS, start, basis, partCF, target
local buttons = {}
local mode, stepIndex = "move", 1
local MOVE, ROT = {0.001, 0.01, 0.1, 0.5}, {1, 5, 15, 45}

local function refresh()
	stepBtn.Text = mode == "rot" and (ROT[stepIndex] .. "°") or (MOVE[stepIndex] .. " studs")
	info.Text = selected and selName or HINT
end

local function show()
	handles.Adornee, arcs.Adornee, sizeH.Adornee = target, target, target
	handles.Visible, arcs.Visible = selected ~= nil and mode == "move", selected ~= nil and mode == "rot"
	sizeH.Visible = selected ~= nil and mode == "size"
	refresh()
end

local camType -- не nil, пока камера заблокирована
local frozen -- корень персонажа, пока он заморожен
local function unlockCamera()
	if frozen then
		frozen.Anchored = false
		frozen = nil
	end
	if camType then
		workspace.CurrentCamera.CameraType = camType
		camType = nil
	end
end

local function deselect()
	unlockCamera()
	unlockCamera()
	selected, target = nil, nil
	show()
	if outline then outline.Color, outline.Parent.ZIndex = Color3.fromRGB(30, 42, 53), 1 end
end

local function grab()
	local _, _, base = findJoint(selected)
	if not base then return end
	start = offsets[selected] or CFrame.identity
	startS = offsets["S:" .. selected] or CFrame.identity
	startT = offsets["T:" .. selected] or CFrame.identity
	basis, partCF = base.CFrame, target.CFrame
	if not camType then
		camType = workspace.CurrentCamera.CameraType
		workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and not root.Anchored then
		root.Anchored = true
		frozen = root
	end
end
local function toBase(v) return basis:VectorToObjectSpace(partCF:VectorToWorldSpace(v)) end
local function snap(v, step) return math.floor(v / step + 0.5) * step end

handles.MouseButton1Down:Connect(grab)
sizeH.MouseButton1Down:Connect(grab)
sizeH.MouseDrag:Connect(function(face, distance)
	if not (selected and start) then return end
	local o = target:GetAttribute("OrigSize") or target.Size
	local n = Vector3.FromNormalId(face)
	local a = Vector3.new(math.abs(n.X), math.abs(n.Y), math.abs(n.Z))
	local p = startS.Position + a * (snap(distance, MOVE[stepIndex]) / a:Dot(o))
	p = Vector3.new(math.max(-0.9, p.X), math.max(-0.9, p.Y), math.max(-0.9, p.Z))
	local real = (p - startS.Position):Dot(a) * a:Dot(o) -- реальный рост с учётом минимума
	offsets["S:" .. selected] = CFrame.new(p)
	offsets["T:" .. selected] = CFrame.new(startT.Position + n * real / 2)
	apply("S:" .. selected)
	apply("T:" .. selected)
end)
arcs.MouseButton1Down:Connect(grab)
handles.MouseDrag:Connect(function(face, distance)
	if not (selected and start) then return end
	local p = start.Position + toBase(Vector3.FromNormalId(face)) * snap(distance, MOVE[stepIndex])
	offsets[selected] = CFrame.new(p) * start.Rotation
	apply(selected)
end)
arcs.MouseDrag:Connect(function(axis, angle)
	if not (selected and start) then return end
	local a = math.rad(snap(math.deg(angle), ROT[stepIndex]))
	offsets[selected] = CFrame.new(start.Position) * CFrame.fromAxisAngle(toBase(Vector3.FromAxis(axis)), a) * start.Rotation
	apply(selected)
end)

local releaseConn = UIS.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		unlockCamera()
	end
end)

local SKIN, SHIRT, PANTS = Color3.fromRGB(245, 205, 48), Color3.fromRGB(13, 105, 172), Color3.fromRGB(164, 189, 71)
local LINE = Color3.fromRGB(30, 42, 53)
-- координаты в пикселях с образцов: {сустав, название, x1, y1, x2, y2, цвет}
local RIGS = {
	R6 = {cx = 251, top = 18,
		{"Neck", "Голова", 206, 20, 296, 105, SKIN},
		{"RootJoint", "Торс", 164, 105, 338, 279, SHIRT},
		{"Right Shoulder", "Правая рука", 80, 105, 164, 279, SKIN},
		{"Left Shoulder", "Левая рука", 338, 105, 423, 279, SKIN},
		{"Right Hip", "Правая нога", 164, 279, 254, 448, PANTS},
		{"Left Hip", "Левая нога", 254, 279, 338, 448, PANTS},
	},
	R15 = {cx = 262, top = 16,
		{"Neck", "Голова", 217, 16, 307, 101, SKIN},
		{"Waist", "Верх торса", 175, 101, 349, 233, SHIRT},
		{"Root", "Низ торса", 175, 233, 349, 275, SHIRT},
	},
}
for _, side in ipairs({{"Right", "Прав.", 91, 175, 265}, {"Left", "Лев.", 349, 265, 349}}) do
	local en, ru, ax, ax2, lx2 = side[1], side[2], side[3], side[3] == 91 and 175 or 434, side[5]
	local lx = side[4]
	for _, p in ipairs({
		{"Shoulder", "плечо", ax, 101, ax2, 212, SKIN},
		{"Elbow", "предплечье", ax, 212, ax2, 254, SKIN},
		{"Wrist", "кисть", ax, 254, ax2, 275, SKIN},
		{"Hip", "бедро", lx, 275, lx2, 380, PANTS},
		{"Knee", "голень", lx, 380, lx2, 423, PANTS},
		{"Ankle", "стопа", lx, 423, lx2, 444, PANTS},
	}) do
		table.insert(RIGS.R15, {en .. p[1], ru .. " " .. p[2], p[3], p[4], p[5], p[6], p[7]})
	end
end

local K = 0.52 -- масштаб образца
local function sel(name, label, st, b)
	local same = selected == name
	deselect()
	if same then return end -- повторное нажатие убирает стрелки
	local _, _, _, part = findJoint(name)
	if not part then info.Text = label .. ": сустав не найден" return end
	selected, selName, target = name, label, part
	if st then outline, st.Color, b.ZIndex = st, Color3.new(1, 1, 1), 3 end
	show()
end

local function build(char)
	local rig = char:WaitForChild("Humanoid").RigType == Enum.HumanoidRigType.R6 and "R6" or "R15"
	for _, b in ipairs(buttons) do b:Destroy() end
	buttons, outline = {}, nil
	deselect()
	local data = RIGS[rig]
	for _, p in ipairs(data) do
		local name, label, x1, y1, x2, y2, color = table.unpack(p)
		local b = new("TextButton", {Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = color,
			Position = UDim2.fromOffset(170 + (x1 - data.cx) * K + 1.5, 50 + (y1 - data.top) * K + 1.5),
			Size = UDim2.fromOffset((x2 - x1) * K - 3, (y2 - y1) * K - 3)}, main)
		local st = new("UIStroke", {ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = LINE, Thickness = 3,
			LineJoinMode = Enum.LineJoinMode.Miter}, b)
		if name == "Neck" then -- лицо
			st.LineJoinMode = Enum.LineJoinMode.Round
			round(b, 11)
			local function at(px, py) return Vector2.new(px * K - 1.5, py * K - 1.5) end
			local function dash(a, c, thick) -- отрезок с круглыми концами
				local d, m = c - a, (a + c) / 2
				round(new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(m.X, m.Y),
					Size = UDim2.fromOffset(d.Magnitude + thick, thick), Rotation = math.deg(math.atan2(d.Y, d.X)),
					BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0}, b), 4)
			end
			dash(at(37, 26), at(37, 31), 4) -- глаза
			dash(at(53, 26), at(53, 31), 4)
			local prev -- плавная улыбка дугой
			for n = 0, 10 do
				local t = n / 10
				local point = at(31 + 28 * t, 57 + 52 * t * (1 - t))
				if prev then dash(prev, point, 3) end
				prev = point
			end
		end
		table.insert(buttons, b)
		b.Activated:Connect(function() sel(name, label, st, b) end)
	end
end

-- анимации выключены, пока меню открыто
local animConn
local function setAnimations(on)
	local char = player.Character
	if not char then return end
	if animConn then animConn:Disconnect() animConn = nil end
	local script = char:FindFirstChild("Animate")
	if script then script.Disabled = not on end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if on or not animator then return end
	for _, t in ipairs(animator:GetPlayingAnimationTracks()) do t:Stop(0) end
	animConn = animator.AnimationPlayed:Connect(function(t) t:Stop(0) end)
	task.delay(0.15, function()
		if not main.Visible then return end
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then d.Transform = CFrame.identity end
		end
	end)
end

local tools, elist
local function setOpen(v)
	deselect()
	main.Visible, posesBtn.Visible, list.Visible = v, v, false
	if tools then tools.Visible, elist.Visible = v, false end
	setAnimations(not v)
end

local function drawPoses()
	list:ClearAllChildren()
	local add = button("+ Новая поза", 0, 0, 130, 32, Color3.fromRGB(50, 150, 90), list)
	add.Activated:Connect(function()
		if #poses >= 5 then table.remove(poses, 1) end
		table.insert(poses, pack(offsets))
		store()
		drawPoses()
	end)
	for i, pose in ipairs(poses) do
		button("Поза " .. i, 0, i * 36, 130, 32, DARK, list).Activated:Connect(function()
			local old = offsets
			offsets = unpackPose(pose)
			for n in pairs(old) do apply(n) end
			applyAll()
			store()
		end)
	end
end

open.Activated:Connect(function() setOpen(not main.Visible) end)
posesBtn.Activated:Connect(function() drawPoses() list.Visible = not list.Visible end)
rotBtn.Activated:Connect(function() mode = "rot" show() end)
sizeBtn.Activated:Connect(function() mode = "size" show() end)
moveBtn.Activated:Connect(function() mode = "move" show() end)
stepBtn.Activated:Connect(function() stepIndex = stepIndex % 4 + 1 refresh() end)
save.Activated:Connect(function() store() setOpen(false) end)
reset.Activated:Connect(function()
	for n in pairs(offsets) do offsets[n] = CFrame.identity end
	applyAll()
end)

-- создание и клонирование частей
local function spawnExtra(e)
	local char = player.Character
	local base = char and (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
	local parentPart = e.p and select(4, findJoint(e.p)) or base
	if not parentPart then return false end
	local part
	if e.src then
		local src = select(4, findJoint(e.src))
		if not src then return false end
		part = src:Clone()
		for _, d in ipairs(part:GetDescendants()) do -- убираем суставы и скрипты копии
			if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("Attachment") or d:IsA("LuaSourceContainer") then d:Destroy() end
		end
		part:SetAttribute("OrigSize", nil)
	else
		part = new("Part", {Size = Vector3.one * 1.5, Color = parentPart.Color, Material = parentPart.Material,
			CanCollide = parentPart.CanCollide, CanTouch = true, CanQuery = true,
			Massless = parentPart.Massless, CustomPhysicalProperties = parentPart.CustomPhysicalProperties})
	end
	e.z = e.z or {part.Size.X, part.Size.Y, part.Size.Z}
	part.Size = Vector3.new(table.unpack(e.z))
	part.Name, part.Anchored = e.n, false
	part:SetAttribute("BMExtra", true)
	part.Parent = char
	new("Motor6D", {Name = e.n, Part0 = parentPart, Part1 = part,
		C0 = CFrame.new(parentPart.Size.X / 2 + part.Size.X / 2 + 0.2, 0, 0)}, part)
	return true
end

local function buildExtras()
	for _, c in ipairs(player.Character:GetChildren()) do
		if c:GetAttribute("BMExtra") then c:Destroy() end
	end
	for i = #extras, 1, -1 do
		if not spawnExtra(extras[i]) then table.remove(extras, i) end
	end
end

tools = new("Frame", {Position = UDim2.fromOffset(100, 4), Size = UDim2.fromOffset(144, 59), BackgroundTransparency = 1}, gui)
elist = new("ScrollingFrame", {Position = UDim2.fromOffset(115, 68), Size = UDim2.fromOffset(150, 150), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false}, gui)
local addB = button("+ Часть", 0, 0, 70, 28, DARK, tools)
local cloneB = button("Клон", 74, 0, 70, 28, DARK, tools)
local delB = button("Удалить", 0, 31, 70, 28, Color3.fromRGB(150, 50, 50), tools)
local listB = button("Мои части", 74, 31, 70, 28, DARK, tools)
for _, b in ipairs(tools:GetChildren()) do b.TextSize = 12 end

local function drawExtras()
	elist:ClearAllChildren()
	for i, e in ipairs(extras) do
		button(e.l, 0, (i - 1) * 34, 150, 30, DARK, elist).Activated:Connect(function()
			sel(e.n, e.l)
			elist.Visible = false
		end)
	end
end

local function make(clone)
	if clone and not selected then info.Text = "Сначала выбери часть" return end
	if #extras >= 8 then info.Text = "Максимум 8 частей" return end
	extrasN += 1
	local e = {n = "E" .. extrasN, p = selected, src = clone and selected or nil}
	e.l = (clone and "Клон " or "Часть ") .. extrasN
	table.insert(extras, e)
	if not spawnExtra(e) then table.remove(extras) return end
	sel(e.n, e.l)
	drawExtras()
end

local function delExtra(name)
	local kids = {}
	for _, e in ipairs(extras) do if e.p == name then table.insert(kids, e.n) end end
	for _, k in ipairs(kids) do delExtra(k) end
	local part = select(4, findJoint(name))
	if part then part:Destroy() end
	for i, e in ipairs(extras) do if e.n == name then table.remove(extras, i) break end end
	for _, k in ipairs({name, "S:" .. name, "T:" .. name}) do offsets[k] = nil end
end

addB.Activated:Connect(function() make(false) end)
cloneB.Activated:Connect(function() make(true) end)
delB.Activated:Connect(function()
	for _, e in ipairs(extras) do
		if e.n == selected then
			local n = selected
			deselect()
			delExtra(n)
			drawExtras()
			return
		end
	end
	info.Text = "Выбери созданную часть"
end)
listB.Activated:Connect(function() drawExtras() list.Visible = false elist.Visible = not elist.Visible end)
posesBtn.Activated:Connect(function() elist.Visible = false end)

-- каталог бандлов
local AES, AS = game:GetService("AvatarEditorService"), game:GetService("AssetService")
local GROUPS = {{"Head", "Голова"}, {"Torso", "Торс"}, {"LeftArm", "Левая рука"}, {"RightArm", "Правая рука"},
	{"LeftLeg", "Левая нога"}, {"RightLeg", "Правая нога"}}
local PARTS = {
	R15 = {Head = {"Head"}, Torso = {"UpperTorso", "LowerTorso"}, LeftArm = {"LeftUpperArm", "LeftLowerArm", "LeftHand"},
		RightArm = {"RightUpperArm", "RightLowerArm", "RightHand"}, LeftLeg = {"LeftUpperLeg", "LeftLowerLeg", "LeftFoot"},
		RightLeg = {"RightUpperLeg", "RightLowerLeg", "RightFoot"}},
	R6 = {Head = {"Head"}, Torso = {"Torso"}, LeftArm = {"Left Arm"}, RightArm = {"Right Arm"},
		LeftLeg = {"Left Leg"}, RightLeg = {"Right Leg"}},
}
local function rigName()
	return player.Character.Humanoid.RigType == Enum.HumanoidRigType.R6 and "R6" or "R15"
end
local function try(fn)
	local ok, err = pcall(fn)
	if not ok then info.Text = "Ошибка: " .. tostring(err):sub(1, 70) end
end

local MPS = game:GetService("MarketplaceService")
local KEY = {[17] = "Head", [27] = "Torso", [28] = "RightArm", [29] = "LeftArm", [30] = "LeftLeg", [31] = "RightLeg"}

-- id > 0: бандл (части берём из его состава), id < 0: внешность игрока
local function loadModel(id)
	local desc
	if id < 0 then
		desc = Players:GetHumanoidDescriptionFromUserId(-id)
	else
		local items = AS:GetBundleDetailsAsync(id).Items
		for _, it in ipairs(items) do
			if it.Type == "UserOutfit" then pcall(function() desc = Players:GetHumanoidDescriptionFromOutfitId(it.Id) end) end
		end
		desc = desc or Instance.new("HumanoidDescription")
		for _, it in ipairs(items) do
			if it.Type == "Asset" then
				pcall(function()
					local k = KEY[MPS:GetProductInfo(it.Id).AssetTypeId]
					if k then desc[k] = it.Id end
				end)
			end
		end
	end
	return desc, Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType[rigName()])
end

-- переносим внешний вид части из модели бандла на нашу часть (размер и суставы не трогаем)
local function visual(orig, src)
	for _, c in ipairs(orig:GetChildren()) do
		if c:IsA("SurfaceAppearance") or c:IsA("SpecialMesh") or (c:IsA("Decal") and src:FindFirstChild(c.Name)) then c:Destroy() end
	end
	for _, c in ipairs(src:GetChildren()) do
		if c:IsA("SurfaceAppearance") or c:IsA("SpecialMesh") or c:IsA("Decal") then c:Clone().Parent = orig end
	end
	orig.Color = src.Color
	if orig:IsA("MeshPart") and src:IsA("MeshPart") then
		if not pcall(orig.ApplyMesh, orig, src) then
			if not pcall(function() orig.MeshId = src.MeshId end) then error("игра не даёт менять меш") end
			pcall(function() orig.TextureID = src.TextureID end)
		end
	end
	-- настоящая замена: размер и точки суставов/аксессуаров как у новой части
	orig.Size = src.Size
	orig:SetAttribute("OrigSize", src.Size)
	for _, d in ipairs(src:GetDescendants()) do
		local o = orig:FindFirstChild(d.Name, true)
		if o and d:IsA("Attachment") and o:IsA("Attachment") then
			o.CFrame = d.CFrame
			o:SetAttribute("OrigC0", d.CFrame)
			o:SetAttribute("OrigC1", d.CFrame)
		elseif o and d:IsA("Motor6D") and o:IsA("Motor6D") then
			o.C0, o.C1 = d.C0, d.C1
			o:SetAttribute("OrigC0", d.C0)
			o:SetAttribute("OrigC1", d.C1)
		end
	end
end

local function applyGroup(key, model)
	for _, n in ipairs(PARTS[rigName()][key]) do
		local orig, src = player.Character:FindFirstChild(n), model:FindFirstChild(n)
		if orig and src then visual(orig, src) end
	end
	applyAll() -- возвращаем твои сдвиги и размеры поверх новых частей
end

local catB = button("Каталог", -90, 84, 96, 32, DARK, tools)
local cat = new("Frame", {Position = UDim2.fromOffset(162, 0), Size = UDim2.fromOffset(190, 175), BackgroundTransparency = 1, Visible = false}, tools)
local box = new("TextBox", {Size = UDim2.fromOffset(190, 26), PlaceholderText = "Поиск: Rthro, Robot… (Enter)", Text = "", ClearTextOnFocus = false,
	BackgroundColor3 = DARK, TextColor3 = Color3.new(1, 1, 1), PlaceholderColor3 = Color3.fromRGB(170, 170, 170),
	Font = Enum.Font.GothamBold, TextSize = 12}, cat)
round(box, 6)
local res = new("ScrollingFrame", {Position = UDim2.fromOffset(0, 30), Size = UDim2.fromOffset(190, 145), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y}, cat)
new("UIListLayout", {Padding = UDim.new(0, 3)}, res)

local function add(text, fn, color)
	local b = button(text, 0, 0, 180, 28, color or DARK, res)
	b.TextSize = 12
	b.Activated:Connect(fn)
	return b
end
local function clear()
	for _, c in ipairs(res:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
end

local pages, showPage, showPlayers
local function openBundle(id, name)
	try(function()
		info.Text = "Загрузка..."
		local outfit = id
		local desc, model = loadModel(id)
		clear()
		add("← Назад", showPage, Color3.fromRGB(90, 90, 100))
		local have = 0
		for _, g in ipairs(GROUPS) do if desc[g[1]] ~= 0 then have += 1 end end
		do
			add("Все части", function()
				try(function()
					for _, g in ipairs(GROUPS) do
						applyGroup(g[1], model) reps[g[1]] = outfit
					end
					info.Text = "Все части заменены"
				end)
			end, Color3.fromRGB(50, 150, 90))
		end
		for _, g in ipairs(GROUPS) do
			do
				add("Заменить: " .. g[2] .. (desc[g[1]] ~= 0 and "" or " (станд.)"), function()
					try(function()
						applyGroup(g[1], model)
						reps[g[1]] = outfit
						info.Text = g[2] .. " заменена"
					end)
				end)
			end
		end
		info.Text = name .. " • в бандле частей: " .. have
	end)
end

function showPlayers()
	clear()
	add("← Назад", function() if pages then showPage() else clear() end end, Color3.fromRGB(90, 90, 100))
	for _, p in ipairs(Players:GetPlayers()) do
		add(p.DisplayName, function() openBundle(-p.UserId, p.DisplayName) end)
	end
end

function showPage()
	clear()
	add("Игроки сервера", showPlayers, Color3.fromRGB(60, 110, 190))
	for _, it in ipairs(pages:GetCurrentPage()) do
		local b = add(it.Name, function() openBundle(it.Id, it.Name) end)
		task.spawn(function() -- прячем бандлы без тела (только голова)
			local ok, det = pcall(AS.GetBundleDetailsAsync, AS, it.Id)
			if not ok or not b.Parent then return end
			local n = 0
			for _, x in ipairs(det.Items) do if x.Type == "Asset" then n += 1 end end
			b.Text = it.Name .. (n < 3 and " (голова)" or " (" .. n .. ")")
		end)
	end
	if not pages.IsFinished then
		add("Ещё…", function() try(function() pages:AdvanceToNextPageAsync() showPage() end) end, Color3.fromRGB(50, 150, 90))
	end
end

local function search(q)
	local ok, err = pcall(function()
		local p = CatalogSearchParams.new()
		p.SearchKeyword, p.BundleTypes, p.SortType = q, {Enum.BundleType.BodyParts}, Enum.CatalogSortType.Relevance
		pages = AES:SearchCatalog(p)
		showPage()
	end)
	if not ok then
		clear()
		add("Игроки сервера", showPlayers, Color3.fromRGB(60, 110, 190))
		info.Text = "Каталог недоступен: " .. tostring(err):sub(1, 50)
	end
end
box.FocusLost:Connect(function(enter) if enter then search(box.Text) end end)
catB.Activated:Connect(function()
	cat.Visible = not cat.Visible
	if cat.Visible and not pages then search("Rthro") end
end)

local function onChar(char)
	build(char)
	task.wait(1)
	buildExtras()
	applyAll()
	for key, outfit in pairs(reps) do -- возвращаем замены из бандлов
		task.spawn(function() try(function() local _, m = loadModel(outfit) applyGroup(key, m) end) end)
	end
	setAnimations(not main.Visible)
	for _ = 1, 2 do -- игра может сбросить размеры после спавна
		task.wait(1.5)
		applyAll()
	end
end
local spawnConn = player.CharacterAdded:Connect(onChar)
gui.Destroying:Connect(function()
	unlockCamera()
	releaseConn:Disconnect()
	spawnConn:Disconnect()
	setAnimations(true)
end)
onChar(player.Character or player.CharacterAdded:Wait())
