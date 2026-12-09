--!strict
const System = require("@game/ReplicatedStorage/ECS/System")

type TestWorld = {
    Value: number,
}

return function()
    local passed = 0

    const world: TestWorld = {
        Value = 0,
    }

    const function test(name: string, callback: () -> ())
        const success, err = pcall(callback)

        if not success then
            error(`[System.spec]: FAILED - {name}\n{err}`, 0)
        end

        passed += 1
        print(`[System.spec]: PASSED - {name}`)
    end

    const function createSystem(callback: (TestWorld, number) -> ()): System.System<TestWorld>
        return System.new<<TestWorld>>({
            Name = "TestSystem",
            Priority = 10,
            Update = callback,
        })
    end

    -- Constructor

    test("Creates a valid system", function()
        const system = createSystem(function() end)
        assert(system ~= nil)
    end)

    test("Rejects empty names", function()
        const success = pcall(function()
            System.new<<TestWorld>>({
                Name = "",
                Priority = 0,
                Update = function() end,
            })
        end)

        assert(not success)
    end)

    test("Rejects invalid priorities", function()
        for _, priority in { 0 / 0, math.huge, -math.huge } do
            const success = pcall(function()
                System.new<<TestWorld>>({
                    Name = "InvalidPriority",
                    Priority = priority,
                    Update = function() end,
                })
            end)

            assert(not success)
        end
    end)

    test("Defaults to enabled", function()
        const system = createSystem(function() end)
        assert(system:IsEnabled())
    end)

    test("Respects Enabled = false", function()
        const system = System.new<<TestWorld>>({
            Name = "DisabledSystem",
            Priority = 0,
            Enabled = false,
            Update = function() end,
        })

        assert(not system:IsEnabled())
    end)

    -- Getters and state

    test("GetName returns the correct name", function()
        const system = createSystem(function() end)
        assert(system:GetName() == "TestSystem")
    end)

    test("GetPriority returns the correct priority", function()
        const system = createSystem(function() end)
        assert(system:GetPriority() == 10)
    end)

    test("Enable enables the system", function()
        const system = createSystem(function() end)

        system:Disable()
        system:Enable()

        assert(system:IsEnabled())
    end)

    test("Disable disables the system", function()
        const system = createSystem(function() end)

        system:Disable()

        assert(not system:IsEnabled())
    end)

    test("Enable and Disable support chaining", function()
        const system = createSystem(function() end)

        assert(system:Disable() == system)
        assert(system:Enable() == system)
        assert(system:Disable():Enable() == system)
        assert(system:IsEnabled())
    end)

    -- Update

    test("Executes the update callback", function()
        world.Value = 0

        const system = createSystem(function(w)
            w.Value += 1
        end)

        system:Update(world, 0.1)

        assert(world.Value == 1)
    end)

    test("Passes the correct world reference", function()
        const system = createSystem(function(w)
            assert(w == world)
        end)

        system:Update(world, 0.1)
    end)

    test("Passes the correct deltaTime", function()
        const system = createSystem(function(_, deltaTime)
            assert(deltaTime == 0.25)
        end)

        system:Update(world, 0.25)
    end)

    test("Update supports chaining", function()
        const system = createSystem(function() end)

        assert(system:Update(world, 0.1) == system)
    end)

    test("Propagates callback errors", function()
        const system = createSystem(function()
            error("Intentional callback error")
        end)

        const success, err = pcall(function()
            system:Update(world, 0.1)
        end)

        assert(not success)
        assert(string.find(tostring(err), "Intentional callback error", 1, true) ~= nil)
        assert(string.find(tostring(err), "TestSystem", 1, true) ~= nil)
    end)

    test("Manual updates execute disabled systems", function()
        world.Value = 0

        const system = createSystem(function(w)
            w.Value += 1
        end)

        system:Disable()
        system:Update(world, 0.1)

        assert(world.Value == 1)
    end)

    -- Yield protection

    test("Rejects coroutine.yield()", function()
        const system = createSystem(function()
            coroutine.yield()
        end)

        const success, err = pcall(function()
            system:Update(world, 0.1)
        end)

        assert(not success)
        assert(string.find(tostring(err), "must not yield", 1, true) ~= nil)
    end)

    test("Rejects task.wait()", function()
        local continued = false

        const system = createSystem(function()
            task.wait(0.1)
            continued = true
        end)

        const success, err = pcall(function()
            system:Update(world, 0.1)
        end)

        assert(not success)
        assert(string.find(tostring(err), "must not yield", 1, true) ~= nil)

        task.wait(0.2)

        assert(not continued)
    end)

    test("Rejects Heartbeat:Wait()", function()
        const RunService = game:GetService("RunService")
        local continued = false

        const system = createSystem(function()
            RunService.Heartbeat:Wait()
            continued = true
        end)

        const success, err = pcall(function()
            system:Update(world, 0.1)
        end)

        assert(not success)
        assert(string.find(tostring(err), "must not yield", 1, true) ~= nil)

        task.wait(0.2)

        assert(not continued)
    end)

    test("Terminates yielded coroutines", function()
        local thread: thread? = nil
        local continued = false

        const system = createSystem(function()
            thread = coroutine.running()
            coroutine.yield()
            continued = true
        end)

        const success = pcall(function()
            system:Update(world, 0.1)
        end)

        assert(not success)
        assert(thread ~= nil)
        assert(coroutine.status(thread) == "dead")

        const resumed = coroutine.resume(thread)

        assert(not resumed)
        assert(not continued)
    end)

    print(`[System.spec]: All {passed} tests passed!`)
end