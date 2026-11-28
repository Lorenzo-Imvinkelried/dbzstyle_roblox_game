--!strict
-- StarterPlayer/StarterPlayerScripts/Controllers/UI/UIPrimitives.luau
-- Constructores reutilizables de estilos, barras y soporte de arrastre (drag & persist) para ventanas.

local UserInputService = game:GetService("UserInputService")

local UIPrimitives = {}

local _savedPositions: { [string]: UDim2 } = {}

function UIPrimitives.AddCorner(inst: GuiObject, px: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = inst
	return c
end

function UIPrimitives.AddStroke(inst: GuiObject, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.Parent = inst
	return s
end

-- Elige texto oscuro o blanco nitido segun la luminancia real del fondo del boton
function UIPrimitives.ContrastTextColor(bg: Color3): Color3
	local luma = 0.299 * bg.R + 0.587 * bg.G + 0.114 * bg.B
	return if luma >= 0.54 then Color3.fromRGB(14, 18, 28) else Color3.fromRGB(246, 250, 255)
end

function UIPrimitives.MakeBar(parent: GuiObject, yOffset: number, labelStr: string, barColor: Color3): (Frame, TextLabel)
	local container = Instance.new("Frame")
	container.Size = UDim2.new(1, -28, 0, 22)
	container.Position = UDim2.fromOffset(14, yOffset)
	container.BackgroundColor3 = Color3.fromRGB(25, 30, 44)
	container.BorderSizePixel = 0
	container.Parent = parent
	UIPrimitives.AddCorner(container, 6)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = barColor
	fill.BorderSizePixel = 0
	fill.Parent = container
	UIPrimitives.AddCorner(fill, 6)

	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.new(1, -12, 1, 0)
	txt.Position = UDim2.fromOffset(6, 0)
	txt.BackgroundTransparency = 1
	txt.Text = labelStr
	txt.TextColor3 = Color3.new(1, 1, 1)
	txt.Font = Enum.Font.GothamBold
	txt.TextSize = 12
	txt.TextStrokeTransparency = 0.45
	txt.TextXAlignment = Enum.TextXAlignment.Left
	txt.ZIndex = 2
	txt.Parent = container

	return fill, txt
end

-- Hace cualquier ventana arrastrable desde su barra superior, acotada al viewport y recordando su posicion.
function UIPrimitives.MakeDraggable(windowFrame: Frame, dragHandle: GuiObject, persistKey: string)
	if _savedPositions[persistKey] then
		windowFrame.Position = _savedPositions[persistKey]
	end

	dragHandle.Active = true
	local dragging = false
	local dragStart = Vector2.zero
	local startPos = windowFrame.Position

	local moveConn: RBXScriptConnection? = nil
	local endConn: RBXScriptConnection? = nil

	local function stopDrag()
		dragging = false
		if moveConn then
			moveConn:Disconnect()
			moveConn = nil
		end
		if endConn then
			endConn:Disconnect()
			endConn = nil
		end
		_savedPositions[persistKey] = windowFrame.Position
	end

	dragHandle.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		dragging = true
		dragStart = Vector2.new(input.Position.X, input.Position.Y)
		startPos = windowFrame.Position

		if moveConn then
			moveConn:Disconnect()
		end
		if endConn then
			endConn:Disconnect()
		end

		moveConn = UserInputService.InputChanged:Connect(function(changed: InputObject)
			if not dragging then
				return
			end
			if changed.UserInputType ~= Enum.UserInputType.MouseMovement and changed.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			local delta = Vector2.new(changed.Position.X, changed.Position.Y) - dragStart
			local cam = workspace.CurrentCamera
			local viewSize = if cam then cam.ViewportSize else Vector2.new(1920, 1080)
			local absSize = windowFrame.AbsoluteSize

			local nextX = startPos.X.Offset + delta.X
			local nextY = startPos.Y.Offset + delta.Y
			local maxX = math.max(8, viewSize.X - absSize.X - 8)
			local maxY = math.max(8, viewSize.Y - absSize.Y - 8)

			local clamped = UDim2.fromOffset(math.clamp(nextX, 8, maxX), math.clamp(nextY, 8, maxY))
			windowFrame.Position = clamped
			_savedPositions[persistKey] = clamped
		end)

		endConn = UserInputService.InputEnded:Connect(function(ended: InputObject)
			if ended.UserInputType == Enum.UserInputType.MouseButton1 or ended.UserInputType == Enum.UserInputType.Touch then
				stopDrag()
			end
		end)
	end)

	windowFrame.AncestryChanged:Connect(function(_, parent)
		if not parent then
			stopDrag()
		end
	end)
end

return UIPrimitives
