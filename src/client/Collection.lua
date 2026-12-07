-- 뼈소리 도감 (왼쪽 아래 책)
-- 치료가 끝난 환자는 미니어처가 되어 책으로 빨려 들어가고,
-- 책을 열면 모은 환자와 그 환자에게서 나온 뼈소리를 눌러서 들을 수 있음

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(script.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local new = Util.new

local Collection = {}

local FONT = Enum.Font.GothamBold
local COVER = Color3.fromRGB(120, 72, 44)
local COVER_DARK = Color3.fromRGB(78, 44, 26)
local GOLD = Color3.fromRGB(240, 200, 110)
local PAPER = Color3.fromRGB(250, 243, 226)

local gui, bookButton, countLabel, panel, grid, titleLabel
local enabled = false
local data = {} -- 의사 도감: [patientId] = { [soundKey] = true } (hazard_xxx 는 플레이어 환자)
local found = {} -- 환자 도감: [hazardId] = true (다쳐 본 위험)
local pbook = {} -- 환자 도감: [hazardId] = { [soundKey] = true } (내 몸에서 난 뼈소리)
local role = "doctor"
local tab = "doctor"
local tabButtons = {}
local spinConn = nil
local spinModels = {}

local function remotes()
	return ReplicatedStorage:FindFirstChild("Remotes")
end

----------------------------------------------------------------
-- 데이터
----------------------------------------------------------------
local function collectedPatients()
	local n = 0
	for _, p in ipairs(Config.Patients) do
		if data[p.id] then
			n = n + 1
		end
	end
	return n
end

local function foundCount()
	local n = 0
	for _, h in ipairs(Config.Hazards) do
		if found[h.id] then
			n = n + 1
		end
	end
	return n
end

function Collection.foundCount()
	return foundCount()
end

local function updateCount()
	if countLabel then
		if role == "patient" then
			countLabel.Text = foundCount() .. "/" .. #Config.Hazards
		else
			countLabel.Text = collectedPatients() .. "/" .. #Config.Patients
		end
	end
end

local function copySounds(dst, src)
	for key, v in pairs(src) do
		if v and Config.BoneSoundByKey[key] then
			dst[key] = true
		end
	end
end

function Collection.load()
	local r = remotes()
	local fn = r and r:FindFirstChild("GetCollection")
	if not fn then
		return
	end
	local ok, saved = pcall(function()
		return fn:InvokeServer()
	end)
	if ok and type(saved) == "table" then
		if type(saved.doctor) == "table" then
			for pid, sounds in pairs(saved.doctor) do
				if (Config.PatientById[pid] or Config.hazardPatient(pid)) and type(sounds) == "table" then
					data[pid] = data[pid] or {}
					copySounds(data[pid], sounds)
				end
			end
		end
		if type(saved.found) == "table" then
			for hid, v in pairs(saved.found) do
				if v and Config.HazardById[hid] then
					found[hid] = true
				end
			end
		end
		if type(saved.pbook) == "table" then
			for hid, sounds in pairs(saved.pbook) do
				if Config.HazardById[hid] and type(sounds) == "table" then
					pbook[hid] = pbook[hid] or {}
					copySounds(pbook[hid], sounds)
				end
			end
		end
	end
	updateCount()
end

-- 환자와 그 환자에게서 나온 뼈소리를 도감에 추가. 새로 얻은 소리 개수를 돌려줌
function Collection.add(patientId, keys)
	data[patientId] = data[patientId] or {}
	local list = {}
	local fresh = 0
	for _, key in ipairs(keys) do
		if not data[patientId][key] then
			fresh = fresh + 1
		end
		data[patientId][key] = true
		table.insert(list, key)
	end
	updateCount()
	local r = remotes()
	if r and r:FindFirstChild("Collect") then
		r.Collect:FireServer(patientId, list)
	end
	return fresh
end

-- 환자 도감에 기록 (서버도 따로 저장함). 새로 얻은 소리 개수를 돌려줌
function Collection.addPatient(hazardId, keys)
	local isNew = not found[hazardId]
	found[hazardId] = true
	pbook[hazardId] = pbook[hazardId] or {}
	local fresh = 0
	for _, key in ipairs(keys or {}) do
		if Config.BoneSoundByKey[key] and not pbook[hazardId][key] then
			fresh = fresh + 1
			pbook[hazardId][key] = true
		end
	end
	updateCount()
	return fresh, isNew
end

function Collection.setRole(r)
	role = r
	tab = r
	updateCount()
end

----------------------------------------------------------------
-- 책 버튼
----------------------------------------------------------------
function Collection.bookScreenPos()
	local p = bookButton.AbsolutePosition + bookButton.AbsoluteSize / 2
	return Vector2.new(p.X, p.Y)
end

function Collection.bounce()
	local s = bookButton:FindFirstChildOfClass("UIScale")
	s.Scale = 1.35
	Util.tween(s, 0.4, { Scale = 1 }, Enum.EasingStyle.Elastic)
end

function Collection.setEnabled(on)
	enabled = on
	bookButton.Visible = on
	if not on then
		Collection.close()
	end
end

local function makeBook()
		local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	bookButton = new("TextButton", {
		Name = "Book",
		-- 모바일: 왼쪽 위 칩(y 64~98) 바로 아래 (아래쪽은 이동 조이스틱 자리)
		AnchorPoint = touch and Vector2.new(0, 0) or Vector2.new(0, 1),
		Position = touch and UDim2.new(0, 16, 0, 110) or UDim2.new(0, 24, 1, -24),
		Size = UDim2.fromOffset(74, 90),
		BackgroundColor3 = COVER,
		Text = "",
		AutoButtonColor = true,
		Visible = false,
		ZIndex = 8,
		Parent = gui,
	}, {
		Util.corner(8),
		Util.stroke(COVER_DARK, 3),
		new("UIScale", { Scale = 1 }),
	})
	-- 책등
	new("Frame", {
		Size = UDim2.new(0, 12, 1, 0),
		BackgroundColor3 = COVER_DARK,
		BorderSizePixel = 0,
		ZIndex = 9,
		Parent = bookButton,
	}, { Util.corner(6) })
	new("TextLabel", {
		Position = UDim2.new(0, 14, 0, 10),
		Size = UDim2.new(1, -18, 0, 28),
		BackgroundTransparency = 1,
		Text = "🦴",
		TextSize = 26,
		ZIndex = 9,
		Parent = bookButton,
	})
	new("TextLabel", {
		Position = UDim2.new(0, 14, 0, 40),
		Size = UDim2.new(1, -18, 0, 28),
		BackgroundTransparency = 1,
		Text = "뼈소리\n도감",
		Font = FONT,
		TextSize = 12,
		TextColor3 = GOLD,
		ZIndex = 9,
		Parent = bookButton,
	})
	countLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 8, 0, -8),
		Size = UDim2.fromOffset(38, 22),
		BackgroundColor3 = Color3.fromRGB(220, 60, 50),
		Text = "0/5",
		Font = FONT,
		TextSize = 12,
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 10,
		Parent = bookButton,
	}, { Util.corner(11) })
	new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 2),
		Size = UDim2.fromOffset(90, 16),
		BackgroundTransparency = 1,
		Text = touch and "" or "[B]",
		Font = FONT,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(230, 230, 230),
		TextStrokeTransparency = 0.4,
		ZIndex = 9,
		Parent = bookButton,
	})
	bookButton.Activated:Connect(function()
		Collection.toggle()
	end)
