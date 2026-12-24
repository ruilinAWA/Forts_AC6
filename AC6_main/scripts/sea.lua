-- A smooth horizon under finite wave patches on the Y=0 plane.
-- Sky and water share a signed elevation ramp. All fine detail has
-- fixed world anchors so the camera translation produces optical flow.
local D=AC6Draw
local abs,min,max,floor,sqrt=math.abs,math.min,math.max,math.floor,math.sqrt
local function round(v) return floor(v+.5) end
local white=Colour(255,255,255,255)
local deep=Colour(34,57,72,255)
local blue=Colour(30,69,115,255)
local air,swell={},{}
for j=0,127 do air[j]=D.texture("bay/sea/air"..j) end
for i=0,3 do
    for j=0,1 do
        for k=0,35 do
            swell[i*72+j*36+k]=D.texture("bay/sea/swell"..i.."_"..j.."_"..k)
        end
    end
end
local crest={}
for k=0,71 do crest[k]=D.texture("bay/sea/crest"..floor(k/36).."_"..(k%36)) end
local ramp={}
for i=0,14 do ramp[i]=1.8/1.65^i end
function D.horizon(p,style)
    local a,b=-p.ry,p.uy
    local vertical=abs(b)>abs(a)
    if vertical then a,b=b,a end
    -- Fit the horizon without giant, almost edge-on controls. The outer
    -- part of the gradient is constant so a solid can cover any overhang.
    local unit=max(D.h,D.w/1.8)
    local fill=p.fy<0 and (style and style.below or deep) or (style and style.zenith or blue)
    if abs(a)<.0001 then
        D.sprite(1,0,0,D.w,D.h,-34,fill)
        return
    end
    local offset=p.fy*D.focal/a
    local ratio=abs(b/a)
    local idx=0
    while idx<14 and ratio*1.8<=ramp[idx+1] do idx=idx+1 end
    if ratio<.00058 then idx=15 end
    local major=3*unit
    local minor=idx==15 and 1.8*unit or ramp[idx]*unit/ratio
    local w,h=round(vertical and minor or major),round(vertical and major or minor)
    local x=round(D.cx-w*.5+(vertical and 0 or offset))
    local y=round(D.cy-h*.5+(vertical and offset or 0))
    if x>0 or y>0 or x+w<D.w or y+h<D.h then
        D.sprite(1,0,0,D.w,D.h,-34,fill)
    end
    local kind=(style and style.sky or air)[8*idx+(vertical and 4 or 0)+(a<0 and 1 or 0)+(b<0 and 2 or 0)]
    D.sprite(kind,x,y,w,h,-34,white)
end

-- Deterministic, jittered wave centres. A cell is reused only outside
-- its visibility radius. All detail levels use the same grid in both views.
local offsets={}
local seed=53451
local function random()
    seed=(seed*251+97)%65521
    return seed/65521
end
for i=0,255 do
    offsets[i]={.12+.76*random(),.12+.76*random(),floor(random()*4),.91+random()*.18,random(),random()}
end
local sizes={4.5,13.5,40.5,121.5,364.5,1093.5,3280.5}
local alpha={}
for i=1,32 do alpha[i]=Colour(255,255,255,round(i*255/32)) end
-- Fixed 9-25 unit whitecaps. Project the wind tangent as well as the
-- position. Foreshortening is important in a low pass along their length.
local function breakers(p,low,land)
    local y,f=p.y,D.focal
    if y>300 then return end
    local grid=92
    local gx,gz=p.x/grid,p.z/grid
    local reach=low and 345 or 420
    local ix,iz=floor(gx),floor(gz)
    for j=iz-7,iz+7 do
        local row=(j%16)*16
        for i=ix-7,ix+7 do
            local o=offsets[row+i%16]
            local x,z=(i-gx+o[1])*grid,(j-gz+o[2])*grid
            local d=x*p.fx-y*p.fy+z*p.fz
            local limit=(i%2==0 and j%2==0) and reach+190 or reach
            local dist2=x*x+y*y+z*z
            if d>20 and dist2<limit*limit then
                local u=x*p.rx-y*p.ry+z*p.rz
                local v=x*p.ux-y*p.uy+z*p.uz
                if abs(u)<d*D.cx/f+14 and abs(v)<d*.56+14
                  and not (land and land(p.x+x,p.z+z,14)) then
                    local tx,tz=o[5]-.5,.75+o[6]*.25
                    if o[3]%2==0 then tx,tz=tz,-tx end
                    local m=(tx*p.fx+tz*p.fz)/d
                    local a,b=tx*p.rx+tz*p.rz-u*m,v*m-tx*p.ux-tz*p.uz
                    local k=f/d
                    local size=round(k*(9+16*o[6])*sqrt(a*a+b*b))
                    local t=round(20*min(1,(limit-sqrt(dist2))/125,(d-20)/46,y*12/d,(300-y)/140))
                    if t>0 and size>4 then
                        local angle=round(math.atan2(b,a)*36/math.pi)%36
                        D.sprite(crest[angle+36*(o[3]%2)],round(D.cx+u*k-size*.5),
                            round(D.cy-v*k-size*.5),size,size,-36,alpha[t])
                    end
                end
            end
        end
    end
