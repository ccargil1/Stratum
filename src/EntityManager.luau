--!strict
const SLOT_BITS = 20
const GENERATION_BITS = 12
const SLOT_MASK = 2 ^ SLOT_BITS - 1
const GENERATION_MASK = 2 ^ GENERATION_BITS - 1
const ENTITY_MASK = 2 ^ (SLOT_BITS + GENERATION_BITS) - 1

const EntityManager = {}
EntityManager.__index = EntityManager

export type EntityManager = setmetatable<{
    _generations: { number },
    _alive: { boolean },
    _freeSlots: { number },
    _nextSlot: number,
}, typeof(EntityManager)>

const function encodeEntity(slot: number, generation: number): number
    return bit32.bor(
        bit32.lshift(generation, SLOT_BITS),
        slot
    )
end

const function decodeSlot(entity: number): number
    return bit32.band(entity, SLOT_MASK)
end

const function decodeGeneration(entity: number): number
    return bit32.rshift(entity, SLOT_BITS)
end

const function isValidEntityId(entity: number): boolean
    return entity % 1 == 0 and entity >= 1 and entity <= ENTITY_MASK
end

--[=[
    Creates a new, empty entity manager.

    Each entity manager maintains its own entity identifiers,
    generations, and reusable slots independently.

    ```lua
    const entityManager = EntityManager.new()
    ```
]=]
function EntityManager.new(): EntityManager
    return setmetatable({
        _generations = {},
        _alive = {},
        _freeSlots = {},
        _nextSlot = 1,
    }, EntityManager)
end

--[=[
    Creates a new entity and returns its numeric identifier.

    Previously freed entity slots are reused when available.
    Each identifier contains a slot and generation, preventing
    destroyed entity identifiers from becoming valid again.

    Throws an error if the entity limit has been reached
    and no reusable slots are available.

    ```lua
    const entity = entityManager:Create()
    ```
]=]
function EntityManager.Create(self: EntityManager): number
    const freeSlot = table.remove(self._freeSlots, #self._freeSlots)
    local slot: number

    if freeSlot == nil then
        -- create new slot
        if self._nextSlot > SLOT_MASK then
            error("[EntityManager]: Exceeded entity limit", 2)
        end

        slot = self._nextSlot

        self._generations[slot] = 0
        self._nextSlot += 1
    else
        -- use old slot
        slot = freeSlot
    end

    self._alive[slot] = true

    return encodeEntity(slot, self._generations[slot])
end

--[=[
    Determines whether the specified entity is currently alive.

    Returns 'false' if the identifier is invalid, the entity
    has been destroyed, or its generation no longer matches 
    the current generation of its slot.

    ```lua
    if entityManager:IsAlive(entity) then
        print("Entity is alive")
    end
    ```
]=]
function EntityManager.IsAlive(self: EntityManager, entity: number): boolean
    if not isValidEntityId(entity) then
        return false
    end

    const slot = decodeSlot(entity)
    const generation = decodeGeneration(entity)

    return self._alive[slot] == true
        and generation == self._generations[slot]
end

--[=[
    Destroys the specified entity and invalidates its identifier.

    The entity's slot becomes available for reuse with an
    incremented generation. If the maximum generation has
    been reached, the slot is permanently retired.

    Does nothing if the specified entity is invalid or
    is no longer alive.

    Returns the EntityManager for chaining methods.

    ```lua
    entityManager:Destroy(entity)
    ```
]=]
function EntityManager.Destroy(self: EntityManager, entity: number): EntityManager
    if not self:IsAlive(entity) then
        return self
    end

    const slot = decodeSlot(entity)

    self._alive[slot] = false

    if self._generations[slot] >= GENERATION_MASK then
        return self
    end

    self._generations[slot] += 1
    table.insert(self._freeSlots, slot)

    return self
end

return EntityManager