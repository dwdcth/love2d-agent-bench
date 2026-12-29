-- main.lua: LÖVE 回调、输入与纯色块绘制
local Game = require("game")

local state

function love.load()
  love.window.setTitle("Breakout")
  state = Game.new()
end

local function input()
  local kd = love.keyboard.isDown
  return {
    left = kd("left") or kd("a"),
    right = kd("right") or kd("d"),
    launch = kd("space"),
  }
end

function love.update(dt)
  Game.update(state, dt, input())
end

function love.draw()
  love.graphics.setColor(0.1, 0.1, 0.1)
  love.graphics.rectangle("fill", 0, 0, state.width, state.height)

  -- 砖块（按行着色）
  local row_colors = {
    { 0.9, 0.3, 0.3 }, { 0.9, 0.6, 0.2 },
    { 0.3, 0.8, 0.3 }, { 0.3, 0.5, 0.9 },
  }
  for i, b in ipairs(state.bricks) do
    if b.alive then
      local c = row_colors[((i - 1) % #row_colors) + 1]
      love.graphics.setColor(c[1], c[2], c[3])
      love.graphics.rectangle("fill", b.x, b.y, b.w, b.h)
    end
  end

  -- 挡板
  local p = state.paddle
  love.graphics.setColor(0.9, 0.9, 0.9)
  love.graphics.rectangle("fill", p.x, p.y, p.w, p.h)

  -- 球
  local ball = state.ball
  love.graphics.setColor(1, 1, 1)
  love.graphics.circle("fill", ball.x, ball.y, ball.r)

  -- HUD
  love.graphics.setColor(1, 1, 1)
  love.graphics.print(string.format("Score: %d   Lives: %d", state.score, state.lives), 8, 8)

  if state.ball.stuck then
    love.graphics.print("Space: 发球", state.width * 0.5 - 40, state.height * 0.6)
  end
  if state.game_over then
    love.graphics.print(state.win and "You Win!  按 R 重开" or "Game Over  按 R 重开",
      state.width * 0.5 - 70, state.height * 0.5)
  end
end

function love.keypressed(key)
  if key == "r" then
    Game.reset(state)
  end
end