-- UI click sound routed through a SoundGroup so Mute can silence it.

local SoundService = game:GetService("SoundService")

local CLICK_SOUND_ID = "rbxasset://sounds/button.wav" -- built-in placeholder, swap for a custom asset id

local UiSounds = {}
UiSounds.__index = UiSounds

function UiSounds.new()
	local self = setmetatable({}, UiSounds)

	self.group = Instance.new("SoundGroup")
	self.group.Name = "SelectionAudio"
	self.group.Parent = SoundService

	self.click = Instance.new("Sound")
	self.click.Name = "Click"
	self.click.SoundId = CLICK_SOUND_ID
	self.click.SoundGroup = self.group
	self.click.Parent = SoundService
	return self
end

function UiSounds:playClick()
	self.click.TimePosition = 0
	self.click:Play()
end

function UiSounds:setMuted(muted: boolean)
	self.group.Volume = if muted then 0 else 1
end

return UiSounds
