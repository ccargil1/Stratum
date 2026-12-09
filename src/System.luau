--!strict
const System = {}
System.__index = System

export type SystemConfig<W> = {
    Name: string,
    Priority: number,
    Enabled: boolean?,
    Update: (world: W, deltaTime: number) -> (),
}

export type System<W> = setmetatable<{
    _name: string,
    _priority: number,
    _enabled: boolean,
    _update: (world: W, deltaTime: number) -> (),
}, typeof(System)>

--[=[
    Creates a new system using the specified configuration.

    The system name must be non-empty, and its priority
    must be a finite number.

    Systems are enabled by default unless explicitly disabled
    through the configuration.

    Lower priority values execute before higher priority
    values when managed by a system scheduler.

    ```lua
    const movementSystem = System.new<<World.World>>({
        Name = "Movement",
        Priority = 0,
        Update = function(world: World.World, deltaTime: number)
            for entity, position, velocity in world:Query(Position, Velocity) do
                world:Set(entity, Position, position + velocity * deltaTime)
            end
        end,
    })
    ```
]=]
function System.new<W>(config: SystemConfig<W>): System<W>
    const name = config.Name
    const priority = config.Priority

    if name == "" then
        error("[System]: Invalid argument #1 for 'new' (Name must not be empty)", 2)
    end

    if priority ~= priority or math.abs(priority) == math.huge then
        error(`[System]: Invalid argument #1 for 'new' (Priority must be a finite number, got {priority})`, 2)
    end

    return setmetatable({
        _name = name,
        _priority = priority,
        _enabled = config.Enabled ~= false,
        _update = config.Update
    }, System)
end

--[=[
    Returns the name of the system.

    The name is assigned during construction and is used
    to identify the system.

    ```lua
    const name = system:GetName()
    ```
]=]
function System.GetName<W>(self: System<W>): string
    return self._name
end

--[=[
    Returns the execution priority of the system.

    Lower priority values execute before higher priority
    values when managed by a system scheduler.

    ```lua
    const priority = system:GetPriority()
    ```
]=]
function System.GetPriority<W>(self: System<W>): number
    return self._priority
end

--[=[
    Determines whether the system is currently enabled.

    Returns 'true' if the system is enabled,
    or 'false' otherwise.

    ```lua
    if system:IsEnabled() then
        print("System is enabled")
    end
    ```
]=]
function System.IsEnabled<W>(self: System<W>): boolean
    return self._enabled
end

--[=[
    Enables the system.

    Does nothing if the system is already enabled.

    Returns the System for chaining methods.

    ```lua
    system:Enable()

    print(system:IsEnabled()) -- true
    ```
]=]
function System.Enable<W>(self: System<W>): System<W>
    self._enabled = true
    return self
end

--[=[
    Disables the system.

    Does nothing if the system is already disabled.

    Returns the System for chaining methods.

    ```lua
    system:Disable()

    print(system:IsEnabled()) -- false
    ```
]=]
function System.Disable<W>(self: System<W>): System<W>
    self._enabled = false
    return self
end

--[=[
    Executes the system's update callback with the specified
    world and delta time.

    The delta time represents the elapsed time in seconds
    since the previous update.

    Calling this method directly executes the callback
    regardless of whether the system is enabled.

    Returns the System for chaining methods.

    ```lua
    system:Update(world, deltaTime)
    ```
]=]
function System.Update<W>(self: System<W>, world: W, deltaTime: number): System<W>
    const thread = coroutine.create(self._update)
    const success, result = coroutine.resume(thread, world, deltaTime)

    if not success then
        error(`[System]: Error when calling Update callback for system '{self:GetName()}': '{result}'`, 2)
    end

    if coroutine.status(thread) ~= "dead" then
        coroutine.close(thread)
        error(`[System]: Update callbacks must not yield (system: '{self:GetName()}')`, 2)
    end

    return self
end

return System