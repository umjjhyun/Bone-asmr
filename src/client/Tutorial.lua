-- 처음 하는 사람용 튜토리얼 (역할마다 한 번)
-- 왼쪽 패널에 지금 할 일 + 목표까지 빛 줄(Beam)과 ▼ 표시. 다 하면 보상(XP) → 서버가 기록
-- 단계는 조건(check) 또는 다른 모듈이 알려 주는 일(Tutorial.mark)로 넘어감

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Tutorial = {}
local player = Players.LocalPlayer

local PINK = Color3.fromRGB(255, 150, 200)
local GOLD = Color3.fromRGB(255, 214, 110)

local run = nil -- { role, steps, k, events, gui, beam, ... }

local function rootOf()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function clinicFolder(i)
	return workspace:FindFirstChild("Clinic" .. tostring(i))
end

-- 내 캐릭터에서 가장 가까운 한의원
local function nearestClinic()
	local root = rootOf()
	local best, bestD = nil, math.huge
	for i = 1, Config.CLINIC_COUNT do
		local f = clinicFolder(i)
		if f and root then
			local d = (Config.clinicOffset(i) - root.Position).Magnitude
			if d < bestD then
				best, bestD = f, d
			end
		end
	end
	return best
end

local function find(folder, path)
	local cur = folder
	for _, name in ipairs(path) do
		cur = cur and cur:FindFirstChild(name)
	end
	return cur
end

local function upstairsNow()
	local root = rootOf()
	return root ~= nil and root.Position.Y > Config.FLOOR2 - 1
end

----------------------------------------------------------------
-- 단계
----------------------------------------------------------------
local function doctorSteps(ctx)
	local f = ctx.clinic
	return {
		{
			text = "문 옆 표지판 [F] · OPEN",
			sub = "OPEN 이면 손님 입장",
			target = function()
				return find(f, { "Building", "DoorSign" })
			end,
			check = function()
				return f:GetAttribute("Open") == true
			end,
		},
		{
			text = "손님이 침대 옆에 서면 [E]",
			sub = "첫 손님까지 몇 초",
			event = "exam",
			target = function()
				for b = 1, 2 do
					local m = find(f, { "Interior", b == 1 and "TreatmentBed" or "TreatmentBed2", "Mattress" })
					if m and (m:GetAttribute("Customer") or 0) ~= 0 then
						return m
					end
				end
				return find(f, { "Interior", "TreatmentBed", "Mattress" })
			end,
		},
		{
			text = "아픈 곳 찾기 · 붉어지는 곳 클릭",
			sub = "가까울수록 빨갛고 심장 소리 빨라짐",
			event = "fix",
		},
		{
			text = "교정 · 초록 칸에서 떼기",
			sub = "완벽하면 뼈소리 수집 (도감 B)",
			event = "result",
		},
		{
			text = "2층 시술실 · 실내 계단",
			sub = "미용침 · 부항 · 뜸 침대",
			target = function()
				return find(f, { "Interior", "StairSign" })
			end,
			check = upstairsNow,
		},
	}
end

local function patientSteps()
	return {
		{
			text = "한의원 2층 시술실 · 실내 계단",
			sub = "가까운 한의원 안 왼쪽 계단",
			target = function()
				local f = nearestClinic()
				return f and find(f, { "Interior", "StairSign" })
			end,
			check = upstairsNow,
			event = "demo",
		},
		{
			text = "빈 침대 [E] 누워 보기",
			sub = "미용침 · 부항 · 뜸 중 아무거나",
			event = "demo",
			target = function()
				local f = nearestClinic()
				for b = 3, Config.BED_COUNT do
					local m = f and find(f, { "Upstairs", "TreatmentBed" .. b, "Mattress" })
					if m and (m:GetAttribute("Customer") or 0) == 0 and (m:GetAttribute("Player") or 0) == 0 then
						return m
					end
				end
				return nil
			end,
		},
		{
			text = "[어흐~] 버튼 · 키 V",
			sub = "다른 사람한테도 들림",
			event = "voice",
		},
		{
			text = "체험 끝까지",
			sub = "의사가 있으면 의사가 시술",
			event = "demoEnd",
		},
	}
end