end

----------------------------------------------------------------
-- 미니어처 환자 (ViewportFrame)
----------------------------------------------------------------
local function miniPatient(parent, patient, collected)
	local vf = new("ViewportFrame", {
		Size = UDim2.new(1, 0, 0, 104),
		BackgroundColor3 = collected and Color3.fromRGB(226, 236, 230) or Color3.fromRGB(70, 66, 62),
		Ambient = Color3.fromRGB(170, 170, 170),
		LightColor = Color3.fromRGB(255, 245, 230),
		LightDirection = Vector3.new(-1, -1, 1),
		ImageColor3 = collected and Color3.new(1, 1, 1) or Color3.new(0, 0, 0),
		ZIndex = 23,
		Parent = parent,
	}, { Util.corner(10) })
	local templates = ReplicatedStorage:FindFirstChild("PatientTemplates")
	local template = templates and templates:FindFirstChild("Patient" .. patient.index)
	if template then
		local model = template:Clone()
		local root = model:FindFirstChild("HumanoidRootPart")
		if root then
			root.Anchored = true
		end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		model:PivotTo(CFrame.new())
		model.Parent = vf
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		-- 모델 앞(-Z)에서 살짝 비스듬히
		cam.CFrame = CFrame.lookAt(Vector3.new(2.2, 0.6, -10.5), Vector3.new(0, -0.3, 0))
		cam.Parent = vf
		vf.CurrentCamera = cam
		if collected then
			table.insert(spinModels, { model = model, phase = math.random() * 6 })
		end
		return vf, model
	end
	return vf, nil
