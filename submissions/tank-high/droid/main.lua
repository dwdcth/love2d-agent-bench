--------------------------------------------------------------------------
-- main.lua — 只负责 LÖVE 回调、输入采集与纯色块绘制（逻辑全部在 game.lua）
--------------------------------------------------------------------------

local Game = require("game")

local state
local prev_restart = false

local function read_input()
  local k = love.keyboard.isDown
  return {
    up    = k("w") or k("up"),
    down  = k("s") or k("down"),
    left  = k("a") or k("left"),
    right = k("d") or k("right"),
    fire  = k("space"),
  }
end

function love.load()
  state = Game.new()
end

function love.update(dt)
  if dt > 1 / 30 then dt = 1 / 30 end -- 限制单步长，防止子弹穿墙
  local restart = love.keyboard.isDown("r")
  if restart and not prev_restart then
    Game.reset(state)
  end
  prev_restart = restart
  Game.update(state, dt, read_input())
end

-- 绘制辅助（全部使用几何色块）---------------------------------------------

local function draw_tank(x, y, dir, r, g, b)
  love.graphics.setColor(0.55 * r, 0.55 * g, 0.55 * b) -- 履带
  if dir == "up" or dir == "down" then
    love.graphics.rectangle("fill", x - 14, y - 14, 6, 28)
    love.graphics.rectangle("fill", x + 8, y - 14, 6, 28)
  else
    love.graphics.rectangle("fill", x - 14, y - 14, 28, 6)
    love.graphics.rectangle("fill", x - 14, y + 8, 28, 6)
  end
  love.graphics.setColor(r, g, b) -- 车体
  love.graphics.rectangle("fill", x - 9, y - 9, 18, 18)
  love.graphics.setColor(0.13, 0.13, 0.15) -- 炮管
  if dir == "up" then
    love.graphics.rectangle("fill", x - 2, y - 22, 4, 16)
  elseif dir == "down" then
    love.graphics.rectangle("fill", x - 2, y + 6, 4, 16)
  elseif dir == "left" then
    love.graphics.rectangle("fill", x - 22, y - 2, 16, 4)
  else
    love.graphics.rectangle("fill", x + 6, y - 2, 16, 4)
  end
end

local function draw_map(s)
  local ts = s.tile_size
  for row = 1, s.rows do
    for col = 1, s.cols do
      local t = s.grid[row][col]
      if t ~= 0 then
        local x, y = (col - 1) * ts, (row - 1) * ts
        if t == 1 then -- 砖墙
          love.graphics.setColor(0.72, 0.32, 0.18)
          love.graphics.rectangle("fill", x, y, ts, ts)
          love.graphics.setColor(0.45, 0.17, 0.10)
          love.graphics.rectangle("fill", x, y + 14, ts, 3)
          love.graphics.rectangle("fill", x, y + 30, ts, 2)
          love.graphics.rectangle("fill", x + 14, y, 3, 14)
          love.graphics.rectangle("fill", x + 6, y + 17, 3, 13)
          love.graphics.rectangle("fill", x + 22, y + 17, 3, 13)
        elseif t == 2 then -- 钢墙
          love.graphics.setColor(0.55, 0.60, 0.68)
          love.graphics.rectangle("fill", x, y, ts, ts)
          love.graphics.setColor(0.82, 0.86, 0.92)
          love.graphics.rectangle("fill", x + 4, y + 4, 16, 16)
          love.graphics.setColor(0.30, 0.33, 0.40)
          love.graphics.rectangle("fill", x + 22, y + 4, 6, 24)
          love.graphics.rectangle("fill", x + 4, y + 22, 24, 6)
        elseif t == 3 then -- 基地（旗帜）
          love.graphics.setColor(0.16, 0.16, 0.20)
          love.graphics.rectangle("fill", x, y, ts, ts)
          love.graphics.setColor(0.12, 0.12, 0.12)
          love.graphics.rectangle("fill", x + 5, y + 4, 3, 24)
          love.graphics.rectangle("fill", x + 2, y + 26, 28, 4)
          love.graphics.setColor(0.93, 0.79, 0.20)
          love.graphics.rectangle("fill", x + 8, y + 5, 20, 13)
          love.graphics.setColor(0.16, 0.16, 0.20)
          love.graphics.rectangle("fill", x + 11, y + 8, 5, 4)
        end
      end
    end
  end
  if not s.base.alive then -- 基地废墟（基地被毁后瓦片已清空）
    local bx, by = s.base.x - 16, s.base.y - 16
    love.graphics.setColor(0.14, 0.14, 0.17)
    love.graphics.rectangle("fill", bx, by, 32, 32)
    love.graphics.setColor(0.42, 0.16, 0.12)
    love.graphics.rectangle("fill", bx + 4, by + 16, 10, 11)
    love.graphics.rectangle("fill", bx + 17, by + 9, 10, 18)
    love.graphics.setColor(0.24, 0.10, 0.08)
    love.graphics.rectangle("fill", bx + 2, by + 24, 7, 6)
  end
end

function love.draw()
  local s = state
  local W = love.graphics.getWidth()
  local H = love.graphics.getHeight()

  love.graphics.setColor(0.10, 0.10, 0.13)
  love.graphics.rectangle("fill", 0, 0, W, H)

  love.graphics.setColor(0.17, 0.17, 0.21) -- 参考网格线
  for i = 0, s.cols do
    love.graphics.line(i * s.tile_size, 0, i * s.tile_size, H)
  end
  for i = 0, s.rows do
    love.graphics.line(0, i * s.tile_size, W, i * s.tile_size)
  end

  draw_map(s)

  for i = 1, #s.enemies do
    local e = s.enemies[i]
    draw_tank(e.x, e.y, e.dir, 0.82, 0.85, 0.90)
  end
  draw_tank(s.player.x, s.player.y, s.player.dir, 0.96, 0.83, 0.25)

  for i = 1, #s.bullets do
    local b = s.bullets[i]
    if b.owner == "player" then
      love.graphics.setColor(1, 1, 1)
    else
      love.graphics.setColor(1, 0.75, 0.35)
    end
    love.graphics.rectangle("fill", b.x - 2, b.y - 3, 4, 6)
  end

  love.graphics.setColor(1, 1, 1)
  love.graphics.print(("SCORE %d    LIVES %d    KILLS %d/%d"):format(
    s.score, math.max(s.player.hp, 0), s.kills, Game.KILLS_TO_WIN), 10, 8)
  love.graphics.setColor(0.65, 0.65, 0.70)
  love.graphics.print("WASD/Arrows: move   Space: fire   R: restart", 10, 26)

  if s.game_over then
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, H / 2 - 70, W, 140)
    love.graphics.setColor(1, 0.3, 0.3)
    love.graphics.print("GAME OVER", W / 2 - 108, H / 2 - 40, 0, 2, 2)
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Press R to restart", W / 2 - 78, H / 2 + 16)
  elseif s.victory then
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, H / 2 - 70, W, 140)
    love.graphics.setColor(0.4, 1, 0.5)
    love.graphics.print("YOU WIN!", W / 2 - 84, H / 2 - 40, 0, 2, 2)
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Press R to restart", W / 2 - 78, H / 2 + 16)
  end
end
