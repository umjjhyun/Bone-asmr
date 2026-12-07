-- 환자 NPC(R15) 템플릿을 만들어 ReplicatedStorage.PatientTemplates 에 넣는다.
-- 클라이언트가 이 템플릿을 복제해서 자기 화면에서만 쓰는 구조
-- (1인용 → 나중에 여러 명이 해도 서로 환자가 겹치지 않음)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local PatientFactory = {}

local function addHair(model, color)
	local head = model:FindFirstChild("Head")
	if not head then
		return
	end
	local hair = Instance.new("Part")
	hair.Name = "Hair"
	hair.Size = Vector3.new(1, 1, 1)
	hair.Color = color
	hair.Material = Enum.Material.SmoothPlastic
	hair.CanCollide = false
	hair.Massless = true
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(1.3, 0.75, 1.3)
	mesh.Parent = hair
	hair.CFrame = head.CFrame * CFrame.new(0, head.Size.Y * 0.32, 0.08)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = hair
	weld.Parent = hair
	hair.Parent = model
end

local function makePatient(index, data)
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = data.skin
	desc.LeftArmColor = data.skin
	desc.RightArmColor = data.skin
	desc.TorsoColor = data.shirt
	desc.LeftLegColor = data.pants
	desc.RightLegColor = data.pants

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[BoneASMR] 환자 모델 생성 실패:", model)
		return nil
	end

	model.Name = "Patient" .. index
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayName = data.who
	humanoid.NameDisplayDistance = 14
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff

	local head = model:FindFirstChild("Head")
	if head and not head:FindFirstChildOfClass("Decal") then
		local face = Instance.new("Decal")
		face.Name = "face"
		face.Texture = "rbxasset://textures/face.png"
		face.Face = Enum.NormalId.Front
		face.Parent = head
	end
	addHair(model, data.hair)

	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
		end
	end
	model:SetAttribute("PatientIndex", index)
	return model
end

function PatientFactory.build()
	local folder = ReplicatedStorage:FindFirstChild("PatientTemplates")
	if folder then
		folder:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "PatientTemplates"

	for i, data in ipairs(Config.Patients) do
		local model = makePatient(i, data)
		if model then
			model.Parent = folder
		end
	end
	-- 미용침 손님 (Patient101~)
	for _, data in ipairs(Config.AcuPatients) do
		local model = makePatient(data.index, data)
		if model then
			model.Parent = folder
		end
	end
	folder:SetAttribute("Count", #folder:GetChildren())
	folder.Parent = ReplicatedStorage
	return folder
end

return PatientFactory
