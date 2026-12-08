-- 내 화면에만 있는 환자들 관리: 줄 세우기, 침대에 눕히기, 관절 틀어짐 표시

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Players = game:GetService("Players")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local InjuryPose = require(script.Parent:WaitForChild("InjuryPose"))
local L = Config.Layout

local PatientCtl = {}
PatientCtl.__index = PatientCtl

local folder = nil

-- 의사가 맡은 한의원 배치 (멀티: 한의원이 3곳)
function PatientCtl.setLayout(layout)
	L = layout
end

local function standHeight(model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if hum and root then
		return hum.HipHeight + root.Size.Y / 2
	end
	return 3
end

-- 이름이 같은 다른 종류(Attachment, 제약 등)가 아닌 진짜 Motor6D 를 찾는다
function PatientCtl.findMotor(model, part, name)
	if part then
		for _, c in ipairs(part:GetChildren()) do
			if (c:IsA("Motor6D") or c:IsA("AnimationConstraint")) and c.Name == name then
				return c
			end
		end
	end
	for _, d in ipairs(model:GetDescendants()) do
		if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and d.Name == name then
			return d
		end
	end
	-- 이름이 달라도 이 부위를 움직이는 Motor6D 면 사용
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part1 == part then
			return d
		end
	end
	return nil
end

-- 템플릿에서 환자 하나 만들기
function PatientCtl.spawn(index, layout)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "MyPatients"
		folder.Parent = workspace
	end
	local templates = ReplicatedStorage:WaitForChild("PatientTemplates")
	local template = templates:WaitForChild("Patient" .. index, 10)
	if not template then
		warn("[BoneASMR] 환자 템플릿이 없어요:", index)
		return nil
	end
	local model = template:Clone()
	local root = model:FindFirstChild("HumanoidRootPart")
	root.Anchored = true
	local hum = model:FindFirstChildOfClass("Humanoid")
	-- 상태머신을 꺼서 혼자 일어나거나 넘어지지 않게
	pcall(function()
		hum.EvaluateStateMachine = false
	end)
	hum.PlatformStand = true

	local self = setmetatable({}, PatientCtl)
	self.L = layout
	self.index = index
	self.data = Config.patientData(index)
	self.model = model
	self.root = root
	self.humanoid = hum
	self.height = standHeight(model)
	self.theta = 0
	self.shownTheta = 0
	self.moveToken = 0

	local j = self.data.joint
	local part = model:FindFirstChild(j.part)
	self.painPart = part
	self.painAttachment = part and part:FindFirstChild(j.attachment)
	self.motor = PatientCtl.findMotor(model, part, j.motor)
	if self.motor then
		pcall(function()
			self.motorC0 = self.motor.C0
		end)
		self.motorC0 = self.motorC0 or CFrame.new()
	else
		warn("[BoneASMR] 관절을 못 찾음:", j.motor)
	end
	model.Parent = folder
	return self
end

-- 진짜 플레이어 캐릭터를 환자로 다루기 (서버가 이미 침대에 눕혀 둠)
function PatientCtl.fromCharacter(char, data)
	local self = setmetatable({}, PatientCtl)
	self.isPlayer = true
	self.player = Players:GetPlayerFromCharacter(char)
	self.data = data
	self.model = char
	self.root = char:FindFirstChild("HumanoidRootPart")
	self.humanoid = char:FindFirstChildOfClass("Humanoid")
	self.theta = 0
	self.shownTheta = 0
	self.moveToken = 0
	local j = data.joint
	local part = char:FindFirstChild(j.part)
	self.painPart = part
	self.painAttachment = part and part:FindFirstChild(j.attachment)
	return self
end

-- 줄 선 위치 (서 있는 자세, 침대 쪽을 봄)
function PatientCtl:standAt(pos)
	local p = pos + Vector3.new(0, self.height, 0)
	return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
end

-- 여러 지점을 따라 걷기 (통통 튀는 걸음). onDone 은 도착하면
function PatientCtl:walkPath(points, speed, onDone)
	self.moveToken = self.moveToken + 1
	local token = self.moveToken
	task.spawn(function()
		local cur = self.model:GetPivot()
		for _, pt in ipairs(points) do
			local target = Vector3.new(pt.X, pt.Y + self.height, pt.Z)
			local from = cur.Position
			local flat = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
			local dur = math.max(0.2, flat.Magnitude / (speed or 8))
			local look = flat.Magnitude > 0.05 and CFrame.lookAt(from, from + flat) or cur
			local t = 0
			while t < dur do
				t = t + RunService.Heartbeat:Wait()
				if token ~= self.moveToken or not self.model.Parent then
					return
				end
				local a = math.min(1, t / dur)
				local bob = math.abs(math.sin(t * 9)) * 0.25
				self.model:PivotTo(CFrame.new(from:Lerp(target, a) + Vector3.new(0, bob, 0)) * look.Rotation)
			end
			cur = CFrame.new(target) * look.Rotation
			self.model:PivotTo(cur)
		end
		if onDone then
			onDone()
		end
	end)
end

-- 어떤 지점을 바라보며 서 있기
function PatientCtl:standFacing(pos, lookAt)
	self.moveToken = self.moveToken + 1
	local p = pos + Vector3.new(0, self.height, 0)
	local f = Vector3.new(lookAt.X, p.Y, lookAt.Z)
	self.model:PivotTo(CFrame.lookAt(p, f))
end

function PatientCtl:placeInQueue(slot, instant)
	local target = self:standAt(L.queue[slot])
	self.moveToken = self.moveToken + 1
	local token = self.moveToken
	if instant then
		self.model:PivotTo(target)
		return
	end
	-- 걸어가는 것처럼 살짝 통통 튀며 이동
	local start = self.model:GetPivot()
	task.spawn(function()
		local t = 0
		local dur = 0.9
		while t < dur do
			t = t + RunService.Heartbeat:Wait()
			if token ~= self.moveToken or not self.model.Parent then
				return
			end
			local a = math.min(1, t / dur)
			local bob = math.abs(math.sin(a * math.pi * 4)) * 0.25
			self.model:PivotTo(start:Lerp(target, a) + Vector3.new(0, bob, 0))
		end
		self.model:PivotTo(target)
	end)
end

-- 침대에 눕히기: 얼굴은 위(+y), 머리는 베개 쪽(+x)
function PatientCtl:layOnBed()
	if self.isPlayer then
		return
	end
	self.moveToken = self.moveToken + 1
	local LL = self.L or L
	local c = LL.bedCenter
	local top = c.Y + LL.bedSize.Y
	local pos = Vector3.new(c.X + 0.4, top + 0.55, c.Z)
	if self.data and self.data.prone then
		-- 엎드림 (등이 위)
		self.model:PivotTo(CFrame.lookAt(pos, pos - Vector3.new(0, 1, 0), Vector3.new(1, 0, 0)))
	else
		self.model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(0, 1, 0), Vector3.new(1, 0, 0)))
	end
	self.humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
