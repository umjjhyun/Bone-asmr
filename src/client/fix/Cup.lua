-- 2층 시술실: 부항
-- 1) 붙이기: 등에 표시된 자리를 탭 → 쪽 (컵이 붙고 살이 살짝 빨려 올라옴)
-- 2) 기다리기: 몇 초 그대로
-- 3) 떼기: 손가락/마우스로 컵 위를 쭉 드래그 → 지나가는 컵마다 뽁, 이어서 떼면 음이 올라가며 뾰보뵤보보복
--    떨어진 컵은 바닥으로 우수수 굴러 떨어짐
--
-- 장면(컵/소리)은 Scene. Cup.run = 시술하는 사람(입력 + ctx.relay), Cup.mirror = 누워 있는 플레이어 환자 화면

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Util = require(script.Parent.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
local Common = require(script.Parent:WaitForChild("Common"))
local new = Util.new

local Cup = {}
Cup.title = "부항"
Cup.hint = "표시된 자리 탭 · 부항 붙이기"

local GLASS = Color3.fromRGB(205, 232, 244)
local MARK = Color3.fromRGB(226, 116, 128)
local SPOT = Color3.fromRGB(255, 190, 200)
local HIT = 44 -- 탭/드래그 허용 반경(px)
local WAIT = 4.5 -- 붙이고 기다리는 시간
local SYLL = { "뾰", "보", "뵤", "보", "보", "보", "복", "뽁" }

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

-- 원기둥(X 축)이 n 방향을 보게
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
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

-- 등 위 자리 (UpperTorso 기준, 엎드려서 등 = 몸의 +Z)
local function spotsFor(count)
	local list = {}
	if count >= 8 then
		for _, y in ipairs({ 0.5, -0.4 }) do
			for _, x in ipairs({ -0.78, -0.28, 0.28, 0.78 }) do
				table.insert(list, Vector2.new(x, y))
			end
		end
	else
		for _, y in ipairs({ 0.55, 0, -0.55 }) do
			for _, x in ipairs({ -0.5, 0.5 }) do
				table.insert(list, Vector2.new(x, y))
			end
		end
	end
	return list
end

----------------------------------------------------------------
-- 장면
----------------------------------------------------------------
local Scene = {}
Scene.__index = Scene

function Scene.new(ctx)
	local self = setmetatable({}, Scene)
	self.ctx = ctx
	self.hud = ctx.hud
	self.patient = ctx.patient
	self.torso = ctx.patient.model:FindFirstChild("UpperTorso")
	self.spots = spotsFor(ctx.patient.data.cups or 6)
	self.size = self.torso and self.torso.Size or Vector3.new(2, 1.6, 1)
	self.CUP = math.min(0.48, self.size.X * 0.22)
	self.folder = Instance.new("Folder")
	self.folder.Name = "Cups"
	self.folder.Parent = workspace
	self.cups = {}
	return self
end

function Scene:surface(k)
	local s = self.spots[k]
	local torso = self.torso
	if not torso then
		return self.patient:painPosition(), Vector3.new(0, 1, 0)
	end
	local size = self.size
	local pos = torso.CFrame:PointToWorldSpace(Vector3.new(s.X * size.X * 0.5, s.Y * size.Y * 0.5, size.Z * 0.5))
	return pos, -torso.CFrame.LookVector
end

-- 등을 위에서 내려다봄 (머리 쪽이 화면 위)
function Scene:camera()
	local torso = self.torso
	if torso then
		local back = -torso.CFrame.LookVector
		local cam = torso.Position + back * 5.2 - torso.CFrame.UpVector * 0.6
		self.ctx.cam.moveTo(CFrame.lookAt(cam, torso.Position, torso.CFrame.UpVector), 0.8)
	end
end

function Scene:place(k)
	if self.cups[k] then
		return
	end
	local CUP = self.CUP
	local pos, n = self:surface(k)
	local c = {}
	c.mark = newPart(self.folder, {
		Name = "CupMark",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.02, CUP * 0.95, CUP * 0.95),
		Color = MARK,
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
	})
	c.mark.CFrame = alongCFrame(pos + n * 0.012, n)
	c.dome = newPart(self.folder, {
		Name = "CupDome",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(CUP * 0.8, CUP * 0.8, CUP * 0.8),
		Color = self.torso and self.torso.Color or Color3.fromRGB(230, 180, 150),
		Material = Enum.Material.SmoothPlastic,
	})
	c.dome.CFrame = CFrame.new(pos - n * CUP * 0.3)
	c.glass = newPart(self.folder, {
		Name = "CupGlass",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(CUP * 1.05, CUP, CUP),
		Color = GLASS,
		Material = Enum.Material.Glass,
		Transparency = 0.45,
		Reflectance = 0.15,
	})
	-- 위에서 떨어지듯 붙음
	c.glass.CFrame = alongCFrame(pos + n * (CUP * 0.52 + 0.4), n)
	Util.tween(c.glass, 0.12, { CFrame = alongCFrame(pos + n * CUP * 0.52, n) })
	Util.tween(c.dome, 0.5, { CFrame = CFrame.new(pos - n * CUP * 0.08) })
	c.pos, c.n = pos, n
	self.cups[k] = c
	Sfx.play("cupon", 0.8, 0.95 + math.random() * 0.12)
	self.hud.popText("쪽", screenOf(pos) + Vector2.new(0, -40), Color3.fromRGB(255, 226, 236), 26)
