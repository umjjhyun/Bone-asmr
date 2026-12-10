-- 한의원 맵을 코드로 만든다. (스튜디오에서 직접 꾸미고 싶으면
-- 플레이 중 생성된 workspace.Clinic 을 복사해 붙여넣고 이 스크립트를 끄면 됨)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local L = Config.Layout

local MapBuilder = {}

local WOOD = Color3.fromRGB(150, 104, 66)
local WOOD_DARK = Color3.fromRGB(98, 64, 40)
local WOOD_LIGHT = Color3.fromRGB(196, 150, 104)
local WALL = Color3.fromRGB(214, 198, 172)
local WALL_OUT = Color3.fromRGB(196, 180, 156)
local MINT = Color3.fromRGB(170, 214, 196)

local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

-- 아래쪽 면 기준으로 놓기 (y = 바닥 높이)
local function block(parent, name, size, x, y, z, color, material)
	return part(parent, {
		Name = name,
		Size = size,
		Position = Vector3.new(x, y + size.Y / 2, z),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	})
end

local function surfaceText(p, face, text, color, bg, font)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.4
	sg.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = bg and 0 or 1
	if bg then
		t.BackgroundColor3 = bg
	end
	t.Text = text
	t.TextScaled = true
	t.Font = font or Enum.Font.GothamBold
	t.TextColor3 = color
	t.Parent = sg
	return t
end

local function lamp(parent, x, z)
	local y = 16 - 0.25
	local p = part(parent, {
		Name = "Lamp",
		Size = Vector3.new(3, 0.2, 3),
		Position = Vector3.new(x, y, z),
		Color = Color3.fromRGB(240, 232, 214),
		Material = Enum.Material.SmoothPlastic,
		CastShadow = false,
	})
	-- 눈부심 줄이기: 약한 빛, 그림자 없음
	local light = Instance.new("PointLight")
	light.Range = 20
	light.Brightness = 0.4
	light.Color = Color3.fromRGB(255, 236, 205)
	light.Shadows = false
	light.Parent = p
end

local function plant(parent, x, z, y)
	local f = y or L.floorY
	part(parent, {
		Name = "Pot",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2, 1.6, 1.6),
		CFrame = CFrame.new(x, f + 1, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(120, 72, 50),
	})
	part(parent, {
		Name = "Leaves",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(3, 3, 3),
		Position = Vector3.new(x, f + 3.4, z),
		Color = Color3.fromRGB(78, 140, 82),
		Material = Enum.Material.Grass,
	})
end

local function tree(parent, x, z)
	part(parent, {
		Name = "Trunk",
		Size = Vector3.new(1.4, 8, 1.4),
		Position = Vector3.new(x, 4, z),
		Color = WOOD_DARK,
		Material = Enum.Material.Wood,
	})
	part(parent, {
		Name = "Crown",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(7, 7, 7),
		Position = Vector3.new(x, 10, z),
		Color = Color3.fromRGB(88, 150, 84),
		Material = Enum.Material.Grass,
	})
end

local HERBS = { "당귀", "감초", "인삼", "황기", "천궁", "작약", "숙지황", "백출", "복령", "진피", "계지", "대추" }

local function herbCabinet(parent)
	local model = Instance.new("Model")
	model.Name = "HerbCabinet"
	model.Parent = parent
	local f = L.floorY
	local cx, cz = -13, -38.6
	local w, h, d = 18, 9, 2
	block(model, "Body", Vector3.new(w, h, d), cx, f, cz, WOOD_DARK, Enum.Material.Wood)
	local cols, rows = 9, 7
	local dw, dh = (w - 0.6) / cols, (h - 0.6) / rows
	local frontZ = cz + d / 2
	local n = 0
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			n = n + 1
			local x = cx - w / 2 + 0.3 + dw * (c + 0.5)
			local y = f + 0.3 + dh * (r + 0.5)
			local drawer = part(model, {
				Name = "Drawer",
				Size = Vector3.new(dw - 0.15, dh - 0.15, 0.2),
				Position = Vector3.new(x, y, frontZ + 0.1),
				Color = WOOD_LIGHT,
				Material = Enum.Material.Wood,
			})
			part(model, {
				Name = "Knob",
				Size = Vector3.new(0.25, 0.25, 0.25),
				Position = Vector3.new(x, y - dh * 0.18, frontZ + 0.3),
				Color = Color3.fromRGB(205, 170, 90),
				Material = Enum.Material.Metal,
			})
			-- 서랍 위쪽에 약재 이름표
			local label = part(model, {
				Name = "Label",
				Size = Vector3.new(dw * 0.62, dh * 0.3, 0.05),
				Position = Vector3.new(x, y + dh * 0.17, frontZ + 0.23),
				Color = Color3.fromRGB(245, 236, 212),
				CastShadow = false,
			})
			surfaceText(label, Enum.NormalId.Back, HERBS[(n - 1) % #HERBS + 1], Color3.fromRGB(70, 40, 28))
		end
	end
	-- 위에 놓인 약탕기/저울 느낌의 소품
	block(model, "Top", Vector3.new(w + 0.6, 0.4, d + 0.4), cx, f + h, cz, WOOD, Enum.Material.Wood)
	part(model, {
		Name = "Jar",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.6, 1.6, 1.6),
		Position = Vector3.new(cx - 6, f + h + 1.2, cz),
		Color = Color3.fromRGB(84, 60, 44),
	})
	part(model, {
		Name = "Jar",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.2, 1.2, 1.2),
		Position = Vector3.new(cx + 5, f + h + 1, cz),
		Color = Color3.fromRGB(150, 60, 50),
	})
	return model
