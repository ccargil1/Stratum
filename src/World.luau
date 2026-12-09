--!strict
const Component = require("./Component")
const EntityManager = require("./EntityManager")
const SparseSet = require("./SparseSet")

const World = {}
World.__index = World

type function GenerateQuery(WorldType: type, ComponentType: type)
    const overloads = {}

    for count = 1, 8 do
        const generics = {}
        const parameters = { WorldType }
        const returns = { types.optional(types.number) }

        for i = 1, count do
            const generic = types.generic("T" .. i)

            table.insert(generics, generic)
            table.insert(returns, generic)

            const component = types.copy(ComponentType)
            
            const func = types.newfunction()
            func:setparameters({ generic })
            func:setreturns({ generic })

            component:setreadproperty(types.singleton("_type"), func)
            table.insert(parameters, component)
        end

        const iterator = types.newfunction()
        iterator:setparameters({})
        iterator:setreturns(returns)

        const query = types.newfunction()
        query:setgenerics(generics)
        query:setparameters(parameters)
        query:setreturns({ iterator })

        table.insert(overloads, query)
    end

    return types.intersectionof(table.unpack(overloads))
end

type WorldData = {
    _entityManager: EntityManager.EntityManager,
    _storages: { [number]: SparseSet.SparseSet<any> },
}

export type World = setmetatable<WorldData, typeof(World)> & {
    Query: Query,
}

type Query = GenerateQuery<WorldData, Component.MakeComponent<any>>

--[=[
    Creates a new, empty world.

    Each world maintains its own entities and component storage
    independently of other worlds.

    Component definitions can be shared across multiple worlds,
    but their associated data is stored independently.

    ```lua
    const world = World.new()
    ```
]=]
function World.new(): World
    return setmetatable({
        _entityManager = EntityManager.new(),
        _storages = {}
    }, World)
end

function World._getOrCreateStorage<T>(self: World, component: Component.Component<T>): SparseSet.SparseSet<T>
    const existingStorage = self._storages[component.Id]
    if existingStorage ~= nil then
        return existingStorage
    end

    const newSparseSet = SparseSet.new()
    self._storages[component.Id] = newSparseSet

    return newSparseSet
end

--[=[
    Creates a new entity within the world and returns its
    numeric identifier.

    Newly created entities do not contain any components.
    Components can be assigned using 'World:Set()'.

    Throws an error if the entitiy limit has been reached
    and no reusable entity slots are available.

    ```lua
    const entity = world:CreateEntity()
    world:Set(entity, Health, 100)
    ```
]=]
function World.CreateEntity(self: World): number
    return self._entityManager:Create()
end

--[=[
    Determines whether the specified entity is currently
    alive within the world.

    Returns 'false' if the identifier is invalid or the
    entity has been destroyed.

    ```lua
    if world:IsAlive(entity) then
        print("Entity is alive")
    end
    ```
]=]
function World.IsAlive(self: World, entity: number): boolean
    return self._entityManager:IsAlive(entity)
end

--[=[
    Assigned the specified component value to an entity.

    If the entity does not already contain the component,
    it is added. Otherwise, its existing value is replaced.

    The value must match the component's data type and
    must not be 'nil'.

    Throws an error if the entity is not alive.

    Returns the World for chaining methods.

    ```lua
    world:Set(entity, Health, 100)
    world:Set(entity, Health, 50)

    print(world:Get(entity, Health)) -- 50
    ```
]=]
function World.Set<T>(self: World, entity: number, component: Component.Component<T>, value: T): World
    if not self:IsAlive(entity) then
        error(`[World]: Cannot set component '{component.Name}' on entity {entity} (entity is not alive)`, 2)
    end

    const storage = self:_getOrCreateStorage(component)
    storage:Set(entity, value)

    return self
end

--[=[
    Returns the value of the specified component associated
    with an entity.

    The returned value is typed according to the component's
    defined data type.

    Returns 'nil' if the entity is not alive or does not
    contain the specified component.

    ```lua
    const health = world:Get(entity, Health)

    if health ~= nil then
        print(health)
    end
    ```
]=]
function World.Get<T>(self: World, entity: number, component: Component.Component<T>): T?
    if not self:IsAlive(entity) then
        return nil
    end

    const existingStorage = self._storages[component.Id]
    if existingStorage == nil then
        return nil
    end

    return existingStorage:Get(entity)
