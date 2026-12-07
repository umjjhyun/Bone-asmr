-- 마을 가게 화면: 인테리어 가게(💰 큰 공사 / 💎 데코) · 보험사(환자 보험)
-- 실제 구매는 서버 Remotes.Shop 이 처리하고, 돈/보석/보유 목록은 player 속성으로 받음

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(script.Parent:WaitForChild("Util"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local new = Util.new

local Shop = {}

local player = Players.LocalPlayer
local FONT = Enum.Font.GothamBold
local FONT_REG = Enum.Font.Gotham
local PAPER = Color3.fromRGB(252, 248, 240)
local INK = Color3.fromRGB(50, 40, 34)
local GREEN = Color3.fromRGB(46, 110, 86)
local GREY = Color3.fromRGB(200, 194, 186)

local gui, panel, titleLabel, walletLabel, list, msgLabel
local kind = nil
local conns = {}

local function json(attr)
	local raw = player:GetAttribute(attr)
	if type(raw) ~= "string" then
		return {}
	end
	local ok, t = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return ok and type(t) == "table" and t or {}
end

local function money()
	return player:GetAttribute("Money") or 0
end

local function gems()
	return player:GetAttribute("Gems") or 0
end

local function clearList()
	for _, c in ipairs(list:GetChildren()) do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end

local order = 0
local function header(text)
	order = order + 1
	new("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		Text = text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = FONT,
		TextSize = 17,
		TextColor3 = GREEN,
		ZIndex = 42,
		Parent = list,
	})
end

-- 한 줄: 이름 / 설명 / 버튼
local function row(name, desc, btnText, enabled, onClick, swatch)
	order = order + 1
	local f = new("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 48),
		BackgroundColor3 = Color3.fromRGB(255, 253, 248),
		ZIndex = 42,
		Parent = list,
	}, { Util.corner(10), Util.stroke(Color3.fromRGB(220, 210, 196), 1) })
	local x = 12
	if swatch then
		new("Frame", {
			Position = UDim2.new(0, 10, 0.5, -12),
			Size = UDim2.fromOffset(24, 24),
			BackgroundColor3 = swatch,
			ZIndex = 43,
			Parent = f,
		}, { Util.corner(6), Util.stroke(INK, 1) })
		x = 42
	end
	new("TextLabel", {
		Position = UDim2.new(0, x, 0, 4),
		Size = UDim2.new(1, -x - 120, 0, 22),
		BackgroundTransparency = 1,
		Text = name,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = FONT,
		TextSize = 15,
		TextColor3 = INK,
		ZIndex = 43,
		Parent = f,
	})
	new("TextLabel", {
		Position = UDim2.new(0, x, 0, 25),
		Size = UDim2.new(1, -x - 120, 0, 18),
		BackgroundTransparency = 1,
		Text = desc,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = FONT_REG,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(120, 104, 90),
		ZIndex = 43,
		Parent = f,
	})
	local b = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(104, 34),
		BackgroundColor3 = enabled and GREEN or GREY,
		Text = btnText,
		Font = FONT,
		TextSize = 14,
		TextColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = enabled,
		ZIndex = 43,
		Parent = f,
	}, { Util.corner(10) })
	if enabled then
		b.Activated:Connect(onClick)
	end
end

local function call(action, id)
	Sfx.play("tap", 0.6)
	local fn = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Shop")
	local ok, a, b = pcall(function()
		return fn:InvokeServer(action, id)
	end)
	if ok and a then
		Sfx.play("chime", 0.6)
		msgLabel.TextColor3 = GREEN
	else
		msgLabel.TextColor3 = Color3.fromRGB(200, 60, 50)
	end
	msgLabel.Text = tostring(ok and b or a)
end

local function buildInterior()
	local upg = json("Upg")
	local owned = json("Owned")
	local equip = json("Equip")
	header("큰 공사 · 💰")
	for _, u in ipairs(Config.Upgrades) do
		local have = upg[u.id] == true
		row(
			u.name,
			u.desc .. " · 💰 " .. u.price,
			have and "완료" or "구매",
			not have and money() >= u.price,
			function()
				call("upgrade", u.id)
			end
		)
	end
	local slots = { { "bed", "침대" }, { "cabinet", "약서랍장" }, { "partition", "칸막이" }, { "floor", "바닥" } }
	for _, sl in ipairs(slots) do
		header("데코 · " .. sl[2] .. " · 💎")
		for _, d in ipairs(Config.Decor) do
			if d.slot == sl[1] then
				local isOn = (equip[d.slot] or Config.DecorDefault[d.slot]) == d.id
				local has = d.gems == 0 or owned[d.id] == true
				local text, enabled
				if isOn then
					text, enabled = "장착 중", false
				elseif has then
					text, enabled = "장착", true
				else
					text, enabled = "💎 " .. d.gems, gems() >= d.gems
				end
				row(d.name, has and "보유" or ("💎 " .. d.gems), text, enabled, function()
					call("decor", d.id)
				end, Color3.fromHex(d.color))
			end
		end
	end
	if #Config.GemProducts > 0 then
		header("💎 충전")
		for _, prod in ipairs(Config.GemProducts) do
			row(prod.label or ("💎 " .. prod.gems), "Robux", "충전", true, function()
				MarketplaceService:PromptProductPurchase(player, prod.id)
			end)
		end
	end
