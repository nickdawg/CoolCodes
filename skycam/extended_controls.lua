--[[
@title Skycam: Extended Controls
@param mode       Mode 1=LongExp 2=HighISO 3=Bracket 4=RAW  1
@range mode       1  4
@param tv_sec     Shutter seconds (mode 1)   30
@range tv_sec     1  64
@param iso_val    ISO value (mode 2)         3200
@range iso_val    80  6400
@param bracket_n  Bracket shots 3 or 5 (mode 3)  3
@range bracket_n  3  5
@param bracket_ev Bracket step EV x10 (10=1EV, 7=0.7EV)  10
@range bracket_ev 3  20
]]

local CLR_NONE   = 0
local CLR_WHITE  = 2
local CLR_RED    = 3
local CLR_GREEN  = 4
local CLR_YELLOW = 8

local W = get_gui_screen_width()
local H = get_gui_screen_height()
local MID_Y = math.floor(H / 2)

-- PROP_SAVE_RAW: property controlling RAW output on G10 (firmware 1.01b).
-- Update this constant if using a different firmware version (check CHDK wiki).
local PROP_SAVE_RAW = 364

-- Convert shutter seconds to APEX*96 Tv value.
-- Formula: tv96 = -96 * log2(t)
local function tv_to_apex96(t)
    return math.floor(-96 * math.log(t) / math.log(2))
end

-- Human-readable shutter string from APEX*96.
local function apex96_to_tv_str(tv96)
    local t = 2 ^ (-tv96 / 96)
    if t >= 1 then
        return string.format("%.0fs", t)
    else
        return "1/" .. math.floor(1 / t + 0.5)
    end
end

-- Confirm a message on-screen then pause for the user to read it.
local function confirm(msg, color)
    draw_clear()
    draw_string(10, MID_Y, msg, color or CLR_GREEN, CLR_NONE)
    sleep(2500)
    draw_clear()
end

-- Enter record mode
if not get_mode() then
    set_record(1)
    sleep(2000)
    if not get_mode() then
        confirm("ERROR: cannot enter record mode", CLR_RED)
        return
    end
end

-- ── MODE 1: Long Exposure ────────────────────────────────────────────────────
if mode == 1 then
    local tv96 = tv_to_apex96(tv_sec)
    draw_clear()
    draw_string(10, MID_Y - 20, "Skycam: Long Exposure",             CLR_WHITE,  CLR_NONE)
    draw_string(10, MID_Y,      "Shutter: " .. tv_sec .. "s",        CLR_YELLOW, CLR_NONE)
    draw_string(10, MID_Y + 20, "Requires M or Av mode on dial",     CLR_WHITE,  CLR_NONE)
    sleep(1500)

    -- set_tv96_direct bypasses the factory maximum shutter limit
    set_tv96_direct(tv96)
    sleep(300)
    shoot()
    confirm("Done. Shutter: " .. tv_sec .. "s (" .. apex96_to_tv_str(tv96) .. ")")

-- ── MODE 2: High ISO ─────────────────────────────────────────────────────────
elseif mode == 2 then
    if iso_val > 3200 then
        draw_clear()
        draw_string(10, MID_Y - 10, "WARNING: ISO " .. iso_val,  CLR_YELLOW, CLR_NONE)
        draw_string(10, MID_Y + 10, "Expect significant noise", CLR_WHITE,  CLR_NONE)
        sleep(2000)
    end
    -- set_iso_real bypasses the factory ISO ceiling
    set_iso_real(iso_val)
    sleep(300)
    shoot()
    confirm("Done. ISO " .. iso_val)

-- ── MODE 3: Exposure Bracketing ──────────────────────────────────────────────
elseif mode == 3 then
    local center_tv96 = get_tv96()
    if not center_tv96 then
        confirm("ERROR: could not read current Tv", CLR_RED)
        return
    end

    -- Convert bracket_ev (stored as integer*10 to avoid float params) to APEX*96 units.
    -- 1 EV = 96 APEX*96 units.  bracket_ev=10 -> 1 EV = 96 units.
    local step_apex96 = math.floor(bracket_ev * 96 / 10)

    local half = math.floor(bracket_n / 2)
    for i = -half, half do
        if is_key("menu") then break end

        local target_tv96 = center_tv96 + (i * step_apex96)
        local ev_label = string.format("%+.1f", i * bracket_ev / 10) .. "EV"

        draw_clear()
        draw_string(10, MID_Y - 10, "Skycam Bracketing",                      CLR_WHITE,  CLR_NONE)
        draw_string(10, MID_Y + 10, "Shot " .. (i + half + 1) .. "/" .. bracket_n
            .. "  " .. ev_label,                                               CLR_YELLOW, CLR_NONE)

        set_tv96_direct(target_tv96)
        sleep(300)
        shoot()
        sleep(300)
    end

    confirm("Bracketing complete  (" .. bracket_n .. " shots)")

-- ── MODE 4: RAW Toggle ───────────────────────────────────────────────────────
elseif mode == 4 then
    local current = get_prop(PROP_SAVE_RAW)
    local new_val, msg
    if current == 0 then
        new_val = 1
        msg = "RAW+JPEG enabled"
    else
        new_val = 0
        msg = "JPEG-only restored"
    end
    set_prop(PROP_SAVE_RAW, new_val)
    confirm(msg)

else
    confirm("Unknown mode: " .. tostring(mode), CLR_RED)
end
