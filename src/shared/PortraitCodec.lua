-- Decodes the base64 RGB pixel data in src/shared/portraits into RGBA bytes. Pure buffer math with no
-- instances, so it runs under lune as well as in Studio.

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local PortraitCodec = {}

local valueOfCharacter = {}
for index = 1, #ALPHABET do
	valueOfCharacter[string.byte(ALPHABET, index)] = index - 1
end

-- text is base64 for width * height * 3 bytes (red, green, blue per pixel, no padding). Returns
-- width * height * 4 bytes with the alpha channel set to 255.
function PortraitCodec.decodeToRgba(text: string, width: number, height: number): buffer
	assert(#text == width * height * 4, "portrait data has the wrong length")
	local rgba = buffer.create(width * height * 4)
	local channelIndex = 0 -- 0 = red, 1 = green, 2 = blue
	local writeOffset = 0
	for position = 1, #text, 4 do
		local a, b, c, d = string.byte(text, position, position + 3)
		local group = valueOfCharacter[a] * 262144 + valueOfCharacter[b] * 4096 + valueOfCharacter[c] * 64 + valueOfCharacter[d]
		for shift = 16, 0, -8 do
			buffer.writeu8(rgba, writeOffset, bit32.band(bit32.rshift(group, shift), 255))
			writeOffset += 1
			channelIndex += 1
			if channelIndex == 3 then
				buffer.writeu8(rgba, writeOffset, 255)
				writeOffset += 1
				channelIndex = 0
			end
		end
	end
	return rgba
end

return PortraitCodec
