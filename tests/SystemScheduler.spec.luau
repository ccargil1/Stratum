--!strict
const System = require("@game/ReplicatedStorage/ECS/System")
const SystemScheduler = require("@game/ReplicatedStorage/ECS/SystemScheduler")

type TestWorld = {
    Log: { string },
    Value: number,
}

return function()
    local passed = 0

    const function test(name: string, callback: () -> ())
        const success, err = pcall(callback)

        if not success then
            error(`[SystemScheduler.spec]: FAILED - {name}\n{err}`, 0)
        end

        passed += 1
        print(`[SystemScheduler.spec]: PASSED - {name}`)
    end

    const function createWorld(): TestWorld
        return {
            Log = {},
            Value = 0,
        }
    end

    const function createScheduler(): SystemScheduler.SystemScheduler<TestWorld>
        return SystemScheduler.new<<TestWorld>>()
    end

    const function createSystem(name: string, priority: number, enabled: boolean?): System.System<TestWorld>
        return System.new<<TestWorld>>({
            Name = name,
            Priority = priority,
            Enabled = enabled,
            Update = function(world)
                table.insert(world.Log, name)
            end,
        })
    end

    const function expectError(callback: () -> (), message: string)
        const success, err = pcall(callback)

        assert(not success, "Expected an error")
        assert(string.find(tostring(err), message, 1, true) ~= nil, tostring(err))
    end

    -- Constructor

    test("Creates an empty scheduler", function()
        const scheduler = createScheduler()

        assert(scheduler:Size() == 0)
        assert(not scheduler:Has("Movement"))
        assert(scheduler:Get("Movement") == nil)
    end)

    -- Registration

    test("Registers a system", function()
        const scheduler = createScheduler()
        const system = createSystem("Movement", 10)

        scheduler:Register(system)

        assert(scheduler:Size() == 1)
        assert(scheduler:Has("Movement"))
        assert(scheduler:Get("Movement") == system)
    end)

    test("Registers multiple systems", function()
        const scheduler = createScheduler()

        scheduler:Register(createSystem("Movement", 10))
        scheduler:Register(createSystem("Physics", 20))
        scheduler:Register(createSystem("Rendering", 30))

        assert(scheduler:Size() == 3)
        assert(scheduler:Has("Movement"))
        assert(scheduler:Has("Physics"))
        assert(scheduler:Has("Rendering"))
    end)

    test("Rejects duplicate system names", function()
        const scheduler = createScheduler()
        const original = createSystem("Movement", 10)

        scheduler:Register(original)

        expectError(function()
            scheduler:Register(createSystem("Movement", 20))
        end, "already registered")

        assert(scheduler:Size() == 1)
        assert(scheduler:Get("Movement") == original)
    end)

    test("Register supports chaining", function()
        const scheduler = createScheduler()

        const result = scheduler
            :Register(createSystem("Movement", 10))
            :Register(createSystem("Physics", 20))

        assert(result == scheduler)
        assert(scheduler:Size() == 2)
    end)

    -- Unregistration

    test("Unregisters a system", function()
        const scheduler = createScheduler()

        scheduler:Register(createSystem("Movement", 10))
        scheduler:Unregister("Movement")

        assert(scheduler:Size() == 0)
        assert(not scheduler:Has("Movement"))
        assert(scheduler:Get("Movement") == nil)
    end)

    test("Unregistering a missing system does nothing", function()
        const scheduler = createScheduler()

        scheduler:Register(createSystem("Movement", 10))
        scheduler:Unregister("Missing")

        assert(scheduler:Size() == 1)
        assert(scheduler:Has("Movement"))
    end)

    test("Allows registering a previously unregistered name", function()
        const scheduler = createScheduler()
        const replacement = createSystem("Movement", 20)

        scheduler:Register(createSystem("Movement", 10))
        scheduler:Unregister("Movement")
        scheduler:Register(replacement)

        assert(scheduler:Size() == 1)
        assert(scheduler:Get("Movement") == replacement)
    end)

    test("Unregister supports chaining", function()
        const scheduler = createScheduler()

        scheduler:Register(createSystem("Movement", 10))

        assert(scheduler:Unregister("Movement") == scheduler)
        assert(scheduler:Unregister("Missing") == scheduler)
    end)

    -- Execution

    test("Updates an empty scheduler", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Update(world, 0.1)

        assert(#world.Log == 0)
    end)

    test("Executes systems in ascending priority order", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(createSystem("Rendering", 30))
        scheduler:Register(createSystem("Movement", 10))
        scheduler:Register(createSystem("Physics", 20))

        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "Movement,Physics,Rendering")
    end)

    test("Executes equal priorities in registration order", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(createSystem("C", 10))
        scheduler:Register(createSystem("A", 10))
        scheduler:Register(createSystem("B", 10))

        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "C,A,B")
    end)

    test("Supports negative and fractional priorities", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(createSystem("C", 0.5))
        scheduler:Register(createSystem("A", -10))
        scheduler:Register(createSystem("B", 0))

        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "A,B,C")
    end)

    test("Preserves execution order across updates", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(createSystem("B", 20))
        scheduler:Register(createSystem("A", 10))

        scheduler:Update(world, 0.1)
        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "A,B,A,B")
    end)

    test("Sorts again after registering a new system", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(createSystem("B", 20))
        scheduler:Register(createSystem("C", 30))

        scheduler:Update(world, 0.1)
        table.clear(world.Log)

        scheduler:Register(createSystem("A", 10))
        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "A,B,C")
    end)

    test("Does not execute unregistered systems", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(createSystem("A", 10))
        scheduler:Register(createSystem("B", 20))
        scheduler:Register(createSystem("C", 30))

        scheduler:Update(world, 0.1)
        table.clear(world.Log)

        scheduler:Unregister("B")
        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "A,C")
    end)

    test("Re-registration assigns a new registration order", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(createSystem("A", 10))
        scheduler:Register(createSystem("B", 10))

        scheduler:Unregister("A")
        scheduler:Register(createSystem("A", 10))

        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "B,A")
    end)

    test("Skips disabled systems", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(createSystem("A", 10))
        scheduler:Register(createSystem("B", 20, false))
        scheduler:Register(createSystem("C", 30))

        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "A,C")
        assert(scheduler:Size() == 3)
        assert(scheduler:Has("B"))
    end)

    test("Respects changes to enabled state", function()
        const scheduler = createScheduler()
        const world = createWorld()
        const system = createSystem("Movement", 10)

        scheduler:Register(system)

        system:Disable()
        scheduler:Update(world, 0.1)

        assert(#world.Log == 0)

        system:Enable()
        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "Movement")
    end)

    test("Passes the correct world and deltaTime", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(System.new<<TestWorld>>({
            Name = "Test",
            Priority = 0,
            Update = function(w, deltaTime)
                assert(w == world)
                assert(deltaTime == 0.25)

                w.Value += 1
            end,
        }))

        scheduler:Update(world, 0.25)

        assert(world.Value == 1)
    end)

    test("Update supports chaining", function()
        const scheduler = createScheduler()
        const world = createWorld()

        assert(scheduler:Update(world, 0.1) == scheduler)
    end)

    -- Mutation protection

    test("Rejects registration during an update", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(System.new<<TestWorld>>({
            Name = "Register",
            Priority = 0,
            Update = function()
                scheduler:Register(createSystem("Invalid", 10))
            end,
        }))

        expectError(function()
            scheduler:Update(world, 0.1)
        end, "must not be updating")

        assert(scheduler:Size() == 1)
        assert(not scheduler:Has("Invalid"))
    end)

    test("Rejects unregistration during an update", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(System.new<<TestWorld>>({
            Name = "Unregister",
            Priority = 0,
            Update = function()
                scheduler:Unregister("Unregister")
            end,
        }))

        expectError(function()
            scheduler:Update(world, 0.1)
        end, "must not be updating")

        assert(scheduler:Has("Unregister"))
        assert(scheduler:Size() == 1)
    end)

    test("Rejects clearing during an update", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(System.new<<TestWorld>>({
            Name = "Clear",
            Priority = 0,
            Update = function()
                scheduler:Clear()
            end,
        }))

        expectError(function()
            scheduler:Update(world, 0.1)
        end, "must not be updating")

        assert(scheduler:Size() == 1)
    end)

    test("Rejects recursive updates", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(System.new<<TestWorld>>({
            Name = "Recursive",
            Priority = 0,
            Update = function(w, deltaTime)
                scheduler:Update(w, deltaTime)
            end,
        }))

        expectError(function()
            scheduler:Update(world, 0.1)
        end, "must not be updating")
    end)

    -- Error handling

    test("Stops execution when a system throws an error", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(createSystem("Before", 10))

        scheduler:Register(System.new<<TestWorld>>({
            Name = "Failing",
            Priority = 20,
            Update = function()
                error("Intentional error")
            end,
        }))

        scheduler:Register(createSystem("After", 30))

        expectError(function()
            scheduler:Update(world, 0.1)
        end, "Intentional error")

        assert(table.concat(world.Log, ",") == "Before")
    end)

    test("Recovers after a callback error", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(System.new<<TestWorld>>({
            Name = "Failing",
            Priority = 0,
            Update = function()
                error("Intentional error")
            end,
        }))

        expectError(function()
            scheduler:Update(world, 0.1)
        end, "Intentional error")

        scheduler:Unregister("Failing")
        scheduler:Register(createSystem("Working", 10))
        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "Working")
    end)

    test("Recovers after a callback yields", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(System.new<<TestWorld>>({
            Name = "Yielding",
            Priority = 0,
            Update = function()
                coroutine.yield()
            end,
        }))

        expectError(function()
            scheduler:Update(world, 0.1)
        end, "must not yield")

        scheduler:Unregister("Yielding")
        scheduler:Register(createSystem("Working", 10))
        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "Working")
    end)

    -- Clear

    test("Clears all registered systems", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(createSystem("A", 10))
        scheduler:Register(createSystem("B", 20))

        scheduler:Clear()

        assert(scheduler:Size() == 0)
        assert(not scheduler:Has("A"))
        assert(not scheduler:Has("B"))
        assert(scheduler:Get("A") == nil)
        assert(scheduler:Get("B") == nil)

        scheduler:Update(world, 0.1)

        assert(#world.Log == 0)
    end)

    test("Can be reused after clearing", function()
        const scheduler = createScheduler()
        const world = createWorld()

        scheduler:Register(createSystem("A", 10))
        scheduler:Register(createSystem("B", 10))

        scheduler:Clear()

        scheduler:Register(createSystem("B", 10))
        scheduler:Register(createSystem("A", 10))

        scheduler:Update(world, 0.1)

        assert(table.concat(world.Log, ",") == "B,A")
    end)

    test("Clearing an empty scheduler does nothing", function()
        const scheduler = createScheduler()

        scheduler:Clear()
        scheduler:Clear()

        assert(scheduler:Size() == 0)
    end)

    test("Clear supports chaining", function()
        const scheduler = createScheduler()

        scheduler:Register(createSystem("A", 10))

        assert(scheduler:Clear() == scheduler)
        assert(scheduler:Size() == 0)
    end)

    test("afterSystem executes after each enabled system", function()
        const scheduler = SystemScheduler.new<<{}>>()
        const order: { string } = {}

        scheduler:Register(System.new<<{}>>({
            Name = "First",
            Priority = 1,
            Update = function(_, _)
                table.insert(order, "First")
            end,
        }))

        scheduler:Register(System.new<<{}>>({
            Name = "Second",
            Priority = 2,
            Update = function(_, _)
                table.insert(order, "Second")
            end,
        }))

        scheduler:Update({}, 0.016, function()
            table.insert(order, "Flush")
        end)

        assert(table.concat(order, ",") == "First,Flush,Second,Flush")
    end)

    test("afterSystem is skipped for disabled systems", function()
        const scheduler = SystemScheduler.new<<{}>>()
        local calls = 0

        scheduler:Register(System.new<<{}>>({
            Name = "Disabled",
            Priority = 1,
            Enabled = false,
            Update = function(_, _)
                error("Disabled system executed")
            end,
        }))

        scheduler:Update({}, 0.016, function()
            calls += 1
        end)

        assert(calls == 0)
    end)

    test("afterSystem is skipped for failed systems", function()
        const scheduler = SystemScheduler.new<<{}>>()
        local calls = 0

        scheduler:Register(System.new<<{}>>({
            Name = "Failing",
            Priority = 1,
            Update = function(_, _)
                error("Intentional system failure")
            end,
        }))

        const success = pcall(function()
            scheduler:Update({}, 0.016, function()
                calls += 1
            end)
        end)

        assert(not success)
        assert(calls == 0)
    end)

    test("afterSystem failure stops execution and allows recovery", function()
        const scheduler = SystemScheduler.new<<{}>>()
        local firstCalls = 0
        local secondCalls = 0

        scheduler:Register(System.new<<{}>>({
            Name = "First",
            Priority = 1,
            Update = function(_, _)
                firstCalls += 1
            end,
        }))

        scheduler:Register(System.new<<{}>>({
            Name = "Second",
            Priority = 2,
            Update = function(_, _)
                secondCalls += 1
            end,
        }))

        const success, result = pcall(function()
            scheduler:Update({}, 0.016, function()
                error("Intentional callback failure")
            end)
        end)

        assert(not success)
        assert(string.find(tostring(result), "Intentional callback failure") ~= nil)
        assert(firstCalls == 1)
        assert(secondCalls == 0)

        scheduler:Update({}, 0.016)

        assert(firstCalls == 2)
        assert(secondCalls == 1)
    end)

    test("afterSystem is not called for an empty scheduler", function()
        const scheduler = SystemScheduler.new<<{}>>()
        local calls = 0

        scheduler:Update({}, 0.016, function()
            calls += 1
        end)

        assert(calls == 0)
    end)

    print(`[SystemScheduler.spec]: All {passed} tests passed!`)
end