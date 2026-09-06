-- Alt+h / Video menu: optional SDR expansion for the current video only.
-- Keep target-* automatic: Wayland supplies the display's HDR capabilities.
local mp = require 'mp'
local saved
local overrides = {['inverse-tone-mapping'] = true, ['tone-mapping'] = 'spline'}
local sdr_transfers = {
    ['bt.1886'] = true, srgb = true,
    ['gamma1.8'] = true, ['gamma2.0'] = true, ['gamma2.2'] = true,
    ['gamma2.4'] = true, ['gamma2.6'] = true, ['gamma2.8'] = true,
}

local function eligible()
    if mp.get_property('current-vo') ~= 'gpu-next' then
        return false, 'gpu-next video output required'
    end
    local source = mp.get_property('video-out-params/gamma')
    if not sdr_transfers[source] then
        return false, 'requires SDR video (native HDR is left unchanged)'
    end
    local target = mp.get_property('video-target-params/gamma')
    if target ~= 'pq' and target ~= 'hlg' then
        return false, 'requires an active HDR output'
    end
    return true
end

local function restore(message)
    if not saved then return end
    local previous = saved
    saved = nil
    for name, value in pairs(previous) do
        -- Preserve any setting deliberately changed while the toggle was on.
        if mp.get_property_native(name) == overrides[name] then
            mp.set_property_native(name, value)
        end
    end
    if message then mp.osd_message(message, 3) end
end

local function toggle()
    if saved then
        restore('SDR-to-HDR: OFF')
        return
    end
    local ok, reason = eligible()
    if not ok then
        mp.osd_message('SDR-to-HDR: ' .. reason, 3)
        return
    end
    saved = {}
    for name in pairs(overrides) do
        saved[name] = mp.get_property_native(name)
    end
    for name, value in pairs(overrides) do
        local success, err = mp.set_property_native(name, value)
        if not success then
            restore()
            mp.osd_message('SDR-to-HDR: could not apply ' .. name, 3)
            mp.msg.error(err or 'Failed to set ' .. name)
            return
        end
    end
    mp.osd_message('SDR-to-HDR: ON (this video)', 3)
end

local function check_output()
    if saved then
        local ok = eligible()
        if not ok then restore('SDR-to-HDR: OFF (source or output changed)') end
    end
end

mp.add_key_binding(nil, 'toggle', toggle)
mp.observe_property('video-out-params/gamma', 'string', check_output)
mp.observe_property('video-target-params/gamma', 'string', check_output)
mp.observe_property('current-vo', 'string', check_output)
mp.register_event('start-file', function() restore() end)
mp.register_event('end-file', function() restore() end)
mp.register_event('shutdown', function() restore() end)
