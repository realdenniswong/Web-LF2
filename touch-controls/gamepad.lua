local style = require("touch-controls/style")

local outline = {108, 139, 181}
local ink = {20, 31, 48}
local white = {236, 245, 255}
local accent = {108, 193, 255}
local colors = {
    c = {{116, 51, 62}, {244, 133, 145}},
    b = {{24, 76, 79}, {103, 222, 210}},
    f = {{41, 68, 116}, {147, 187, 255}},
}
local directions = {{"u", 0, -1}, {"r", 1, 0}, {"d", 0, 1}, {"l", -1, 0}}
local circles = {}

local function disc(context, x, y, radius, color)
    x, y, radius = math.floor(x + 0.5), math.floor(y + 0.5), math.floor(radius)
    if radius < 1 then return end
    local rows = circles[radius]
    if not rows then
        rows = {}
        local step = math.max(2, math.ceil(radius / 16))
        for top = -radius, radius - 1, step do
            local bottom = math.min(top + step, radius)
            local middle = (top + bottom) / 2
            local half = math.floor(math.sqrt(radius * radius - middle * middle))
            -- Overlap opaque strips to close gaps when SDL rounds fractional viewport coordinates.
            rows[#rows + 1] = {half, top, math.min(bottom + 2, radius) - top}
        end
        circles[radius] = rows
    end
    for _, row in ipairs(rows) do
        context.fill(x - row[1], y + row[2], row[1] * 2, row[3], color[1], color[2], color[3])
    end
end

local function plate(context, x, y, radius, border, fill)
    disc(context, x, y, radius, border)
    disc(context, x, y, radius - 2, fill)
end

local function arrow(context, x, y, dx, dy, size, color)
    for offset = 0, size - 1 do
        local span = offset * 2 + 1
        local reach = math.floor(size / 2) - offset
        if dx == 0 then
            context.fill(x - offset, y + dy * reach, span, 1, color[1], color[2], color[3])
        else
            context.fill(x + dx * reach, y - offset, 1, span, color[1], color[2], color[3])
        end
    end
end

local function draw_stick(state, context)
    local radius = state.stick.fixed and math.floor(state.stick.radius * 0.82) or state.stick.radius
    local x, y = state.base_x, state.base_y
    local engaged = state.finger ~= nil
    plate(context, x, y, radius, engaged and accent or outline, ink)
    if not state.stick.fixed then
        plate(context, state.knob_x, state.knob_y, state.stick.knob,
            engaged and accent or outline, {44, 77, 108})
        return
    end
    local offset = math.floor(radius * 0.61)
    local size = math.max(4, math.floor(radius * 0.13))
    disc(context, x, y, math.max(3, radius * 0.075), outline)
    for _, direction in ipairs(directions) do
        local dx, dy = direction[2], direction[3]
        local ax, ay = x + dx * offset, y + dy * offset
        local held = state.held[direction[1]]
        if held then disc(context, ax, ay, size * 1.8, {37, 86, 128}) end
        arrow(context, ax, ay, dx, dy, size, held and accent or white)
    end
end

local function draw_button(context, button, held, enabled)
    local color = colors[button.action]
    local border = enabled and (color and color[2] or outline) or {83, 105, 133}
    local fill = enabled and (color and color[1] or {37, 53, 78}) or ink
    plate(context, button.x, button.y, button.radius, border, held and border or fill)
    local size = math.max(10, math.min(23, math.floor(button.radius * (color and 0.62 or 0.57))))
    local text_color = held and 0x101c2d or (enabled and 0xffffff or 0xb4c5db)
    context.text(button.label, button.x, button.y - math.floor(size * 0.6), "center", size, text_color, nil, nil, true)
end

local function draw_shortcuts(state, context)
    local pause = state.pause
    if pause then
        plate(context, pause.x, pause.y, pause.radius, outline, state.pause_held and accent or ink)
        local width, height = math.max(2, math.floor(pause.radius * 0.2)), math.floor(pause.radius * 0.9)
        local y = pause.y - math.floor(height / 2)
        context.fill(pause.x - width - 2, y, width, height, 236, 245, 255)
        context.fill(pause.x + 2, y, width, height, 236, 245, 255)
    end
    local fast = state.fast
    if fast then
        plate(context, fast.x, fast.y, fast.radius, outline, (state.fast_held or state.fast_on) and {32, 112, 101} or ink)
        local size = math.max(3, math.floor(fast.radius * 0.35))
        arrow(context, fast.x - size + 1, fast.y, 1, 0, size, white)
        arrow(context, fast.x + size - 1, fast.y, 1, 0, size, white)
    end
end

return function(gamepad)
    local draw_classic = gamepad.draw

    function gamepad.draw(state, context)
        if not state.visible then return end
        if style.current() == "classic" then return draw_classic(state, context) end
        context.overlay(true)
        if state.mode ~= "full" then draw_shortcuts(state, context) end
        if state.mode ~= "pause" then
            draw_stick(state, context)
            for _, button in ipairs(state.buttons) do
                draw_button(context, button, state.held[button.action], not button.letters or state.available[button.action])
            end
        end
        context.overlay(false)
    end

    return gamepad
end
