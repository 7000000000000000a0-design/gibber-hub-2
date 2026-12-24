-- Auto spell: finishes the rune sequence of a spell ritual you start.
-- How the game works (UiHandler/Modules/Ritual):
--   * pressing a rune key (Z / X / C by default) while not casting starts a
--     cast; the server answers Remotes.Skills.Ritual "Begin" with the gap
--     per rune and, for most spells, the locked rune sequence;
--   * the runes you already typed are consumed, the rest show on the panel;
--   * each further rune key is sent to the server and checked against the
--     sequence; a wrong rune backfires.
-- This module reads the remaining runes from the game's own ritual state
-- (sequence + typed), or from the panel if that state can't be found, and
-- presses each one with your own bound rune key.
local genv=getgenv()
local old=genv.__GibberHub2Spells
if old and old.Stop then pcall(old.Stop,old) end

local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local VIM=game:GetService("VirtualInputManager")
local LocalPlayer=Players.LocalPlayer
local settings=genv.__GibberHub2Settings
local V=settings and settings.Values or {}

local controller={Running=true,Conns={},Casts=0,Runes=0}
genv.__GibberHub2Spells=controller
local function log(...) if V.Debug or V.AnnounceTracking then print("[GibberHub] spell:",...) end end

---------------------------------------------------------------- rune keys
local RUNE_ACTION={Z="RiteKey1",X="RiteKey2",C="RiteKey3"}
local DEFAULT={Z=Enum.KeyCode.Z,X=Enum.KeyCode.X,C=Enum.KeyCode.C}
local Controls
pcall(function() Controls=require(ReplicatedStorage.Libraries.Controls) end)
local function keyFor(rune)
    if Controls and Controls.keys then
        local ok,keys=pcall(Controls.keys,RUNE_ACTION[rune])
        if ok and type(keys)=="table" then
            for _,k in ipairs(keys) do
                if typeof(k)=="EnumItem" and k.EnumType==Enum.KeyCode then return k end
            end
        end
    end
    return DEFAULT[rune]
end
local function tap(key)
    VIM:SendKeyEvent(true,key,false,game)
    task.defer(function() VIM:SendKeyEvent(false,key,false,game) end)
end

---------------------------------------------------------------- game state
-- The Ritual UI object: a table holding .remote (the Ritual RemoteEvent),
-- .pending, and while casting .sequence / .typed / .gui.
local remote
pcall(function() remote=ReplicatedStorage:WaitForChild("Remotes",10):WaitForChild("Skills",10):WaitForChild("Ritual",10) end)
local state
local function isState(t) return type(t)=="table" and rawget(t,"remote")==remote and type(rawget(t,"pending"))=="table" end
-- Cheap: the game's Ritual handler keeps its state object as an upvalue of
-- its OnClientEvent connection.
local function fromConnections()
    if type(getconnections)~="function" or type(debug)~="table" or type(debug.getupvalues)~="function" then return nil end
    local ok,list=pcall(getconnections,remote.OnClientEvent)
    if not ok or type(list)~="table" then return nil end
    for _,c in ipairs(list) do
        local fn=c.Function
        if type(fn)=="function" then
            local ok2,ups=pcall(debug.getupvalues,fn)
            if ok2 and type(ups)=="table" then
                for _,u in pairs(ups) do if isState(u) then return u end end
            end
        end
    end
    return nil
end
-- Expensive full scan: at most once a minute, never on every cast.
local lastScan=-math.huge
local function fromGc()
    if type(getgc)~="function" or os.clock()-lastScan<60 then return nil end
    lastScan=os.clock()
    local ok,objs=pcall(getgc,true)
    if not ok then return nil end
    for _,t in ipairs(objs) do if isState(t) then return t end end
    return nil
end
local function findState()
    if state and isState(state) then return state end
    if not remote then return nil end
    state=fromConnections() or fromGc()
    return state
end
-- Remaining runes from the game's own state.
local function remainingFromState(s)
    local seq,typed=rawget(s,"sequence"),rawget(s,"typed")
    if type(seq)~="table" or type(typed)~="table" then return nil end
    local out={}
    for i=#typed+1,#seq do out[#out+1]=seq[i] end
    return out
end
-- Fallback: read the panel. Removed cells fade (Glyph transparency -> 1) and
-- are destroyed 0.24 s later; live cells are stacked at Y = (i-1)*34.
local function panel()
    local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
    return pg and pg:FindFirstChild("RitualGui")
