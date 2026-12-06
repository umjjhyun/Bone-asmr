-- 마을 곳곳에 숨은 위험 8가지 (환자 플레이어 전용 이스터에그)
-- 물체를 만들고, 환자가 닿으면 onHit(player, hazardId) 를 부른다
-- 판정은 서버에서 거리로만 함 (클라이언트를 믿지 않음)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Hazards = {}

local spots = {} -- id → { hit = function(pos) → bool }
local movers = {} -- 매 프레임 움직이는 것들

local function flat(a, b)
	local d = a - b
	return Vector3.new(d.X, 0, d.Z).Magnitude
end

-- 여러 파트를 한 덩어리로 움직이기 (모두 Anchored)
local function rig(parts, baseCF)
	local r = { parts = {}, base = baseCF }
	for _, p in ipairs(parts) do
		table.insert(r.parts, { part = p, off = baseCF:ToObjectSpace(p.CFrame) })
	end
	function r.set(cf)
		r.base = cf
		for _, e in ipairs(r.parts) do
			e.part.CFrame = cf * e.off
		end
	end
	return r
end

function Hazards.build(M)
	local part, block, surfaceText = M.part, M.block, M.surfaceText
	local old = workspace:FindFirstChild("Hazards")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "Hazards"
	root.Parent = workspace

	------------------------------------------------------------
	-- 🚲 자전거 탄 행인: 공원 쪽 인도(z 60)를 왔다 갔다
	------------------------------------------------------------
	do
		local m = Instance.new("Model")
		m.Name = "Bike"
		m.Parent = root
		local y0 = 0.3
		local c = CFrame.new(0, y0, 60)
		local ps = {}
		local function add(props)
			props.CanCollide = false
			local p = part(m, props)
			table.insert(ps, p)
			return p
		end
		for _, dx in ipairs({ -1.6, 1.6 }) do
			add({
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.3, 2.2, 2.2),
				CFrame = c * CFrame.new(dx, 1.1, 0) * CFrame.Angles(0, math.rad(90), 0),
				Color = Color3.fromRGB(30, 30, 34),
			})
		end
		add({
			Name = "Frame",
			Size = Vector3.new(3.4, 0.25, 0.25),
			CFrame = c * CFrame.new(0, 1.9, 0),
			Color = Color3.fromRGB(220, 60, 50),
			Material = Enum.Material.Metal,
		})
		add({
			Name = "Rider",
			Size = Vector3.new(1, 2, 1.4),
			CFrame = c * CFrame.new(-0.2, 3.2, 0),
			Color = Color3.fromRGB(70, 120, 200),
		})
		add({
			Name = "RiderHead",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.2, 1.2, 1.2),
			CFrame = c * CFrame.new(-0.1, 4.8, 0),
			Color = Color3.fromRGB(240, 200, 160),
		})
		add({
			Name = "Helmet",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.35, 0.8, 1.35),
			CFrame = c * CFrame.new(-0.1, 5.25, 0),
			Color = Color3.fromRGB(250, 210, 60),
		})
		local r = rig(ps, c)
		local t = math.random() * 10
		local X = 120
		table.insert(movers, function(dt)
			t = t + dt
			-- 왕복 (속도 18 stud/s), 끝에서 방향 전환
			local period = 2 * X * 2 / 18
			local a = (t % period) / period
			local x, dir
			if a < 0.5 then
				x = -X + a * 2 * 2 * X
				dir = 1
			else
				x = X - (a - 0.5) * 2 * 2 * X
				dir = -1
			end
			local cf = CFrame.new(x, y0, 60) * CFrame.Angles(0, dir > 0 and 0 or math.pi, 0)
			r.set(cf)
		end)
		spots.bike = {
			hit = function(pos)
				return flat(pos, r.base.Position) < 3 and pos.Y < 8
			end,
		}
	end

	------------------------------------------------------------
	-- 🧱 살짝 튀어나온 보도블럭 (공원 쪽 인도)
	------------------------------------------------------------
	do
		local p = part(root, {
			Name = "LooseCurb",
			Size = Vector3.new(2, 0.35, 1.6),
			CFrame = CFrame.new(-30, 0.42, 59.2) * CFrame.Angles(math.rad(4), math.rad(8), 0),
			Color = Color3.fromRGB(168, 158, 150),
			Material = Enum.Material.Brick,
		})
		spots.curb = {
			hit = function(pos)
				return flat(pos, p.Position) < 1.7 and pos.Y < 6
			end,
		}
	end

	------------------------------------------------------------
	-- 🍌 바나나 껍질 (공원 길)
	------------------------------------------------------------
	do
		local p = part(root, {
			Name = "BananaPeel",
			Size = Vector3.new(0.9, 0.15, 0.5),
			CFrame = CFrame.new(25, 0.2, 80) * CFrame.Angles(0, math.rad(30), 0),
			Color = Color3.fromRGB(250, 220, 70),
			CanCollide = false,
		})
		for _, a in ipairs({ 60, 150, 260 }) do
			part(root, {
				Name = "Peel",
				Size = Vector3.new(0.7, 0.08, 0.3),
				CFrame = CFrame.new(25, 0.17, 80) * CFrame.Angles(0, math.rad(a), 0) * CFrame.new(0.5, 0, 0),
				Color = Color3.fromRGB(235, 205, 60),
				CanCollide = false,
			})
		end
		spots.banana = {
			hit = function(pos)
				return flat(pos, p.Position) < 1.6 and pos.Y < 6
			end,
		}
	end

	------------------------------------------------------------
	-- 🕳 뚜껑 열린 맨홀 (차도)
	------------------------------------------------------------
	do
		local hole = part(root, {
			Name = "Manhole",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.12, 2.6, 2.6),
			CFrame = CFrame.new(60, 0.12, 47) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(12, 12, 14),
			CanCollide = false,
		})
		part(root, {
			Name = "ManholeLid",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.2, 2.6, 2.6),
			CFrame = CFrame.new(62.4, 0.2, 48.2) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(80, 80, 86),
			Material = Enum.Material.DiamondPlate,
		})
		-- 주황 고깔 하나 (힌트)
		part(root, {
			Name = "Cone",
			Size = Vector3.new(0.9, 1.6, 0.9),
			Position = Vector3.new(58, 0.9, 45.5),
			Color = Color3.fromRGB(255, 130, 40),
		})
		spots.manhole = {
			hit = function(pos)
				return flat(pos, hole.Position) < 1.3 and pos.Y < 6
			end,
		}
	end

	------------------------------------------------------------
	-- 🪧 골목에 낮게 걸린 간판 (1호점과 2호점 사이)
	------------------------------------------------------------
	do
		local x, z = -45, -5
		block(root, "SignPost", Vector3.new(0.5, 7, 0.5), x - 3.5, 0, z, Color3.fromRGB(90, 90, 96), Enum.Material.Metal)
		part(root, {
			Name = "SignArm",
			Size = Vector3.new(4, 0.25, 0.25),
			Position = Vector3.new(x - 1.5, 6.8, z),
			Color = Color3.fromRGB(90, 90, 96),
			Material = Enum.Material.Metal,
		})
		local board = part(root, {
			Name = "LowSign",
			Size = Vector3.new(3.2, 1.6, 0.25),
			Position = Vector3.new(x, 5.6, z),
			Color = Color3.fromRGB(250, 236, 120),
			CanCollide = false,
		})
		surfaceText(board, Enum.NormalId.Front, "골목 분식", Color3.fromRGB(150, 40, 30))
		surfaceText(board, Enum.NormalId.Back, "골목 분식", Color3.fromRGB(150, 40, 30))
		spots.sign = {
			hit = function(pos)
				local d = pos - board.Position
				return math.abs(d.X) < 1.8 and math.abs(d.Z) < 1.2 and pos.Y > 1.5 and pos.Y < 6
			end,
		}
	end

	------------------------------------------------------------
	-- 🧊 그늘진 빙판길 (공원 왼쪽)
	------------------------------------------------------------
	do
		local p = part(root, {
			Name = "IcePatch",
			Size = Vector3.new(10, 0.06, 6),
			Position = Vector3.new(-60, 0.1, 80),
			Color = Color3.fromRGB(200, 230, 250),
			Material = Enum.Material.Ice,
			Transparency = 0.15,
			CanCollide = false,
		})
		spots.ice = {
			hit = function(pos)
				local d = pos - p.Position
				return math.abs(d.X) < 5 and math.abs(d.Z) < 3 and pos.Y < 6
			end,
		}
	end

	------------------------------------------------------------
	-- ⚽ 공원 축구 골대 + 가끔 날아오는 공
	------------------------------------------------------------
	do
		local gx, gz = 32, 104
		for _, dz in ipairs({ -4, 4 }) do
			block(root, "GoalPost", Vector3.new(0.4, 5, 0.4), gx, 0, gz + dz, Color3.new(1, 1, 1))
		end
		part(root, {
			Name = "GoalBar",
			Size = Vector3.new(0.4, 0.4, 8.4),
			Position = Vector3.new(gx, 5.2, gz),
			Color = Color3.new(1, 1, 1),
		})
		part(root, {
			Name = "GoalNet",
			Size = Vector3.new(0.1, 5, 8),
			Position = Vector3.new(gx + 2, 2.5, gz),
			Color = Color3.new(1, 1, 1),
			Transparency = 0.6,
			Material = Enum.Material.ForceField,
			CanCollide = false,
		})
		local ball = part(root, {
			Name = "SoccerBall",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.4, 1.4, 1.4),
			Position = Vector3.new(6, 0.7, gz),
			Color = Color3.fromRGB(245, 245, 245),
			CanCollide = false,
		})
		local from = Vector3.new(6, 0.7, gz)
		local to = Vector3.new(gx + 1, 2.5, gz)
		local t = 0
		local flying = false
		table.insert(movers, function(dt)
			t = t + dt
			local cycle = t % 6 -- 6초마다 한 번 슛 (1.4초 비행)
			if cycle < 1.4 then
				local a = cycle / 1.4
				local pos = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * 4.5, math.sin(a * math.pi * 2) * 1.5)
				ball.CFrame = CFrame.new(pos) * CFrame.Angles(a * 12, a * 7, 0)
				flying = true
			else
				local back = math.min(1, (cycle - 1.4) / 4)
				ball.CFrame = CFrame.new(to:Lerp(from, back) * Vector3.new(1, 0, 1) + Vector3.new(0, 0.7, 0))
				flying = false
			end
		end)
		spots.ball = {
			hit = function(pos)
				return flying and (pos - ball.Position).Magnitude < 3
			end,
		}
	end

	------------------------------------------------------------
	-- 📦 엄청 무거운 택배 상자 (3호점 앞마당) — 직접 들어봐야 다침
	------------------------------------------------------------
	do
		local o = Vector3.new(100, 0, 25)
		local box = block(root, "HeavyBox", Vector3.new(2.6, 2, 2.2), o.X, 0, o.Z, Color3.fromRGB(190, 150, 100), Enum.Material.Cardboard)
		surfaceText(box, Enum.NormalId.Front, "취급주의 🔺\n무거움 (98kg)", Color3.fromRGB(120, 60, 30))
		part(root, {
			Name = "Tape",
			Size = Vector3.new(2.65, 0.05, 0.5),
			Position = Vector3.new(o.X, 2.02, o.Z),
			Color = Color3.fromRGB(220, 190, 120),
		})
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "LiftPrompt"
		prompt.ActionText = "들어보기"
		prompt.ObjectText = "택배 상자"
		prompt.HoldDuration = 0.6
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = box
		spots.box = { prompt = prompt }
	end

	return root
end

-- canHit(player) → bool, onHit(player, hazardId)
function Hazards.start(canHit, onHit)
	RunService.Heartbeat:Connect(function(dt)
		for _, f in ipairs(movers) do
			f(dt)
		end
	end)
	if spots.box and spots.box.prompt then
		spots.box.prompt.Triggered:Connect(function(player)
			if canHit(player) then
				onHit(player, "box")
			end
		end)
	end
	task.spawn(function()
		while true do
			task.wait(0.12)
			for _, player in ipairs(Players:GetPlayers()) do
				if canHit(player) then
					local char = player.Character
					local root = char and char:FindFirstChild("HumanoidRootPart")
					if root then
						local pos = root.Position
						for id, s in pairs(spots) do
							if s.hit and s.hit(pos) then
								onHit(player, id)
								break
							end
						end
					end
				end
			end
		end
	end)
end

return Hazards
