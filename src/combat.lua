-- Auto parry for place 105979395375371 (universe 10517010270).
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
