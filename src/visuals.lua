-- ESP (health / posture / blood bars, surge marker) and my own vitals panel.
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
