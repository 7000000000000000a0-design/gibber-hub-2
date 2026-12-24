-- Shared feature schema and validated settings. No game input or rendering.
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
