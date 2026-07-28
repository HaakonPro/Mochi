-- Static requires instead of a dynamic `@self/{key}` auto-loader in
-- Elements/init.luau -- a runtime-built string isn't something a static
-- bundler (darklua) can trace, so it can't be included when everything
-- gets flattened into one file for distribution. Lives as a sibling of
-- Elements/ (not inside it as an init.luau) so its own requires are plain
-- sibling-descendant paths -- reaching into Elements/init.luau's *own*
-- children needs Roblox's special "@self" alias, which only resolves one
-- fixed way per bundler config and can't also cover this file's `src/`
-- -relative "@self" at the same time.
return {
	Button = require("./Elements/Button"),
	ColorPicker = require("./Elements/ColorPicker"),
	Divider = require("./Elements/Divider"),
	Dropdown = require("./Elements/Dropdown"),
	Image = require("./Elements/Image"),
	Input = require("./Elements/Input"),
	Keybind = require("./Elements/Keybind"),
	Loading = require("./Elements/Loading"),
	Paragraph = require("./Elements/Paragraph"),
	RangeSlider = require("./Elements/RangeSlider"),
	Section = require("./Elements/Section"),
	Segmented = require("./Elements/Segmented"),
	Slider = require("./Elements/Slider"),
	Toggle = require("./Elements/Toggle"),
	Viewport = require("./Elements/Viewport"),
}
