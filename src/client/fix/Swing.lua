-- 어깨: 망치 내려치기 — 뼈 그림 위로 망치가 휘둘러 내려올 때, 뼈에 "딱" 닿는 순간 탭!
-- 너무 빨리 = 스윽(헛스윙), 너무 늦게 = 뼈를 세게 때려서 아야

local Util = require(script.Parent.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
local Common = require(script.Parent:WaitForChild("Common"))
local new = Util.new

local Swing = {}
Swing.title = "망치 내려치기"
Swing.hint = "망치가 뼈에 닿는 순간 탭! (늦으면 아파요)"

local BONE = Color3.fromRGB(246, 238, 214)
local RAISED = -110 -- 망치를 든 각도
local OVER = 30 -- 뼈를 지나쳐 내려가는 각도

local function quality(a)
	-- a: 0 = 뼈에 닿음, 음수 = 아직 위, 양수 = 지나침
	if math.abs(a) <= 6 then
		return "perfect"
	elseif math.abs(a) <= 15 then
		return "soft"
	elseif a > 15 then
		return "hurt"
	end
	return "weak"
end

local function bone(parent, x, y, length)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, x, 0, y),
		Size = UDim2.fromOffset(length, 40),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Parent = parent,
	})
	for _, side in ipairs({ 0, 1 }) do
		for _, dy in ipairs({ -8, 8 }) do
			new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(side, side == 0 and 11 or -11, 0.5, dy),
				Size = UDim2.fromOffset(22, 22),
				BackgroundColor3 = BONE,
				ZIndex = 11,
				Parent = holder,
			}, { Util.round(), Util.stroke(Common.INK, 2.5) })
		end
	end
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -26, 0, 16),
		BackgroundColor3 = BONE,
		ZIndex = 12,
		Parent = holder,
	}, { Util.corner(5), Util.stroke(Common.INK, 2.5) })
	return holder
end

function Swing.run(ctx)
	local fx = Common.new(ctx)
	local panel = fx:track(Common.panel(ctx.hud.fxLayer(), {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -30, 0.55, 0),
		Size = UDim2.fromOffset(250, 270),
		Title = "🔨 뼈에 닿는 순간!",
	}))
	local boneY = 222
	local target = bone(panel, 0, boneY, 150)
	-- 뼈 위 "딱" 지점 표시
	local spot = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, boneY - 10),
		Size = UDim2.fromOffset(30, 30),
		BackgroundTransparency = 1,
		ZIndex = 13,
		Parent = panel,
	}, { Util.round(), Util.stroke(Common.GREEN, 3) })

	-- 망치: 회전축(왼쪽 위) 기준으로 도는 팔. 크기 0 인 축 Frame 을 돌리면 자식이 축을 중심으로 돈다
	local ARM = 105
	local pivot = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, -ARM, 0, boneY - 22),
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		ZIndex = 14,
		Parent = panel,
	})
	-- 각도 0 일 때 팔이 오른쪽으로 수평 → 머리가 뼈 중앙 위에 닿음
	new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(ARM - 10, 9),
		BackgroundColor3 = Color3.fromRGB(120, 78, 46),
		ZIndex = 14,
		Parent = pivot,
	}, { Util.corner(4), Util.stroke(Common.INK, 2) })
	local head = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(ARM, 0),
		Size = UDim2.fromOffset(26, 46),
		BackgroundColor3 = Color3.fromRGB(150, 156, 166),
		ZIndex = 15,
		Parent = pivot,
	}, { Util.corner(5), Util.stroke(Common.INK, 2.5) })
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = Common.INK,
		ZIndex = 16,
		Parent = pivot,
	}, { Util.round() })
	local impact = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, boneY - 36),
		Size = UDim2.fromOffset(60, 40),
		BackgroundTransparency = 1,
		Text = "💥",
		TextSize = 34,
		TextTransparency = 1,
		ZIndex = 17,
		Parent = panel,
	})

	-- 망치 움직임: 천천히 들어 올렸다가(raise) 가속하며 내려침(fall)
	local raiseT, fallT = 0.7, 0.55
	local t = 0
	local angle = RAISED
	local frozen = 0
	local tapped = false
	local nextSwingPending = false

	local function nextSwing(faster)
		t = 0
		tapped = false
		if faster then
			fallT = math.max(0.32, fallT - 0.05)
		end
	end

	fx:onTap(function()
		if frozen > 0 or tapped then
			return
		end
		local inFall = t >= raiseT
		if not inFall then
			-- 망치를 드는 중엔 헛스윙
			tapped = true
			fx:judge("weak")
			frozen = 0.35
			return
		end
		tapped = true
		local q = quality(angle)
		if q == "perfect" or q == "soft" or q == "hurt" then
			impact.TextTransparency = 0
			impact.TextSize = q == "perfect" and 44 or 30
			Util.tween(impact, 0.4, { TextTransparency = 1 })
			local s = target:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = target })
			s.Scale = 1.15
			Util.tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Elastic)
		end
		fx:judge(q, q == "perfect" and "딱 맞았어!" or nil)
		frozen = 0.5
		nextSwingPending = q == "perfect"
	end)

	fx:onRender(function(dt)
		if frozen > 0 then
			frozen = frozen - dt
			if frozen <= 0 then
				nextSwing(nextSwingPending)
				nextSwingPending = false
			end
			return
		end
		t = t + dt
		if t < raiseT then
			-- 들어 올리기 (위로 갈수록 느려짐)
			local a = t / raiseT
			angle = OVER + (RAISED - OVER) * (1 - (1 - a) * (1 - a))
		else
			local a = math.min(1, (t - raiseT) / fallT)
			angle = RAISED + (OVER - RAISED) * a * a
			if a >= 1 then
				if not tapped then
					fx:judge("miss")
				end
				nextSwing(false)
			end
		end
		pivot.Rotation = angle
		-- 뼈에 가까워지면 초록 표시가 커짐
		local near = math.max(0, 1 - math.abs(angle) / 40)
		spot.Size = UDim2.fromOffset(30 + near * 16, 30 + near * 16)
		head.BackgroundColor3 = Color3.fromRGB(150, 156, 166):Lerp(Common.GREEN, near * near)
	end)
end

return Swing
