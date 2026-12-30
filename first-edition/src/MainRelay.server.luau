local zl = script.Parent
local main = zl:WaitForChild("Main")
local loops = zl:WaitForChild("Loops")

main.Event:Connect(function(data)
	if type(data) ~= "table" then return end
	if data.header ~= "SetLoopData" then return end
	if not data.loop or not data.body then return end
	local loop = loops:GetChildren()[data.loop]
	if not loop then return end
	local loopBE = loop:FindFirstChild("Loop")
	if not loopBE then return end
	loopBE:Fire({header = "SetLoopData", body = data.body})
end)
