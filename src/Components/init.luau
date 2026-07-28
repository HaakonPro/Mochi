local Cache = {}

return setmetatable({}, {
	__index = function(_, key: string)
		if Cache[key] == nil then
			local ok, result = pcall(require, `@self/{key}`)
			assert(ok, `Mochi | Unknown component "{key}"`)
			Cache[key] = result
		end
		return Cache[key]
	end,
})
