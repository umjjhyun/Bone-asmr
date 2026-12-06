-- 작은 도우미 함수들

local TweenService = game:GetService("TweenService")

local Util = {}

-- Instance 만들기: Util.new("Frame", {Size = ..., Parent = ...}, {자식들})
function Util.new(className, props, children)
	local obj = Instance.new(className)
	local parent = nil
	if props then
		for k, v in pairs(props) do
			if k == "Parent" then
				parent = v
			else
				obj[k] = v
			end
		end
	end
	if children then
		for _, c in ipairs(children) do
			c.Parent = obj
		end
	end
	if parent then
		obj.Parent = parent
	end
	return obj
end

function Util.corner(px)
	return Util.new("UICorner", { CornerRadius = UDim.new(0, px) })
end

function Util.round()
	return Util.new("UICorner", { CornerRadius = UDim.new(0.5, 0) })
end

function Util.stroke(color, thickness, transparency)
	return Util.new("UIStroke", {
		Color = color,
		Thickness = thickness or 2,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Util.tween(obj, time, props, style, direction)
	local tw = TweenService:Create(
		obj,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		props
	)
	tw:Play()
	return tw
end

function Util.lerp(a, b, t)
	return a + (b - a) * t
end

function Util.clamp(x, a, b)
	if x < a then
		return a
	elseif x > b then
		return b
	end
	return x
end

function Util.pick(list)
	return list[math.random(1, #list)]
end

return Util
