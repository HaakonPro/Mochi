--// Variables
local binder = {}

--// Initialize
function binder.Wrap<T>(
	object: T,
	bindings: { [string]: (any) -> () },
	instance: Instance?,
	excludeSets: { [number]: any }?
): T
	local raw = object :: any
	local proxy = {}

	setmetatable(proxy, {
		__index = function(_, key)
			if raw[key] ~= nil then
				return raw[key]
			elseif instance then
				local ok, value = pcall(function()
					return instance[key]
				end)

				if ok then
					return value
				end
			end

			return
		end,

		__newindex = function(_, key, value)
			local handler = bindings[key]

			if handler then
				handler(value)

				if not (excludeSets and table.find(excludeSets, key)) then
					raw[key] = value
				end
			elseif instance then
				local ok, _ = pcall(function()
					instance[key] = value
				end)

				if not ok then
					raw[key] = value
				end
			else
				raw[key] = value
			end
		end,
	})

	return (proxy :: any) :: T
end

return binder
