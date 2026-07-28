local Creator = require("../Utils/Creator")

return function(
	parent: Instance,
	config: {
		Flag: string,
		Image: string | number,
		Height: number?,
		ScaleType: Enum.ScaleType?,
	},
	Mochi
)
	assert(config.Image, "Mochi | AddImage requires an Image")

	local ImageLabel = Creator:New("ImageLabel", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, config.Height or 120),
			Image = typeof(config.Image) == "number" and `rbxassetid://{config.Image}` or config.Image,
			ScaleType = config.ScaleType or Enum.ScaleType.Fit,
			Parent = parent,
		},
		Theme = { BackgroundColor3 = "Surface" },
		Children = {
			Creator:New("UICorner"),
		},
	})

	local Image = { Instance = ImageLabel }

	function Image:Set(image: string | number)
		ImageLabel.Image = typeof(image) == "number" and `rbxassetid://{image}` or image
	end

	Creator:ReTheme(Mochi.CurrentTheme)

	return Image
end
