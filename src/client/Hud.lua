-- 화면 UI (상단 칩/대기열, 하단 힌트, 환자 말풍선, 카드, 효과)
-- ScreenGui.IgnoreGuiInset = true 이므로 UI 좌표 = 뷰포트(마우스) 좌표

local Util = require(script.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local new = Util.new

local Hud = {}

local FONT = Enum.Font.GothamBold
local FONT_REG = Enum.Font.Gotham
local PANEL = Color3.fromRGB(24, 28, 34)
local CREAM = Color3.fromRGB(255, 244, 222)

local bubbleTail, bubbleAnchor, bubbleConn = nil, nil, nil
local gui, chip, queueLabel, hint, bubble, statusLabel, fixButton, fadeFrame, flashFrame, fx
local fixConn = nil
local fixPulse = nil

function Hud.init(playerGui)
	gui = new("ScreenGui", {
		Name = "BoneHud",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
		Parent = playerGui,
	})

	-- 효과(팝 텍스트, X표시 등)가 올라가는 층
	fx = new("Frame", {
		Name = "Fx",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = gui,
	})

	chip = new("TextLabel", {
		Name = "Chip",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, 16, 0, 64),
		Size = UDim2.new(0, 0, 0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
		TextColor3 = CREAM,
		Font = FONT,
		TextSize = 16,
		Text = "",
		Visible = false,
		Parent = gui,
	}, {
		Util.corner(17),
		new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }),
	})

	queueLabel = new("TextLabel", {
		Name = "Queue",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 64),
		Size = UDim2.new(0, 0, 0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
		TextColor3 = CREAM,
		Font = FONT_REG,
		TextSize = 15,
		Text = "",
		Visible = false,
		Parent = gui,
	}, {
		Util.corner(17),
		new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }),
	})

	hint = new("TextLabel", {
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.new(0, 0, 0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.25,
		TextColor3 = Color3.fromRGB(240, 240, 240),
		Font = FONT,
		TextSize = 17,
		Text = "",
		Visible = false,
		Parent = gui,
	}, {
		Util.corner(12),
		new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }),
	})

	statusLabel = new("TextLabel", {
		Name = "Status",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -76),
		Size = UDim2.new(0, 0, 0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color3.fromRGB(10, 12, 16),
		BackgroundTransparency = 0.35,
		TextColor3 = Color3.fromRGB(200, 230, 210),
		Font = FONT,
		TextSize = 15,
		Text = "",
		Visible = false,
		Parent = gui,
	}, {
		Util.corner(10),
		new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
	})

	-- 환자 말풍선: 환자 머리 옆에 따라다니는 작은 만화 말풍선
	bubble = new("Frame", {
		Name = "Bubble",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.new(0, 250, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		Visible = false,
		ZIndex = 3,
		Parent = gui,
	}, {
		Util.corner(16),
		Util.stroke(Color3.fromRGB(40, 40, 40), 2.5),
		new("UIPadding", {
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 10),
		}),
		new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
	})
	local function bubbleText(name, order, size, color, face)
		return new("TextLabel", {
			Name = name,
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			FontFace = face,
			TextSize = size,
			TextColor3 = color,
			Text = "",
			ZIndex = 4,
			Parent = bubble,
		})
	end
	bubbleText("Who", 1, 11, Color3.fromRGB(150, 110, 80), Font.fromEnum(FONT))
	bubbleText("Ko", 2, 16, Color3.fromRGB(30, 30, 30), Font.fromEnum(FONT))
	bubbleText(
		"En",
		3,
		12,
		Color3.fromRGB(110, 110, 110),
		Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic)
	)
	-- 말풍선 꼬리 (머리 쪽을 가리킴). 말풍선 밖에 두어 레이아웃에 안 걸리게
	bubbleTail = new("Frame", {
		Name = "BubbleTail",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(14, 14),
		Rotation = 45,
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		Visible = false,
		ZIndex = 2,
		Parent = gui,
	}, { Util.stroke(Color3.fromRGB(40, 40, 40), 2.5) })

	-- Fix 버튼 (스케치의 빨간 Fix)
	fixButton = new("TextButton", {
		Name = "Fix",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -40, 1, -40),
		Size = UDim2.new(0, 170, 0, 74),
		BackgroundColor3 = Color3.fromRGB(255, 245, 240),
		Text = "Fix",
		Font = FONT,
		TextSize = 40,
		TextColor3 = Color3.fromRGB(220, 50, 50),
		AutoButtonColor = true,
		Visible = false,
		ZIndex = 6,
		Parent = gui,
	}, {
		Util.corner(16),
		Util.stroke(Color3.fromRGB(230, 50, 50), 4),
	})

	fadeFrame = new("Frame", {
		Name = "Fade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = gui,
	})
	flashFrame = new("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		ZIndex = 40,
		Parent = gui,
	})
	return gui
