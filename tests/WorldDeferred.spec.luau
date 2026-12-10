--!strict

const World = require("@game/ReplicatedStorage/ECS/World")
const Component = require("@game/ReplicatedStorage/ECS/Component")
const System = require("@game/ReplicatedStorage/ECS/System")

const Health = Component.new<<number>>("DeferredTestHealth")
const Position = Component.new<<Vector3>>("DeferredTestPosition")
const Active = Component.new<<boolean>>("DeferredTestActive")
const Stats = Component.new<<{ Damage: number }>>("DeferredTestStats")

return function()
    local passed = 0
    local failed = 0

    const function test(name: string, callback: () -> ())
        const success, result = pcall(callback)

        if success then
            passed += 1
            print(`[PASS] {name}`)
        else
            failed += 1
            warn(`[FAIL] {name}: {result}`)
        end
    end

    -- Deferred assignments

    test("DeferSet adds a component only after flushing", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DeferSet(entity, Health, 100)

        assert(not world:Has(entity, Health))
        assert(world:Get(entity, Health) == nil)

        world:Flush()

        assert(world:Has(entity, Health))
        assert(world:Get(entity, Health) == 100)
    end)

    test("DeferSet replaces an existing component", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:Set(entity, Health, 100)
        world:DeferSet(entity, Health, 50)

        assert(world:Get(entity, Health) == 100)

        world:Flush()

        assert(world:Get(entity, Health) == 50)
    end)

    test("DeferSet supports false values", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DeferSet(entity, Active, false)
        world:Flush()

        assert(world:Has(entity, Active))
        assert(world:Get(entity, Active) == false)
    end)

    test("DeferSet rejects nil values", function()
        const world = World.new()
        const entity = world:CreateEntity()

        const success, result = pcall(function()
            world:DeferSet(entity, Health, nil :: any)
        end)

        assert(not success)
        assert(string.find(tostring(result), "value must not be nil") ~= nil)

        world:Flush()

        assert(not world:Has(entity, Health))
    end)

    test("DeferSet rejects dead entities", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DestroyEntity(entity)

        const success, result = pcall(function()
            world:DeferSet(entity, Health, 100)
        end)

        assert(not success)
        assert(string.find(tostring(result), "entity is not alive") ~= nil)
    end)

    test("DeferSet stores table values by reference", function()
        const world = World.new()
        const entity = world:CreateEntity()
        const stats = { Damage = 10 }

        world:DeferSet(entity, Stats, stats)

        stats.Damage = 20

        world:Flush()

        const stored = world:Get(entity, Stats)

        assert(stored ~= nil)
        assert(stored == stats)
        assert(stored.Damage == 20)
    end)

    -- Deferred removals

    test("DeferRemove removes a component only after flushing", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:Set(entity, Health, 100)
        world:Set(entity, Active, true)

        world:DeferRemove(entity, Health)

        assert(world:Has(entity, Health))

        world:Flush()

        assert(not world:Has(entity, Health))
        assert(world:Has(entity, Active))
        assert(world:IsAlive(entity))
    end)

    test("DeferRemove handles missing components", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DeferRemove(entity, Health)
        world:Flush()

        assert(world:IsAlive(entity))
        assert(not world:Has(entity, Health))
    end)

    test("DeferRemove ignores dead entities", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DestroyEntity(entity)
        world:DeferRemove(entity, Health)
        world:Flush()

        assert(not world:IsAlive(entity))
    end)

    -- Deferred destruction

    test("DeferDestroy destroys an entity only after flushing", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:Set(entity, Health, 100)
        world:Set(entity, Position, Vector3.zero)

        world:DeferDestroy(entity)

        assert(world:IsAlive(entity))
        assert(world:Has(entity, Health))

        world:Flush()

        assert(not world:IsAlive(entity))
        assert(not world:Has(entity, Health))
        assert(not world:Has(entity, Position))

        for _ in world:Query(Health) do
            error("Destroyed entity remains in component storage")
        end

        for _ in world:Query(Position) do
            error("Destroyed entity remains in component storage")
        end
    end)

    test("DeferDestroy handles repeated destruction", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DeferDestroy(entity)
        world:DeferDestroy(entity)
        world:Flush()

        assert(not world:IsAlive(entity))

        world:DeferDestroy(entity)
        world:Flush()
    end)

    -- Command ordering

    test("Repeated assignments execute in submission order", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DeferSet(entity, Health, 100)
        world:DeferSet(entity, Health, 75)
        world:DeferSet(entity, Health, 25)

        world:Flush()

        assert(world:Get(entity, Health) == 25)
    end)

    test("Assignment followed by removal", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DeferSet(entity, Health, 100)
        world:DeferRemove(entity, Health)

        world:Flush()

        assert(not world:Has(entity, Health))
    end)

    test("Removal followed by assignment", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:Set(entity, Health, 100)
        world:DeferRemove(entity, Health)
        world:DeferSet(entity, Health, 50)

        world:Flush()

        assert(world:Get(entity, Health) == 50)
    end)

    test("Commands following destruction are skipped", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DeferDestroy(entity)
        world:DeferSet(entity, Health, 100)
        world:DeferRemove(entity, Position)

        world:Flush()

        assert(not world:IsAlive(entity))
        assert(not world:Has(entity, Health))
    end)

    test("Deferred commands do not affect recycled entities", function()
        const world = World.new()
        const original = world:CreateEntity()

        world:DeferSet(original, Health, 100)
        world:DeferDestroy(original)

        world:DestroyEntity(original)

        const replacement = world:CreateEntity()

        world:Set(replacement, Health, 25)
        world:Flush()

        assert(original ~= replacement)
        assert(world:IsAlive(replacement))
        assert(world:Get(replacement, Health) == 25)
    end)

    -- Query safety

    test("Structural changes can be deferred during queries", function()
        const world = World.new()

        for i = 1, 100 do
            const entity = world:CreateEntity()

            world:Set(entity, Health, i)
        end

        local visited = 0

        for entity, health in world:Query(Health) do
            visited += 1

            if health % 2 == 0 then
                world:DeferDestroy(entity)
            else
                world:DeferSet(entity, Active, true)
                world:DeferRemove(entity, Health)
            end
        end

        assert(visited == 100)

        world:Flush()

        local activeCount = 0

        for entity, active in world:Query(Active) do
            assert(active == true)
            assert(world:IsAlive(entity))
            assert(not world:Has(entity, Health))

            activeCount += 1
        end

        assert(activeCount == 50)

        for _ in world:Query(Health) do
            error("Health component was not removed")
        end
    end)

    -- Command buffer management

    test("ClearDeferred discards all pending operations", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:Set(entity, Health, 100)

        world:DeferSet(entity, Health, 50)
        world:DeferRemove(entity, Health)
        world:DeferDestroy(entity)

        world:ClearDeferred()
        world:Flush()

        assert(world:IsAlive(entity))
        assert(world:Get(entity, Health) == 100)
    end)

    test("Flushed commands are not executed again", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DeferSet(entity, Health, 100)
        world:Flush()

        world:Set(entity, Health, 50)
        world:Flush()

        assert(world:Get(entity, Health) == 50)
    end)

    -- Automatic flushing

    test("Deferred changes are visible to subsequent systems", function()
        const world = World.new()
        const entity = world:CreateEntity()

        local observed = false

        const producer = System.new<<World.World>>({
            Name = "Producer",
            Priority = 1,
            Update = function(w, _)
                w:DeferSet(entity, Health, 100)

                assert(not w:Has(entity, Health))
            end,
        })

        const consumer = System.new<<World.World>>({
            Name = "Consumer",
            Priority = 2,
            Update = function(w, _)
                assert(w:Get(entity, Health) == 100)

                w:DeferRemove(entity, Health)

                observed = true
            end,
        })

        world:RegisterSystem(producer)
        world:RegisterSystem(consumer)

        world:Update(0.016)

        assert(observed)
        assert(not world:Has(entity, Health))
    end)

    test("Final flush executes with no enabled systems", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DeferSet(entity, Health, 100)
        world:Update(0.016)

        assert(world:Get(entity, Health) == 100)

        const disabled = System.new<<World.World>>({
            Name = "Disabled",
            Priority = 1,
            Enabled = false,
            Update = function(_, _)
                error("Disabled system executed")
            end,
        })

        world:RegisterSystem(disabled)
        world:DeferSet(entity, Health, 50)

        world:Update(0.016)

        assert(world:Get(entity, Health) == 50)
    end)

    -- Error handling

    test("Failed updates discard pending commands without rollback", function()
        const world = World.new()
        const entity = world:CreateEntity()

        local subsequentRan = false

        const first = System.new<<World.World>>({
            Name = "First",
            Priority = 1,
            Update = function(w, _)
                w:DeferSet(entity, Health, 100)
            end,
        })

        const failing = System.new<<World.World>>({
            Name = "Failing",
            Priority = 2,
            Update = function(w, _)
                w:Set(entity, Active, true)
                w:DeferSet(entity, Health, 50)
                w:DeferDestroy(entity)

                error("Intentional failure")
            end,
        })

        const subsequent = System.new<<World.World>>({
            Name = "Subsequent",
            Priority = 3,
            Update = function(_, _)
                subsequentRan = true
            end,
        })

        world:RegisterSystem(first)
        world:RegisterSystem(failing)
        world:RegisterSystem(subsequent)

        const success, result = pcall(function()
            world:Update(0.016)
        end)

        assert(not success)
        assert(string.find(tostring(result), "Intentional failure") ~= nil)
        assert(not subsequentRan)

        world:Flush()

        assert(world:IsAlive(entity))
        assert(world:Get(entity, Health) == 100)
        assert(world:Get(entity, Active) == true)

        world:ClearSystems()
        world:DeferSet(entity, Health, 75)
        world:Update(0.016)

        assert(world:Get(entity, Health) == 75)
    end)

    test("Recursive updates preserve outer pending commands", function()
        const world = World.new()
        const entity = world:CreateEntity()

        const recursive = System.new<<World.World>>({
            Name = "Recursive",
            Priority = 1,
            Update = function(w, _)
                w:DeferSet(entity, Health, 100)

                const success, result = pcall(function()
                    w:Update(0.016)
                end)

                assert(not success)
                assert(string.find(tostring(result), "World must not be updating") ~= nil)

                assert(not w:Has(entity, Health))

                w:DeferSet(entity, Active, true)
            end,
        })

        world:RegisterSystem(recursive)
        world:Update(0.016)

        assert(world:Get(entity, Health) == 100)
        assert(world:Get(entity, Active) == true)
    end)

    -- World isolation

    test("Worlds maintain independent command buffers", function()
        const worldA = World.new()
        const worldB = World.new()

        const entityA = worldA:CreateEntity()
        const entityB = worldB:CreateEntity()

        worldA:DeferSet(entityA, Health, 100)
        worldB:DeferSet(entityB, Health, 50)

        worldA:Flush()

        assert(worldA:Get(entityA, Health) == 100)
        assert(not worldB:Has(entityB, Health))

        worldB:Flush()

        assert(worldB:Get(entityB, Health) == 50)
    end)

    -- Method chaining

    test("Deferred methods support method chaining", function()
        const world = World.new()
        const entity = world:CreateEntity()

        assert(world:DeferSet(entity, Health, 100) == world)
        assert(world:DeferRemove(entity, Health) == world)
        assert(world:DeferDestroy(entity) == world)
        assert(world:ClearDeferred() == world)
        assert(world:Flush() == world)

        world:DeferSet(entity, Health, 100)
            :DeferSet(entity, Active, true)
            :Flush()

        assert(world:Get(entity, Health) == 100)
        assert(world:Get(entity, Active) == true)
    end)

    test("Final flush failure discards commands and allows recovery", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:DeferSet(entity, Health, 100)

        world._commandBuffer:Push({
            Kind = "Set",
            Entity = entity,
            Component = Health,
            Value = nil :: any,
        })

        world:DeferDestroy(entity)

        const success = pcall(function()
            world:Update(0.016)
        end)

        assert(not success)
        assert(world:IsAlive(entity))
        assert(world:Get(entity, Health) == 100)
        assert(world._commandBuffer:Size() == 0)

        world:DeferSet(entity, Health, 50)
        world:Update(0.016)

        assert(world:Get(entity, Health) == 50)
    end)

    test("Automatic flush failure prevents subsequent systems from executing", function()
        const world = World.new()
        const entity = world:CreateEntity()

        local subsequentRan = false

        const first = System.new<<World.World>>({
            Name = "First",
            Priority = 1,
            Update = function(w, _)
                w:DeferSet(entity, Health, 100)

                w._commandBuffer:Push({
                    Kind = "Set",
                    Entity = entity,
                    Component = Health,
                    Value = nil :: any,
                })

                w:DeferDestroy(entity)
            end,
        })

        const subsequent = System.new<<World.World>>({
            Name = "Subsequent",
            Priority = 2,
            Update = function(_, _)
                subsequentRan = true
            end,
        })

        world:RegisterSystem(first)
        world:RegisterSystem(subsequent)

        const success = pcall(function()
            world:Update(0.016)
        end)

        assert(not success)
        assert(not subsequentRan)
        assert(world:IsAlive(entity))
        assert(world:Get(entity, Health) == 100)
        assert(world._commandBuffer:Size() == 0)

        world:UnregisterSystem("First")
        world:Update(0.016)

        assert(subsequentRan)
    end)

    print("------------------------------")
    print(`WorldDeferred: {passed} passed, {failed} failed`)
    print("------------------------------")

    assert(failed == 0, "WorldDeferred tests failed")
end