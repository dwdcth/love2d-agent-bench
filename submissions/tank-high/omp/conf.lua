-- conf.lua -- 窗口固定 640x640（20 格 * 32 像素）

function love.conf(t)
  t.window.title = "Battle City Lite"
  t.window.width = 640
  t.window.height = 640
  t.window.resizable = false
end