----------------------------------------------------------------
-- 화면
----------------------------------------------------------------
local function label(parent, props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextColor3 = Color3.new(1, 1, 1)
	t.ZIndex = 26
	for k, v in pairs(props) do
		t[k] = v
	end
	t.Parent = parent
	return t
end

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function buildPanel(r)
	local panel = Instance.new("Frame")
	panel.Name = "Tutorial"
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, 14, 0.36, 0)
	panel.Size = UDim2.fromOffset(300, 150)
	panel.BackgroundColor3 = Color3.fromRGB(34, 28, 34)
	panel.BackgroundTransparency = 0.12
	panel.ZIndex = 25
	corner(panel, 14)
	local st = Instance.new("UIStroke")
	st.Color = PINK
	st.Thickness = 2
	st.Parent = panel
	r.head = label(panel, {
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -90, 0, 18),
		TextSize = 14,
		TextColor3 = PINK,
	})
	r.text = label(panel, {
		Position = UDim2.fromOffset(14, 32),
		Size = UDim2.new(1, -28, 0, 44),
		TextSize = 19,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	r.sub = label(panel, {
		Position = UDim2.fromOffset(14, 78),
		Size = UDim2.new(1, -28, 0, 18),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(210, 200, 205),
	})
	local barBg = Instance.new("Frame")
	barBg.Position = UDim2.fromOffset(14, 102)
	barBg.Size = UDim2.new(1, -28, 0, 8)
	barBg.BackgroundColor3 = Color3.fromRGB(70, 60, 66)
	barBg.ZIndex = 26
	corner(barBg, 4)
	barBg.Parent = panel
	r.bar = Instance.new("Frame")
	r.bar.Size = UDim2.fromScale(0, 1)
	r.bar.BackgroundColor3 = PINK
	r.bar.ZIndex = 27
	corner(r.bar, 4)
	r.bar.Parent = barBg
	label(panel, {
		Position = UDim2.fromOffset(14, 118),
		Size = UDim2.new(1, -28, 0, 20),
		TextSize = 14,
		TextColor3 = GOLD,
		Text = "완료 보상  🎓 XP +" .. Config.TUTORIAL_XP .. " (" .. Config.Ranks[2].name .. " 승급)",
	})
	local skip = Instance.new("TextButton")
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.new(1, -10, 0, 8)
	skip.Size = UDim2.fromOffset(70, 22)
	skip.BackgroundColor3 = Color3.fromRGB(70, 60, 66)
	skip.Text = "건너뛰기"
	skip.Font = Enum.Font.Gotham
	skip.TextSize = 12
	skip.TextColor3 = Color3.fromRGB(200, 190, 195)
	skip.ZIndex = 27
	corner(skip, 8)
	skip.Parent = panel
	r.skip = skip
	panel.Parent = Hud.gui()
	r.gui = panel
end

-- 목표 표시: 내 몸에서 목표까지 빛 줄 + 목표 위 ▼
local function buildPointer(r)
	local anchor = Instance.new("Part")
	anchor.Name = "TutorialTarget"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Parent = workspace
	local a1 = Instance.new("Attachment")
	a1.Parent = anchor
	local beam = Instance.new("Beam")
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(PINK, GOLD)
	beam.Transparency = NumberSequence.new(0.2, 0.5)
	beam.Width0 = 0.5
	beam.Width1 = 0.5
	beam.FaceCamera = true
	beam.LightEmission = 0.4
	beam.Segments = 20
	beam.Enabled = false
	beam.Parent = anchor
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(90, 70)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Adornee = anchor
	bb.Enabled = false
	bb.Parent = anchor
	local arrow = label(bb, {
		Size = UDim2.new(1, 0, 0, 44),
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "▼",
		TextSize = 40,
		TextColor3 = GOLD,
		TextStrokeTransparency = 0.3,
	})
	local dist = label(bb, {
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 16,
		TextStrokeTransparency = 0.3,
	})
	r.anchor, r.beam, r.bb, r.arrow, r.dist = anchor, beam, bb, arrow, dist
end

local function setPointer(r, target, t)
	local root = rootOf()
	if not target or not root or not target.Parent then
		r.beam.Enabled = false
		r.bb.Enabled = false
		return
	end
	local pos = target:IsA("BasePart") and target.Position or target:GetPivot().Position
	r.anchor.Position = pos + Vector3.new(0, 2.5, 0)
	local a0 = root:FindFirstChild("TutorialFrom")
	if not a0 then
		a0 = Instance.new("Attachment")
		a0.Name = "TutorialFrom"
		a0.Position = Vector3.new(0, -2.2, 0)
		a0.Parent = root
	end
	r.beam.Attachment0 = a0
	local d = (root.Position - pos).Magnitude
	r.beam.Enabled = d > 6
	r.bb.Enabled = true
	r.bb.StudsOffset = Vector3.new(0, 1 + math.sin(t * 4) * 0.4, 0)
	r.dist.Text = d > 8 and (math.floor(d / 3.5) .. "m") or ""
end

local function cleanup(r)
	if r.gui then
		r.gui:Destroy()
	end
	if r.anchor then
		r.anchor:Destroy()
	end
	local root = rootOf()
	local a0 = root and root:FindFirstChild("TutorialFrom")
	if a0 then
		a0:Destroy()
	end
end

-- 완료 축하 (화면 가운데, 잠깐)
local function celebrate(res, nextText)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.3)
	f.Size = UDim2.fromOffset(380, 150)
	f.BackgroundColor3 = Color3.fromRGB(46, 110, 86)
	f.ZIndex = 40
	corner(f, 18)
	local st = Instance.new("UIStroke")
	st.Color = GOLD
	st.Thickness = 3
	st.Parent = f
	local function line(y, size, text, color)
		return label(f, {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, size + 6),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = size,
			Text = text,
			TextColor3 = color or Color3.new(1, 1, 1),
			ZIndex = 41,
		})
	end
	line(14, 26, "🎉 튜토리얼 끝")
	local rk = res and res.rankUp
	line(54, 20, "🎓 XP +" .. Config.TUTORIAL_XP .. (rk and ("  ·  " .. rk .. " 승급") or ""), GOLD)
	line(92, 15, nextText or "", Color3.fromRGB(230, 240, 235))
	local sc = Instance.new("UIScale")
	sc.Scale = 0.6
	sc.Parent = f
	f.Parent = Hud.gui()
	Sfx.play("chime", 0.9, 1.1)
	task.delay(0.15, function()
		Sfx.play("chime", 0.7, 1.5)
	end)
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(7, function()
		f:Destroy()
	end)
