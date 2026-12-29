-- main.lua: LÖVE callbacks, input and drawing only
local Game = require("game")

local state

function love.load()
  love.window.setTitle("Snake")
  state = Game.new()
end

local function read_input()
  local kd = love.keyboard.isDown
  return {
    up = kd("up") or kd("w"),
    down = kd("down") or kd("s"),
    left = kd("left") or kd("a"),
    right = kd("right") or kd("d"),
  }
end

function love.update(dt)
  if state.game_over then return end
  Game.update(state, dt, read_input())
end

function love.keypressed(key)
  if key == "r" then
    Game.reset(state)
  elseif key == "escape" then
    love.event.quit()
  end
end

function love.draw()
  local t = state.tile_size
  -- background
  love.graphics.setColor(0.12, 0.14, 0.18)
  love.graphics.rectangle("fill", 0, 0, state.cols * t, state.rows * t)
  -- food
  love.graphics.setColor(0.9, 0.25, 0.25)
  love.graphics.rectangle("fill", (state.food.col - 1) * t, (state.food.row - 1) * t, t, t)
  -- snake
  for i, seg in ipairs(state.snake) do
    if i == 1 then
      love.graphics.setColor(0.3, 0.95, 0.4)
    else
      love.graphics.setColor(0.2, 0.7, 0.3)
    end
    love.graphics.rectangle("fill", (seg.col - 1) * t, (seg.row - 1) * t, t, t)
  end
  -- score
  love.graphics.setColor(1, 1, 1)
  love.graphics.print("Score: " .. state.score, 8, 8)
  if state.game_over then
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Game Over - press R to restart", 140, 260)
  end
end
