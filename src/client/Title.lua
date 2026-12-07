-- 시작/로딩 화면: 부러진 뼈 두 개 + 스파크, 로딩바, 시작 버튼 → 크랙 연출

local RunService = game:GetService("RunService")

local Util = require(script.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local new = Util.new

local Title = {}

local BONE = Color3.fromRGB(246, 238, 214)
local BONE_EDGE = Color3.fromRGB(70, 60, 50)

-- 만화체 뼈: 가운데 막대 + 양 끝에 동그라미 두 개씩
local function makeBone(parent, length)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(length, 48),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local knob = 26
	for _, side in ipairs({ 0, 1 }) do
		for _, dy in ipairs({ -10, 10 }) do
			new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(side, side == 0 and knob / 2 or -knob / 2, 0.5, dy),
				Size = UDim2.fromOffset(knob, knob),
				BackgroundColor3 = BONE,
				Parent = holder,
			}, { Util.round(), Util.stroke(BONE_EDGE, 3) })
		end
	end
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -knob * 1.2, 0, 18),
		BackgroundColor3 = BONE,
		ZIndex = 2,
		Parent = holder,
	}, { Util.corner(6), Util.stroke(BONE_EDGE, 3) })
	return holder
end

-- ready(): 준비가 끝났는지 확인하는 함수, onStart(): 시작 버튼 연출이 끝난 뒤 호출
function Title.run(playerGui, ready, onStart)
	local gui = new("ScreenGui", {
		Name = "BoneTitle",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 10,
		Parent = playerGui,
	})
	local bg = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(18, 20, 26),
		BackgroundTransparency = 0.08,
		Parent = gui,
	}, {
		new("UIGradient", {
			Color = ColorSequence.new(Color3.fromRGB(40, 46, 60), Color3.fromRGB(10, 10, 14)),
			Rotation = 90,
		}),
	})

	new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.12, 0),
		Size = UDim2.fromOffset(600, 20),
		BackgroundTransparency = 1,
		Text = "MANUAL THERAPY · ASMR",
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = Color3.fromRGB(150, 170, 160),
		Parent = bg,
	})
	local titleText = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.12, 26),
		Size = UDim2.fromOffset(800, 70),
		BackgroundTransparency = 1,
		Text = "Bone ASMR Simulator",
		Font = Enum.Font.FredokaOne,
		TextSize = 60,
		TextColor3 = BONE,
		TextStrokeTransparency = 0.5,
		Parent = bg,
	})
	new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.12, 98),
		Size = UDim2.fromOffset(600, 26),
		BackgroundTransparency = 1,
		Text = "도수치료 ASMR 시뮬레이터",
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextColor3 = Color3.fromRGB(210, 200, 180),
		Parent = bg,
	})

	-- 부러진 뼈 두 개
	local stage = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(560, 160),
		BackgroundTransparency = 1,
		Parent = bg,
	})
	local left = makeBone(stage, 230)
	left.Position = UDim2.new(0.5, -128, 0.5, 8)
	local right = makeBone(stage, 230)
	right.Position = UDim2.new(0.5, 118, 0.5, -22)
	right.Rotation = -22

	-- 스파크: 지지직 튀는 선들
	local spark = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, -6, 0.5, -26),
		Size = UDim2.fromOffset(80, 80),
		BackgroundTransparency = 1,
		Parent = stage,
	})
	local rays = {}
	for i = 1, 7 do
		local a = -150 + i * 22
		local ray = new("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(28, 4),
			Rotation = a,
			BackgroundColor3 = Color3.fromRGB(255, 220, 90),
			BorderSizePixel = 0,
			Parent = spark,
		}, { Util.corner(2) })
		table.insert(rays, ray)
	end
	local star = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(40, 40),
		BackgroundTransparency = 1,
		Text = "✦",
		TextSize = 34,
		TextColor3 = Color3.fromRGB(255, 240, 160),
		Parent = spark,
	})

	-- 로딩바
	local barBg = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.74, 0),
		Size = UDim2.fromOffset(420, 18),
		BackgroundColor3 = Color3.fromRGB(50, 54, 62),
		Parent = bg,
	}, { Util.corner(9), Util.stroke(BONE_EDGE, 2) })
	local barFill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = BONE,
		Parent = barBg,
	}, { Util.corner(9) })
	local loadText = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.74, 26),
		Size = UDim2.fromOffset(420, 22),
		BackgroundTransparency = 1,
		Text = "Loading...",
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextColor3 = Color3.fromRGB(200, 200, 200),
		Parent = bg,
	})
	local startBtn = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.74, 0),
		Size = UDim2.fromOffset(240, 58),
		BackgroundColor3 = Color3.fromRGB(46, 110, 86),
		Text = "시작하기",
		Font = Enum.Font.GothamBold,
		TextSize = 24,
		TextColor3 = Color3.new(1, 1, 1),
		Modal = true,
		Visible = false,
		Parent = bg,
	}, { Util.corner(16), Util.stroke(Color3.fromRGB(220, 240, 230), 2) })

	-- 애니메이션: 스파크 깜빡임 + 뼈 살짝 흔들림
	local t0 = os.clock()
	local anim = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local flicker = (math.sin(t * 23) + math.sin(t * 37)) * 0.25 + 0.5
		for i, ray in ipairs(rays) do
			local len = 18 + 16 * ((math.sin(t * 17 + i * 1.7) + 1) / 2)
			ray.Size = UDim2.fromOffset(len, 4)
			ray.BackgroundTransparency = 0.6 - flicker * 0.6 + (i % 2) * 0.1
		end
		star.TextTransparency = 0.5 - flicker * 0.5
		star.Rotation = t * 90
		right.Rotation = -22 + math.sin(t * 3) * 1.5
		titleText.Rotation = math.sin(t * 1.3) * 1.2
	end)

	-- 로딩: 최소 2초 + 준비 완료까지
	task.spawn(function()
		local p = 0
		while p < 1 do
			local dt = task.wait()
			local target = ready() and 1 or 0.9
			p = math.min(target, p + dt / 2.2)
			barFill.Size = UDim2.fromScale(p, 1)
			loadText.Text = "Loading... " .. math.floor(p * 100) .. "%"
		end
		barBg.Visible = false
		loadText.Text = "준비됐어요!"
		loadText.Position = UDim2.new(0.5, 0, 0.74, 66)
		startBtn.Visible = true
		local s = new("UIScale", { Scale = 0.5, Parent = startBtn })
		Util.tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end)

	startBtn.Activated:Connect(function()
		startBtn.Visible = false
		loadText.Visible = false
		-- 큰 크랙: 뼈가 딱 맞춰지고 번쩍 + 흔들림
		Util.tween(right, 0.12, { Rotation = 0, Position = UDim2.new(0.5, 102, 0.5, 8) }, Enum.EasingStyle.Back)
		Util.tween(left, 0.12, { Position = UDim2.new(0.5, -112, 0.5, 8) }, Enum.EasingStyle.Back)
		task.wait(0.12)
		Sfx.play("snap", 1)
		anim:Disconnect()
		spark.Visible = false
		local crack = new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, -70),
			Size = UDim2.fromOffset(400, 90),
			BackgroundTransparency = 1,
			Text = "우드득!!",
			Font = Enum.Font.FredokaOne,
			TextSize = 72,
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0,
			Parent = stage,
		})
		local cs = new("UIScale", { Scale = 0.3, Parent = crack })
		Util.tween(cs, 0.2, { Scale = 1.1 }, Enum.EasingStyle.Back)
		local flash = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.2,
			ZIndex = 10,
			Parent = gui,
		})
		Util.tween(flash, 0.5, { BackgroundTransparency = 1 })
		-- 화면 흔들기
		for i = 1, 10 do
			local k = (10 - i) / 10
			stage.Position = UDim2.new(0.5, math.random(-12, 12) * k, 0.52, math.random(-12, 12) * k)
			task.wait(0.03)
		end
		stage.Position = UDim2.fromScale(0.5, 0.52)
		task.wait(0.5)
		-- 전체 페이드 아웃
		for _, d in ipairs(gui:GetDescendants()) do
			if d:IsA("TextLabel") then
				Util.tween(d, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
			elseif d:IsA("Frame") then
				Util.tween(d, 0.5, { BackgroundTransparency = 1 })
			elseif d:IsA("UIStroke") then
				Util.tween(d, 0.5, { Transparency = 1 })
			end
		end
		task.wait(0.55)
		gui:Destroy()
		onStart()
	end)
end

return Title
