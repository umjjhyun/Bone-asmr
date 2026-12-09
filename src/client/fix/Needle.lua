-- 2층 시술실: 미용침 — 얼굴(바로 누움) 또는 목/등/허리(엎드림) 경혈에 침 놓기
-- 반짝이는 경혈을 꾹 누르면 침이 들어감 → 깊이 게이지 초록 칸에서 떼기
-- 초록 = 정확 / 덜 들어감 = 얕음(그대로 둠) / 너무 깊음 = 따끔(다시)
-- 침을 다 놓으면 15초 그대로 두었다가 하나씩 뽑고 끝 (침은 돌지 않음)
--
-- 장면(침 모양/소리)은 Scene 에 모아 둠. 시술하는 사람은 Needle.run (입력 + ctx.relay 로 알림),
-- 누워 있는 플레이어 환자 화면은 Needle.mirror 가 같은 알림을 받아 똑같이 보여줌

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(script.Parent.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
local Common = require(script.Parent:WaitForChild("Common"))
local new = Util.new

local Needle = {}
Needle.title = "침 놓기"
Needle.hint = "반짝이는 경혈을 꾹 · 초록 칸에서 떼기"

local PINK = Color3.fromRGB(255, 150, 200)
local STAY = 15 -- 다 놓고 꽂아 두는 시간(초)
local GOLD = Color3.fromRGB(230, 190, 90)
local STEEL = Color3.fromRGB(226, 228, 234)
local PUSH = Color3.fromRGB(90, 160, 255) -- 초록 전까지 들어가는 중
local GAUGE_H = 130
local HIT_RADIUS = 46 -- 경혈 누르기 허용 범위(px)
local SHAFT = 0.9 -- 침 길이(stud)
local MAX_IN = 0.32 -- 끝까지 들어갔을 때 깊이(stud)

local function grow(depth, dt)
	return depth + dt * (0.32 + 0.42 * depth)
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function pointerOf(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		local inset = GuiService:GetGuiInset()
		return Vector2.new(input.Position.X, input.Position.Y) + inset
	end
	return UserInputService:GetMouseLocation()
end

local function screenOf(world)
	local p = workspace.CurrentCamera:WorldToViewportPoint(world)
	return Vector2.new(p.X, p.Y)
end

-- 경혈 위치와 바깥 방향. 앞면 = 파트의 -Z
-- 얼굴: 머리 앞면(둥글게) / ap.part 가 있으면 그 파트의 뒷면 (머리 뒤는 둥글게, 몸통은 평평)
local function pointWorld(part, ap)
	local s = part.Size
	local back = ap.part ~= nil
	local side = back and 1 or -1
	if part.Name == "Head" then
		local k = math.sqrt(math.max(0.2, 1 - (ap.x * 0.75) ^ 2 - (ap.y * 0.45) ^ 2))
		local localPos = Vector3.new(ap.x * s.X * 0.42, ap.y * s.Y * 0.4, side * s.Z * 0.5 * k)
		local tip = part.CFrame:PointToWorldSpace(localPos)
		local front = part.CFrame.LookVector * -side
		-- 바깥 방향: 머리 중심에서 경혈 쪽 + 정면(뒤통수)을 섞음
		return tip, (tip - part.Position).Unit:Lerp(front, 0.5).Unit
	end
	local localPos = Vector3.new(ap.x * s.X * 0.45, ap.y * s.Y * 0.48, side * s.Z * 0.5)
	return part.CFrame:PointToWorldSpace(localPos), part.CFrame.LookVector * -side
end

local function makeNeedle(folder)
	local function piece(name, size, color)
		return new("Part", {
			Name = name,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Size = size,
			Color = color,
			Material = Enum.Material.Metal,
			Reflectance = name == "NeedleShaft" and 0.3 or 0,
			Parent = folder,
		})
	end
	return {
		shaft = piece("NeedleShaft", Vector3.new(0.035, 0.035, SHAFT), STEEL),
		handle = piece("NeedleHandle", Vector3.new(0.09, 0.09, 0.28), GOLD),
	}
end

-- 침 위치: tip(피부 위 경혈), n(얼굴 바깥 방향), ins(들어간 깊이)
local function placeNeedle(nd, tip, n, ins, spin)
	local base = tip + n * (SHAFT * 0.5 - ins)
	local rot = CFrame.Angles(0, 0, spin or 0)
	nd.shaft.CFrame = CFrame.lookAt(base, base + n) * rot
	local top = tip + n * (SHAFT - ins + 0.14)
	nd.handle.CFrame = CFrame.lookAt(top, top + n) * rot
end

local function destroyNeedle(nd)
	if nd then
		nd.shaft:Destroy()
		nd.handle:Destroy()
	end
end

----------------------------------------------------------------
-- 장면: 침/소리/글자 (시술자 화면, 누운 환자 화면 공통)
----------------------------------------------------------------
local Scene = {}
Scene.__index = Scene

function Scene.new(ctx)
	local self = setmetatable({}, Scene)
	self.ctx = ctx
	self.hud = ctx.hud
	self.patient = ctx.patient
	self.model = ctx.patient.model
	self.head = self.model:FindFirstChild("Head")
	self.keys = ctx.patient.data.points or { "indang" }
	self.area = Config.NeedleAreas[ctx.patient.data.area or "face"] or Config.NeedleAreas.face
	self.folder = Instance.new("Folder")
	self.folder.Name = "Needles"
	self.folder.Parent = workspace
	self.placed = {}
	self.active = nil
	return self
end

function Scene:ap(k)
	return Config.Acupoints[self.keys[k]] or Config.Acupoints.indang
end

function Scene:tipAndNormal(k)
	local ap = self:ap(k)
	local part = self.model:FindFirstChild(ap.part or "Head")
	if not part then
		return self.patient:painPosition(), Vector3.new(0, 1, 0)
	end
	return pointWorld(part, ap)
end

-- 경혈들의 가운데와 평균 바깥 방향
function Scene:center()
	local sum, nsum = Vector3.zero, Vector3.zero
	for k = 1, #self.keys do
		local tip, n = self:tipAndNormal(k)
		sum = sum + tip
		nsum = nsum + n
	end
	local c = sum / math.max(1, #self.keys)
	local n = nsum.Magnitude > 0.01 and nsum.Unit or Vector3.new(0, 1, 0)
	return c, n
end

function Scene:textAt(k)
	return screenOf((self:tipAndNormal(k))) + Vector2.new(0, -70)
end

-- 침 놓는 자리 위에서 내려다보는 카메라 (머리 쪽이 화면 위)
function Scene:camera()
	local head = self.head
	if not head then
		return
	end
	if not self.area.prone then
		local n = head.CFrame.LookVector
		local camPos = head.Position + n * self.area.cam - head.CFrame.UpVector * 0.4
		self.ctx.cam.moveTo(CFrame.lookAt(camPos, head.Position, head.CFrame.UpVector), 0.8)
		return
	end
	local c, n = self:center()
	local up = head.Position - c
	up = up - n * up:Dot(n)
	if up.Magnitude < 0.05 then
		up = head.CFrame.UpVector
	end
	self.ctx.cam.moveTo(CFrame.lookAt(c + n * self.area.cam, c, up.Unit), 0.8)
end

function Scene:start(k)
	destroyNeedle(self.active)
	self.active = makeNeedle(self.folder)
	self.activeK = k
	self:show(0)
end

-- 들어가는 중인 침 표시
function Scene:show(depth)
	if self.active then
		local tip, n = self:tipAndNormal(self.activeK)
		placeNeedle(self.active, tip, n, depth * MAX_IN, 0)
	end
end

function Scene:cancel(k)
	destroyNeedle(self.active)
	self.active = nil
	Sfx.play("tap", 0.25, 1.6)
	self.hud.popText("안 들어감", self:textAt(k), Color3.fromRGB(207, 216, 224), 24)
end

function Scene:hurt(k)
	destroyNeedle(self.active)
	self.active = nil
	Sfx.play("hurt", 0.7, 1.15)
	self.ctx.cam.shake(0.5)
	self.hud.flash(0.3, Color3.fromRGB(255, 60, 50))
	self.hud.popText("따끔!", self:textAt(k), Color3.fromRGB(255, 122, 106), 38)
	self.patient:flinch()
end

-- 침이 꽂힌 채로 남음. q = "perfect" | "soft"
function Scene:place(k, depth, q)
	local tip, n = self:tipAndNormal(k)
	local nd = self.active or makeNeedle(self.folder)
	self.active = nil
	local p = { nd = nd, k = k, ins = depth * MAX_IN }
	table.insert(self.placed, p)
	placeNeedle(nd, tip, n, p.ins, 0)
	local ap = self:ap(k)
	if q == "perfect" then
		Sfx.play("tap", 0.6, 2.3)
		Sfx.play("chime", 0.45, 1.3 + #self.placed * 0.06)
		self.hud.popText("정확! " .. ap.name, self:textAt(k), Common.GREEN, 32)
		Common.burst(tip + n * 0.1, Color3.fromRGB(255, 220, 240), 12)
	else
		Sfx.play("tap", 0.4, 1.8)
		self.hud.popText("얕음", self:textAt(k), Common.YELLOW, 28)
	end
end

-- 꽂힌 침이 얼굴을 따라가게
function Scene:follow(spin)
	for _, p in ipairs(self.placed) do
		local tip, n = self:tipAndNormal(p.k)
		placeNeedle(p.nd, tip, n, p.ins, spin or 0)
	end
end

-- 다 놓음: 15초 그대로 → 하나씩 뽑기
function Scene:finish(onDone)
	local center = (self:center())
	self.hud.popText("침 놓기 끝", screenOf(center) + Vector2.new(0, -120), PINK, 34)
	task.spawn(function()
		-- 꽂힌 채로 가만히 15초 (돌리지 않음) → 뽑기
		local t = 0
		local shown = -1
		self.hud.setHint("그대로 " .. STAY .. "초")
		while t < STAY and not self.dead do
			t = t + task.wait()
			self:follow(0)
			local left = math.max(0, math.ceil(STAY - t))
			if left ~= shown then
				shown = left
				self.hud.setStatus("유침 · " .. left .. "초", PINK)
			end
		end
		if self.dead then
			return
		end
		self.hud.setHint(nil)
		for k, p in ipairs(self.placed) do
			Sfx.play("tap", 0.35, 2 + k * 0.05)
			destroyNeedle(p.nd)
			task.wait(0.12)
		end
		self.placed = {}
		Common.burst(center + Vector3.new(0, 0.3, 0), Color3.fromRGB(255, 220, 240), 30)
		Sfx.play("chime", 0.8, 1.25)
		self.hud.flash(0.3, Color3.fromRGB(255, 220, 240))
		task.wait(1)
		if onDone then
			onDone()
		end
	end)
end

function Scene:destroy()
	self.dead = true
	destroyNeedle(self.active)
	self.folder:Destroy()
end

----------------------------------------------------------------
-- 시술하는 사람 화면
----------------------------------------------------------------
function Needle.run(ctx)
	local fx = Common.new(ctx)
	local stats = ctx.stats
	local hud = ctx.hud
	local scene = Scene.new(ctx)
	local keys = scene.keys
	local relay = ctx.relay or function() end
	fx:track(function()
		scene:destroy()
	end)
	scene:camera()

	local layer = hud.fxLayer()
	-- 경혈 점들 (다음 차례는 반짝이는 링)
	local dots = {}
	for k = 1, #keys do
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
	-- 깊이 게이지 (위에서 아래로 채워짐, 초록 칸 = 알맞은 깊이)
	local gauge = fx:track(Common.panel(layer, {
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(30, GAUGE_H + 12),
		Transparency = 0.15,
	}))
	local track = new("Frame", {
		Position = UDim2.fromOffset(9, 6),
		Size = UDim2.fromOffset(12, GAUGE_H),
		BackgroundColor3 = Color3.fromRGB(70, 62, 58),
		ZIndex = 11,
		Parent = gauge,
	}, { Util.corner(6) })
	-- 초록 칸: 바탕은 옅게, 테두리는 채움 위에도 보이게
	local bandBg = new("Frame", {
		BackgroundColor3 = Common.GREEN,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		ZIndex = 12,
		Parent = track,
	})
	local band = new("Frame", {
		BackgroundTransparency = 1,
		ZIndex = 14,
		Parent = track,
	}, { Util.stroke(Common.GREEN, 2, 0) })
	local fill = new("Frame", {
		BackgroundColor3 = PUSH,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		ZIndex = 13,
		Parent = track,
	}, { Util.corner(6) })

	local cur = 1 -- 지금 놓을 경혈
	local pushing = false
	local depth = 0
	local tickT = 0
	local t0 = 0

	local function status()
		hud.setStatus(
			string.format("침 %d/%d  ·  정확 %d", math.min(cur - 1, #keys), #keys, stats.perfect),
			Color3.fromRGB(255, 210, 230)
		)
	end
	status()

	local function finish()
		fx.locked = true
		for _, g in ipairs(fx.guis) do
			if g:IsA("GuiObject") then
				g.Visible = false
			end
		end
		hud.setHint(nil)
		relay("finish")
		scene:finish(function()
			fx:cleanup()
			ctx.onDone()
		end)
	end

	local function judge()
		pushing = false
		local ap = scene:ap(cur)
		local lo, hi = ap.depth[1], ap.depth[2]
		local d = depth
		depth = 0
		if d < lo * 0.5 then
			relay("cancel", cur)
			scene:cancel(cur)
			return
		end
		if d > hi then
			-- 너무 깊음: 따끔, 침 빼고 다시
			stats.hurt = stats.hurt + 1
			relay("hurt", cur)
			scene:hurt(cur)
			if ctx.onHurt then
				ctx.onHurt()
			end
			status()
			return
		end
		local q = d >= lo and "perfect" or "soft"
		if q == "perfect" then
			stats.perfect = stats.perfect + 1
		else
			stats.soft = stats.soft + 1
		end
		relay("place", cur, d, q)
		scene:place(cur, d, q)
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
		local tip = scene:tipAndNormal(cur)
		local dist = (pointerOf(input) - screenOf(tip)).Magnitude
		if dist > HIT_RADIUS then
			hud.popText("경혈 아님", pointerOf(input) + Vector2.new(0, -30), Color3.fromRGB(220, 220, 230), 20)
			Sfx.play("tap", 0.15, 0.8)
			return
		end
		pushing = true
		depth = 0
		tickT = 0
		relay("start", cur)
		scene:start(cur)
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
		scene:follow(0)
		for k = 1, #keys do
			if dots[k].Visible then
				local s = screenOf((scene:tipAndNormal(k)))
				dots[k].Position = UDim2.fromOffset(s.X, s.Y)
			end
		end
		local ap = scene:ap(cur)
		local s = screenOf((scene:tipAndNormal(cur)))
		local size = 40 * (1 + math.sin(t0 * 6) * 0.15)
		ring.Position = UDim2.fromOffset(s.X, s.Y)
		ring.Size = UDim2.fromOffset(size, size)
		nameLabel.Position = UDim2.fromOffset(s.X, s.Y - 26)
		nameLabel.Text = ap.name
		gauge.Position = UDim2.fromOffset(s.X + 60, s.Y)
		local lo, hi = ap.depth[1], ap.depth[2]
		bandBg.Position = UDim2.new(0, 0, lo, 0)
		bandBg.Size = UDim2.new(1, 0, hi - lo, 0)
		band.Position = bandBg.Position
		band.Size = bandBg.Size

		if pushing then
			depth = grow(depth, dt)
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
		local col = PUSH
		if depth > hi then
			col = Common.RED
		elseif depth >= lo then
			col = Common.GREEN
		end
		fill.BackgroundColor3 = col
		ringStroke.Color = pushing and col or PINK
		if pushing then
			scene:show(depth)
		end
	end)
end

----------------------------------------------------------------
-- 누워 있는 플레이어 환자 화면: 시술자의 알림대로 똑같이
----------------------------------------------------------------
function Needle.mirror(ctx)
	local scene = Scene.new(ctx)
	scene:camera()
	local depth, pushing, finished = 0, false, false
	local conn = RunService.RenderStepped:Connect(function(dt)
		if finished then
			return
		end
		scene:follow(0)
		if pushing then
			depth = math.min(1, grow(depth, dt))
			scene:show(depth)
		end
	end)
	local m = {}
	function m.event(kind, k, d, q)
		if kind == "start" then
			pushing, depth = true, 0
			scene:start(k)
		elseif kind == "cancel" then
			pushing = false
			scene:cancel(k)
		elseif kind == "hurt" then
			pushing = false
			scene:hurt(k)
		elseif kind == "place" then
			pushing = false
			scene:place(k, d or 0.4, q)
		elseif kind == "finish" then
			finished = true
			scene:finish()
		end
	end
	function m.destroy()
		conn:Disconnect()
		scene:destroy()
	end
	return m
end

return Needle