end

local function buildInsurance()
	local cur = Config.InsuranceById[player:GetAttribute("Ins") or "none"] or Config.Insurance[1]
	header("의료보험 · 치료 끝날 때마다 보험금")
	for _, t in ipairs(Config.Insurance) do
		if t.price > 0 then
			local isCur = t.id == cur.id
			local lower = t.index < cur.index
			local text = isCur and "가입 중" or (lower and "—" or "가입")
			row(
				t.name,
				"가입비 💰 " .. t.price .. " · 보험금 💰 " .. t.payout .. " / 치료",
				text,
				not isCur and not lower and money() >= t.price,
				function()
					call("insurance", t.id)
				end
			)
		end
	end
	header("의심도 100% 넘으면 보험금 거절 · 시간 지나면 내려감")
end

local function refresh()
	if not panel or not panel.Visible then
		return
	end
	clearList()
	order = 0
	local w = "💰 " .. money() .. "   💎 " .. gems()
	if kind == "insurance" then
		titleLabel.Text = "🛡 보험사"
		local cur = Config.InsuranceById[player:GetAttribute("Ins") or "none"] or Config.Insurance[1]
		local sus = math.floor(player:GetAttribute("Suspicion") or 0)
		w = w .. "   · " .. cur.name .. " · 의심도 " .. sus .. "%"
		buildInsurance()
	else
		titleLabel.Text = "🛋 인테리어 가게"
		buildInterior()
	end
	walletLabel.Text = w
end

local function build()
	panel = new("TextButton", {
		Name = "ShopPanel",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Text = "",
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 40,
		Parent = gui,
	})
	local page = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.86, 0.84),
		BackgroundColor3 = PAPER,
		Active = true,
		ZIndex = 41,
		Parent = panel,
	}, {
		Util.corner(18),
		Util.stroke(INK, 4),
		new("UISizeConstraint", { MaxSize = Vector2.new(620, 560) }),
	})
	titleLabel = new("TextLabel", {
		Position = UDim2.new(0, 18, 0, 10),
		Size = UDim2.new(1, -80, 0, 30),
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = FONT,
		TextSize = 22,
		TextColor3 = INK,
		ZIndex = 42,
		Parent = page,
	})
	walletLabel = new("TextLabel", {
		Position = UDim2.new(0, 18, 0, 40),
		Size = UDim2.new(1, -36, 0, 20),
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = FONT,
		TextSize = 14,
		TextColor3 = Color3.fromRGB(150, 100, 30),
		ZIndex = 42,
		Parent = page,
	})
	local close = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(40, 34),
		BackgroundColor3 = INK,
		Text = "✕",
		Font = FONT,
		TextSize = 20,
		TextColor3 = Color3.new(1, 1, 1),
		Modal = true,
		ZIndex = 43,
		Parent = page,
	}, { Util.corner(10) })
	close.Activated:Connect(function()
		Shop.close()
	end)
	list = new("ScrollingFrame", {
		Position = UDim2.new(0, 14, 0, 66),
		Size = UDim2.new(1, -28, 1, -100),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 42,
		Parent = page,
	}, {
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	msgLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 18, 1, -8),
		Size = UDim2.new(1, -36, 0, 22),
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Font = FONT,
		TextSize = 14,
		TextColor3 = GREEN,
		ZIndex = 42,
		Parent = page,
	})
end

function Shop.init(screenGui)
	gui = screenGui
	build()
	for _, a in ipairs({ "Money", "Gems", "Ins", "Upg", "Owned", "Equip" }) do
		table.insert(conns, player:GetAttributeChangedSignal(a):Connect(refresh))
	end
end

function Shop.open(k)
	kind = k
	msgLabel.Text = ""
	panel.Visible = true
	Sfx.play("tap", 0.5)
	refresh()
end

function Shop.close()
	if panel then
		panel.Visible = false
	end
end

function Shop.isOpen()
	return panel ~= nil and panel.Visible
end

return Shop