end

function PatientCtl:painPosition()
	if self.painAttachment then
		return self.painAttachment.WorldPosition
	elseif self.painPart then
		return self.painPart.Position
	end
	return self.root.Position
end

-- 관절 틀어짐 표시 (도). 보기 좋게 조금 과장해서 보여줌
function PatientCtl:setTheta(deg)
	self.theta = deg
end

function PatientCtl:updatePose(dt)
	if self.isPlayer then
		-- 플레이어 아바타는 InjuryPose 가 매 프레임 꺾어 줌. 여기선 각도만 넘김
		self.shownTheta = self.shownTheta + (self.theta - self.shownTheta) * math.min(1, dt * 10)
		InjuryPose.setOverride(self.player, self.shownTheta)
		return
	end
	if not self.motor then
		return
	end
	self.shownTheta = self.shownTheta + (self.theta - self.shownTheta) * math.min(1, dt * 10)
	local r = math.rad(self.shownTheta * 1.6)
	local axis = self.data.joint.axis
	local rot
	if axis == "X" then
		rot = CFrame.Angles(r, 0, 0)
	elseif axis == "Y" then
		rot = CFrame.Angles(0, r, 0)
	else
		rot = CFrame.Angles(0, 0, r)
	end
	-- 새 아바타 관절에서는 C0 가 읽기 전용일 수 있어서 Transform 으로 대신 꺾음
	-- 둘 다 안 되면 관절 표시만 끄고 게임은 계속 진행
	if self.poseMode ~= "transform" then
		local ok = pcall(function()
			self.motor.C0 = self.motorC0 * rot
		end)
		if ok then
			return
		end
		self.poseMode = "transform"
	end
	local ok2 = pcall(function()
		self.motor.Transform = rot
	end)
	if not ok2 then
		self.motor = nil
	end
end

-- 아파서 움찔
function PatientCtl:flinch()
	if self.isPlayer then
		return
	end
	local base = self.model:GetPivot()
	task.spawn(function()
		for i = 1, 6 do
			local k = (6 - i) / 6
			self.model:PivotTo(base * CFrame.new(math.random(-10, 10) / 100 * k, 0, math.random(-10, 10) / 100 * k))
			task.wait(0.03)
		end
		self.model:PivotTo(base)
	end)
end

function PatientCtl:destroy()
	self.moveToken = self.moveToken + 1
	if self.isPlayer then
		return
	end
	if self.model then
		self.model:Destroy()
	end
end

return PatientCtl