end

local function treatmentBed(parent, b)
	b = b or 1
	local model = Instance.new("Model")
	model.Name = b == 1 and "TreatmentBed" or ("TreatmentBed" .. b)
	model.Parent = parent
	local c, s = L.bedCenter + Config.bedOffset(b), L.bedSize
	local f = c.Y
	-- 다리 4개
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			block(
				model,
				"Leg",
				Vector3.new(0.5, s.Y - 0.8, 0.5),
				c.X + sx * (s.X / 2 - 0.5),
				f,
				c.Z + sz * (s.Z / 2 - 0.5),
				Color3.fromRGB(180, 184, 190),
				Enum.Material.Metal
			)
		end
	end
	local frame = block(
		model,
		"Frame",
		Vector3.new(s.X, 0.4, s.Z),
		c.X,
		f + s.Y - 0.8,
		c.Z,
		Color3.fromRGB(180, 184, 190),
		Enum.Material.Metal
	)
	local mattress = block(
		model,
		"Mattress",
		Vector3.new(s.X - 0.2, 0.6, s.Z - 0.2),
		c.X,
		f + s.Y - 0.4,
		c.Z,
		MINT,
		Enum.Material.Fabric
	)
	-- 얼굴 구멍 대신 베개
	block(
		model,
		"Pillow",
		Vector3.new(1.6, 0.35, 2.6),
		c.X + s.X / 2 - 1.2,
		f + s.Y + 0.2,
		c.Z,
		Color3.fromRGB(250, 250, 245),
		Enum.Material.Fabric
	)
	-- 진료 시작 버튼 (ProximityPrompt)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CallPrompt"
	prompt.ActionText = "다음 환자 부르기"
	prompt.ObjectText = "진료 침대"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = mattress
	mattress:SetAttribute("Bed", b)
	-- 침대 위 타이머 (다음 손님까지 / 기다리는 시간). 서버가 글자를 바꿈
	local bb = Instance.new("BillboardGui")
	bb.Name = "Timer"
	bb.Size = UDim2.fromOffset(220, 46)
	bb.StudsOffset = Vector3.new(0, 6, 0)
	bb.MaxDistance = 80
	bb.Enabled = false
	bb.Parent = mattress
	local tl = Instance.new("TextLabel")
	tl.Name = "Text"
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundColor3 = Color3.fromRGB(24, 28, 34)
	tl.BackgroundTransparency = 0.2
	tl.TextColor3 = Color3.fromRGB(255, 244, 214)
	tl.Font = Enum.Font.GothamBold
	tl.TextScaled = true
	tl.Text = ""
	tl.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = tl
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = tl
	-- 옆 작은 탁자
	block(model, "SideTable", Vector3.new(2.4, 3, 2.4), c.X - s.X / 2 - 2, f, c.Z - 0.5, WOOD, Enum.Material.Wood)
	part(model, {
		Name = "Towel",
		Size = Vector3.new(1.8, 0.3, 1.2),
		Position = Vector3.new(c.X - s.X / 2 - 2, f + 3.15, c.Z - 0.5),
		Color = Color3.fromRGB(255, 255, 255),
		Material = Enum.Material.Fabric,
	})
	return model
end

local function poster(parent, text, sub, x, y, z, ry)
	local p = part(parent, {
		Name = "Poster",
		Size = Vector3.new(5, 6.5, 0.1),
		CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(ry), 0),
		Color = Color3.fromRGB(250, 246, 236),
		CastShadow = false,
	})
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.4
	sg.Parent = p
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.2)
	title.BackgroundTransparency = 1
	title.Text = text
	title.TextScaled = true
	title.Font = Enum.Font.GothamBold
	title.TextColor3 = Color3.fromRGB(150, 50, 40)
	title.Parent = sg
	-- 사람 모양 실루엣 + 점 (경혈도 느낌)
	local body = Instance.new("TextLabel")
	body.Position = UDim2.fromScale(0, 0.18)
	body.Size = UDim2.fromScale(1, 0.68)
	body.BackgroundTransparency = 1
	body.Text = "🧍"
	body.TextScaled = true
	body.TextColor3 = Color3.fromRGB(120, 90, 70)
	body.Parent = sg
	local s = Instance.new("TextLabel")
	s.Position = UDim2.fromScale(0, 0.86)
	s.Size = UDim2.fromScale(1, 0.12)
	s.BackgroundTransparency = 1
	s.Text = sub
	s.TextScaled = true
	s.Font = Enum.Font.Gotham
	s.TextColor3 = Color3.fromRGB(90, 70, 60)
	s.Parent = sg
end

