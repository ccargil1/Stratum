--!strict
const World = require("@game/ReplicatedStorage/ECS/World")
const Component = require("@game/ReplicatedStorage/ECS/Component")

return function()
    const world = World.new()

    const Health = Component.new<<number>>("TestHealth")
    const Position = Component.new<<Vector3>>("TestPosition")

    -- Entity creation
    const entity = world:CreateEntity()

    assert(world:IsAlive(entity), "Created entity should be alive")

    -- Component insertion
    world:Set(entity, Health, 100)

    assert(world:Has(entity, Health), "Entity should have Health")
    assert(world:Get(entity, Health) == 100, "Health should equal 100")

    -- Component update
    world:Set(entity, Health, 50)

    assert(world:Get(entity, Health) == 50, "Health should equal 50")

    -- Component removal
    world:Remove(entity, Health)

    assert(not world:Has(entity, Health), "Health should be removed")
    assert(world:Get(entity, Health) == nil, "Removed component should return nil")

    -- Entity destruction
    world:DestroyEntity(entity)

    assert(not world:IsAlive(entity), "Destroyed entity should not be alive")

        -- Create entities with different component combinations
    const entity1 = world:CreateEntity()
    const entity2 = world:CreateEntity()
    const entity3 = world:CreateEntity()

    world:Set(entity1, Health, 100)
    world:Set(entity1, Position, Vector3.new(1, 2, 3))

    world:Set(entity2, Health, 75)

    world:Set(entity3, Health, 50)
    world:Set(entity3, Position, Vector3.new(4, 5, 6))

    -- Test single-component queries
    local count = 0

    for entity, health in world:Query(Health) do
        assert(health == world:Get(entity, Health))
        count += 1
    end

    assert(count == 3, "Expected 3 entities with Health")

    -- Test multi-component queries
    count = 0

    for entity, health, position in world:Query(Health, Position) do
        assert(entity ~= entity2, "Entity2 should not match")
        assert(health == world:Get(entity, Health))
        assert(position == world:Get(entity, Position))

        count += 1
    end

    assert(count == 2, "Expected 2 matching entities")

    -- Test reversed component order
    count = 0

    for entity, position, health in world:Query(Position, Health) do
        assert(position == world:Get(entity, Position))
        assert(health == world:Get(entity, Health))

        count += 1
    end

    assert(count == 2, "Reversed query should match 2 entities")

    -- Test skipping non-matching candidates
    const Velocity = Component.new<<Vector3>>("TestVelocity")

    world:Set(entity2, Velocity, Vector3.zero)
    world:Set(entity3, Velocity, Vector3.one)

    count = 0

    for entity, position, velocity in world:Query(Position, Velocity) do
        assert(entity == entity3)
        assert(position == Vector3.new(4, 5, 6))
        assert(velocity == Vector3.one)

        count += 1
    end

    assert(count == 1, "Expected exactly one matching entity")

    -- Test unallocated component storage
    const Armor = Component.new<<number>>("TestArmor")

    const emptyIterator = world:Query(Armor)
    assert(emptyIterator() == nil, "Unallocated storage should produce no results")

    -- Test boolean component values
    const Active = Component.new<<boolean>>("TestActive")

    world:Set(entity1, Active, false)

    assert(world:Has(entity1, Active))
    assert(world:Get(entity1, Active) == false)

    count = 0

    for entity, active in world:Query(Active) do
        assert(entity == entity1)
        assert(active == false)

        count += 1
    end

    assert(count == 1)

    -- Test destruction and component cleanup
    world:DestroyEntity(entity3)

    assert(not world:IsAlive(entity3))
    assert(not world:Has(entity3, Health))
    assert(world:Get(entity3, Position) == nil)

    count = 0

    for entity in world:Query(Health) do
        assert(entity ~= entity3)
        count += 1
    end

    assert(count == 2)

    -- Test recycled entity IDs
    const recycledEntity = world:CreateEntity()

    assert(recycledEntity ~= entity3)
    assert(world:IsAlive(recycledEntity))
    assert(not world:IsAlive(entity3))
    assert(not world:Has(recycledEntity, Health))
    assert(not world:Has(recycledEntity, Position))
    assert(not world:Has(recycledEntity, Velocity))

    print("[World]: All assertions passed!")
end