-- 내 화면에만 있는 환자들 관리: 줄 세우기, 침대에 눕히기, 관절 틀어짐 표시

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local L = Config.Layout

local PatientCtl = {}
PatientCtl.__index = PatientCtl

local folder = nil

local function standHeight(model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if hum and root then
		return hum.HipHeight + root.Size.Y / 2
	end
	return 3
end

-- 템플릿에서 환자 하나 만들기
function PatientCtl.spawn(index)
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
	self.index = index
	self.data = Config.Patients[index]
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
	self.motor = part and part:FindFirstChild(j.motor)
	if self.motor then
		self.motorC0 = self.motor.C0
	end
	model.Parent = folder
	return self
end

-- 줄 선 위치 (서 있는 자세, 침대 쪽을 봄)
function PatientCtl:standAt(pos)
	local p = pos + Vector3.new(0, self.height, 0)
	return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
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
	self.moveToken = self.moveToken + 1
	local c = L.bedCenter
	local top = c.Y + L.bedSize.Y
	local pos = Vector3.new(c.X + 0.4, top + 0.55, c.Z)
	self.model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(0, 1, 0), Vector3.new(1, 0, 0)))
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
	self.motor.C0 = self.motorC0 * rot
end

-- 아파서 움찔
function PatientCtl:flinch()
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
	if self.model then
		self.model:Destroy()
	end
end

return PatientCtl
