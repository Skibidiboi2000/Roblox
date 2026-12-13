-- Minimal stand-in for the Roblox global the shared modules touch, so they load under lune.
Color3 = {
	fromRGB = function(r, g, b)
		return { R = r / 255, G = g / 255, B = b / 255 }
	end,
}

return {}
