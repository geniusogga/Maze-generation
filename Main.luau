local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local NodeSpacing
local MazeWidth

local Maze = {}

type Node = {
	--[[
			Wall 1
	Wall 2	  Node  Wall 3
			Wall 4
	]]--
	
	Walls : {Wall1 : Part? , Wall2 : Part?, Wall3 : Part?, Wall4 : Part?};
	Position : Vector3;
	Visited : boolean;
}

--[[
	-- Improves Performance by caching all the values for the parts that build the maze so the script doesnt have to make a new instance everytime a maze prefab is needed
	-- Ensures consistent materials and colours for the given maze part
]]--
local floor = Instance.new("Part")
floor.Anchored = true
floor.Material = Enum.Material.Wood
floor.Color = Color3.new(0.513725, 0.321569, 0.101961)
floor.Position = Vector3.new(0,0,0)

local collum = Instance.new("Part")
collum.Material = Enum.Material.Metal
collum.Color = Color3.new(0.4, 0.3, 0.07)
collum.Anchored = true

local wall = Instance.new("Part")
wall.Material = Enum.Material.Limestone
wall.Color = Color3.new(0.2, 0.2, 0.2)
wall.CastShadow = false
wall.Anchored = true

--[[
	- Follows the dont repeat yourself principle by avoiding using the same code in multiple places
	- Each function clones the cached prefab stated above and positions and orients it to the given Offset
	- This ensures consisent setup for all maze prefabs and makes changing the code much simpler
]]--
local function createFloor()
	local clone = floor:Clone()
	clone.Parent = workspace.Maze
	return clone
end

local function createWall(currentNode : Node, Offset : Vector3)
	local clone = wall:Clone()
	clone.CFrame = CFrame.lookAt(currentNode.Position + Offset, currentNode.Position)
	clone.Parent = workspace.Maze
	return clone
end

local function createCollum(Position : Vector3 , Offset : Vector3)
	local clone = collum:Clone()
	clone.Position = Position + Offset
	clone.Parent = workspace.Maze
	return clone
end

