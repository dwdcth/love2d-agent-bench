-- conf.lua —— 窗口配置（20 格 * 32px = 640x640）
function love.conf(t)
    t.identity = "battle-city-love"
    t.version = "11.5"
    t.window.title = "坦克大战 Battle City"
    t.window.width = 640
    t.window.height = 640
    t.window.resizable = false
    t.window.vsync = 1
    t.console = false
end
