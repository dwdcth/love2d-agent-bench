-- main.lua: LÖVE 回调、输入与绘制
local Game = require("game")

local state

local KEYMAP = {
  up    = { "w", "up" },
  down  = { "s", "down" },
  left  = { "a", "left" },
  right = { "d", "right" },
  bomb  = { "space" },
}

function love.load()
  love.window.setTitle("Bomberman")
  state = Game.new()
end

local function read_input()
  local input = {}
  for action, keys in pairs(KEYMAP) do
    for _, k in ipairs(keys) do
      if love.keyboard.isDown(k) then
        input[action] = true
        break
      end
    end
  end
  return input
end

function love.keypressed(key)
  if key == "r" then
    Game.reset(state)
  elseif key == "escape" then
    love.event.quit()
  end
end

function love.update(dt)
  Game.update(state, dt, read_input())
end

-- ---- 绘制（纯几何色块） ----
local function draw_map()
  for row = 1, state.rows do
    for col = 1, state.cols do
      local v = Game.get_tile(state, col, row)
      if v == 1 then
        love.graphics.setColor(0.25, 0.25, 0.3)
        love.graphics.rectangle("fill", (col-1)*state.tile_size, (row-1)*state.tile_size, state.tile_size, state.tile_size)
        love.graphics.setColor(0.15, 0.15, 0.18)
        love.graphics.rectangle("line", (col-1)*state.tile_size, (row-1)*state.tile_size, state.tile_size, state.tile_size)
      elseif v == 2 then
        love.graphics.setColor(0.55, 0.4, 0.25)
        love.graphics.rectangle("fill", (col-1)*state.tile_size, (row-1)*state.tile_size, state.tile_size, state.tile_size)
        love.graphics.setColor(0.4, 0.28, 0.15)
        love.graphics.rectangle("line", (col-1)*state.tile_size, (row-1)*state.tile_size, state.tile_size, state.tile_size)
      else
        love.graphics.setColor(0.1, 0.12, 0.1)
        love.graphics.rectangle("fill", (col-1)*state.tile_size, (row-1)*state.tile_size, state.tile_size, state.tile_size)
      end
    end
  end
end

local function draw_entities()
  local ts = state.tile_size
  -- 炸弹
  for _, b in ipairs(state.bombs) do
    local pulse = 0.5 + 0.5 * math.sin(b.timer * 12)
    love.graphics.setColor(0.1, 0.1, 0.1)
    love.graphics.circle("fill", b.x, b.y, ts * 0.35)
    love.graphics.setColor(0.9, 0.3 + 0.4 * pulse, 0.1)
    love.graphics.circle("fill", b.x, b.y - ts * 0.2, ts * 0.08)
  end
  -- 火焰
  for _, f in ipairs(state.explosions) do
    love.graphics.setColor(1, 0.55, 0.1, 0.85)
    love.graphics.rectangle("fill", (f.col-1)*ts + 4, (f.row-1)*ts + 4, ts - 8, ts - 8)
    love.graphics.setColor(1, 0.9, 0.4, 0.7)
    love.graphics.rectangle("fill", (f.col-1)*ts + 12, (f.row-1)*ts + 12, ts - 24, ts - 24)
  end
  -- 敌人
  for _, e in ipairs(state.enemies) do
    love.graphics.setColor(0.9, 0.2, 0.25)
    love.graphics.circle("fill", e.x, e.y, ts * 0.35)
    love.graphics.setColor(1, 1, 1)
    love.graphics.circle("fill", e.x - 5, e.y - 4, 3)
    love.graphics.circle("fill", e.x + 5, e.y - 4, 3)
    love.graphics.setColor(0, 0, 0)
    love.graphics.circle("fill", e.x - 5, e.y - 4, 1.5)
    love.graphics.circle("fill", e.x + 5, e.y - 4, 1.5)
  end
  -- 玩家
  local p = state.player
  local flash = (state.invuln and state.invuln > 0) and (math.floor(state.invuln * 10) % 2 == 0)
  if not flash then
    love.graphics.setColor(0.2, 0.6, 1)
    love.graphics.circle("fill", p.x, p.y, ts * 0.35)
    love.graphics.setColor(1, 1, 1)
    love.graphics.circle("fill", p.x - 5, p.y - 5, 3.5)
    love.graphics.circle("fill", p.x + 5, p.y - 5, 3.5)
    love.graphics.setColor(0, 0, 0)
    love.graphics.circle("fill", p.x - 5, p.y - 5, 1.7)
    love.graphics.circle("fill", p.x + 5, p.y - 5, 1.7)
  end
end

local function draw_hud()
  love.graphics.setColor(1, 1, 1)
  love.graphics.print(string.format("Score: %d", state.score), 10, 490)
  love.graphics.print(string.format("HP: %d", state.player.hp), 480, 490)
  if state.game_over then
    love.graphics.setColor(1, 0.2, 0.2)
    love.graphics.printf("GAME OVER  (press R to restart)", 0, 240, 600, "center")
  elseif #state.enemies == 0 then
    love.graphics.setColor(0.2, 1, 0.3)
    love.graphics.printf("YOU WIN!  (press R to restart)", 0, 240, 600, "center")
  end
end

function love.draw()
  draw_map()
  draw_entities()
  draw_hud()
end
