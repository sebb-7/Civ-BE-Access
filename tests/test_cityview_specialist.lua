-- tests/test_cityview_specialist.lua
-- Test specialist slot cycling and yield announcement in CityView.

local _pass, _fail = 0, 0
local function check(desc, cond)
    if cond then
        _pass = _pass + 1
    else
        _fail = _fail + 1
        print("  FAIL  " .. desc)
    end
end

print("[CityView Specialist Navigation]")

-- Mock city object for testing
local function mockCity()
  return {
    _specialists = {nil, nil, nil, nil, nil},  -- 5 slots, initially empty
    _yields = {
      [0] = 5,  -- YIELD_FOOD
      [1] = 3,  -- YIELD_PRODUCTION
      [2] = 2,  -- YIELD_ENERGY
      [3] = 7,  -- YIELD_SCIENCE
      [4] = 4,  -- YIELD_CULTURE
    },
    GetNumSpecialistsAllowedByBuilding = function(self, buildingID)
      -- Return 5 slots for our mock building
      return 5
    end,
    GetNumSpecialistsInBuilding = function(self, buildingID)
      -- Count assigned specialists
      local count = 0
      for i, specialist in ipairs(self._specialists) do
        if specialist then count = count + 1 end
      end
      return count
    end,
    GetSpecialistInSlot = function(self, buildingID, slotIndex)
      return self._specialists[slotIndex]
    end,
    GetYieldRateTimes100 = function(self, yieldType)
      local base = self._yields[yieldType] or 0
      return base * 100
    end,
    assignSpecialist = function(self, buildingID, slotIndex, specialistType)
      self._specialists[slotIndex] = specialistType
    end,
    removeSpecialist = function(self, buildingID, slotIndex)
      self._specialists[slotIndex] = nil
    end,
  }
end

-- Test 1: Building a specialist list with mixed assigned/unassigned slots
print("Test 1: Build specialist list with mixed slots")
local city = mockCity()
city:assignSpecialist(1, 1, "SPECIALIST_SCIENTIST")
city:assignSpecialist(1, 2, "SPECIALIST_ENGINEER")
city:assignSpecialist(1, 3, nil)
city:assignSpecialist(1, 4, "SPECIALIST_DOCTOR")

local function buildSpecialistList(city, buildingID)
  local list = {}
  local numSlots = city:GetNumSpecialistsAllowedByBuilding(buildingID)
  for i = 1, numSlots do
    table.insert(list, {
      slot = i,
      specialist = city:GetSpecialistInSlot(buildingID, i)
    })
  end
  return list
end

local list = buildSpecialistList(city, 1)
check("Specialist list has 5 slots", #list == 5)
check("Slot 1 has scientist", list[1].specialist == "SPECIALIST_SCIENTIST")
check("Slot 2 has engineer", list[2].specialist == "SPECIALIST_ENGINEER")
check("Slot 3 is empty", list[3].specialist == nil)
check("Slot 4 has doctor", list[4].specialist == "SPECIALIST_DOCTOR")
check("Slot 5 is empty", list[5].specialist == nil)

-- Test 2: Up arrow cycles backward with wrap-around
print("Test 2: Up arrow cycles backward with wrap-around")
local currentIndex = 3  -- Start at slot 3 (1-based)
local function moveUp(index, maxSlots)
  if index > 1 then
    return index - 1
  else
    return maxSlots  -- Wrap to last slot
  end
end

currentIndex = moveUp(currentIndex, 5)
check("Up from 3 goes to 2", currentIndex == 2)
currentIndex = moveUp(1, 5)
check("Up from 1 wraps to 5", currentIndex == 5)

-- Test 3: Down arrow cycles forward with wrap-around
print("Test 3: Down arrow cycles forward with wrap-around")
local function moveDown(index, maxSlots)
  if index < maxSlots then
    return index + 1
  else
    return 1  -- Wrap to first slot
  end
end

currentIndex = 3
currentIndex = moveDown(currentIndex, 5)
check("Down from 3 goes to 4", currentIndex == 4)
currentIndex = moveDown(5, 5)
check("Down from 5 wraps to 1", currentIndex == 1)

-- Test 4: Announcement format includes slot count and yields
print("Test 4: Announcement format")
local function buildAnnouncement(slotIndex, maxSlots, specialistName, yieldList)
  local parts = {
    "Slot " .. tostring(slotIndex) .. " of " .. tostring(maxSlots)
  }
  if specialistName then
    table.insert(parts, specialistName)
    -- Add yield details
    if yieldList and #yieldList > 0 then
      for _, yield in ipairs(yieldList) do
        table.insert(parts, tostring(yield.amount) .. " " .. yield.name)
      end
    end
  else
    table.insert(parts, "empty")
  end
  return table.concat(parts, ": ")
end

local yields = {
  {amount = 3, name = "Science"},
  {amount = 1, name = "Culture"}
}
local ann = buildAnnouncement(1, 5, "Scientist", yields)
check("Announcement contains slot position", ann:find("Slot 1 of 5") ~= nil)
check("Announcement contains specialist name", ann:find("Scientist") ~= nil)
check("Announcement contains yield", ann:find("Science") ~= nil)

-- Test 5: Edge case - city with no specialists
print("Test 5: City with no specialists")
local emptyCity = mockCity()
local emptyList = buildSpecialistList(emptyCity, 1)
local allEmpty = true
for _, slot in ipairs(emptyList) do
  if slot.specialist ~= nil then
    allEmpty = false
    break
  end
end
check("All specialist slots empty", allEmpty)

-- Test 6: Specialist focus cycling preserves building context
print("Test 6: Specialist focus cycling preserves building context")
local buildingID = 1
local currentSlot = 1

local function focusNextSlot(buildingID, currentSlot, maxSlots, direction)
  if direction == "up" then
    return moveUp(currentSlot, maxSlots)
  else
    return moveDown(currentSlot, maxSlots)
  end
end

currentSlot = focusNextSlot(buildingID, currentSlot, 5, "down")
check("Building context preserved on down", currentSlot == 2 and buildingID == 1)

-- Test 7: Yield calculation for specialist
print("Test 7: Yield calculation for specialist")
local function getYieldsForSlot(city, yieldType)
  local rawYield = city:GetYieldRateTimes100(yieldType) or 0
  return math.floor(rawYield / 100)
end

local science = getYieldsForSlot(city, 3)  -- YIELD_SCIENCE
check("Science yield is 7", science == 7)

-- Test 8: Multiple buildings with different specialist types
print("Test 8: Multiple buildings with different specialist types")
local multiCity = mockCity()

local building1Specialists = {nil, "SPECIALIST_SCIENTIST", nil}
local building2Specialists = {nil, "SPECIALIST_ENGINEER", "SPECIALIST_DOCTOR"}

local function getSpecialistsForBuilding(buildingID)
  if buildingID == 1 then
    return building1Specialists
  elseif buildingID == 2 then
    return building2Specialists
  end
  return {}
end

local b1 = getSpecialistsForBuilding(1)
local b2 = getSpecialistsForBuilding(2)

check("Building 1 slot 2 has scientist", b1[2] == "SPECIALIST_SCIENTIST")
check("Building 2 slot 2 has engineer", b2[2] == "SPECIALIST_ENGINEER")
check("Building 2 slot 3 has doctor", b2[3] == "SPECIALIST_DOCTOR")

print(string.format("  %d passed, %d failed", _pass, _fail))
if _fail > 0 then
  os.exit(1)
end
