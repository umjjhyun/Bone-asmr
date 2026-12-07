-- 침술실: 미용침 — 얼굴 경혈에 침 놓기
-- 반짝이는 경혈을 꾹 누르면 침이 들어감 → 깊이 게이지 초록 칸에서 떼기
-- 초록 = 정확 / 덜 들어감 = 얕음(그대로 둠) / 너무 깊음 = 따끔(다시)
-- 침을 다 놓으면 잠깐 두었다가 하나씩 뽑고 끝

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(script.Parent.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
local Common = require(script.Parent:WaitForChild("Common"))
local new = Util.new

local Needle = {}
Needle.title = "침 놓기"
Needle.hint = "반짝이는 경혈을 꾹 · 초록 칸에서 떼기"

local PINK = Color3.fromRGB(255, 150, 200)
local GOLD = Color3.fromRGB(230, 190, 90)
local STEEL = Color3.fromRGB(226, 228, 234)
local GAUGE_H = 130
local HIT_RADIUS = 46 -- 경혈 누르기 허용 범위(px)
local SHAFT = 0.9 -- 침 길이(stud)
local MAX_IN = 0.32 -- 끝까지 들어갔을 때 깊이(stud)

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function pointerOf(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		local inset = GuiService:GetGuiInset()
		return Vector2.new(input.Position.X, input.Position.Y) + inset
	end
	return UserInputService:GetMouseLocation()
end

-- 경혈의 얼굴 위 위치 (머리 기준). 앞면 = 머리의 -Z
local function pointWorld(head, ap)
	local s = head.Size
	local k = math.sqrt(math.max(0.2, 1 - (ap.x * 0.75) ^ 2 - (ap.y * 0.45) ^ 2))
	local localPos = Vector3.new(ap.x * s.X * 0.42, ap.y * s.Y * 0.4, -s.Z * 0.5 * k)
	return head.CFrame:PointToWorldSpace(localPos)
end

local function makeNeedle(folder)
	local shaft = new("Part", {
		Name = "NeedleShaft",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Size = Vector3.new(0.035, 0.035, SHAFT),
		Color = STEEL,
		Material = Enum.Material.Metal,
		Reflectance = 0.3,
		Parent = folder,
	})
	local handle = new("Part", {
		Name = "NeedleHandle",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Size = Vector3.new(0.09, 0.09, 0.28),
		Color = GOLD,
		Material = Enum.Material.Metal,
		Parent = folder,
	})
	return { shaft = shaft, handle = handle }
end

-- 침 위치: tip(피부 위 경혈), n(얼굴 바깥 방향), ins(들어간 깊이, 음수면 아직 위)
local function placeNeedle(nd, tip, n, ins, spin)
	local base = tip + n * (SHAFT * 0.5 - ins)
	local rot = CFrame.Angles(0, 0, spin or 0)
	nd.shaft.CFrame = CFrame.lookAt(base, base + n) * rot
	local top = tip + n * (SHAFT - ins + 0.14)
	nd.handle.CFrame = CFrame.lookAt(top, top + n) * rot
end

function Needle.run(ctx)
	local fx = Common.new(ctx)
	local patient = ctx.patient
	local stats = ctx.stats
	local hud = ctx.hud
	local head = patient.model:FindFirstChild("Head")
	local data = patient.data
	local keys = data.points or { "indang" }

	-- 얼굴 정면 위에서 내려다보는 카메라 (머리 위쪽이 화면 위)
	if head then
		local n = head.CFrame.LookVector
		local camPos = head.Position + n * 4.6 - head.CFrame.UpVector * 0.4
		ctx.cam.moveTo(CFrame.lookAt(camPos, head.Position, head.CFrame.UpVector), 0.8)
	end

	local folder = Instance.new("Folder")
	folder.Name = "Needles"
	folder.Parent = workspace
	fx:track(function()
		folder:Destroy()
	end)

	local layer = hud.fxLayer()
	-- 경혈 점들 (다음 차례는 반짝이는 링)
	local dots = {}
	for k, key in ipairs(keys) do
		dots[k] = fx:track(new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = PINK,
			BackgroundTransparency = 0.35,
			ZIndex = 11,
			Parent = layer,
		}, { Util.round(), Util.stroke(Color3.new(1, 1, 1), 1.5, 0.2) }))
	end
	local ring = fx:track(new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(44, 44),
		BackgroundTransparency = 1,
		ZIndex = 12,
		Parent = layer,
	}, { Util.round(), Util.stroke(PINK, 3, 0) }))
	local ringStroke = ring:FindFirstChildOfClass("UIStroke")
	local nameLabel = fx:track(new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(120, 24),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.4,
		ZIndex = 13,
		Parent = layer,
	}))
	-- 깊이 게이지 (아래로 채워짐, 초록 칸 = 알맞은 깊이)
	local gauge = fx:track(Common.panel(layer, {
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(30, GAUGE_H + 12),
		Transparency = 0.15,
	}))
	local track = new("Frame", {
		Position = UDim2.fromOffset(9, 6),
		Size = UDim2.fromOffset(12, GAUGE_H),
		BackgroundColor3 = Color3.fromRGB(230, 224, 214),
		ZIndex = 11,
		Parent = gauge,
	}, { Util.corner(6) })
	local band = new("Frame", {
		BackgroundColor3 = Common.GREEN,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 10),
		ZIndex = 12,
		Parent = track,
	})
	local fill = new("Frame", {
		BackgroundColor3 = STEEL,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		ZIndex = 13,
		Parent = track,
	}, { Util.corner(6) })

	local cur = 1 -- 지금 놓을 경혈
	local placed = {} -- 꽂힌 침들 { nd, tip, n, ins }
	local pushing = false
	local depth = 0
	local tickT = 0
	local active = nil -- 지금 들어가는 침
	local t0 = 0

	local function apOf(k)
		return Config.Acupoints[keys[k]] or Config.Acupoints.indang
	end

	local function status()
		hud.setStatus(
			string.format("침 %d/%d  ·  정확 %d", math.min(cur - 1, #keys), #keys, stats.perfect),
			Color3.fromRGB(255, 210, 230)
		)
	end
	status()

	local function screenOf(world)
		local p = workspace.CurrentCamera:WorldToViewportPoint(world)
		return Vector2.new(p.X, p.Y)
	end

	local function tipAndNormal(k)
		if not head then
			return patient:painPosition(), Vector3.new(0, 1, 0)
		end
		local ap = apOf(k)
		local tip = pointWorld(head, ap)
		-- 바깥 방향: 머리 중심에서 경혈 쪽 + 정면을 섞음 (옆얼굴은 비스듬히)
		local out = (tip - head.Position).Unit:Lerp(head.CFrame.LookVector, 0.5).Unit
		return tip, out
	end

	local function textAt(k)
		local tip = tipAndNormal(k)
		return screenOf(tip) + Vector2.new(0, -70)
	end

	-- 다 놓았으면: 잠깐 두었다가(빙글) 하나씩 뽑기
	local function finish()
		fx.locked = true
		for _, g in ipairs(fx.guis) do
			if g:IsA("GuiObject") then
				g.Visible = false
			end
		end
		hud.setHint(nil)
		local center = head and head.Position or patient:painPosition()
		hud.popText("침 놓기 끝", screenOf(center) + Vector2.new(0, -120), PINK, 34)
		task.spawn(function()
			local spinT = 0
			while spinT < 1.6 do
				local dt = task.wait()
				spinT = spinT + dt
				for _, p in ipairs(placed) do
					placeNeedle(p.nd, p.tip, p.n, p.ins, spinT * 6)
				end
			end
			for k, p in ipairs(placed) do
				Sfx.play("tap", 0.35, 2 + k * 0.05)
				p.nd.shaft:Destroy()
				p.nd.handle:Destroy()
				task.wait(0.12)
			end
			Common.burst(center + Vector3.new(0, 0.3, 0), Color3.fromRGB(255, 220, 240), 30)
			Sfx.play("chime", 0.8, 1.25)
			hud.flash(0.3, Color3.fromRGB(255, 220, 240))
			task.wait(1)
			fx:cleanup()
			ctx.onDone()
		end)
	end

	local function removeActive()
		if active then
			active.shaft:Destroy()
			active.handle:Destroy()
			active = nil
		end
	end

	local function judge()
		pushing = false
		local ap = apOf(cur)
		local lo, hi = ap.depth[1], ap.depth[2]
		local tip, n = tipAndNormal(cur)
		local at = textAt(cur)
		local d = depth
		depth = 0
		if d < lo * 0.5 then
			removeActive()
			Sfx.play("tap", 0.25, 1.6)
			hud.popText("안 들어감", at, Color3.fromRGB(207, 216, 224), 24)
			return
		end
		if d > hi then
			-- 너무 깊음: 따끔, 침 빼고 다시
			removeActive()
			stats.hurt = stats.hurt + 1
			Sfx.play("hurt", 0.7, 1.15)
			ctx.cam.shake(0.5)
			hud.flash(0.3, Color3.fromRGB(255, 60, 50))
			hud.popText("따끔!", at, Color3.fromRGB(255, 122, 106), 38)
			patient:flinch()
			if ctx.onHurt then
				ctx.onHurt()
			end
			if ctx.onFx then
				pcall(ctx.onFx, "hurt", nil, 0)
			end
			status()
			return
		end
		local ins = d * MAX_IN
		table.insert(placed, { nd = active, tip = tip, n = n, ins = ins })
		active = nil
		if d >= lo then
			stats.perfect = stats.perfect + 1
			Sfx.play("tap", 0.6, 2.3)
			Sfx.play("chime", 0.45, 1.3 + cur * 0.06)
			hud.popText("정확! " .. ap.name, at, Common.GREEN, 32)
			Common.burst(tip + n * 0.1, Color3.fromRGB(255, 220, 240), 12)
		else
			stats.soft = stats.soft + 1
			Sfx.play("tap", 0.4, 1.8)
			hud.popText("얕음", at, Common.YELLOW, 28)
		end
		dots[cur].Visible = false
		cur = cur + 1
		status()
		if cur > #keys then
			finish()
		end
	end

	-- 누르기: 다음 경혈 근처면 침 들어가기 시작
	fx:track(UserInputService.InputBegan:Connect(function(input, processed)
		if processed or fx.locked or pushing or not isPress(input) or cur > #keys then
			return
		end
		local tip = tipAndNormal(cur)
		local dist = (pointerOf(input) - screenOf(tip)).Magnitude
		if dist > HIT_RADIUS then
			hud.popText("경혈 아님", pointerOf(input) + Vector2.new(0, -30), Color3.fromRGB(220, 220, 230), 20)
			Sfx.play("tap", 0.15, 0.8)
			return
		end
		pushing = true
		depth = 0
		tickT = 0
		removeActive()
		active = makeNeedle(folder)
	end))
	fx:track(UserInputService.InputEnded:Connect(function(input)
		if pushing and isPress(input) then
			judge()
		end
	end))

	fx:onRender(function(dt)
		t0 = t0 + dt
		if cur > #keys then
			return
		end
		-- 꽂힌 침은 얼굴을 따라감 (손님이 숨 쉬어도)
		for _, p in ipairs(placed) do
			placeNeedle(p.nd, p.tip, p.n, p.ins, 0)
		end
		for k = 1, #keys do
			if dots[k].Visible then
				local s = screenOf((tipAndNormal(k)))
				dots[k].Position = UDim2.fromOffset(s.X, s.Y)
			end
		end
		local ap = apOf(cur)
		local tip, n = tipAndNormal(cur)
		local s = screenOf(tip)
		local pulse = 1 + math.sin(t0 * 6) * 0.15
		local size = 40 * pulse
		ring.Position = UDim2.fromOffset(s.X, s.Y)
		ring.Size = UDim2.fromOffset(size, size)
		nameLabel.Position = UDim2.fromOffset(s.X, s.Y - 26)
		nameLabel.Text = ap.name
		gauge.Position = UDim2.fromOffset(s.X + 60, s.Y)
		local lo, hi = ap.depth[1], ap.depth[2]
		band.Position = UDim2.new(0, 0, lo, 0)
		band.Size = UDim2.new(1, 0, hi - lo, 0)

		if pushing then
			depth = depth + dt * (0.32 + 0.42 * depth)
			-- 사각사각: 깊을수록 빨라짐
			tickT = tickT - dt
			if tickT <= 0 then
				Sfx.play("tap", 0.08 + depth * 0.15, 2.4 + depth)
				tickT = 0.22 - 0.15 * depth
			end
			if depth >= 1 then
				depth = 1
				judge()
				return
			end
		end
		fill.Size = UDim2.new(1, 0, depth, 0)
		local col = STEEL
		if depth > hi then
			col = Common.RED
		elseif depth >= lo then
			col = Common.GREEN
		end
		fill.BackgroundColor3 = col
		ringStroke.Color = pushing and col or PINK
		if active then
			-- 처음엔 피부 위에서 내려오다가 깊이만큼 들어감
			local ins = pushing and (depth * MAX_IN) or 0
			placeNeedle(active, tip, n, ins, 0)
		end
	end)
end

return Needle
