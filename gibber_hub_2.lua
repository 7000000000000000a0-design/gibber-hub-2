-- GIBBER HUB 2 for universe 10517010270 (place 105979395375371). Potassium.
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
option("HoldMs","Hold block after press (ms)","Combat","Timing","Right",180,60,500,10)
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
local LEARN_FILE="gibber_hub_learned_10517010270_v2.json" -- v1 could hold non-attack timings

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
    for _,w in ipairs({"victim","feint","idle"}) do if last:find(w,1,true) then return nil end end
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
                if kind and not Known[id] then Known[id]={Name=p:sub(2),Kind=kind} end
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
-- Learned[id]={Samples={seconds since start at 1x speed...},Impact=median,Name=}
local function median(t)
    local c=table.clone(t);table.sort(c)
    local n=#c;if n==0 then return nil end
    return n%2==1 and c[(n+1)/2] or (c[n/2]+c[n/2+1])/2
end
local function refresh(entry)
    local need=V.LearningMinSamples or 3
    local s=entry.Samples
    if #s<need then entry.Impact=nil;return end
    local m=median(s);local ok=0
    for _,x in ipairs(s) do if math.abs(x-m)<=0.08 then ok+=1 end end
    entry.Impact=ok>=need and m or nil
end
function controller:SaveLearning()
    if type(writefile)~="function" then return end
    local out={}
    for id,e in pairs(self.Learned) do out[id]={Name=e.Name,Samples=e.Samples} end
    pcall(writefile,LEARN_FILE,HttpService:JSONEncode({version=1,attacks=out}))
end
pcall(function()
    if type(isfile)=="function" and isfile(LEARN_FILE) then
        local data=HttpService:JSONDecode(readfile(LEARN_FILE))
        for id,e in pairs(data.attacks or {}) do
            if type(e.Samples)=="table" then
                local entry={Name=e.Name,Samples={}}
                for _,x in ipairs(e.Samples) do if type(x)=="number" and x>0 and x<4 then table.insert(entry.Samples,x) end end
                refresh(entry);controller.Learned[id]=entry
            end
        end
    end
end)
local dirty=false
local function addSample(id,name,seconds)
    if not V.LearningEnabled or seconds<=0.03 or seconds>=4 then return end
    local e=controller.Learned[id] or {Name=name,Samples={}}
    controller.Learned[id]=e
    table.insert(e.Samples,seconds)
    while #e.Samples>15 do table.remove(e.Samples,1) end
    local had=e.Impact;refresh(e);dirty=true
    if e.Impact and not had then
        controller.Stats.Learned+=1
        if V.AnnounceTracking then print(("[GibberHub] learned %s (%s): hits at %.0f ms"):format(name or "?",id,e.Impact*1000)) end
    end
end
task.spawn(function()
    while controller.Running do task.wait(15);if dirty then dirty=false;controller:SaveLearning() end end
end)

---------------------------------------------------------------- helpers
local function myChar() return LocalPlayer.Character end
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
local function pressBlock(reason)
    local now=os.clock()
    if now-lastPress<0.25 then return false end
    lastPress=now
    controller.Stats.Parries+=1
    if V.AnnounceTracking then print("[GibberHub] parry:",reason) end
    task.spawn(function()
        VIM:SendKeyEvent(true,BLOCK,false,game)
        task.wait((V.HoldMs or 180)/1000)
        VIM:SendKeyEvent(false,BLOCK,false,game)
    end)
    return true
end
local TELL_KEYS={Dodge=Enum.KeyCode.Q,Jump=Enum.KeyCode.Space}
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
local function impactFor(id,track)
    local e=controller.Learned[id]
    if e and e.Impact and V.UseLearnedTimings~=false then return e.Impact,"learned" end
    local k=Known[id]
    if not V.UseDefaultTimings or not k then return nil end
    local f=DEFAULT_FRACTION[k.Kind];if not f then return nil end
    local len=track.Length
    if not len or len<=0 then len=0.8 end
    return len*f,"default"
end

-- Learning: the most recent attack that started near me / near a fight.
-- When a hit or parry lands, its elapsed time (scaled to 1x) is a sample.
local recent={} -- list of {Model=,Id=,Name=,Track=,Start=,Speed=,Victim=}
-- The server sets SwingStart / ActiveSkill / AttackKind on a character that is
-- really attacking. An animation counts as a real attack if it is a known
-- attack, or if one of those was set within 0.35 s of it starting.
local swingAt=setmetatable({},{__mode="k"})
local function swungNear(model,t)
    local s=swingAt[model]
    return s~=nil and math.abs(s-t)<=0.35
end
local function isAttack(entry)
    local k=Known[entry.Id]
    if k and k.Kind~="Skill" then return true end
    return swungNear(entry.Model,entry.Start)
