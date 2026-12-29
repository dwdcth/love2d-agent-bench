-- main.lua: LÖVE callbacks, input and drawing only
local Game = require("game")

local state

function love.load()
    math.randomseed(os.time())
    state = Game.new()
end

local function anyFlapKey()
    return love.keyboard.isDown("space")
        or love.keyboard.isDown("w")
        or love.keyboard.isDown("up")
end

function love.keypressed(key)
    if key == "r" then
        Game.reset(state)
    end
end

function love.update(dt)
    local input = { flap = anyFlapKey() }
    Game.update(state, dt, input)
end

function love.draw()
    local W, H = state.width, state.height
    local b = state.bird

    -- background
    love.graphics.setColor(0.35, 0.65, 0.9)
    love.graphics.rectangle("fill", 0, 0, W, H)

    -- ground strip
    love.graphics.setColor(0.55, 0.75, 0.35)
    love.graphics.rectangle("fill", 0, H - 20, W, 20)

    -- pipes
    love.graphics.setColor(0.25, 0.7, 0.3)
    for i = 1, #state.pipes do
        local p = state.pipes[i]
        local half = p.gap_height / 2
        local top = p.gap_y - half
        local bottom = p.gap_y + half
        love.graphics.rectangle("fill", p.x, 0, p.width, top)
        love.graphics.rectangle("fill", p.x, bottom, p.width, H - bottom)
    end

    -- bird
    love.graphics.setColor(0.95, 0.8, 0.1)
    love.graphics.circle("fill", b.x, b.y, b.radius)

    -- score
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(tostring(state.score), 12, 12)

    if state.game_over then
        love.graphics.setColor(1, 1, 1)
        love.graphics.print("GAME OVER - press R", W / 2 - 70, H / 2)
    end
end
