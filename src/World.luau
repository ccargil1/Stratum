--!strict
const Component = require("./Component")
const EntityManager = require("./EntityManager")
const SparseSet = require("./SparseSet")

const World = {}
World.__index = World

type function GenerateQuery(ComponentType: type)
    const overloads = {}

    for count = 1, 8 do
        const Self = types.generic("Self")

        const generics = { Self }
        const parameters = { Self }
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

export type World = setmetatable<{
    _entityManager: EntityManager.EntityManager,
    _storages: { [number]: SparseSet.SparseSet<any> }
}, typeof(World)>

type Query = GenerateQuery<Component.MakeComponent<any>>

--[[

]]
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

--[[

]]
function World.CreateEntity(self: World): number
    return self._entityManager:Create()
end

--[[

]]
function World.IsAlive(self: World, entity: number): boolean
    return self._entityManager:IsAlive(entity)
end

--[[

]]
function World.Set<T>(self: World, entity: number, component: Component.Component<T>, value: T)
    if not self:IsAlive(entity) then
        error(`[World]: Cannot set component '{component.Name}' on entity {entity} (entity is not alive)`, 2)
    end

    const storage = self:_getOrCreateStorage(component)
    storage:Set(entity, value)
end

--[[

]]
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

--[[

]]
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

--[[

]]
function World.Remove<T>(self: World, entity: number, component: Component.Component<T>)
    if not self:IsAlive(entity) then
        return
    end

    const existingStorage = self._storages[component.Id]
    if existingStorage == nil then
        return
    end

    existingStorage:Remove(entity)
end

--[[

]]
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

--[[

]]
function World.DestroyEntity(self: World, entity: number)
    if not self:IsAlive(entity) then
        return
    end

    for _, set in self._storages do
        -- issue with having 'any' as a generic type, fixed with this line
        const sparseSet = set :: SparseSet.SparseSet<any>
        sparseSet:Remove(entity)
    end

    self._entityManager:Destroy(entity)
end

--[[
-------------------------------------------------------------------------------
- TESING
-------------------------------------------------------------------------------
]]

type function TestFunction(T: type)
    return types.newfunction(
        { head = { T } },
        { head = { types.number } }
    )
end

type TestWorldFunction = TestFunction<World>

const testWorld = World.CreateEntity :: TestWorldFunction

const query = World.Query :: Query

const Health = Component.new<<number>>("TestHealth")
const Position = Component.new<<Vector3>>("TestPosition")
const Name = Component.new<<string>>("TestName")

const world = World.new()

const testEntity = testWorld(world)

const iterator1 = query(world, Health)
const iterator2 = query(world, Health, Position)
const iterator3 = query(world, Health, Position, Name)

return World