end

-- 기다리는 동안 컵 안쪽이 점점 붉게 (만화풍)
function Scene:redden(dt)
	for _, c in pairs(self.cups) do
		if c.dome and c.dome.Parent then
			c.dome.Color = c.dome.Color:Lerp(Color3.fromRGB(226, 120, 130), dt * 0.35)
		end
	end
end

function Scene:waitDone()
	Sfx.play("voice", 0.7, 0.95 + math.random() * 0.1)
	self.hud.showBubble(nil, "어흐~ 시원하다…", "Ahh, that's nice…")
	Sfx.play("chime", 0.5, 1.2)
end

-- 뽁: 컵이 튀어 올라 바닥으로 떨어짐. last = 마지막 컵
function Scene:pop(k, combo, last)
	local c = self.cups[k]
	if not c or c.off then
		return
	end
	c.off = true
	local pitch = 0.85 + math.min(combo - 1, 8) * 0.07 + (math.random() - 0.5) * 0.06
	Sfx.play("cupoff", 0.9, pitch)
	local syl = last and "복!" or SYLL[math.min(combo, #SYLL)]
	self.hud.popText(syl, screenOf(c.pos) + Vector2.new(0, -46), Color3.new(1, 1, 1), 30 + math.min(combo, 6) * 3)
	Common.burst(c.pos + c.n * 0.2, Color3.fromRGB(230, 245, 255), 5)
	self.ctx.cam.shake(0.12 + math.min(combo, 6) * 0.03)
	-- 살이 내려가고 자국(만화풍 동그라미)이 남았다가 천천히 사라짐
	c.dome:Destroy()
	c.mark.Transparency = 0.25
	Util.tween(c.mark, 3, { Transparency = 1 })
	-- 컵: 물리로 튀어 나감
	local g = c.glass
	g.Anchored = false
	g.CanCollide = true
	g.CanTouch = true
	local side = Vector3.new((math.random() - 0.5) * 2, 0, (math.random() - 0.5) * 2)
	g.AssemblyLinearVelocity = c.n * (10 + math.random() * 6) + side * 7
	g.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 30
	local hits = 0
	local model = self.patient.model
	local folder = self.folder
	g.Touched:Connect(function(other)
		if hits < 2 and not other:IsDescendantOf(model) and other.Parent ~= folder then
			hits = hits + 1
			Sfx.play("clink", 0.35 / hits, 0.9 + math.random() * 0.3)
		end
	end)
	task.delay(3.5, function()
		if g.Parent then
			g:Destroy()
		end
	end)
end

function Scene:finish(allAtOnce)
	task.delay(0.4, function()
		if allAtOnce then
			local at = self.torso and self.torso.Position or self.patient:painPosition()
			self.hud.popText("한 번에 우수수!", screenOf(at) + Vector2.new(0, -110), Common.GREEN, 34)
		end
		Sfx.play("voice", 0.8, 0.95 + math.random() * 0.1)
	end)
end

function Scene:destroy()
	local folder = self.folder
	-- 떨어지는 컵이 다 굴러갈 때까지 조금 두었다가 치움
	task.delay(4, function()
		folder:Destroy()
	end)
end

----------------------------------------------------------------
-- 시술하는 사람 화면
----------------------------------------------------------------
function Cup.run(ctx)
	local fx = Common.new(ctx)
	local hud, stats = ctx.hud, ctx.stats
	local scene = Scene.new(ctx)
	local spots = scene.spots
	local relay = ctx.relay or function() end
	fx:track(function()
		scene:destroy()
	end)
	scene:camera()

	local layer = hud.fxLayer()
	local marks = {}
	for k = 1, #spots do
		marks[k] = fx:track(new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(34, 34),
			BackgroundTransparency = 1,
			ZIndex = 11,
			Parent = layer,
		}, { Util.round(), Util.stroke(SPOT, 2.5, 0.1) }))
	end

	local phase = "place" -- place | wait | pull | done
	local placed, popped = 0, 0
	local combo, lastPop, bestCombo = 0, 0, 0
	local t0 = 0
	local dragging = false

	local function status()
		if phase == "place" then
			hud.setStatus("부항 " .. placed .. " / " .. #spots, Color3.fromRGB(255, 210, 220))
		elseif phase == "wait" then
			hud.setStatus("그대로 두기…", Color3.fromRGB(255, 210, 220))
		else
			hud.setStatus("뗀 부항 " .. popped .. " / " .. #spots, Color3.fromRGB(255, 210, 220))
		end
	end
	status()

	local function pop(k)
		local c = scene.cups[k]
		if not c or c.off then
			return
		end
		popped = popped + 1
		local now = os.clock()
		if now - lastPop < 0.35 then
			combo = combo + 1
		else
			combo = 1
		end
		lastPop = now
		bestCombo = math.max(bestCombo, combo)
		local last = popped == #spots
		relay("pop", k, combo, last)
		scene:pop(k, combo, last)
		status()
		if last then
			phase = "done"
			fx.locked = true
			local all = bestCombo >= #spots
			if all then
				stats.perfect = stats.perfect + 2
			end
			relay("finish", all)
			scene:finish(all)
			task.delay(2, function()
				fx:cleanup()
				ctx.onDone()
			end)
		end
	end

	local function startWait()
		phase = "wait"
		status()
		hud.setHint("그대로 " .. WAIT .. "초")
		relay("wait")
		task.spawn(function()
			local t = 0
			while t < WAIT and phase == "wait" do
				local dt = task.wait()
				t = t + dt
				scene:redden(dt)
				hud.setStatus(string.format("그대로 두기 · %.1f", math.max(0, WAIT - t)), Color3.fromRGB(255, 210, 220))
			end
			if phase ~= "wait" then
				return
			end
			relay("pull")
			scene:waitDone()
			phase = "pull"
			status()
			hud.setHint("부항 위를 쭉 드래그 · 한 번에 떼기")
		end)
	end

	local function tryPlace(p)
		for k = 1, #spots do
			if not scene.cups[k] then
				local s = screenOf((scene:surface(k)))
				if (p - s).Magnitude <= HIT then
					relay("place", k)
					scene:place(k)
					marks[k].Visible = false
					placed = placed + 1
					stats.perfect = stats.perfect + 1
					status()
					if placed == #spots then
						task.delay(0.4, startWait)
					end
					return
				end
			end
		end
		hud.popText("자리 아님", p + Vector2.new(0, -30), Color3.fromRGB(220, 220, 230), 20)
		Sfx.play("tap", 0.15, 0.8)
	end

	local function sweep(p)
		for k = 1, #spots do
			local c = scene.cups[k]
			if c and not c.off and (p - screenOf(c.pos)).Magnitude <= HIT then
				pop(k)
			end
		end
	end

	local lastP = nil
	-- 빠르게 드래그해도 사이에 있는 컵을 놓치지 않게 선분으로 훑음
	local function sweepLine(p)
		if lastP then
			local d = (p - lastP).Magnitude
			local steps = math.max(1, math.ceil(d / 12))
			for i = 1, steps do
				sweep(lastP:Lerp(p, i / steps))
			end
		else
			sweep(p)
		end
		lastP = p
	end

	fx:track(UserInputService.InputBegan:Connect(function(input, processed)
		if processed or fx.locked or not isPress(input) then
			return
		end
		local p = pointerOf(input)
		if phase == "place" then
			tryPlace(p)
		elseif phase == "pull" then
			dragging = true
			lastP = nil
			sweepLine(p)
		end
	end))
	fx:track(UserInputService.InputChanged:Connect(function(input)
		if dragging and phase == "pull" and isMove(input) then
			sweepLine(pointerOf(input))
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
		local pulse = 34 + math.sin(t0 * 6) * 4
		for k = 1, #spots do
			if marks[k].Visible then
				local s = screenOf((scene:surface(k)))
				marks[k].Position = UDim2.fromOffset(s.X, s.Y)
				marks[k].Size = UDim2.fromOffset(pulse, pulse)
			end
		end
	end)
end

----------------------------------------------------------------
-- 누워 있는 플레이어 환자 화면
----------------------------------------------------------------
function Cup.mirror(ctx)
	local scene = Scene.new(ctx)
	scene:camera()
	local waiting = false
	local m = {}
	function m.event(kind, a, b, c)
		if kind == "place" then
			scene:place(a)
		elseif kind == "wait" then
			waiting = true
			task.spawn(function()
				while waiting do
					scene:redden(task.wait())
				end
			end)
		elseif kind == "pull" then
			waiting = false
			scene:waitDone()
		elseif kind == "pop" then
			scene:pop(a, b or 1, c)
		elseif kind == "finish" then
			scene:finish(a)
		end
	end
	function m.destroy()
		waiting = false
		scene:destroy()
	end
	return m
end

return Cup
