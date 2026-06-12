--[[
@title Skycam: Custom OSD
@param show_grid   Rule-of-thirds grid (0=off 1=on)  1
@range show_grid   0  1
@param show_zebra  Highlight warning (0=off 1=on)    1
@range show_zebra  0  1
@param refresh_ms  Refresh rate ms (100-2000)        500
@range refresh_ms  100  2000
]]

local CLR_NONE   = 0
local CLR_WHITE  = 2
local CLR_RED    = 3
local CLR_GREEN  = 4
local CLR_YELLOW = 8
local CLR_GRAY   = 9

local W = get_gui_screen_width()
local H = get_gui_screen_height()

-- ── Conversion helpers ────────────────────────────────────────────────────────

-- APEX*96 Tv -> human-readable shutter string
local function tv_str(tv96)
    if not tv96 then return "??" end
    local t = 2 ^ (-tv96 / 96)
    if t >= 1 then
        return string.format("%.0fs", t)
    else
        return "1/" .. string.format("%.0f", 1 / t)
    end
end

-- APEX*96 Av -> f-number string.  av96 = 192 * log2(f)  =>  f = 2^(av96/192)
local function av_str(av96)
    if not av96 then return "f/?" end
    local f = 2 ^ (av96 / 192)
    return string.format("f/%.1f", f)
end

-- APEX*96 Sv -> ISO.  ISO = 3.125 * 2^(sv96/96)
local function sv_to_iso(sv96)
    if not sv96 then return "?" end
    return string.format("%.0f", 3.125 * (2 ^ (sv96 / 96)))
end

-- ── Battery bar ───────────────────────────────────────────────────────────────

local function draw_battery(batt)
    local BAR_W = 36
    local BAR_H = 8
    local x, y = 5, 5
    local fill_w = math.floor(BAR_W * batt / 100)
    local color = CLR_GREEN
    if batt <= 20 then color = CLR_RED
    elseif batt <= 50 then color = CLR_YELLOW
    end
    -- Outline
    draw_rect(x, y, x + BAR_W + 1, y + BAR_H + 1, CLR_WHITE)
    -- Fill
    if fill_w > 0 then
        draw_filled_rect(x + 1, y + 1, x + fill_w, y + BAR_H, color, color)
    end
    draw_string(x + BAR_W + 4, y, batt .. "%", color, CLR_NONE)
end

-- ── Rule-of-thirds grid ───────────────────────────────────────────────────────

local function draw_grid()
    local x1 = math.floor(W / 3)
    local x2 = math.floor(2 * W / 3)
    local y1 = math.floor(H / 3)
    local y2 = math.floor(2 * H / 3)
    draw_line(x1, 0, x1, H, CLR_GRAY)
    draw_line(x2, 0, x2, H, CLR_GRAY)
    draw_line(0, y1, W, y1, CLR_GRAY)
    draw_line(0, y2, W, y2, CLR_GRAY)
end

-- ── Zebra / highlight warning ─────────────────────────────────────────────────
-- Full per-pixel zebra requires viewport buffer access (CHDK build-dependent).
-- We check at runtime: if get_raw_pixel is available, sample a coarse grid;
-- otherwise fall back to a text warning based on metered EV.

local HAS_RAW_PIXEL = pcall(function() get_raw_pixel(0, 0) end)
local ZEBRA_THRESHOLD = 250  -- luma value (0-255) considered clipped

local function draw_zebra()
    if HAS_RAW_PIXEL then
        -- Sample a coarse pixel grid; mark overexposed cells with a red square.
        for px = 20, W - 20, 24 do
            for py = 20, H - 30, 18 do
                local luma = get_raw_pixel(px, py)
                if luma and luma > ZEBRA_THRESHOLD then
                    draw_filled_rect(px - 5, py - 4, px + 5, py + 4, CLR_RED, CLR_RED)
                end
            end
        end
    else
        -- Fallback: brief text warning in top-right corner.
        -- Show only when aperture is wide open (likely a bright/overexposed scene).
        local av96 = get_av96()
        if av96 and av96 < 200 then
            draw_string(W - 95, 5, "CHECK EXPOSURE", CLR_RED, CLR_NONE)
        end
    end
end

-- ── Main OSD loop ─────────────────────────────────────────────────────────────

if not get_mode() then
    set_record(1)
    sleep(2000)
end

while true do
    if is_key("menu") then break end

    draw_clear()

    -- Top-left: battery bar
    local batt = get_batt_perc()
    if batt then draw_battery(batt) end

    -- Top-right: shots remaining on card
    local shots = get_jpg_count()
    if shots then
        draw_string(W - 60, 5, shots .. " shots", CLR_WHITE, CLR_NONE)
    end

    -- Bottom row: exposure triangle
    local tv96 = get_tv96()
    local av96 = get_av96()
    local sv96 = get_sv96()
    draw_string(5,          H - 16, tv_str(tv96),          CLR_WHITE, CLR_NONE)
    draw_string(W/2 - 20,   H - 16, av_str(av96),          CLR_WHITE, CLR_NONE)
    draw_string(W - 60,     H - 16, "ISO " .. sv_to_iso(sv96), CLR_WHITE, CLR_NONE)

    -- Optional overlays
    if show_grid  == 1 then draw_grid()  end
    if show_zebra == 1 then draw_zebra() end

    sleep(refresh_ms)
end

draw_clear()