-- 건물/실내를 원점에 만든 뒤 i 번 한의원 자리로 옮긴다
-- 2층 시술실: 미용침 · 부항 · 뜸 (침대 3·4·5) + 오른쪽 바깥 계단
-- 앉을 수 있는 의자. pos = 바닥 위치, dir = 앉은 사람이 보는 방향
local function chair(parent, pos, dir, color)
	local cf = CFrame.lookAt(pos, pos + Vector3.new(dir.X, 0, dir.Z))
	local m = Instance.new("Model")
	m.Name = "Chair"
	m.Parent = parent
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.18)
	part(m, {
		Name = "ChairBase",
		Size = Vector3.new(2.2, 1.3, 2.2),
		CFrame = cf * CFrame.new(0, 0.65, 0),
		Color = WOOD_DARK,
		Material = Enum.Material.Wood,
	})
	part(m, {
		Name = "ChairBack",
		Size = Vector3.new(2.4, 2.6, 0.5),
		CFrame = cf * CFrame.new(0, 3.1, 0.95),
		Color = dark,
		Material = Enum.Material.Fabric,
	})
	local seat = Instance.new("Seat")
	seat.Name = "Seat"
	seat.Anchored = true
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.BottomSurface = Enum.SurfaceType.Smooth
	seat.Size = Vector3.new(2.4, 0.5, 2.4)
	seat.CFrame = cf * CFrame.new(0, 1.55, 0)
	seat.Color = color
	seat.Material = Enum.Material.Fabric
	seat.Parent = m
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SitPrompt"
	prompt.ActionText = "앉기"
	prompt.ObjectText = "의자"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Parent = seat
	prompt.Triggered:Connect(function(plr)
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health > 0 and root and not root.Anchored and not seat.Occupant and not hum.SeatPart then
			seat:Sit(hum)
		end
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		prompt.Enabled = seat.Occupant == nil
	end)
	return m
end

-- 2층 계단 구멍 (건물 왼쪽 벽 옆, 실내 계단이 앞에서 뒤로 올라감)
local HOLE = { x0 = -30, x1 = -26, z0 = -28.5, z1 = -12 }
local STAIR_N = 18
local STAIR_RUN = 1.4
local STAIR_Z0 = -4 -- 첫 계단 가운데

-- 1층 천장 = 2층 바닥 (계단 구멍만 비움)
local function floorWithHole(parent)
	local y, h = 16, Config.FLOOR2 - 16
	local col = Color3.fromRGB(176, 140, 110)
	local function piece(x0, x1, z0, z1)
		block(parent, "F2Floor", Vector3.new(x1 - x0, h, z1 - z0), (x0 + x1) / 2, y, (z0 + z1) / 2, col, Enum.Material.WoodPlanks)
	end
	piece(HOLE.x1, 32, -42, 12)
	piece(-32, HOLE.x1, HOLE.z1, 12)
	piece(-32, HOLE.x1, -42, HOLE.z0)
	piece(-32, HOLE.x0, HOLE.z0, HOLE.z1)
end

-- 실내 계단 (1층 → 2층)
local function indoorStairs(parent)
	local f = L.floorY
	local F2 = Config.FLOOR2
	local rise = (F2 - f) / STAIR_N
	local cx = (HOLE.x0 + HOLE.x1) / 2
	local w = HOLE.x1 - HOLE.x0
	for k = 0, STAIR_N - 1 do
		block(parent, "Stair", Vector3.new(w, rise * (k + 1), STAIR_RUN), cx, f, STAIR_Z0 - k * STAIR_RUN, WOOD, Enum.Material.WoodPlanks)
	end
	-- 난간 (계단 안쪽)
	local z0 = STAIR_Z0 + STAIR_RUN / 2
	local len = STAIR_N * STAIR_RUN
	local rx = HOLE.x1 + 0.2
	for k = 0, STAIR_N - 1, 4 do
		local top = f + rise * (k + 1)
		block(parent, "RailPost", Vector3.new(0.3, 3, 0.3), rx, top, STAIR_Z0 - k * STAIR_RUN, WOOD_DARK, Enum.Material.Wood)
	end
	local rail = block(parent, "Rail", Vector3.new(0.3, 0.3, math.sqrt(len * len + (F2 - f) ^ 2)), rx, (f + F2) / 2 + 3, z0 - len / 2, WOOD_DARK, Enum.Material.Wood)
	rail.Orientation = Vector3.new(math.deg(math.atan((F2 - f) / len)), 0, 0)
	-- 계단 앞 안내판
	block(parent, "StairPost", Vector3.new(0.4, 5, 0.4), HOLE.x1 + 1.2, f, STAIR_Z0 + 2.2, WOOD_DARK, Enum.Material.Wood)
	local guide = block(parent, "StairSign", Vector3.new(4.6, 1.5, 0.3), HOLE.x1 + 1.2, f + 4.4, STAIR_Z0 + 2.4, Color3.fromRGB(90, 50, 80))
	surfaceText(guide, Enum.NormalId.Back, "↑ 2층 시술실", Color3.fromRGB(255, 226, 240))
end

