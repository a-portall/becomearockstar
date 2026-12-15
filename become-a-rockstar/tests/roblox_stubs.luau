-- Minimal Roblox stand-ins so shared modules can load in the plain Luau CLI.
local function enumProxy(path)
	return setmetatable({ _path = path }, {
		__index = function(self, key)
			return enumProxy(self._path .. "." .. key)
		end,
	})
end

Enum = enumProxy("Enum")
Color3 = {
	fromRGB = function(r, g, b)
		return { r = r, g = g, b = b }
	end,
}