end

-- 오류를 화면에 표시 (모바일에서도 캡처해서 보낼 수 있게)
local errorLabel = nil
function Hud.showError(text)
	warn("[BoneASMR] " .. text)
	if errorLabel then
		errorLabel:Destroy()
	end
	errorLabel = new("TextLabel", {
		Name = "Error",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 110),
		Size = UDim2.new(0.8, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromRGB(60, 10, 10),
		BackgroundTransparency = 0.1,
		TextColor3 = Color3.fromRGB(255, 200, 200),
		Font = Enum.Font.Code,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		ZIndex = 60,
		Parent = gui,
	}, { Util.corner(8), new("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
	}) })
	local me = errorLabel
	task.delay(20, function()
		if errorLabel == me then
			errorLabel:Destroy()
			errorLabel = nil
		end
	end)
end

function Hud.gui()
	return gui
end

function Hud.fxLayer()
	return fx
end

----------------------------------------------------------------
-- 텍스트
----------------------------------------------------------------
function Hud.setChip(text, color)
	chip.Visible = text ~= nil
	chip.Text = text or ""
	chip.BackgroundColor3 = color or PANEL
end

function Hud.setQueue(text)
	queueLabel.Visible = text ~= nil
	queueLabel.Text = text or ""
end

-- 지갑 (💰 / 💎 / 계급 등). 오른쪽 위, 큐 라벨 아래
local walletLabel = nil
function Hud.setWallet(text)
	if not walletLabel then
		walletLabel = new("TextLabel", {
			Name = "Wallet",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -16, 0, 104),
			Size = UDim2.new(0, 0, 0, 30),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Color3.fromRGB(60, 46, 30),
			BackgroundTransparency = 0.1,
			TextColor3 = Color3.fromRGB(255, 226, 150),
			Font = FONT,
			TextSize = 15,
			Text = "",
			Visible = false,
			Parent = gui,
		}, {
			Util.corner(15),
			new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }),
		})
	end
	walletLabel.Visible = text ~= nil
	walletLabel.Text = text or ""
end

function Hud.setHint(text)
	hint.Visible = text ~= nil
	hint.Text = text or ""
end

function Hud.setStatus(text, color)
	statusLabel.Visible = text ~= nil
	statusLabel.Text = text or ""
	if color then
		statusLabel.TextColor3 = color
	end
end

-- 말풍선이 따라갈 대상 (월드 좌표를 돌려주는 함수, 보통 환자 머리)
function Hud.setBubbleAnchor(fn)
	bubbleAnchor = fn
end

local function placeBubble()
	local camera = workspace.CurrentCamera
	local vp = camera.ViewportSize
	local w = bubble.AbsoluteSize.X
	local h = bubble.AbsoluteSize.Y
	local head = Vector2.new(vp.X * 0.5, vp.Y * 0.45)
	if bubbleAnchor then
		local p = camera:WorldToViewportPoint(bubbleAnchor())
		head = Vector2.new(p.X, p.Y)
	end
	-- 머리의 오른쪽 위에 두되, 화면 밖으로 나가면 왼쪽 위로
	local gap = 34
	local x = head.X + 18
	if x + w > vp.X - 10 then
		x = head.X - 18 - w
	end
	x = math.clamp(x, 10, math.max(10, vp.X - w - 10))
	-- 위쪽 칩(STEP 표시)과 겹치지 않게. clamp 의 최소가 최대보다 크면 오류라 min 으로 보호
	local top = math.min(h + 105, vp.Y - 10)
	local y = math.clamp(head.Y - gap, top, vp.Y - 10)
	bubble.Position = UDim2.fromOffset(x, y)
	-- 꼬리: 말풍선 아래 모서리에서 머리 쪽으로
	local tailX = math.clamp(head.X, x + 18, x + w - 18)
	bubbleTail.Position = UDim2.fromOffset(tailX, y)
