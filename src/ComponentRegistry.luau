--!strict
const ComponentRegistry = {}
ComponentRegistry.__index = ComponentRegistry

export type ComponentRegistry = setmetatable<{
    _nextId: number,
    _nameToId: { [string]: number },
    _idToName: { [number]: string },
}, typeof(ComponentRegistry)>

--[=[
    Creates a new, empty component registry.

    Component identifiers start at 1 and are assigned
    sequentially as components are registered.

    ```lua
    const registry = ComponentRegistry.new()
    ```
]=]
function ComponentRegistry.new(): ComponentRegistry
    return setmetatable({
        _nextId = 1,
        _nameToId = {},
        _idToName = {},
    }, ComponentRegistry)
end

--[=[
    Registers a component with the specified name and returns
    its unique numeric identifier.

    Component names must be non-empty and must not already
    exist in this registry. Identifiers are assigned sequentially
    in registration order.

    ```lua
    const healthId = registry:Register("Health")
    const positionId = registry:Register("Position")
    ```
]=]
function ComponentRegistry.Register(self: ComponentRegistry, name: string): number
    if name == "" then
        error("[ComponentRegistry]: Invalid argument #1 for 'Register' (name must not be empty)", 2)
    end

    if self._nameToId[name] ~= nil then
        error(`[ComponentRegistry]: Invalid argument #1 for 'Register' (component '{name}' already exists)`, 2)
    end

    const nextId = self._nextId
    self._nameToId[name] = nextId
    self._idToName[nextId] = name

    self._nextId += 1

    return nextId
end

--[=[
    Returns the numeric identifier assiciated with the specified
    component name.

    Returns 'nil' if the component is not registered.

    ```lua
    const healthId = registry:GetId("Health")
    ```
]=]
function ComponentRegistry.GetId(self: ComponentRegistry, name: string): number?
    return self._nameToId[name]
end

--[=[
    Returns the component name associated with the specified
    numeric identifier.

    Returns 'nil' if the component is not registered.

    ```lua
    const name = registry:GetName(healthId :: number)
    ```
]=]
function ComponentRegistry.GetName(self: ComponentRegistry, id: number): string?
    return self._idToName[id]
end

--[=[
    Determines whether the specified component identifier
    exists in this registry.

    Returns 'true' if the identifier is registered,
    or 'false' otherwise.

    ```lua
    const registered = registry:IsRegistered(healthId :: number)
    ```
]=]
function ComponentRegistry.IsRegistered(self: ComponentRegistry, id: number): boolean
    return self._idToName[id] ~= nil
end

--[=[
    Returns the total number of components registered
    in this registry.

    Returns '0' if the registry is empty.

    ```lua
    const count = registry:Size()
    ```
]=]
function ComponentRegistry.Size(self: ComponentRegistry): number
    return self._nextId - 1
end

return ComponentRegistry