local PortraitCodec = require("../src/shared/PortraitCodec")
local data = require("../src/shared/portraits/TruongGiang")

-- "AAAA" is three zero bytes, "////" is three 0xFF bytes, "TWFu" is the ASCII text "Man"
local single = PortraitCodec.decodeToRgba("TWFu", 1, 1)
assert(buffer.len(single) == 4, "one pixel is four bytes")
assert(buffer.readu8(single, 0) == string.byte("M"), "red")
assert(buffer.readu8(single, 1) == string.byte("a"), "green")
assert(buffer.readu8(single, 2) == string.byte("n"), "blue")
assert(buffer.readu8(single, 3) == 255, "alpha is opaque")

local two = PortraitCodec.decodeToRgba("AAAA////AAAA////", 2, 2)
assert(buffer.readu8(two, 0) == 0 and buffer.readu8(two, 4) == 255, "pixels follow each other")
assert(buffer.readu8(two, 8) == 0 and buffer.readu8(two, 12) == 255, "second row")
assert(buffer.readu8(two, 15) == 255, "last alpha")

assert(not pcall(PortraitCodec.decodeToRgba, "AAAA", 2, 2), "wrong length is rejected")

-- the real portrait decodes to the full size, and alpha is 255 everywhere
local rgba = PortraitCodec.decodeToRgba(data.rgb, data.width, data.height)
assert(buffer.len(rgba) == data.width * data.height * 4, "portrait size")
for pixel = 0, data.width * data.height - 1 do
	assert(buffer.readu8(rgba, pixel * 4 + 3) == 255, "portrait alpha at " .. pixel)
end

print("portrait ok")
