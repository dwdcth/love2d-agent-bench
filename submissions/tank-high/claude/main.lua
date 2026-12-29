-- main.lua
-- 只负责 LÖVE 回调、输入与绘制，纯几何色块渲染。

local Game = require("game")

local state

local WINDOW = 640
local TILE = 32
local TANK = 28

local font_hud, font_big

function love.load()
  font_hud = love.graphics.newFont(16)
  font_big = love.graphics.newFont(48)
  state = Game.new()
end

-- 按 R 重开
function love.keypressed(key)
  if key == "r" then
    Game.reset(state)
  elseif key == "escape" then
    love.event.quit()
  end
end

function love.update(dt)
  local kd = love.keyboard.isDown
  local input = {
    up    = kd("w") or kd("up"),
    down  = kd("s") or kd("down"),
    left  = kd("a") or kd("left"),
    right = kd("d") or kd("right"),
    fire  = kd("space"),
  }
  Game.update(state, dt, input)
end

--------------------------------------------------------------------------
-- 绘制辅助
--------------------------------------------------------------------------

local function draw_tank(t, cr, cg, cb)
  -- 车体
  love.graphics.setColor(cr, cg, cb)
  love.graphics.rectangle("fill", t.x - TANK / 2, t.y - TANK / 2, TANK, TANK)
  -- 炮塔
  love.graphics.setColor(cr * 0.55, cg * 0.55, cb * 0.55)
  love.graphics.rectangle("fill", t.x - 8, t.y - 8, 16, 16)
  -- 炮管（指示朝向）
  love.graphics.setColor(0.08, 0.08, 0.08)
  local d = t.dir
  if d == "up" then
    love.graphics.rectangle("fill", t.x - 3, t.y - 26, 6, 20)
  elseif d == "down" then
    love.graphics.rectangle("fill", t.x - 3, t.y + 6, 6, 20)
  elseif d == "left" then
    love.graphics.rectangle("fill", t.x - 26, t.y - 3, 20, 6)
  else
    love.graphics.rectangle("fill", t.x + 6, t.y - 3, 20, 6)
  end
end

local function draw_tiles()
  for row = 1, Game.GRID do
    for col = 1, Game.GRID do
      local t = Game.get_tile(state, col, row)
      local px, py = (col - 1) * TILE, (row - 1) * TILE
      if t == 1 then
        -- 砖墙：砖红底 + 深色砖缝
        love.graphics.setColor(0.70, 0.28, 0.16)
        love.graphics.rectangle("fill", px, py, TILE, TILE)
        love.graphics.setColor(0.42, 0.14, 0.08)
        love.graphics.rectangle("fill", px, py + 10, TILE, 2)
        love.graphics.rectangle("fill", px, py + 21, TILE, 2)
        love.graphics.rectangle("fill", px + 15, py, 2, 10)
        love.graphics.rectangle("fill", px + 7, py + 12, 2, 9)
        love.graphics.rectangle("fill", px + 23, py + 12, 2, 9)
      elseif t == 2 then
        -- 钢墙：灰底 + 高光内芯
        love.graphics.setColor(0.58, 0.62, 0.68)
        love.graphics.rectangle("fill", px, py, TILE, TILE)
        love.graphics.setColor(0.80, 0.84, 0.90)
        love.graphics.rectangle("fill", px + 6, py + 6, TILE - 12, TILE - 12)
        love.graphics.setColor(0.38, 0.41, 0.47)
        love.graphics.rectangle("fill", px + 6, py + 6, TILE - 12, 4)
      end
    end
  end
end

local function draw_base()
  local b = state.base
  if b.alive then
    love.graphics.setColor(0.35, 0.28, 0.10)
    love.graphics.rectangle("fill", b.x - 14, b.y - 14, 28, 28)
    love.graphics.setColor(0.93, 0.80, 0.25)
    love.graphics.rectangle("fill", b.x - 9, b.y - 9, 18, 18)
    love.graphics.setColor(0.35, 0.28, 0.10)
    love.graphics.rectangle("fill", b.x - 4, b.y - 4, 8, 8)
  else
    -- 废墟
    love.graphics.setColor(0.25, 0.22, 0.20)
    love.graphics.rectangle("fill", b.x - 14, b.y - 14, 28, 28)
    love.graphics.setColor(0.12, 0.11, 0.10)
    love.graphics.rectangle("fill", b.x - 10, b.y - 2, 20, 10)
    love.graphics.rectangle("fill", b.x - 4, b.y - 10, 8, 6)
  end
end

local function draw_hud()
  love.graphics.setColor(0, 0, 0, 0.55)
  love.graphics.rectangle("fill", 0, 0, WINDOW, 28)
  love.graphics.setFont(font_hud)
  love.graphics.setColor(1, 1, 1)
  love.graphics.print(string.format("SCORE %d", state.score), 8, 5)
  love.graphics.print(string.format("ENEMIES %d", #state.enemies), 130, 5)
  love.graphics.print("HP", 260, 5)
  for i = 1, state.player.hp do
    love.graphics.setColor(0.2, 0.85, 0.3)
    love.graphics.rectangle("fill", 292 + (i - 1) * 16, 7, 12, 12)
  end
  love.graphics.setColor(0.7, 0.7, 0.7)
  love.graphics.print("WASD/ARROWS MOVE  SPACE FIRE  R RESTART", 360, 5)
end

local function draw_overlay()
  if not (state.game_over or state.victory) then
    return
  end
  love.graphics.setColor(0, 0, 0, 0.65)
  love.graphics.rectangle("fill", 0, 200, WINDOW, 240)
  love.graphics.setFont(font_big)
  if state.game_over then
    love.graphics.setColor(1, 0.25, 0.2)
    love.graphics.print("GAME OVER", 190, 260)
  else
    love.graphics.setColor(0.3, 1, 0.4)
    love.graphics.print("STAGE CLEAR", 145, 260)
  end
  love.graphics.setFont(font_hud)
  love.graphics.setColor(1, 1, 1)
  love.graphics.print("PRESS R TO RESTART", 248, 340)
end

--------------------------------------------------------------------------
-- 主绘制
--------------------------------------------------------------------------

function love.draw()
  -- 背景
  love.graphics.setColor(0.07, 0.07, 0.09)
  love.graphics.rectangle("fill", 0, 0, WINDOW, WINDOW)

  draw_tiles()
  draw_base()

  for _, e in ipairs(state.enemies) do
    draw_tank(e, 0.85, 0.35, 0.30)
  end
  draw_tank(state.player, 0.20, 0.80, 0.30)

  -- 子弹
  love.graphics.setColor(1, 0.95, 0.75)
  for _, b in ipairs(state.bullets) do
    love.graphics.rectangle("fill", b.x - 3, b.y - 3, 6, 6)
  end

  draw_hud()
  draw_overlay()
end
