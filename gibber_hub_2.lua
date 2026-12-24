-- GIBBER HUB 2 v2.6 for universe 10517010270 (place 105979395375371). Potassium.
local HUB_VERSION="2.6"
if game.GameId~=10517010270 then warn("GIBBER HUB: wrong game") return end
if not game:IsLoaded() then game.Loaded:Wait() end
local hubGlobal=getgenv()
if hubGlobal.__GibberHub2Starting then return end
hubGlobal.__GibberHub2Starting=true
local modules={}
modules[ [=[settings.lua]=] ] = [===[-- Shared feature schema and validated settings. No game input or rendering.
local UNIVERSE=10517010270
local definitions={}
local function option(id,label,page,group,side,default,min,max,step,key)
    definitions[#definitions+1]={Id=id,Label=label,Page=page,Group=group,Side=side,
        Kind=type(default)=="boolean" and "Toggle" or "Slider",Default=default,
        Min=min,Max=max,Step=step,Key=key or "None"}
end
option("CombatEnabled","Auto parry","Combat","Parrying","Left",true,nil,nil,nil,"F3")
option("ParryPlayers","React to players","Combat","Parrying","Left",true)
option("ParryNPCs","React to NPCs / bosses","Combat","Parrying","Left",true)
option("FacingCheck","Only attackers facing me","Combat","Parrying","Left",true)
option("SquadCheck","Ignore my squad","Combat","Parrying","Left",true)
option("UseDefaultTimings","Parry unlearned M1s / criticals","Combat","Parrying","Left",true)
option("PingCompensation","Live ping compensation","Combat","Timing","Right",true)
option("ParryDistance","Melee range (studs)","Combat","Timing","Right",16,5,40,1)
option("ExtraLeadMs","Parry lead (ms)","Combat","Timing","Right",40,0,150,1)
option("HoldMs","Hold block after press (ms)","Combat","Timing","Right",450,60,800,10)
option("DodgeUnparryable","Dodge moves that can't be parried","Combat","Combat","Left",true)
option("RespondToTells","Answer attack tells (dodge / jump / block)","Combat","Tells","Left",true)
option("TellDelayMs","Tell response delay if unlearned (ms)","Combat","Tells","Left",300,0,1000,10)
option("AutoSpell","Auto spell (finish rune sequence)","Combat","Auto spell","Right",true,nil,nil,nil,"F6")
option("InstantSpell","Instant (send all runes at once)","Combat","Auto spell","Right",true)
option("SpellStartMs","Delay before first rune (ms)","Combat","Auto spell","Right",0,0,400,5)
option("SpellGapMs","Gap between runes (ms)","Combat","Auto spell","Right",0,0,400,5)
option("LearningEnabled","Learn timings when I'm hit / parry","Learning","Learning","Left",true)
option("ObserveOtherFights","Learn by watching other fights","Learning","Learning","Left",true)
option("AnnounceTracking","Print recognized attacks","Learning","Learning","Left",false)
option("Debug","Detailed timing diagnostics","Learning","Learning","Left",false)
option("PreloadTimings","Preload timings from animations","Learning","Learning","Left",true)
option("LearningDistance","Attacker to victim distance","Learning","Observation range","Right",22,8,60,1)
option("ObserverDistance","Watch fights within (studs)","Learning","Observation range","Right",90,25,400,5)
option("LearningMinSamples","Samples before a timing is used","Learning","Observation range","Right",3,2,10,1)
option("ESPEnabled","ESP","ESP","Visibility","Left",true,nil,nil,nil,"F2")
option("ShowPlayers","Players","ESP","Visibility","Left",true)
option("ShowNPCs","NPCs / mobs","ESP","Visibility","Left",true)
option("ThroughWalls","See ESP through walls","ESP","Visibility","Left",true)
option("ESPDistance","ESP distance","ESP","Visibility","Left",500,50,2000,25)
option("Names","Names","ESP","Bars and labels","Right",true)
option("HealthBar","Health bars","ESP","Bars and labels","Right",true)
option("PostureBar","Posture bars","ESP","Bars and labels","Right",true)
option("BloodBar","Blood bars","ESP","Bars and labels","Right",true)
option("SurgeMark","Surge marker","ESP","Bars and labels","Right",true)
option("OwnHud","My vitals panel","HUD","My vitals","Left",true,nil,nil,nil,"F4")
option("OwnHudValues","Show raw numbers","HUD","My vitals","Left",true)
option("ShowPulse","Show pulse","HUD","My vitals","Left",true)
option("ShowSurge","Show surge state","HUD","My vitals","Left",true)
option("AutoUpdate","Auto update while playing","Settings","Interface","Left",true)
option("MenuVisible","Menu visible","Settings","Interface","Left",true,nil,nil,nil,"F1")
definitions[#definitions].BindLabel="Show / hide menu key"
local inline={CombatEnabled=true,AutoSpell=true,ESPEnabled=true,OwnHud=true,MenuVisible=true}
for _,d in ipairs(definitions) do d.InlineBind=inline[d.Id]==true end

local function newStore(io)
    local store={Build="gibber-hub-2",Definitions=definitions,Values={},Keys={},Listeners={},
        File="gibber_hub_settings_"..UNIVERSE..".json",Dirty=false,SavePending=false,Managed=true}
    local byId={}
    for _,d in ipairs(definitions) do
        byId[d.Id]=d;store.Values[d.Id]=d.Default
        if d.Kind=="Toggle" then store.Keys[d.Id]=d.Key end
    end
    local function validKey(key)
        return type(key)=="string" and (key=="None" or (io.ValidKey and io.ValidKey(key)))
    end
    local function normalize(d,value)
        if d.Kind=="Toggle" then
            if type(value)=="boolean" then return value end
            return nil
        end
        if type(value)~="number" or value~=value or math.abs(value)==math.huge then return nil end
        value=math.clamp(value,d.Min,d.Max)
        return math.clamp(math.floor((value-d.Min)/d.Step+0.5)*d.Step+d.Min,d.Min,d.Max)
    end
    function store:Notify(id)
        for _,fn in pairs(self.Listeners) do
            local ok,err=pcall(fn,self.Values,self.Keys,id)
            if not ok and io.Warn then io.Warn("Hub settings callback: "..tostring(err)) end
        end
    end
    function store:Subscribe(id,fn)
        self.Listeners[id]=fn
        fn(self.Values,self.Keys,nil)
        return function() if self.Listeners[id]==fn then self.Listeners[id]=nil end end
    end
    function store:Save()
        local ok,err=pcall(function()
            assert(io.Write,"File saving unavailable")
            io.Write(self.File,io.Encode({version=1,universeId=UNIVERSE,values=self.Values,keys=self.Keys}))
        end)
        self.LastSaveError=not ok and tostring(err) or nil
        if ok then self.Dirty=false end
        return ok,err
    end
    function store:Changed(id)
        self.Dirty=true;self:Notify(id)
        if not self.SavePending and io.Defer then
            self.SavePending=true
            io.Defer(function() self.SavePending=false;if self.Dirty then self:Save() end end)
        end
    end
    function store:Set(id,value)
        local d=byId[id]
        if not d then return false,"Unknown setting" end
        value=normalize(d,value)
        if value==nil then return false,"Invalid value" end
        if self.Values[id]==value then return true end
        self.Values[id]=value;self:Changed(id)
        return true
    end
    function store:Bind(id,key)
        local d=byId[id]
        if not d or d.Kind~="Toggle" or not validKey(key) then return false,"Invalid keybind" end
        if id=="MenuVisible" and key=="None" then return false,"Keep a key assigned to the menu" end
        if id~="MenuVisible" and key~="None" and self.Keys.MenuVisible==key then
            return false,"This key opens the menu; change the menu key first"
        end
        if self.Keys[id]==key then return true end
        if key~="None" then
            for other,bound in pairs(self.Keys) do
                if other~=id and bound==key then self.Keys[other]="None" end
            end
        end
        self.Keys[id]=key;self:Changed("keys")
        return true
    end
    function store:Load()
        if not io.Read then return false,"File loading unavailable" end
        local ok,data=pcall(function() return io.Decode(io.Read(self.File)) end)
        if not ok or type(data)~="table" or data.version~=1 or data.universeId~=UNIVERSE then
            return false,"No valid saved settings"
        end
        local seen={}
        for _,d in ipairs(definitions) do
            local value=type(data.values)=="table" and normalize(d,data.values[d.Id])
            self.Values[d.Id]=value~=nil and value or d.Default
            if value==false then self.Values[d.Id]=false end
            if d.Kind=="Toggle" then
                local key=type(data.keys)=="table" and data.keys[d.Id]
                if not validKey(key) then key=d.Key end
                if key~="None" and seen[key] then key="None" end
                self.Keys[d.Id]=key;if key~="None" then seen[key]=true end
            end
        end
        if self.Keys.MenuVisible=="None" then
            self.Keys.MenuVisible="F1"
            for id,key in pairs(self.Keys) do if id~="MenuVisible" and key=="F1" then self.Keys[id]="None" end end
        end
        self.Dirty=false;self:Notify(nil)
        return true
    end
    function store:Reset()
        for _,d in ipairs(definitions) do self.Values[d.Id]=d.Default
            if d.Kind=="Toggle" then self.Keys[d.Id]=d.Key end end
        self:Changed(nil)
    end
    function store:HandleKey(key)
        for id,bound in pairs(self.Keys) do
            if bound~="None" and bound==key then self:Set(id,not self.Values[id]);return id end
        end
    end
    return store
end
return {New=newStore,Definitions=definitions,Universe=UNIVERSE}
]===]
modules[ [=[combat.lua]=] ] = [===[-- Auto parry for place 105979395375371 (universe 10517010270).
-- Presses the game's own Block key (default F) so the game's cooldown, parry
-- window and animations all apply normally. Timings come from attack
-- animations: learned per animation from real outcomes, saved to disk.
local genv=getgenv()
local old=genv.__GibberHub2Combat
if old and old.Stop then pcall(old.Stop,old) end

local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local HttpService=game:GetService("HttpService")
local Stats=game:GetService("Stats")
local VIM=game:GetService("VirtualInputManager")
local LocalPlayer=Players.LocalPlayer
local settings=genv.__GibberHub2Settings
local V=settings and settings.Values or {}

local controller={Running=true,Conns={},Watched={},Learned={},Pending={},Stats={Parries=0,Learned=0}}
genv.__GibberHub2Combat=controller
local LEARN_FILE="gibber_hub_learned_10517010270_v4.json" -- v3 samples were credited to the wrong swing
local OLD_LEARN_FILE="gibber_hub_learned_10517010270_v3.json"

local function conn(c) controller.Conns[#controller.Conns+1]=c;return c end
local function log(...) if V.Debug then print("[GibberHub]",...) end end

---------------------------------------------------------------- known attacks
-- Every attack animation the game lists (weapon M1s, criticals, lunges,
-- running attacks, mob and skill attacks), so they are tracked from the start.
local Known={}   -- [assetId] = {Name=, Kind="M1"|"Critical"|"Skill"|"Mob"}
local function idOf(s)
    if type(s)~="string" then return nil end
    return s:match("(%d+)%s*$")
end
-- Folders and names that are never attacks.
local SKIP={Movement=true,Reaction=true,General=true,Bases=true,Clash=true,Rushdown=true,
    Block=true,Parry=true,ParryWhiff=true,ParryLeft=true,ParryRight=true,BlockHit=true,BlockBreak=true,
    Unsheath=true,Sheath=true,GripVictim=true,Equip=true,Unequip=true}
-- Matched against the animation's own (last) name only, never its folder.
local NOT_ATTACK={"idle","walk","run","hop","jump","fall","land","climb","swim","sprint","dash","dodge",
    "eat","howl","roar","taunt","emote","sit","sleep","rest","spawn","death","die","dead","hurt","flinch",
    "stagger","stun","knock","ragdoll","victim","getup","recover","block","parry","guard","charge",
    "equip","sheath","loop","pose","look","turn","cast","channel","meditat","pray","heal"}
-- Strong attack words win over the non-attack list (RunningAttack, LungeSlash);
-- weak ones only count when nothing says otherwise (SpitCharge is a windup).
local STRONG={"attack","m1","critical","lunge","slash","swipe","slam","bite","strike","stab","thrust",
    "smash","punch","kick","cleave"}
local WEAK={"combo","light","swing","chop","heavy","spit","claw","pounce","grab","sweep","stomp","jab",
    "hook","uppercut","shot","shoot"}
local function kindOf(path)
    local last=(path:match("([^/]+)$") or path):lower()
    -- Mobs use Hit1/Hit2 for being hit; players' weapon Combat uses M1_1 etc.
    if last:match("^hit%d*$") then return nil end
    -- Being hit / grabbed, idling, or faking an attack is never parried.
    for _,w in ipairs({"victim","feint","idle","deflect","parry","block","guard","dodge","evade","roll","dash"}) do
        if last:find(w,1,true) then return nil end
    end
    local function as(w)
        if w=="critical" or w=="heavy" then return "Critical" end
        return path:lower():find("mob") and "Mob" or "M1"
    end
    for _,w in ipairs(STRONG) do if last:find(w,1,true) then return as(w) end end
    for _,w in ipairs(NOT_ATTACK) do if last:find(w,1,true) then return nil end end
    for _,w in ipairs(WEAK) do if last:find(w,1,true) then return as(w) end end
    return "Skill" -- unknown move: parried only once learned
end
local function scan(tbl,path,depth)
    if depth>6 then return end
    for k,v in pairs(tbl) do
        local key=tostring(k)
        if not SKIP[key] then
            local p=path.."/"..key
            if type(v)=="table" then scan(v,p,depth+1)
            else
                local id=idOf(v)
                local kind=id and kindOf(p)
                if kind and not Known[id] then Known[id]={Name=p:sub(2),Kind=kind,Mob=p:find("/Mobs/",1,true)~=nil} end
            end
        end
    end
end
pcall(function()
    local root=ReplicatedStorage:WaitForChild("Dictionaries",10):WaitForChild("Animations",10)
    for _,m in ipairs(root:GetDescendants()) do
        if m:IsA("ModuleScript") then
            local ok,data=pcall(require,m)
            if ok and type(data)=="table" then
                local path=m:GetFullName():gsub("^.-Animations%.?","")
                scan(data,"/"..path,0)
            end
        end
    end
end)

---------------------------------------------------------------- learned timings
-- A sample is the attacker's animation TimePosition at the moment the server
-- says the attack landed (hit, block or parry effect). TimePosition already
-- accounts for speed changes, and the animation and the effect reach this
-- client over the same path, so no ping correction is needed.
-- Moves with several impacts (TripleSlam...) keep one cluster per impact.
local MAX_SAMPLES=40
local function clusters(samples)
    local sorted=table.clone(samples);table.sort(sorted)
    local out,cur={},nil
    for _,x in ipairs(sorted) do
        if cur and x-cur[#cur]<=0.09 then cur[#cur+1]=x
        else cur={x};out[#out+1]=cur end
    end
    return out
end
local function robustCenter(c)
    -- median, then the mean of the points within 2.5 MAD (min 12 ms) of it
    local n=#c
    local med=n%2==1 and c[(n+1)/2] or (c[n/2]+c[n/2+1])/2
    local dev={}
    for i,x in ipairs(c) do dev[i]=math.abs(x-med) end
    table.sort(dev)
    local mad=n%2==1 and dev[(n+1)/2] or (dev[n/2]+dev[n/2+1])/2
    local cut=math.max(0.012,2.5*mad*1.4826)
    local sum,k=0,0
    for _,x in ipairs(c) do if math.abs(x-med)<=cut then sum+=x;k+=1 end end
    return sum/k,k,mad*1.4826
end
local function refresh(entry)
    local need=V.LearningMinSamples or 3
    local impacts={}
    for _,c in ipairs(clusters(entry.Samples)) do
        if #c>=need then
            local center,inliers,spread=robustCenter(c)
            if inliers>=need and spread<=0.05 then impacts[#impacts+1]=center end
        end
    end
    table.sort(impacts)
    entry.Impacts=#impacts>0 and impacts or nil
    entry.Impact=impacts[1]
end
function controller:SaveLearning()
    if type(writefile)~="function" then return end
    local out={}
    for id,e in pairs(self.Learned) do
        out[id]={Name=e.Name,Samples=e.Samples,Markers=e.Markers,MarkersFrom=e.MarkersFrom,Reach=e.Reach,
            Dodge=e.Dodge,InWindowHits=e.InWindowHits}
    end
    pcall(writefile,LEARN_FILE,HttpService:JSONEncode({version=4,attacks=out,markerOffsets=self.MarkerOffsets}))
end
controller.MarkerOffsets={}
pcall(function()
    if type(isfile)~="function" then return end
    local file,old=LEARN_FILE,false
    if not isfile(LEARN_FILE) then
        if not isfile(OLD_LEARN_FILE) then return end
        file,old=OLD_LEARN_FILE,true
    end
    do
        local data=HttpService:JSONDecode(readfile(file))
        if old then -- keep the Hit markers, throw away the polluted samples
            for _,e in pairs(data.attacks or {}) do if type(e)=="table" then e.Samples={} end end
        end
        if type(data.markerOffsets)=="table" then
            for _,x in ipairs(data.markerOffsets) do if type(x)=="number" and math.abs(x)<0.3 then table.insert(controller.MarkerOffsets,x) end end
        end
        for id,e in pairs(data.attacks or {}) do
            if type(e)=="table" then
                local entry={Name=e.Name,Samples={},MarkersFrom=e.MarkersFrom,
                    Dodge=e.Dodge==true or nil,InWindowHits=tonumber(e.InWindowHits)}
                for _,x in ipairs(type(e.Samples)=="table" and e.Samples or {}) do
                    if type(x)=="number" and x>0 and x<6 then table.insert(entry.Samples,x) end
                end
                if type(e.Reach)=="table" then
                    entry.Reach={}
                    for _,x in ipairs(e.Reach) do if type(x)=="number" and x>0 and x<60 then table.insert(entry.Reach,x) end end
                end
                if type(e.Markers)=="table" then
                    entry.Markers={}
                    for _,x in ipairs(e.Markers) do if type(x)=="number" and x>=0 and x<10 then table.insert(entry.Markers,x) end end
                end
                refresh(entry);controller.Learned[id]=entry
            end
        end
    end
end)
local dirty=false
local function addSample(id,name,seconds,source)
    if not V.LearningEnabled or seconds<0.12 or seconds>=6 then return end
    local e=controller.Learned[id] or {Name=name,Samples={}}
    controller.Learned[id]=e
    table.insert(e.Samples,seconds)
    while #e.Samples>MAX_SAMPLES do table.remove(e.Samples,1) end
    local had=e.Impact;refresh(e);dirty=true
    if V.Debug then print(("[GibberHub] sample %s %.3f s (%s)"):format(name or id,seconds,source or "?")) end
    if e.Impact and not had then
        controller.Stats.Learned+=1
        if V.AnnounceTracking then
            local parts={}
            for _,x in ipairs(e.Impacts) do parts[#parts+1]=("%.0f ms"):format(x*1000) end
            print(("[GibberHub] learned %s (%s): hits at %s"):format(name or "?",id,table.concat(parts,", ")))
        end
    end
end
-- "Hit" markers: the game marks the impact frame of its attack animations
-- with a marker / keyframe called Hit. Their times are exact, so one sighting
-- (or the animation's keyframe data) is enough.
local HIT_NAMES={Hit=true,hit=true,HIT=true}
local function setMarkers(id,name,times,from)
    table.sort(times)
    local merged={}
    for _,t in ipairs(times) do
        if #merged==0 or t-merged[#merged]>0.03 then merged[#merged+1]=t end
    end
    local e=controller.Learned[id] or {Name=name,Samples={}}
    controller.Learned[id]=e
    local old=e.Markers
    local changed=not old or #old~=#merged
    if not changed then for i=1,#merged do if math.abs(old[i]-merged[i])>0.01 then changed=true end end end
    -- Keyframe data is exact: a live sighting never replaces it.
    if e.MarkersFrom=="keyframes" and from~="keyframes" then return end
    if not changed and e.MarkersFrom then return end
    e.Markers=merged;e.MarkersFrom=from;dirty=true
    if V.AnnounceTracking and #merged>0 then
        local parts={}
        for _,x in ipairs(merged) do parts[#parts+1]=("%.0f ms"):format(x*1000) end
        print(("[GibberHub] %s %s: Hit at %s (%s)"):format(old and "updated" or "found",name or id,table.concat(parts,", "),from))
    end
end
controller.SetMarkers=setMarkers
task.spawn(function()
    while controller.Running do task.wait(15);if dirty then dirty=false;controller:SaveLearning() end end
end)

---------------------------------------------------------------- helpers
local function myChar() return LocalPlayer.Character end
-- Events are handled on the frame after they arrive, so on average they
-- arrived half a frame earlier than the frame we read TimePosition on.
local frameDt=1/60
conn(RunService.Heartbeat:Connect(function(dt) frameDt=frameDt*0.9+math.min(dt,0.1)*0.1 end))
local function rootOf(m) return m and (m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart) end
local pingValue,pingAt=0.1,-math.huge
local function ping()
    local now=os.clock()
    if now-pingAt<0.5 then return pingValue end
    pingAt=now
    local ok,v=pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()/1000 end)
    if ok and type(v)=="number" and v>0 and v<2 then pingValue=v;return v end
    ok,v=pcall(function() return LocalPlayer:GetNetworkPing() end)
    pingValue=(ok and type(v)=="number") and v*2 or 0.1
    return pingValue
end
local function sameSquad(plr)
    if not plr then return false end
    local a,b=LocalPlayer:GetAttribute("Party") or LocalPlayer:GetAttribute("Squad"),plr:GetAttribute("Party") or plr:GetAttribute("Squad")
    if a~=nil and a==b then return true end
    return LocalPlayer.Team~=nil and LocalPlayer.Team==plr.Team and #game:GetService("Teams"):GetTeams()>1
end
local function blockKey()
    local key=Enum.KeyCode.F
    pcall(function()
        -- The game's Controls library holds the player's current bindings.
        for _,k in ipairs(require(ReplicatedStorage.Libraries.Controls).keys("Block")) do
            if typeof(k)=="EnumItem" and k.EnumType==Enum.KeyCode then key=k;break end
        end
    end)
    return key
end
local BLOCK=blockKey()

local function canAct()
    local c=myChar();if not c then return false end
    local h=c:FindFirstChildOfClass("Humanoid")
    if not h or h.Health<=0 then return false end
    for _,a in ipairs({"Knocked","Ragdolled","Carried","Purgatory"}) do if c:GetAttribute(a) then return false end end
    return true
end

local lastPress=0
local holdUntil=0
local function pressBlock(reason,hold)
    local now=os.clock()
    -- Hits land up to ~120 ms off their usual time; letting go before the
    -- hit turns a parry into a clean hit. Hold at least 0.45 s (the parry
    -- window is 0.4 s; past it the hold is a normal block).
    hold=math.max(hold or 0,(V.HoldMs or 450)/1000,0.45)
    if now-lastPress<0.25 then
        -- Already pressed for an overlapping attack: just keep blocking longer.
        holdUntil=math.max(holdUntil,now+hold)
        return false
    end
    controller.PrevPress=lastPress
    lastPress=now
    holdUntil=now+hold
    controller.Stats.Parries+=1
    if V.AnnounceTracking then print("[GibberHub] parry:",reason) end
    task.spawn(function()
        VIM:SendKeyEvent(true,BLOCK,false,game)
        repeat task.wait(0.015) until os.clock()>=holdUntil or not controller.Running
        VIM:SendKeyEvent(false,BLOCK,false,game)
    end)
    return true
end
local function lastPressAt() return lastPress,holdUntil end
local function boundKey(action,fallback)
    local key=fallback
    pcall(function()
        for _,k in ipairs(require(ReplicatedStorage.Libraries.Controls).keys(action)) do
            if typeof(k)=="EnumItem" and k.EnumType==Enum.KeyCode then key=k;break end
        end
    end)
    return key
end
local TELL_KEYS={Dodge=boundKey("Dash",Enum.KeyCode.Q),Jump=boundKey("Jump",Enum.KeyCode.Space)}
local function tapKey(key)
    task.spawn(function()
        VIM:SendKeyEvent(true,key,false,game);task.wait(0.06);VIM:SendKeyEvent(false,key,false,game)
    end)
end

---------------------------------------------------------------- threat check
local function threatens(model,range)
    local me=rootOf(myChar());local r=rootOf(model)
    if not me or not r then return false end
    local off=me.Position-r.Position
    local flat=Vector3.new(off.X,0,off.Z)
    if flat.Magnitude>range then return false end
    if V.FacingCheck and flat.Magnitude>3 then
        local look=Vector3.new(r.CFrame.LookVector.X,0,r.CFrame.LookVector.Z)
        if look.Magnitude>0.01 and look.Unit:Dot(flat.Unit)<0.3 then return false end
    end
    return true
end
local function allowed(model)
    local plr=Players:GetPlayerFromCharacter(model)
    if plr then
        if not V.ParryPlayers then return false end
        if V.SquadCheck and sameSquad(plr) then return false end
    elseif not V.ParryNPCs then return false end
    return true
end

---------------------------------------------------------------- per-attack scheduling
-- Unlearned defaults as a fraction of the animation's length.
local DEFAULT_FRACTION={M1=0.42,Critical=0.55,Mob=0.45}
local function impactsFor(id,track)
    local e=controller.Learned[id]
    -- 1) measured from real hits, 2) the animation's Hit markers, 3) a guess
    if e and e.Impacts and V.UseLearnedTimings~=false then return e.Impacts,"learned" end
    if e and e.Markers and #e.Markers>0 then
        -- The server lands the hit a little after the Hit marker; learn by how much.
        local off=0.025
        local o=controller.MarkerOffsets
        if #o>=3 then
            local c=table.clone(o);table.sort(c);off=c[math.floor((#c+1)/2)]
        end
        local out={}
        for i,x in ipairs(e.Markers) do out[i]=x+off end
        return out,"marker"
    end
    local k=Known[id]
    if not V.UseDefaultTimings or not k then return nil end
    local f=DEFAULT_FRACTION[k.Kind];if not f then return nil end
    local len=track.Length
    if not len or len<=0 then len=0.8 end
    return {len*f},"default"
end

-- Attacks seen recently (for learning): {Model,Id,Name,Track,Start}
local recent={}
-- The server sets SwingStart / ActiveSkill / AttackKind and sends Swing
-- effects for a character that is really attacking. An animation counts as a
-- real attack if it is a known attack, or if one of those came within 0.35 s
-- of it starting.
local swingAt=setmetatable({},{__mode="k"})
local function swungNear(model,t)
    local s=swingAt[model]
    return s~=nil and math.abs(s-t)<=0.35
end
local function isAttack(entry)
    local k=Known[entry.Id]
    if k and k.Kind~="Skill" then return true end
    -- A mob's listed moves (Onigiri, MonkeyTwo, Cleaver...) don't send the
    -- server's swing signal; count them so they can be learned from hits.
    if k and k.Mob then return true end
    return swungNear(entry.Model,entry.Start)
end
local function facing(attacker,victim,minDot)
    local r1,r2=rootOf(attacker),rootOf(victim)
    if not r1 or not r2 then return false,math.huge end
    local off=r2.Position-r1.Position
    local flat=Vector3.new(off.X,0,off.Z)
    local dist=flat.Magnitude
    if dist<3 then return true,dist end
    local look=Vector3.new(r1.CFrame.LookVector.X,0,r1.CFrame.LookVector.Z)
    if look.Magnitude<0.01 then return true,dist end
    return look.Unit:Dot(flat.Unit)>=(minDot or 0.2),dist
end
-- Server said an attack landed on `victim` (optionally naming the attacker).
---------------------------------------------------------------- parry log
-- Every attack aimed at me is followed from its animation start to what
-- happened (parried / blocked / hit), with the timing numbers needed to see
-- why a parry was missed. Written to gibber_hub_parry_log.txt.
local PARRY_LOG="gibber_hub_parry_log.txt"
local logBuf={}
local attacksOnMe={}
local tally={PARRY=0,BLOCK=0,HIT=0,GUARDBREAK=0,WASTED=0}
local function ms(x) return x and tostring(math.floor(x*1000+0.5)) or "-" end
local function plog(line)
    line=os.date("%H:%M:%S").." "..line
    logBuf[#logBuf+1]=line
    if V.Debug then print("[GibberHub] "..line) end
end
controller.ParryLog=plog
plog(("---- session start  hub %s  ping %s ms  lead margin %s ms  block key %s"):format(
    tostring(genv.__GibberHub2Sha and genv.__GibberHub2Sha:sub(1,7) or "local"),ms(ping()),tostring(V.ExtraLeadMs),tostring(BLOCK.Name)))
local function flushLog()
    if #logBuf==0 or type(writefile)~="function" then return end
    local chunk=table.concat(logBuf,"\n").."\n";table.clear(logBuf)
    local ok=false
    if type(appendfile)=="function" and type(isfile)=="function" and isfile(PARRY_LOG) then
        ok=pcall(appendfile,PARRY_LOG,chunk)
    end
    if not ok then
        local old=""
        pcall(function() if isfile(PARRY_LOG) then old=readfile(PARRY_LOG) end end)
        if #old>3000000 then old=old:sub(-1500000) end
        pcall(writefile,PARRY_LOG,old..chunk)
    end
end
-- Deflect / Parry / ParryImpact are played on the character that parried.
local PARRIED={Parry=true,ParryImpact=true,Deflect=true}
local BLOCKED={Block=true,BluntBlock=true}
local BROKEN={GuardBreak=true,BlockBreak=true}
local function animsOf(attacker,now)
    local out={}
    for i=#recent,1,-1 do
        local a=recent[i]
        if a.Model~=myChar() and (attacker==nil or a.Model==attacker) and now-a.Start<3 then
            local k=Known[a.Id];local l=controller.Learned[a.Id]
            local how=(l and l.Impacts and "learned") or (l and l.Markers and #l.Markers>0 and "marker") or (k and ("listed "..k.Kind)) or "unknown"
            out[#out+1]=("%s [%s, %s, at %s ms]"):format(a.Name,a.Id,how,ms(a.Track.TimePosition))
            if #out>=3 then break end
        end
    end
    return #out>0 and table.concat(out,"; ") or "none seen"
end
-- Called for every hit / block / parry effect where I am the victim.
local function logOutcome(method,attacker)
    local now=os.clock()
    local kind=PARRIED[method] and "PARRY" or BLOCKED[method] and "BLOCK" or BROKEN[method] and "GUARDBREAK" or "HIT"
    -- The attack this hit belongs to: the tracked swing whose predicted
    -- impact is closest to now (a combo's next swing often starts first).
    local rec,best
    for i=#attacksOnMe,1,-1 do
        local r=attacksOnMe[i]
        if now-r.Start<5 and (attacker==nil or r.Model==attacker) then
            local speed=math.max(r.Track.Speed,0.05)
            for _,x in ipairs(r.Impacts) do
                local d=math.abs(now-(r.Start+x/speed))
                if not best or d<best then best,rec=d,r end
            end
        end
    end
    if rec and best>0.8 then rec=nil end
    if rec and rec.LastAt and now-rec.LastAt<0.08 then return true end -- one hit sends several effects; already handled
    tally[kind]+=1
    local tag=kind=="PARRY" and "ok  " or "MISS"
    if not rec then
        local _,held=lastPressAt()
        plog(("%s %s by %s  -- no parry was planned for this attack. %s  attacker was playing: %s"):format(
            tag,method,attacker and attacker.Name or "?",now<held and "(block was held for another attack)" or "",animsOf(attacker,now)))
        return
    end
    rec.LastAt=now;rec.Outcomes+=1
    local tr=rec.Track
    local speed=math.max(tr.Speed,0.05)
    local actual=tr.IsPlaying and (tr.TimePosition-frameDt*0.5*speed) or nil
    -- the predicted impact closest to where it actually landed
    local predicted,pi=rec.Impacts[1],1
    if actual then
        for i,x in ipairs(rec.Impacts) do if math.abs(x-actual)<math.abs(predicted-actual) then predicted,pi=x,i end end
    end
    local predErr=actual and (actual-predicted)/speed
    if actual and actual>=0.12 and tr.IsPlaying then
        addSample(rec.Id,rec.Name,actual,"hit on me")
        local e=controller.Learned[rec.Id]
        local r=rootOf(rec.Model);local me=rootOf(myChar())
        if e and r and me then
            e.Reach=e.Reach or {}
            -- distance at the press is what the reach check compares against
            table.insert(e.Reach,rec.PressDist or (r.Position-me.Position).Magnitude)
            while #e.Reach>20 do table.remove(e.Reach,1) end
        end
        if rec.Src=="marker" and e and e.Markers and e.Markers[pi] then
            local o=controller.MarkerOffsets
            o[#o+1]=actual-e.Markers[pi]
            while #o>40 do table.remove(o,1) end
        end
        rec.Learned=true
    end
    local parts={("%s %s by %s: %s [%s]  timing from %s"):format(tag,method,rec.Who,rec.Name,rec.Id,rec.Src)}
    parts[#parts+1]=("predicted hit %d/%d at %s ms, landed at %s ms (%s)"):format(pi,#rec.Impacts,ms(predicted),actual and ms(actual) or "?",
        predErr and (predErr>0 and ("+"..ms(predErr).." ms later than predicted") or (ms(-predErr).." ms earlier than predicted")) or "animation already stopped")
    local why
    if rec.PressAt then
        local _,held=lastPressAt()
        -- the press reaches the server ping/2 after sending; the hit happened
        -- on the server ping/2 before its effect arrived here.
        local gap=(now-rec.PressAt)-rec.Ping
        parts[#parts+1]=("attacker was %s studs away at the press"):format(rec.PressDist and ("%.1f"):format(rec.PressDist) or "?")
        parts[#parts+1]=("pressed %s ms before this hit arrived (%s at %s ms into the animation)%s; on the server the press landed ~%s ms %s the hit; ping %s ms, lead %s ms, frame %s ms"):format(
            ms(now-rec.PressAt),rec.Merged and "joined an earlier press" or "press",ms(rec.PressPos),
            rec.SincePrev and rec.SincePrev<1.6 and (", previous press "..ms(rec.SincePrev).." ms earlier") or "",
            ms(math.abs(gap)),gap>=0 and "before" or "AFTER",ms(rec.Ping),ms(rec.Lead),ms(frameDt))
        local e=controller.Learned[rec.Id]
        if e and (kind=="PARRY" or kind=="BLOCK") and not rec.Dodged then
            e.InWindowHits=nil
            if e.Dodge then e.Dodge=nil;plog(("note %s was parried/blocked after all: back to parrying it"):format(rec.Name)) end
        end
        if kind=="HIT" and e and not rec.Dodged and gap>=0.02 and gap<=0.38 and now<held
            and not (rec.SincePrev and rec.SincePrev<1.5) and not rec.Merged then
            e.InWindowHits=(e.InWindowHits or 0)+1
            if e.InWindowHits>=2 and not e.Dodge then
                e.Dodge=true
                plog(("note %s hit me twice while a fresh parry was up: treating it as unparryable, will dodge it instead"):format(rec.Name))
            end
        end
        if rec.Dodged then parts[#parts+1]="(this move is marked unparryable, so the script dodged instead of parrying)" end
        if kind~="PARRY" then
            if gap<0 then why=("LATE by ~%s ms"):format(ms(-gap))
            elseif gap>0.4 and kind~="HIT" then why=("EARLY: press was ~%s ms before the hit on the server; parry window is ~400 ms"):format(ms(gap))
            elseif now>held then why=("block was already released %s ms before the hit (pressed too early)"):format(ms(now-held))
            elseif gap>0.4 then why=("EARLY: press was ~%s ms before the hit on the server; parry window is ~400 ms"):format(ms(gap))
            elseif rec.SincePrev and rec.SincePrev<1.5 then why=("parry still on cooldown: previous press only %s ms earlier (cooldown 1500 ms)"):format(ms(rec.SincePrev))
            else why="press was inside the window but the game did not count a parry" end
            if predErr and math.abs(predErr)>0.03 then
                why=why..(predErr>0 and "; the hit came later than the timing said" or "; the hit came earlier than the timing said")
            end
        end
    else
        why=rec.Skip or (("no press yet: script was waiting for %s ms into the animation"):format(ms(predicted-(rec.Lead or 0)*speed)))
        if kind=="PARRY" then why=nil end
    end
    if why then parts[#parts+1]="WHY: "..why end
    plog(table.concat(parts,"\n      "))
    return rec.Learned==true
end
controller.LogOutcome=function(...) logOutcome(...) end
task.spawn(function()
    local lastTally=""
    local nextSummary=os.clock()+60
    while controller.Running do
        task.wait(1)
        local now=os.clock()
        for i=#attacksOnMe,1,-1 do
            local r=attacksOnMe[i]
            local tr=r.Track
            local over=now-r.Start>6 or (not tr.IsPlaying and now-(r.StopAt or now)>1.5)
            if not tr.IsPlaying and not r.StopAt then r.StopAt=now end
            if over then
                if r.PressAt and r.Outcomes==0 and not r.Merged then
                    tally.WASTED+=1
                    plog(("note pressed for %s by %s [%s, timing from %s, %s studs away] but no hit reached me (feint, whiff or aimed at someone else)%s"):format(
                        r.Name,r.Who,r.Id,r.Src,r.PressDist and ("%.1f"):format(r.PressDist) or "?",r.StoppedEarly and ("; the animation stopped at "..ms(r.StoppedEarly).." ms") or ""))
                end
                table.remove(attacksOnMe,i)
            end
        end
        if now>=nextSummary then
            nextSummary=now+60
            local t=("tally: parried %d, blocked %d, hit %d, guard broken %d, wasted presses %d"):format(tally.PARRY,tally.BLOCK,tally.HIT,tally.GUARDBREAK,tally.WASTED)
            if t~=lastTally then lastTally=t;plog(t) end
        end
        if now%3<1 then flushLog() end
    end
    flushLog()
end)

-- Credit the attack animation that is playing on the attacker right now and
-- record its TimePosition. Ambiguous cases (two candidates) are skipped.
local function noteImpact(victim,attacker,source)
    if not V.LearningEnabled or not victim then return end
    local own=victim==myChar()
    if not own and not V.ObserveOtherFights then return end
    local now=os.clock()
    local candidates={}
    for i=#recent,1,-1 do
        local a=recent[i]
        if now-a.Start>6 or not a.Model.Parent then table.remove(recent,i)
        elseif a.Model~=victim and a.Track.IsPlaying and (attacker==nil or a.Model==attacker) and isAttack(a) then
            local ok,dist=facing(a.Model,victim,0.2)
            if ok and dist<=(V.LearningDistance or 22) then candidates[#candidates+1]=a end
        end
    end
    if #candidates==0 then return end
    -- Two swings in play (a combo's next swing, or two attackers): the hit
    -- can't be credited safely, so it isn't used.
    if #candidates>1 then return end
    local a=candidates[1]
    addSample(a.Id,a.Name,a.Track.TimePosition-frameDt*0.5*math.max(a.Track.Speed,0.05),source)
end

local function onAnimation(model,track)
    if not controller.Running then return end
    local anim=track.Animation;if not anim then return end
    local id=idOf(anim.AnimationId);if not id then return end
    local known=Known[id];local learned=controller.Learned[id]
    -- Nothing far away matters for parrying or learning: skip it cheaply.
    if model~=myChar() then
        local r=rootOf(model);local me=rootOf(myChar())
        if not r or not me then return end
        local far=math.max(V.ObserverDistance or 90,(V.ParryDistance or 16)+20)
        if (r.Position-me.Position).Magnitude>far then return end
    end
    if not known and not learned then
        -- Unknown animations can still be learned: remember action-priority
        -- animations; they only count once the server shows a real attack.
        local pr=track.Priority
        if pr~=Enum.AnimationPriority.Action and pr~=Enum.AnimationPriority.Action2
            and pr~=Enum.AnimationPriority.Action3 and pr~=Enum.AnimationPriority.Action4 then return end
    end
    local name=(known and known.Name) or (learned and learned.Name) or anim.Name
    local entry={Model=model,Id=id,Name=name,Track=track,Start=os.clock()}
    table.insert(recent,entry)
    if #recent>60 then table.remove(recent,1) end
    -- Record this animation's Hit markers as they play, until keyframe data
    -- or an earlier sighting already has them.
    if V.LearningEnabled and not (learned and learned.MarkersFrom) then
        local seen,cons={},{}
        local function hit()
            seen[#seen+1]=math.max(0,track.TimePosition-frameDt*0.5*math.max(track.Speed,0.05))
        end
        cons[1]=track:GetMarkerReachedSignal("Hit"):Connect(hit)
        cons[2]=track.KeyframeReached:Connect(function(kf) if HIT_NAMES[kf] then hit() end end)
        cons[3]=track.Stopped:Connect(function()
            for _,c in ipairs(cons) do c:Disconnect() end
            if #seen>0 then setMarkers(id,name,seen,"seen") end
        end)
    end

    if model==myChar() or not V.CombatEnabled or not allowed(model) then return end
    local impacts,src=impactsFor(id,track)
    if not impacts then return end
    -- Learned moves that are not listed attacks must also show swing evidence.
    local hasMarkers=learned and learned.Markers and #learned.Markers>0
    local needSwing=not (known and (known.Kind~="Skill" or known.Mob)) and not hasMarkers
    local range=V.ParryDistance or 16
    -- Mobs close in during the wind-up: plan for anything within lunge
    -- distance now; reach and facing are checked again at press time.
    do
        local r=rootOf(model);local me=rootOf(myChar())
        if not r or not me or (r.Position-me.Position).Magnitude>math.max(range*2.5,40) then return end
    end
    local token={}
    controller.Pending[model]=token
    local rec={Model=model,Who=model.Name,Id=id,Name=name,Src=src,Impacts=impacts,Track=track,Start=os.clock(),Ping=ping(),Outcomes=0}
    attacksOnMe[#attacksOnMe+1]=rec
    if #attacksOnMe>40 then table.remove(attacksOnMe,1) end
    task.spawn(function()
        local index=1
        while controller.Running and index<=#impacts do
            if controller.Pending[model]~=token then rec.Skip="a newer animation from the same attacker replaced this one before the press";return end
            if not track.IsPlaying then
                rec.Skip="the attack animation stopped before the press time";rec.StoppedEarly=track.TimePosition;return
            end
            -- The press has to reach the server before the hit happens there:
            -- the hit shows up here one down-trip late and the press needs one
            -- up-trip, so lead by the full round trip plus the margin.
            local lead=(V.ExtraLeadMs or 40)/1000+(V.PingCompensation and ping() or 0)
            rec.Lead=lead;rec.Ping=ping()
            local speed=math.max(track.Speed,0.05)
            local remaining=(impacts[index]-track.TimePosition)/speed
            -- Press on the frame closest to the ideal moment, not the first after it.
            if remaining<=lead+frameDt*0.5 then
                -- Only spend the parry (1.5 s cooldown) when this move can actually reach me.
                local reach=range
                local le=controller.Learned[id]
                if le and le.Reach and #le.Reach>=3 then
                    local mx=0
                    for _,x in ipairs(le.Reach) do mx=math.max(mx,x) end
                    -- mobs step in during the wind-up: keep a generous margin
                    -- learned reach wins over the slider: ranged moves hit from far away
                    reach=mx+4
                end
                local rr=rootOf(model);local mr=rootOf(myChar())
                rec.PressDist=rr and mr and (rr.Position-mr.Position).Magnitude or nil
                if remaining>-0.08 and threatens(model,reach) and canAct()
                    and (not needSwing or swungNear(model,entry.Start)) then
                    -- Multi-hit moves: a fresh press for each hit, because a
                    -- block held from the first hit is outside the parry window
                    -- by the next one (guard break). Hits closer than 0.3 s
                    -- apart are covered by holding instead.
                    local hold
                    local nxt=impacts[index+1]
                    if nxt and (nxt-impacts[index])/speed<0.3 then hold=(nxt-impacts[index])/speed+lead+0.1 end
                    local fresh
                    if le and le.Dodge and V.DodgeUnparryable~=false then
                        tapKey(TELL_KEYS.Dodge);rec.Dodged=true;fresh=true
                        if V.AnnounceTracking then print("[GibberHub] dodge:",model.Name,name) end
                    else
                        fresh=pressBlock(("%s %s (%s, hit %d/%d)"):format(model.Name,name,src,index,#impacts),hold)
                    end
                    rec.PressAt=rec.Dodged and os.clock() or lastPressAt();rec.PressPos=track.TimePosition;rec.Merged=not fresh
                    rec.SincePrev=fresh and controller.PrevPress and (rec.PressAt-controller.PrevPress) or nil
                    index+=1
                    -- skip the hits this press's hold already covers
                    while impacts[index] and hold and (impacts[index]-impacts[index-1])/speed<0.3 do index+=1 end
                    if index>#impacts then return end
                else
                if remaining<=-0.08 then rec.Skip=("the script only checked %s ms after the press time (game frame lag)"):format(ms(-remaining))
                elseif not threatens(model,reach) then rec.Skip=("at press time the attacker was out of reach (%.1f studs, reach %.1f) or not facing me"):format(rec.PressDist or -1,reach)
                elseif not canAct() then rec.Skip="at press time I couldn't act (knocked / ragdolled / carried)"
                else rec.Skip="unlisted move without the server's swing signal, so it wasn't trusted" end
                index+=1
                end
            else
                RunService.Heartbeat:Wait()
            end
        end
    end)
end

local watching={}
local function watchModel(model)
    if watching[model] or controller.Watched[model] or not model:IsA("Model") then return end
    watching[model]=true -- claim it before yielding so it is never hooked twice
    local hum=model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid",10)
    local animator=hum and (hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator",10))
    if not animator or not controller.Running then watching[model]=nil;return end
    local list={}
    controller.Watched[model]=list
    list[#list+1]=animator.AnimationPlayed:Connect(function(t) onAnimation(model,t) end)
    if not controller.EffectsHooked then
        -- Fallback learning signal only when the game's effect events can't be read.
        local lastHealth=hum.Health
        list[#list+1]=hum.HealthChanged:Connect(function(h)
            if h<lastHealth-0.5 then noteImpact(model,nil,"health") end
            lastHealth=h
        end)
    end
    for _,attr in ipairs({"SwingStart","ActiveSkill"}) do
        list[#list+1]=model:GetAttributeChangedSignal(attr):Connect(function()
            if model:GetAttribute(attr)~=nil then swingAt[model]=os.clock() end
        end)
    end
    -- Boss/spell tells: the game sets AttackKind = Dodge/Block/Jump/Parry.
    list[#list+1]=model:GetAttributeChangedSignal("AttackKind"):Connect(function()
        local kind=model:GetAttribute("AttackKind")
        if kind then swingAt[model]=os.clock() end
        if not kind or not V.CombatEnabled or not V.RespondToTells or model==myChar() then return end
        if not allowed(model) or not threatens(model,(V.ParryDistance or 16)+14) then return end
        task.delay((V.TellDelayMs or 300)/1000,function()
            if model:GetAttribute("AttackKind")~=kind or not canAct() then return end
            if kind=="Block" or kind=="Parry" then pressBlock(model.Name.." tell "..kind)
            elseif TELL_KEYS[kind] then tapKey(TELL_KEYS[kind]) end
        end)
    end)
    list[#list+1]=model.AncestryChanged:Connect(function(_,parent)
        if parent then return end
        for _,c in ipairs(list) do c:Disconnect() end
        controller.Watched[model]=nil;controller.Pending[model]=nil;watching[model]=nil
    end)
end

---------------------------------------------------------------- server combat effects
-- Remotes.Effects.EffectHandler carries every hit / block / parry effect and
-- every swing, for all fights, at the moment the server applies them.
local IMPACT={SharpHit=true,BluntHit=true,MobHit=true,Hit=true,BluntBlock=true,Block=true,Deflect=true,
    Parry=true,ParryImpact=true,GuardBreak=true,BlockBreak=true}
local SWING={M1Swing=true,Swing=true,RunSwing=true,RunningAttackSwing=true,MoveSwing=true,Crit=true}
local function isModel(x) return typeof(x)=="Instance" and x:IsA("Model") end
local function onEffect(method,...)
    if type(method)~="string" then return end
    if SWING[method] then
        local who=...
        if isModel(who) then swingAt[who]=os.clock() end
    elseif IMPACT[method] then
        local victim,other=...
        if isModel(victim) then
            local learned=false
            if victim==myChar() then
                local ok,res=pcall(logOutcome,method,isModel(other) and other or nil)
                learned=ok and res==true
            end
            -- Hits on me that no tracked swing explains are learned like any other fight.
            if not learned then noteImpact(victim,isModel(other) and other or nil,method) end
        end
    end
end
local function hookEffects()
    local ok,remote=pcall(function()
        return ReplicatedStorage:WaitForChild("Remotes",15):WaitForChild("Effects",15):WaitForChild("EffectHandler",15)
    end)
    if not ok or not remote then return end
    local EffectIds;pcall(function() EffectIds=require(ReplicatedStorage.Dictionaries.EffectIds) end)
    -- Entries are (effect, method, args...); effect may be a numeric id.
    local function entry(effect,method,...)
        if type(method)=="number" and EffectIds and EffectIds.Methods then method=EffectIds.Methods[method] end
        onEffect(method,...)
    end
    conn(remote.OnClientEvent:Connect(function(first,...)
        local okRun,err=pcall(function(...)
            if typeof(first)=="buffer" then
                if not (EffectIds and EffectIds.DecodeBatch) then return end
                local list=EffectIds.DecodeBatch(first,...)
                if type(list)~="table" then return end
                for _,v in ipairs(list) do entry(table.unpack(v,1,v.n or #v)) end
            elseif first=="__batch" then
                local list=...
                if type(list)~="table" then return end
                for _,v in ipairs(list) do
                    if type(v)=="table" and type(v[1])=="number" then
                        local args=table.create(v[1])
                        for i=1,v[1] do local x=v[i+1];if x=="\0" then x=nil end;args[i]=x end
                        entry(table.unpack(args,1,v[1]))
                    end
                end
            else
                entry(first,...)
            end
        end,...)
        if not okRun and V.Debug then warn("[GibberHub] effect read failed:",err) end
    end))
    controller.EffectsHooked=true
end
hookEffects()

local function hookAll()
    local function add(m) task.spawn(watchModel,m) end
    for _,p in ipairs(Players:GetPlayers()) do
        if p.Character then add(p.Character) end
        conn(p.CharacterAdded:Connect(add))
    end
    conn(Players.PlayerAdded:Connect(function(p) conn(p.CharacterAdded:Connect(add)) end))
    task.spawn(function()
        local world=workspace:WaitForChild("World",30)
        local live=world and world:WaitForChild("Live",30)
        if not live then return end
        for _,m in ipairs(live:GetChildren()) do add(m) end
        conn(live.ChildAdded:Connect(add))
    end)
end
hookAll()

-- Preload: read the Hit markers of every listed attack from its keyframe
-- data, slowly in the background, once (results are saved).
task.spawn(function()
    if V.PreloadTimings==false then return end
    local okP,KSP=pcall(function() return game:GetService("KeyframeSequenceProvider") end)
    if not okP or not KSP then return end
    task.wait(5)
    local ids={}
    for id in pairs(Known) do
        local e=controller.Learned[id]
        if not (e and e.MarkersFrom=="keyframes") then ids[#ids+1]=id end
    end
    local found,failed=0,0
    for _,id in ipairs(ids) do
        if not controller.Running or V.PreloadTimings==false then return end
        local ok,seq=pcall(function() return KSP:GetKeyframeSequenceAsync("rbxassetid://"..id) end)
        if ok and seq then
            local times={}
            for _,kf in ipairs(seq:GetKeyframes()) do
                if HIT_NAMES[kf.Name] then times[#times+1]=kf.Time end
                for _,m in ipairs(kf:GetMarkers()) do if HIT_NAMES[m.Name] then times[#times+1]=kf.Time end end
            end
            -- Remember "no Hit marker" too, so it isn't fetched again.
            setMarkers(id,Known[id].Name,times,"keyframes")
            if #times>0 then found+=1 end
            pcall(function() seq:Destroy() end)
        else
            failed+=1
            if failed>=8 and found==0 then
                if V.AnnounceTracking then print("[GibberHub] keyframe preload not allowed here; learning from play instead") end
                return
            end
        end
        task.wait(0.15)
    end
    if #ids>0 then print(("[GibberHub] preloaded Hit timings for %d of %d attacks"):format(found,#ids)) end
end)

function controller:Stop()
    if not self.Running then return end
    self.Running=false
    for _,c in ipairs(self.Conns) do pcall(function() c:Disconnect() end) end
    for _,list in pairs(self.Watched) do for _,c in ipairs(list) do pcall(function() c:Disconnect() end) end end
    table.clear(self.Watched)
    self:SaveLearning()
    if genv.__GibberHub2Combat==self then genv.__GibberHub2Combat=nil end
end
local n=0;for _ in pairs(Known) do n+=1 end
print(("[GibberHub] combat ready: %d known attack animations, block key %s"):format(n,BLOCK.Name))
return controller
]===]
modules[ [=[visuals.lua]=] ] = [===[-- ESP (health / posture / blood bars, surge marker) and my own vitals panel.
-- Values come from the same places the game's own HUD reads them:
--   health  = Humanoid.Health / MaxHealth (0 while Knocked)
--   blood, posture, pulse = attributes on Owned.of(character): my
--     PlayerGui.Owned holder, or the character itself for others / NPCs
--   max values = character attributes MaxBlood / MaxPosture / MaxPulse
--   surge   = character Surging; my SurgeReady / SurgeUnlocked / SurgeEnd
local genv=getgenv()
local old=genv.__GibberHub2Visuals
if old and old.Stop then pcall(old.Stop,old) end

local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local CoreGui=game:GetService("CoreGui")
local LocalPlayer=Players.LocalPlayer
local settings=genv.__GibberHub2Settings
local V=settings and settings.Values or {}

local controller={Running=true,Conns={},Esp={}}
genv.__GibberHub2Visuals=controller
local function guiParent()
    local ok,h=pcall(function() return gethui and gethui() end)
    if ok and h then return h end
    local ok2=pcall(function() return CoreGui.Name end)
    return ok2 and CoreGui or LocalPlayer:WaitForChild("PlayerGui")
end
local holder=Instance.new("Folder");holder.Name="GibberHub2Esp";holder.Parent=guiParent()

local function ownedOf(model)
    if model==LocalPlayer.Character then
        local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local o=pg and pg:FindFirstChild("Owned")
        if o then return o end
    end
    return model
end
local function num(v) return type(v)=="number" and v==v and v or nil end
function controller.Read(model)
    local hum=model:FindFirstChildOfClass("Humanoid")
    local o=ownedOf(model)
    local d={}
    if hum then
        d.Health=model:GetAttribute("Knocked") and 0 or math.max(hum.Health,0)
        d.MaxHealth=hum.MaxHealth
    end
    d.Blood=num(o:GetAttribute("Blood"));d.MaxBlood=num(model:GetAttribute("MaxBlood")) or 100
    d.Posture=num(o:GetAttribute("Posture"));d.MaxPosture=num(model:GetAttribute("MaxPosture")) or 100
    d.Pulse=num(o:GetAttribute("Pulse"));d.MaxPulse=num(model:GetAttribute("MaxPulse"))
    d.Surging=model:GetAttribute("Surging")==true
    d.Knocked=model:GetAttribute("Knocked")==true
    return d
end
genv.GibberHubRead=controller.Read -- handy from the console: GibberHubRead(char)

---------------------------------------------------------------- ESP
local COLORS={Health=Color3.fromRGB(90,210,110),Posture=Color3.fromRGB(240,200,70),
    Blood=Color3.fromRGB(200,40,50),Back=Color3.fromRGB(20,20,24)}
local function bar(parent,order,color)
    local back=Instance.new("Frame");back.BackgroundColor3=COLORS.Back;back.BorderSizePixel=0
    back.Size=UDim2.new(1,0,0,5);back.LayoutOrder=order;back.Parent=parent
    local fill=Instance.new("Frame");fill.BackgroundColor3=color;fill.BorderSizePixel=0
    fill.Size=UDim2.fromScale(1,1);fill.Parent=back
    return back,fill
end
local function makeEsp(model)
    local head=model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
    if not head then return nil end
    local bb=Instance.new("BillboardGui");bb.Name=model.Name;bb.Adornee=head
    bb.Size=UDim2.fromOffset(110,44);bb.StudsOffset=Vector3.new(0,2.6,0);bb.LightInfluence=0
    bb.Parent=holder
    local list=Instance.new("UIListLayout");list.Padding=UDim.new(0,2);list.SortOrder=Enum.SortOrder.LayoutOrder;list.Parent=bb
    local name=Instance.new("TextLabel");name.BackgroundTransparency=1;name.Size=UDim2.new(1,0,0,14)
    name.Font=Enum.Font.GothamBold;name.TextSize=12;name.TextColor3=Color3.new(1,1,1)
    name.TextStrokeTransparency=0.4;name.LayoutOrder=0;name.Parent=bb
    local e={Gui=bb,Model=model,Name=name}
    e.HB,e.HF=bar(bb,1,COLORS.Health)
    e.PB,e.PF=bar(bb,2,COLORS.Posture)
    e.BB,e.BF=bar(bb,3,COLORS.Blood)
    return e
end
local SURGE_COLOR,WHITE=Color3.fromRGB(255,120,255),Color3.new(1,1,1)
local function displayName(model)
    local plr=Players:GetPlayerFromCharacter(model)
    if plr then return plr.DisplayName end
    return (model.Name:gsub("_%d+$",""))
end
local function tracked()
    local out={}
    if V.ShowPlayers then
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=LocalPlayer and p.Character then out[p.Character]=true end
        end
    end
    if V.ShowNPCs then
        local world=workspace:FindFirstChild("World");local live=world and world:FindFirstChild("Live")
        if live then
            for _,m in ipairs(live:GetChildren()) do
                if m:IsA("Model") and m~=LocalPlayer.Character and not Players:GetPlayerFromCharacter(m) then out[m]=true end
            end
        end
    end
    return out
end
local function frac(a,b) if not a or not b or b<=0 then return nil end return math.clamp(a/b,0,1) end
-- Writing a GUI property re-lays-out the GUI even when the value is the
-- same, so every write goes through a cache and only real changes are sent.
local cache=setmetatable({},{__mode="k"})
local function put(obj,prop,value)
    local c=cache[obj];if not c then c={};cache[obj]=c end
    if c[prop]~=value then c[prop]=value;obj[prop]=value end
end
local function setBar(back,fill,f,show)
    put(back,"Visible",show and f~=nil)
    if f and show then
        f=math.floor(f*100+0.5)/100 -- 1% steps
        put(fill,"Size",UDim2.fromScale(f,1))
    end
end
local nameCache=setmetatable({},{__mode="k"})
local function cachedName(m)
    local n=nameCache[m];if not n then n=displayName(m);nameCache[m]=n end
    return n
end
local acc=0
local function stepEsp(dt)
    acc+=dt;if acc<0.2 then return end;acc=0
    if not V.ESPEnabled then
        for m,e in pairs(controller.Esp) do e.Gui:Destroy();controller.Esp[m]=nil end
        return
    end
    local want=tracked()
    local me=LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    for m,e in pairs(controller.Esp) do
        if not want[m] or not m.Parent then e.Gui:Destroy();controller.Esp[m]=nil end
    end
    for m in pairs(want) do
        local e=controller.Esp[m]
        if not e then e=makeEsp(m);controller.Esp[m]=e end
        if e then
            local r=m:FindFirstChild("HumanoidRootPart")
            local dist=(me and r) and (me.Position-r.Position).Magnitude or 0
            local visible=dist<=(V.ESPDistance or 500)
            put(e.Gui,"Enabled",visible);put(e.Gui,"AlwaysOnTop",V.ThroughWalls==true)
            if visible then
                local d=controller.Read(m)
                local label=V.Names and cachedName(m) or ""
                if V.HealthBar and d.Health then label=label.." ["..math.floor(d.Health+0.5).."]" end
                if V.SurgeMark and d.Surging then label=label.." SURGE" end
                if d.Knocked then label=label.." (knocked)" end
                put(e.Name,"Text",label);put(e.Name,"Visible",label~="")
                put(e.Name,"TextColor3",d.Surging and SURGE_COLOR or WHITE)
                setBar(e.HB,e.HF,frac(d.Health,d.MaxHealth),V.HealthBar)
                setBar(e.PB,e.PF,frac(d.Posture,d.MaxPosture),V.PostureBar)
                setBar(e.BB,e.BF,frac(d.Blood,d.MaxBlood),V.BloodBar)
            end
        end
    end
end

---------------------------------------------------------------- my vitals panel
local hud=Instance.new("ScreenGui");hud.Name="GibberHub2Vitals";hud.ResetOnSpawn=false
hud.ZIndexBehavior=Enum.ZIndexBehavior.Sibling;hud.Parent=guiParent()
local panel=Instance.new("Frame");panel.Size=UDim2.fromOffset(230,0);panel.AutomaticSize=Enum.AutomaticSize.Y
panel.Position=UDim2.new(0,12,0.5,-80);panel.BackgroundColor3=Color3.fromRGB(14,14,18)
panel.BackgroundTransparency=0.2;panel.BorderSizePixel=0;panel.Active=true;panel.Draggable=true;panel.Parent=hud
Instance.new("UICorner",panel).CornerRadius=UDim.new(0,6)
local pad=Instance.new("UIPadding",panel)
pad.PaddingLeft=UDim.new(0,8);pad.PaddingRight=UDim.new(0,8);pad.PaddingTop=UDim.new(0,6);pad.PaddingBottom=UDim.new(0,6)
local lay=Instance.new("UIListLayout",panel);lay.Padding=UDim.new(0,4);lay.SortOrder=Enum.SortOrder.LayoutOrder
local rows={}
local function row(key,order,color)
    local f=Instance.new("Frame");f.BackgroundTransparency=1;f.Size=UDim2.new(1,0,0,26);f.LayoutOrder=order;f.Parent=panel
    local t=Instance.new("TextLabel");t.BackgroundTransparency=1;t.Size=UDim2.new(1,0,0,14)
    t.Font=Enum.Font.Gotham;t.TextSize=12;t.TextXAlignment=Enum.TextXAlignment.Left;t.TextColor3=Color3.new(1,1,1);t.Parent=f
    local back=Instance.new("Frame");back.BackgroundColor3=COLORS.Back;back.BorderSizePixel=0
    back.Position=UDim2.fromOffset(0,17);back.Size=UDim2.new(1,0,0,7);back.Parent=f
    local fill=Instance.new("Frame");fill.BackgroundColor3=color;fill.BorderSizePixel=0;fill.Size=UDim2.fromScale(0,1);fill.Parent=back
    rows[key]={Frame=f,Text=t,Fill=fill}
end
row("Health",1,COLORS.Health);row("Blood",2,COLORS.Blood);row("Posture",3,COLORS.Posture)
row("Pulse",4,Color3.fromRGB(90,170,255));row("Surge",5,Color3.fromRGB(230,110,255))
local function setRow(key,label,value,max,show)
    local r=rows[key];put(r.Frame,"Visible",show)
    if not show then return end
    local f=frac(value,max)
    local text
    if V.OwnHudValues and value then
        text=max and ("%s  %d / %d  (%d%%)"):format(label,math.floor(value+0.5),math.floor(max+0.5),math.floor((f or 0)*100+0.5))
            or ("%s  %s"):format(label,tostring(value))
    else
        text=f and ("%s  %d%%"):format(label,math.floor(f*100+0.5)) or (label.."  -")
    end
    put(r.Text,"Text",text)
    put(r.Fill,"Size",UDim2.fromScale(math.floor((f or 0)*100+0.5)/100,1))
end
local hacc=0
local function stepHud(dt)
    hacc+=dt;if hacc<0.15 then return end;hacc=0
    put(hud,"Enabled",V.OwnHud==true)
    if not hud.Enabled then return end
    local c=LocalPlayer.Character
    if not c then return end
    local d=controller.Read(c)
    setRow("Health","Health",d.Health,d.MaxHealth,true)
    setRow("Blood","Blood",d.Blood,d.MaxBlood,true)
    setRow("Posture","Posture",d.Posture,d.MaxPosture,true)
    setRow("Pulse","Pulse",d.Pulse,d.MaxPulse,V.ShowPulse and d.Pulse~=nil)
    -- Surge state, from the same attributes the game's SurgeHud uses.
    local r=rows.Surge;put(r.Frame,"Visible",V.ShowSurge==true)
    if V.ShowSurge then
        local now=workspace:GetServerTimeNow()
        local surgeEnd=LocalPlayer:GetAttribute("SurgeEnd")
        local hold=LocalPlayer:GetAttribute("SurgeHold")
        local state,f
        if d.Surging or (type(surgeEnd)=="number" and now<surgeEnd) then
            state="SURGING";f=1
            if type(surgeEnd)=="number" then state=("SURGING  %.1fs left"):format(surgeEnd-now) end
        elseif type(hold)=="number" then state=("charging %d%%"):format(math.floor(math.clamp(hold,0,1)*100+0.5));f=math.clamp(hold,0,1)
        elseif LocalPlayer:GetAttribute("SurgeReady")==true then state="ready";f=1
        elseif LocalPlayer:GetAttribute("SurgeUnlocked") then state="not ready";f=0
        else state="locked";f=0 end
        put(r.Text,"Text","Surge  "..state);put(r.Fill,"Size",UDim2.fromScale(f,1))
    end
end

controller.Conns[1]=RunService.Heartbeat:Connect(function(dt)
    if not controller.Running then return end
    local ok,err=pcall(stepEsp,dt);if not ok and V.Debug then warn("[GibberHub] esp:",err) end
    ok,err=pcall(stepHud,dt);if not ok and V.Debug then warn("[GibberHub] hud:",err) end
end)
function controller:Stop()
    if not self.Running then return end
    self.Running=false
    for _,c in ipairs(self.Conns) do c:Disconnect() end
    holder:Destroy();hud:Destroy()
    if genv.__GibberHub2Visuals==self then genv.__GibberHub2Visuals=nil end
end
return controller
]===]
modules[ [=[spells.lua]=] ] = [===[-- Auto spell: finishes the rune sequence of a spell ritual you start.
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
]===]
modules[ [=[potassium_specter_library_loader.lua]=] ] = [==[local cache=[=[gibber_hub2_specter_ui_84405c42.lua]=]
if type(isfile)=="function" and isfile(cache) then
    local cached=readfile(cache)
    if cached:sub(1,#"-- Potassium Specter UI adaptation v2")=="-- Potassium Specter UI adaptation v2" then
        return assert(loadstring(cached))()
    end
end
local source=game:HttpGet([=[https://raw.githubusercontent.com/Eazvy/UILibs/84405c42c1c452414835463bbc726fb7e7f95915/Librarys/Specter/Example]=])
local ending=assert(source:find("local ScriptProperties =",1,true),"Specter library boundary changed")
source=source:sub(1,ending-1)
local beginning=assert(source:find("local library",1,true),"Specter library header missing")
source=source:sub(beginning)
local replacements={{[=[                    local function toggle()
                        if not switchingtabs then]=],[=[                    local function toggle(force)
                        if force or not switchingtabs then]=]},{[=[                    local function set(bool)
                        if type(bool) == "boolean" and toggled ~= bool then
                            toggle()]=],[=[                    local function set(bool)
                        if type(bool) == "boolean" and toggled ~= bool then
                            toggle(true)]=]},{[=[local utility = {}]=],[=[local utility = {}
    local ownedConnections={}
    local function connect(signal,fn)
        local connection=signal:Connect(fn)
        ownedConnections[#ownedConnections+1]=connection
        return connection
    end]=]},{[=[local sizeX = options.sizeX or 550]=],[=[local sizeX = options.sizex or 760]=]},{[=[local sizeY = options.sizeY or 350]=],[=[local sizeY = options.sizey or 510]=]},{[=[local gui = utility.create("ScreenGui", {})]=],[=[local gui = utility.create("ScreenGui", {ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=90})
    gui.Name="PotassiumSpecterSuite"
    library.Gui=gui
    function library:Destroy()
        self.Destroyed=true
        for _,connection in ipairs(ownedConnections) do connection:Disconnect() end
        table.clear(ownedConnections)
        gui:Destroy()
    end]=]},{[=[        local toggling = false

        function library:Toggle()]=],[=[        function library:SetVisible(visible)
            self.toggled=visible==true
            holder.Visible=self.toggled
        end
        local toggling = false

        function library:Toggle()]=]},{[=[local function startbinding()
                        isbinding = true]=],[=[local function startbinding()
                        if library.Binding then return end
                        library.Binding=true
                        isbinding = true]=]},{[=[local function setkey(newkey)]=],[=[local function setkey(newkey)
                        if newkey==nil or newkey=="None" then
                            keychosen=nil;keytext.Text="[NONE]"
                            keytext.Size=UDim2.fromOffset(48,14);keytext.Position=UDim2.new(1,-48,0,0)
                            if flag then library.flags[flag]=nil end
                            return
                        end]=]},{[=[            gui.Parent = services.CoreGui
        end
    end]=],[=[            gui.Parent = services.CoreGui
        else
            gui.Parent=services.Players.LocalPlayer:WaitForChild("PlayerGui")
        end
    end]=]},{[=[                    local function slide(input)
                        local sizeX = math.clamp((input.Position.X - slider.AbsolutePosition.X) / slider.AbsoluteSize.X, 0, 1)
                        local newincrement = (slidermax / ((slidermax - min) / (increment * 4)))
                        local newsizeX = math.floor(sizeX * (((slidermax - min) / newincrement) * 4)) / (((slidermax - min) / newincrement) * 4)

                        utility.tween(fill, { newincrement / 80 }, { Size = UDim2.new(newsizeX, 0, 1, 0) })

                        local value = math.floor((newsizeX * (slidermax - min) + min) * 20) / 20
                        valuelabel.Text = valuetext:gsub("%[value%]", tostring(value))

                        if flag then
                            library.flags[flag] = value
                        end

                        callback(value)
                    end

]=],[=[                    local function slide(input)
                        local fraction=math.clamp((input.Position.X-slider.AbsolutePosition.X)/math.max(1,slider.AbsoluteSize.X),0,1)
                        local value=math.clamp(math.floor((fraction*(slidermax-min))/increment+0.5)*increment+min,min,slidermax)
                        fill.Size=UDim2.new((value-min)/(slidermax-min),0,1,0)
                        valuelabel.Text=valuetext:gsub("%[value%]",tostring(value))
                        if flag then library.flags[flag]=value end
                        callback(value)
                    end

]=]},{[=[                    local function set(value)
                        value = math.clamp(value, min, slidermax)

                        local sizeX = ((value - min)) / (slidermax - min)
                        local newincrement = (slidermax / ((slidermax - min) / (increment * 4)))

                        local newsizeX = math.floor(sizeX * (((slidermax - min) / newincrement) * 4)) / (((slidermax - min) / newincrement) * 4)
                        value = math.floor((newsizeX * (slidermax - min) + min) * 20) / 20

                        fill.Size = UDim2.new(newsizeX, 0, 1, 0)
                        valuelabel.Text = valuetext:gsub("%[value%]", tostring(value))

                        if flag then
                            library.flags[flag] = value
                        end

                        callback(value)
                    end

]=],[=[                    local function set(value)
                        value=math.clamp(math.floor((math.clamp(value,min,slidermax)-min)/increment+0.5)*increment+min,min,slidermax)
                        fill.Size=UDim2.new((value-min)/(slidermax-min),0,1,0)
                        valuelabel.Text=valuetext:gsub("%[value%]",tostring(value))
                        if flag then library.flags[flag]=value end
                        callback(value)
                    end

]=]}}
local function replacePlain(text,old,new)
    local first,last=text:find(old,1,true)
    assert(first,"Specter compatibility marker missing: "..old)
    return text:sub(1,first-1)..new..text:sub(last+1)
end
for _,pair in ipairs(replacements) do source=replacePlain(source,pair[1],pair[2]) end
for _,event in ipairs({"InputChanged","InputBegan","InputEnded"}) do
    local old="services.InputService."..event..":Connect("
    while source:find(old,1,true) do source=replacePlain(source,old,"connect(services.InputService."..event..",") end
end
local disconnect="binding:Disconnect()"
local replacement=[=[library.Binding=false;isbinding=false
                                    if options.changed then options.changed(keychosen) end
                                    binding:Disconnect()]=]
-- Replace in one pass so the replacement's own Disconnect is not reprocessed.
source=source:gsub("binding:Disconnect%(%)",function() return replacement end)
source="-- Potassium Specter UI adaptation v2; upstream 84405c42c1c452414835463bbc726fb7e7f95915\n"..source.."\nreturn library\n"
local compiled,err=loadstring(source)
assert(compiled,err)
if type(writefile)=="function" then pcall(writefile,cache,source) end
return compiled()
]==]
local function startHub()
local global=getgenv()
local previous=global.__GibberHub2
if previous and previous.Stop then previous:Stop() end
local HttpService=game:GetService("HttpService")
local UserInputService=game:GetService("UserInputService")
local function run(name)
    return assert(loadstring(assert(modules[name],"Missing hub module: "..name),"="..name))()
end
local factory=run("settings.lua")
local settings=factory.New({
    Read=function(path) return readfile(path) end,
    Write=type(writefile)=="function" and function(path,data) writefile(path,data) end or nil,
    Encode=function(v) return HttpService:JSONEncode(v) end,
    Decode=function(v) return HttpService:JSONDecode(v) end,
    ValidKey=function(name)
        local ok,value=pcall(function() return Enum.KeyCode[name] end)
        return ok and value~=nil and name~="Unknown"
    end,
    Defer=function(fn) task.delay(0.35,fn) end,
    Warn=warn,
})
settings:Load()
global.__GibberHub2Settings=settings
local hub={Build="gibber-hub-2 v"..HUB_VERSION,Version=HUB_VERSION,Running=true,Settings=settings,Connections={},Errors={}}
global.__GibberHub2=hub
local components={{"combat.lua","__GibberHub2Combat"},{"visuals.lua","__GibberHub2Visuals"},{"spells.lua","__GibberHub2Spells"}}

local ok,library=pcall(run,"potassium_specter_library_loader.lua")
if not ok then
    hub.Errors.UI=tostring(library)
    warn("Menu failed to load; features still run:",library)
else
    hub.Library=library
    local window=library:New({Name="GIBBER HUB",SizeX=820,SizeY=540,
        Accent=Color3.fromRGB(200,60,70),Outline={Color3.fromRGB(170,40,50),Color3.fromRGB(110,60,170)}})
    local pages,sections,controls,binds={},{},{},{}
    local function keyItem(name) return name~="None" and Enum.KeyCode[name] or "None" end
    local syncing=false
    local made,err=pcall(function()
        for _,name in ipairs({"Combat","Learning","ESP","HUD","Settings"}) do pages[name]=window:Page({Name=name}) end
        for _,d in ipairs(settings.Definitions) do
            local id=d.Id
            local page=pages[d.Page]
            local group=d.Page..":"..d.Group
            local section=sections[group]
            if not section then
                section=page:Section({Name=d.Group,Side=d.Side,Max=12})
                sections[group]=section
            end
            if d.Kind=="Toggle" then
                controls[id]=section:Toggle({Name=d.Label,Default=settings.Values[id],Pointer="value:"..id,
                    Callback=function(value) if not syncing then settings:Set(id,value) end end})
                local bindSection=section
                if not d.InlineBind then
                    local keyGroup=d.Page=="Combat" and "Combat keybinds" or "Other keybinds"
                    bindSection=sections["keys:"..keyGroup]
                    if not bindSection then
                        bindSection=pages.Settings:Section({Name=keyGroup,Side=d.Page=="Combat" and "Left" or "Right",Max=10})
                        sections["keys:"..keyGroup]=bindSection
                    end
                end
                binds[id]=bindSection:Keybind({Name=d.BindLabel or ("Bind "..d.Label),Default=keyItem(settings.Keys[id]),Pointer="bind:"..id,
                    Blacklist={Enum.KeyCode.Backspace,Enum.KeyCode.Delete,Enum.KeyCode.Escape,
                        Enum.UserInputType.MouseButton1,Enum.UserInputType.MouseButton2,Enum.UserInputType.MouseButton3},
                    Changed=function(value)
                        local name=value and value.EnumType==Enum.KeyCode and value.Name or "None"
                        local assigned,reason=settings:Bind(id,name)
                        if not assigned then warn(reason);binds[id]:Set(keyItem(settings.Keys[id])) end
                    end,
                    Callback=function() end})
            else
                controls[id]=section:Slider({Name=d.Label,Default=settings.Values[id],Minimum=d.Min,Maximum=d.Max,
                    Decimals=d.Step,Value="[value]",Pointer="value:"..id,
                    Callback=function(value) if not syncing then settings:Set(id,value) end end})
            end
        end
        local profiles=pages.Settings:Section({Name="Saved settings",Side="Right",Max=12})
        profiles:Label({Name="Toggles, sliders and keys save automatically."})
        profiles:Label({Name="F1 menu / F2 ESP / F3 parry / F4 vitals / F6 spell"})
        profiles:Button({Name="Save settings now",Callback=function()
            local saved,reason=settings:Save()
            if saved then print("Hub settings saved") else warn("Could not save settings:",reason) end
        end})
        profiles:Button({Name="Reload saved settings",Callback=function()
            local loaded,reason=settings:Load();if not loaded then warn(reason) end
        end})
        profiles:Button({Name="Reset settings to defaults",Callback=function() settings:Reset() end})
        -- Version: what is running, and what is newest on GitHub.
        local ver=pages.Settings:Section({Name="Version",Side="Right",Max=6})
        local function runningText()
            local sha=global.__GibberHub2Sha
            return "Running: v"..HUB_VERSION..(sha and (" ("..sha:sub(1,7)..")") or " (not via loader)")
        end
        local function latestText()
            local latest=global.__GibberHub2Latest
            if not latest then return "Latest: checking..." end
            if latest.Error then return "Latest: couldn't check ("..latest.Error..")" end
            local v=latest.Version and ("v"..latest.Version) or latest.Sha:sub(1,7)
            if latest.Sha==global.__GibberHub2Sha then return "Latest: "..v.." - up to date" end
            if settings.Values.AutoUpdate==false then return "Latest: "..v.." - update available (auto update off)" end
            return "Latest: "..v.." - update available, installing soon"
        end
        -- An older loader doesn't report the latest version: look it up here.
        local function lookupLatest()
            local ok,err=pcall(function()
                local repo="7000000000000000a0-design/gibber-hub-2"
                local data=HttpService:JSONDecode(game:HttpGet("https://api.github.com/repos/"..repo.."/commits/main"))
                local sha=data and data.sha
                if type(sha)~="string" then error("no commit") end
                local v=game:HttpGet("https://raw.githubusercontent.com/"..repo.."/"..sha.."/version.txt")
                global.__GibberHub2Latest={Sha=sha,Version=v and v:match("^%s*([%w%.%-]+)") or nil,CheckedAt=os.time()}
            end)
            if not ok then global.__GibberHub2Latest={Error="GitHub unreachable",Sha=global.__GibberHub2Sha or ""} end
        end
        if not global.__GibberHub2Latest then task.spawn(lookupLatest) end
        local runningInit,latestInit=runningText(),latestText()
        ver:Label({Name=runningInit})
        ver:Label({Name=latestInit})
        ver:Button({Name="Check for updates now",Callback=function()
            local check=global.__GibberHub2CheckNow
            if check then task.spawn(check)
            else task.spawn(lookupLatest);warn("Rerun the loader line to install updates from the menu") end
        end})
        -- Specter labels can't be changed after creation, so keep their TextLabels.
        task.spawn(function()
            local runningLabel,latestLabel
            local gui=library.Gui
            while hub.Running and gui and gui.Parent do
                if not runningLabel or not latestLabel then
                    for _,d in ipairs(gui:GetDescendants()) do
                        if d:IsA("TextLabel") then
                            if d.Text==runningInit then runningLabel=d elseif d.Text==latestInit then latestLabel=d end
                        end
                    end
                end
                local r,l=runningText(),latestText()
                if runningLabel and runningLabel.Text~=r then runningLabel.Text=r end
                if latestLabel and latestLabel.Text~=l then latestLabel.Text=l end
                task.wait(2)
            end
        end)
        local learn=pages.Learning:Section({Name="Learned attacks",Side="Right",Max=12})
        learn:Button({Name="Save learned attacks now",Callback=function()
            local combat=global.__GibberHub2Combat
            if combat then combat:SaveLearning();print("Learned attacks saved") end
        end})
        learn:Button({Name="Print learned attacks",Callback=function()
            local combat=global.__GibberHub2Combat;if not combat then return end
            local n=0
            for id,e in pairs(combat.Learned) do
                n+=1
                print(("%s  %s  samples=%d  impact=%s"):format(id,tostring(e.Name),#e.Samples,
                    e.Impact and ("%.0f ms"):format(e.Impact*1000) or "not yet"))
            end
            print(n.." attacks recorded")
        end})
        learn:Button({Name="Forget all learned attacks",Callback=function()
            local combat=global.__GibberHub2Combat;if not combat then return end
            table.clear(combat.Learned);combat:SaveLearning();print("Learned attacks cleared")
        end})
        hub.SettingsRelease=settings:Subscribe("menu",function(values,keys,changed)
            syncing=true
            for _,d in ipairs(settings.Definitions) do
                if changed==nil or changed==d.Id then
                    if d.Kind=="Toggle" then controls[d.Id]:Toggle(values[d.Id]) else controls[d.Id]:Set(values[d.Id]) end
                end
                if binds[d.Id] and (changed==nil or changed=="keys") then binds[d.Id]:Set(keyItem(keys[d.Id])) end
            end
            library:SetVisible(values.MenuVisible)
            syncing=false
        end)
        library:Initialize()
    end)
    if not made then hub.Errors.UI=tostring(err);warn("Menu setup failed:",err) end
end

hub.Connections[1]=UserInputService.InputBegan:Connect(function(input,processed)
    if not hub.Running or processed or UserInputService:GetFocusedTextBox()
        or (hub.Library and hub.Library.Binding) or input.UserInputType~=Enum.UserInputType.Keyboard then return end
    settings:HandleKey(input.KeyCode.Name)
end)
function hub:Stop()
    if not self.Running then return end
    self.Running=false
    if settings.Dirty then settings:Save() end
    for _,c in ipairs(self.Connections) do c:Disconnect() end
    if self.SettingsRelease then self.SettingsRelease() end
    if self.Library and self.Library.Destroy then self.Library:Destroy() end
    for _,component in ipairs(components) do
        local controller=global[component[2]]
        if controller and controller.Stop then controller:Stop() end
    end
    if global.__GibberHub2==self then global.__GibberHub2=nil end
    if global.__GibberHub2Settings==settings then global.__GibberHub2Settings=nil end
end
for _,item in ipairs(components) do
    task.spawn(function()
        local loaded,reason=pcall(run,item[1])
        if not hub.Running then
            local c=global[item[2]];if c and c.Stop then c:Stop() end
            return
        end
        if not loaded then hub.Errors[item[1]]=tostring(reason);warn("Hub module failed:",item[1],reason) end
    end)
end
-- Reload after teleports through the loader, so the newest version runs.
if type(queue_on_teleport)=="function" and not global.__GibberHub2Queued then
    if pcall(queue_on_teleport,[[
        loadstring(game:HttpGet("https://raw.githubusercontent.com/7000000000000000a0-design/gibber-hub-2/main/loader.lua"))()
    ]]) then
        global.__GibberHub2Queued=true
    end
end
print("GIBBER HUB v"..HUB_VERSION..(global.__GibberHub2Sha and (" ("..global.__GibberHub2Sha:sub(1,7)..")") or "").." loaded. Menu key:",settings.Keys.MenuVisible)
end
local hubOk,hubError=xpcall(startHub,debug.traceback)
hubGlobal.__GibberHub2Starting=nil
if not hubOk then error(hubError) end
