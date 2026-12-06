-- 교정 미니게임 공통 부분: 판정(완벽/약함/스윽/아야), 뼈소리 수집, 상태 표시, 입력, 정리
-- 새 교정 방식은 이걸 써서 "언제 탭했는지"만 판정하면 됨:
--   local fx = Common.new(ctx)
--   fx:onTap(function() ... fx:judge("perfect" | "soft" | "weak" | "hurt" | "miss") end)
--   fx:onRender(function(dt) ... UI 갱신 ... end)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(script.Parent.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))

local Common = {}
Common.__index = Common

Common.GREEN = Color3.fromRGB(80, 220, 120)
Common.YELLOW = Color3.fromRGB(255, 214, 102)
Common.RED = Color3.fromRGB(240, 80, 70)
Common.PAPER = Color3.fromRGB(252, 247, 236)
Common.INK = Color3.fromRGB(50, 40, 34)

-- 3D 파티클(뼈가루 같은 반짝임) 한 번 터뜨리기
function Common.burst(position, color, count)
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

function Common.new(ctx)
	local self = setmetatable({}, Common)
	self.ctx = ctx
	self.hud = ctx.hud
	self.cam = ctx.cam
	self.patient = ctx.patient
	self.stats = ctx.stats
	self.stats.collected = self.stats.collected or {}
	self.locked = false
	self.conns = {}
	self.guis = {}
	self.cleanups = {}
	self.streak = 0 -- 연속 완벽 횟수 (난이도 올리기용)
	self:updateStatus()
	return self
end

function Common:screenPoint()
	local camera = workspace.CurrentCamera
	local p = camera:WorldToViewportPoint(self.patient:painPosition())
	return Vector2.new(p.X, p.Y)
end

function Common:textPos()
	return self:screenPoint() + Vector2.new(0, -110)
end

function Common:updateStatus()
	local p = self.patient
	local align = math.floor((1 - p.theta / (Config.TH0 * 1.2)) * 100 + 0.5)
	self.hud.setStatus(
		string.format("뼈 틀어짐 %.1f°  ·  정렬 %d%%", p.theta, Util.clamp(align, 0, 100)),
		p.theta < 6 and Color3.fromRGB(120, 240, 150) or Color3.fromRGB(255, 210, 150)
	)
end

-- 정리할 것 등록
function Common:track(thing)
	if typeof(thing) == "RBXScriptConnection" then
		table.insert(self.conns, thing)
	elseif typeof(thing) == "function" then
		table.insert(self.cleanups, thing)
	else
		table.insert(self.guis, thing)
	end
	return thing
end

function Common:cleanup()
	for _, c in ipairs(self.conns) do
		c:Disconnect()
	end
	for _, g in ipairs(self.guis) do
		g:Destroy()
	end
	for _, f in ipairs(self.cleanups) do
		pcall(f)
	end
	self.conns, self.guis, self.cleanups = {}, {}, {}
	self.hud.setStatus(nil)
end

-- 매 프레임 (관절 모양 갱신 포함). 완치되면 미니게임 UI 는 숨김
function Common:onRender(fn)
	self:track(RunService.RenderStepped:Connect(function(dt)
		self.patient:updatePose(dt)
		if not self.locked then
			fn(dt)
		end
	end))
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.Space
end

-- 탭(클릭/터치/스페이스). onUp 은 뗐을 때 (꾹 누르기용)
function Common:onTap(onDown, onUp)
	self:track(UserInputService.InputBegan:Connect(function(input, processed)
		if processed or self.locked or not isPress(input) then
			return
		end
		onDown()
	end))
	if onUp then
		self:track(UserInputService.InputEnded:Connect(function(input)
			if isPress(input) then
				onUp()
			end
		end))
	end
end

