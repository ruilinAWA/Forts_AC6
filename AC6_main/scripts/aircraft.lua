-- Original Mirage and Thunderbolt airframes. The low-detail mesh is shared
-- between the orbit and the inspection bay. The full model is used by the
-- offline chase-layer renderer. Coordinates are metres, with +Z forward.
local jets={[1]=AC6Mesh}
local cos,sin,pi=math.cos,math.sin,math.pi
local skin,light,dark,slate,metal,black,glass,rim=1,2,3,4,5,6,7,8
local function build(which,full,store)
    local delta=which==2
    local bay=full=="bay"
    full=full==true
    return AC6Mesh.build(function(m,bind,joint,v,tri,q,loft,foil,fin)
        m.index=which
        m.mounts=AC6Flight.types[which].mounts
        m.range=delta and 18.9 or 19.55
        m.gearWidth=delta and 400 or 640
        m.doorHeight=delta and 1.89 or 2.02
        m.gearSpan=delta and 1.09 or 2.13
        m.gearZ=delta and -1.55 or -.37
        m.noseZ=delta and 3.96 or 4.68
        m.folder=delta and "mir/" or "a10/"
        local n=full and 16 or bay and 10 or 7
        local function round(z,y,r,c) return {z,y,r,r,r,c} end
        local function tube(x,y,z1,z2,r,c,cap)
            loft(full and 10 or 5,{round(z1,y,r),round(z2,y,r,c)},x,cap)
        end
        local function disk(x,y,z,r,c,front)
            local centre=v(x,y,z)
            local prev
            local steps=full and 24 or 9
            for i=0,steps do
                local a=i*2*pi/steps
                local p=v(x+r*cos(a),y+r*sin(a),z)
                if prev then
                    if front then tri(c,centre,prev,p) else tri(c,centre,p,prev) end
                end
                prev=p
            end
        end
        -- Long parts are split near the roots and nozzles for stable depth
        -- sorting at shallow angles. The bay uses these exact cross-sections.
        if delta then
            loft(n,{{-6.57,.01,.672,.68,.68},{-4.32,.04,.79,.86,.84,slate},
                {-1.36,.07,.8,1.07,.89,skin},{1.86,.14,.69,.92,.82,skin},
                {3.91,.12,.58,.63,.64,light},{5.34,.03,.452,.46,.48,slate},
                {7.24,-.105,.018,.02,.018,dark}},0)
            if full or bay then tube(0,-.105,7.16,7.76,.019,8,8) end
            bind("Hull","canopy")
            loft(full and 12 or bay and 10 or 6,{{1.42,.88,.16,.08,.12},{2.53,.85,.414,.563,.26,glass},
                {3.15,.81,.424,.631,.24,glass},{3.22,.8,.42,.624,.24,black},
                {4.35,.597,.32,.32,.21,glass},{4.85,.47,.21,.05,.16,8}},0)
            bind("Hull","nozzle")
            loft(full and 24 or 10,{round(-7.12,0,.542),round(-6.58,.01,.686,{metal,rim}),
                round(-6.4,.01,.682,dark)},0)
            loft(full and 24 or 10,{round(-6.76,0,.397),round(-7.12,0,.49,black),
                round(-7.125,0,.542,metal)},0)
            disk(0,0,-6.78,.41,9,false)
            m.burner=v(0,0,-7.14)
            bind("Hull","fin")
            fin(0,{{.62,.1,-5.73,.38},{1.14,-1.58,-5.72,.2}},slate)
            fin(0,{{1.06,-1.5,-4.44,.17},{3.67,-4.83,-5.48,.056}},skin)
            fin(0,{{3.66,-4.82,-5.49,.058},{3.78,-4.98,-5.52,.043}},13)
            if full then
                tube(0,3.78,-5.93,-4.69,.064,8,6)
                tube(0,1.005,-6.25,-3.74,.126,3,6)
            end
            m.beacon=v(0,3.85,-5.56)
            joint("Rudder",0,1.08,-4.42,"swept")
            fin(0,{{1.08,-4.40,-5.96,.085},{3.58,-5.48,-5.94,.034}},4)
        else
            loft(n,{{-8.02,.385,.18,.225,.197},{-6.23,.34,.389,.44,.395,slate},
                {-3.08,.21,.629,.76,.731,skin},{-.2,.14,.809,.913,1.03,slate},
                {3.19,.13,.85,.969,1.052,skin},{5.46,.06,.805,.833,.981,skin},
                {7.33,-.03,.618,.673,.742,light},{7.92,-.166,.291,.374,.423,slate}},0,dark)
            bind("Hull","canopy")
            loft(full and 12 or bay and 10 or 6,{{2.05,.928,.31,.174,.24},{3.39,1.04,.501,.54,.36,slate},
                {4.21,1.018,.488,.709,.27,glass},{5.04,.92,.454,.671,.237,glass},
                {5.12,.91,.449,.665,.237,black},{5.899,.797,.358,.24,.19,glass},
                {6.24,.66,.146,.09,.19,slate}},0)
            bind("Hull","gun")
            tube(0,-.51,7.49,8.242,.184,8,black)
            if full or bay then
                for i=1,7 do
                    local a=2*pi*i/7
                    tube(.11*cos(a),-.51+.11*sin(a),8.23,8.31,.034,metal,black)
                end
                tube(.36,.26,6.67,8.34,.035,metal,black)
                tube(0,.69,-7.62,-6.56,.096,slate,metal)
            end
            m.beacon=v(0,.77,-6.88)
        end
        for s=-1,1,2 do
            local function p(x,y,z) return v(x*s,y,z) end
            local function wing(rows,c)
                if full or bay then foil(s,rows,c or skin,dark,light)
                else
                    for j=2,#rows do
                        local a,b=rows[j-1],rows[j]
                        q(c or skin,p(a[1],a[2],a[3]),p(b[1],b[2],b[3]),p(b[1],b[2],b[4]),p(a[1],a[2],a[4]),true)
                    end
                end
            end
            bind("Hull","wing")
            if delta then
                wing({{.515,-.214,2.83,-4.72,.22},{1.42,-.156,1.39,-4.40,.169},
                    {3.8,-.104,-2.29,-4.13,.094},{4.57,-.11,-3.26,-4.04,.038}})
                m.lights[s]=p(4.575,-.067,-3.68)
                bind("Hull","intake")
                loft(full and 10 or 6,{{-2.67,-.056,.256,.346,.321},{.43,.02,.548,.683,.515,slate},
                    {2.41,.065,.493,.616,.58,light},{2.433,.06,.425,.522,.492,rim}},s*.761,black)
                loft(full and 10 or 5,{round(2.39,.12,.316),round(3.06,.12,.016,slate)},s*.70)
                if full then
                    tube(s*4.53,-.114,-4.42,-3.02,.055,slate,metal)
                    tube(s*1.439,-.12,-5.32,-4.02,.054,rim,dark)
                    q(3,p(.87,.013,.31),p(1.201,.24,1.9),p(1.008,.22,2.38),p(.89,.02,1.93),true)
                    -- Two-tone outer camouflage and the wing's service strip.
                    q(4,p(1.57,.024,.66),p(3.57,-.031,-2.51),p(3.05,.018,-2.99),p(1.85,.046,-2.1),true)
                    q(2,p(3.83,-.058,-2.86),p(4.44,-.089,-3.46),p(4.39,-.08,-3.6),p(3.82,-.035,-3.13),true)
                end
                bind("Hull","wing")
                joint("Stabilator"..s,0,-.16,-4.36,"x")
                wing({{.889,-.178,-4.48,-5.44,.071},{2.52,-.144,-4.19,-5.19,.061}},slate)
                joint("Flaperon"..s,0,-.13,-4.16,"x")
                wing({{2.53,-.145,-4.21,-5.18,.057},{4.47,-.115,-4.0,-4.85,.043}},slate)
            else
                wing({{.56,-.17,1.43,-1.23,.247},{2.84,-.152,1.38,-1.22,.23},
                    {5.98,.001,1.053,-1.24,.145},{8.39,.18,.782,-1.21,.1},
                    {8.74,.204,.541,-1.044,.06}})
                fin(8.68*s,{{-.12,.42,-.68,.044},{.32,.49,-1.079,.055}},dark)
                m.lights[s]=p(8.71,.255,.155)
                bind("Hull","sponson")
                loft(full and 12 or 5,{{-1.92,-.234,.135,.21,.16},{-.76,-.239,.414,.353,.422,slate},
                    {1.62,-.208,.416,.381,.396,skin},{2.16,-.194,.078,.079,.118,light}},2.574*s)
                bind("Hull","tail")
                wing({{.135,.48,-5.84,-7.22,.14},{3.27,.49,-6.16,-7.18,.092}},skin)
                bind("Hull","fin")
                fin(3.23*s,{{-.338,-6.52,-7.24,.058},{.46,-6.02,-7.31,.112},
                    {2.93,-6.457,-7.44,.059}},skin)
                fin(3.23*s,{{2.93,-6.46,-7.463,.058},{3.04,-6.56,-7.48,.049}},13)
                joint("Rudder"..s,3.23*s,.41,-7.24,"y")
                fin(3.23*s,{{-.29,-7.23,-7.67,.038},{2.88,-7.42,-7.89,.035}},slate)
                bind("Hull","engine")
                wing({{.38,.60,-2.84,-5.22,.19},{1.81,.98,-2.26,-5.18,.14}},dark)
                local x=s*1.695
                loft(full and 20 or bay and 12 or 8,{round(-5.772,1.19,.48),round(-5.45,1.19,.632,8),
                    round(-4.91,1.19,.81,slate),round(-2.28,1.19,.892,skin),
                    round(-2.075,1.19,.854,light),round(-2.07,1.19,.743,rim)},x)
                disk(x,1.19,-2.13,.76,black,true)
                disk(x,1.19,-5.781,.488,black,false)
                if full or bay then
                    loft(20,{round(-5.79,1.19,.492),round(-5.33,1.19,.56,8)},x)
                    tube(x,1.19,-5.94,-5.53,.22,metal,black)
                    disk(x,1.19,-5.95,.124,8,false)
                    tube(x,1.19,-2.14,-2.056,.207,8,dark)
                    for j=0,23 do
                        local a=j*pi/12
                        tri(rim,v(x+.19*cos(a),1.19+.19*sin(a),-2.11),
                            v(x+.72*cos(a),1.19+.72*sin(a),-2.11),
                            v(x+.72*cos(a+.12),1.19+.72*sin(a+.12),-2.11),true)
                    end
                    tube(s*3.23,3.044,-7.73,-6.52,.034,light,black)
                    wing({{2.9,.037,.22,-.39,.016},{5.77,.141,-.25,-.94,.016}},slate)
                end
                bind("Hull","tail")
                joint("Stabilator"..s,0,.48,-7.135,"x")
                wing({{.32,.49,-7.15,-7.93,.064},{3.18,.49,-7.13,-7.794,.054}},slate)
                bind("Hull","wing")
                joint("Flaperon"..s,0,.092,-1.2,"x")
                wing({{2.98,-.122,-1.17,-1.93,.046},{5.88,.014,-1.17,-1.74,.043},
                    {8.38,.18,-1.17,-1.62,.03}},slate)
            end
            -- Delta spoilers and the Thunderbolt's clamshell airbrakes.
            bind("Hull","brake")
            for dir=-1,1,2 do
                local x0,x1=delta and 1.62 or 6.1,delta and 2.44 or 8.275
                local y0,y1=delta and -.018 or .073,delta and -.028 or .195
                local z=delta and -1.53 or -1.20
                local h=dir*(delta and .121 or .046)
                joint("Brake"..s.."_"..dir,0,y0,z,"x")
                local a,b=p(x0,y0+h,z),p(x1,y1+h,z)
                local c,d=p(x1,y1+h,z-.539),p(x0,y0+h,z-.663)
                -- Mirroring the left surface also reverses its winding.
                -- In the bay the panels are closed. Only the outer skin faces out.
                if dir==s then q(slate,a,b,c,d,not bay)
                else q(slate,a,d,c,b,not bay) end
            end
        end
        for i,pos in ipairs(m.mounts) do
            bind("Hull","store")
            local x,y,z=pos.x,pos.y,pos.z
            local top=delta and -.135 or .025
            q(dark,v(x,y,z+.6),v(x,top,z+.82),v(x,top,z-.53),v(x,y,z-.45),true)
            if not full then
                m.stores[i]={v(x,y,z-1.47),v(x,y,z+1.48),section="store",mount=i,id=4000+i}
            else
                local code=i<=2 and "MSSL" or store or "XMA4"
                local first=#m.faces+1
                local bomb=code=="GPB" or code=="FAEB" or code=="SFFS"
                local pod=code=="RCL"
                local r=pod and AC6Flight.rocketRadius or code=="FAEB" and .30 or bomb and .194 or code=="LASM" and .182 or code=="XAGM" and .13 or .084
                local length=pod and 1.02 or code=="LASM" and 1.87 or bomb and 1.24 or 1.47
                local function row(h,s,c) return round(z+h*length,y,r*s,c) end
                local col=bomb and 14 or 12
                if pod then
                    for _,offset in ipairs(AC6Flight.rocketTubes) do
                        local u=x+offset[1]
                        y=pos.y+offset[2]
                        loft(16,{row(-1,1),row(-.89,1,metal),row(-.55,1,dark),
                            row(-.49,1,13),row(.91,1,slate),row(1,1,metal)},u,rim)
                        for j=0,6 do
                            local a=j*pi/3
                            local off=j==0 and 0 or .109
                            disk(u+off*cos(a),y+off*sin(a),z-length-.012,.042,black,false)
                        end
                    end
                else
                    loft(12,{row(-1,.73),row(-.73,1,col),row(-.59,1,13),
                        row(.65,1,col),row(1,.22,col)},x,rim)
                    for j=0,3 do
                        local a=pi*(j+.5)*.5
                        local function f(u,h) return v(x+u*cos(a),y+u*sin(a),z+h*length) end
                        q(bomb and 14 or rim,f(r*.84,-.505),f(r+.14,-.844),f(r+.14,-1),f(r*.66,-1),true)
                    end
                end
                for k=first,#m.faces do m.faces[k].mount=i end
            end
        end
        if not delta and not full and not bay then AC6Mesh.rocketBanks(m,v,3) end
    end)
end

jets.build=build
jets[2],jets[3]=build(2),build(3)
AC6Airframes=jets