end

--[=[
    Determines whether the specified entity contains 
    the given component.

    Returns 'false' if the entity is not alive or does not
    contain the component.

    Component presence is independent of its stored value.
    A component containing 'false' is still considered present.

    ```lua
    if world:Has(entity, Health) then
        print("Entity has a Health component")
    end
    ```
]=]
function World.Has<T>(self: World, entity: number, component: Component.Component<T>): boolean
   if not self:IsAlive(entity) then
        return false
    end

    const existingStorage = self._storages[component.Id]
    if existingStorage == nil then
        return false
    end

    return existingStorage:Has(entity)
end

--[=[
    Removes the specified component and its associated
    value from an entity.

    The entity itself remains alive, and all other
    components are unaffected.

    Does nothing if the entity is not alive or does no
    contain the specified component.

    Returns the World for chaining methods.

    ```lua
    world:Remove(entity, Health)

    print(world:Has(entity, Health)) -- false
    ```
]=]
function World.Remove<T>(self: World, entity: number, component: Component.Component<T>): World
    if not self:IsAlive(entity) then
        return self
    end

    const existingStorage = self._storages[component.Id]
    if existingStorage == nil then
        return self
    end

    existingStorage:Remove(entity)

    return self
end

--[=[
    Returns an iterator over all entities containing every
    specified component.

    Each iteration yields an entity identifier followed by
    its component values in the order they were requested.

    The query iterates over the smallest component storage
    to minimize the number of entities examined.

    At least one component must be specified. Static type
    inference is supported for up to eight components.

    If no entities math the query, the iterator produces
    no results.

    Iteration order is not guaranteed. Entities must not be
    destroyed, and components must not be added or removed
    during iteration. Existing component values may be updated.

    ```lua
    for entity, position, velocity in world:Query(Position, Velocity) do
        world:Set(entity, Position, position + velocity * deltaTime)
    end
    ```
]=]
function World.Query(self: World, ...: Component.Component<any>): () -> (number?, ...any)
    const components = { ... }
    if #components == 0 then
        error("[World]: Invalid argument #1 for 'Query' (must pass at least one Component)", 2)
    end

    const storages: { SparseSet.SparseSet<any> } = {}
    local smallestStorage: SparseSet.SparseSet<any>? = nil
    local smallestSize = math.huge

    for _, component in components do
        const existingStorage = self._storages[component.Id]
        if existingStorage == nil then
            return function()
                return nil
            end
        end

        table.insert(storages, existingStorage)

        const storageSize = existingStorage:Size()
        if storageSize < smallestSize then
            smallestStorage = existingStorage
            smallestSize = storageSize
        end
    end

    -- smallestStorage cannot be nil at this point
    const storage = smallestStorage :: SparseSet.SparseSet<any>
    const iterator = storage:Iterate()

    return function()
        while true do
            const candidate = iterator()
            if candidate == nil then
                return nil
            end
            
            local matchesQuery = true
            for _, storage in storages do
                if not storage:Has(candidate) then
                    matchesQuery = false
                    break
                end
            end

            if not matchesQuery then
                continue
            end

            const values = table.create(#storages)
            for i = 1, #storages do
                const storage = storages[i]
                const data = storage:Get(candidate)

                values[i] = data
            end

            return candidate, table.unpack(values)
        end
    end
end

--[=[
    Destroys the specified entity and removes all of its
    associated components from the world.

    The entity's identifier is permanently invalidated
    within this world. Its underlying slot may be reused
    by a newly created entity with a different generation.

    Does nothing if the entity is not alive.

    Returns the World for chaining methods.

    ```lua
    world:DestroyEntity(entity)

    print(world:IsAlive(entity)) -- false
    ```
]=]
function World.DestroyEntity(self: World, entity: number): World
    if not self:IsAlive(entity) then
        return self
    end

    for _, set in self._storages do
        -- issue with having 'any' as a generic type, fixed with this line
        const sparseSet = set :: SparseSet.SparseSet<any>
        sparseSet:Remove(entity)
    end

    self._entityManager:Destroy(entity)

    return self
end

return World