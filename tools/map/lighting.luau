-- Task 8: clear sunny mid-afternoon lighting for the Cell Games look.
--
-- Run in Studio (Edit DataModel) by passing this file's text to execute_luau.
-- Idempotent: it reuses the existing Lighting children with the same names and
-- only assigns properties, so running it twice gives the same Lighting.
--
-- Recorded BEFORE this script was first run (Studio, 2026-12-16) so the
-- original look can be restored:
--   Lighting.ClockTime = 14.2 (14.199999809265137)
--   Lighting.GeographicLatitude = 41.733299255371094
--   Lighting.Brightness = 2
--   Lighting.Ambient = Color3.new(0.352941, 0.4, 0.439216)  -- RGB(90, 102, 112)
--   Lighting.OutdoorAmbient = Color3.new(0.541176, 0.611765, 0.65098)  -- RGB(138, 156, 166)
--   Lighting.FogStart = 200
--   Lighting.FogEnd = 1150
--   Lighting.FogColor = Color3.new(0.784314, 0.886275, 0.933333)  -- RGB(200, 226, 238)
--   Lighting.GlobalShadows = false
--   Lighting.EnvironmentDiffuseScale = 0.6
--   Lighting.EnvironmentSpecularScale = 0.6
--   Lighting.ExposureCompensation = 0
--   Lighting.Atmosphere: Density = 0.2, Offset = 0.08, Glare = 0.1, Haze = 0.7,
--     Color = Color3.new(0.745098, 0.862745, 0.909804)  -- RGB(190, 220, 232)
--     Decay = Color3.new(0.54902, 0.658824, 0.729412)  -- RGB(140, 168, 186)
--   Lighting.ColorGrading (ColorGradingEffect): Enabled = true,
--     TonemapperPreset = Enum.TonemapperPreset.Retro
--     (ColorGradingEffect has no Brightness/Contrast/Saturation properties.)
--   Lighting.Bloom (BloomEffect): Enabled = true, Intensity = 0, Size = 24,
--     Threshold = 0.95
--   No ColorCorrectionEffect, Sky, SunRaysEffect or DepthOfFieldEffect existed.
--
-- Restoring the old look: set the values above back (and destroy the
-- ColorCorrection named "LightingTune" this script adds).
--
-- Ruling: the plan asks to raise ColorGrading saturation by about +0.15, but
-- ColorGradingEffect only has TonemapperPreset. Saturation lives on
-- ColorCorrectionEffect, so this script adds one named "LightingTune" with
-- Saturation = 0.18 (+ ~0.15 over the default 0 of the old look) and a small
-- Contrast = 0.06, and leaves the existing ColorGradingEffect (Retro
-- tonemapper) untouched.

local Lighting = game:GetService("Lighting")

-- Final tuned values. Tuning history (screenshots vs the Cell Games
-- reference): the plan's starting set (Brightness 2.6, Density 0.25, Saturation
-- 0.15, Contrast 0, Bloom 0.2) already produced crisp, coloured mountains,
-- vivid grass and a bright blue sky; lowering Brightness to 2.3, Density to 0.2
-- and adding a small Contrast (0.06) with Saturation 0.18 deepened the darks
-- (spire bases, rim, grout) and sharpened the hills while keeping the grass
-- vivid. Bloom 0.15 stays under the 0.4 cap with Threshold 1.5.
local CLOCK_TIME = 14
local BRIGHTNESS = 2.3
local FOG_START = 200
local FOG_END = 100000

local ATMOSPHERE = {
	Density = 0.2,
	Offset = 0.1,
	Glare = 0,
	Haze = 0,
	Color = Color3.fromRGB(199, 222, 238),
	Decay = Color3.fromRGB(110, 145, 175),
}

-- ColorCorrectionEffect (old look = no effect at all: Saturation 0, Contrast 0).
local SATURATION = 0.18
local CONTRAST = 0.06

-- Bloom kept low and thresholded so the bright grass/sky does not glow.
local BLOOM = {
	Intensity = 0.15,
	Size = 24,
	Threshold = 1.5,
}

Lighting.ClockTime = CLOCK_TIME
Lighting.Brightness = BRIGHTNESS
Lighting.FogStart = FOG_START
Lighting.FogEnd = FOG_END

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
if atmosphere == nil then
	atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "Atmosphere"
	atmosphere.Parent = Lighting
end
for property, value in ATMOSPHERE do
	atmosphere[property] = value
end

local colorCorrection = Lighting:FindFirstChild("LightingTune")
if colorCorrection == nil or not colorCorrection:IsA("ColorCorrectionEffect") then
	if colorCorrection ~= nil then
		colorCorrection:Destroy()
	end
	colorCorrection = Instance.new("ColorCorrectionEffect")
	colorCorrection.Name = "LightingTune"
	colorCorrection.Parent = Lighting
end
colorCorrection.Enabled = true
colorCorrection.Saturation = SATURATION
colorCorrection.Contrast = CONTRAST

local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
if bloom == nil then
	bloom = Instance.new("BloomEffect")
	bloom.Name = "Bloom"
	bloom.Parent = Lighting
end
bloom.Enabled = true
for property, value in BLOOM do
	bloom[property] = value
end

return string.format(
	"Lighting set: ClockTime=%s Brightness=%s FogEnd=%s Atmosphere(Density=%s Offset=%s Haze=%s Glare=%s) ColorCorrection.Saturation=%s Contrast=%s Bloom(Intensity=%s Threshold=%s)",
	tostring(Lighting.ClockTime),
	tostring(Lighting.Brightness),
	tostring(Lighting.FogEnd),
	tostring(atmosphere.Density),
	tostring(atmosphere.Offset),
	tostring(atmosphere.Haze),
	tostring(atmosphere.Glare),
	tostring(colorCorrection.Saturation),
	tostring(colorCorrection.Contrast),
	tostring(bloom.Intensity),
	tostring(bloom.Threshold)
)
