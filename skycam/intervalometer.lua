--[[
@title Skycam: Intervalometer
@param interval   Interval (sec)        10
@range interval   1  3600
@param num_shots  Total shots (0=inf)   0
@range num_shots  0  9999
@param delay_sec  Start delay (sec)     5
@range delay_sec  0  60
]]

local CLR_NONE   = 0
local CLR_WHITE  = 2
local CLR_GREEN  = 4
local CLR_YELLOW = 8

local W = get_gui_screen_width()
local H = get_gui_screen_height()
local MID_Y = math.floor(H / 2)

local function osd(l1, l2, l3, l4)
    draw_clear()
    if l1 then draw_string(10, MID_Y - 40, l1, CLR_WHITE,  CLR_NONE) end
    if l2 then draw_string(10, MID_Y - 20, l2, CLR_WHITE,  CLR_NONE) end
    if l3 then draw_string(10, MID_Y,      l3, CLR_YELLOW, CLR_NONE) end
    if l4 then draw_string(10, MID_Y + 20, l4, CLR_WHITE,  CLR_NONE) end
end

-- Enter record mode
if not get_mode() then
    set_record(1)
    sleep(2000)
    if not get_mode() then
        osd("Skycam ERROR", "Cannot enter record mode", nil, "Check camera settings")
        sleep(3000)
        draw_clear()
        return
    end
end

-- Start delay countdown
if delay_sec > 0 then
    for i = delay_sec, 1, -1 do
        osd("Skycam Intervalometer", "Starting in " .. i .. "s", nil, "Half-press to cancel")
        sleep(1000)
        if is_key("shoot_half") then
            draw_clear()
            return
        end
    end
end

local count = 0
draw_clear()

while true do
    local shot_start = get_tick_count()
    shoot()
    count = count + 1

    -- Check if we have hit the requested total
    if num_shots > 0 and count >= num_shots then
        draw_clear()
        draw_string(10, MID_Y - 10, "Skycam: Complete!", CLR_GREEN, CLR_NONE)
        draw_string(10, MID_Y + 10, "Shots taken: " .. count, CLR_WHITE, CLR_NONE)
        sleep(3000)
        draw_clear()
        break
    end

    -- Wait out the remainder of the interval, showing a countdown
    local elapsed = get_tick_count() - shot_start
    local wait_ms = math.max(0, (interval * 1000) - elapsed)
    local deadline = get_tick_count() + wait_ms

    while get_tick_count() < deadline do
        if is_key("shoot_half") then
            draw_clear()
            return
        end
        local secs_left = math.ceil((deadline - get_tick_count()) / 1000)
        local shot_label = (num_shots > 0)
            and (count .. " / " .. num_shots)
            or  tostring(count)
        osd(
            "Skycam Intervalometer",
            "Shot: " .. shot_label,
            "Next in: " .. secs_left .. "s",
            "Half-press to stop"
        )
        sleep(250)
    end
end
