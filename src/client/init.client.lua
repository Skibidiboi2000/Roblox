local ReplicatedStorage = game:GetService("ReplicatedStorage")

local catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterCatalog"))
catalog.validate()

local ShowcaseChamber = require(script:WaitForChild("ShowcaseChamber"))

local chamber = ShowcaseChamber.new()
print("CHAMBER READY")