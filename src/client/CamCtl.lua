-- 진찰/교정 때 쓰는 고정 카메라 + 흔들림

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CamCtl = {}

local camera = workspace.CurrentCamera
local active = false
local base = CFrame.new()
local from, to, moveT, moveDur = nil, nil, 0, 0
local shake = 0
local conn = nil

local function ease(a)
	return 1 - (1 - a) * (1 - a) * (1 - a)
end

local function step(dt)
	camera = workspace.CurrentCamera
	if not active then
		return
	end
	if to then
		moveT = moveT + dt
		local a = math.min(1, moveT / moveDur)
		base = from:Lerp(to, ease(a))
		if a >= 1 then
			to = nil
		end
	end
	local off = CFrame.new()
	if shake > 0 then
		local s = shake * shake * 0.35
		off = CFrame.new(
			(math.random() - 0.5) * s,
			(math.random() - 0.5) * s,
			0
		) * CFrame.Angles(0, 0, (math.random() - 0.5) * s * 0.15)
		shake = math.max(0, shake - dt * 1.8)
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = base * off
end

-- 고정 카메라 켜기 (마우스 커서 자유)
function CamCtl.enter(cf, fov)
	local player = Players.LocalPlayer
	player.CameraMode = Enum.CameraMode.Classic
	camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = fov or 50
	base = cf
	to = nil
	active = true
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	if not conn then
		RunService:BindToRenderStep("BoneCam", Enum.RenderPriority.Camera.Value + 1, step)
		conn = true
	end
	camera.CFrame = cf
end

function CamCtl.moveTo(cf, duration)
	from = base
	to = cf
	moveT = 0
	moveDur = duration or 0.6
end

function CamCtl.shake(amount)
	shake = math.max(shake, amount)
end

-- 기본 카메라로 돌아가기 (의사는 1인칭, 환자는 3인칭)
local exitMode = Enum.CameraMode.LockFirstPerson
function CamCtl.setDefaultMode(mode)
	exitMode = mode
end

function CamCtl.exit()
	active = false
	if conn then
		RunService:UnbindFromRenderStep("BoneCam")
		conn = nil
	end
	local player = Players.LocalPlayer
	camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
	local char = player.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			camera.CameraSubject = hum
		end
	end
	player.CameraMode = exitMode
	if exitMode == Enum.CameraMode.Classic then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

function CamCtl.isActive()
	return active
end

return CamCtl