end

function Hud.showBubble(who, ko, en)
	bubble.Visible = true
	bubbleTail.Visible = true
	if who then
		bubble.Who.Text = who
	end
	bubble.Ko.Text = ko or ""
	bubble.En.Text = en and ("“" .. en .. "”") or ""
	bubble.En.Visible = en ~= nil
	if not bubbleConn then
		bubbleConn = game:GetService("RunService").RenderStepped:Connect(placeBubble)
	end
	placeBubble()
	-- 말할 때 톡 튀어나오는 느낌
	local scale = bubble:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = bubble })
	scale.Scale = 0.85
	Util.tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
end

function Hud.hideBubble()
	bubble.Visible = false
	bubbleTail.Visible = false
	if bubbleConn then
		bubbleConn:Disconnect()
		bubbleConn = nil
	end
end

----------------------------------------------------------------
-- Fix 버튼
----------------------------------------------------------------
function Hud.showFixButton(onClick)
	Hud.hideFixButton()
	fixButton.Visible = true
	fixConn = fixButton.Activated:Connect(function()
		Sfx.play("tap", 0.6)
		Hud.hideFixButton()
		onClick()
	end)
	local stroke = fixButton:FindFirstChildOfClass("UIStroke")
	local t0 = os.clock()
	fixPulse = game:GetService("RunService").RenderStepped:Connect(function()
		local s = (math.sin((os.clock() - t0) * 6) + 1) / 2
		stroke.Thickness = 3 + s * 5
		stroke.Transparency = s * 0.4
	end)
end

function Hud.hideFixButton()
	fixButton.Visible = false
	if fixConn then
		fixConn:Disconnect()
		fixConn = nil
	end
	if fixPulse then
		fixPulse:Disconnect()
		fixPulse = nil
	end
end

----------------------------------------------------------------
-- 화면 전환/효과
----------------------------------------------------------------
-- 검게 덮기(alpha=1) / 걷기(alpha=0). 끝날 때까지 기다림
function Hud.fade(alpha, time)
	time = time or 0.35
	Util.tween(fadeFrame, time, { BackgroundTransparency = 1 - alpha }, Enum.EasingStyle.Sine)
	-- Completed 이벤트 대신 시간으로 기다려서 어떤 경우에도 멈추지 않게
	task.wait(time + 0.05)
	fadeFrame.BackgroundTransparency = 1 - alpha
end

function Hud.flash(strength, color)
	flashFrame.BackgroundColor3 = color or Color3.new(1, 1, 1)
	flashFrame.BackgroundTransparency = 1 - (strength or 0.6)
	Util.tween(flashFrame, 0.45, { BackgroundTransparency = 1 })
end

-- 떠오르며 사라지는 글자 (뚜둑!, 아야!! 등)
function Hud.popText(text, pos, color, size)
	local label = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(pos.X, pos.Y),
		Size = UDim2.fromOffset(300, 70),
		BackgroundTransparency = 1,
		Text = text,
		Font = Enum.Font.FredokaOne,
		TextSize = size or 34,
		TextColor3 = color or Color3.new(1, 1, 1),
		TextStrokeTransparency = 0,
		TextStrokeColor3 = Color3.fromRGB(30, 20, 20),
		Rotation = math.random(-8, 8),
		ZIndex = 10,
		Parent = fx,
	})
	local scale = new("UIScale", { Scale = 0.4, Parent = label })
	Util.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	Util.tween(label, 1.1, { Position = UDim2.fromOffset(pos.X, pos.Y - 70) }, Enum.EasingStyle.Quad)
	task.delay(0.55, function()
		Util.tween(label, 0.55, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	task.delay(1.15, function()
		label:Destroy()
	end)
end

-- 오답 위치의 빨간 X
function Hud.xMark(pos)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(pos.X, pos.Y),
		Size = UDim2.fromOffset(46, 46),
		BackgroundTransparency = 1,
		ZIndex = 9,
		Parent = fx,
	})
	local bars = {}
	for _, r in ipairs({ 45, -45 }) do
		table.insert(
			bars,
			new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(54, 9),
				Rotation = r,
				BackgroundColor3 = Color3.fromRGB(230, 40, 40),
				ZIndex = 9,
				Parent = holder,
			}, { Util.corner(4), Util.stroke(Color3.fromRGB(255, 255, 255), 2) })
		)
	end
	local scale = new("UIScale", { Scale = 1.6, Parent = holder })
	Util.tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(0.6, function()
		for _, b in ipairs(bars) do
			Util.tween(b, 0.3, { BackgroundTransparency = 1 })
			Util.tween(b:FindFirstChildOfClass("UIStroke"), 0.3, { Transparency = 1 })
		end
	end)
	task.delay(0.95, function()
		holder:Destroy()
	end)