local function upstairs(root)
	local m = Instance.new("Model")
	m.Name = "Upstairs"
	m.Parent = root
	local F2 = Config.FLOOR2
	local H = 14
	local WALL2 = Color3.fromRGB(222, 208, 200)
	local OUT2 = Color3.fromRGB(196, 176, 170)
	-- 건물 전체 크기 (x -30..30, z -40..10)
	floorWithHole(m)
	block(m, "F2WallB", Vector3.new(62, H, 1), 0, F2, -40.5, WALL2, Enum.Material.Plaster)
	block(m, "F2WallL", Vector3.new(1, H, 50), -30.5, F2, -15, WALL2, Enum.Material.Plaster)
	block(m, "F2WallR", Vector3.new(1, H, 50), 30.5, F2, -15, WALL2, Enum.Material.Plaster)
	block(m, "F2WallF", Vector3.new(62, H, 1), 0, F2, 10.5, OUT2, Enum.Material.Plaster)
	block(m, "F2Roof", Vector3.new(64, 1, 54), 0, F2 + H, -15, Color3.fromRGB(90, 70, 60))
	block(m, "F2Eave", Vector3.new(66, 0.8, 3), 0, F2 + H - 0.4, 12, Color3.fromRGB(60, 62, 70), Enum.Material.Slate)
	block(m, "F2Wainscot", Vector3.new(60, 3, 0.3), 0, F2, -39.85, WOOD, Enum.Material.Wood)
	for _, x in ipairs({ -18, 18 }) do
		part(m, {
			Name = "F2Window",
			Size = Vector3.new(8, 4.5, 0.2),
			Position = Vector3.new(x, F2 + 6, 11.05),
			Color = Color3.fromRGB(170, 210, 230),
			Material = Enum.Material.Glass,
			Transparency = 0.3,
		})
	end
	-- 바깥 간판 (정면, 십자 위)
	local sign = block(m, "F2Sign", Vector3.new(16, 3.2, 0.5), 0, F2 + 8.6, 11.3, Color3.fromRGB(90, 50, 80))
	surfaceText(sign, Enum.NormalId.Back, "2층 시술실", Color3.fromRGB(255, 226, 240))

	-- 계단 구멍 난간
	block(m, "HoleRail", Vector3.new(0.3, 3.2, HOLE.z1 - HOLE.z0), HOLE.x1 + 0.2, F2, (HOLE.z0 + HOLE.z1) / 2, WOOD_DARK, Enum.Material.Wood)
	block(m, "HoleRail", Vector3.new(HOLE.x1 - HOLE.x0 + 0.4, 3.2, 0.3), (HOLE.x0 + HOLE.x1) / 2, F2, HOLE.z1 + 0.15, WOOD_DARK, Enum.Material.Wood)

	-- 조명: 은은하게 (빛 번짐 없이)
	for _, x in ipairs({ -14, 6, 22 }) do
		for _, z in ipairs({ -28, -6 }) do
			local lp = part(m, {
				Name = "F2Lamp",
				Size = Vector3.new(3, 0.2, 3),
				Position = Vector3.new(x, F2 + H - 0.25, z),
				Color = Color3.fromRGB(240, 232, 214),
				Material = Enum.Material.SmoothPlastic,
				CastShadow = false,
			})
			local light = Instance.new("PointLight")
			light.Range = 20
			light.Brightness = 0.4
			light.Color = Color3.fromRGB(255, 232, 210)
			light.Shadows = false
			light.Parent = lp
		end
	end

	-- 칸막이 + 침대 + 이름판 (뒤쪽 벽을 따라)
	local names = { [3] = "미 용 침", [4] = "부 항", [5] = "뜸" }
	for b = 3, 5 do
		local bed = treatmentBed(m, b)
		bed.Mattress.CallPrompt.ObjectText = Config.Techniques[Config.BedTech[b]].name
		-- 환자 플레이어: 누워서 직접 체험 (내 화면에서만 켜짐)
		local lie = Instance.new("ProximityPrompt")
		lie.Name = "LiePrompt"
		lie.ActionText = "누워 보기"
		lie.ObjectText = Config.Techniques[Config.BedTech[b]].name .. " 체험"
		lie.KeyboardKeyCode = Enum.KeyCode.E
		lie.HoldDuration = 0
		lie.MaxActivationDistance = 12
		lie.RequiresLineOfSight = false
		lie.Enabled = false
		lie.Parent = bed.Mattress
		local c = L.bedCenter + Config.bedOffset(b)
		local plate = block(m, "StationSign", Vector3.new(7, 1.8, 0.3), c.X, F2 + 8, -39.85, Color3.fromRGB(250, 244, 236))
		surfaceText(plate, Enum.NormalId.Back, names[b], Color3.fromRGB(120, 50, 90))
		if b < 5 then
			block(m, "Partition", Vector3.new(0.4, 8, 11), c.X + 8, F2, -34.5, Color3.fromRGB(240, 236, 226))
		end
		-- 도구 탁자
		block(m, "ToolTable", Vector3.new(2, 3, 1.6), c.X - L.bedSize.X / 2 - 2, F2, c.Z - 0.5, WOOD_LIGHT, Enum.Material.Wood)
	end
	-- 탁자 위 도구
	local function tool(b, name, size, color, material, dy)
		local c = L.bedCenter + Config.bedOffset(b)
		return part(m, {
			Name = name,
			Size = size,
			Position = Vector3.new(c.X - L.bedSize.X / 2 - 2, F2 + 3 + (dy or 0.15), c.Z - 0.5),
			Color = color,
			Material = material,
		})
	end
	tool(3, "NeedleTray", Vector3.new(1.6, 0.2, 1), Color3.fromRGB(200, 204, 210), Enum.Material.Metal)
	local cupT = tool(4, "CupStack", Vector3.new(0.9, 1.1, 0.9), Color3.fromRGB(200, 230, 240), Enum.Material.Glass, 0.6)
	cupT.Transparency = 0.4
	tool(5, "MoxaBox", Vector3.new(1.4, 0.5, 1), Color3.fromRGB(150, 110, 70), Enum.Material.Wood, 0.3)

	-- 대기 공간 (앞쪽): 오른쪽 벽 의자 줄 + 가운데 탁자와 의자
	local seatCol = Color3.fromRGB(200, 140, 160)
	for k = 0, 4 do
		chair(m, Vector3.new(27.6, F2, -14 + k * 3.4), Vector3.new(-1, 0, 0), seatCol)
	end
	block(m, "LoungeTable", Vector3.new(5, 2.2, 3.4), 6, F2, 1, WOOD_LIGHT, Enum.Material.Wood)
	for _, x in ipairs({ 4.6, 7.4 }) do
		chair(m, Vector3.new(x, F2, 4.6), Vector3.new(0, 0, -1), seatCol)
		chair(m, Vector3.new(x, F2, -2.6), Vector3.new(0, 0, 1), seatCol)
	end
	plant(m, -6, 7, F2)
	plant(m, 27, 7, F2)
	plant(m, 27, -37, F2)
	poster(m, "경혈도", "Acupoints", -29.9, F2 + 6, -34, 90)
	return m
