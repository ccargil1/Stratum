--!strict
const CommandBuffer = require("@game/ReplicatedStorage/ECS/CommandBuffer")
const Component = require("@game/ReplicatedStorage/ECS/Component")

const Health = Component.new<<number>>("CommandBufferTestHealth")
const Position = Component.new<<Vector3>>("CommandBufferTestPosition")
const Active = Component.new<<boolean>>("CommandBufferTestActive")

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

    print("========== CommandBuffer Tests ==========")

    -- Construction

    test("New buffer is empty", function()
        const buffer = CommandBuffer.new()

        assert(buffer:Size() == 0)
    end)

    -- Push

    test("Push adds a command", function()
        const buffer = CommandBuffer.new()

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        })

        assert(buffer:Size() == 1)
    end)

    test("Push adds multiple commands", function()
        const buffer = CommandBuffer.new()

        for entity = 1, 10 do
            buffer:Push({
                Kind = "Destroy",
                Entity = entity,
            })
        end

        assert(buffer:Size() == 10)
    end)

    test("Push supports all command kinds", function()
        const buffer = CommandBuffer.new()

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        })

        buffer:Push({
            Kind = "Set",
            Entity = 2,
            Component = Health,
            Value = 100,
        })

        buffer:Push({
            Kind = "Remove",
            Entity = 3,
            Component = Health,
        })

        assert(buffer:Size() == 3)
    end)

    test("Push supports method chaining", function()
        const buffer = CommandBuffer.new()

        const result = buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        }):Push({
            Kind = "Destroy",
            Entity = 2,
        })

        assert(result == buffer)
        assert(buffer:Size() == 2)
    end)

    -- Clear

    test("Clear removes all commands", function()
        const buffer = CommandBuffer.new()

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        })

        buffer:Clear()

        assert(buffer:Size() == 0)
    end)

    test("Clear works on an empty buffer", function()
        const buffer = CommandBuffer.new()

        buffer:Clear()

        assert(buffer:Size() == 0)
    end)

    test("Clear supports method chaining", function()
        const buffer = CommandBuffer.new()

        const result = buffer:Clear()

        assert(result == buffer)
    end)

    test("Buffer can be reused after Clear", function()
        const buffer = CommandBuffer.new()

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        }):Clear():Push({
            Kind = "Destroy",
            Entity = 2,
        })

        assert(buffer:Size() == 1)

        buffer:Flush(function(command)
            assert(command.Entity == 2)
        end)
    end)

    -- Flush

    test("Flush executes a queued command", function()
        const buffer = CommandBuffer.new()
        local executed = false

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        })

        buffer:Flush(function(command)
            assert(command.Kind == "Destroy")
            assert(command.Entity == 1)

            executed = true
        end)

        assert(executed)
    end)

    test("Flush executes commands in submission order", function()
        const buffer = CommandBuffer.new()
        const order: { number } = {}

        for entity = 1, 10 do
            buffer:Push({
                Kind = "Destroy",
                Entity = entity,
            })
        end

        buffer:Flush(function(command)
            table.insert(order, command.Entity)
        end)

        assert(#order == 10)

        for index = 1, 10 do
            assert(order[index] == index)
        end
    end)

    test("Flush preserves mixed command order", function()
        const buffer = CommandBuffer.new()
        const order: { string } = {}

        buffer:Push({
            Kind = "Set",
            Entity = 1,
            Component = Health,
            Value = 100,
        }):Push({
            Kind = "Remove",
            Entity = 1,
            Component = Health,
        }):Push({
            Kind = "Destroy",
            Entity = 1,
        })

        buffer:Flush(function(command)
            table.insert(order, command.Kind)
        end)

        assert(#order == 3)
        assert(order[1] == "Set")
        assert(order[2] == "Remove")
        assert(order[3] == "Destroy")
    end)

    test("Flush preserves Set command data", function()
        const buffer = CommandBuffer.new()
        local executed = false

        buffer:Push({
            Kind = "Set",
            Entity = 42,
            Component = Health,
            Value = 75,
        })

        buffer:Flush(function(command)
            assert(command.Kind == "Set")
            assert(command.Entity == 42)
            assert(command.Component == Health)
            assert(command.Value == 75)

            executed = true
        end)

        assert(executed)
    end)

    test("Flush preserves Remove command data", function()
        const buffer = CommandBuffer.new()
        local executed = false

        buffer:Push({
            Kind = "Remove",
            Entity = 42,
            Component = Position,
        })

        buffer:Flush(function(command)
            assert(command.Kind == "Remove")
            assert(command.Entity == 42)
            assert(command.Component == Position)

            executed = true
        end)

        assert(executed)
    end)

    test("Flush supports heterogeneous component values", function()
        const buffer = CommandBuffer.new()
        local count = 0

        buffer:Push({
            Kind = "Set",
            Entity = 1,
            Component = Health,
            Value = 100,
        }):Push({
            Kind = "Set",
            Entity = 1,
            Component = Position,
            Value = Vector3.new(1, 2, 3),
        }):Push({
            Kind = "Set",
            Entity = 1,
            Component = Active,
            Value = false,
        })

        buffer:Flush(function(command)
            assert(command.Kind == "Set")

            count += 1

            if count == 1 then
                assert(command.Component == Health)
                assert(command.Value == 100)
            elseif count == 2 then
                assert(command.Component == Position)
                assert(command.Value == Vector3.new(1, 2, 3))
            elseif count == 3 then
                assert(command.Component == Active)
                assert(command.Value == false)
            end
        end)

        assert(count == 3)
    end)

    test("Flush empties the buffer", function()
        const buffer = CommandBuffer.new()

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        })

        buffer:Flush(function() end)

        assert(buffer:Size() == 0)
    end)

    test("Flush works on an empty buffer", function()
        const buffer = CommandBuffer.new()

        buffer:Flush(function()
            error("Callback should not execute")
        end)

        assert(buffer:Size() == 0)
    end)

    test("Flush supports method chaining", function()
        const buffer = CommandBuffer.new()

        const result = buffer:Flush(function() end)

        assert(result == buffer)
    end)

    test("Successful commands are not executed twice", function()
        const buffer = CommandBuffer.new()
        local executions = 0

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        })

        const function execute()
            executions += 1
        end

        buffer:Flush(execute)
        buffer:Flush(execute)

        assert(executions == 1)
    end)

    test("Buffer can be reused after successful Flush", function()
        const buffer = CommandBuffer.new()
        const order: { number } = {}

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        }):Flush(function(command)
            table.insert(order, command.Entity)
        end)

        buffer:Push({
            Kind = "Destroy",
            Entity = 2,
        }):Flush(function(command)
            table.insert(order, command.Entity)
        end)

        assert(#order == 2)
        assert(order[1] == 1)
        assert(order[2] == 2)
        assert(buffer:Size() == 0)
    end)

    -- Error handling

    test("Flush propagates callback errors", function()
        const buffer = CommandBuffer.new()

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        })

        const success, result = pcall(function()
            buffer:Flush(function()
                error("Intentional callback failure")
            end)
        end)

        assert(not success)

        const message = tostring(result)

        assert(string.find(message, "Destroy", 1, true) ~= nil)
        assert(string.find(message, "Intentional callback failure", 1, true) ~= nil)
    end)

    test("Failed Flush stops execution and discards commands", function()
        const buffer = CommandBuffer.new()
        const executed: { number } = {}

        for entity = 1, 5 do
            buffer:Push({
                Kind = "Destroy",
                Entity = entity,
            })
        end

        const success = pcall(function()
            buffer:Flush(function(command)
                table.insert(executed, command.Entity)

                if command.Entity == 3 then
                    error("Intentional failure")
                end
            end)
        end)

        assert(not success)
        assert(#executed == 3)
        assert(executed[1] == 1)
        assert(executed[2] == 2)
        assert(executed[3] == 3)
        assert(buffer:Size() == 0)

        buffer:Flush(function()
            error("Discarded command was executed again")
        end)
    end)

    -- Mutation protection

    test("Push is rejected during Flush", function()
        const buffer = CommandBuffer.new()

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        })

        const success, result = pcall(function()
            buffer:Flush(function()
                buffer:Push({
                    Kind = "Destroy",
                    Entity = 2,
                })
            end)
        end)

        assert(not success)
        assert(string.find(tostring(result), "must not be flushing", 1, true) ~= nil)
        assert(buffer:Size() == 0)
    end)

    test("Clear is rejected during Flush", function()
        const buffer = CommandBuffer.new()

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        })

        const success, result = pcall(function()
            buffer:Flush(function()
                buffer:Clear()
            end)
        end)

        assert(not success)
        assert(string.find(tostring(result), "must not be flushing", 1, true) ~= nil)
        assert(buffer:Size() == 0)
    end)

    test("Recursive Flush is rejected", function()
        const buffer = CommandBuffer.new()

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        })

        const success, result = pcall(function()
            buffer:Flush(function()
                buffer:Flush(function() end)
            end)
        end)

        assert(not success)
        assert(string.find(tostring(result), "must not be flushing", 1, true) ~= nil)
        assert(buffer:Size() == 0)
    end)

    -- Recovery

    test("Buffer recovers after a failed Flush", function()
        const buffer = CommandBuffer.new()
        local executions = 0

        buffer:Push({
            Kind = "Destroy",
            Entity = 1,
        })

        const success = pcall(function()
            buffer:Flush(function()
                error("Intentional failure")
            end)
        end)

        assert(not success)
        assert(buffer:Size() == 0)

        buffer:Clear()

        buffer:Push({
            Kind = "Destroy",
            Entity = 2,
        })

        buffer:Flush(function(command)
            assert(command.Entity == 2)

            executions += 1
        end)

        assert(executions == 1)
        assert(buffer:Size() == 0)
    end)

    print("=========================================")
    print(`Passed: {passed}/{passed + failed}`)
    print(`Failed: {failed}`)
    print("=========================================")

    assert(failed == 0, "CommandBuffer tests failed")
end