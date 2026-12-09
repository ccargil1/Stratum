--!strict
const ComponentRegistry = require("./ComponentRegistry")
const registry = ComponentRegistry.new()

const Component = {}

export type Component<T> = {
    read Id: number,
    read Name: string,
    read _type: ( (T) -> T ),
}

export type function MakeComponent(T)
    const component = types.newtable()

    component:setreadproperty(types.singleton("Id"), types.number)
    component:setreadproperty(types.singleton("Name"), types.string)

    const func = types.newfunction()
    func:setparameters({ T })
    func:setreturns({ T })

    component:setreadproperty(types.singleton("_type"), func)

    return component
end

--[=[
    Creates a new component with the specified name.

    The component name must be unique and non-empty.
    The returned component is immutable.

    ```lua
    const Health = Component.new<<number>>("Health")
    ```
]=]
function Component.new<T>(name: string): Component<T>
    const id = registry:Register(name)

    return table.freeze({
        Id = id,
        Name = name,
        _type = function(value: T): T
            return value
        end
    })
end

return Component