--[[[
	createMazePrefabs
	- creates the Maze table to hold each of the nodes aswell as the surrounding walls
	- calculates wall, floor and collum size based on nodespacing and mazewidth
	- centres the maze to 0,0 for easier access + better view
	- ensures no duplicate walls are made and instead nodes share eachothers walls with adjacent nodes
	- for example a nodes bottom wall will be the nodes bellow it top wall
]]--
local function createMazePrefabs(_NodeSpacing : number, _MazeWidth : number)
	NodeSpacing = _NodeSpacing
	MazeWidth = _MazeWidth
	
	local PartSize = {
		X = NodeSpacing / 1.5;
		Y = NodeSpacing * 1.25;
		Z = NodeSpacing / 3;
	}
	
	wall.Size = Vector3.new(PartSize.X, PartSize.Y, PartSize.Z)
	
	collum.Size = Vector3.new(PartSize.X / 2, PartSize.Y, PartSize.Z)

	floor.Size = Vector3.new(NodeSpacing * MazeWidth , 0 , NodeSpacing * MazeWidth)
	

	workspace.Maze:ClearAllChildren()
	table.clear(Maze)
	
	local count = 1
		
	for x = 1 , MazeWidth do
		for y = 1 , MazeWidth do
			local currentNode : Node = {
				Walls = {};
				Position = Vector3.new(0,0,0);
				Visited = false;
			}
			
			local Offset

			if MazeWidth % 2 == 0 then
				Offset = Vector3.new(NodeSpacing * MazeWidth/2,0,-NodeSpacing * MazeWidth/2) + Vector3.new(NodeSpacing / 2 , 0 , -NodeSpacing/2)
			else
				Offset = Vector3.new(NodeSpacing * math.ceil(MazeWidth/2) ,0,-NodeSpacing * math.ceil(MazeWidth/2))
			end

			currentNode.Position = Vector3.new(-x * NodeSpacing , PartSize.Y / 2 ,y * NodeSpacing) + Offset

			currentNode.Walls.Wall1 = createWall(currentNode, Vector3.new(NodeSpacing/2,0,0))
			
			currentNode.Walls.Wall2 = createWall(currentNode, Vector3.new(0,0,-NodeSpacing/2))
			
			local collum = createCollum(currentNode.Position , Vector3.new(NodeSpacing / 2 ,0, -NodeSpacing / 2))
			
			Maze[count] = currentNode
			count += 1
		end
	end
	
	for index = 1 , #Maze do
		local currentNode = Maze[index]

		if index > #Maze - MazeWidth then
			local collum = createCollum(currentNode.Position , Vector3.new(-NodeSpacing / 2 ,0, -NodeSpacing / 2))

			currentNode.Walls.Wall4 = createWall(currentNode , Vector3.new(-NodeSpacing/2,0,0))
		else
			currentNode.Walls.Wall4 = Maze[index + MazeWidth].Walls.Wall1
		end

		if index % MazeWidth == 0 then
			local collum = createCollum(currentNode.Position , Vector3.new(NodeSpacing / 2 ,0, NodeSpacing / 2))
			currentNode.Walls.Wall3 = createWall(currentNode , Vector3.new(0,0,NodeSpacing/2))
		else 
			currentNode.Walls.Wall3 = Maze[index + 1].Walls.Wall2
		end
	end
	
	local floor = createFloor(Maze[1])
	floor.Parent = workspace.Maze
end

--[[
	- returns a list of the 4 potential nodes (up,down,left,right)
	
	-- because the maze is stored as a 1 dimensional array instead of a 2d grid we can use index math to reference all the surrounding nodes
	
	- some adjacent nodes will be out of bounds such as the node above and to the left of the first node
	- final loop filters all the nil values in the neighbouring nodes so the caller only recieves node objects
]]--
local function getNeighbouringNodes(nodeIndex : number)
	local _neighbouringNodes = {}
	
	_neighbouringNodes[1] = Maze[nodeIndex - MazeWidth]
	_neighbouringNodes[2] = Maze[nodeIndex - 1]
	_neighbouringNodes[3] = Maze[nodeIndex + 1]
	_neighbouringNodes[4] = Maze[nodeIndex + MazeWidth]
		
	local NeighbouringNodes = {}
	
	for _ , node in _neighbouringNodes do
		table.insert(NeighbouringNodes , node)
	end
	
	return NeighbouringNodes
end

--[[
	- Marks the node to visit as visited and then destroys the wall between the current node and it
	
	- it checks the node to visits position relative to the current position so it knows which wall to destroy
	- eg: if the currentNode was above the node to visit the current nodes bottom wall would be destroyed as well as the node to vists top wall (since they share the same wall)
	
	- it sets it to visit so the hunt and kill phase know to skip over it when checking for a valid node
	- destroying the wall between the to nodes carves a passage linking them together
]]--
local function VisitNode(currentNode : Node ,nodeToVisit : Node)
	local wallToDestroy
	nodeToVisit.Visited = true
	
	if currentNode.Position.X > nodeToVisit.Position.X then
		wallToDestroy = currentNode.Walls.Wall4
	elseif currentNode.Position.X < nodeToVisit.Position.X then
		wallToDestroy = currentNode.Walls.Wall1
	elseif currentNode.Position.Z > nodeToVisit.Position.Z then
		wallToDestroy= currentNode.Walls.Wall2
	elseif currentNode.Position.Z < nodeToVisit.Position.Z then
		wallToDestroy = currentNode.Walls.Wall3
	end
	
	wallToDestroy:Destroy()
end

--[[
	- Forward declares the variables so they can both reference eachother recursivley
	- Without this the Luau interpreter would through an error if one tried to reference the other
]]--
local killPhase
local huntPhase

--[[
	- Gets all adjacent nodes to the given index
	- If no neighbouring nodes exist the recursion ends and the Huntphase is called
	
	- Otherwise if adjacent nodes do exist:
	- It will pick a random node from the surrounding nodes 
	- Carve a passage between the node and the randomly selected node
	- Will recursivley loop starting from the selected index
	
	- This creates a path until a dead end is reached where then the huntPhase is called to check for another node to start the kill phase on
]]--
killPhase = function(index : number)
	local NeighbouringNodes = {}
	
	for index, node : Node in getNeighbouringNodes(index) do -- does this to filter out all the nil values
		if node.Visited == false then
			table.insert(NeighbouringNodes , node)
		end
	end
	
	local currentNode = Maze[index]
	
	if #NeighbouringNodes == 0 then
		huntPhase()
		return		
	end
	
	local randomNeighbouringNode = NeighbouringNodes[math.random(1,#NeighbouringNodes)]
	
	VisitNode(currentNode,randomNeighbouringNode)	
	killPhase(table.find(Maze , randomNeighbouringNode))
end

--[[
	- If all nodes are visited then the function exits and it can be said that the maze is generated
	
	- For each visited node with at least 1 unvisited neighour the search finds
	- It will select one of the unvisited neighbours at random
	- Carve a passage between the visited node and the randomly chosen one
	- It will then resume the killPhase, passing through the randomly chosen node
	
	- This ensures the algorithm will eventually visit all the nodes and create a perfect maze with no isolating areas
]]--
huntPhase = function()
	local count = 0
	
	for _ , node in Maze do
		if node.Visited == true then
			count += 1		
		end
	end
	
	if count == #Maze then
		print("generated Maze")
		return
	end
	
	for index , node in Maze do
		if node.Visited == false then
			continue
		end
		
		local NeighbouringNodes = {}
		
		for index, node : Node in getNeighbouringNodes(index) do
			if node.Visited == false then
				table.insert(NeighbouringNodes , node)
			end
		end
		
		
		if #NeighbouringNodes == 0 then 
			continue
		end
		
		local randomNeighbour = NeighbouringNodes[math.random(1,#NeighbouringNodes)]
		VisitNode(node , randomNeighbour)
		killPhase(table.find(Maze , randomNeighbour))
	end
end

--[[
	- Forward declares the connection so it can be cleaned up after called by disconnecting and setting it to nil
	
	- Calls the createMazePrefabs function to build the floor walls and collums of the maze
	- Starts the maze generation by calling the kill phase with a randomly selected node
	
	- Creates a visual indicator for the goal of the maze and the end node so the players know where to go
	
	- Moves all existing players to the starting node but also checks if any players join the game after the maze is created so they can be teleported to the start when they join
	
	- When the Maze end is touched 
		
	- It checks if the part that touched it was a player
	- and if that was true it disconnects the previous connection to prevent multiple triggers and generates a new maze after
]]--

local connection

local function generateMaze(_nodeSpacing, _mazeWidth)
	createMazePrefabs(_nodeSpacing , _mazeWidth)
	killPhase(math.random(1,#Maze))
	
	local MazeEnd = Instance.new("Part")
	MazeEnd.Size = Vector3.new(NodeSpacing / 3, MazeEnd.Size.Y ,NodeSpacing / 3)
	MazeEnd.Position = Maze[#Maze].Position - Vector3.new(0,(NodeSpacing * 1.25)/2,0)
	MazeEnd.Anchored = true
	MazeEnd.Parent = workspace

	local ParticleEmitter = Instance.new("ParticleEmitter")
	ParticleEmitter.Parent = MazeEnd
	
	task.spawn(function()
		while true do
			local random = Random.new(os.clock())

			MazeEnd.Material = Enum.Material:GetEnumItems()[math.random(1,#Enum.Material:GetEnumItems())]
			MazeEnd.Color = Color3.new(math.random(0,1) , math.random(0,1) , math.random(0,1))
			MazeEnd.Transparency = random:NextNumber()
			ParticleEmitter.Color = ColorSequence.new(Color3.new(math.random(0,1) , math.random(0,1) , math.random(0,1)))

			task.wait(.5)
		end
	end)


	for _ , player in Players:GetPlayers() do
		if player.Character == nil then
			continue
		end
		
		player.Character:PivotTo(CFrame.new(Maze[1].Position))
	end

	connection = MazeEnd.Touched:Connect(function(otherPart)
		if not Players:GetPlayerFromCharacter(otherPart.Parent) then
			return
		end
		
		local Player = Players:GetPlayerFromCharacter(otherPart.Parent)
		
		print(`{Player.Name} has completed the maze!`)
		generateMaze(_nodeSpacing , _mazeWidth)
		
		connection:Disconnect()
		connection = nil
	end)
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		if #Maze == 0 then
			return
		end
		
		character:PivotTo(CFrame.new(Maze[1].Position))
	end)
end)

generateMaze(20 , 10)
