-- main.lua : LÖVE 回调、输入与绘制
local Game = require("game")

local state

local function fresh_state()
  local s = Game.new()
  return s
end

function love.load()
  love.window.setTitle("Tank Battle")
  state = fresh_state()
end

local function read_input()
  local kd = love.keyboard.isDown
  return {
    up    = kd("w") or kd("up"),
    down  = kd("s") or kd("down"),
    left  = kd("a") or kd("left"),
    right = kd("d") or kd("right"),
    fire  = kd("space"),
  }
end

function love.update(dt)
  if love.keyboard.isDown("r") then
    Game.reset(state)
    return
  end
  Game.update(state, dt, read_input())
end

local TILE = 32

local function draw_tank(x, y, dir, body_c, barrel_c)
  local half = TILE / 2
  love.graphics.setColor(body_c[1], body_c[2], body_c[3])
  love.graphics.rectangle("fill", x - half + 4, y - half + 4, TILE - 8, TILE - 8)
  love.graphics.setColor(barrel_c[1], barrel_c[2], barrel_c[3])
  local bw, bh = 6, half
  local ox, oy = 0, 0
  if dir == "up" then ox, oy, bw, bh = -3, -half, 6, half
  elseif dir == "down" then ox, oy, bw, bh = -3, 0, 6, half
  elseif dir == "left" then ox, oy, bw, bh = -half, -3, half, 6
  else ox, oy, bw, bh = 0, -3, half, 6 end
  love.graphics.rectangle("fill", x + ox, y + oy, bw, bh)
end

function love.draw()
  local ts = state.tile_size
  -- 地图
  for row = 1, 20 do
    for col = 1, 20 do
      local t = Game.get_tile(state, col, row)
      local px, py = (col - 1) * ts, (row - 1) * ts
      if t == 1 then
        love.graphics.setColor(0.75, 0.35, 0.2)
        love.graphics.rectangle("fill", px, py, ts, ts)
        love.graphics.setColor(0.55, 0.22, 0.12)
        love.graphics.rectangle("line", px, py, ts, ts)
      elseif t == 2 then
        love.graphics.setColor(0.6, 0.62, 0.66)
        love.graphics.rectangle("fill", px, py, ts, ts)
        love.graphics.setColor(0.35, 0.37, 0.4)
        love.graphics.rectangle("line", px, py, ts, ts)
      elseif t == 3 then
        love.graphics.setColor(0.9, 0.8, 0.2)
        love.graphics.rectangle("fill", px, py, ts, ts)
        love.graphics.setColor(0.2, 0.2, 0.2)
        love.graphics.rectangle("line", px, py, ts, ts)
      else
        love.graphics.setColor(0.1, 0.1, 0.12)
        love.graphics.rectangle("fill", px, py, ts, ts)
      end
    end
  end
  -- 子弹
  love.graphics.setColor(1, 1, 0.8)
  for _, b in ipairs(state.bullets) do
    love.graphics.rectangle("fill", b.x - 2, b.y - 2, 4, 4)
  end
  -- 敌人
  for _, e in ipairs(state.enemies) do
    draw_tank(e.x, e.y, e.dir, {0.8, 0.2, 0.2}, {0.4, 0.1, 0.1})
  end
  -- 玩家
  local p = state.player
  draw_tank(p.x, p.y, p.dir, {0.2, 0.6, 0.9}, {0.1, 0.3, 0.5})
  -- HUD
  love.graphics.setColor(1, 1, 1)
  love.graphics.print(string.format("Score: %d   Lives: %d", state.score, p.hp), 8, 8)
  if state.game_over then
    love.graphics.setColor(1, 0.2, 0.2)
    love.graphics.print("GAME OVER  (press R to restart)", 220, 300)
  end
end