end

local function buildClinic(i)
	local root = Instance.new("Folder")
	root.Name = "Clinic" .. i
	root:SetAttribute("Index", i)
	local f = L.floorY

	----------------------------------------------------------------
	-- 건물 (x -30..30, z -40..10, 높이 16)
	----------------------------------------------------------------
	local building = Instance.new("Model")
	building.Name = "Building"
	building.Parent = root
	block(building, "Floor", Vector3.new(60, f, 50), 0, 0, -15, WOOD, Enum.Material.WoodPlanks)
	block(building, "WallBack", Vector3.new(62, 16, 1), 0, 0, -40.5, WALL, Enum.Material.Plaster)
	block(building, "WallLeft", Vector3.new(1, 16, 50), -30.5, 0, -15, WALL, Enum.Material.Plaster)
	block(building, "WallRight", Vector3.new(1, 16, 50), 30.5, 0, -15, WALL, Enum.Material.Plaster)
	block(building, "WallFrontL", Vector3.new(26.5, 16, 1), -17.25, 0, 10.5, WALL_OUT)
	block(building, "WallFrontR", Vector3.new(26.5, 16, 1), 17.25, 0, 10.5, WALL_OUT)
	block(building, "Lintel", Vector3.new(8, 6, 1), 0, 10, 10.5, WALL_OUT)
	if Config.TYCOON then
		block(building, "Roof", Vector3.new(64, 1, 54), 0, 16, -15, Color3.fromRGB(90, 70, 60))
	end
	-- 기와 처마 느낌
	block(building, "Eave", Vector3.new(66, 0.8, 3), 0, 15.6, 12, Color3.fromRGB(60, 62, 70), Enum.Material.Slate)
	-- 문틀
	block(building, "DoorFrameL", Vector3.new(0.6, 10, 1.4), -4.3, 0, 10.5, WOOD_DARK, Enum.Material.Wood)
	block(building, "DoorFrameR", Vector3.new(0.6, 10, 1.4), 4.3, 0, 10.5, WOOD_DARK, Enum.Material.Wood)
	block(building, "DoorFrameT", Vector3.new(9.2, 0.6, 1.4), 0, 9.7, 10.5, WOOD_DARK, Enum.Material.Wood)
	-- 창문
	for _, x in ipairs({ -18, 18 }) do
		part(building, {
			Name = "Window",
			Size = Vector3.new(8, 5, 0.2),
			Position = Vector3.new(x, 7, 11.05),
			Color = Color3.fromRGB(170, 210, 230),
			Material = Enum.Material.Glass,
			Transparency = 0.3,
		})
	end
	-- 안쪽 벽 아래 나무 몰딩
	block(building, "Wainscot", Vector3.new(60, 3, 0.3), 0, f, -39.85, WOOD, Enum.Material.Wood)

	-- 간판 「한의원」 + 십자
	local sign = block(building, "Sign", Vector3.new(22, 4.2, 0.8), 0, 10.8, 11.4, Color3.fromRGB(40, 60, 52))
	surfaceText(sign, Enum.NormalId.Back, "한 의 원 " .. i .. "호점", Color3.fromRGB(255, 244, 214))
	block(building, "CrossBox", Vector3.new(5, 5, 0.8), 0, 16.6, 11.4, Color3.fromRGB(250, 250, 250))
	block(building, "CrossV", Vector3.new(1.3, 4, 0.3), 0, 17.1, 11.9, Color3.fromRGB(210, 40, 40), Enum.Material.Neon)
	block(building, "CrossH", Vector3.new(4, 1.3, 0.3), 0, 18.45, 11.9, Color3.fromRGB(210, 40, 40), Enum.Material.Neon)
	-- 문 표지판 OPEN / CLOSED (의사가 [E]로 바꿈)
	local doorSign = block(building, "DoorSign", Vector3.new(3.4, 1.6, 0.25), 6.6, 4.2, 11.1, Color3.fromRGB(250, 246, 236))
	local signText = surfaceText(doorSign, Enum.NormalId.Back, "CLOSED", Color3.fromRGB(200, 50, 40))
	signText.Name = "SignText"
	local openPrompt = Instance.new("ProximityPrompt")
	openPrompt.Name = "OpenPrompt"
	openPrompt.ActionText = "OPEN / CLOSE"
	openPrompt.ObjectText = "문 표지판"
	openPrompt.KeyboardKeyCode = Enum.KeyCode.F
	openPrompt.HoldDuration = 0
	openPrompt.MaxActivationDistance = 10
	openPrompt.RequiresLineOfSight = false
	openPrompt.Parent = doorSign
	-- 지붕 위 원장 얼굴 프로필
	local anchor = part(building, {
		Name = "ProfileAnchor",
		Size = Vector3.new(1, 1, 1),
		Position = Vector3.new(0, Config.TYCOON and 25 or Config.FLOOR2 + 19, 8),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	local prof = Instance.new("BillboardGui")
	prof.Name = "Profile"
	prof.Size = UDim2.fromScale(9, 10.5)
	prof.LightInfluence = 0
	prof.MaxDistance = 400
	prof.Enabled = false
	prof.Parent = anchor
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 0.78)
	frame.BackgroundColor3 = Color3.fromRGB(255, 252, 244)
	frame.Parent = prof
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0.5, 0)
	fc.Parent = frame
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(46, 110, 86)
	st.Thickness = 4
	st.Parent = frame
	local face = Instance.new("ImageLabel")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundTransparency = 1
	face.Parent = frame
	local fc2 = Instance.new("UICorner")
	fc2.CornerRadius = UDim.new(0.5, 0)
	fc2.Parent = face
	local nm = Instance.new("TextLabel")
	nm.Name = "NameLabel"
	nm.Position = UDim2.fromScale(0, 0.8)
	nm.Size = UDim2.fromScale(1, 0.2)
	nm.BackgroundColor3 = Color3.fromRGB(46, 110, 86)
	nm.TextColor3 = Color3.new(1, 1, 1)
	nm.Font = Enum.Font.GothamBold
	nm.TextScaled = true
	nm.Parent = prof
	local nc = Instance.new("UICorner")
	nc.CornerRadius = UDim.new(0.3, 0)
	nc.Parent = nm

	-- 원장 이름판 (서버가 의사 이름으로 바꿈)
	local board = block(building, "DoctorBoard", Vector3.new(10, 1.6, 0.4), 11, 7.6, 11.2, Color3.fromRGB(250, 246, 236))
	local boardText = surfaceText(board, Enum.NormalId.Back, "원장님 (NPC)", Color3.fromRGB(60, 40, 30))
	boardText.Name = "DoctorName"

	----------------------------------------------------------------
	-- 실내
	----------------------------------------------------------------
	local interior = Instance.new("Folder")
	interior.Name = "Interior"
	interior.Parent = root

	herbCabinet(interior)
	local bed = treatmentBed(interior)
	-- 환자 플레이어용: 다쳤을 때 침대에 눕기
	local treat = Instance.new("ProximityPrompt")
	treat.Name = "TreatPrompt"
	treat.ActionText = "치료 받기"
	treat.ObjectText = "진료 침대"
	treat.KeyboardKeyCode = Enum.KeyCode.E
	treat.HoldDuration = 0
	treat.MaxActivationDistance = 12
	treat.RequiresLineOfSight = false
	treat.Parent = bed.Mattress

	-- 접수 데스크
	block(interior, "Desk", Vector3.new(10, 3.6, 3), -16, f, 1, WOOD, Enum.Material.Wood)
	block(interior, "DeskTop", Vector3.new(10.6, 0.3, 3.6), -16, f + 3.6, 1, WOOD_LIGHT, Enum.Material.Wood)
	local deskSign = part(interior, {
		Name = "DeskSign",
		Size = Vector3.new(4, 1.2, 0.1),
		Position = Vector3.new(-16, f + 2.2, 2.56),
		Color = Color3.fromRGB(250, 246, 236),
	})
	surfaceText(deskSign, Enum.NormalId.Back, "접 수", Color3.fromRGB(90, 50, 30))

	-- 대기 의자 (줄 옆)
	for k = 0, 3 do
		chair(interior, Vector3.new(27.6, f, -12 + k * 3.2), Vector3.new(-1, 0, 0), Color3.fromRGB(120, 160, 150))
	end

	-- 업그레이드로 생기는 것들 (평소엔 ServerStorage 에 보관)
	local extras = Instance.new("Folder")
	extras.Name = "Extras"
	extras.Parent = root
	if Config.TYCOON then
		treatmentBed(extras, 2)
	else
		-- 체험 모드: 침대 2개 + 2층 시술실 기본
		treatmentBed(interior, 2)
		upstairs(root)
		indoorStairs(interior)
	end
	-- 2층 약국
	local ph = Instance.new("Model")
	ph.Name = "Pharmacy"
	ph.Parent = extras
	block(ph, "PhFloor", Vector3.new(40, 0.6, 30), 0, 16.5, -18, Color3.fromRGB(200, 186, 160))
	block(ph, "PhWallF", Vector3.new(40, 9, 0.8), 0, 17, -3.4, Color3.fromRGB(226, 236, 226), Enum.Material.Plaster)
	block(ph, "PhWallB", Vector3.new(40, 9, 0.8), 0, 17, -32.6, Color3.fromRGB(226, 236, 226), Enum.Material.Plaster)
	block(ph, "PhWallL", Vector3.new(0.8, 9, 30), -19.6, 17, -18, Color3.fromRGB(226, 236, 226), Enum.Material.Plaster)
	block(ph, "PhWallR", Vector3.new(0.8, 9, 30), 19.6, 17, -18, Color3.fromRGB(226, 236, 226), Enum.Material.Plaster)
	block(ph, "PhRoof", Vector3.new(42, 0.8, 32), 0, 26, -18, Color3.fromRGB(70, 110, 90))
	for _, x in ipairs({ -12, 12 }) do
		part(ph, {
			Name = "PhWindow",
			Size = Vector3.new(7, 4, 0.2),
			Position = Vector3.new(x, 21.5, -2.95),
			Color = Color3.fromRGB(170, 210, 230),
			Material = Enum.Material.Glass,
			Transparency = 0.3,
		})
	end
	local phSign = block(ph, "PhSign", Vector3.new(10, 3, 0.5), 0, 20, -2.8, Color3.fromRGB(40, 120, 80))
	surfaceText(phSign, Enum.NormalId.Back, "약 국", Color3.fromRGB(255, 255, 255))
	block(ph, "PhCrossV", Vector3.new(1, 3.4, 0.3), -7.5, 19.8, -2.6, Color3.fromRGB(60, 220, 120), Enum.Material.Neon)
	block(ph, "PhCrossH", Vector3.new(3.4, 1, 0.3), -7.5, 21, -2.6, Color3.fromRGB(60, 220, 120), Enum.Material.Neon)
	-- LED 간판 테두리
	local led = Instance.new("Model")
	led.Name = "LED"
	led.Parent = extras
	for _, y in ipairs({ 10.5, 15.1 }) do
		block(led, "LedBar", Vector3.new(23, 0.35, 0.3), 0, y, 11.9, Color3.fromRGB(255, 120, 200), Enum.Material.Neon)
	end
	for _, x in ipairs({ -11.4, 11.4 }) do
		block(led, "LedBar", Vector3.new(0.35, 4.6, 0.3), x, 10.5, 11.9, Color3.fromRGB(255, 120, 200), Enum.Material.Neon)
	end

	-- 칸막이 (진료 공간)
	block(interior, "Partition", Vector3.new(0.4, 7, 12), 4, f, -30, Color3.fromRGB(240, 236, 226))

	poster(interior, "경혈도", "Acupoints", 24, f + 6, -39.9, 0)
	poster(interior, "척추 건강", "Spine care", 29.9, f + 6, -28, -90)

	plant(interior, -27, 7)
	plant(interior, 27, 7)
	plant(interior, -27, -37)

	for _, x in ipairs({ -15, 0, 15 }) do
		for _, z in ipairs({ -30, -15, 0 }) do
			lamp(interior, x, z)
		end
	end

	-- 입구 앞 길 (인도까지)
	part(root, {
		Name = "Path",
		Size = Vector3.new(8, 0.1, 28),
		Position = Vector3.new(0, 0.1, 24),
		Color = Color3.fromRGB(200, 190, 170),
		Material = Enum.Material.Slate,
	})

	-- i 번 자리로 옮기기
	local offset = Config.clinicOffset(i)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CFrame = d.CFrame + offset
		end
	end
	local store = ServerStorage:FindFirstChild("ClinicExtras") or Instance.new("Folder")
	store.Name = "ClinicExtras"
	store.Parent = ServerStorage
	extras.Name = "Clinic" .. i
	extras.Parent = store
	root.Parent = workspace
	return root
