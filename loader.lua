-- GIBBER HUB 2 loader (Potassium). Keep using this one line forever:
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/7000000000000000a0-design/gibber-hub-2/main/loader.lua"))()
-- It runs the newest version on GitHub, and while you play it checks for a
-- newer one every few minutes and swaps it in (menu: Settings > Auto update).
local REPO="7000000000000000a0-design/gibber-hub-2"
local CHECK_EVERY=180 -- seconds
local genv=getgenv()
local HttpService=game:GetService("HttpService")

local function get(url)
    local ok,body=pcall(function() return game:HttpGet(url) end)
    if ok and type(body)=="string" then return body end
    return nil
end
-- Newest commit id on main. Loading by commit id avoids GitHub's ~5 minute
-- cache of the main branch, so an update shows up right away.
local function latestSha()
    local body=get("https://api.github.com/repos/"..REPO.."/commits/main")
    if not body then return nil end
    local ok,data=pcall(function() return HttpService:JSONDecode(body) end)
    if ok and type(data)=="table" and type(data.sha)=="string" and #data.sha==40 then return data.sha end
    return nil
end
local function run(sha)
    local src=get("https://raw.githubusercontent.com/"..REPO.."/"..(sha or "main").."/gibber_hub_2.lua")
    if not src or #src<2000 then warn("[GibberHub] download failed") return false end
    local fn,err=loadstring(src,"=gibber_hub_2")
    if not fn then warn("[GibberHub] update did not compile, keeping the current version:",err) return false end
    genv.__GibberHub2Sha=sha
    -- The hub stops the running copy itself before starting the new one.
    local ok,runErr=pcall(fn)
    if not ok then warn("[GibberHub] start failed:",runErr) return false end
    return true
end

local sha=latestSha()
run(sha)

-- Live updates: one checker per session, replaced when the loader runs again.
local token={}
genv.__GibberHub2Updater=token
task.spawn(function()
    while genv.__GibberHub2Updater==token do
        task.wait(CHECK_EVERY)
        if genv.__GibberHub2Updater~=token then break end
        local settings=genv.__GibberHub2Settings
        local enabled=not settings or settings.Values.AutoUpdate~=false
        if enabled then
            local newest=latestSha()
            if newest and newest~=genv.__GibberHub2Sha then
                print("[GibberHub] new version found ("..newest:sub(1,7).."), updating...")
                if run(newest) then print("[GibberHub] updated to "..newest:sub(1,7)) end
            end
        end
    end
end)
