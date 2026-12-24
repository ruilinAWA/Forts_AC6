-- One local, screen-space Forts movie. A clip owns its sprite until close().
-- Movie frames replace the sprite's texture in the engine cache. Always supply
-- a dedicated surface, never the picture used for an unavailable movie.
local V={}
local active,suffix=nil,""

function V.close()
    if not active then return end
    local m=active
    active=nil
    local frame=GetControlFrame()
    SetControlFrame(0)
    pcall(EndMovie,m.parent,m.id)
    SetControlFrame(frame)
    if V.input then V.input(false) end
end

local function open(parent,id,file,duration,paused,second)
    local ext=suffix
    if second then ext=ext=="" and ".ogv" or "" end
    if V.input then V.input(true) end
    local ok,result=pcall(PlayMovie,parent,id,file..ext)
    if not ok or result==false then
        if V.input then V.input(false) end
        if not second then return open(parent,id,file,duration,paused,true) end
        return false
    end
    active={parent=parent,id=id,file=file,ext=ext,duration=duration,second=second,
            paused=paused,time=0,idle=0}
    if paused and PauseMovie then pcall(PauseMovie,parent,id,true) end
    return true
end

function V.start(parent,id,file,duration,paused)
    V.close()
    if not (PlayMovie and EndMovie and (GetMovieTime or GetMovieProgress)) then return false end
    return open(parent,id,file,duration,paused,false)
end

function V.pause(paused)
    local m=active
    if not m or m.paused==paused then return end
    m.paused=paused
    if PauseMovie then pcall(PauseMovie,m.parent,m.id,paused) end
end

local function clock(fn,m)
    if not fn then return end
    local ok,t=pcall(fn,m.parent,m.id)
    if ok and type(t)=="number" and t>=0 then return t end
end

-- Return seconds on the decoded timeline. Neither the loading interval nor
-- a paused game should advance the captions or skip the first frames.
function V.update(dt,checkProgress)
    local m=active
    if not m then return nil end
    if m.paused then return m.time end
    local t=clock(GetMovieTime,m)
    if not t then
        local progress=clock(GetMovieProgress,m)
        if progress and (progress<1 or m.time>0) then t=progress*m.duration end
    elseif checkProgress and t<=m.time and (m.progressClock or m.idle>.10) then
        -- Some Forts builds stop advancing the timestamp while normalized
        -- progress still moves. Reject stale completion from a prior clip.
        local fraction=clock(GetMovieProgress,m)
        if fraction and fraction<=1 then
            local pos=fraction*m.duration
            if pos>m.time and pos-m.time<m.idle+.25 then
                -- Follow this clock on every frame until timestamps recover.
                t,m.progressClock=pos,true
            end
        end
    elseif t>m.time then
        m.progressClock=nil
    end
    if t and t>m.time then
        m.time,m.idle=t,0
        suffix=m.ext
    else
        m.idle=m.idle+dt
    end
    -- A clip can report its final sample timestamp instead of its end time.
    -- Finish that frame normally, without the half-second stall timeout.
    if m.time>0 and m.duration-m.time<=.067 and m.idle+.00001>=m.duration-m.time then
        return m.duration
    end
    local limit=checkProgress and m.time>0 and 1.25 or .5
    if m.idle>limit then
        V.close()
        if m.time==0 and not m.second and open(m.parent,m.id,m.file,m.duration,false,true) then return 0 end
        if Log then pcall(Log,"[AC6 movie] stalled "..m.file.." at "..m.time) end
        return nil,m.idle
    end
    return math.min(m.time,m.duration)
end
AC6Video=V