end

local NEXT = {
	doctor = "다음 손님도 계속 · 2층 침대는 미용 시술",
	patient = "다음: 마을의 숨은 위험 " .. #Config.Hazards .. "개 · 다치면 한의원 침대 [E]",
}

local function finish(r, skipped)
	if run ~= r then
		return
	end
	run = nil
	cleanup(r)
	local ok, res = pcall(function()
		return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TutorialDone"):InvokeServer(r.role, skipped)
	end)
	if not skipped then
		celebrate(ok and res or nil, NEXT[r.role])
	end
end

local function show(r)
	local step = r.steps[r.k]
	r.head.Text = "튜토리얼  " .. r.k .. "/" .. #r.steps
	r.text.Text = step.text
	r.sub.Text = step.sub or ""
	TweenService:Create(r.bar, TweenInfo.new(0.3), { Size = UDim2.fromScale((r.k - 1) / #r.steps, 1) }):Play()
end

local function stepDone(r, step)
	if step.event and r.events[step.event] then
		return true
	end
	if step.check then
		local ok, v = pcall(step.check)
		return ok and v == true
	end
	return false
end

----------------------------------------------------------------
-- 밖에서 부르는 것
----------------------------------------------------------------

-- 역할 처음이면 튜토리얼 시작 (이미 했으면 아무것도 안 함)
function Tutorial.start(role, ctx)
	local attr = role == "doctor" and "TutDoctor" or "TutPatient"
	local waited = 0
	while player:GetAttribute(attr) == nil and waited < 10 do
		waited = waited + task.wait(0.25)
	end
	if player:GetAttribute(attr) ~= false or run then
		return
	end
	local r = { role = role, k = 1, events = {} }
	r.steps = role == "doctor" and doctorSteps(ctx or {}) or patientSteps()
	run = r
	buildPanel(r)
	buildPointer(r)
	show(r)
	Sfx.play("chime", 0.5, 1.2)
	r.skip.Activated:Connect(function()
		finish(r, true)
	end)
	task.spawn(function()
		local t = 0
		while run == r do
			local step = r.steps[r.k]
			if stepDone(r, step) then
				r.k = r.k + 1
				Sfx.play("chime", 0.6, 1.3 + r.k * 0.05)
				if r.k > #r.steps then
					r.bar.Size = UDim2.fromScale(1, 1)
					task.wait(0.4)
					finish(r, false)
					return
				end
				show(r)
			else
				setPointer(r, step.target and step.target() or nil, t)
			end
			t = t + task.wait(0.05)
		end
	end)
end

-- 게임 흐름에서 일어난 일 (exam / fix / result / demo / voice / demoEnd)
function Tutorial.mark(event)
	if run then
		run.events[event] = true
	end
end

-- 역할 바꾸거나 할 때 정리 (기록은 안 함 → 다음에 다시)
function Tutorial.stop()
	if run then
		cleanup(run)
		run = nil
	end
end

return Tutorial
