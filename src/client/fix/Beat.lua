-- 발목: 리듬 링 — 발목 위로 줄어드는 링이 가운데 원과 딱 겹칠 때 탭! (리듬게임처럼 연속으로)
-- 너무 일찍 = 스윽, 지나가 버리면 = 놓침

local Util = require(script.Parent.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
local Common = require(script.Parent:WaitForChild("Common"))
local new = Util.new

local Beat = {}
Beat.title = "리듬 링"
Beat.hint = "줄어드는 링이 가운데 원과 겹칠 때 탭! 리듬을 타세요"

local TARGET = 38 -- 가운데 원 반지름(px)
local START = 170 -- 링 시작 반지름
local PERFECT, SOFT, EARLY = 8, 20, 60 -- 반지름 차이(px)

local function circle(parent, radius, color, thickness, z)
	return new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(radius * 2, radius * 2),
		BackgroundTransparency = 1,
		ZIndex = z or 11,
		Parent = parent,
	}, { Util.round(), Util.stroke(color, thickness) })
end

function Beat.run(ctx)
	local fx = Common.new(ctx)
	local root = fx:track(new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(START * 2, START * 2),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = ctx.hud.fxLayer(),
	}))
	-- 판정 구간 안내 (얇은 초록 띠) + 가운데 원
	circle(root, TARGET + SOFT, Common.YELLOW, 1.5, 10)
	circle(root, TARGET - SOFT, Common.YELLOW, 1.5, 10)
	local center = circle(root, TARGET, Common.GREEN, 4, 12)
	local centerFill = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(TARGET * 2, TARGET * 2),
		BackgroundColor3 = Common.GREEN,
		BackgroundTransparency = 0.8,
		ZIndex = 11,
		Parent = root,
	}, { Util.round() })
	local combo = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, TARGET + 10),
		Size = UDim2.fromOffset(160, 26),
		BackgroundTransparency = 1,
		Text = "",
		Font = Enum.Font.FredokaOne,
		TextSize = 22,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.2,
		ZIndex = 14,
		Parent = root,
	})

	-- 링들: { r = 반지름, ui = Frame }
	local rings = {}
	local shrink = 150 -- px/초
	local gap = 0.9 -- 링 사이 간격(초)
	local spawnT = 0.3
	local streak = 0

	local function spawnRing()
		local ui = circle(root, START, Color3.new(1, 1, 1), 4, 13)
		table.insert(rings, { r = START, ui = ui })
	end

	local function removeRing(i)
		rings[i].ui:Destroy()
		table.remove(rings, i)
	end

	fx:onTap(function()
		-- 가장 안쪽(먼저 온) 링으로 판정
		local ring = rings[1]
		if not ring then
			fx:judge("weak")
			return
		end
		local d = ring.r - TARGET
		local q
		if math.abs(d) <= PERFECT then
			q = "perfect"
		elseif math.abs(d) <= SOFT then
			q = "soft"
		elseif d > SOFT and d <= EARLY then
			q = "weak"
		elseif d > EARLY then
			-- 아직 멀리 있는 링이면 무시 (실수로 연타해도 괜찮게)
			return
		else
			q = "soft"
		end
		removeRing(1)
		Sfx.play("tap", 0.6, 1.3)
		centerFill.BackgroundTransparency = 0.2
		centerFill.BackgroundColor3 = Common.zoneColor(q)
		Util.tween(centerFill, 0.3, { BackgroundTransparency = 0.8 })
		local s = center:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = center })
		s.Scale = 1.25
		Util.tween(s, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		if q == "perfect" then
			streak = streak + 1
			shrink = math.min(260, shrink + 12)
			gap = math.max(0.55, gap - 0.04)
		else
			streak = 0
		end
		combo.Text = streak >= 2 and (streak .. " COMBO") or ""
		fx:judge(q, q == "perfect" and "리듬 완벽!" or nil)
	end)

	fx:onRender(function(dt)
		local p = fx:screenPoint()
		root.Position = UDim2.fromOffset(p.X, p.Y)
		spawnT = spawnT - dt
		if spawnT <= 0 then
			spawnRing()
			spawnT = gap
		end
		local i = 1
		while i <= #rings do
			local ring = rings[i]
			ring.r = ring.r - shrink * dt
			ring.ui.Size = UDim2.fromOffset(ring.r * 2, ring.r * 2)
			local d = ring.r - TARGET
			ring.ui:FindFirstChildOfClass("UIStroke").Color = math.abs(d) <= SOFT and Common.GREEN or Color3.new(1, 1, 1)
			if d < -SOFT then
				-- 지나가 버림
				removeRing(i)
				streak = 0
				combo.Text = ""
				fx:judge("miss")
			else
				i = i + 1
			end
		end
	end)
end

return Beat