end

-- 정답 위치의 빨간 점선 원 (돌아감). 반환값: {set(pos), destroy()}
function Hud.dashedRing(radius)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(radius * 2, radius * 2),
		BackgroundTransparency = 1,
		ZIndex = 8,
		Parent = fx,
	})
	local n = 18
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(a) * radius, 0.5, math.sin(a) * radius),
			Size = UDim2.fromOffset(math.max(6, radius * 0.18), 4),
			Rotation = math.deg(a) + 90,
			BackgroundColor3 = Color3.fromRGB(235, 40, 40),
			BorderSizePixel = 0,
			ZIndex = 8,
			Parent = holder,
		})
	end
	local scale = new("UIScale", { Scale = 0.3, Parent = holder })
	Util.tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	local conn = game:GetService("RunService").RenderStepped:Connect(function(dt)
		holder.Rotation = holder.Rotation + dt * 40
	end)
	local ring = {}
	function ring.set(pos)
		holder.Position = UDim2.fromOffset(pos.X, pos.Y)
	end
	function ring.destroy()
		conn:Disconnect()
		holder:Destroy()
	end
	return ring
end

----------------------------------------------------------------
-- 카드 (치료 완료 / 오늘의 결과)와 안내창
-- Modal 버튼이라 1인칭에서도 마우스 커서가 풀림
----------------------------------------------------------------
local function panel(name, height)
	local f = new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, height),
		BackgroundColor3 = Color3.fromRGB(252, 248, 240),
		ZIndex = 20,
		Parent = gui,
	}, {
		Util.corner(20),
		Util.stroke(Color3.fromRGB(60, 50, 40), 3),
	})
	local scale = new("UIScale", { Scale = 0.6, Parent = f })
	Util.tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	return f
end

local function label(parent, y, h, text, size, color, font)
	return new("TextLabel", {
		Position = UDim2.new(0, 24, 0, y),
		Size = UDim2.new(1, -48, 0, h),
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size,
		TextWrapped = true,
		Font = font or FONT,
		TextColor3 = color or Color3.fromRGB(40, 36, 32),
		ZIndex = 21,
		Parent = parent,
	})
end

local function button(parent, text, onClick)
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -20),
		Size = UDim2.fromOffset(240, 52),
		BackgroundColor3 = Color3.fromRGB(46, 110, 86),
		Text = text,
		TextSize = 20,
		Font = FONT,
		TextColor3 = Color3.new(1, 1, 1),
		Modal = true,
		ZIndex = 22,
		Parent = parent,
	}, { Util.corner(14) })
	local done = false
	b.Activated:Connect(function()
		if done then
			return
		end
		done = true
		Sfx.play("tap", 0.5)
		parent:Destroy()
		onClick()
	end)
	return b
end

-- opts = {kick, text, stat, button, onClick}
function Hud.card(opts)
	local f = panel("Card", 290)
	label(f, 18, 30, opts.kick or "", 26, Color3.fromRGB(46, 110, 86))
	label(f, 56, 70, opts.text or "", 20, Color3.fromRGB(40, 36, 32), FONT)
	label(f, 124, 80, opts.stat or "", 14, Color3.fromRGB(110, 100, 90), FONT_REG)
	button(f, opts.button or "확인", opts.onClick)
	return f
end

function Hud.guide(onOk)
	local f = panel("Guide", 270)
	label(f, 18, 30, "안내", 26, Color3.fromRGB(46, 110, 86))
	label(f, 58, 64, "당신은 도수치료 의사입니다.\n환자를 치료하세요.", 21)
	label(f, 130, 26, "① 아픈 곳 찾기   ② 교정   ③ 뼈소리 수집", 15, Color3.fromRGB(120, 100, 80), FONT_REG)
	label(f, 158, 22, "※ 게임 연출. 실제 치료 효과 없음", 12, Color3.fromRGB(160, 150, 140), FONT_REG)
	button(f, "확인", onOk)
	return f
end

return Hud
