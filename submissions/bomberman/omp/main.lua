-- main.lua: LÖVE 回调、输入与绘制
local Game = require("game")

local state

function love.load()
  state = Game.new()
end

local function input()
  local k = love.keyboard.isDown
  return {
    up    = k("up") or k("w"),
    down  = k("down") or k("s"),
    left  = k("left") or k("a"),
    right = k("right") or k("d"),
    bomb  = k("space"),
  }
end

function love.update(dt)
  if love.keyboard.isDown("r") then Game.reset(state) end
  Game.update(state, dt, input())
end

function love.draw()
  local ts = state.tile_size
  -- 地图
  for row = 1, state.rows do
    for col = 1, state.cols do
      local t = Game.get_tile(state, col, row)
      local x, y = (col - 1) * ts, (row - 1) * ts
      if t == 1 then
        love.graphics.setColor(0.25, 0.25, 0.3)
        love.graphics.rectangle("fill", x, y, ts, ts)
      elseif t == 2 then
        love.graphics.setColor(0.7, 0.45, 0.2)
        love.graphics.rectangle("fill", x, y, ts, ts)
        love.graphics.setColor(0.55, 0.35, 0.15)
        love.graphics.rectangle("line", x + 2, y + 2, ts - 4, ts - 4)
      else
        love.graphics.setColor(0.12, 0.15, 0.12)
        love.graphics.rectangle("fill", x, y, ts, ts)
      end
    end
  end
  -- 炸弹
  for _, b in ipairs(state.bombs) do
    local pulse = 0.5 + 0.5 * math.sin(b.timer * 12)
    love.graphics.setColor(0.1, 0.1, 0.1)
    love.graphics.rectangle("fill", b.x - ts * 0.3, b.y - ts * 0.3, ts * 0.6, ts * 0.6)
    love.graphics.setColor(1, 0.3 + pulse * 0.5, 0.2)
    love.graphics.rectangle("fill", b.x - 3, b.y - ts * 0.3 - 6, 6, 8)
  end
  -- 火焰
  for _, f in ipairs(state.explosions) do
    love.graphics.setColor(1, 0.6, 0.1, 0.85)
    love.graphics.rectangle("fill", f.x - ts * 0.4, f.y - ts * 0.4, ts * 0.8, ts * 0.8)
  end
  -- 敌人
  for _, e in ipairs(state.enemies) do
    love.graphics.setColor(0.9, 0.2, 0.3)
    love.graphics.rectangle("fill", e.x - ts * 0.3, e.y - ts * 0.3, ts * 0.6, ts * 0.6)
  end
  -- 玩家
  love.graphics.setColor(0.2, 0.6, 1)
  love.graphics.rectangle("fill", state.player.x - ts * 0.3, state.player.y - ts * 0.3, ts * 0.6, ts * 0.6)
  -- HUD
  love.graphics.setColor(1, 1, 1)
  love.graphics.print(string.format("HP: %d  Score: %d  Enemies: %d  [R] Restart", state.player.hp, state.score, #state.enemies), 8, 4)
  if state.game_over then
    love.graphics.setColor(1, 0.2, 0.2)
    love.graphics.print("GAME OVER  -  press R", 230, 250)
  elseif state.win then
    love.graphics.setColor(0.2, 1, 0.3)
    love.graphics.print("YOU WIN!  -  press R", 230, 250)
  end
end
