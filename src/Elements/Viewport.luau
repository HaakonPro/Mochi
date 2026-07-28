local RunService = game:GetService("RunService")

local Creator = require("../Utils/Creator")

return function(
	parent: Instance,
	config: {
		Flag: string,
		Model: Instance,
		Height: number?,
		AutoRotate: boolean?,
		RotateSpeed: number?,
	},
	Mochi
)
	assert(config.Model, "Mochi | AddViewport requires a Model")

	local ViewportFrame = Creator:New("ViewportFrame", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, config.Height or 160),
			Parent = parent,
		},
		Theme = { BackgroundColor3 = "Surface" },
		Children = {
			Creator:New("UICorner"),
		},
	})

	local WorldModel = Creator:New("WorldModel", {
		Properties = { Parent = ViewportFrame },
	})

	local Camera = Creator:New("Camera", {
		Properties = { Parent = ViewportFrame },
	})
	ViewportFrame.CurrentCamera = Camera

	local modelClone = config.Model:Clone()
	modelClone.Parent = WorldModel

	-- Frames the model regardless of its size: distance is derived from its
	-- own bounding box instead of a fixed camera offset, so a tiny prop and
	-- a whole rig both end up filling the viewport sensibly.
	local function getBoundingInfo(inst: Instance): (CFrame, Vector3)
		if inst:IsA("Model") then
			return inst:GetBoundingBox()
		elseif inst:IsA("BasePart") then
			return inst.CFrame, inst.Size
		end
		local cframe, size = inst:IsA("PVInstance") and inst:GetPivot() or CFrame.new(), Vector3.new(4, 4, 4)
		return cframe, size
	end

	local center, size = getBoundingInfo(modelClone)
	local radius = math.max(size.X, size.Y, size.Z)
	local distance = radius * 1.6 + 2

	local angle = 0
	local function updateCamera()
		local offset = Vector3.new(math.sin(angle) * distance, distance * 0.35, math.cos(angle) * distance)
		Camera.CFrame = CFrame.lookAt(center.Position + offset, center.Position)
	end
	updateCamera()

	local Viewport = { Instance = ViewportFrame, Model = modelClone }

	if config.AutoRotate ~= false then
		local rotateSpeed = config.RotateSpeed or 0.5
		Creator:Connect(ViewportFrame, RunService.RenderStepped, function(dt: number)
			angle += dt * rotateSpeed
			updateCamera()
		end)
	end

	Creator:ReTheme(Mochi.CurrentTheme)

	return Viewport
end
