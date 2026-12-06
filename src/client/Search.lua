-- STEP 1 · 아픈 곳 찾기 (돋보기)
-- 정답에 가까울수록 렌즈가 붉어지고 두근거림이 빨라짐. 클릭으로 판정.
-- 판정은 화면 픽셀 거리 기준 (프로토타입과 같은 공식)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(script.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local new = Util.new

local Search = {}

local function makeMagnifier(parent)
	local holder = new("Frame", {
		Name = "Magnifier",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(96, 96),
		BackgroundTransparency = 1,
		ZIndex = 12,
		Parent = parent,
	})
	-- 손잡이 (오른쪽 아래)
	new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0.5, 30, 0.5, 30),
		Size = UDim2.fromOffset(54, 16),
		Rotation = 45,
		BackgroundColor3 = Color3.fromRGB(70, 46, 30),
		ZIndex = 12,
		Parent = holder,
	}, { Util.corner(7), Util.stroke(Color3.fromRGB(30, 20, 14), 2) })
	local lens = new("Frame", {
		Name = "Lens",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(190, 225, 255),
		BackgroundTransparency = 0.8,
		ZIndex = 13,
		Parent = holder,
	}, {
		Util.round(),
		Util.stroke(Color3.fromRGB(60, 64, 72), 7),
	})
	-- 렌즈 반사광
	new("Frame", {
		Position = UDim2.fromScale(0.22, 0.18),
		Size = UDim2.fromScale(0.16, 0.3),
		Rotation = 30,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.45,
		ZIndex = 14,
		Parent = lens,
	}, { Util.round() })
	local heart = new("TextLabel", {
		Name = "Heart",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, -46, 0.5, -46),
		Size = UDim2.fromOffset(30, 30),
		BackgroundTransparency = 1,
		Text = "♥",
		TextSize = 26,
		TextColor3 = Color3.fromRGB(230, 60, 60),
		TextStrokeTransparency = 0.3,
		ZIndex = 15,
		Parent = holder,
	})
	local scale = new("UIScale", { Parent = holder })
	return holder, lens, heart, scale
end

-- ctx = {hud, cam, patient, onWrong(), onFound()}
function Search.run(ctx)
	local hud, patient = ctx.hud, ctx.patient
	local camera = workspace.CurrentCamera
	local fxLayer = hud.fxLayer()

	UserInputService.MouseIconEnabled = false
	local holder, lens, heart, scale = makeMagnifier(fxLayer)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local pointer = camera.ViewportSize / 2
	local heat = 0
	local beatPhase = 0
	local tickT = 0
	local locked = false
	local finished = false

	local function painScreen()
		local world = patient:painPosition()
		local p = camera:WorldToViewportPoint(world)
		local edge = camera:WorldToViewportPoint(world + camera.CFrame.RightVector * Config.PAIN_RADIUS_STUDS)
		local scaleK = camera.ViewportSize.X / Config.REF_WIDTH
		local r = math.max(Config.PAIN_RADIUS_MIN_PX * scaleK, (Vector2.new(edge.X, edge.Y) - Vector2.new(p.X, p.Y)).Magnitude)
		return Vector2.new(p.X, p.Y), r, scaleK
	end

	local function heatAt(pos)
		local center, r, k = painScreen()
		local d = (pos - center).Magnitude
		return Util.clamp(1 - (d - r) / (Config.HEAT_FALLOFF * k), 0, 1), d, r, k
	end

	local conns = {}
	local function cleanup()
		finished = true
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		holder:Destroy()
		UserInputService.MouseIconEnabled = true
	end

	local function inputPos(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			local inset = GuiService:GetGuiInset()
			return Vector2.new(input.Position.X, input.Position.Y) + inset
		end
		return UserInputService:GetMouseLocation()
	end

	table.insert(
		conns,
		RunService.RenderStepped:Connect(function(dt)
			if not isTouch then
				pointer = UserInputService:GetMouseLocation()
			end
			holder.Position = UDim2.fromOffset(pointer.X, pointer.Y)
			local h = heatAt(pointer)
			heat = heat + (h - heat) * math.min(1, dt * 8)
			-- 렌즈 색: 하늘색 → 빨강
			lens.BackgroundColor3 = Color3.fromRGB(190, 225, 255):Lerp(Color3.fromRGB(255, 40, 30), heat)
			lens.BackgroundTransparency = 0.8 - heat * 0.42
			-- 두근거림: 가까울수록 빨라짐 (초당 1회 → 5회)
			beatPhase = beatPhase + dt * (1 + heat * 4)
			local beat = math.max(0, math.sin(beatPhase * math.pi * 2)) ^ 6
			scale.Scale = 1 + beat * (0.04 + heat * 0.1)
			heart.TextSize = 20 + beat * (6 + heat * 14)
			heart.TextTransparency = 0.6 - heat * 0.6
			patient:updatePose(dt)
			-- 가까울수록 똑딱 소리가 빨라짐 (프로토타입: heat > 0.28 부터)
			tickT = tickT - dt
			if not locked and heat > 0.28 and tickT <= 0 then
				Sfx.play("tap", 0.35 + heat * 0.55)
				tickT = 0.95 - 0.78 * heat
			end
		end)
	)

	local function click(pos)
		if locked or finished then
			return
		end
		local _, d, r, k = heatAt(pos)
		if d <= r + Config.HIT_SLACK * k then
			locked = true
			local center = painScreen()
			local ring = hud.dashedRing(r + 14)
			ring.set(center)
			table.insert(
				conns,
				RunService.RenderStepped:Connect(function()
					ring.set((painScreen()))
				end)
			)
			ctx.onFound(function()
				ring.destroy()
				cleanup()
			end)
		else
			hud.xMark(pos)
			ctx.onWrong(pos)
		end
	end

	table.insert(
		conns,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				click(UserInputService:GetMouseLocation())
			elseif input.UserInputType == Enum.UserInputType.Touch then
				pointer = inputPos(input)
			end
		end)
	)
	-- 터치: 손가락으로 끌어서 탐색, 떼는 곳에서 판정
	table.insert(
		conns,
		UserInputService.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				pointer = inputPos(input)
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.InputEnded:Connect(function(input, processed)
			if input.UserInputType == Enum.UserInputType.Touch and not processed then
				pointer = inputPos(input)
				click(pointer)
			end
		end)
	)
end

return Search