end

-- 미니어처 콩 튀기 (소리 들을 때)
local function hop(model)
	if not model then
		return
	end
	task.spawn(function()
		for i = 1, 8 do
			local y = math.sin(i / 8 * math.pi) * 0.6
			for _, m in ipairs(spinModels) do
				if m.model == model then
					m.hop = y
				end
			end
			task.wait(0.025)
		end
		for _, m in ipairs(spinModels) do
			if m.model == model then
				m.hop = 0
			end
		end
	end)
end

----------------------------------------------------------------
-- 도감 패널
----------------------------------------------------------------
local function card(patient)
	local got = data[patient.id]
	local all = Config.soundsForPatient(patient)
	local f = new("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 252, 244),
		ZIndex = 22,
	}, {
		Util.corner(12),
		Util.stroke(got and Color3.fromRGB(190, 150, 90) or Color3.fromRGB(180, 170, 160), 2),
		new("UIPadding", {
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
		}),
	})
	local _, model = miniPatient(f, patient, got ~= nil)
	local count = 0
	if got then
		for _ in pairs(got) do
			count = count + 1
		end
	end
	new("TextLabel", {
		Position = UDim2.new(0, 0, 0, 108),
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = got and patient.who or "???",
		Font = FONT,
		TextSize = 13,
		TextScaled = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Color3.fromRGB(60, 40, 30),
		ZIndex = 23,
		Parent = f,
	})
	new("TextLabel", {
		Position = UDim2.new(0, 0, 0, 126),
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundTransparency = 1,
		Text = got and ("뼈소리 " .. count .. "/" .. #all) or ("뼈소리 0/" .. #all),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextColor3 = Color3.fromRGB(140, 120, 100),
		ZIndex = 23,
		Parent = f,
	})
	-- 소리 칩: 모은 것은 눌러서 듣기, 못 모은 것은 잠김
	local chips = new("Frame", {
		Position = UDim2.new(0, 0, 0, 144),
		Size = UDim2.new(1, 0, 1, -144),
		BackgroundTransparency = 1,
		ZIndex = 23,
		Parent = f,
	}, {
		new("UIGridLayout", {
			CellSize = UDim2.new(0.5, -3, 0, 24),
			CellPadding = UDim2.fromOffset(4, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for i, s in ipairs(all) do
		local have = got and got[s.key]
		local variant = string.sub(s.key, -1)
		local b = new("TextButton", {
			LayoutOrder = i,
			BackgroundColor3 = have and Color3.fromRGB(255, 226, 150) or Color3.fromRGB(225, 220, 212),
			Text = have and (Config.BoneKindName[s.kind] .. " " .. variant) or "🔒",
			Font = FONT,
			TextSize = 11,
			TextColor3 = have and Color3.fromRGB(90, 50, 20) or Color3.fromRGB(150, 140, 130),
			AutoButtonColor = have and true or false,
			ZIndex = 24,
			Parent = chips,
		}, { Util.corner(8) })
		if have then
			b.Activated:Connect(function()
				Sfx.play(s.id, 1, 0.97 + math.random() * 0.06)
				hop(model)
				local sc = b:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = b })
				sc.Scale = 1.25
				Util.tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
			end)
		end
	end
	return f
end

-- 위험요소 카드 (환자 도감 / 의사 도감의 플레이어 환자)
-- got: 모은 소리 { [key] = true } 또는 nil, isFound: 알아냈는지
local function hazardCard(h, got, isFound)
	local all = Config.soundsForPatient(h)
	local j = Config.Joints[h.joint]
	local f = new("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 252, 244),
		ZIndex = 22,
	}, {
		Util.corner(12),
		Util.stroke(isFound and Color3.fromRGB(190, 150, 90) or Color3.fromRGB(180, 170, 160), 2),
		new("UIPadding", {
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
		}),
	})
	local icon = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 78),
		BackgroundColor3 = isFound and Color3.fromRGB(255, 236, 206) or Color3.fromRGB(70, 66, 62),
		Text = isFound and h.icon or "❓",
		TextSize = 46,
		ZIndex = 23,
		Parent = f,
	}, { Util.corner(10), new("UIScale", { Scale = 1 }) })
	new("TextLabel", {
		Position = UDim2.new(0, 0, 0, 82),
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = isFound and h.name or ("??? · " .. j.name),
		Font = FONT,
		TextSize = 13,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Color3.fromRGB(60, 40, 30),
		ZIndex = 23,
		Parent = f,
	})
	new("TextLabel", {
		Position = UDim2.new(0, 0, 0, 100),
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Text = isFound and h.how or "마을 어딘가에 숨어 있음",
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Color3.fromRGB(120, 100, 84),
		ZIndex = 23,
		Parent = f,
	})
	local count = 0
	if got then
		for _ in pairs(got) do
			count = count + 1
		end
	end
	new("TextLabel", {
		Position = UDim2.new(0, 0, 0, 131),
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundTransparency = 1,
		Text = j.name .. " · 뼈소리 " .. count .. "/" .. #all,
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextColor3 = Color3.fromRGB(140, 120, 100),
		ZIndex = 23,
		Parent = f,
	})
	local chips = new("Frame", {
		Position = UDim2.new(0, 0, 0, 148),
		Size = UDim2.new(1, 0, 1, -148),
		BackgroundTransparency = 1,
		ZIndex = 23,
		Parent = f,
	}, {
		new("UIGridLayout", {
			CellSize = UDim2.new(0.5, -3, 0, 22),
			CellPadding = UDim2.fromOffset(4, 3),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for i, snd in ipairs(all) do
		local have = got and got[snd.key]
		local b = new("TextButton", {
			LayoutOrder = i,
			BackgroundColor3 = have and Color3.fromRGB(255, 226, 150) or Color3.fromRGB(225, 220, 212),
			Text = have and (Config.BoneKindName[snd.kind] .. " " .. string.sub(snd.key, -1)) or "🔒",
			Font = FONT,
			TextSize = 11,
			TextColor3 = have and Color3.fromRGB(90, 50, 20) or Color3.fromRGB(150, 140, 130),
			AutoButtonColor = have and true or false,
			ZIndex = 24,
			Parent = chips,
		}, { Util.corner(8) })
		if have then
			b.Activated:Connect(function()
				Sfx.play(snd.id, 1, 0.97 + math.random() * 0.06)
				local sc = icon:FindFirstChildOfClass("UIScale")
				sc.Scale = 1.15
				Util.tween(sc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			end)
		end
	end
	return f
end

local function buildPanel()
	panel = new("TextButton", {
		Name = "BookPanel",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Text = "",
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 20,
		Parent = gui,
	})
	local page = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.86, 0.8),
		BackgroundColor3 = PAPER,
		Active = true,
		ZIndex = 21,
		Parent = panel,
	}, {
		Util.corner(18),
		Util.stroke(COVER, 6),
		new("UISizeConstraint", { MaxSize = Vector2.new(820, 520) }),
	})
	titleLabel = new("TextLabel", {
		Position = UDim2.new(0, 20, 0, 10),
		Size = UDim2.new(1, -90, 0, 34),
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "🦴 뼈소리 도감",
		Font = FONT,
		TextSize = 24,
		TextColor3 = COVER_DARK,
		ZIndex = 22,
		Parent = page,
	})
	local close = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(40, 34),
		BackgroundColor3 = COVER,
		Text = "✕",
		Font = FONT,
		TextSize = 20,
		TextColor3 = Color3.new(1, 1, 1),
		Modal = true,
		ZIndex = 23,
		Parent = page,
	}, { Util.corner(10) })
	close.Activated:Connect(function()
		Sfx.play("tap", 0.5)
		Collection.close()
	end)
	-- 인덱스 탭: 의사 도감 / 환자 도감
	for k, info in ipairs({ { "doctor", "🩺 의사 도감" }, { "patient", "🤕 환자 도감" } }) do
		local b = new("TextButton", {
			Position = UDim2.new(0, 16 + (k - 1) * 150, 0, 48),
			Size = UDim2.fromOffset(142, 30),
			BackgroundColor3 = COVER,
			Text = info[2],
			Font = FONT,
			TextSize = 14,
			TextColor3 = Color3.new(1, 1, 1),
			ZIndex = 23,
			Parent = page,
		}, { Util.corner(10) })
		tabButtons[info[1]] = b
		b.Activated:Connect(function()
			tab = info[1]
			Collection.open()
		end)
	end
	grid = new("ScrollingFrame", {
		Position = UDim2.new(0, 14, 0, 86),
		Size = UDim2.new(1, -28, 1, -98),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 22,
		Parent = page,
	}, {
		new("UIGridLayout", {
			CellSize = UDim2.fromOffset(160, 300),
			CellPadding = UDim2.fromOffset(10, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
end

function Collection.open()
	if not enabled then
		return
	end
	for _, c in ipairs(grid:GetChildren()) do
		if not c:IsA("UIGridLayout") then
			c:Destroy()
		end
	end
	spinModels = {}
	for name, b in pairs(tabButtons) do
		b.BackgroundColor3 = name == tab and COVER or Color3.fromRGB(200, 180, 160)
		b.TextColor3 = name == tab and Color3.new(1, 1, 1) or COVER_DARK
	end
	if tab == "patient" then
		for i, h in ipairs(Config.Hazards) do
			local c = hazardCard(h, pbook[h.id], found[h.id] == true)
			c.LayoutOrder = i
			c.Parent = grid
		end
		titleLabel.Text = "🤕 환자 도감 · 다친 방법   " .. foundCount() .. " / " .. #Config.Hazards
	else
		for i, p in ipairs(Config.Patients) do
			local c = card(p)
			c.LayoutOrder = i
			c.Parent = grid
		end
		-- 플레이어 환자 (치료해 준 다친 사람들)
		for i, h in ipairs(Config.Hazards) do
			local got = data["hazard_" .. h.id]
			local c = hazardCard(h, got, got ~= nil)
			c.LayoutOrder = 100 + i
			c.Parent = grid
		end
		titleLabel.Text = "🩺 의사 도감 · 치료한 환자   " .. collectedPatients() .. " / " .. #Config.Patients .. "명"
	end
	panel.Visible = true
	Sfx.play("tap", 0.5)
	if spinConn then
		spinConn:Disconnect()
	end
	local t0 = os.clock()
	spinConn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		for _, m in ipairs(spinModels) do
			if m.model.Parent then
				m.model:PivotTo(CFrame.new(0, m.hop or 0, 0) * CFrame.Angles(0, math.sin(t * 0.8 + m.phase) * 0.6, 0))
			end
		end
	end)
end

function Collection.close()
	if panel then
		panel.Visible = false
	end
	if spinConn then
		spinConn:Disconnect()
		spinConn = nil
	end
end

function Collection.toggle()
	if panel.Visible then
		Collection.close()
	else
		Collection.open()
	end
end

function Collection.isOpen()
	return panel ~= nil and panel.Visible
end

----------------------------------------------------------------
-- 미니어처가 되어 책으로 빨려 들어가기
----------------------------------------------------------------
local function eachPart(model, fn)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			fn(d)
		end
	end
end

function Collection.suckIn(patient, hud)
	local model = patient.model
	if not model or not model.Parent then
		return
	end
	local camera = workspace.CurrentCamera
	local start = model:GetPivot()
	local scale0 = 1
	pcall(function()
		scale0 = model:GetScale()
	end)
	local function setScale(k)
		pcall(function()
			model:ScaleTo(scale0 * k)
		end)
	end
	-- 반짝 + 뿅: 먼저 그 자리에서 미니어처로 작아짐
	local sparkle = Instance.new("Attachment")
	sparkle.WorldPosition = start.Position
	sparkle.Parent = workspace.Terrain
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 240, 170))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	pe.Speed = NumberRange.new(3, 7)
	pe.Lifetime = NumberRange.new(0.4, 0.8)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Enabled = false
	pe.Parent = sparkle
	pe:Emit(30)
	Sfx.play("chime", 0.6, 1.3)
	local t = 0
	while t < 0.45 do
		t = t + RunService.RenderStepped:Wait()
		local a = math.min(1, t / 0.45)
		local k = 1 - 0.7 * (1 - (1 - a) * (1 - a))
		setScale(k)
		model:PivotTo(start * CFrame.new(0, 0, -0.6 * a))
	end
	task.wait(0.15)
	-- 책으로 슝: 화면 왼쪽 아래 책 위치를 향해 빙글빙글 날아감
	local from = model:GetPivot()
	t = 0
	local dur = 0.6
	Sfx.play("tap", 0.8, 1.6)
	while t < dur do
		t = t + RunService.RenderStepped:Wait()
		local a = math.min(1, t / dur)
		local e = a * a
		local bp = Collection.bookScreenPos()
		local ray = camera:ViewportPointToRay(bp.X, bp.Y)
		local target = ray.Origin + ray.Direction * 3
		local pos = from.Position:Lerp(target, e)
		setScale(0.3 * (1 - 0.85 * e))
		model:PivotTo(CFrame.new(pos) * from.Rotation * CFrame.Angles(0, a * math.pi * 5, 0))
		if a > 0.6 then
			local fade = (a - 0.6) / 0.4
			eachPart(model, function(p)
				p.LocalTransparencyModifier = fade
			end)
		end
	end
	model:Destroy()
	sparkle:Destroy()
	Collection.bounce()
	Sfx.play(Config.BoneSounds[math.random(1, #Config.BoneSounds)].id, 0.5, 1.4)
	if hud then
		hud.popText("+ 도감 추가", Collection.bookScreenPos() + Vector2.new(60, -40), Color3.fromRGB(255, 226, 150), 26)
	end
end

----------------------------------------------------------------
function Collection.init(screenGui)
	gui = screenGui
	makeBook()
	buildPanel()
	updateCount()
	task.spawn(Collection.load)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.B and enabled then
			Collection.toggle()
		end
	end)
end

return Collection
