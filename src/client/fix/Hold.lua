-- 교정 방식 "hold": 꾹 눌러 압력을 모으고 초록 구간에서 놓기
-- 부위/환자마다 다른 방식을 만들고 싶으면 이 파일을 복사해서
-- 같은 형태(Method.run(ctx))로 만들고 Config.Patients[n].fix 에 이름을 적으면 됨

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(script.Parent.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
local new = Util.new

local Hold = {}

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

local function makeGauge(parent)
	local holder = new("Frame", {
		Name = "Pressure",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(RING + 20, RING + 20),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = parent,
	})
	-- 초록 구간 (0.68 ~ 0.88) 표시
	-- UIStroke 는 테두리 바깥쪽으로 그려지므로 안쪽 지름(WIN0)에 두께를 줌
	local band = (Config.WIN1 - Config.WIN0) * RING / 2
	ring(holder, Config.WIN0 * RING, Color3.fromRGB(80, 220, 120), band, 0.55)
	ring(holder, Config.WIN0 * RING, Color3.fromRGB(80, 220, 120), 2, 0)
	ring(holder, Config.WIN1 * RING, Color3.fromRGB(80, 220, 120), 2, 0)
	-- 최대(과압) 한계선
	ring(holder, RING, Color3.fromRGB(255, 90, 80), 3, 0.2)
	-- 차오르는 원
	local fill = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.55,
		ZIndex = 12,
		Parent = holder,
	}, { Util.round(), Util.stroke(Color3.new(1, 1, 1), 3, 0) })
	-- 손 (꾹 누르는 손)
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
	return holder, fill, hand
end

local function zoneColor(t)
	if t < Config.WEAK_MIN then
		return Color3.fromRGB(235, 235, 235)
	elseif t < Config.WIN0 then
		return Color3.fromRGB(255, 220, 110)
	elseif t <= Config.WIN1 then
		return Color3.fromRGB(90, 230, 120)
	end
	return Color3.fromRGB(255, 80, 70)
end

-- 3D 파티클(뼈가루 같은 반짝임) 한 번 터뜨리기
local function burst(position, color, count)
	local att = Instance.new("Attachment")
	att.WorldPosition = position
	att.Parent = workspace.Terrain
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 0.8
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Speed = NumberRange.new(4, 10)
	pe.Lifetime = NumberRange.new(0.3, 0.7)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Drag = 4
	pe.Enabled = false
	pe.Parent = att
	pe:Emit(count)
	task.delay(1.5, function()
		att:Destroy()
	end)
end

