-- Minimal stand-ins for the Roblox globals the shared modules touch, so they load under lune.
local function newColor(red: number, green: number, blue: number)
	local color = { R = red, G = green, B = blue }
	function color:Lerp(other, alpha: number)
		return newColor(
			self.R + (other.R - self.R) * alpha,
			self.G + (other.G - self.G) * alpha,
			self.B + (other.B - self.B) * alpha
		)
	end
	return color
end

Color3 = {
	new = newColor,
	fromRGB = function(red: number, green: number, blue: number)
		return newColor(red / 255, green / 255, blue / 255)
	end,
}

return {}
