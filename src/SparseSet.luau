--!strict
const SparseSet = {}
SparseSet.__index = SparseSet

export type SparseSet<T> = typeof(setmetatable({} :: {
    _dense: { number },
    _sparse: { [number]: number },
    _data: { T },
}, SparseSet))

--[[
    Creates a new SparseSet.
]]
function SparseSet.new<T>(): SparseSet<T>
    return setmetatable({
        _dense = {},
        _sparse = {},
        _data = {},
    }, SparseSet)
end

--[[
    Checks if the SparseSet contains the given entity.
]]
function SparseSet.Has<T>(self: SparseSet<T>, entity: number): boolean
    return self._sparse[entity] ~= nil
end

--[[
    Returns the data associated with the given entity,
    or nil if the entity is not present.
]]
function SparseSet.Get<T>(self: SparseSet<T>, entity: number): T?
    const index = self._sparse[entity]
    const data = if index ~= nil then self._data[index] else nil

    return data
end

--[[
    Returns the number of entities in the SparseSet.
]]
function SparseSet.Size<T>(self: SparseSet<T>): number
    return #self._dense
end

--[[
    Associates the given data with an entity.
    Inserts the entity if it is not already present,
    otherwise updates its existing data.
    The value must not be nil.
]]
function SparseSet.Set<T>(self: SparseSet<T>, entity: number, value: T)
    if value == nil then
        error("[SparseSet]: Invalid argument #2 for 'Set' (value must not be nil)", 2)
    end

    const index = self._sparse[entity]
    if index == nil then
        const newIndex = self:Size() + 1
        self._dense[newIndex] = entity
        self._sparse[entity] = newIndex
        self._data[newIndex] = value

        return
    end

    self._data[index] = value
end

--[[
    Removes the given entity and its associated data using swap-and-pop.
    Does nothing if the entity is not present.
    Does not preserve insertion order.
]]
function SparseSet.Remove<T>(self: SparseSet<T>, entity: number)
    const index = self._sparse[entity]
    if index == nil then
        return
    end

    const lastIndex = self:Size()
    const lastEntity = self._dense[lastIndex]
    const lastData = self._data[lastIndex]

    self._sparse[lastEntity] = index
    self._sparse[entity] = nil

    self._dense[index] = lastEntity
    self._data[index] = lastData

    self._dense[lastIndex] = nil
    self._data[lastIndex] = nil
end

--[[
    Removes all entities from the SparseSet.
]]
function SparseSet.Clear<T>(self: SparseSet<T>)
    table.clear(self._dense)
    table.clear(self._sparse)
    table.clear(self._data)
end

--[[
    Returns an iterator over all entities and their associated data.
    Iteration order is not guaranteed.
    Entities must not be inserted or removed during iteration.
]]
function SparseSet.Iterate<T>(self: SparseSet<T>): () -> (number?, T?)
    local index = 0

    return function()
        index += 1

        if index > self:Size() then
            return nil, nil
        end

        return self._dense[index], self._data[index]
    end
end

return SparseSet