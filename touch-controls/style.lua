local style = {}
local selected

function style.current()
    if not selected then
        local settings = engine.read_settings()
        selected = type(settings) == "table" and settings.web_touch_style == "classic" and "classic" or "clean"
    end
    return selected
end

function style.toggle()
    selected = style.current() == "clean" and "classic" or "clean"
    local settings = engine.read_settings()
    if type(settings) ~= "table" then settings = {version = 1} end
    settings.web_touch_style = selected
    engine.write_settings(settings)
end

return style
