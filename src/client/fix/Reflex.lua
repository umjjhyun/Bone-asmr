-- 무릎: 반사망치 바 — 가로 바 위를 왔다 갔다 하는 망치를 정중앙에서 탭!
-- 완벽할수록 망치가 빨라짐

local Util = require(script.Parent.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
local Common = require(script.Parent:WaitForChild("Common"))
local new = Util.new

local Reflex = {}
Reflex.title = "반사망치"
Reflex.hint = "망치가 바 한가운데(초록)에 올 때 탭!"

-- 중앙에서 떨어진 정도(0 = 정중앙, 1 = 끝) → 판정
local ZONES = { perfect = 0.12, soft = 0.36, weak = 0.7 }

local function quality(d)
	if d <= ZONES.perfect then
		return "perfect"
	elseif d <= ZONES.soft then
		return "soft"
	elseif d <= ZONES.weak then
		return "weak"
	end
	return "hurt"
end

function Reflex.run(ctx)
	local fx = Common.new(ctx)
	local W = 460
	local panel = fx:track(Common.panel(ctx.hud.fxLayer(), {
		Position = UDim2.new(0.5, 0, 1, -170),
		Size = UDim2.fromOffset(W + 40, 120),
		Title = "🔨 반사망치 · 한가운데를 노려요",
	}))
	local bar = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 66),
		Size = UDim2.fromOffset(W, 30),
		BackgroundColor3 = Common.RED,
		ZIndex = 11,
		Parent = panel,
	}, { Util.corner(8), Util.stroke(Common.INK, 2) })
	-- 구간: 바깥(빨강) > 스윽(회색) > 약함(노랑) > 완벽(초록)
	local function zone(width, color)
		return new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(width, 0, 1, 0),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = 12,
			Parent = bar,
		}, { Util.corner(6) })
	end
	zone(ZONES.weak, Color3.fromRGB(205, 205, 210))
	zone(ZONES.soft, Common.YELLOW)
	local green = zone(ZONES.perfect, Common.GREEN)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, 2, 1, 6),
		BackgroundColor3 = Common.INK,
		BorderSizePixel = 0,
		ZIndex = 13,
		Parent = bar,
	})
	-- 망치 (바 위를 움직임)
	local hammer = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0, 0, 0, -2),
		Size = UDim2.fromOffset(44, 44),
		BackgroundTransparency = 1,
		Text = "🔨",
		TextSize = 36,
		ZIndex = 14,
		Parent = bar,
	})
	local marker = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(0, 6, 1, 10),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 15,
		Parent = bar,
	}, { Util.corner(3), Util.stroke(Common.INK, 2) })

	local phase = math.random()
	local speed = 0.75 -- 왕복/초
	local pause = 0

	fx:onTap(function()
		if pause > 0 then
			return
		end
		-- 삼각파: 0..1..0
		local x = 1 - math.abs(1 - 2 * (phase % 1))
		local d = math.abs(x - 0.5) * 2
		local q = quality(d)
		-- 망치 내리치기 연출
		hammer.Rotation = 35
		Util.tween(hammer, 0.25, { Rotation = 0 }, Enum.EasingStyle.Back)
		Sfx.play("tap", 0.7, 0.8)
		if q == "perfect" then
			green.BackgroundColor3 = Color3.new(1, 1, 1)
			Util.tween(green, 0.3, { BackgroundColor3 = Common.GREEN })
			speed = math.min(1.6, speed + 0.15)
		end
		fx:judge(q, q == "perfect" and "정중앙!" or nil)
		pause = 0.45
	end)

	fx:onRender(function(dt)
		if pause > 0 then
			pause = pause - dt
		else
			phase = phase + dt * speed
		end
		local x = 1 - math.abs(1 - 2 * (phase % 1))
		hammer.Position = UDim2.new(x, 0, 0, -2)
		marker.Position = UDim2.fromScale(x, 0.5)
	end)
end

return Reflex
