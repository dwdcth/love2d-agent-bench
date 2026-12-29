-- main.lua -- LÖVE 回调、输入采集与纯色块绘制

local Game = require("game")

local state
local font_big, font_small

local DIR_VEC = {
  up    = { 0, -1 },
  down  = { 0,  1 },
  left  = { -1, 0 },
  right = { 1,  0 },
}

function love.load()
  font_big = love.graphics.newFont(36)
  font_small = love.graphics.newFont(14)
  state = Game.new()
end

function love.keypressed(key)
  if key == "r" then
    Game.reset(state)
  elseif key == "escape" then
    love.event.quit()
  end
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
  Game.update(state, dt, read_input())
end

------------ 绘制（纯几何色块） ------------

local function draw_brick(x, y, ts)
  love.graphics.setColor(0.72, 0.30, 0.16)
  love.graphics.rectangle("fill", x, y, ts, ts)
  love.graphics.setColor(0.42, 0.13, 0.07)
  for i = 1, 3 do
    love.graphics.rectangle("fill", x, y + i * ts / 4 - 1, ts, 2)
  end
  love.graphics.rectangle("fill", x + ts / 2 - 1, y, 2, ts / 4)
  love.graphics.rectangle("fill", x + ts / 4 - 1, y + ts / 4, 2, ts / 4)
  love.graphics.rectangle("fill", x + 3 * ts / 4 - 1, y + ts / 4, 2, ts / 4)
  love.graphics.rectangle("fill", x + ts / 2 - 1, y + ts / 2, 2, ts / 4)
  love.graphics.rectangle("fill", x + ts / 4 - 1, y + 3 * ts / 4, 2, ts / 4)
  love.graphics.rectangle("fill", x + 3 * ts / 4 - 1, y + 3 * ts / 4, 2, ts / 4)
end

local function draw_steel(x, y, ts)
  love.graphics.setColor(0.55, 0.58, 0.64)
  love.graphics.rectangle("fill", x, y, ts, ts)
  love.graphics.setColor(0.75, 0.78, 0.85)
  love.graphics.rectangle("fill", x + 3, y + 3, ts - 10, ts - 10)
  love.graphics.setColor(0.30, 0.32, 0.38)
  love.graphics.rectangle("fill", x + ts - 7, y + ts - 7, 5, 5)
end

local function draw_base(state)
  local ts = state.tile_size
  local x = state.base.x - ts / 2
  local y = state.base.y - ts / 2
  if state.base.alive then
    love.graphics.setColor(0.15, 0.15, 0.18)
    love.graphics.rectangle("fill", x, y, ts, ts)
    love.graphics.setColor(0.8, 0.8, 0.85) -- 旗杆
    love.graphics.rectangle("fill", x + 6, y + 4, 3, ts - 8)
    love.graphics.setColor(0.95, 0.8, 0.1) -- 旗面
    love.graphics.rectangle("fill", x + 9, y + 5, ts - 14, 10)
    love.graphics.setColor(0.9, 0.35, 0.15) -- 底座
    love.graphics.rectangle("fill", x + 4, y + ts - 9, ts - 8, 4)
  else
    love.graphics.setColor(0.16, 0.16, 0.16)
    love.graphics.rectangle("fill", x, y, ts, ts)
    love.graphics.setColor(0.35, 0.12, 0.08) -- 废墟
    love.graphics.rectangle("fill", x + 5, y + ts - 12, 10, 8)
    love.graphics.rectangle("fill", x + ts - 16, y + ts - 16, 11, 12)
    love.graphics.rectangle("fill", x + ts - 12, y + 6, 6, 8)
  end
end

local function draw_tank(t, r, g, b, blink)
  local s, half = 26, 13
  if blink then
    love.graphics.setColor(r, g, b, 0.45 + 0.4 * math.sin(love.timer.getTime() * 12))
  else
    love.graphics.setColor(r, g, b)
  end
  love.graphics.rectangle("fill", t.x - half, t.y - half, s, s)
  love.graphics.setColor(0.13, 0.13, 0.15) -- 履带
  if t.dir == "up" or t.dir == "down" then
    love.graphics.rectangle("fill", t.x - half, t.y - half, 5, s)
    love.graphics.rectangle("fill", t.x + half - 5, t.y - half, 5, s)
  else
    love.graphics.rectangle("fill", t.x - half, t.y - half, s, 5)
    love.graphics.rectangle("fill", t.x - half, t.y + half - 5, s, 5)
  end
  love.graphics.setColor(1, 1, 1, 0.25) -- 炮塔
  love.graphics.rectangle("fill", t.x - 6, t.y - 6, 12, 12)
  love.graphics.setColor(0.1, 0.1, 0.1) -- 炮管
  local d = DIR_VEC[t.dir]
  local w, len = 4, 18
  if d[1] == 0 then
    love.graphics.rectangle("fill", t.x - w / 2, t.y + (d[2] < 0 and -len or 0), w, len)
  else
    love.graphics.rectangle("fill", t.x + (d[1] < 0 and -len or 0), t.y - w / 2, len, w)
  end
end

function love.draw()
  local ts = state.tile_size
  local w = state.cols * ts
  local h = state.rows * ts

  love.graphics.setColor(0.06, 0.07, 0.08) -- 背景
  love.graphics.rectangle("fill", 0, 0, w, h)

  for row = 1, state.rows do
    for col = 1, state.cols do
      local v = Game.get_tile(state, col, row)
      local x, y = (col - 1) * ts, (row - 1) * ts
      if v == 1 then
        draw_brick(x, y, ts)
      elseif v == 2 then
        draw_steel(x, y, ts)
      end
    end
  end
  draw_base(state)

  love.graphics.setColor(1, 1, 0.85) -- 子弹
  for _, b in ipairs(state.bullets) do
    love.graphics.rectangle("fill", b.x - 3, b.y - 3, 6, 6)
  end

  for _, e in ipairs(state.enemies) do -- 敌坦
    draw_tank(e, 0.85, 0.25, 0.25, false)
  end
  if state.player.alive ~= false then -- 玩家（重生期闪烁）
    draw_tank(state.player, 0.95, 0.85, 0.2, state.player.invuln > 0)
  end

  love.graphics.setFont(font_small) -- HUD
  love.graphics.setColor(0, 0, 0, 0.55)
  love.graphics.rectangle("fill", 0, 0, 340, 24)
  love.graphics.setColor(1, 1, 1)
  love.graphics.print(string.format("Score %d    Lives %d    Enemies %d",
    state.score, state.player.hp, state.enemies_remaining), 8, 5)

  if state.game_over then
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, 0, w, h)
    love.graphics.setFont(font_big)
    if state.win then
      love.graphics.setColor(0.4, 1, 0.5)
      love.graphics.printf("STAGE CLEAR!", 0, 260, w, "center")
    else
      love.graphics.setColor(1, 0.35, 0.3)
      love.graphics.printf("GAME OVER", 0, 260, w, "center")
    end
    love.graphics.setFont(font_small)
    love.graphics.setColor(1, 1, 1)
    love.graphics.printf("Press R to restart", 0, 320, w, "center")
  end
end
