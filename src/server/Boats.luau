--!strict
-- Free boats at every dock. The owner steers from the helm (client/Boat moves it), their clones
-- stand on deck and a carried cage comes along. An empty boat is put away after a while.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Army = require(script.Parent.Army)

local WOOD, DARK = Color3.fromRGB(196, 132, 74), Color3.fromRGB(122, 76, 44)
local RED, WHITE, GOLD =
	Color3.fromRGB(226, 48, 48), Color3.fromRGB(248, 248, 248), Color3.fromRGB(255, 196, 40)
local SEA = Config.Sea
local SIZE = Config.Boat
local HELM = CFrame.new(0, 2.2, 12.5)

type Boat = { model: Model, deck: BasePart, seat: VehicleSeat, emptyAt: number? }
local boats: { [Player]: Boat } = {}

local Boats = {}
-- Set by the game: a line for one player.
Boats.tell = function(_player: Player, _line: string) end

local function build(owner: Player, at: CFrame): Boat
	local model = Instance.new("Model")
	model.Name = "Boat"
	model:SetAttribute("Owner", owner.UserId)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local wide, long = SIZE.wide, SIZE.long
	local deck = Instance.new("Part")
	local function add(made: BasePart, name: string, size: Vector3, spot: CFrame, color: Color3)
		made.Name, made.Size, made.CFrame, made.Color = name, size, at * spot, color
		made.Material = Enum.Material.SmoothPlastic
		made.TopSurface, made.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if made ~= deck then
			made.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = deck, made
			weld.Parent = made
		end
		made.Parent = model
	end
	local function block(name: string, size: Vector3, spot: CFrame, color: Color3, solid: boolean?)
		local made = Instance.new("Part")
		made.CanCollide = solid == true
		add(made, name, size, spot, color)
	end
	deck.Anchored = true
	add(deck, "Deck", Vector3.new(wide, 1, long), CFrame.identity, WOOD)
	model.PrimaryPart = deck
	block("Hull", Vector3.new(wide - 1, 3, long - 2), CFrame.new(0, -1.9, 0), DARK)
	block("Keel", Vector3.new(wide - 5, 1.6, long - 8), CFrame.new(0, -4, 0), RED)
	for step = 1, 3 do -- the bow narrows block by block
		block(
			"Bow",
			Vector3.new(wide - step * 4, 3.4, 2.4),
			CFrame.new(0, -1.2 + step * 0.3, -long / 2 - step * 2.4 + 1.2),
			if step == 3 then GOLD else DARK
		)
	end
	for side = -1, 1, 2 do
		block(
			"Side",
			Vector3.new(0.9, 2.6, long),
			CFrame.new(side * (wide / 2 - 0.45), 1.3, 0),
			RED,
			true
		)
		block(
			"Rail",
			Vector3.new(1.3, 0.5, long + 0.4),
			CFrame.new(side * (wide / 2 - 0.45), 2.8, 0),
			WHITE
		)
	end
	for plank = 1, 7 do
		block(
			"Plank",
			Vector3.new(wide - 2, 0.1, 0.25),
			CFrame.new(0, 0.52, -long / 2 + plank * long / 8),
			DARK
		)
	end
	block("Mast", Vector3.new(1, 24, 1), CFrame.new(0, 12, -17), DARK)
	for row = 0, 4 do -- a sail of steps, high enough to see under
		block(
			"Sail",
			Vector3.new(12 - row * 1.8, 2.3, 0.4),
			CFrame.new(0, 11.5 + row * 2.3, -16.2),
			if row % 2 == 0 then WHITE else RED
		)
	end
	block("Flag", Vector3.new(0.3, 2, 4), CFrame.new(0, 24.6, -14.8), GOLD)
	block("Wheel", Vector3.new(3, 3, 0.5), CFrame.new(0, 3.2, 8.6), GOLD)
	block("Helm", Vector3.new(0.9, 3, 0.9), CFrame.new(0, 1.8, 9.2), DARK)

	local seat = Instance.new("VehicleSeat")
	seat.MaxSpeed, seat.Torque, seat.TurnSpeed, seat.HeadsUpDisplay = 0, 0, 0, false
	add(seat, "Seat", Vector3.new(3, 1, 3), HELM * CFrame.new(0, -1, 0), DARK)

	-- moved by the client at the helm: see client/Boat
	local hold = Instance.new("Attachment")
	hold.Parent = deck
	local push = Instance.new("LinearVelocity")
	push.Name, push.Attachment0, push.MaxForce = "Push", hold, math.huge
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.Parent = deck
	local turn = Instance.new("AlignOrientation")
	turn.Name, turn.Attachment0, turn.Mode =
		"Turn", hold, Enum.OrientationAlignmentMode.OneAttachment
	turn.MaxTorque, turn.Responsiveness, turn.CFrame = math.huge, 60, at.Rotation
	turn.Parent = deck

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Steer"
	prompt.ActionText, prompt.ObjectText = "Steer", "Boat"
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 16, false
	prompt.Parent = seat
	prompt.Triggered:Connect(function(player)
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if player == owner and human and human.Health > 0 and not seat.Occupant then
			seat:Sit(human)
		end
	end)
	CollectionService:AddTag(model, "Boat")
	model.Parent = workspace
	return { model = model, deck = deck, seat = seat, emptyAt = os.clock() }
