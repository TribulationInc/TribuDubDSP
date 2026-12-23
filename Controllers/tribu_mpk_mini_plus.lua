-- TRIBU Control v0.2 - Akai MPK mini Plus, stock firmware.
-- MAGDA loads a single file in a Lua 5.4 sandbox. Hardware, mapping and
-- host access stay separate here so no external Lua modules are needed.

local config = {
    input_port = "MPK mini Plus",
    -- On unpatched MAGDA, set true only after assigning input_port as the
    -- script's DAW Input. The extension checks exclusive routing itself.
    stock_input_assigned = false,
    -- MPK K8 measured 0x01/+1, 0x02/+2 and 0x7f/-1 in Relative mode.
    relative_encoding = "twos-complement",
    -- Set false before using MIDI programs with another encoder mapping.
    relative_programs_ready = true,
    max_ticks_per_message = 8,
    volume_db_per_tick = 0.75,
    send_ticks = 120,
    macro_ticks = 100,
    -- Measured MPK transport, primary port. The five CCs are reserved.
    transport = {
        { type = "cc", channel = 1, number = 115, value = 127, action = "rewind" },
        { type = "cc", channel = 1, number = 116, value = 127, action = "forward" },
        { type = "cc", channel = 1, number = 117, value = 127, action = "stop" },
        { type = "cc", channel = 1, number = 118, value = 127, action = "play" },
        { type = "cc", channel = 1, number = 119, value = 127, action = "record_toggle" },
    },
}

-- BEGIN Akai surface mapping
-- Generated from Controllers/Akai/surface.json.
local surface = {
    key_channel = 1,
    pad_channel = 10,
    mute_first_note = 36,
    select_first_note = 44,
    drum_first_note = 60,
    ghost_first_note = 68,
    ghost_velocity = 0.55,
    cc1_index = 8,
    echo_bus = "TRIBU Echo",
    reverb_bus = "TRIBU Reverb",
    knobs = {
        [16] = {"volume", 1},
        [17] = {"volume", 2},
        [18] = {"volume", 3},
        [19] = {"volume", 4},
        [20] = {"volume", 5},
        [21] = {"volume", 6},
        [22] = {"volume", 7},
        [23] = {"volume", 8},
        [24] = {"echo", 1},
        [25] = {"echo", 2},
        [26] = {"echo", 3},
        [27] = {"echo", 4},
        [28] = {"echo", 5},
        [29] = {"echo", 6},
        [30] = {"echo", 7},
        [31] = {"echo", 8},
        [70] = {"drum_volume", 1},
        [71] = {"drum_volume", 2},
        [72] = {"drum_volume", 3},
        [73] = {"drum_volume", 4},
        [74] = {"drum_volume", 5},
        [75] = {"drum_volume", 6},
        [76] = {"drum_volume", 7},
        [77] = {"drum_volume", 8},
        [78] = {"instrument_macro", 1},
        [79] = {"instrument_macro", 2},
        [80] = {"instrument_macro", 3},
        [81] = {"instrument_macro", 4},
        [82] = {"instrument_macro", 5},
        [83] = {"instrument_macro", 6},
        [84] = {"instrument_macro", 7},
        [85] = {"macro", 6},
        [86] = {"macro", 7},
        [87] = {"macro", 8},
        [88] = {"instrument_macro", 8},
        [89] = {"rack_macro", 1},
        [90] = {"rack_macro", 2},
        [91] = {"rack_macro", 3},
        [92] = {"rack_macro", 4},
        [93] = {"rack_macro", 5},
        [94] = {"rack_macro", 6},
        [95] = {"rack_macro", 7},
        [96] = {"rack_macro", 8},
        [102] = {"reverb", 1},
        [103] = {"reverb", 2},
        [104] = {"reverb", 3},
        [105] = {"reverb", 4},
        [106] = {"reverb", 5},
        [107] = {"reverb", 6},
        [108] = {"reverb", 7},
        [109] = {"reverb", 8},
        [110] = {"macro", 1},
        [111] = {"macro", 2},
        [112] = {"macro", 3},
        [113] = {"macro", 4},
        [114] = {"macro", 5},
    },
}
-- END Akai surface mapping

