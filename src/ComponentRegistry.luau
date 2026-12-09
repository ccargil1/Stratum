--!strict
const ComponentRegistry = {}
ComponentRegistry.__index = ComponentRegistry

export type ComponentRegistry = typeof(setmetatable({} :: {
    _nextId: number,
    _nameToId: { [string]: number },
    _idToName: { [number]: string },
}, ComponentRegistry))

--[[

]]
function ComponentRegistry.new(): ComponentRegistry
    return setmetatable({
        _nextId = 1,
        _nameToId = {},
        _idToName = {},
    }, ComponentRegistry)
end

--[[

]]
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

--[[

]]
function ComponentRegistry.GetId(self: ComponentRegistry, name: string): number?
    return self._nameToId[name]
end

--[[

]]
function ComponentRegistry.GetName(self: ComponentRegistry, id: number): string?
    return self._idToName[id]
end

--[[

]]
function ComponentRegistry.IsRegistered(self: ComponentRegistry, id: number): boolean
    return self._idToName[id] ~= nil
end

--[[

]]
function ComponentRegistry.Size(self: ComponentRegistry): number
    return self._nextId - 1
end

return ComponentRegistry