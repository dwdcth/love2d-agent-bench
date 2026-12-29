-- main.lua: LÖVE callbacks, input and drawing only
local Game = require("game")

local state

local function read_input()
  local kd = love.keyboard.isDown
  return {
    up = kd("w") or kd("up"),
    down = kd("s") or kd("down"),
    left = kd("a") or kd("left"),
    right = kd("d") or kd("right"),
    fire = kd("space"),
  }
end

function love.load()
  love.window.setTitle("tank-low")
  state = Game.new()
end

function love.update(dt)
  if love.keyboard.isDown("r") then
    Game.reset(state)
  end
  Game.update(state, dt, read_input())
end

local function draw_tank(x, y, dir, body, barrel)
  love.graphics.setColor(body)
  love.graphics.rectangle("fill", x - 14, y - 14, 28, 28)
  love.graphics.setColor(barrel)
  local w, h = 6, 16
  local bx, by = x - w / 2, y - h / 2
  if dir == "up" then
    love.graphics.rectangle("fill", bx, y - 14, w, 14)
  elseif dir == "down" then
    love.graphics.rectangle("fill", bx, y, w, 14)
  elseif dir == "left" then
    love.graphics.rectangle("fill", x - 14, y - w / 2, 14, w)
  else
    love.graphics.rectangle("fill", x, y - w / 2, 14, w)
  end
end

local TILE = 32

local function draw_map()
  for row = 1, 20 do
    for col = 1, 20 do
      local v = Game.get_tile(state, col, row)
      if v ~= 0 then
        local px, py = (col - 1) * TILE, (row - 1) * TILE
        if v == 1 then
          love.graphics.setColor(0.75, 0.35, 0.2)
          love.graphics.rectangle("fill", px, py, TILE, TILE)
          love.graphics.setColor(0.55, 0.22, 0.12)
          love.graphics.rectangle("fill", px, py, TILE / 2, TILE / 2)
          love.graphics.rectangle("fill", px + TILE / 2, py + TILE / 2, TILE / 2, TILE / 2)
        elseif v == 2 then
          love.graphics.setColor(0.6, 0.62, 0.66)
          love.graphics.rectangle("fill", px, py, TILE, TILE)
          love.graphics.setColor(0.8, 0.82, 0.86)
          love.graphics.rectangle("fill", px + 4, py + 4, TILE - 12, TILE - 12)
        else -- base
          love.graphics.setColor(0.2, 0.2, 0.25)
          love.graphics.rectangle("fill", px, py, TILE, TILE)
          love.graphics.setColor(0.9, 0.8, 0.2)
          love.graphics.rectangle("fill", px + 6, py + 6, TILE - 12, TILE - 12)
        end
      end
    end
  end
end

function love.draw()
  love.graphics.setColor(0.1, 0.12, 0.1)
  love.graphics.rectangle("fill", 0, 0, 640, 640)
  draw_map()
  -- bullets
  love.graphics.setColor(1, 1, 1)
  for _, b in ipairs(state.bullets) do
    love.graphics.rectangle("fill", b.x - 2, b.y - 2, 4, 4)
  end
  -- enemies
  for _, e in ipairs(state.enemies) do
    draw_tank(e.x, e.y, e.dir, { 0.85, 0.3, 0.25 }, { 0.95, 0.55, 0.4 })
  end
  -- player
  draw_tank(state.player.x, state.player.y, state.player.dir, { 0.3, 0.6, 0.95 }, { 0.6, 0.85, 1 })

  love.graphics.setColor(1, 1, 1)
  love.graphics.print(string.format("SCORE %d   LIVES %d", state.score, state.player.hp), 8, 640 - 4)
  if state.game_over then
    love.graphics.print("GAME OVER - press R", 260, 300)
  end
end
