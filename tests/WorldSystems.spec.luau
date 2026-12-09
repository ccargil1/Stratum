--!strict
const RunService = game:GetService("RunService")

const World = require("@game/ReplicatedStorage/ECS/World")
const System = require("@game/ReplicatedStorage/ECS/System")
const Component = require("@game/ReplicatedStorage/ECS/Component")

const Health = Component.new<<number>>("WorldSystemsTestHealth")
const Position = Component.new<<Vector3>>("WorldSystemsTestPosition")
const Velocity = Component.new<<Vector3>>("WorldSystemsTestVelocity")

return function()
    local passed = 0

    const function test(name: string, callback: () -> ())
        const success, err = pcall(callback)

        if not success then
            error(`[WorldSystems.spec]: FAILED - {name}\n{err}`, 0)
        end

        passed += 1
        print(`[WorldSystems.spec]: PASSED - {name}`)
    end

    const function createSystem(name: string, priority: number, callback: (World.World, number) -> ()): System.System<World.World>
        return System.new<<World.World>>({
            Name = name,
            Priority = priority,
            Update = callback,
        })
    end

    const function expectError(callback: () -> (), message: string)
        const success, err = pcall(callback)

        assert(not success, "Expected an error")
        assert(string.find(tostring(err), message, 1, true) ~= nil, tostring(err))
    end

    const function waitFrames(count: number)
        for _ = 1, count do
            RunService.Heartbeat:Wait()
        end
    end

    -- Registration

    test("Registers and retrieves a system", function()
        const world = World.new()
        const system = createSystem("Movement", 10, function() end)

        assert(world:RegisterSystem(system) == world)
        assert(world:HasSystem("Movement"))
        assert(world:GetSystem("Movement") == system)
    end)

    test("Returns nil for missing systems", function()
        const world = World.new()

        assert(world:GetSystem("Missing") == nil)
        assert(not world:HasSystem("Missing"))
    end)

    test("Unregisters a system", function()
        const world = World.new()

        world:RegisterSystem(createSystem("Movement", 10, function() end))

        assert(world:UnregisterSystem("Movement") == world)
        assert(not world:HasSystem("Movement"))
        assert(world:GetSystem("Movement") == nil)
    end)

    test("Rejects duplicate system names", function()
        const world = World.new()

        world:RegisterSystem(createSystem("Movement", 10, function() end))

        expectError(function()
            world:RegisterSystem(createSystem("Movement", 20, function() end))
        end, "already registered")
    end)

    test("Clears registered systems", function()
        const world = World.new()

        world:RegisterSystem(createSystem("Movement", 10, function() end))
        world:RegisterSystem(createSystem("Physics", 20, function() end))

        assert(world:ClearSystems() == world)
        assert(not world:HasSystem("Movement"))
        assert(not world:HasSystem("Physics"))
    end)

    test("Clearing systems preserves entities and components", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:Set(entity, Health, 100)
        world:RegisterSystem(createSystem("Test", 0, function() end))
        world:ClearSystems()

        assert(world:IsAlive(entity))
        assert(world:Get(entity, Health) == 100)
    end)

    -- Manual updates

    test("Passes the correct world and deltaTime", function()
        const world = World.new()
        local executed = false

        world:RegisterSystem(createSystem("Test", 0, function(w, deltaTime)
            assert(w == world)
            assert(deltaTime == 0.25)

            executed = true
        end))

        assert(world:Update(0.25) == world)
        assert(executed)
    end)

    test("Executes systems in priority order", function()
        const world = World.new()
        const log: { string } = {}

        world:RegisterSystem(createSystem("C", 30, function()
            table.insert(log, "C")
        end))

        world:RegisterSystem(createSystem("A", 10, function()
            table.insert(log, "A")
        end))

        world:RegisterSystem(createSystem("B", 20, function()
            table.insert(log, "B")
        end))

        world:Update(0.1)

        assert(table.concat(log, ",") == "A,B,C")
    end)

    test("Skips disabled systems", function()
        const world = World.new()
        local executed = false

        const system = createSystem("Disabled", 0, function()
            executed = true
        end)

        system:Disable()
        world:RegisterSystem(system)
        world:Update(0.1)

        assert(not executed)
        assert(world:HasSystem("Disabled"))
    end)

    test("Propagates manual update errors", function()
        const world = World.new()

        world:RegisterSystem(createSystem("Failing", 0, function()
            error("Intentional manual error")
        end))

        expectError(function()
            world:Update(0.1)
        end, "Intentional manual error")

        assert(not world:IsRunning())
    end)

    test("Recovers after a manual update error", function()
        const world = World.new()
        local executed = false

        world:RegisterSystem(createSystem("Failing", 0, function()
            error("Intentional error")
        end))

        expectError(function()
            world:Update(0.1)
        end, "Intentional error")

        world:UnregisterSystem("Failing")

        world:RegisterSystem(createSystem("Working", 0, function()
            executed = true
        end))

        world:Update(0.1)

        assert(executed)
    end)

    -- ECS integration

    test("Systems can modify components", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:Set(entity, Health, 100)

        world:RegisterSystem(createSystem("Damage", 0, function(w)
            const health = w:Get(entity, Health)

            assert(health ~= nil)

            w:Set(entity, Health, health - 25)
        end))

        world:Update(0.1)

        assert(world:Get(entity, Health) == 75)
    end)

    test("Systems can query and update multiple entities", function()
        const world = World.new()

        const entityA = world:CreateEntity()
        const entityB = world:CreateEntity()
        const entityC = world:CreateEntity()

        world:Set(entityA, Position, Vector3.zero)
        world:Set(entityA, Velocity, Vector3.new(10, 0, 0))

        world:Set(entityB, Position, Vector3.zero)
        world:Set(entityB, Velocity, Vector3.new(0, 20, 0))

        world:Set(entityC, Position, Vector3.zero)

        world:RegisterSystem(createSystem("Movement", 0, function(w, deltaTime)
            for entity, position, velocity in w:Query(Position, Velocity) do
                w:Set(entity, Position, position + velocity * deltaTime)
            end
        end))

        world:Update(0.5)

        assert(world:Get(entityA, Position) == Vector3.new(5, 0, 0))
        assert(world:Get(entityB, Position) == Vector3.new(0, 10, 0))
        assert(world:Get(entityC, Position) == Vector3.zero)
    end)

    test("Systems observe changes made by earlier systems", function()
        const world = World.new()
        const entity = world:CreateEntity()

        world:Set(entity, Health, 100)

        world:RegisterSystem(createSystem("Damage", 10, function(w)
            w:Set(entity, Health, 50)
        end))

        world:RegisterSystem(createSystem("CheckHealth", 20, function(w)
            assert(w:Get(entity, Health) == 50)
        end))

        world:Update(0.1)
    end)

    test("Systems are isolated between worlds", function()
        const worldA = World.new()
        const worldB = World.new()

        local updatesA = 0
        local updatesB = 0

        worldA:RegisterSystem(createSystem("Test", 0, function()
            updatesA += 1
        end))

        worldB:RegisterSystem(createSystem("Test", 0, function()
            updatesB += 1
        end))

        worldA:Update(0.1)

        assert(updatesA == 1)
        assert(updatesB == 0)

        worldB:Update(0.1)

        assert(updatesA == 1)
        assert(updatesB == 1)
    end)

    -- Automatic updates

    test("World is initially stopped", function()
        const world = World.new()

        assert(not world:IsRunning())
    end)

    test("Start begins automatic updates", function()
        const world = World.new()
        local updates = 0

        world:RegisterSystem(createSystem("Test", 0, function()
            updates += 1
        end))

        const result = world:Start()
        const running = world:IsRunning()

        waitFrames(5)
        world:Stop()

        assert(result == world)
        assert(running)
        assert(updates > 0)
    end)

    test("Stop prevents further automatic updates", function()
        const world = World.new()
        local updates = 0

        world:RegisterSystem(createSystem("Test", 0, function()
            updates += 1
        end))

        world:Start()
        waitFrames(5)

        const result = world:Stop()
        const previousUpdates = updates

        waitFrames(5)

        assert(result == world)
        assert(not world:IsRunning())
        assert(previousUpdates > 0)
        assert(updates == previousUpdates)
    end)

    test("Repeated Start does not create duplicate updates", function()
        const world = World.new()
        local updates = 0

        world:RegisterSystem(createSystem("Test", 0, function()
            updates += 1
        end))

        world:Start()
        waitFrames(3)

        local previousUpdates = updates

        waitFrames(5)

        const baseline = updates - previousUpdates

        world:Start()
        world:Start()
        world:Start()

        previousUpdates = updates

        waitFrames(5)

        const repeated = updates - previousUpdates

        world:Stop()

        assert(baseline > 0)
        assert(repeated == baseline)
    end)

    test("Repeated Stop calls are safe", function()
        const world = World.new()

        world:Start()
        world:Stop()
        world:Stop()
        world:Stop()

        assert(not world:IsRunning())
    end)

    test("World can restart after stopping", function()
        const world = World.new()
        local updates = 0

        world:RegisterSystem(createSystem("Test", 0, function()
            updates += 1
        end))

        world:Start()
        waitFrames(5)
        world:Stop()

        const previousUpdates = updates

        world:Start()
        waitFrames(5)
        world:Stop()

        assert(updates > previousUpdates)
    end)

    test("Stopped worlds can still be updated manually", function()
        const world = World.new()
        local updates = 0

        world:RegisterSystem(createSystem("Test", 0, function()
            updates += 1
        end))

        world:Start()
        world:Stop()

        const previousUpdates = updates

        world:Update(0.1)

        assert(updates == previousUpdates + 1)
        assert(not world:IsRunning())
    end)

    -- Automatic error handling

    test("Automatic update errors stop the world", function()
        const world = World.new()
        local attempts = 0

        world:RegisterSystem(createSystem("Failing", 0, function()
            attempts += 1
            error("Intentional automatic update error")
        end))

        world:Start()
        waitFrames(5)

        const running = world:IsRunning()

        world:Stop()

        assert(not running)
        assert(attempts == 1)
    end)

    test("World can restart after an automatic update error", function()
        const world = World.new()
        local updates = 0

        world:RegisterSystem(createSystem("Failing", 0, function()
            error("Intentional automatic recovery error")
        end))

        world:Start()
        waitFrames(5)

        const stopped = not world:IsRunning()

        world:Stop()

        assert(stopped)

        world:UnregisterSystem("Failing")

        world:RegisterSystem(createSystem("Working", 0, function()
            updates += 1
        end))

        world:Start()
        waitFrames(5)

        const running = world:IsRunning()

        world:Stop()

        assert(running)
        assert(updates > 0)
    end)

    print(`[WorldSystems.spec]: All {passed} tests passed!`)
end