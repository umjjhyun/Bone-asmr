-- 허리: 꾹 누르기 — 눌러서 압력 원을 키우고 초록 구간에서 놓기 (프로토타입 그대로)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(script.Parent.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
local Common = require(script.Parent:WaitForChild("Common"))
local new = Util.new

local Hold = {}
Hold.title = "꾹 누르기"
Hold.hint = "꾹 눌러 압력을 모으고, 초록 구간에서 놓으세요"

local RING = 190 -- 압력 1.0 일 때 지름(px)

local function ring(parent, diameter, color, thickness, transparency)
	return new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(diameter, diameter),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Parent = parent,
	}, { Util.round(), Util.stroke(color, thickness, transparency) })
end

local function quality(t)
	if t < Config.WEAK_MIN then
		return "weak"
	elseif t < Config.WIN0 then
		return "soft"
	elseif t <= Config.WIN1 then
		return "perfect"
	end
	return "hurt"
end

function Hold.run(ctx)
	local fx = Common.new(ctx)
	local holder = fx:track(new("Frame", {
		Name = "Pressure",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(RING + 20, RING + 20),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = ctx.hud.fxLayer(),
	}))
	-- 초록 구간 (UIStroke 는 테두리 바깥쪽으로 그려지므로 안쪽 지름에 두께를 줌)
	local band = (Config.WIN1 - Config.WIN0) * RING / 2
	ring(holder, Config.WIN0 * RING, Common.GREEN, band, 0.55)
	ring(holder, Config.WIN0 * RING, Common.GREEN, 2, 0)
	ring(holder, Config.WIN1 * RING, Common.GREEN, 2, 0)
	ring(holder, RING, Common.RED, 3, 0.2)
	local fill = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.55,
		ZIndex = 12,
		Parent = holder,
	}, { Util.round(), Util.stroke(Color3.new(1, 1, 1), 3, 0) })
	local fillStroke = fill:FindFirstChildOfClass("UIStroke")
	local hand = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 34, 0.5, -30),
		Size = UDim2.fromOffset(70, 70),
		BackgroundTransparency = 1,
		Text = "🖐",
		TextSize = 56,
		Rotation = -20,
		ZIndex = 14,
		Parent = holder,
	})

	local pressing = false
	local tension = 0
	local tickT = 0
	local creak = nil
	local function creakStop()
		if creak then
			creak:Destroy()
			creak = nil
		end
	end
	fx:track(creakStop)

	local function release()
		if not pressing then
			return
		end
		pressing = false
		creakStop()
		local t = tension
		tension = 0
		fx:judge(quality(t))
	end

	fx:onTap(function()
		pressing = true
		tension = 0
		tickT = 0
		creakStop()
		creak = Sfx.loop("creak", 0.08)
		creak.PlaybackSpeed = 260 / 600
	end, release)

	fx:onRender(function(dt)
		if pressing then
			tension = tension + dt * (Config.TENSION_BASE + Config.TENSION_GROW * tension)
			-- 삐걱: 세게 누를수록 높고 크게 + 똑딱 소리가 빨라짐
			if creak then
				creak.PlaybackSpeed = (260 + tension * 1300) / 600
				creak.Volume = (0.02 + tension * 0.1) * 4
			end
			tickT = tickT - dt
			if tickT <= 0 then
				Sfx.play("tap", 0.12 + tension * 0.3)
				tickT = 0.28 - 0.22 * tension
			end
			if tension >= 1 then
				-- 너무 오래 누르면 자동 과압
				pressing = false
				tension = 0
				creakStop()
				fx:judge("hurt")
			end
		end
		local pos = fx:screenPoint()
		holder.Position = UDim2.fromOffset(pos.X, pos.Y)
		local d = tension * RING
		fill.Size = UDim2.fromOffset(d, d)
		local col = Common.zoneColor(quality(tension))
		if tension < Config.WEAK_MIN then
			col = Color3.fromRGB(235, 235, 235)
		end
		fill.BackgroundColor3 = col
		fillStroke.Color = col
		local shakeK = pressing and tension * 3 or 0
		hand.Position = UDim2.new(
			0.5,
			(pressing and 14 or 34) + (math.random() - 0.5) * shakeK,
			0.5,
			(pressing and -8 or -30) + (math.random() - 0.5) * shakeK
		)
		hand.TextSize = pressing and 50 or 56
	end)
end

return Hold
