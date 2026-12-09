--!strict
const Component = require("@self/Component")
const System = require("@self/System")
const World = require("@self/World")

export type Component<T> = Component.Component<T>
export type System<W> = System.System<W>
export type SystemConfig<W> = System.SystemConfig<W>
export type World = World.World

const ECS = table.freeze({
    Component = Component,
    System = System,
    World = World,
})

return ECS