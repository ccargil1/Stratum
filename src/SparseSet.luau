--!strict
const SparseSet = {}
SparseSet.__index = SparseSet

export type SparseSet<T> = setmetatable<{
    _dense: { number },
    _sparse: { [number]: number },
    _data: { T },
}, typeof(SparseSet)>

--[=[
    Creates a new, empty SparseSet for storing entity identifiers
    and their associated data.

    The generic type determines the type of data stored
    within the SparseSet.

    ```lua
    const storage = SparseSet.new<<number>>()
    ```
]=]
function SparseSet.new<T>(): SparseSet<T>
    return setmetatable({
        _dense = {},
        _sparse = {},
        _data = {},
    }, SparseSet)
end

--[=[
    Determines whether the specified entity exists
    in the SparseSet.

    Returns 'true' if the entity is present,
    or 'false' otherwise.

    ```lua
    if storage:Has(entity) then
        print("Entity exists")
    end
    ```
]=]
function SparseSet.Has<T>(self: SparseSet<T>, entity: number): boolean
    return self._sparse[entity] ~= nil
end

--[=[
    Returns the data associated with the specified entity.

    Returns 'nil' if the entity is not present
    in the SparseSet.

    ```lua
    const health = storage:Get(entity)
    ```
]=]
function SparseSet.Get<T>(self: SparseSet<T>, entity: number): T?
    const index = self._sparse[entity]
    const data = if index ~= nil then self._data[index] else nil

    return data
end

--[=[
    Associates the specified value with an entity.

    If the entity is not present, it is inserted into the
    SparseSet. Otherwise, its existing data is replaced.

    The value must not be 'nil'.

    Returns the SparseSet for chaining methods.

    ```lua
    storage:Set(entity, 100)
    storage:Set(entity, 50)

    print(storage:Get(entity)) -- 50
    ```
]=]
function SparseSet.Set<T>(self: SparseSet<T>, entity: number, value: T): SparseSet<T>
    if value == nil then
        error("[SparseSet]: Invalid argument #2 for 'Set' (value must not be nil)", 2)
    end

    const index = self._sparse[entity]
    if index == nil then
        const newIndex = self:Size() + 1
        self._dense[newIndex] = entity
        self._sparse[entity] = newIndex
        self._data[newIndex] = value

        return self
    end

    self._data[index] = value

    return self
end

--[=[
    Returns the total number of entities currently stored
    in the SparseSet.

    Returns '0' if the SparseSet is empty.

    ```lua
    const count = storage:Size()
    ```
]=]
function SparseSet.Size<T>(self: SparseSet<T>): number
    return #self._dense
end

--[=[
    Removes the specified entity and its associated data
    from the SparseSet.

    Uses a swap-and-pop operation to maintain contiguous
    storage without shifting subsequent elements.

    Does nothing if the entity is not present.
    Insertion order is not preserved.

    Returns the SparseSet for chaining methods.

    ```lua
    storage:Remove(entity)

    print(storage:Has(entity)) -- false
    ```
]=]
function SparseSet.Remove<T>(self: SparseSet<T>, entity: number): SparseSet<T>
    const index = self._sparse[entity]
    if index == nil then
        return self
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

    return self
end

--[=[
    Removes all entities and their associated data
    from the SparseSet.

    The SparseSet remains valid and can be reused
    without creating a new instance.

    Returns the SparseSet for chaining methods.

    ```lua
    storage:Clear()

    print(storage:Size()) -- 0
    ```
]=]
function SparseSet.Clear<T>(self: SparseSet<T>): SparseSet<T>
    table.clear(self._dense)
    table.clear(self._sparse)
    table.clear(self._data)

    return self
end

--[=[
    Returns an iterator over all entities and their
    associated data in the SparseSet.

    Each iteration yields an entity identifier followed
    by its associated value.

    Iteration order is not guaranteed. Entities must not
    be inserted or removed, and the SparseSet must not be
    cleared during iteration.

    Existing entity data may be updated during iteration.

    ```lua
    for entity, value in storage:Iterate() do
        print(entity, value)
    end
    ```
]=]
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