end

-- Someone who leaves the helm beside a dock steps onto it.
local function ashore(player: Player, boat: Boat)
	local at = boat.deck.Position * Vector3.new(1, 0, 1)
	for _, dock in Rules.docks() do
		local tip = dock.at + dock.way * Config.Dock
		local character = player.Character
		local human = character and character:FindFirstChildOfClass("Humanoid")
		if
			(tip - at).Magnitude < SIZE.long / 2 + 40
			and character
			and human
			and human.Health > 0
		then
			task.wait() -- the seat lets go first
			local spot = tip
				- dock.way * 9
				+ Vector3.new(0, SEA.water + Config.Bridge.over + 3.2, 0)
			character:PivotTo(CFrame.lookAlong(spot, -dock.way))
			return
		end
	end
end

function Boats.remove(player: Player)
	local boat = boats[player]
	if boat then
		boats[player] = nil
		boat.model:Destroy()
	end
end

-- A boat for a player at a dock; an older one of theirs goes away.
function Boats.take(player: Player, dock: Rules.Dock)
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not human or human.Health <= 0 or human.SeatPart then
		return
	end
	Boats.remove(player)
	local tip = dock.at + dock.way * (Config.Dock + SIZE.long / 2 + 5)
	local across = dock.way:Cross(Vector3.yAxis)
	local berth = tip
	for _, side in { 0, -1, 1, -2, 2 } do -- beside boats that lie here already
		berth = tip + across * side * (SIZE.wide + 5)
		local free = true
		for _, other in boats do
			free = free
				and ((other.deck.Position - berth) * Vector3.new(1, 0, 1)).Magnitude
					> SIZE.wide + 3
		end
		if free then
			break
		end
	end
	local deckAt = Vector3.new(berth.X, SEA.water + SIZE.deck - 0.5, berth.Z)
	local boat = build(player, CFrame.lookAlong(deckAt, dock.way))
	boats[player] = boat
	boat.seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local rider = boat.seat.Occupant
		local who = rider and Players:GetPlayerFromCharacter(rider.Parent)
		if who and who ~= player then
			task.defer(function() -- someone else's boat
				if rider then
					rider.Sit = false
				end
			end)
			return
		end
		boat.deck.Anchored = who == nil
		local steer = boat.seat:FindFirstChildOfClass("ProximityPrompt")
		if steer then
			steer.Enabled = who == nil
		end
		if who then
			boat.deck:SetNetworkOwner(player)
		elseif boats[player] == boat then
			ashore(player, boat)
		end
	end)
	boat.seat:Sit(human)
	Boats.tell(player, "Steer to the far shore! Jump to step off")
end

function Boats.start(ground: Instance)
	for index, dock in Rules.docks() do
		local bell = (ground:FindFirstChild("Dock" .. index) :: Instance):FindFirstChild("Bell")
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText = "Take a boat", "Free boats"
		prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 22, false
		prompt.Parent = bell
		prompt.Triggered:Connect(function(player)
			if Army.leaders[player] then
				Boats.take(player, dock)
			end
		end)
	end
	Players.PlayerRemoving:Connect(Boats.remove)
end

-- Tells the army who is at sea, and puts away boats nobody is on.
function Boats.step()
	for player, leader in Army.leaders do
		local boat = boats[player]
		leader.boat = nil
		if boat and leader.alive then
			local root = (player.Character :: any):FindFirstChild("HumanoidRootPart") :: BasePart?
			local at = root and boat.deck.CFrame:PointToObjectSpace(root.Position)
			if
				at
				and math.abs(at.X) < SIZE.wide / 2
				and math.abs(at.Z) < SIZE.long / 2
				and at.Y > 0
				and at.Y < 16
			then
				leader.boat = boat.deck.CFrame
			end
		end
		if boat then
			if leader.boat then
				boat.emptyAt = nil
			else
				boat.emptyAt = boat.emptyAt or os.clock()
				if os.clock() - (boat.emptyAt :: number) > SIZE.alone then
					Boats.remove(player)
				end
			end
		end
	end
end

return Boats