-- ctx = {hud, cam, patient, stats, onHurt(), onDone()}
function Hold.run(ctx)
	local hud, cam, patient, stats = ctx.hud, ctx.cam, ctx.patient, ctx.stats
	local camera = workspace.CurrentCamera
	local holder, fill, hand = makeGauge(hud.fxLayer())

	local pressing = false
	local tension = 0
	local locked = false
	local conns = {}
	local creak = nil -- 누르는 동안 삐걱 소리
	local tickT = 0

	local function creakStop()
		if creak then
			creak:Destroy()
			creak = nil
		end
	end

	local function screenPoint()
		local p = camera:WorldToViewportPoint(patient:painPosition())
		return Vector2.new(p.X, p.Y)
	end

	local function updateStatus()
		local align = math.floor((1 - patient.theta / (Config.TH0 * 1.2)) * 100 + 0.5)
		hud.setStatus(
			string.format("뼈 틀어짐 %.1f°  ·  정렬 %d%%", patient.theta, Util.clamp(align, 0, 100)),
			patient.theta < 6 and Color3.fromRGB(120, 240, 150) or Color3.fromRGB(255, 210, 150)
		)
	end
	updateStatus()

	local function cleanup()
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		holder:Destroy()
		hud.setStatus(nil)
		creakStop()
	end

	local function textPos()
		return screenPoint() + Vector2.new(0, -110)
	end

	local function hurt()
		patient:setTheta(math.min(Config.TH0 * 1.2, patient.theta + Config.OVER_PENALTY))
		stats.hurt = stats.hurt + 1
		cam.shake(0.9)
		creakStop()
		Sfx.play("hurt", 0.9)
		hud.popText("아야!!", textPos(), Color3.fromRGB(255, 122, 106), 42)
		hud.flash(0.35, Color3.fromRGB(255, 60, 50))
		burst(patient:painPosition(), Color3.fromRGB(255, 122, 106), 10)
		patient:flinch()
		ctx.onHurt()
	end

	local function checkDone()
		updateStatus()
		if patient.theta <= Config.CURED_AT and not locked then
			locked = true
			patient:setTheta(0)
			updateStatus()
			task.delay(0.35, function()
				Sfx.play("chime", 0.7)
			end)
			task.delay(1.3, function()
				cleanup()
				ctx.onDone()
			end)
		end
	end

	local function release()
		if not pressing then
			return
		end
		pressing = false
		creakStop()
		local t = tension
		tension = 0
		if t < Config.WEAK_MIN then
			Sfx.play("tap", 0.3)
			hud.popText("스윽…", textPos(), Color3.fromRGB(207, 216, 224), 26)
		elseif t < Config.WIN0 then
			patient:setTheta(math.max(0, patient.theta - Config.SOFT_FIX))
			stats.soft = stats.soft + 1
			-- 약한 교정: 가벼운 뚝/딱
			local light = Config.BoneSounds[math.random(1, 6)]
			Sfx.play(light.id, 0.55, 1.05 + math.random() * 0.1)
			cam.shake(0.45)
			hud.popText(Config.BoneKindName[light.kind], textPos(), Color3.fromRGB(255, 224, 138), 32)
			burst(patient:painPosition(), Color3.fromRGB(255, 224, 138), 8)
		elseif t <= Config.WIN1 then
			patient:setTheta(math.max(0, patient.theta - Config.PERFECT_FIX))
			stats.perfect = stats.perfect + 1
			-- 완벽: 이 환자만의 역동적인 뼈소리 (도감에 수집됨)
			local pool = Config.soundsForPatient(patient.data)
			local bone = pool[math.random(1, #pool)]
			Sfx.play(bone.id, 1, 0.97 + math.random() * 0.06)
			stats.collected = stats.collected or {}
			stats.collected[bone.key] = true
			cam.shake(1.1)
			hud.flash(0.55)
			hud.popText(Config.BoneKindName[bone.kind] .. "!", textPos(), Color3.new(1, 1, 1), 48)
			burst(patient:painPosition(), Color3.fromRGB(255, 243, 196), 26)
		else
			hurt()
		end
		checkDone()
	end

	table.insert(
		conns,
		RunService.RenderStepped:Connect(function(dt)
			if pressing and not locked then
				tension = tension + dt * (Config.TENSION_BASE + Config.TENSION_GROW * tension)
				-- 삐걱: 세게 누를수록 높고 크게 + 똑딱 소리가 빨라짐 (프로토타입과 같은 공식)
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
					hurt()
					checkDone()
				end
			end
			local pos = screenPoint()
			holder.Position = UDim2.fromOffset(pos.X, pos.Y)
			local d = math.max(0, tension) * RING
			fill.Size = UDim2.fromOffset(d, d)
			local col = zoneColor(tension)
			fill.BackgroundColor3 = col
			fill:FindFirstChildOfClass("UIStroke").Color = col
			-- 누르는 동안 손이 내려가고 덜덜 떨림
			local shakeK = pressing and tension * 3 or 0
			hand.Position = UDim2.new(
				0.5,
				(pressing and 14 or 34) + (math.random() - 0.5) * shakeK,
				0.5,
				(pressing and -8 or -30) + (math.random() - 0.5) * shakeK
			)
			hand.TextSize = pressing and 50 or 56
			holder.Visible = not locked
			patient:updatePose(dt)
		end)
	)

	local function isPress(input)
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
	end

	table.insert(
		conns,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed or locked or not isPress(input) then
				return
			end
			pressing = true
			tension = 0
			tickT = 0
			creakStop()
			creak = Sfx.loop("creak", 0.08)
			creak.PlaybackSpeed = 260 / 600
		end)
	)
	table.insert(
		conns,
		UserInputService.InputEnded:Connect(function(input)
			if isPress(input) then
				release()
			end
		end)
	)
end

return Hold
