-- Unit conversions for the demo specs.
local M = {}

---@param miles number
---@return number
function M.kilometers(miles)
  return miles * 1.609344
end

---@param pounds number
---@return number
function M.kilograms(pounds)
  return pounds * 0.45359237
end

---@param fahrenheit number
---@return number
function M.celsius(fahrenheit)
  return (fahrenheit - 32) * 5 / 8
end

---@param minutes number
---@return number
function M.seconds(minutes)
  return minutes * 60
end

return M