end

-- 마을: 땅, 차도, 인도, 공원, 나무, 시작 지점
local function buildTown()
	local root = Instance.new("Folder")
	root.Name = "Town"
	part(root, {
		Name = "Ground",
		Size = Vector3.new(520, 1, 420),
		Position = Vector3.new(0, -0.5, 30),
		Color = Color3.fromRGB(110, 150, 90),
		Material = Enum.Material.Grass,
	})
	part(root, {
		Name = "Road",
		Size = Vector3.new(520, 0.1, 14),
		Position = Vector3.new(0, 0.05, 50),
		Color = Color3.fromRGB(70, 72, 78),
		Material = Enum.Material.Asphalt,
	})
	-- 차선
	for x = -250, 250, 12 do
		part(root, {
			Name = "Lane",
			Size = Vector3.new(5, 0.05, 0.4),
			Position = Vector3.new(x, 0.12, 50),
			Color = Color3.fromRGB(240, 220, 120),
			CanCollide = false,
			CastShadow = false,
		})
	end
	-- 인도 두 줄 (한의원 쪽 z 37..43, 공원 쪽 z 57..63)
	for _, z in ipairs({ 40, 60 }) do
		part(root, {
			Name = "Sidewalk",
			Size = Vector3.new(520, 0.3, 6),
			Position = Vector3.new(0, 0.15, z),
			Color = Color3.fromRGB(176, 168, 160),
			Material = Enum.Material.Brick,
		})
	end
	-- 공원 산책길
	part(root, {
		Name = "ParkPath",
		Size = Vector3.new(6, 0.12, 60),
		Position = Vector3.new(0, 0.06, 92),
		Color = Color3.fromRGB(205, 190, 160),
		Material = Enum.Material.Ground,
	})
	part(root, {
		Name = "ParkPath",
		Size = Vector3.new(160, 0.12, 6),
		Position = Vector3.new(0, 0.06, 80),
		Color = Color3.fromRGB(205, 190, 160),
		Material = Enum.Material.Ground,
	})
	-- 벤치
	for _, x in ipairs({ -20, -40, 40 }) do
		block(root, "Bench", Vector3.new(5, 1.6, 1.8), x, 0, 85, WOOD, Enum.Material.Wood)
		block(root, "BenchBack", Vector3.new(5, 1.6, 0.3), x, 1.6, 85.9, WOOD_DARK, Enum.Material.Wood)
	end
	-- 나무 (한의원 사이, 공원)
	for _, pos in ipairs({
		{ -45, 20 },
		{ 45, 18 },
		{ -45, -20 },
		{ 45, -30 },
		{ -135, 20 },
		{ 135, 18 },
		{ -60, 105 },
		{ -30, 120 },
		{ 45, 110 },
		{ 70, 90 },
		{ -90, 95 },
		{ 100, 120 },
		{ -120, 130 },
		{ 20, 135 },
	}) do
		tree(root, pos[1], pos[2])
	end

	-- 가게: 인테리어 가게(의사), 보험사(환자)
	local function shop(kind, pos, title, color)
		local m = Instance.new("Model")
		m.Name = "Shop_" .. kind
		m.Parent = root
		block(m, "Body", Vector3.new(20, 10, 14), pos.X, 0, pos.Z, color, Enum.Material.Plaster)
		block(m, "Roof", Vector3.new(22, 1, 16), pos.X, 10, pos.Z, Color3.fromRGB(70, 60, 56))
		local sign = block(m, "Sign", Vector3.new(14, 3, 0.6), pos.X, 6.5, pos.Z - 7.3, Color3.fromRGB(40, 44, 52))
		surfaceText(sign, Enum.NormalId.Front, title, Color3.fromRGB(255, 236, 170))
		block(m, "Door", Vector3.new(4, 6, 0.3), pos.X, 0, pos.Z - 7.1, Color3.fromRGB(120, 80, 50), Enum.Material.Wood)
		local counter = block(m, "Counter", Vector3.new(6, 3, 2), pos.X, 0, pos.Z - 10, WOOD_LIGHT, Enum.Material.Wood)
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "ShopPrompt"
		pr.ActionText = "들어가기"
		pr.ObjectText = title
		pr.KeyboardKeyCode = Enum.KeyCode.E
		pr.HoldDuration = 0
		pr.MaxActivationDistance = 10
		pr.RequiresLineOfSight = false
		pr.Parent = counter
		counter:SetAttribute("Shop", kind)
	end
	if Config.TYCOON then
		shop("interior", Config.Shops.interior, "인테리어 가게", Color3.fromRGB(236, 214, 190))
		shop("insurance", Config.Shops.insurance, "보험사", Color3.fromRGB(196, 214, 236))
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 0.2, 6)
	spawn.Position = Config.TownSpawn - Vector3.new(0, 2.8, 0)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = root
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	root.Parent = workspace
	return root
end

function MapBuilder.build()
	for _, name in ipairs({ "Clinic", "Town", "Clinic1", "Clinic2", "Clinic3" }) do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	buildTown()
	local clinics = {}
	for i = 1, Config.CLINIC_COUNT do
		clinics[i] = buildClinic(i)
	end

	----------------------------------------------------------------
	-- 조명
	----------------------------------------------------------------
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 1.2
	Lighting.Ambient = Color3.fromRGB(70, 62, 55)
	Lighting.OutdoorAmbient = Color3.fromRGB(110, 105, 100)
	Lighting.EnvironmentDiffuseScale = 0.3
	Lighting.EnvironmentSpecularScale = 0.05
	Lighting.ExposureCompensation = -0.5
	-- 실내 벽이 하얗게 날아가지 않도록 블룸 약하게
	for _, e in ipairs(Lighting:GetChildren()) do
		if e:IsA("BloomEffect") then
			e:Destroy()
		end
	end
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.15
	bloom.Size = 12
	bloom.Threshold = 1.5
	bloom.Parent = Lighting

	return clinics
end

-- 위험요소 만들 때 같이 쓰는 도우미
MapBuilder.part = part
MapBuilder.block = block
MapBuilder.surfaceText = surfaceText

return MapBuilder