-- Decode only the configured port/channel and the configured control ranges.
-- Program Change is deliberately inert. The incoming CC chooses the bank.
local mmc_actions = {
    [1] = "stop", [2] = "play", [3] = "play", [4] = "forward",
    [5] = "rewind", [6] = "record_on", [7] = "record_off", [9] = "stop",
}

local function relative_delta(value)
    if not config.relative_programs_ready then return end
    local encoding = config.relative_encoding
    local delta
    if encoding == "twos-complement" then
        delta = value < 64 and value or value - 128
    elseif encoding == "binary-offset" then
        delta = value - 64
    elseif encoding == "sign-magnitude" then
        delta = value < 64 and value or 64 - value
    end
    if delta and delta ~= 0 and math.abs(delta) <= config.max_ticks_per_message then
        return delta
    end
end

local function decode(event)
    if event.port ~= config.input_port then return end
    local kind, channel, number, value = event.type, event.channel, event.number, event.value
    if kind == "sysex" then
        local bytes = event.bytes
        if bytes and #bytes == 4 and bytes[1] == 0x7f and bytes[3] == 0x06 then
            return mmc_actions[bytes[4]]
        end
        return
    end
    if kind == "program_change" then return end
    for _, binding in ipairs(config.transport) do
        if kind == binding.type and channel == binding.channel and
            number == binding.number and value == binding.value then
            return binding.action
        end
    end
    if channel == surface.pad_channel then
        if kind ~= "note_on" and kind ~= "note_off" then return end
        local down = kind == "note_on" and value > 0
        local slot = number - surface.drum_first_note + 1
        if slot >= 1 and slot <= 8 then return down and "drum_down" or "drum_up", number, value end
        slot = number - surface.ghost_first_note + 1
        if slot >= 1 and slot <= 8 then return down and "drum_down" or "drum_up", number, value end
        if not down then return end
        slot = number - surface.mute_first_note + 1
        if slot >= 1 and slot <= 8 then return "mute", slot end
        slot = number - surface.select_first_note + 1
        if slot >= 1 and slot <= 8 then return "select", slot end
        return
    end
    if channel ~= surface.key_channel then return end
    if kind == "note_on" or kind == "note_off" then
        return (kind == "note_off" or value == 0) and "key_up" or "key_down", number, value
    end
    if kind == "pitch_bend" then return "bend", value end
    if kind ~= "cc" then return end
    if number == 64 then return "sustain", value end
    if number == 1 then return "modulation", value end
    if number == 120 or number == 123 then return "panic" end
    local binding = surface.knobs[number]
    local delta = binding and relative_delta(value)
    if delta then return binding[1], binding[2], delta end
end

local warned = {}
local function warn_once(key, message)
    if warned[key] then return end
    warned[key] = true
    magda.log.warn("TRIBU: " .. message)
