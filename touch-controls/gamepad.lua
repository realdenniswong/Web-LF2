local style = require("touch-controls/style")
local screen = require("base/game/constants").screen

local outline, ink, white, accent = 0x6c8bb5, 0x141f30, 0xecf5ff, 0x6cc1ff
local action_row_bottom = 90
local actions = {
    c = {label = "Attack", fill = 0x74333e, border = 0xf48591, from = {188, 92, 44}, layout = {278, action_row_bottom, 48}},
    b = {label = "Jump", fill = 0x184c4f, border = 0x67ded2, from = {180, 186, 32}, layout = {174, action_row_bottom, 42}},
    f = {label = "Defense", fill = 0x294474, border = 0x93bbff, from = {282, 150, 32}, layout = {70, action_row_bottom, 45}},
}
local directions = {{"u", 0, -1, "▲"}, {"r", 1, 0, "▶"}, {"d", 0, 1, "▼"}, {"l", -1, 0, "◀"}}
local default_screen = {left = 0, top = 0, right = screen.width, bottom = screen.height}

local mask = "mods/touch-controls/control-mask.png"
-- Same shelf layout as generate-mask.py. A transparent pixel separates each mask from its neighbors.
local regions = {}
local atlas_x, atlas_y, row_height = 0, 0, 0
for radius = 1, 128 do
    local size = 2 * radius + 2
    if atlas_x + size > 1536 then
        atlas_x, atlas_y = 0, atlas_y + row_height
    end
    regions[radius] = {atlas_x, atlas_y, size, size}
    atlas_x, row_height = atlas_x + size, size
end

local function disc(context, x, y, radius, color)
    x, y, radius = math.floor(x + 0.5), math.floor(y + 0.5), math.floor(radius)
    if radius < 1 then return end
    local region = regions[radius]
    if region then
        context.sprite(mask, region, x - radius - 1, y - radius - 1, false, false, false, color)
        return
    end

    -- Unusually large, manually configured controls can exceed the mask atlas.
    local red, green, blue = math.floor(color / 65536), math.floor(color / 256) % 256, color % 256
    local step = math.ceil(radius / 48)
    for top = -radius, radius - 1, step do
        local bottom = math.min(top + step, radius)
        local middle = (top + bottom) / 2
        local half = math.floor(math.sqrt(radius * radius - middle * middle))
        context.fill(x - half, y + top, half * 2, math.min(bottom + 2, radius) - top, red, green, blue)
    end
end

local function plate(context, x, y, radius, border, fill)
    disc(context, x, y, radius, border)
    disc(context, x, y, radius - 2, fill)
end

local function label(context, text, x, y, size, color)
    context.text(text, x, y - math.floor(size * 0.6), "center", size, color, nil, nil, true)
end

local function draw_stick(state, context)
    local radius = state.stick.fixed and math.floor(state.stick.radius * 0.82) or state.stick.radius
    local x, y = state.base_x, state.base_y
    local engaged = state.finger ~= nil
    plate(context, x, y, radius, engaged and accent or outline, ink)
    if not state.stick.fixed then
        plate(context, state.knob_x, state.knob_y, state.stick.knob,
            engaged and accent or outline, 0x2c4d6c)
        return
    end
    local offset = math.floor(radius * 0.61)
    local size = math.max(8, math.min(34, math.floor(radius * 0.26)))
    disc(context, x, y, math.max(3, radius * 0.075), outline)
    for _, direction in ipairs(directions) do
        local dx, dy = direction[2], direction[3]
        local ax, ay = x + dx * offset, y + dy * offset
        local held = state.held[direction[1]]
        if held then disc(context, ax, ay, size * 0.9, 0x255680) end
        label(context, direction[4], ax, ay, size, held and accent or white)
    end
end

local function draw_button(context, button, held)
    local action = actions[button.action]
    plate(context, button.x, button.y, button.radius, action.border, held and action.border or action.fill)
    local size = math.max(8, math.min(22, math.floor(button.radius * 2 / (#button.label * 0.58 + 0.7))))
    label(context, button.label, button.x, button.y, size, held and ink or 0xffffff)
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
        plate(context, fast.x, fast.y, fast.radius, outline, (state.fast_held or state.fast_on) and 0x207065 or ink)
        label(context, "»", fast.x, fast.y, math.max(8, math.min(42, math.floor(fast.radius * 1.4))), white)
    end
end

local function keep_actions(state)
    local buttons = {}
    for _, button in ipairs(state.buttons) do
        local action = actions[button.action]
        if action then
            button.label = action.label
            buttons[#buttons + 1] = button
        end
    end
    state.buttons = buttons
end

return function(gamepad)
    local create, update, draw_classic = gamepad.create, gamepad.update, gamepad.draw
    local has_mask = pcall(engine.read_resource, mask)

    function gamepad.create(layout, digipad)
        -- Move and enlarge the stock action buttons while keeping manually configured positions and sizes.
        for key, action in pairs(actions) do
            local button = layout[key]
            local from, to = action.from, action.layout
            if button.right == from[1] and button.bottom == from[2] and button.radius == from[3] then
                layout[key] = {right = to[1], bottom = to[2], radius = to[3]}
            end
        end
        local state = create(layout, digipad)
        keep_actions(state)
        return state
    end

    function gamepad.update(state, input, mode)
        local old, next_screen = state.screen, input.screen or default_screen
        if old.left ~= next_screen.left or old.top ~= next_screen.top
           or old.right ~= next_screen.right or old.bottom ~= next_screen.bottom then
            -- The engine rebuilds its button list on resize. Filter it before processing live touches.
            update(state, {screen = next_screen, touch_active = false}, mode)
            keep_actions(state)
        end
        return update(state, input, mode)
    end

    function gamepad.draw(state, context)
        if not state.visible then return end
        if not has_mask or style.current() == "classic" then return draw_classic(state, context) end
        context.overlay(true)
        if state.mode ~= "full" then draw_shortcuts(state, context) end
        if state.mode ~= "pause" then
            draw_stick(state, context)
            for _, button in ipairs(state.buttons) do
                draw_button(context, button, state.held[button.action])
            end
        end
        context.overlay(false)
    end

    return gamepad
end