end
local function remainingFromPanel(gui)
    local keys=gui:FindFirstChild("Keys",true)
    if not keys then return nil end
    local cells={}
    for _,c in ipairs(keys:GetChildren()) do
        local g=c:FindFirstChild("Glyph")
        local scale=c:FindFirstChildOfClass("UIScale")
        if g and g:IsA("TextLabel") and g.Text~="" and not (scale and scale.Scale>1.25) and c.Position.Y.Offset>=-1 then
            cells[#cells+1]={Y=c.Position.Y.Offset,Rune=g.Text:upper()}
        end
    end
    table.sort(cells,function(a,b) return a.Y<b.Y end)
    local out={}
    for _,c in ipairs(cells) do out[#out+1]=c.Rune end
    return out
end

---------------------------------------------------------------- casting
local function finish(token)
    controller.Token=token
    local first=(V.SpellStartMs or 0)/1000
    if first>0 then task.wait(first) end
    -- Instant: do exactly what the game's rune-key handler does (send the
    -- rune to the server, then advance the panel) for every remaining rune
    -- in the same frame. No key presses, no waiting between runes.
    local s=V.InstantSpell~=false and findState()
    local advance=s and s.advance
    if s and type(advance)=="function" and rawget(s,"sequence") then
        local rest=remainingFromState(s) or {}
        local gap=(V.SpellGapMs or 0)/1000
        for i,rune in ipairs(rest) do
            if not controller.Running or controller.Token~=token or not rawget(s,"sequence") then break end
            remote:FireServer(rune)
            s.typedAt=os.clock()
            local ok,err=pcall(advance,s,rune)
            if not ok then log("panel update failed:",err) end
            controller.Runes+=1
            if gap>0 and i<#rest then task.wait(gap) end
        end
        log(("sent %s instantly"):format(table.concat(rest," ")))
        return
    end
    local presses=0
    while controller.Running and controller.Token==token and V.AutoSpell do
        local s=findState()
        local rest
        if s then
            if not rawget(s,"sequence") then break end -- ritual closed
            rest=remainingFromState(s)
        else
            local gui=panel()
            if not gui then break end
            rest=remainingFromPanel(gui)
        end
        if not rest or #rest==0 then break end
        local rune=rest[1]
        local key=keyFor(rune)
        if not key then log("unknown rune",tostring(rune));break end
        local typedBefore=s and #rawget(s,"typed") or nil
        tap(key)
        presses+=1;controller.Runes+=1
        log(("pressed %s (%d left)"):format(rune,#rest-1))
        if presses>12 then break end
        -- Wait until the game took the rune, then leave the configured gap.
        local t0=os.clock()
        if s then
            while os.clock()-t0<0.5 and rawget(s,"sequence") and #(rawget(s,"typed") or {})==typedBefore do task.wait() end
        else
            task.wait(0.3) -- panel fallback: let the taken cell fade first
        end
        local gap=(V.SpellGapMs or 0)/1000
        if gap>0 then task.wait(gap) end
    end
end

if remote then
    controller.Conns[#controller.Conns+1]=remote.OnClientEvent:Connect(function(kind)
        if kind~="Begin" or not V.AutoSpell then return end
        controller.Casts+=1
        local token={}
        -- Let the game's own handler build the panel and consume the opener first.
        task.defer(function() task.spawn(finish,token) end)
    end)
    controller.Conns[#controller.Conns+1]=remote.OnClientEvent:Connect(function(kind)
        if kind~="Begin" and kind~="Chant" then controller.Token=nil end
    end)
else
    warn("[GibberHub] auto spell: Ritual remote not found")
end

function controller:Stop()
    if not self.Running then return end
    self.Running=false;self.Token=nil
    for _,c in ipairs(self.Conns) do c:Disconnect() end
    if genv.__GibberHub2Spells==self then genv.__GibberHub2Spells=nil end
end
-- Find the state in the background so loading never stalls a frame budget.
task.defer(function()
    print("[GibberHub] auto spell ready: runes",keyFor("Z").Name,keyFor("X").Name,keyFor("C").Name,
        (remote and fromConnections()) and "(reading game state)" or "(will look for game state on first cast)")
    state=state or (remote and fromConnections())
end)
return controller