end

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function mixer_bank()
    local bank = {}
    for _, track in ipairs(magda.tracks.list()) do
        if (track.type == "audio" or track.type == "group") and
            (track.parent_id or -1) < 0 then
            bank[#bank + 1] = track
            if #bank == 8 then break end
        end
    end
    return bank
end

local function bank_track(slot)
    return mixer_bank()[slot]
end

local function drum_grid()
    if not magda.tracks.drum_pads then
        warn_once("drum_grid", "Finger drumming requires the TRIBU v0.2 MAGDA extension.")
        return
    end
    local selected = magda.selection.track()
    local pads = selected and magda.tracks.drum_pads(selected) or {}
    if #pads == 0 then
        for _, track in ipairs(mixer_bank()) do
            if track.id ~= selected then
                pads = magda.tracks.drum_pads(track.id)
                if #pads > 0 then
                    selected = track.id
                    break
                end
            end
        end
    end
    if #pads == 0 then return end
    table.sort(pads, function(left, right) return left.note < right.note end)
    return selected, pads
end

local function selected_instrument()
    local id = magda.selection.track()
    if not id then return end
    if magda.tracks.has_instrument then
        if magda.tracks.has_instrument(id) then return id end
        return
    end
    -- On stock MAGDA, audition can be routed to a selected audio track.
    local track = magda.tracks.get(id)
    if track and track.type == "audio" then return id end
end

-- The only state cached here describes physical gestures and voice ownership.
-- Track, send, selection and macro values are always read from MAGDA.
local keys = {}
local latched = {}
local sustained_tracks = {}
local expression_tracks = {}
local drum_keys = {}
local cc1_gesture = {}
local pedal, bend, modulation = 0, 0, 0
local key_channel = surface.key_channel

local function native_cc(track, number, value)
    if magda.midi.inject_cc then
        return magda.midi.inject_cc(track, key_channel, number, value)
    end
end

local function set_pedal(track, value)
    if magda.midi.inject_cc and sustained_tracks[track] ~= value then
        if native_cc(track, 64, value) and value >= 64 then
            sustained_tracks[track] = value
        else
            sustained_tracks[track] = nil
        end
    end
end

local function note_off(track, note, velocity)
    magda.midi.inject_note_off(track, key_channel, note, velocity)
end

local function active_tracks()
    local tracks = {}
    local selected = selected_instrument()
    if selected then tracks[selected] = true end
    for _, owner in pairs(keys) do tracks[owner] = true end
    for _, owner in pairs(latched) do tracks[owner] = true end
    for owner in pairs(sustained_tracks) do tracks[owner] = true end
    return tracks
end

local function sync_expression(track)
    if not expression_tracks[track] then
        if magda.midi.inject_pitch_bend then
            magda.midi.inject_pitch_bend(track, key_channel, bend)
        end
        native_cc(track, 1, modulation)
        expression_tracks[track] = true
    end
end

local function update_expression(kind, value)
    if kind == "bend" then bend = value else modulation = value end
    local active = active_tracks()
    for track in pairs(active) do
        if not expression_tracks[track] then
            sync_expression(track)
        elseif kind == "bend" and magda.midi.inject_pitch_bend then
            magda.midi.inject_pitch_bend(track, key_channel, value)
        elseif kind == "modulation" then
            native_cc(track, 1, value)
        end
    end
    -- Resynchronize inactive instruments when they next receive a key.
    for track in pairs(expression_tracks) do
        if not active[track] then expression_tracks[track] = nil end
    end
end

local function clear_notes()
    for track in pairs(sustained_tracks) do set_pedal(track, 0) end
    for note, track in pairs(keys) do note_off(track, note, 0) end
    for note, track in pairs(latched) do note_off(track, note, 0) end
    for _, held in pairs(drum_keys) do
        magda.midi.inject_note_off(held.track, surface.pad_channel, held.note, 0)
    end
    for track in pairs(expression_tracks) do
        if magda.midi.inject_pitch_bend then
            magda.midi.inject_pitch_bend(track, key_channel, 0)
        end
        native_cc(track, 1, 0)
    end
    keys, latched, sustained_tracks, expression_tracks = {}, {}, {}, {}
    drum_keys, cc1_gesture = {}, {}
    pedal, bend, modulation = 0, 0, 0
end

local actions = {}
local function owns_input()
    if magda.midi.input_is_exclusive then
        return magda.midi.input_is_exclusive(config.input_port)
    end
    return config.stock_input_assigned
end

function actions.key_down(note, velocity)
    local track = selected_instrument()
    if not track then return end
    if keys[note] then return end
    if latched[note] then
        note_off(latched[note], note, 0)
        latched[note] = nil
    end
    sync_expression(track)
    if pedal >= 64 then set_pedal(track, pedal) end
    if magda.midi.inject_note_on(track, key_channel, note, velocity) then
        keys[note] = track
    end
end

function actions.key_up(note, velocity)
    local track = keys[note]
    if not track then return end
    keys[note] = nil
    -- FAUST releases its gate directly on note-off. Hold releases in Lua as
    -- well as forwarding CC64 so sustain works for FAUST and native plug-ins.
    if pedal >= 64 then
        latched[note] = track
    else
        note_off(track, note, velocity)
    end
end

function actions.sustain(value)
    pedal = value
    for track in pairs(active_tracks()) do set_pedal(track, value) end
    if value < 64 then
        for note, track in pairs(latched) do note_off(track, note, 0) end
        latched = {}
    end
end

function actions.bend(value) update_expression("bend", value) end
function actions.panic() clear_notes() end

function actions.mute(slot)
    local track = bank_track(slot)
    if track then magda.tracks.set_muted(track.id, not track.muted) end
end

function actions.select(slot)
    local track = bank_track(slot)
    if not track then return end
    magda.selection.select_track(track.id)
    if magda.focused.focus_instrument then magda.focused.focus_instrument(track.id) end
    cc1_gesture = {}
end

local function relative_volume(track, delta)
    -- MAGDA passes linear gain. Preserve the host fader's +6 dB headroom.
    local floor_db, ceiling_db = -60, 6
    local db = track.volume > 0 and 20 * math.log(track.volume, 10) or floor_db
    local next_db = clamp(db + delta * config.volume_db_per_tick, floor_db, ceiling_db)
    magda.tracks.set_volume(track.id, next_db <= floor_db and 0 or 10 ^ (next_db / 20))
end

function actions.volume(slot, delta)
    local track = bank_track(slot)
    if track then relative_volume(track, delta) end
end

function actions.drum_volume(slot, delta)
    local _, pads = drum_grid()
    local pad = pads and pads[slot]
    local channel = pad and pad.channel_id and magda.tracks.get(pad.channel_id)
    if channel then relative_volume(channel, delta) end
end

function actions.drum_down(physical_note, velocity)
    if drum_keys[physical_note] then return end
    local track, pads = drum_grid()
    if not track then return end
    local slot = physical_note - surface.drum_first_note + 1
    if slot < 1 or slot > 8 then
        slot = physical_note - surface.ghost_first_note + 1
        velocity = math.max(1, math.floor(velocity * surface.ghost_velocity + 0.5))
    end
    local pad = pads[slot]
    if not pad then return end
    for _, held in pairs(drum_keys) do
        if held.track == track and held.note == pad.note then
            magda.midi.inject_note_off(track, surface.pad_channel, pad.note, 0)
            break
        end
    end
    if magda.midi.inject_note_on(track, surface.pad_channel, pad.note, velocity) then
        drum_keys[physical_note] = {track = track, note = pad.note}
    end
end

function actions.drum_up(physical_note, velocity)
    local released = drum_keys[physical_note]
    if not released then return end
    drum_keys[physical_note] = nil
    for _, held in pairs(drum_keys) do
        if held.track == released.track and held.note == released.note then return end
    end
    magda.midi.inject_note_off(released.track, surface.pad_channel, released.note, velocity)
end

local function change_send(slot, delta, bus)
    if not magda.sends then
        warn_once("sends", "Send controls require the MAGDA Lua extension.")
        return
    end
    local track = bank_track(slot)
    if not track then return end
    local level = magda.sends.get_level(track.id, bus)
    if level then
        magda.sends.set_level(track.id, bus, clamp(level + delta / config.send_ticks, 0, 1))
    else
        warn_once(bus .. track.name, "Missing enabled send: " .. track.name .. " -> " .. bus)
    end
end

function actions.echo(slot, delta) change_send(slot, delta, surface.echo_bus) end
function actions.reverb(slot, delta) change_send(slot, delta, surface.reverb_bus) end

local function change_macro(slot, delta, select_focus)
    local focused = magda.focused
    if not (focused.track and focused.focus_instrument) then
        warn_once("focus", "Safe device selection requires the MAGDA Lua extension.")
        return
    end
    local selected = magda.selection.track()
    if not selected then return end
    if select_focus then
        if not select_focus(selected) then return end
    elseif focused.track() ~= selected and not focused.focus_instrument(selected) then
        return
    end
    if focused.track() ~= selected then return end
    local index = slot - 1
    focused.set_macro(index, clamp(focused.macro_value(index) + delta / config.macro_ticks, 0, 1))
end

function actions.macro(slot, delta) change_macro(slot, delta) end

function actions.instrument_macro(slot, delta)
    if magda.focused.focus_instrument then
        change_macro(slot, delta, magda.focused.focus_instrument)
    end
end

function actions.rack_macro(slot, delta)
    if magda.focused.focus_rack then
        change_macro(slot, delta, magda.focused.focus_rack)
    else
        warn_once("rack_focus", "Direct rack focus requires the TRIBU v0.2 MAGDA extension.")
    end
end

function actions.modulation(value)
    local focused = magda.focused
    local track_id = magda.selection.track()
    local index = surface.cc1_index
    local name = ""
    if track_id and focused.track and focused.track() == track_id and focused.macro_name then
        name = focused.macro_name(index)
    end
    if not name:match("^CC1 ") then
        cc1_gesture = {}
        update_expression("modulation", value)
        return
    end

    local track = name == "CC1 Volume" and magda.tracks.get(track_id)
    local current = track and clamp(track.volume, 0, 1) or focused.macro_value(index)
    local position = value / 127
    local owner = focused.name()
    if cc1_gesture.track ~= track_id or cc1_gesture.owner ~= owner or cc1_gesture.name ~= name then
        cc1_gesture = {track = track_id, owner = owner, name = name}
    end
    if cc1_gesture.written and math.abs(current - cc1_gesture.written) > 0.02 then
        cc1_gesture.picked_up = false
        cc1_gesture.previous = nil
        cc1_gesture.written = nil
    end
    local previous = cc1_gesture.previous or position
    cc1_gesture.previous = position
    if not cc1_gesture.picked_up and math.abs(position - current) > 0.02 and
        (previous - current) * (position - current) > 0 then
        return
    end
    cc1_gesture.picked_up = true
    cc1_gesture.written = position
    if track then
        magda.tracks.set_volume(track_id, position)
    else
        focused.set_macro(index, position)
    end
end

function actions.play() magda.transport.play() end
function actions.stop() magda.transport.stop() end
function actions.forward() magda.transport.seek_bars(1) end
function actions.rewind() magda.transport.seek_bars(-1) end
function actions.record_on() magda.transport.set_recording(true) end
function actions.record_off() magda.transport.set_recording(false) end
function actions.record_toggle()
    magda.transport.set_recording(not magda.transport.is_recording())
end

function on_load()
    if not config.relative_programs_ready then
        warn_once("programs", "Encoder writes are disabled pending TRIBU hardware programming.")
    end
    if not magda.midi.inject_pitch_bend or not magda.midi.inject_cc then
        warn_once("expression", "Stock Lua mode: bend and CC1 injection unavailable.")
    end
    if not owns_input() then
        warn_once("input", "Assign the script's DAW Input before enabling keyboard injection.")
    end
end

local performance_actions = {
    key_down = true, key_up = true, sustain = true, bend = true, modulation = true, panic = true,
    drum_down = true, drum_up = true,
}

function on_midi(event)
    local action, first, second = decode(event)
    if action and performance_actions[action] and not owns_input() then return end
    if action then actions[action](first, second) end
end

function on_unload()
    clear_notes()
end
