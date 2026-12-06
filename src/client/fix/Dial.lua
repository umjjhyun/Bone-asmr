-- 목: 목 돌리기 다이얼 — 목 주위를 빙글 도는 바늘이 초록 칸에 들어올 때 탭!
-- 탭할 때마다 도는 방향이 바뀜 (고개를 좌우로 돌리는 느낌)

local Util = require(script.Parent.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
local Common = require(script.Parent:WaitForChild("Common"))
local new = Util.new

local Dial = {}
Dial.title = "목 돌리기 다이얼"
Dial.hint = "빙글 도는 바늘이 초록 칸에 들어올 때 탭!"

local R = 92 -- 다이얼 반지름(px)
local PERFECT, SOFT, WEAK = 9, 22, 45 -- 판정 각도

local function angDiff(a, b)
	local d = (a - b) % 360
	if d > 180 then
		d = d - 360
	end
	return math.abs(d)
end

local function quality(d)
	if d <= PERFECT then
		return "perfect"
	elseif d <= SOFT then
		return "soft"
	elseif d <= WEAK then
		return "weak"
	end
	return "hurt"
end

-- 원 둘레에 점을 찍어 호(arc)를 그림. GUI 회전: 0도 = 오른쪽, 시계 방향 +
local function arc(parent, centerDeg, halfWidth, color, size)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(R * 2, R * 2),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Parent = parent,
	})
	local n = math.max(3, math.floor(halfWidth / 3))
	for i = -n, n do
		local a = math.rad(centerDeg + halfWidth * i / n)
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(a) * R, 0.5, math.sin(a) * R),
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = 11,
			Parent = holder,
		}, { Util.round() })
	end
	return holder
end

function Dial.run(ctx)
	local fx = Common.new(ctx)
	local root = fx:track(new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(R * 2 + 40, R * 2 + 40),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = ctx.hud.fxLayer(),
	}))
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(R * 2, R * 2),
		BackgroundColor3 = Common.PAPER,
		BackgroundTransparency = 0.6,
		ZIndex = 10,
		Parent = root,
	}, { Util.round(), Util.stroke(Common.INK, 4) })

	local target = 0
	local zones = nil
	local function placeTarget()
		if zones then
			zones:Destroy()
		end
		zones = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 11,
			Parent = root,
		})
		arc(zones, target, SOFT, Common.YELLOW, 12).Parent = zones
		arc(zones, target, PERFECT, Common.GREEN, 16).Parent = zones
	end

	-- 바늘: 크기 0 인 축을 돌림
	local pivot = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		ZIndex = 13,
		Parent = root,
	})
	new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(R + 10, 6),
		BackgroundColor3 = Common.INK,
		ZIndex = 13,
		Parent = pivot,
	}, { Util.corner(3) })
	local tip = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(R, 0),
		Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 14,
		Parent = pivot,
	}, { Util.round(), Util.stroke(Common.INK, 3) })
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Common.INK,
		ZIndex = 15,
		Parent = root,
	}, { Util.round() })
	local arrow = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(120, 22),
		BackgroundTransparency = 1,
		Text = "↻",
		Font = Enum.Font.GothamBold,
		TextSize = 22,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.3,
		ZIndex = 15,
		Parent = root,
	})

	local angle = math.random(0, 359)
	local dir = 1
	local speed = 150 -- 도/초
	local pause = 0
	target = (angle + 140 + math.random(0, 80)) % 360
	placeTarget()

	fx:onTap(function()
		if pause > 0 then
			return
		end
		local q = quality(angDiff(angle, target))
		Sfx.play("tap", 0.6, 1.2)
		tip.BackgroundColor3 = Common.zoneColor(q)
		Util.tween(tip, 0.4, { BackgroundColor3 = Color3.new(1, 1, 1) })
		if q == "perfect" then
			speed = math.min(300, speed + 25)
		end
		fx:judge(q, q == "perfect" and "딱 그 각도!" or nil)
		-- 방향 바꾸고 새 칸 (현재 위치에서 반대 방향으로 100~220도 떨어진 곳)
		dir = -dir
		target = (angle + dir * math.random(100, 220)) % 360
		placeTarget()
		arrow.Text = dir > 0 and "↻" or "↺"
		pause = 0.35
	end)

	fx:onRender(function(dt)
		local p = fx:screenPoint()
		root.Position = UDim2.fromOffset(p.X, p.Y)
		if pause > 0 then
			pause = pause - dt
			return
		end
		angle = (angle + dir * speed * dt) % 360
		pivot.Rotation = angle
		local d = angDiff(angle, target)
		tip.Size = d <= SOFT and UDim2.fromOffset(28, 28) or UDim2.fromOffset(22, 22)
	end)
end

return Dial
