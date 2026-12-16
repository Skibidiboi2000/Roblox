-- (Re)creates ServerStorage.MapTools.MapLayout from MapLayout.luau.
-- Before sending via execute_luau, replace the LAYOUT_SOURCE marker
-- with the full text of tools/map/MapLayout.luau (inside the [==[ ]==] string).
-- The ModuleScript is recreated fresh every time because require caches by instance.

local ServerStorage = game:GetService("ServerStorage")

local tools = ServerStorage:FindFirstChild("MapTools")
if tools == nil then
	tools = Instance.new("Folder")
	tools.Name = "MapTools"
	tools.Parent = ServerStorage
end

local old = tools:FindFirstChild("MapLayout")
if old ~= nil then
	old:Destroy()
end

local module = Instance.new("ModuleScript")
module.Name = "MapLayout"
module.Source = [==[--[[LAYOUT_SOURCE]]]==]
module.Parent = tools

local MapLayout = require(module)
return #MapLayout.tiles()
