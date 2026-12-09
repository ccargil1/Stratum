--!strict
const World = require("@game/ReplicatedStorage/ECS/World")
const Component = require("@game/ReplicatedStorage/ECS/Component")

const world = World.new()
const Health = Component.new<<number>>("Health")
const entity = world:CreateEntity()

world:Set(entity, Health, 100)
world:Set(entity, Health, "hello")

const health = world:Get(entity, Health)