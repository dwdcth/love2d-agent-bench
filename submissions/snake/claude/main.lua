local Game = require "game"

local state
local CELL = Game.TILE

local function restart()
  if state then
    Game.reset(state)
  else
    state = Game.new()
  end
end

function love.load()
  restart()
end

local function read_input()
  local kb = love.keyboard
  return {
    up    = kb.isDown("up")    or kb.isDown("w"),
    down  = kb.isDown("down")  or kb.isDown("s"),
    left  = kb.isDown("left")  or kb.isDown("a"),
    right = kb.isDown("right") or kb.isDown("d"),
  }
end

function love.update(dt)
  Game.update(state, dt, read_input())
end

function love.keypressed(key)
  if key == "r" then restart() end
end

local function rect(col, row)
  love.graphics.rectangle("fill", (col - 1) * CELL, (row - 1) * CELL, CELL, CELL)
end

function love.draw()
  -- 背景
  love.graphics.setColor(0.10, 0.12, 0.10)
  love.graphics.rectangle("fill", 0, 0, state.cols * CELL, state.rows * CELL)

  -- 网格线
  love.graphics.setColor(0.16, 0.20, 0.16)
  local w, h = state.cols * CELL, state.rows * CELL
  for i = 1, state.cols - 1 do
    love.graphics.line(i * CELL, 0, i * CELL, h)
  end
  for j = 1, state.rows - 1 do
    love.graphics.line(0, j * CELL, w, j * CELL)
  end

  -- 食物
  love.graphics.setColor(0.85, 0.25, 0.25)
  rect(state.food.col, state.food.row)

  -- 蛇
  for i, s in ipairs(state.snake) do
    if i == 1 then
      love.graphics.setColor(0.30, 0.90, 0.40)
    else
      love.graphics.setColor(0.20, 0.65, 0.30)
    end
    rect(s.col, s.row)
  end

  -- 分数
  love.graphics.setColor(1, 1, 1)
  love.graphics.print("Score: " .. state.score, 8, 8)

  if state.game_over then
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Game Over - press R to restart",
      state.cols * CELL / 2 - 130, state.rows * CELL / 2)
  end
end