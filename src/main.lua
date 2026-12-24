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