end
local function waves(p,low,land,room,bends)
    local y,f=p.y,D.focal
    if y<=0 or p.fy>sqrt((D.cx/f)^2+.32)*sqrt(max(0,1-p.fy*p.fy)) then return end
    local angle=math.atan2(p.ry,p.uy)
    if abs(p.fy)>.94 then angle=math.atan2(-p.ux,p.rx) end
    local step=round(angle*36/math.pi)%36
    local s=math.sin(step*math.pi/36)^2
    local c=1-s
    local halfX,halfY=D.cx/f,(D.h-D.cy)/f
    if bends then
        -- Preserve detail along thin channels even at steep viewing angles.
        -- The same swell sprites and roll quantisation are used offshore.
        local reach=low and 3100 or 4400
        for _,bend in ipairs(bends) do
            for j=1,#bend do
                local patch=bend[j]
                local x,z,r=patch[1]-p.x,patch[2]-p.z,patch[3]
                local d=x*p.fx-y*p.fy+z*p.fz
                if d>r*1.4 and d<reach then
                    local u=x*p.rx-y*p.ry+z*p.rz
                    local v=x*p.ux-y*p.uy+z*p.uz
                    local q=min(1,y/d)
                    local k=round(30*min(1,(d/r-1.4)*.7,(reach-d)/1200,
                        (q-.035)*5,750/y,(4200-y)/1200))
                    if k>1 and abs(u)<d*halfX+r and abs(v)<d*halfY+r then
                        local w,b=r*sqrt(c+s*q*q),r*sqrt(s+c*q*q)
                        local tex=swell[patch[4]*72+(q>.46 and 36 or 0)+step]
                        D.sprite(tex,round(D.cx+(u-w)*f/d),round(D.cy-(v+b)*f/d),
                            round(2*w*f/d),round(2*b*f/d),-35,alpha[k])
                    end
                end
            end
        end
    end
    for level=1,#sizes do
        local size=sizes[level]
        local h=y/size
        if h<4.1 and h>.23 and y<4200 then
            local gx,gz=p.x/size,p.z/size
            local ix,iz=floor(gx),floor(gz)
            local radius=low and 3.45 or 4.05
            local bound=math.ceil(radius)
            local light=min(1,(h-.23)*2.3)*min(1,400/y,(4200-y)/1300)
            for j=iz-bound,iz+bound do
                local row=(j%16)*16
                for i=ix-bound,ix+bound do
                    local o=offsets[row+(i+level*5)%16]
                    local x,z=i-gx+o[1],j-gz+o[2]
                    local d=x*p.fx-h*p.fy+z*p.fz
                    if d>1.28 and x*x+z*z+h*h<radius*radius then
                        local u=x*p.rx-h*p.ry+z*p.rz
                        local v=x*p.ux-h*p.uy+z*p.uz
                        local q=h/d
                        if q>.046 and abs(u)<d*halfX+1.35 and abs(v)<d*halfY+1.35 then
                            local rx=min(1.28,1.24*o[4])
                            local ry=min(.98,q)
                            local w=2*rx*sqrt(c+s*ry*ry)
                            local b=2*rx*sqrt(s+c*ry*ry)
                            if abs(u)<d*halfX+w*.5 and abs(v)<d*halfY+b*.5 then
                                local a=min(1,(d-1.28)*1.8,(radius-sqrt(x*x+z*z+h*h))*1.45,(q-.046)*5)
                                local k=round(32*light*a)
                                if k>1 and room then
                                    -- Same optical flow as offshore. Narrow the footprint
                                    -- at a bank instead of stamping ripples across land.
                                    local r=room(p.x+x*size,p.z+z*size)
                                    local fit=min(1,r/(size*rx*1.15))
                                    w,b=w*fit,b*fit
                                    k=round(k*min(1,fit*3))
                                end
                                if k>1 and not (land and land(p.x+x*size,p.z+z*size,size)) then
                                    local n=level>4 and 2+o[3]%2 or o[3]
                                    local tex=swell[n*72+(ry>.46 and 36 or 0)+step]
                                    local scale=f/d
                                    D.sprite(tex,round(D.cx+(u-w*.5)*scale),round(D.cy-(v+b*.5)*scale),
                                        round(w*scale),round(b*scale),-35,alpha[k])
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end
-- Sample the same water stops as tools/sea.py's elevation ramp for
-- river faces drawn over the mainland. Cache all tints at load time.
local stops={{0,110,139,158},{.027,89,116,136},{.082,73,99,119},
    {.19,56,81,101},{.37,43,68,86},{.56,34,57,72}}
local shades={}
for i=0,112 do
    local q=i/200
    for j=2,#stops do
        local a,b=stops[j-1],stops[j]
        if q<=b[1] then
            local t=(q-a[1])/(b[1]-a[1])
            shades[i]=Colour(round(a[2]+(b[2]-a[2])*t),round(a[3]+(b[3]-a[3])*t),
                round(a[4]+(b[4]-a[4])*t),255)
            break
        end
    end
end
function D.waterTint(p,dx,dz,near)
    local depth=max(1,dx*p.fx+dz*p.fz-p.y*p.fy)
    local q=p.y*D.focal/(max(D.h,D.w/1.8)*depth)
    -- Each bend can extend from the foreground to the horizon. Keep a
    -- common base for adjacent faces so the joints do not form bands.
    if near then q=.36+.22*min(.56,q)
    else q=.36*min(1,5400/depth)+.22*min(.56,q) end
    return shades[max(0,min(112,round(200*q)))]
end
function D.riverSurface(p,low,room,bank,bends)
    waves(p,low,nil,room,bends)
    breakers(p,low,bank)
end
function D.sea(p,low,land)
    D.horizon(p)
    waves(p,low,land)
    breakers(p,low,land)
end
