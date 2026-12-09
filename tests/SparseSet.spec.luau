const SparseSet = require("@game/ReplicatedStorage/ECS/SparseSet")

return function()
    const testSet1 = SparseSet.new()

    assert(testSet1:Size() == 0, "[SparseSet.spec]: Expected testSet1 size to be 0")
    assert(testSet1:Has(1) == false, "[SparseSet.spec]: Expected testSet1 to be empty")
    assert(testSet1:Get(1) == nil, "[SparseSet.spec]: Expected testSet1 to not contain entity 1")

    testSet1:Set(7, 100)
    assert(testSet1:Size() == 1, "[SparseSet.spec]: Expected testSet1 size to be 1")
    assert(testSet1:Has(7) == true, "[SparseSet.spec]: Expected testSet1 to have entity 7")
    assert(testSet1:Get(7) == 100, "[SparseSet.spec]: Expected entity 7 to have a value of 100")

    testSet1:Set(42, 200)
    assert(testSet1:Size() == 2, "[SparseSet.spec]: Expected testSet1 size to be 2")

    testSet1:Set(7, 500)
    assert(testSet1:Size() == 2, "[SparseSet.spec]: Expected testSet1 size to be 2")

    assert(testSet1:Get(7) == 500, "[SparseSet.spec]: Expected entity 7 to have a value of 500")
    assert(testSet1:Get(42) == 200, "[SparseSet.spec]: Expected entity 42 to have a value of 200")
    assert(testSet1:Get(99) == nil, "[SparseSet.spec]: Expected entity 99 to not exist")

    const testSet2 = SparseSet.new()
    testSet2:Set(7, 100)
    testSet2:Set(15, 200)
    testSet2:Set(23, 300)
    testSet2:Set(42, 500)

    testSet2:Remove(15)
    assert(testSet2:Size() == 3, "[SparseSet.spec]: Expected testSet2 size to be 3")
end
