--!strict
const Component = require("./Component")

const CommandBuffer = {}
CommandBuffer.__index = CommandBuffer

type Destroy = {
    Kind: "Destroy",
    Entity: number,
}

type Set<T> = {
    Kind: "Set",
    Entity: number,
    Component: Component.Component<T>,
    Value: T,
}

type Remove = {
    Kind: "Remove",
    Entity: number,
    Component: Component.Component<any>
}

export type Command = Destroy | Set<any> | Remove

export type CommandBuffer = setmetatable<{
    _commands: { Command },
    _flushing: boolean,
}, typeof(CommandBuffer)>

--[=[
    Creates a new, empty command buffer.

    Commands are stored in submission order until
    they are executed or cleared.

    ```lua
    const buffer = CommandBuffer.new()
    ```
]=]
function CommandBuffer.new(): CommandBuffer
    return setmetatable({
        _commands = {},
        _flushing = false,
    }, CommandBuffer)
end

--[=[
    Appends a command to the command buffer.

    Commands are executed in the order they are submitted.

    Commands must not be added while the buffer is flushing.

    Returns the CommandBuffer for chaining methods.

    ```lua
    buffer:Push({
        Kind = "Destroy",
        Entity = entity,
    })
    ```
]=]
function CommandBuffer.Push(self: CommandBuffer, command: Command): CommandBuffer
    if self._flushing == true then
        error("[CommandBuffer]: CommandBuffer must not be flushing", 2)
    end

    table.insert(self._commands, command)
    return self
end

--[=[
    Returns the number of commands currently stored
    in the command buffer.

    ```lua
    const count = buffer:Size()
    ```
]=]
function CommandBuffer.Size(self: CommandBuffer): number
    return #self._commands
end

--[=[
    Removes all commands from the command buffer
    without executing them.

    The command buffer must not be flushing.

    Returns the CommandBuffer for chaining methods.

    ```lua
    buffer:Clear()

    print(buffer:Size()) -- 0
    ```
]=]
function CommandBuffer.Clear(self: CommandBuffer): CommandBuffer
    if self._flushing == true then
        error("[CommandBuffer]: CommandBuffer must not be flushing", 2)
    end

    table.clear(self._commands)
    return self
end

--[=[
    Executes all queued commands in submission order
    using the specified execution callback.

    The callback receives each command and must not yield.

    Commands must not be added or cleared while flushing,
    and recursive flushing is not permitted.

    If a command fails to execute, execution stops immediately,
    all queued commands are discarded, and an error is thrown.

    Previously executed commands are not rolled back.

    The command buffer is emptied after execution,
    regardless of whether execution succeeds or fails.

    Returns the CommandBuffer for chaining methods.

    ```lua
    buffer:Flush(function(command)
        if command.Kind == "Destroy" then
            world:DestroyEntity(command.Entity)
        elseif command.Kind == "Set" then
            world:Set(command.Entity, command.Component, command.Value)
        elseif command.Kind == "Remove" then
            world:Remove(command.Entity, command.Component)
        end
    end)
    ```
]=]
function CommandBuffer.Flush(self: CommandBuffer, execute: (command: Command) -> ()): CommandBuffer
    if self._flushing == true then
        error("[CommandBuffer]: CommandBuffer must not be flushing", 2)
    end

    if #self._commands <= 0 then
        return self
    end

    self._flushing = true
    for _, command in self._commands do
        const success, result = pcall(execute, command)
        if not success then
            self._flushing = false
            self:Clear()
            error(`[CommandBuffer]: Error when calling Flush callback for command '{command.Kind}': '{result}'`, 2)
        end
    end

    self._flushing = false
    self:Clear()

    return self
end

return CommandBuffer