--!strict
const System = require("./System")

const SystemScheduler = {}
SystemScheduler.__index = SystemScheduler

type SystemEntry<W> = {
    System: System.System<W>,
    Order: number,
}

export type SystemScheduler<W> = setmetatable<{
    _systemsByName: { [string]: SystemEntry<W> },
    _orderedSystems: { SystemEntry<W> },
    _nextOrder: number,
    _dirty: boolean,
    _updating: boolean,
}, typeof(SystemScheduler)>

--[=[
    Creates a new system scheduler.

    The scheduler manages the registration and execution of systems.
    Systems are executed in ascending priority order, with systems
    of equal priority executed in registration order.

    ```lua
    const scheduler = SystemScheduler.new<<World.World>>()
    ```
]=]
function SystemScheduler.new<W>(): SystemScheduler<W>
    return setmetatable({
        _systemsByName = {},
        _orderedSystems = {},
        _nextOrder = 1,
        _dirty = false,
        _updating = false,
    }, SystemScheduler)
end

function SystemScheduler._sort<W>(self: SystemScheduler<W>)
    if self._dirty == false then
        return
    end

    table.sort(self._orderedSystems, function(a: SystemEntry<W>, b: SystemEntry<W>): boolean
        const priorityA = a.System:GetPriority()
        const priorityB = b.System:GetPriority()

        if priorityA == priorityB then
            return a.Order < b.Order
        end

        return priorityA < priorityB
    end)

    self._dirty = false
end

--[=[
    Registers a system with the scheduler.

    System names must be unique within the scheduler.
    Systems cannot be registered while the scheduler is updating.

    Returns the scheduler for method chaining.

    ```lua
    scheduler:Register(MovementSystem)
    ```
]=]
function SystemScheduler.Register<W>(self: SystemScheduler<W>, system: System.System<W>): SystemScheduler<W>
    if self._updating == true then
        error("[SystemScheduler]: SystemScheduler must not be updating", 2)
    end

    const name = system:GetName()
    if self._systemsByName[name] then
        error(`[SystemScheduler]: System with name '{name}' is already registered`, 2)
    end

    const entry: SystemEntry<W> = {
        System = system,
        Order = self._nextOrder
    }

    self._systemsByName[name] = entry
    table.insert(self._orderedSystems, entry)

    self._nextOrder += 1
    self._dirty = true

    return self
end

--[=[
    Unregisters the system with the specified name.

    If no system with the specified name exists, nothing happens.
    Systems cannot be unregistered while the scheduler is updating.

    Returns the scheduler for method chaining.

    ```lua
    scheduler:Unregister("Movement")
    ```
]=]
function SystemScheduler.Unregister<W>(self: SystemScheduler<W>, name: string): SystemScheduler<W>
    if self._updating == true then
        error("[SystemScheduler]: SystemScheduler must not be updating", 2)
    end

    const entry = self._systemsByName[name]
    if entry == nil then
        return self
    end

    const index = table.find(self._orderedSystems, entry)
    if index == nil then
        error("[SystemScheduler]: System storage is inconsistent", 2)
    end

    self._systemsByName[name] = nil
    table.remove(self._orderedSystems, index)

    return self
end

--[=[
    Returns the system with the specified name.

    If no system with the specified name exists, returns 'nil'.

    ```lua
    const system = scheduler:Get("Movement")
    ```
]=]
function SystemScheduler.Get<W>(self: SystemScheduler<W>, name: string): System.System<W>?
    const entry = self._systemsByName[name]
    return if entry ~= nil then entry.System else nil
end

--[=[
    Returns whether a system with the specified name is registered.

    Both enabled and disabled systems are considered registered.

    ```lua
    const registered = scheduler:Has("Movement")
    ```
]=]
function SystemScheduler.Has<W>(self: SystemScheduler<W>, name: string): boolean
    return self._systemsByName[name] ~= nil
end

--[=[
    Returns the number of systems registered with the scheduler.

    Both enabled and disabled systems are included.

    ```lua
    const count = scheduler:Size()
    ```
]=]
function SystemScheduler.Size<W>(self: SystemScheduler<W>): number
    return #self._orderedSystems
end

--[=[
    Executes all enabled systems using the specified world and delta time.

    Systems are executed in ascending priority order, with systems
    of equal priority executed in registration order.

    Update callbacks must not yield. If a callback throws an error
    or yields, the update is terminated and the error is propagated.
    Changed made before the error are not reverted.

    Systems cannot be registered or unregistered, and the scheduler
    cannot be cleared or updated recursively during an update.

    Returns the scheduler for method chaining.

    ```lua
    scheduler:Update(world, deltaTime)
    ```
]=]
function SystemScheduler.Update<W>(self: SystemScheduler<W>, world: W, deltaTime: number): SystemScheduler<W>
    if self._updating == true then
        error("[SystemScheduler]: SystemScheduler must not be updating", 2)
    end

    self:_sort()
    self._updating = true

    for _, entry in self._orderedSystems do
        if not entry.System:IsEnabled() then
            continue
        end

        const success, result = pcall(entry.System.Update, entry.System, world, deltaTime)
        if not success then
            self._updating = false
            error(result, 0)
        end
    end

    self._updating = false
    return self
end

--[=[
    Unregisters all systems from the scheduler and resets
    the registration order.

    The scheduler cannot be cleared while it is updating.

    Returns the scheduler for method chaining.

    ```lua
    scheduler:Clear()
    ```
]=]
function SystemScheduler.Clear<W>(self: SystemScheduler<W>): SystemScheduler<W>
    if self._updating == true then
        error("[SystemScheduler]: SystemScheduler must not be updating", 2)
    end

    table.clear(self._systemsByName)
    table.clear(self._orderedSystems)
    self._nextOrder = 1
    self._dirty = false

    return self
end

return SystemScheduler