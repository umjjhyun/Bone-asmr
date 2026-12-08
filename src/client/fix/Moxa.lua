-- 2층 시술실: 뜸
-- 1) 올리기: 배 위 표시된 자리 탭 → 뜸 올림
-- 2) 불 붙이기: 라이터로 뜸 위를 쭉 드래그 → 치익, 하나씩 타기 시작
-- 3) 떼기: 뜸마다 열기 링이 차오름. 초록(따끈)에서 탭하면 완벽, 노랑은 미지근, 끝까지 두면 앗 뜨거!
--    여러 개가 서로 다른 속도로 타서 번갈아 챙겨야 함

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(script.Parent.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
local Common = require(script.Parent:WaitForChild("Common"))
local new = Util.new

local Moxa = {}
Moxa.title = "뜸"
Moxa.hint = "표시된 자리 탭 · 뜸 올리기"

local SPOT = Color3.fromRGB(255, 200, 140)
local BODY = Color3.fromRGB(176, 146, 104)
local HIT = 44
local WARM0, HOT0, HOT1 = 0.55, 0.74, 0.92 -- 미지근 / 따끈(초록) / 너무 뜨거움

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

local function pointerOf(input)
	if input and input.UserInputType == Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
	end
	return UserInputService:GetMouseLocation()
end

local function screenOf(world)
	local p = workspace.CurrentCamera:WorldToViewportPoint(world)
	return Vector2.new(p.X, p.Y)
end

local function alongCFrame(pos, n)
	local a = math.abs(n.Y) < 0.9 and Vector3.new(0, 1, 0) or Vector3.new(1, 0, 0)
	local y = n:Cross(a).Unit
	return CFrame.fromMatrix(pos, n, y)
end

local function newPart(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function zone(h)
	if h >= HOT1 then
		return "hot"
	elseif h >= HOT0 then
		return "perfect"
	elseif h >= WARM0 then
		return "soft"
	end
	return "cold"
end

function Moxa.run(ctx)
	local fx = Common.new(ctx)
	local hud, patient, stats = ctx.hud, ctx.patient, ctx.stats
	local torso = patient.model:FindFirstChild("UpperTorso")
	local size = torso and torso.Size or Vector3.new(2, 1.6, 1)
	local keys = patient.data.moxa or { "jungwan", "cheonchuL", "cheonchuR" }
	local D = math.min(0.42, size.X * 0.2)
	local H = D * 1.2

	-- 배를 위에서 내려다봄 (머리 쪽이 화면 위)
	if torso then
		local front = torso.CFrame.LookVector
		local focus = torso.CFrame:PointToWorldSpace(Vector3.new(0, -size.Y * 0.25, 0))
		ctx.cam.moveTo(CFrame.lookAt(focus + front * 5.4 - torso.CFrame.UpVector * 0.6, focus, torso.CFrame.UpVector), 0.8)
	end

	local folder = Instance.new("Folder")
	folder.Name = "Moxa"
	folder.Parent = workspace
	fx:track(function()
		folder:Destroy()
	end)

	local function surface(k)
		local mp = Config.MoxaPoints[keys[k]] or Config.MoxaPoints.jungwan
		if not torso then
			return patient:painPosition(), Vector3.new(0, 1, 0), mp
		end
		local pos = torso.CFrame:PointToWorldSpace(Vector3.new(mp.x * size.X * 0.4, mp.y * size.Y * 0.45, -size.Z * 0.5))
		return pos, torso.CFrame.LookVector, mp
	end

	local layer = hud.fxLayer()
	local items = {} -- k → { ui, ring, bar, fill, label, cone... }
	for k = 1, #keys do
		local it = {}
		it.ring = fx:track(new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(36, 36),
			BackgroundTransparency = 1,
			ZIndex = 11,
			Parent = layer,
		}, { Util.round(), Util.stroke(SPOT, 2.5, 0.1) }))
		it.stroke = it.ring:FindFirstChildOfClass("UIStroke")
		-- 열기 막대 (뜸 아래)
		it.bar = fx:track(new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.fromOffset(54, 9),
			BackgroundColor3 = Color3.fromRGB(40, 36, 34),
			BackgroundTransparency = 0.2,
			Visible = false,
			ZIndex = 11,
			Parent = layer,
		}, { Util.corner(4) }))
		local function zoneBox(a, b, col)
			new("Frame", {
				Position = UDim2.new(a, 0, 0, 0),
				Size = UDim2.new(b - a, 0, 1, 0),
				BackgroundColor3 = col,
				BackgroundTransparency = 0.55,
				BorderSizePixel = 0,
				ZIndex = 12,
				Parent = it.bar,
			})
		end
		zoneBox(WARM0, HOT0, Common.YELLOW)
		zoneBox(HOT0, HOT1, Common.GREEN)
		zoneBox(HOT1, 1, Common.RED)
		it.fill = new("Frame", {
			Size = UDim2.new(0, 0, 1, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.1,
			BorderSizePixel = 0,
			ZIndex = 13,
			Parent = it.bar,
		}, { Util.corner(4) })
		it.label = fx:track(new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 1),
			Size = UDim2.fromOffset(80, 20),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 15,
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.4,
			Text = (Config.MoxaPoints[keys[k]] or {}).name or "",
			ZIndex = 13,
			Parent = layer,
		}))
		it.heat = 0
		it.speed = 0.085 + math.random() * 0.07
		items[k] = it
	end

	local phase = "place" -- place | light | burn | done
	local placed, lit, done = 0, 0, 0
	local dragging = false
	local lastP = nil
	local crackle = nil
	local t0 = 0
	fx:track(function()
		if crackle then
			crackle:Destroy()
		end
	end)

	local function status()
		if phase == "place" then
			hud.setStatus("뜸 " .. placed .. " / " .. #keys, Color3.fromRGB(255, 220, 180))
		elseif phase == "light" then
			hud.setStatus("불 붙인 뜸 " .. lit .. " / " .. #keys, Color3.fromRGB(255, 220, 180))
		else
			hud.setStatus("뗀 뜸 " .. done .. " / " .. #keys .. "  ·  따끈 " .. stats.perfect, Color3.fromRGB(255, 220, 180))
		end
	end
	status()

	local function buildCone(k)
		local pos, n = surface(k)
		local it = items[k]
		it.base = newPart(folder, {
			Name = "MoxaBase",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.05, D * 1.3, D * 1.3),
			Color = Color3.fromRGB(245, 240, 230),
			Material = Enum.Material.Fabric,
		})
		it.base.CFrame = alongCFrame(pos + n * 0.03, n)
		it.body = newPart(folder, {
			Name = "MoxaBody",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(H, D, D),
			Color = BODY,
			Material = Enum.Material.Fabric,
		})
		it.ember = newPart(folder, {
			Name = "MoxaEmber",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.04, D * 0.9, D * 0.9),
			Color = Color3.fromRGB(90, 80, 70),
			Material = Enum.Material.SmoothPlastic,
		})
		it.pos, it.n = pos, n
		it.h = H
		local function fit()
			it.body.Size = Vector3.new(it.h, D, D)
			it.body.CFrame = alongCFrame(pos + n * (0.06 + it.h / 2), n)
			it.ember.CFrame = alongCFrame(pos + n * (0.06 + it.h + 0.015), n)
		end
		it.fit = fit
		fit()
		it.ring.Visible = false
	end

	local function light(k)
		local it = items[k]
		if it.lit or not it.body then
			return
		end
		it.lit = true
		lit = lit + 1
		it.ember.Material = Enum.Material.Neon
		it.ember.Color = Color3.fromRGB(255, 120, 40)
		local att = Instance.new("Attachment")
		att.Parent = it.ember
		local smoke = Instance.new("ParticleEmitter")
		smoke.Color = ColorSequence.new(Color3.fromRGB(220, 220, 220))
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0.6) })
		smoke.Lifetime = NumberRange.new(1.2, 2)
		smoke.Speed = NumberRange.new(0.8, 1.4)
		smoke.SpreadAngle = Vector2.new(12, 12)
		smoke.Rate = 6
		smoke.Acceleration = Vector3.new(0, 0.6, 0)
		smoke.EmissionDirection = Enum.NormalId.Right
		smoke.Parent = att
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 140, 60)
		glow.Range = 4
		glow.Brightness = 1.5
		glow.Parent = it.ember
		Sfx.play("flick", 0.7, 0.95 + math.random() * 0.1)
		hud.popText("치익", screenOf(it.pos) + Vector2.new(0, -50), Color3.fromRGB(255, 200, 120), 26)
		it.bar.Visible = true
		it.ring.Visible = true
		if not crackle then
			crackle = Sfx.loop("crackle", 0.25)
		end
		status()
		if lit == #keys then
			phase = "burn"
			hud.setHint("초록에서 탭 · 뜸 떼기 · 끝까지 두면 뜨거움")
		end
	end

	local function remove(k, q)
		local it = items[k]
		if it.off then
			return
		end
		it.off = true
		done = done + 1
		it.bar.Visible = false
		it.ring.Visible = false
		it.label.Visible = false
		local at = screenOf(it.pos) + Vector2.new(0, -54)
		if q == "perfect" then
			stats.perfect = stats.perfect + 1
			Sfx.play("chime", 0.45, 1.2 + done * 0.06)
			hud.popText("따끈~", at, Common.GREEN, 32)
			Common.burst(it.pos + it.n * 0.3, Color3.fromRGB(255, 220, 170), 10)
		elseif q == "soft" then
			stats.soft = stats.soft + 1
			Sfx.play("tap", 0.4, 1.4)
			hud.popText("미지근", at, Common.YELLOW, 26)
		else
			stats.hurt = stats.hurt + 1
			Sfx.play("hurt", 0.7, 1.15)
			hud.flash(0.3, Color3.fromRGB(255, 80, 50))
			hud.popText("앗 뜨거!", at, Color3.fromRGB(255, 122, 106), 36)
			ctx.cam.shake(0.5)
			patient:flinch()
			if ctx.onHurt then
				ctx.onHurt()
			end
		end
		-- 집게로 들어 올려 치우는 느낌
		for _, p in ipairs({ it.base, it.body, it.ember }) do
			if p then
				Util.tween(p, 0.35, { CFrame = p.CFrame + it.n * 1.2, Transparency = 1 })
			end
		end
		task.delay(0.4, function()
			for _, p in ipairs({ it.base, it.body, it.ember }) do
				if p then
					p:Destroy()
				end
			end
		end)
		status()
		if done == #keys then
			phase = "done"
			fx.locked = true
			if crackle then
				crackle:Destroy()
				crackle = nil
			end
			task.delay(0.5, function()
				Sfx.play("voice", 0.8, 0.95 + math.random() * 0.1)
				hud.showBubble(nil, "어흐~ 뜨끈하다…", "Ahh, so warm…")
			end)
			task.delay(2, function()
				fx:cleanup()
				ctx.onDone()
			end)
		end
	end

	local function nearest(p)
		local best, bd = nil, HIT
		for k = 1, #keys do
			local d = (p - screenOf((surface(k)))).Magnitude
			if d <= bd then
				best, bd = k, d
			end
		end
		return best
	end

	local function sweep(p)
		if lastP then
			local d = (p - lastP).Magnitude
			local steps = math.max(1, math.ceil(d / 12))
			for i = 1, steps do
				local k = nearest(lastP:Lerp(p, i / steps))
				if k then
					light(k)
				end
			end
		else
			local k = nearest(p)
			if k then
				light(k)
			end
		end
		lastP = p
	end

	fx:track(UserInputService.InputBegan:Connect(function(input, processed)
		if processed or fx.locked or not isPress(input) then
			return
		end
		local p = pointerOf(input)
		local k = nearest(p)
		if phase == "place" then
			if k and not items[k].body then
				buildCone(k)
				placed = placed + 1
				Sfx.play("tap", 0.5, 1.5)
				status()
				if placed == #keys then
					phase = "light"
					hud.setHint("라이터로 뜸 위를 쭉 드래그 · 불 붙이기")
					status()
				end
			else
				hud.popText("자리 아님", p + Vector2.new(0, -30), Color3.fromRGB(220, 220, 230), 20)
			end
		else
			-- 불 붙이는 중에도 먼저 탄 뜸은 뗄 수 있음
			local it = k and items[k]
			local z = it and it.lit and not it.off and zone(it.heat) or nil
			if z and z ~= "cold" then
				remove(k, z)
			elseif phase == "light" then
				dragging = true
				lastP = nil
				sweep(p)
			elseif z == "cold" then
				hud.popText("아직", screenOf(it.pos) + Vector2.new(0, -50), Color3.fromRGB(220, 220, 230), 22)
			end
		end
	end))
	fx:track(UserInputService.InputChanged:Connect(function(input)
		if dragging and phase == "light" and isMove(input) then
			sweep(pointerOf(input))
		end
	end))
	fx:track(UserInputService.InputEnded:Connect(function(input)
		if isPress(input) then
			dragging = false
			lastP = nil
		end
	end))

	fx:onRender(function(dt)
		t0 = t0 + dt
		for k = 1, #keys do
			local it = items[k]
			local s = screenOf((surface(k)))
			it.label.Position = UDim2.fromOffset(s.X, s.Y - 22)
			it.ring.Position = UDim2.fromOffset(s.X, s.Y)
			it.bar.Position = UDim2.fromOffset(s.X, s.Y + 24)
			if not it.body then
				local pulse = 36 + math.sin(t0 * 6) * 4
				it.ring.Size = UDim2.fromOffset(pulse, pulse)
			elseif it.lit and not it.off then
				it.heat = it.heat + dt * it.speed
				-- 타면서 짧아짐
				it.h = H * (1 - 0.6 * math.min(1, it.heat))
				it.fit()
				it.ember.Color = Color3.fromRGB(255, 110 + math.floor(math.sin(t0 * 9 + k) * 30), 40)
				it.fill.Size = UDim2.new(math.min(1, it.heat), 0, 1, 0)
				local z = zone(it.heat)
				local col = z == "perfect" and Common.GREEN or z == "soft" and Common.YELLOW or z == "hot" and Common.RED
					or Color3.fromRGB(230, 230, 230)
				it.stroke.Color = col
				it.ring.Size = UDim2.fromOffset(z == "perfect" and 46 or 40, z == "perfect" and 46 or 40)
				if it.heat >= 1 then
					remove(k, "hot")
				end
			end
		end
		if crackle then
			crackle.Volume = 0.12 + 0.08 * (lit - done)
		end
	end)
end

return Moxa