----------------------------------------------------------------
-- 판정 결과 적용 (모든 미니게임 공통)
----------------------------------------------------------------
function Common:perfect(label)
	local p, stats = self.patient, self.stats
	p:setTheta(math.max(0, p.theta - Config.PERFECT_FIX))
	stats.perfect = stats.perfect + 1
	self.streak = self.streak + 1
	-- 이 환자만의 역동적인 뼈소리 (도감에 수집됨)
	local pool = Config.soundsForPatient(p.data)
	local bone = pool[math.random(1, #pool)]
	Sfx.play(bone.id, 1, 0.97 + math.random() * 0.06)
	stats.collected[bone.key] = true
	self.lastKey = bone.key
	self.cam.shake(1.1)
	self.hud.flash(0.55)
	self.hud.popText(Config.BoneKindName[bone.kind] .. "!", self:textPos(), Color3.new(1, 1, 1), 48)
	if label then
		self.hud.popText(label, self:textPos() + Vector2.new(0, 46), Common.GREEN, 22)
	end
	Common.burst(p:painPosition(), Color3.fromRGB(255, 243, 196), 26)
end

function Common:soft()
	local p, stats = self.patient, self.stats
	p:setTheta(math.max(0, p.theta - Config.SOFT_FIX))
	stats.soft = stats.soft + 1
	self.streak = 0
	-- 가벼운 뚝/딱 (BoneSounds 앞쪽 6개)
	local light = Config.BoneSounds[math.random(1, 6)]
	Sfx.play(light.id, 0.55, 1.05 + math.random() * 0.1)
	self.cam.shake(0.45)
	self.hud.popText(Config.BoneKindName[light.kind], self:textPos(), Common.YELLOW, 32)
	Common.burst(p:painPosition(), Common.YELLOW, 8)
end

function Common:weak(text)
	self.streak = 0
	Sfx.play("tap", 0.3)
	self.hud.popText(text or "스윽…", self:textPos(), Color3.fromRGB(207, 216, 224), 26)
end

function Common:hurt(text)
	local p, stats = self.patient, self.stats
	p:setTheta(math.min(Config.TH0 * 1.2, p.theta + Config.OVER_PENALTY))
	stats.hurt = stats.hurt + 1
	self.streak = 0
	self.cam.shake(0.9)
	Sfx.play("hurt", 0.9)
	self.hud.popText(text or "아야!!", self:textPos(), Color3.fromRGB(255, 122, 106), 42)
	self.hud.flash(0.35, Color3.fromRGB(255, 60, 50))
	Common.burst(p:painPosition(), Color3.fromRGB(255, 122, 106), 10)
	p:flinch()
	if self.ctx.onHurt then
		self.ctx.onHurt()
	end
end

-- q: "perfect" | "soft" | "weak" | "hurt" | "miss"
function Common:judge(q, label)
	if self.locked then
		return
	end
	self.lastKey = nil
	if q == "perfect" then
		self:perfect(label)
	elseif q == "soft" then
		self:soft()
	elseif q == "hurt" then
		self:hurt()
	elseif q == "miss" then
		self.streak = 0
		self.hud.popText("놓침!", self:textPos(), Color3.fromRGB(200, 200, 210), 26)
	else
		self:weak()
	end
	-- 멀티: 다른 플레이어(누운 환자)에게 같은 효과를 보내기 위해
	if self.ctx.onFx then
		pcall(self.ctx.onFx, q, self.lastKey, self.patient.theta)
	end
	self:checkDone()
end

function Common:checkDone()
	self:updateStatus()
	local p = self.patient
	if p.theta <= Config.CURED_AT and not self.locked then
		self.locked = true
		p:setTheta(0)
		self:updateStatus()
		for _, g in ipairs(self.guis) do
			if g:IsA("GuiObject") then
				g.Visible = false
			end
		end
		task.delay(0.35, function()
			Sfx.play("chime", 0.7)
		end)
		task.delay(1.3, function()
			self:cleanup()
			self.ctx.onDone()
		end)
	end
end

-- 판정 등급을 색으로 (UI 구간 표시용)
function Common.zoneColor(q)
	if q == "perfect" then
		return Common.GREEN
	elseif q == "soft" then
		return Common.YELLOW
	elseif q == "hurt" then
		return Common.RED
	end
	return Color3.fromRGB(200, 200, 205)
end

-- 공통 패널 (반투명 종이)
function Common.panel(parent, props)
	local f = Util.new("Frame", {
		AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5),
		Position = props.Position,
		Size = props.Size,
		BackgroundColor3 = Common.PAPER,
		BackgroundTransparency = props.Transparency or 0.08,
		ZIndex = 10,
		Parent = parent,
	}, {
		Util.corner(16),
		Util.stroke(Common.INK, 3),
	})
	if props.Title then
		Util.new("TextLabel", {
			Position = UDim2.new(0, 0, 0, 6),
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			Text = props.Title,
			Font = Enum.Font.GothamBold,
			TextSize = 15,
			TextColor3 = Common.INK,
			ZIndex = 11,
			Parent = f,
		})
	end
	return f
end

return Common