end
local function noteOutcome(victimModel,source)
    local now=os.clock()
    local best,bestAge
    for i=#recent,1,-1 do
        local a=recent[i]
        local age=now-a.Start
        if age>3 then table.remove(recent,i)
        elseif a.Model~=victimModel and a.Model.Parent and isAttack(a) then
            local r1,r2=rootOf(a.Model),rootOf(victimModel)
            if r1 and r2 and (r1.Position-r2.Position).Magnitude<=(V.LearningDistance or 22) then
                if a.Track.IsPlaying or age<1.5 then
                    if not best or age<bestAge then best,bestAge=a,age end
                end
            end
        end
    end
    if best then
        local own=victimModel==myChar()
        if not own and not V.ObserveOtherFights then return end
        local latency=own and ping()*0.5 or 0
        addSample(best.Id,best.Name,math.max(0,(bestAge-latency))*(best.Speed or 1))
        log("sample",best.Name,best.Id,("%.0f ms"):format(bestAge*1000),source)
    end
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
        -- Unknown animations can still be learned: remember anything that
        -- plays near a fight, but only parry it once it has a timing.
        if track.Priority~=Enum.AnimationPriority.Action and track.Priority~=Enum.AnimationPriority.Action2
            and track.Priority~=Enum.AnimationPriority.Action3 and track.Priority~=Enum.AnimationPriority.Action4 then return end
    end
    local name=(known and known.Name) or (learned and learned.Name) or anim.Name
    local entry={Model=model,Id=id,Name=name,Track=track,Start=os.clock(),Speed=math.max(track.Speed,0.05)}
    table.insert(recent,entry)
    if #recent>40 then table.remove(recent,1) end

    if model==myChar() or not V.CombatEnabled or not allowed(model) then return end
    local impact,src=impactFor(id,track)
    if not impact then return end
    -- Learned moves that are not listed attacks must also show swing evidence.
    local needSwing=not (known and known.Kind~="Skill")
    local range=V.ParryDistance or 16
    if not threatens(model,range+8) then return end
    local lead=(V.ExtraLeadMs or 40)/1000+(V.PingCompensation and ping()*0.5 or 0)
    local token={}
    controller.Pending[model]=token
    task.spawn(function()
        while controller.Running and controller.Pending[model]==token do
            if not track.IsPlaying then return end
            local speed=math.max(track.Speed,0.05)
            local remaining=(impact-track.TimePosition)/speed
            if remaining<=lead then
                if remaining>-0.12 and threatens(model,range) and canAct()
                    and (not needSwing or swungNear(model,entry.Start)) then
                    pressBlock(("%s %s (%s)"):format(model.Name,name,src))
                end
                return
            end
            RunService.Heartbeat:Wait()
        end
    end)
end

local function watchModel(model)
    if controller.Watched[model] or not model:IsA("Model") then return end
    local hum=model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid",5)
    if not hum or controller.Watched[model] then return end
    local animator=hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator",5)
    if not animator then return end
    local list={}
    controller.Watched[model]=list
    list[#list+1]=animator.AnimationPlayed:Connect(function(t) onAnimation(model,t) end)
    -- Hits and parries are the learning signal.
    local lastHealth=hum.Health
    list[#list+1]=hum.HealthChanged:Connect(function(h)
        if h<lastHealth-0.5 then noteOutcome(model,"hit") end
        lastHealth=h
    end)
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
        controller.Watched[model]=nil;controller.Pending[model]=nil
    end)
end

-- Learning from my own parries: ParryFeedbackStamp changes on my Owned holder.
local function watchOwned()
    local pg=LocalPlayer:WaitForChild("PlayerGui",10)
    local owned=pg and pg:WaitForChild("Owned",10)
    if not owned then return end
    conn(owned:GetAttributeChangedSignal("ParryFeedbackStamp"):Connect(function()
        if owned:GetAttribute("ParryTier")=="Bad" then return end
        local c=myChar();if c then noteOutcome(c,"parry") end
    end))
end
task.spawn(watchOwned)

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
local hub={Build="gibber-hub-2 v1",Running=true,Settings=settings,Connections={},Errors={}}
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
        profiles:Label({Name="Version: "..(global.__GibberHub2Sha and global.__GibberHub2Sha:sub(1,7) or "not from loader")})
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
print("GIBBER HUB loaded"..(global.__GibberHub2Sha and (" ("..global.__GibberHub2Sha:sub(1,7)..")") or "")..". Menu key:",settings.Keys.MenuVisible)
end
local hubOk,hubError=xpcall(startHub,debug.traceback)
hubGlobal.__GibberHub2Starting=nil
if not hubOk then error(hubError) end
