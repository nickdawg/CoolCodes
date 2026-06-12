--[[
@title Skycam: Motion Detect
@param sensitivity  Sensitivity (1-10)  5
@range sensitivity  1  10
@param burst_shots  Shots on trigger    1
@range burst_shots  1  5
@param cooldown_sec Cooldown (sec)      3
@range cooldown_sec 0  30
]]

local CLR_NONE   = 0
local CLR_WHITE  = 2
local CLR_RED    = 3
local CLR_GREEN  = 4
local CLR_YELLOW = 8

local W = get_gui_screen_width()
local H = get_gui_screen_height()
local MID_Y = math.floor(H / 2)

-- Map sensitivity 1-10 inversely to pixel-change threshold (0-255).
-- Higher sensitivity means a smaller brightness difference triggers detection.
local threshold = math.floor(255 - (sensitivity - 1) * (255 - 20) / 9)

-- Percentage of cells that must change before a trigger fires.
-- More sensitive settings require fewer changed cells.
local cells_pct = math.floor(100 - (sensitivity - 1) * 90 / 9)

-- Enter record mode
if not get_mode() then
    set_record(1)
    sleep(2000)
    if not get_mode() then
        draw_string(10, MID_Y, "ERROR: cannot enter record mode", CLR_RED, CLR_NONE)
        sleep(3000)
        draw_clear()
        return
    end
end

local function show_waiting()
    draw_clear()
    draw_string(10, MID_Y - 30, "Skycam Motion Detect",              CLR_WHITE,  CLR_NONE)
    draw_string(10, MID_Y - 10, "Sensitivity: " .. sensitivity,      CLR_WHITE,  CLR_NONE)
    draw_string(10, MID_Y + 10, "Watching for motion...",            CLR_GREEN,  CLR_NONE)
    draw_string(10, MID_Y + 30, "Menu key to stop",                  CLR_WHITE,  CLR_NONE)
end

show_waiting()

local running = true
while running do
    if is_key("menu") then
        running = false
    else
        -- md_detect_motion(n_samples, pixel_threshold, cells_pct)
        -- n_samples: frames averaged before deciding (reduces false positives)
        -- pixel_threshold: per-pixel brightness change required (0-255)
        -- cells_pct: what fraction of sampled cells must change (0-100)
        -- Returns: true/non-zero if motion detected
        local motion = md_detect_motion(4, threshold, cells_pct)

        if motion and motion ~= 0 then
            draw_clear()
            draw_string(10, MID_Y - 10, "Skycam Motion Detect", CLR_WHITE, CLR_NONE)
            draw_string(10, MID_Y + 10, "MOTION DETECTED!",     CLR_RED,   CLR_NONE)

            for i = 1, burst_shots do
                shoot()
                if burst_shots > 1 then sleep(200) end
            end

            -- Cooldown: keep looping but refuse to trigger again until it expires
            if cooldown_sec > 0 then
                local deadline = get_tick_count() + (cooldown_sec * 1000)
                local cooling = true
                while cooling do
                    if is_key("menu") then
                        running = false
                        cooling = false
                    elseif get_tick_count() >= deadline then
                        cooling = false
                    else
                        local secs_left = math.ceil((deadline - get_tick_count()) / 1000)
                        draw_clear()
                        draw_string(10, MID_Y - 10, "Skycam Motion Detect",       CLR_WHITE,  CLR_NONE)
                        draw_string(10, MID_Y + 10, "Cooldown: " .. secs_left .. "s", CLR_YELLOW, CLR_NONE)
                        sleep(200)
                    end
                end
            end

            if running then show_waiting() end
        else
            sleep(100)
        end
    end
end

draw_clear()
