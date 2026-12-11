-- 역할 고르기: 의사(최대 3명, 한의원 1곳씩) / 환자(마을에서 위험을 찾아 다치고 치료받기)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(script.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local new = Util.new

local RoleSelect = {}

local FONT = Enum.Font.GothamBold
local FONT_REG = Enum.Font.Gotham

local function doctorCount()
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("Role") == "doctor" then
			n = n + 1
		end
	end
	return n
end

-- onChosen(role, clinicIndex)
function RoleSelect.run(gui, onChosen)
	local back = new("Frame", {
		Name = "RoleSelect",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		ZIndex = 30,
		Parent = gui,
	})
	local box = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(560, 392),
		BackgroundColor3 = Color3.fromRGB(252, 248, 240),
		ZIndex = 31,
		Parent = back,
	}, {
		Util.corner(20),
		Util.stroke(Color3.fromRGB(60, 50, 40), 3),
		new("UISizeConstraint", { MaxSize = Vector2.new(560, 392) }),
		new("UIScale", { Scale = 1 }),
	})
	-- 작은 화면이면 줄이기
	local cam = workspace.CurrentCamera
	if cam and cam.ViewportSize.X < 600 then
		box:FindFirstChildOfClass("UIScale").Scale = cam.ViewportSize.X / 600
	end
	new("TextLabel", {
		Position = UDim2.new(0, 0, 0, 16),
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		Text = "직업 선택",
		Font = FONT,
		TextSize = 26,
		TextColor3 = Color3.fromRGB(46, 110, 86),
		ZIndex = 32,
		Parent = box,
	})
	new("TextLabel", {
		Position = UDim2.new(0, 0, 0, 50),
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Text = "한의원에서 뼈 맞추고 침 놓는 ASMR · 의사도 환자도 가능",
		Font = FONT_REG,
		TextSize = 15,
		TextColor3 = Color3.fromRGB(110, 96, 86),
		ZIndex = 32,
		Parent = box,
	})
	local msg = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -40, 0, 20),
		BackgroundTransparency = 1,
		Text = "※ 게임 연출. 실제 치료 효과 없음",
		Font = FONT_REG,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(160, 150, 140),
		ZIndex = 32,
		Parent = box,
	})

	local busy = false
	local function option(x, icon, title, desc, color, onClick)
		local b = new("TextButton", {
			Position = UDim2.new(0, x, 0, 82),
			Size = UDim2.fromOffset(250, 270),
			BackgroundColor3 = color,
			Text = "",
			AutoButtonColor = true,
			Modal = true,
			ZIndex = 32,
			Parent = box,
		}, { Util.corner(16) })
		new("TextLabel", {
			Position = UDim2.new(0, 0, 0, 12),
			Size = UDim2.new(1, 0, 0, 60),
			BackgroundTransparency = 1,
			Text = icon,
			TextSize = 50,
			ZIndex = 33,
			Parent = b,
		})
		local t = new("TextLabel", {
			Position = UDim2.new(0, 0, 0, 78),
			Size = UDim2.new(1, 0, 0, 30),
			BackgroundTransparency = 1,
			Text = title,
			Font = FONT,
			TextSize = 22,
			TextColor3 = Color3.new(1, 1, 1),
			ZIndex = 33,
			Parent = b,
		})
		new("TextLabel", {
			Position = UDim2.new(0, 14, 0, 112),
			Size = UDim2.new(1, -28, 0, 96),
			BackgroundTransparency = 1,
			Text = desc,
			Font = FONT_REG,
			TextSize = 14,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = Color3.fromRGB(240, 240, 235),
			ZIndex = 33,
			Parent = b,
		})
		-- 처음이면 튜토리얼 보상 표시
		local tutAttr = (title == "의사") and "TutDoctor" or "TutPatient"
		local ribbon = new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.new(1, -24, 0, 28),
			BackgroundColor3 = Color3.fromRGB(255, 214, 110),
			Text = "첫 플레이 튜토리얼 · 🎓 XP +" .. Config.TUTORIAL_XP,
			Font = FONT,
			TextSize = 14,
			TextColor3 = Color3.fromRGB(90, 60, 20),
			Visible = false,
			ZIndex = 33,
			Parent = b,
		}, { Util.corner(10) })
		task.spawn(function()
			local pl = game:GetService("Players").LocalPlayer
			for _ = 1, 40 do
				if pl:GetAttribute(tutAttr) ~= nil then
					break
				end
				task.wait(0.25)
			end
			ribbon.Visible = pl:GetAttribute(tutAttr) == false
		end)
		b.Activated:Connect(function()
			if busy then
				return
			end
			busy = true
			Sfx.play("tap", 0.6)
			onClick()
			busy = false
		end)
		return t
	end

	local function choose(role)
		local fn = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ChooseRole")
		local ok, a, b = pcall(function()
			return fn:InvokeServer(role)
		end)
		if ok and a then
			back:Destroy()
			onChosen(role, b)
		else
			msg.Text = tostring(ok and b or a)
			msg.TextColor3 = Color3.fromRGB(200, 60, 50)
		end
	end

	local docTitle = option(20, "🩺", "의사", "", Color3.fromRGB(46, 110, 86), function()
		choose("doctor")
	end)
	option(290, "🤕", "환자", "", Color3.fromRGB(170, 90, 60), function()
		choose("patient")
	end)
	-- 설명 (option 안 세 번째 라벨)
	local descs = {}
	for _, c in ipairs(box:GetChildren()) do
		if c:IsA("TextButton") then
			table.insert(descs, c)
		end
	end
	local function setDesc(btn, text)
		for _, l in ipairs(btn:GetChildren()) do
			if l:IsA("TextLabel") and l.TextWrapped then
				l.Text = text
			end
		end
	end
	local doctorBtn, patientBtn = descs[1], descs[2]
	if doctorBtn.Position.X.Offset > patientBtn.Position.X.Offset then
		doctorBtn, patientBtn = patientBtn, doctorBtn
	end
	setDesc(
		patientBtn,
		"한의원 2층 침대에 누워 침 · 부항 · 뜸 체험\n마을에 숨은 위험 " .. #Config.Hazards .. "개 · 다치면 한의원에서 치료\n누워서 [어흐~] · 내 뼈소리 수집"
	)
	-- 의사 자리 수는 계속 갱신
	task.spawn(function()
		while back.Parent do
			local n = doctorCount()
			docTitle.Text = "의사  " .. n .. "/" .. Config.MAX_DOCTORS
			setDesc(
				doctorBtn,
				"한의원 1곳 담당\n문 OPEN 하면 손님이 한 명씩\n1층 골절 교정 · 2층 미용침, 부항, 뜸"
					.. (n >= Config.MAX_DOCTORS and "\n(자리 없음)" or "")
			)
			task.wait(0.5)
		end
	end)
end

return RoleSelect
