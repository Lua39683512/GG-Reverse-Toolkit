gg.showUiButton()--调用图片res/drawable/ic_ui_button_24dp.png
local addressFormat=1
local Selected=nil
local TypeNames={[gg.TYPE_DWORD]="D",[gg.TYPE_FLOAT]="F",[gg.TYPE_DOUBLE]="E",[gg.TYPE_QWORD]="Q",[gg.TYPE_WORD]="W",[gg.TYPE_BYTE]="B",[gg.TYPE_XOR]="X"}
local function TypeName(f)return TypeNames[f]or"?"end
local Config={listTypes={{gg.TYPE_DWORD,"D"},{gg.TYPE_FLOAT,"F"},{gg.TYPE_DOUBLE,"E"},{gg.TYPE_WORD,"W"},{gg.TYPE_BYTE,"B"},{gg.TYPE_QWORD,"Q"},{gg.TYPE_XOR,"X"}},
DataType={D=true,F=true,E=true,Q=true,W=true,B=true,X=true},
format=1,distance=5000,path="/sdcard/",name="特征",file="/sdcard/特征",step=4,noComma=true,blacklist=""}--保存HS2的输入
local CompareConfig={file1="/sdcard",file2="/sdcard",name="对比结果",path="/sdcard",ignore="",onlySameTypes=true}--保存HS1和BS6的输入
local ListConfig={showState=false,showValues=false,maxCount=100,syncTypes="h,r,S,J,A,T,A8,D,F,E,W,B,Q,X"}--保存HS10的输入
local FilterConfig={searchValue="",conditions="",replace=true,floatThreshold=0.001,useF=true,useE=true}--保存HS13的输入
local BaseConfig={depth=1,maxOffset=65535,limit=1000000,offsetFormat=10,outputPath="/sdcard/",outputName="基址",output="/sdcard/基址",fullModulePath=false,restoreResults=false,writeDepth=false,showTime=false}--保存HS14的输入
local BaseAddress={search="",switch=true,type="F"}
----------------------------------------------------------------------------------------------------------------
local function FormatListValue(value)
if value==nil then return"?"end
local s=tostring(value)
local sign,integer,tail=s:match("^([+-]?)(%d+)(.*)$")
if integer and tail:match("^[%.%dEe%+%-]*$")then integer=integer:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")s=sign..integer..tail end return s end
local function MakeSelectedMap(items)
local selected={}
if type(items)~="table"then return selected end
for _,v in ipairs(items)do
if v.address~=nil then
if v.flags~=nil then selected[tostring(v.address)..":"..tostring(v.flags)]=true else selected[tostring(v.address)]=true end end end return selected end
local function IsListSelected(selected,v)
if v.flags~=nil then return selected[tostring(v.address)..":"..tostring(v.flags)]==true end return selected[tostring(v.address)]==true end
----------------------------------------------------------------------------------------------------------------
local function ParseFeatureBlacklist(text)--解析特征扫描黑名单
local result={A={},D={},F={},E={},W={},B={},Q={},X={}}
local validTypes={A=true,D=true,F=true,E=true,W=true,B=true,Q=true,X=true}
for part in(tostring(text or"")..";"):gmatch("(.-);")do
part=part:match("^%s*(.-)%s*$")
if part~=""then
local typ=part:sub(-1):upper()
local value=part:sub(1,-2):match("^%s*(.-)%s*$"):gsub(",","")
local number=tonumber(value)
if not validTypes[typ]or value==""or number==nil then return nil,"无效的黑名单项目:"..part end
result[typ][number]=true end end
return result end
local function IsFeatureBlacklisted(value,typ,blacklist)--判断数值是否命中黑名单
local number=tonumber(value)
if number==nil then return false end
return blacklist.A[number]==true or blacklist[typ][number]==true end
----------------------------------------------------------------------------------------------------------------
local function GetDetailedValues(items)
local detailed={}
local batchSize=999
local typeCount=#Config.listTypes
if typeCount==0 then return nil,"没有可读取的数据类型"end
for first=1,#items,batchSize do
local last=math.min(first+batchSize-1,#items)
local request={}
for i=first,last do
for _,t in ipairs(Config.listTypes)do
request[#request+1]={address=items[i].address,flags=t[1]}end end
local ok,values=pcall(gg.getValues,request)--批量读取
if not ok then return nil,"读取调用失败:\n"..tostring(values)end
if type(values)~="table"then return nil,"读取结果不是有效列表"end
if #values~=#request then return nil,"读取数量不匹配\n预期:"..#request.."\n实际:"..#values end
for i=first,last do--处理读取结果
local line={}
local base=(i-first)*typeCount
for j,t in ipairs(Config.listTypes)do
local v=values[base+j]
if type(v)~="table"or v.value==nil then return nil,"读取数据无效\n地址:"..string.format("%X",items[i].address).."\n类型:"..t[2]end
line[#line+1]=FormatListValue(v.value)..t[2]end
detailed[i]=table.concat(line,"; ")end end return detailed end
----------------------------------------------------------------------------------------------------------------
local SyncTypeInfo={
h={code="h",kind="hex",flags=gg.TYPE_QWORD},
r={code="r",kind="hex",flags=gg.TYPE_QWORD},
S={code="S",kind="string",flags=gg.TYPE_BYTE},
J={code="J",kind="utf16",flags=gg.TYPE_WORD},
A={code="A",kind="asm",flags=gg.TYPE_DWORD,asm=gg.ASM_ARM},
T={code="T",kind="asm",flags=gg.TYPE_DWORD,asm=gg.ASM_THUMB},
A8={code="A8",kind="asm",flags=gg.TYPE_DWORD,asm=gg.ASM_ARM64},
D={code="D",kind="number",flags=gg.TYPE_DWORD},
F={code="F",kind="number",flags=gg.TYPE_FLOAT},
E={code="E",kind="number",flags=gg.TYPE_DOUBLE},
W={code="W",kind="number",flags=gg.TYPE_WORD},
B={code="B",kind="number",flags=gg.TYPE_BYTE},
Q={code="Q",kind="number",flags=gg.TYPE_QWORD},
X={code="X",kind="number",flags=gg.TYPE_XOR}}
local function ParseSyncTypes(text)
local result={}
local seen={}
local function AddType(code)
local info=SyncTypeInfo[code]
if not info then return false end
if not seen[code]then seen[code]=true result[#result+1]=info end return true end
for part in(tostring(text or"")..","):gmatch("(.-),")do
part=part:match("^%s*(.-)%s*$")
if part~=""and not AddType(part)then return nil,"未知的数据格式:"..part end end
if #result==0 then return nil,"至少需要填写一种数据格式"end return result end
--==============================================================
function SM(title,data,isMain)--增加一个函数"SM"用于优化菜单
local menu={}
for i,v in ipairs(data)do
menu[i]=v[1]end
if not isMain then menu[#menu+1]="回到主页"end--除了末尾有"true"以外的所有菜单末尾添加回到主页这个功能
local s=gg.choice(menu,"",title)
if s then
if s<=#data then data[s][2]()else Main0()end end end--点击回到主页这个功能后回到Main0()
--==============================================================
    function Main0()
SM("",{
{"数值选择",Main2},
{"对比",Main3},
{"特征",Main1},
{"基址",Main4},
{"更新日志",HS9},
{"退出",HS0}
},true)end
    function Main2()
SM("",{
{"搜索列表",HS3},
{"保存列表",HS4},
{"同步列表",HS18},
{"地址",HS5},
{"设置",HS10}
})end
    function HS3()
local n=gg.getResultsCount()
if n==0 then gg.alert("搜索列表为空")return end
local limit=math.min(n,ListConfig.maxCount)
local selected={}
if ListConfig.showState then selected=MakeSelectedMap(gg.getSelectedResults())end
local r=gg.getResults(limit)
local ranges=gg.getValuesRange(r)
if type(ranges)~="table"then ranges={}end
local detailed
if ListConfig.showValues then
local err
detailed,err=GetDetailedValues(r)
if not detailed then gg.alert("读取详细数值失败:\n"..tostring(err))return end end
local list={}
for i,v in ipairs(r)do
local prefix=ListConfig.showState and(IsListSelected(selected,v)and"☑"or"☐")or""
local value=ListConfig.showValues and detailed[i]or FormatListValue(v.value)
local valueType=ListConfig.showValues and""or("    "..TypeName(v.flags))
list[i]=prefix..string.format("%X    %s%s    %s",v.address,value,valueType,ranges[i]or"?")end
local s=gg.choice(list,nil,"")
if not s then return end Selected=r[s]end
    function HS4()
local selected={}
if ListConfig.showState then selected=MakeSelectedMap(gg.getSelectedListItems())end
local all=gg.getListItems()
if type(all)~="table"or #all==0 then gg.alert("保存列表为空")return end
local count=math.min(#all,ListConfig.maxCount)
local r={}
for i=1,count do r[i]=all[i]end
local ranges=gg.getValuesRange(r)
if type(ranges)~="table"then ranges={}end
local detailed
if ListConfig.showValues then
local err
detailed,err=GetDetailedValues(r)
if not detailed then gg.alert("读取详细数值失败:\n"..tostring(err))return end end
local list={}
for i,v in ipairs(r)do
local prefix=""
if ListConfig.showState then prefix=(IsListSelected(selected,v)and"☑"or"☐")..tostring(v.freeze==true).."  "end
local namePrefix=(v.name and v.name~="")and(v.name.."    ")or""
local value=ListConfig.showValues and detailed[i]or FormatListValue(v.value)
local valueType=ListConfig.showValues and""or("    "..TypeName(v.flags))
list[i]=prefix..namePrefix..string.format("%X    %s%s    %s",v.address,value,valueType,ranges[i]or"?")end
local s=gg.choice(list,nil,"")
if not s then return end Selected=r[s]end
    function HS18()
local ok,selectedAddresses=pcall(gg.getSelectedElements)
if not ok or type(selectedAddresses)~="table"then gg.alert("读取内存编辑器选中地址失败:\n"..tostring(selectedAddresses))return end
if #selectedAddresses==0 then gg.alert("请在内存编辑器中选中至少1个地址")return end
local types,err=ParseSyncTypes(ListConfig.syncTypes)
if not types then gg.alert("同步列表格式错误:\n"..tostring(err))return end
local maxCount=tonumber(ListConfig.maxCount)
maxCount=math.floor(maxCount)
local centerAddress
if #selectedAddresses==1 then
local address=selectedAddresses[1]
if type(address)~="number"then gg.alert("选中地址存在无效数据")return end
centerAddress=math.floor(address/4+0.5)*4 else
local sum=0
for i,address in ipairs(selectedAddresses)do
if type(address)~="number"then gg.alert("选中地址存在无效数据:\n第"..i.."条")return end
sum=sum+address end
local average=sum/#selectedAddresses centerAddress=math.floor(average/4+0.5)*4 end
if type(centerAddress)~="number"then gg.alert("无法计算读取中心地址")return end
local count=maxCount
local beforeCount=math.floor((count-1)/2)
local startAddress=centerAddress-beforeCount*4
local addresses={}
for i=1,count do
addresses[i]=startAddress+(i-1)*4 end
local selectedMap={}
if ListConfig.showState then
for _,address in ipairs(selectedAddresses)do
selectedMap[address]=true end end
local rangeAddresses={}
for i=1,count do
if type(addresses[i])~="number"then gg.alert("存在无效地址:\n第"..i.."条")return end
rangeAddresses[i]=addresses[i]end
local rangesOK,ranges=pcall(gg.getValuesRange,rangeAddresses)
if not rangesOK or type(ranges)~="table"then ranges={}end
local function EncodeUTF8(n)
if n<=0x7F then return string.char(n)
elseif n<=0x7FF then return string.char(0xC0+math.floor(n/64),0x80+n%64)
elseif n<=0xFFFF then return string.char(0xE0+math.floor(n/4096),0x80+math.floor(n/64)%64,0x80+n%64)
else return string.char(0xF0+math.floor(n/262144),0x80+math.floor(n/4096)%64,0x80+math.floor(n/64)%64,0x80+n%64)end end
local list={}
local r={}
local addressBatchSize=100
local readBatchSize=999
local stringLength=8
local utf16Length=16
for first=1,count,addressBatchSize do
local last=math.min(first+addressBatchSize-1,count)
local request={}
local requestMap={}
local function AddRead(address,flags)
local key=tostring(address)..":"..tostring(flags)
local index=requestMap[key]
if not index then index=#request+1 request[index]={address=address,flags=flags}requestMap[key]=index end return index end
for i=first,last do
local address=addresses[i]
local item={address=address,flags=types[1].flags,syncType=types[1].code,syncValues={},_reads={}}r[i]=item
for _,v in ipairs(types)do
if v.kind=="hex"then
local indexes={}
for n=0,7 do
indexes[#indexes+1]=AddRead(address+n,gg.TYPE_BYTE)end
item._reads[v.code]=indexes
elseif v.kind=="string"then
local indexes={}
for n=0,stringLength-1 do
indexes[#indexes+1]=AddRead(address+n,gg.TYPE_BYTE)end
item._reads[v.code]=indexes
elseif v.kind=="utf16"then
local indexes={}
for n=0,utf16Length-1 do
indexes[#indexes+1]=AddRead(address+n*2,gg.TYPE_WORD)end
item._reads[v.code]=indexes else item._reads[v.code]=AddRead(address,v.flags)end end end
local readValues={}
for start=1,#request,readBatchSize do
local finish=math.min(start+readBatchSize-1,#request)
local batch={}
for i=start,finish do batch[#batch+1]=request[i]end
local readOK,values=pcall(gg.getValues,batch)
if not readOK or type(values)~="table"then gg.alert("同步列表读取数值失败:\n位置:"..start.."-"..finish.."\n"..tostring(values))return end
for i=1,#batch do
local v=values[i]
readValues[start+i-1]=type(v)=="table"and v.value or nil end end
local function ReadStringExpression(indexes)
local chars={}
for _,index in ipairs(indexes)do
local n=tonumber(readValues[index])
if n==nil then return"读取失败"end
n=math.floor(n)%256
if n>=32 and n<=126 then
local c=string.char(n)
if c=="'"or c=="\\"then c="\\"..c end
chars[#chars+1]=c else chars[#chars+1]="."end end return"'"..table.concat(chars).."'"end
local function ReadUTF16(indexes)
local words={}
local readAny=false
for _,index in ipairs(indexes)do
local n=tonumber(readValues[index])
if n==nil then
if not readAny then return "读取失败"end break end
readAny=true
n=math.floor(n)%65536
if n==0 then break end
words[#words+1]=n end
local chars={}
local i=1
while i<=#words do
local n=words[i]
if n>=0xD800 and n<=0xDBFF then
local low=words[i+1]
if low and low>=0xDC00 and low<=0xDFFF then n=0x10000+(n-0xD800)*1024+(low-0xDC00)i=i+1 else n=0xFFFD end
elseif n>=0xDC00 and n<=0xDFFF then n=0xFFFD end
chars[#chars+1]=EncodeUTF8(n)i=i+1 end
return string.format("%q",table.concat(chars))end
local function FormatHex(indexes,code)
local bytes={}
for _,index in ipairs(indexes)do
local n=tonumber(readValues[index])
if n==nil then return"读取失败"end
bytes[#bytes+1]=string.format("%02X",math.floor(n)%256)end
if code=="r"then
local reversed={}
for i=#bytes,1,-1 do
reversed[#reversed+1]=bytes[i]end
bytes=reversed end return table.concat(bytes)..code end
for i=first,last do
local item=r[i]
local parts={}
local firstRaw
local firstDisplay
for j,v in ipairs(types)do
local indexes=item._reads[v.code]
local raw
local display
if v.kind=="hex"then display=FormatHex(indexes,v.code)
elseif v.kind=="string"then display=ReadStringExpression(indexes)
elseif v.kind=="utf16"then display=ReadUTF16(indexes)
else raw=readValues[indexes]
if raw==nil then display="读取失败"
elseif v.kind=="asm"then
local opcode=tonumber(raw)
if opcode and opcode<0 then opcode=opcode+4294967296 end
local disasmOK,result=false,nil
if opcode then disasmOK,result=pcall(gg.disasm,v.asm,item.address,opcode)end
display=disasmOK and tostring(result)or"反汇编失败"
elseif v.kind=="number"then display=FormatListValue(raw)..v.code else display=tostring(raw)end end
if j==1 then
firstRaw=raw
firstDisplay=display
item.flags=v.flags
item.syncType=v.code end
item.syncValues[v.code]=display
parts[#parts+1]=display end
item.value=(types[1].kind=="string"or types[1].kind=="utf16")and firstDisplay or(firstRaw~=nil and firstRaw or firstDisplay)
item.displayValue=firstDisplay
item.range=ranges[i]or"?"
item._reads=nil
local prefix=""
if ListConfig.showState then
local checked=selectedMap[item.address]==true
prefix=(checked and"☑"or"☐").."  "end
list[i]=prefix..string.format("%X    %s    %s",item.address,table.concat(parts,";  "),item.range)end end
local s=gg.choice(list,nil,"")
if not s then return end
Selected=r[s]end
    function HS5()
local a=gg.prompt({""},{},{""})
if not a then return end
local address
if addressFormat==1 then address=tonumber(a[1],16)else
local s=a[1]:gsub("^0[xX]","")
address=tonumber(s,10)end
if not address then gg.alert("格式错误")HS5()return end
Selected={address=address}end
     function HS10()
local a=gg.prompt(
{"显示勾选与冻结状态","数值详细显示","列表读取数量≤","地址进制","同步列表读取的数值格式"},
{ListConfig.showState,ListConfig.showValues,tostring(ListConfig.maxCount),addressFormat==1 and 16 or 10,ListConfig.syncTypes},
{"checkbox","checkbox","","",""})
if not a then return end
local maxCount=tonumber(a[3])
if not maxCount or maxCount<1 or maxCount%1~=0 then gg.alert("列表读取数量必须是大于0的整数")return end
local radix=tonumber(a[4])
if radix~=16 and radix~=10 then gg.alert("地址进制只能是10或16")HS10()return end
if not a[5]or a[5]==""then gg.alert("同步列表读取的数值格式不可为空")HS10()return end
local syncTypes,err=ParseSyncTypes(a[5])
if not syncTypes then gg.alert("同步列表读取的数值格式错误:\n"..tostring(err))HS10()return end
ListConfig.showState=a[1]
ListConfig.showValues=a[2]
ListConfig.maxCount=maxCount
ListConfig.syncTypes=a[5]
addressFormat=radix==16 and 1 or 2 end
    function Main3()
SM("",{
{"对比",HS1},
{"设置",HS6}
})end
    function HS1()
local a=gg.prompt(
{"文件1","文件2","输出文件名","输出文件保存位置"},
{CompareConfig.file1,CompareConfig.file2,CompareConfig.name,CompareConfig.path},
{"file","file","text","path"})
if not a then return end
if not a[1]or a[1]==""then gg.alert("文件1不可为空")HS1()return end
if not a[2]or a[2]==""then gg.alert("文件2不可为空")HS1()return end
if not a[3]or a[3]==""then gg.alert("文件名不可为空")HS1()return end
if not a[4]or a[4]==""then gg.alert("保存位置不可为空")HS1()return end
CompareConfig.file1=a[1]
CompareConfig.file2=a[2]
CompareConfig.name=a[3]
CompareConfig.path=a[4]
if a[4]:sub(-1)~="/"then a[4]=a[4].."/"end--确保保存路径以"/"结尾
local f1=io.open(a[1],"r")--打开对比文件
if not f1 then gg.alert("无法打开文件1")return end
local f2=io.open(a[2],"r")
if not f2 then f1:close()gg.alert("无法打开文件2")return end
local function DetectCompareFile(f)--根据第一条有效记录判断文件类型,基址文件以模块路径/开头,特征文件包含任意内存范围标记
local pos=f:seek()
local kind
for line in f:lines()do
local text=line:match("^%s*(.-)%s*$")
if text~=""and text:sub(1,1)~="#"then
if text:sub(1,1)=="/"then kind="base"
elseif text:match("%s+[^%s]+%[[^%]]+%]%s*$")then kind="feature"end break end end
f:seek("set",pos)return kind end
local fileType1=DetectCompareFile(f1)
local fileType2=DetectCompareFile(f2)
if not fileType1 or not fileType2 then f1:close()f2:close()gg.alert("无法识别文件")return end
if fileType1~=fileType2 then f1:close()f2:close()gg.alert("文件格式不一致")return end
if fileType1=="base"then--基址文件走基址对比逻辑
------------------------------------------------------------------------------------------
local function GetBasePathMode(f)--判断文件是不是完整路径
local pos=f:seek()
local mode
for line in f:lines()do
local text=line:match("^%s*(.-)%s*$")
if text~=""and text:sub(1,1)~="#"then mode=text=="/"and "short"or "full"break end end
f:seek("set",pos)return mode end
local pathMode1=GetBasePathMode(f1)
local pathMode2=GetBasePathMode(f2)
local normalizeModule=pathMode1~=pathMode2
local outputShort=pathMode1=="short"or pathMode2=="short"--两个文件中有一个是未勾选的格式就按照未勾选的格式写入
local function GetOffsetFormat(f)--读取第一条有效记录的模块偏移,判断偏移进制
local pos=f:seek()
local format
for line in f:lines()do
local text=line:match("^%s*(.-)%s*$")
if text~=""and text:sub(1,1)~="#"then
if text~="/"then
local offset=text:match("^[^|]*|([^|]+)|")
if offset then format=offset:match("^%s*0[xX]")and 16 or 10 end
break end end end
f:seek("set",pos)return format end
local format1=GetOffsetFormat(f1)
local format2=GetOffsetFormat(f2)
local sameFormat=format1~=nil and format1==format2
local function ParseOffset(value)--如果1个文件是10进制1个文件是16进制,就将16进制转化为10进制再对比
value=value:match("^%s*(.-)%s*$")
local sign=1
local first=value:sub(1,1)
if first=="-"then sign=-1 value=value:sub(2)elseif first=="+"then value=value:sub(2)end
if value:match("^0[xX]")then
local hex=value:sub(3)
if not hex:match("^[%da-fA-F]+$")then return nil end
local number=tonumber(hex,16)
if not number or number%1~=0 then return nil end return string.format("%.0f",sign*number)end
if not value:match("^%d+$")then return nil end
value=value:gsub("^0+","")
if value==""then return "0"end
if sign<0 then return "-"..value end return value end
local function NormalizeLine(line,normalizeModule)
local module,moduleOffset,pointerOffsets=line:match("^(.-)|([^|]+)|([^|]+)|%d+$")
if not module then
module,moduleOffset,pointerOffsets=line:match("^(.-)|([^|]+)|([^|]+)$")end
if not module then return nil end
if normalizeModule then module=module:match("([^/]+)$")or module end
local base=ParseOffset(moduleOffset)
if base==nil then return nil end
local offsets={}
for part in(pointerOffsets..","):gmatch("(.-),")do
local number=ParseOffset(part)
if number==nil then return nil end
offsets[#offsets+1]=number end
if #offsets==0 then return nil end
return module.."|"..base.."|"..table.concat(offsets,",")end
local function GetBaseKey(line)
if line=="/"then return nil end
if sameFormat then
local key=line:gsub("|%d+$","")
if normalizeModule then
local module,rest=key:match("^([^|]+)(|.*)$")
if not module then return nil end
key=(module:match("([^/]+)$")or module)..rest end
return key end
return NormalizeLine(line,normalizeModule)end
local index={}
local count2=0
for line in f2:lines()do
if line~="/"and line~=""and line:sub(1,1)~="#"then
local key=GetBaseKey(line)
if key then index[key]=true count2=count2+1 end end end
f2:close()
local file=GetUniqueFilePath(a[4]..a[3])
local out=io.open(file,"w")
if not out then f1:close()gg.alert("创建文件失败:\n"..file)return end
if outputShort then out:write("/\n")end
local count1=0
local matched=0
for line in f1:lines()do
if line~="/"and line~=""and line:sub(1,1)~="#"then
local key=GetBaseKey(line)
if key then count1=count1+1
if index[key]then
local outputLine=line
if outputShort then
local module,rest=line:match("^([^|]+)(|.*)$")
if module then outputLine=(module:match("([^/]+)$")or module)..rest end end
out:write(outputLine,"\n")matched=matched+1 end end end end
f1:close()out:close()
gg.alert("文件1:"..count1.."条\n文件2:"..count2.."条\n保留:"..matched.."条\n文件:"..file)return end
------------------------------------------------------------------------------------------
local order={"D","F","E","W","B","Q","X"}--特征对比
local validType={D=true,F=true,E=true,W=true,B=true,Q=true,X=true}
local function NormalizeOffset(s)--偏移量解析
if not s then return nil end
s=s:match("^%s*(.-)%s*$")--去除偏移量两端的空格
local sign=1--处理偏移量的正负号
local first=s:sub(1,1)
if first=="-"then sign=-1 s=s:sub(2)elseif first=="+"then s=s:sub(2)end
if s:match("^0[xX]")then--识别0x开头的16进制偏移量
local n=tonumber(s:sub(3),16)
if n then return sign*n end return nil end
local n=tonumber(s)--没有0x前缀按10进制解析
if n then return sign*n end return nil end
local function GetValueToken(s)
local typ=s:sub(-1)
if not validType[typ]then return nil end
local value=s:sub(1,-2):gsub(",","")
local lower=value:lower()
if lower=="nan"or lower=="+nan"or lower=="-nan"or lower=="inf"or lower=="+inf"or lower=="-inf"then return value..typ,typ end
if value:match("^[+-]?%d+%.?%d*[eE][+-]?%d+$")or value:match("^[+-]?%d+%.?%d*$")or value:match("^[+-]?%d*%.%d+$")then return value..typ,typ end return nil end
local function GetLineData(line)
local range,rawOffset=line:match("%s+([^%s]+)%[([^%]]+)%]%s*$")--提取内存范围标记及偏移,支持A/O/V等范围
local offset=NormalizeOffset(rawOffset)
if offset==nil then return nil,nil end--没有有效偏移量时跳过该行
local values={}
local body=line:gsub("%s+[^%s]+%[[^%]]+%]%s*$","")--移除行尾内存范围标记
body=body:match("^%s*%S+%s+(.+)$")or body
for s in body:gmatch("[^;%s]+")do
local token=GetValueToken(s)
if token then values[token]=true end end return values,offset end
local function FilterMatchedValues(line,values2)--仅保留文件2中数值和类型都相同的项目
local suffixStart=line:find("%s+[^%s]+%[[^%]]+%]%s*$")
if not suffixStart then return nil end
local headAndValues=line:sub(1,suffixStart-1)
local suffix=line:sub(suffixStart)
local head,body=headAndValues:match("^(%s*%S+%s+)(.*)$")
if not head then return nil end
local kept={}
for part in(body..";"):gmatch("(.-);")do
local value=part:match("^%s*(.-)%s*$")
local token=GetValueToken(value)
if token and values2[token]then kept[#kept+1]=value end end
if #kept==0 then return nil end
return head..table.concat(kept,"  ;  ")..suffix end
local ignoreAny={}
local ignoreAnyText={}
local ignoreType={D={},F={},E={},W={},B={},Q={},X={}}
local ignoreTypeText={D={},F={},E={},W={},B={},Q={},X={}}
for part in((CompareConfig.ignore or"")..";"):gmatch("(.-);")do
part=part:match("^%s*(.-)%s*$")
if part~=""then
local typ=part:sub(-1):upper()
local value=part:sub(1,-2):gsub(",","")
local number=tonumber(value)
if typ=="A"then
if number~=nil then ignoreAny[number]=true else ignoreAnyText[value:lower()]=true end else
if number~=nil then ignoreType[typ][number]=true else ignoreTypeText[typ][value:lower()]=true end end end end
local function IsIgnored(token)
local typ=token:sub(-1)
local value=token:sub(1,-2)
local number=tonumber(value)
if number~=nil then
return ignoreAny[number]or(ignoreType[typ]and ignoreType[typ][number])or false end
value=value:lower()
return ignoreAnyText[value]or(ignoreTypeText[typ]and ignoreTypeText[typ][value])or false end
local index2={}--逐行读取文件2只保留偏移量和对应的数值索引
local count2=0
for line in f2:lines()do--根据HS6决定是否创建索引
count2=count2+1
local values,offset=GetLineData(line)
if offset~=nil then
local target=index2[offset]
for token in pairs(values)do
if not IsIgnored(token)then
if not target then target={}index2[offset]=target end target[token]=true end end end end
f2:close()
local file=a[4]..a[3]--生成不重名的输出文件
local check=io.open(file,"r")
if check then
check:close()
local i=1
while true do
local newFile=a[4]..a[3].."("..i..")"
local f=io.open(newFile,"r")
if f then f:close()i=i+1 else file=newFile break end end end
local out=io.open(file,"w")
if not out then f1:close()gg.alert("创建文件失败:\n"..file)return end
local count1=0--逐行读取文件1匹配成功后立即写入输出文件
local count=0
for line in f1:lines()do
count1=count1+1
local values1,offset=GetLineData(line)
local values2=offset~=nil and index2[offset]or nil
if values2 then
local matchedTypes={}
for token in pairs(values1)do
if values2[token]then matchedTypes[token:sub(-1)]=true end end
local types={}
for _,typ in ipairs(order)do
if matchedTypes[typ]then types[#types+1]=typ end end
if #types>0 then
if CompareConfig.onlySameTypes then
local filteredLine=FilterMatchedValues(line,values2)
if filteredLine then out:write(filteredLine,"\n")count=count+1 end
else out:write(line,table.concat(types,","),"\n")count=count+1 end end end end
f1:close()out:close()
gg.alert("文件1行数:"..count1.."\n文件2行数:"..count2.."\n保留:"..count.."行\n文件:"..file)end
    function HS6()
local a=gg.prompt(
{"特征对比忽略相同值(数值+数据类型;数值+数据类型,例如:0A;1D;5F)","特征对比仅保留相同的数据类型"},
{CompareConfig.ignore or"",CompareConfig.onlySameTypes},
{"","checkbox"})
if not a then return end
local validType={A=true,D=true,F=true,E=true,W=true,B=true,Q=true,X=true}
for part in ((a[1]or"")..";"):gmatch("(.-);")do
part=part:match("^%s*(.-)%s*$")
if part~=""then
local typ=part:sub(-1):upper()
local value=part:sub(1,-2):gsub(",","")
local lower=value:lower()
local validValue=tonumber(value)~=nil or lower=="nan"or lower=="+nan"or lower=="-nan"or lower=="inf"or lower=="+inf"or lower=="-inf"
if not validType[typ]or value==""or not validValue then gg.alert("格式错误")HS6()return end end end
CompareConfig.ignore=a[1]or""
CompareConfig.onlySameTypes=a[2]==true end
    function Main1()
SM("",{
{"扫描",HS8},
{"测试",HS13},
{"设置",HS2}
})end
    function HS8()
if not Selected or not Selected.address then gg.alert("数值未选择")Main2()
if not Selected or not Selected.address then return end end
local types={}
if Config.DataType.D then types[#types+1]={gg.TYPE_DWORD,"D"}end
if Config.DataType.F then types[#types+1]={gg.TYPE_FLOAT,"F"}end
if Config.DataType.E then types[#types+1]={gg.TYPE_DOUBLE,"E"}end
if Config.DataType.W then types[#types+1]={gg.TYPE_WORD,"W"}end
if Config.DataType.B then types[#types+1]={gg.TYPE_BYTE,"B"}end
if Config.DataType.Q then types[#types+1]={gg.TYPE_QWORD,"Q"}end
if Config.DataType.X then types[#types+1]={gg.TYPE_XOR,"X"}end
local typeCount=#types
local address=Selected.address
local distance=Config.distance
local step=Config.step
local maxOffset=math.floor(distance/step)*step
local maxBatchRequests=100000--根据数据类型数量计算每批最多读取10000个地址
local maxBatchOffsets=math.max(1,math.floor(maxBatchRequests/typeCount))
local nextOffset=-maxOffset
local function FormatValue(v)
local s=tostring(v)
s=s:gsub("^nan$","NaN")
s=s:gsub("^-nan$","-NaN")
s=s:gsub("^inf$","Inf")
s=s:gsub("^-inf$","-Inf")
if Config.noComma then return s end
local a,b,c=s:match("^([%-]?)(%d+)(%.%d+)$")
if a then b=b:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")s=a..b..c else
local x,y=s:match("^([%-]?)(%d+)$")
if x then y=y:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")s=x..y end end return s end
local file=Config.path..Config.name--生成不重名文件
local i=1
while true do
local check=io.open(file,"rb")
if check then check:close()file=Config.path..Config.name.."("..i..")"i=i+1 else break end end
local f=io.open(file,"w")
if not f then gg.alert("创建文件失败:\n"..file)return end
local count=0
while nextOffset<=maxOffset do--分批扫描,每批最多999条读取请求
local batchOffsets={}
local request={}
while #batchOffsets<maxBatchOffsets and nextOffset<=maxOffset do--构建当前批次
batchOffsets[#batchOffsets+1]=nextOffset
for _,v in ipairs(types)do
request[#request+1]={address=address+nextOffset,flags=v[1]}end
nextOffset=nextOffset+step end
local readOK,result=pcall(gg.getValues,request)--读取当前批次
if not readOK or type(result)~="table"or #result~=#request then
local reason
if not readOK then reason=tostring(result)else
local actual=type(result)=="table"and #result or 0 reason="返回数量不匹配，预期"..#request.."条，实际"..actual.."条"end
f:close()
pcall(os.remove,file)
gg.alert("读取失败:\n"..reason)return end
local rangeOK,ranges=pcall(gg.getValuesRange,result)--获取当前批次的内存范围
if not rangeOK or type(ranges)~="table"then ranges={}end
for index,offset in ipairs(batchOffsets)do--立即处理当前批次并写入文件
local line={}
local base=(index-1)*typeCount
for j,v in ipairs(types)do
local r=result[base+j]
if r and r.address==address+offset then
if not IsFeatureBlacklisted(r.value,v[2],blacklist)then line[#line+1]=FormatValue(r.value)..v[2]end end end
if #line>0 then
local offsetText
if Config.format==1 then offsetText=string.format("%.0f",offset)else
if offset<0 then offsetText="-0x"..string.format("%X",-offset)else
offsetText="0x"..string.format("%X",offset)end end
local range=ranges[base+1]
if type(range)~="string"or range==""then range="Unknown"end
f:write(string.format("%X",address+offset),"    ",table.concat(line,"  ;  "),"    ",range,"[",offsetText,"]\n")
count=count+1 end end end
f:close()
Config.file=file
gg.alert("生成:"..count.."行\n文件:"..Config.file)end
    function HS13()
local a=gg.prompt(
{"搜索值(数值+类型,例如:1D)","过滤条件(偏移量+数据类型+数值;偏移量+数据类型+数值,例如:-4F5;0x4Q7)","将符合条件的结果替换搜索结果","浮点误差阈值","F类型误差","E类型误差"},
{FilterConfig.searchValue,FilterConfig.conditions,FilterConfig.replace,FilterConfig.floatThreshold,FilterConfig.useF,FilterConfig.useE},
{"","","checkbox","","checkbox","checkbox"})
if not a then return end
local threshold=tonumber(a[4])or 0.001
if threshold<=0 then gg.alert("浮点误差必须大于0")return end
FilterConfig.searchValue=a[1]
FilterConfig.conditions=a[2]
FilterConfig.replace=a[3]
FilterConfig.floatThreshold=threshold
FilterConfig.useF=a[5]
FilterConfig.useE=a[6]
local TypeMap={D=gg.TYPE_DWORD,F=gg.TYPE_FLOAT,E=gg.TYPE_DOUBLE,Q=gg.TYPE_QWORD,W=gg.TYPE_WORD,B=gg.TYPE_BYTE,X=gg.TYPE_XOR}
local function Trim(s)
return tostring(s or""):match("^%s*(.-)%s*$")end
local function ParseTypedValue(s)--解析数值+数据类型
s=Trim(s)
local typ=s:sub(-1):upper()
local flag=TypeMap[typ]
if not flag then return nil end
local value=s:sub(1,-2):gsub("%s",""):gsub(",","")
local number=tonumber(value)
if not number then return nil end return value,flag,number,typ end
local function ParseOffset(s)--解析偏移量,支持正负数10和16进制
s=Trim(s):gsub("%s","")
local sign=1
local first=s:sub(1,1)
if first=="-"then sign=-1 s=s:sub(2)elseif first=="+"then s=s:sub(2)end
local n
if s:match("^0[xX]")then n=tonumber(s:sub(3),16)else n=tonumber(s)end
if not n or n%1~=0 then return nil end return sign*n end
local searchValue,searchFlag=ParseTypedValue(a[1])
if not searchValue then gg.alert("搜索值格式错误,请使用5F等格式")return end
local conditions={}--解析过滤条件
for part in (a[2]..";"):gmatch("(.-);")do
if Trim(part)~=""then
local offsetText,flagText,valueText=part:match("^%s*([+-]?[%w]+)([DFEWBQX])%s*(.-)%s*$")
if not offsetText or not valueText or Trim(valueText)==""then gg.alert("过滤条件格式错误：\n"..part)return end
local typedText=Trim(valueText)..flagText
local offset=ParseOffset(offsetText)
if offset==nil then gg.alert("偏移量格式错误:\n"..offsetText)return end
local value,flag,target,typ=ParseTypedValue(typedText)
if not value then gg.alert("过滤数值格式错误:\n"..typedText)return end
conditions[#conditions+1]={offset=offset,flag=flag,target=target,typ=typ}end end
gg.clearResults()gg.searchNumber(searchValue,searchFlag)--搜索指定数值
local total=gg.getResultsCount()
if total==0 then gg.alert("没有搜索到结果")return end
local batchSize=519000
local found=0
local filteredResults=a[3]and{}or nil
for skip=0,total-1,batchSize do--分批读取搜索结果
local count=math.min(batchSize,total-skip)
local current=gg.getResults(count,skip)
if type(current)~="table"or#current~=count then gg.alert("读取搜索结果失败\n位置:"..skip)return end
for _,cond in ipairs(conditions)do--对当前批次逐条件筛选
if #current==0 then break end
local request={}
for i=1,#current do
request[i]={address=current[i].address+cond.offset,flags=cond.flag}end
local ok,read=pcall(gg.getValues,request)
if not ok or type(read)~="table"or#read~=#current then gg.alert("读取过滤数值失败\n偏移量:"..cond.offset)return end
local pass={}
local pc=0
for i=1,#current do
local actual=read[i] and tonumber(read[i].value)
local matched=false
if actual~=nil then
if cond.typ=="F"then--浮点数误差
if FilterConfig.useF then matched=actual==actual and math.abs(actual-cond.target)<FilterConfig.floatThreshold else matched=actual==cond.target end
elseif cond.typ=="E"then
if FilterConfig.useE then matched=actual==actual and math.abs(actual-cond.target)<FilterConfig.floatThreshold else matched=actual==cond.target end else matched=actual==cond.target end
if matched then pc=pc+1 pass[pc]=current[i]end end end
current=pass end
found=found+#current--累计匹配数量
if filteredResults then--只有勾选替换时才保存匹配结果
for i=1,#current do
filteredResults[#filteredResults+1]=current[i]end end end
if a[3]then gg.clearResults()--a[3]决定是否替换搜索结果
if #filteredResults>0 then
local ok,result=pcall(gg.loadResults,filteredResults)
if not ok or result==false or type(result)=="string"then gg.alert("加载筛选结果失败")return end end end
if not a[3]then gg.alert("找到"..found.."个")end end--若a[3]为true则不gg.alert()
    function HS2()
local typeOrder={"D,F,E,W,B,Q,X"}
local validTypes={D=true,F=true,E=true,W=true,B=true,Q=true,X=true}
local typeText={}
for typ in typeOrder[1]:gmatch("[^,]+")do
if Config.DataType[typ]then typeText[#typeText+1]=typ end end
local a=gg.prompt(
{"数据类型","偏移量进制","特征距离≤","特征文件保存位置","特征文件名称","地址距离","数值不添加千位分隔符","黑名单(数值+类型,例如:0A;-1D;0.5F;100Q)"},
{table.concat(typeText,","),Config.format==1 and 10 or 16,Config.distance,Config.path,Config.name,Config.step,Config.noComma,Config.blacklist},
{"","","","path","text","","checkbox",""})
if not a then return end
local selectedTypes={}
for part in (tostring(a[1]or"")..","):gmatch("(.-),")do
part=part:match("^%s*(.-)%s*$"):upper()
if not validTypes[part]then gg.alert("数据类型格式错误")HS2()return end selectedTypes[part]=true end
if not next(selectedTypes)then gg.alert("至少选择一种数据类型")HS2()return end
local radix=tonumber(a[2])
if radix~=10 and radix~=16 then gg.alert("偏移量进制只能是10或16")HS2()return end
local distance=tonumber(a[3])
if not distance or distance<0 or distance%1~=0 then gg.alert("特征距离必须是不小于0的整数")HS2()return end
local step=tonumber(a[6])
if not step or step<1 or step%1~=0 then gg.alert("地址距离必须是大于0的整数")HS2()return end
if not a[4]or a[4]==""then gg.alert("保存位置不可为空")HS2()return end
if not a[5]or a[5]==""then gg.alert("文件名不可为空")HS2()return end
local blacklist,blacklistErr=ParseFeatureBlacklist(a[8])
if not blacklist then gg.alert("黑名单格式错误:\n"..tostring(blacklistErr))HS2()return end
if a[4]:sub(-1)~="/"then a[4]=a[4].."/"end
for typ in typeOrder[1]:gmatch("[^,]+")do
Config.DataType[typ]=selectedTypes[typ]==true end
Config.format=radix==10 and 1 or 2
Config.distance=distance
Config.path=a[4]
Config.name=a[5]
Config.file=a[4]..a[5]
Config.step=step
Config.noComma=a[7]
Config.blacklist=a[8]or""end
    function Main4()
SM("",{
{"扫描",HS14},
{"测试",HS19},
{"设置",HS17}
})end
    function HS14()
if not Selected or not Selected.address then gg.alert("数值未选择")Main2()
if not Selected or not Selected.address then return end end--只使用Main2选中的数值,不再读取GG勾选列表或要求手动指定模块
local totalStart=os.clock()
local debugEnabled=BaseConfig.showTime==true
local debugStats
if debugEnabled then debugStats={layers={},totalSearchTime=0,totalFindTime=0,totalWriteTime=0,totalCandidates=0,totalProcessed=0,totalFound=0,fileInitTime=0,fileCloseTime=0,totalWriteRows=0}end
local function FormatDebugMs(seconds)
return string.format("%.0f",(seconds or 0)*1000).."ms"end
local targetAddress=Selected.address
local depth=BaseConfig.depth
local maxOffset=BaseConfig.maxOffset
local output=BaseConfig.output
output=GetUniqueFilePath(output)--文件已存在时防止重名
local savedResults
local savedResultCount=0
if BaseConfig.restoreResults then
local countOK,count=pcall(gg.getResultsCount)
if not countOK or type(count)~="number"or count<0 or count%1~=0 then gg.alert("读取搜索列表数量失败:\n"..tostring(count))return end
savedResultCount=count
savedResults={}
local batchSize=500000
for first=0,count-1,batchSize do
local expected=math.min(batchSize,count-first)
local readOK,chunk=pcall(gg.getResults,expected,first)
if not readOK or type(chunk)~="table"then gg.alert("备份搜索列表失败:\n"..tostring(chunk))return end
if #chunk~=expected then gg.alert("备份搜索列表数量不一致\n预期:"..expected.."条\n实际:"..#chunk.."条")return end
for _,v in ipairs(chunk)do
if v.address==nil or v.flags==nil then gg.alert("搜索列表中存在缺少地址或数值类型的项目")return end
savedResults[#savedResults+1]={address=v.address,flags=v.flags,value=v.value}end end end
local rangeOK,originalRanges=pcall(gg.getRanges)
if not rangeOK or type(originalRanges)~="number"then gg.alert("读取当前内存范围失败:\n"..tostring(originalRanges))return end
local rangeNames={
"REGION_JAVA_HEAP","REGION_C_HEAP","REGION_C_ALLOC","REGION_C_BSS","REGION_C_DATA",
"REGION_PPSSPP","REGION_ANONYMOUS","REGION_JAVA","REGION_STACK","REGION_ASHMEM",
"REGION_VIDEO","REGION_OTHER","REGION_BAD","REGION_CODE_APP","REGION_CODE_SYS"}
local allRanges=0
local flagsSeen={}
for _,name in ipairs(rangeNames)do
local flag=gg[name]
if type(flag)~="number"then gg.alert("当前GG不支持内存范围常量:"..name)return end
if flagsSeen[flag]then gg.alert("内存范围常量重复:"..name)return end
flagsSeen[flag]=true allRanges=allRanges+flag end
local changedRanges=originalRanges~=allRanges
if changedRanges then
local setOK,setErr=pcall(gg.setRanges,allRanges)
if not setOK then gg.alert("设置全部内存范围失败:\n"..tostring(setErr))return end end
local activeFile
local function RestoreSearchResults()
if not BaseConfig.restoreResults then return true,""end
if savedResultCount==0 then
local clearOK,clearErr=pcall(gg.clearResults)
if not clearOK then return false,"清空扫描结果失败:"..tostring(clearErr)end
return true,"搜索列表已恢复:0条"end
local refreshedCount=0
local staleCount=0
local batchSize=500000
for first=1,#savedResults,batchSize do
local last=math.min(first+batchSize-1,#savedResults)
local request={}
for i=first,last do
local v=savedResults[i]request[#request+1]={address=v.address,flags=v.flags}end
local readOK,values=pcall(gg.getValues,request)
if readOK and type(values)=="table"then
for i=1,#request do
local current=values[i]
local saved=savedResults[first+i-1]
if type(current)=="table"and current.value~=nil and current.address==saved.address and current.flags==saved.flags then saved.value=current.value refreshedCount=refreshedCount+1
else staleCount=staleCount+1 end end
else staleCount=staleCount+(last-first+1)end end
local loadOK,loadResult=pcall(gg.loadResults,savedResults)
if not loadOK or loadResult~=true then return false,"重新加载搜索列表失败:"..tostring(loadResult)end
local message="搜索列表已恢复:"..#savedResults.."条\n已更新数值:"..refreshedCount.."条"
if staleCount>0 then message=message.."\n无法重新读取:"..staleCount.."条(保留扫描前数值)"end return true,message end
local function Scan()
local ok,ranges=pcall(gg.getRangesList)--获取当前进程的全部命名内存映射,后续自动判断基址属于哪个模块
if not ok or type(ranges)~="table"then return false,"获取内存映射失败:\n"..tostring(ranges)end
local moduleMap={}
local moduleRanges={}
for _,v in ipairs(ranges)do
local name=v.name
if type(name)~="string"or name==""or name:sub(1,1)=="["then name=v.internalName end
if type(name)=="string"and name~=""and name:sub(1,1)~="["and name:lower():match("%.so")and v.start and v["end"]then
local g=moduleMap[name]
if not g then g={name=name,base=v.start}moduleMap[name]=g elseif v.start<g.base then g.base=v.start end
moduleRanges[#moduleRanges+1]={start=v.start,finish=v["end"],module=g}end end
if #moduleRanges==0 then return false,"没有找到可作为基址的模块映射"end
table.sort(moduleRanges,function(x,y)return x.start<y.start end)--按起始地址排序,便于通过二分查找确定候选指针属于哪个模块
local function FindModule(address)
local low,high=1,#moduleRanges
while low<=high do
local mid=math.floor((low+high)/2)
local v=moduleRanges[mid]
if address<v.start then high=mid-1 elseif address>=v.finish then low=mid+1 else return v.module end end return nil end
local fileInitStart=debugEnabled and os.clock()or nil
local f=io.open(output,"w")
if not f then
if debugEnabled then
local elapsed=os.clock()-fileInitStart debugStats.fileInitTime=elapsed debugStats.totalWriteTime=debugStats.totalWriteTime+elapsed end
return false,"无法创建文件:\n"..output end
activeFile=f
if not BaseConfig.fullModulePath then
local markerOK,markerErr=f:write("/\n")
if not markerOK then
f:close()activeFile=nil
if debugEnabled then
local elapsed=os.clock()-fileInitStart debugStats.fileInitTime=elapsed debugStats.totalWriteTime=debugStats.totalWriteTime+elapsed end
return false,"写入基址文件标识失败:\n"..tostring(markerErr)end end
if debugEnabled then
local elapsed=os.clock()-fileInitStart debugStats.fileInitTime=elapsed debugStats.totalWriteTime=debugStats.totalWriteTime+elapsed end
local info=gg.getTargetInfo()or{}
local pointerFlag=info.x64 and gg.TYPE_QWORD or gg.TYPE_DWORD
local seedFrontier={{address=targetAddress,chainText=""}}
local function FormatHex(n)
if n<0 then return"-0x"..string.format("%X",-n)end return"0x"..string.format("%X",n)end
local offsetCache={}
local function FormatBaseOffset(n)
local s=offsetCache[n]
if s then return s end
if BaseConfig.offsetFormat==10 then s=string.format("%.0f",n)else s=FormatHex(n)end offsetCache[n]=s return s end
local function FindParentBounds(nodes,value)
local low,high=1,#nodes--从当前层目标地址中寻找与指针值距离不超过最大偏移的候选父节点
while low<=high do
local mid=math.floor((low+high)/2)
if nodes[mid].address<value then low=mid+1 else high=mid-1 end end
local left,right=low-1,low
local leftDistance=left>=1 and value-nodes[left].address or math.huge
local rightDistance=right<=#nodes and nodes[right].address-value or math.huge
if leftDistance>maxOffset and rightDistance>maxOffset then return end return left,right,leftDistance,rightDistance end
local frontier=seedFrontier
local found=0
local foundMap={}
local failed
for level=1,depth do
if #frontier==0 then break end
local layerStats
if debugEnabled then layerStats={level=level,targets=#frontier,uniqueTargets=0,candidates=0,processed=0,found=0,writeRows=0,loadTime=0,pointerSearchTime=0,resultReadTime=0,searchTime=0,findTime=0,writeTime=0}debugStats.layers[#debugStats.layers+1]=layerStats end
local searchStart=debugEnabled and os.clock()or nil
local seed={}
local seedSeen={}
for _,v in ipairs(frontier)do
if not seedSeen[v.address]then seedSeen[v.address]=true seed[#seed+1]={address=v.address,flags=pointerFlag}end end
if debugEnabled then layerStats.uniqueTargets=#seed end
gg.clearResults()
local loadOK,result=pcall(gg.loadResults,seed)
if not loadOK or result==false or type(result)=="string"then
if debugEnabled then layerStats.loadTime=os.clock()-searchStart layerStats.searchTime=layerStats.loadTime debugStats.totalSearchTime=debugStats.totalSearchTime+layerStats.searchTime end
failed="加载第"..level.."层搜索目标失败:"..tostring(result)break end
if debugEnabled then layerStats.loadTime=os.clock()-searchStart end
local pointerSearchStart=debugEnabled and os.clock()or nil
local searchOK,searchResult=pcall(gg.searchPointer,maxOffset,0,-1,BaseConfig.limit)
if debugEnabled then layerStats.pointerSearchTime=os.clock()-pointerSearchStart end
if not searchOK or searchResult~=true then
if debugEnabled then layerStats.searchTime=layerStats.loadTime+layerStats.pointerSearchTime debugStats.totalSearchTime=debugStats.totalSearchTime+layerStats.searchTime end
failed="第"..level.."层指针搜索失败:"..tostring(searchResult)break end
local resultReadStart=debugEnabled and os.clock()or nil
local count=gg.getResultsCount()
if debugEnabled then layerStats.candidates=count debugStats.totalCandidates=debugStats.totalCandidates+count end
if count==0 then
if debugEnabled then layerStats.resultReadTime=os.clock()-resultReadStart layerStats.searchTime=layerStats.loadTime+layerStats.pointerSearchTime+layerStats.resultReadTime debugStats.totalSearchTime=debugStats.totalSearchTime+layerStats.searchTime end break end
local current=gg.getResults(math.min(count,BaseConfig.limit))
if type(current)~="table"then
if debugEnabled then layerStats.resultReadTime=os.clock()-resultReadStart layerStats.searchTime=layerStats.loadTime+layerStats.pointerSearchTime+layerStats.resultReadTime debugStats.totalSearchTime=debugStats.totalSearchTime+layerStats.searchTime end
failed="读取第"..level.."层搜索结果失败"break end
if debugEnabled then layerStats.processed=#current debugStats.totalProcessed=debugStats.totalProcessed+#current layerStats.resultReadTime=os.clock()-resultReadStart layerStats.searchTime=layerStats.loadTime+layerStats.pointerSearchTime+layerStats.resultReadTime debugStats.totalSearchTime=debugStats.totalSearchTime+layerStats.searchTime end
local findStart=debugEnabled and os.clock()or nil
local layerFound=0
local nextFrontier={}
local nextSeen={}
local writeRows={}
local nextFrontierSorted=true
local lastNextAddress
for _,v in ipairs(current)do
local value=tonumber(v.value)
if value and v.address then
local left,right,leftDistance,rightDistance
local module
if #nextFrontier>=BaseConfig.limit then module=FindModule(v.address)
if module then left,right,leftDistance,rightDistance=FindParentBounds(frontier,value)end
else left,right,leftDistance,rightDistance=FindParentBounds(frontier,value)
if left~=nil then module=FindModule(v.address)end end
if left~=nil then
local modulePrefix
local moduleSeen
local moduleOffset
if module then moduleOffset=v.address-module.base
local moduleOffsets=foundMap[module.name]
if not moduleOffsets then moduleOffsets={}foundMap[module.name]=moduleOffsets end
moduleSeen=moduleOffsets[moduleOffset]
if not moduleSeen then moduleSeen={}moduleOffsets[moduleOffset]=moduleSeen end end
if module then
local moduleName=module.name
if not BaseConfig.fullModulePath then moduleName=moduleName:match("([^/]+)$")or moduleName end
modulePrefix=moduleName.."|"..FormatBaseOffset(moduleOffset).."|"end
local seen
if #nextFrontier<BaseConfig.limit then seen=nextSeen[v.address]
if not seen then seen={}nextSeen[v.address]=seen end end
local parentCount=0
while parentCount<99 and (module or #nextFrontier<BaseConfig.limit) and (leftDistance<=maxOffset or rightDistance<=maxOffset) do
local parent
if leftDistance<=rightDistance then parent=frontier[left]left=left-1 leftDistance=left>=1 and value-frontier[left].address or math.huge else parent=frontier[right]right=right+1 rightDistance=right<=#frontier and frontier[right].address-value or math.huge end
parentCount=parentCount+1
local offset=parent.address-value
local offsetText=FormatBaseOffset(offset)
local parentChain=parent.chainText
local chainText=parentChain==""and offsetText or offsetText..","..parentChain
if module and not moduleSeen[chainText]then moduleSeen[chainText]=true
local row=modulePrefix..chainText
if BaseConfig.writeDepth then row=row.."|"..level end writeRows[#writeRows+1]=row found=found+1
if debugEnabled then layerFound=layerFound+1 end end
if #nextFrontier<BaseConfig.limit and not seen[chainText]then seen[chainText]=true
if lastNextAddress and v.address<lastNextAddress then nextFrontierSorted=false end
lastNextAddress=v.address nextFrontier[#nextFrontier+1]={address=v.address,chainText=chainText}end end end end end
if not nextFrontierSorted then table.sort(nextFrontier,function(x,y)return x.address<y.address end)end
frontier=nextFrontier
if debugEnabled then layerStats.found=layerFound layerStats.findTime=os.clock()-findStart debugStats.totalFindTime=debugStats.totalFindTime+layerStats.findTime debugStats.totalFound=found debugStats.totalWriteRows=debugStats.totalWriteRows+#writeRows end
local writeStart=debugEnabled and os.clock()or nil
local writeOK,writeErr=true,nil
if #writeRows>0 then writeOK,writeErr=f:write(table.concat(writeRows,"\n"),"\n")end
if debugEnabled then layerStats.writeRows=#writeRows layerStats.writeTime=os.clock()-writeStart debugStats.totalWriteTime=debugStats.totalWriteTime+layerStats.writeTime end
if not writeOK then failed="第"..level.."层基址写入失败:"..tostring(writeErr)break end
local progress
if debugEnabled then progress=level.."/"..depth.."|本层目标:"..layerStats.targets.."("..layerStats.uniqueTargets.."唯一)|下一层目标:"..#frontier.."|候选:"..count.."("..debugStats.totalCandidates..")|找到:"..layerFound.."("..found..")"progress=progress.."|搜索:"..FormatDebugMs(layerStats.searchTime).."|找基址:"..FormatDebugMs(layerStats.findTime).."|写入:"..FormatDebugMs(layerStats.writeTime)else progress=level.."/"..depth.."层|目标:"..#frontier.."|候选:"..count.."|找到:"..found end
gg.toast(progress,true)end
local closeStart=debugEnabled and os.clock()or nil
local closeOK,closeErr=f:close()activeFile=nil
if debugEnabled then
local elapsed=os.clock()-closeStart
debugStats.fileCloseTime=elapsed
debugStats.totalWriteTime=debugStats.totalWriteTime+elapsed end
if not closeOK then return false,"关闭基址文件失败:\n"..tostring(closeErr)end
if failed then return false,"扫描中断:\n"..failed.."\n已找到:"..found.."条\n文件:"..output end
return true,"找到:"..found.."条\n文件:"..output end
local scanCallOK,scanSuccess,scanMessage=pcall(Scan)
if activeFile then
local closeStart=debugEnabled and os.clock()or nil
pcall(activeFile.close,activeFile)activeFile=nil
if debugEnabled then
local elapsed=os.clock()-closeStart
debugStats.fileCloseTime=debugStats.fileCloseTime+elapsed
debugStats.totalWriteTime=debugStats.totalWriteTime+elapsed end end
local listRestoreOK,listRestoreMessage=true,nil
if BaseConfig.restoreResults then
local restoreCallOK,restoreSuccess,restoreMessage=pcall(RestoreSearchResults)
if not restoreCallOK then listRestoreOK=false listRestoreMessage="恢复搜索列表发生异常:"..tostring(restoreSuccess)
elseif not restoreSuccess then listRestoreOK=false listRestoreMessage=tostring(restoreMessage)
else listRestoreMessage=restoreMessage end end
local restoreOK,restoreErr=true,nil
if changedRanges then restoreOK,restoreErr=pcall(gg.setRanges,originalRanges)end
local message
if not scanCallOK then message="扫描发生异常:\n"..tostring(scanSuccess)
elseif not scanSuccess then message=tostring(scanMessage)
else message=tostring(scanMessage)end
if BaseConfig.restoreResults then
if listRestoreOK then message=message.."\n"..tostring(listRestoreMessage)
else message=message.."\n"..tostring(listRestoreMessage)end end
if not restoreOK then message=message.."\n恢复原内存范围失败:\n"..tostring(restoreErr)end
if debugEnabled then
local report={"[调试信息]"}
for _,v in ipairs(debugStats.layers)do
report[#report+1]=string.format(
"第%d层|目标:%d(去重:%d)|候选:%d|实际处理:%d|本层找到:%d条|生成写入:%d行\n载入目标:%s|指针搜索:%s|读取结果:%s|搜索总计:%s\n寻找基址:%s|写入:%s",
v.level,v.targets,v.uniqueTargets,v.candidates,v.processed,v.found,v.writeRows,
FormatDebugMs(v.loadTime),FormatDebugMs(v.pointerSearchTime),FormatDebugMs(v.resultReadTime),FormatDebugMs(v.searchTime),
FormatDebugMs(v.findTime),FormatDebugMs(v.writeTime))end
report[#report+1]=string.format(
"候选总数:%d|实际处理总数:%d|找到基址总数:%d|生成写入总行数:%d",
debugStats.totalCandidates,debugStats.totalProcessed,debugStats.totalFound,debugStats.totalWriteRows)
report[#report+1]=string.format(
"搜索总耗时:%s|找基址总耗时:%s",
FormatDebugMs(debugStats.totalSearchTime),FormatDebugMs(debugStats.totalFindTime))
report[#report+1]=string.format(
"写入总耗时:%s(文件初始化:%s,|各层写入合计:%s,|文件关闭:%s)",
FormatDebugMs(debugStats.totalWriteTime),FormatDebugMs(debugStats.fileInitTime),
FormatDebugMs(debugStats.totalWriteTime-debugStats.fileInitTime-debugStats.fileCloseTime),
FormatDebugMs(debugStats.fileCloseTime))
report[#report+1]="整体总耗时:"..FormatDebugMs(os.clock()-totalStart)
message=message.."\n"..table.concat(report,"\n")end
if debugEnabled then
local choice=gg.alert(message,"确定","复制")
if choice==2 then
local ok,err=pcall(gg.copyText,message,false)end
end gg.alert(message)end
    function HS19()
local a=gg.prompt(
{"基址链(如:libunity.so:bss|115328|252)","替换搜索列表","替换搜索列表的数据类型"},
{BaseAddress.search,BaseAddress.switch,BaseAddress.type},
{"","checkbox",""})
if not a then return end
BaseAddress.search=a[1]
BaseAddress.switch=a[2]==true
BaseAddress.type=a[3]
local function Trim(s)
return tostring(s or""):match("^%s*(.-)%s*$")end
local function ParseInteger(s)
s=Trim(s)
local sign=1
local first=s:sub(1,1)
if first=="-"then sign=-1 s=s:sub(2)
elseif first=="+"then s=s:sub(2)end
local n
if s:match("^0[xX]")then
local hex=s:sub(3)
if not hex:match("^[%da-fA-F]+$")then return nil end n=tonumber(hex,16)else
if not s:match("^%d+$")then return nil end n=tonumber(s)end
if not n or n%1~=0 then return nil end return sign*n end
local input=Trim(a[1])
if input==""then gg.alert("基址链不可为空")HS19()return end
local fields={}--解析基址链
for part in(input.."|"):gmatch("(.-)|")do
fields[#fields+1]=Trim(part)end
if #fields~=3 and #fields~=4 then gg.alert("基址链格式错误\n正确格式:模块名称|模块偏移|指针偏移链")HS19()return end
if fields[1]==""then gg.alert("模块名称不可为空")HS19()return end
if #fields==4 and not fields[4]:match("^%d+$")then gg.alert("指针层数格式错误")HS19()return end
local moduleName=fields[1]
local moduleOffset=ParseInteger(fields[2])
if moduleOffset==nil then gg.alert("模块偏移格式错误")HS19()return end
local offsets={}--解析指针偏移链
for part in(fields[3]..","):gmatch("(.-),")do
part=Trim(part)
local offset=ParseInteger(part)
if offset==nil then gg.alert("指针偏移格式错误:\n"..part)HS19()return end
offsets[#offsets+1]=offset end
if #offsets==0 then gg.alert("指针偏移链不可为空")HS19()return end
local rangeOK,ranges=pcall(gg.getRangesList)--获取模块基址
if not rangeOK or type(ranges)~="table"then gg.alert("获取内存映射失败:\n"..tostring(ranges))return end
local moduleMap={}
for _,v in ipairs(ranges)do
local name=v.name
if type(name)~="string"or name==""or name:sub(1,1)=="["then name=v.internalName end
if type(name)=="string"and name~=""and name:sub(1,1)~="["and name:lower():match("%.so")and type(v.start)=="number"and type(v["end"])=="number"then
local g=moduleMap[name]
if not g then moduleMap[name]={base=v.start}elseif v.start<g.base then g.base=v.start end end end
local matches={}
local hasPath=moduleName:find("/",1,true)~=nil
for name,v in pairs(moduleMap)do
local shortName=name:match("([^/]+)$")or name
if (hasPath and name==moduleName)or(not hasPath and shortName==moduleName)then matches[#matches+1]={name=name,base=v.base}end end
if #matches==0 then gg.alert("没有找到模块:\n"..moduleName)return end
if #matches>1 then table.sort(matches,function(x,y)return x.name<y.name end)
local names={}
for _,v in ipairs(matches)do
names[#names+1]=v.name end
gg.alert("模块名称匹配到多个模块,请填写完整路径:\n"..table.concat(names,"\n"))return end
local moduleBase=matches[1].base
local infoOK,info=pcall(gg.getTargetInfo)--确定目标进程指针类型
if not infoOK or type(info)~="table"or info.x64==nil then gg.alert("无法获取目标进程架构")return end
local pointerFlag=info.x64 and gg.TYPE_QWORD or gg.TYPE_DWORD
local currentAddress=moduleBase+moduleOffset--逐级解析指针链
for i,offset in ipairs(offsets)do
local readOK,values=pcall(gg.getValues,{{address=currentAddress,flags=pointerFlag}})
if not readOK or type(values)~="table"or type(values[1])~="table"or values[1].value==nil then gg.alert("读取第"..i.."层指针失败:\n"..string.format("%X",currentAddress).."\n"..tostring(values))return end
local pointerValue=tonumber(values[1].value)
if pointerValue==nil or pointerValue==0 then gg.alert("第"..i.."层读取到无效指针:\n"..string.format("%X",currentAddress))return end
currentAddress=pointerValue+offset end
if a[2]~=true then--不勾选时只显示最终地址
local addressText=string.format("%X",currentAddress)
local choice=gg.alert(addressText,"确定","复制")
if choice==2 then
local ok,err=pcall(gg.copyText,addressText,false)end return end
local TypeMap={D=gg.TYPE_DWORD,F=gg.TYPE_FLOAT,E=gg.TYPE_DOUBLE,W=gg.TYPE_WORD,B=gg.TYPE_BYTE,Q=gg.TYPE_QWORD,X=gg.TYPE_XOR}--勾选时解析替换数据类型
local typeText=Trim(a[3]):upper()
local valueFlag=TypeMap[typeText]
if not valueFlag then gg.alert("替换数据类型错误\n支持的类型:D,F,E,W,B,Q,X")return end
local valueOK,values=pcall(gg.getValues,{{address=currentAddress,flags=valueFlag}})--读取目标地址当前数值
if not valueOK or type(values)~="table"or type(values[1])~="table"or values[1].value==nil then gg.alert("读取目标数值失败:\n"..tostring(values))return end
local clearOK,clearErr=pcall(gg.clearResults)--替换搜索列表
if not clearOK then gg.alert("清空搜索列表失败:\n"..tostring(clearErr))return end
local loadOK,loadResult=pcall(gg.loadResults,{{address=currentAddress,value=values[1].value,flags=valueFlag}})
if not loadOK or loadResult==false or type(loadResult)=="string"then gg.alert("替换搜索列表失败:\n"..tostring(loadResult))return end end
    function HS17()
local a=gg.prompt(
{"扫描深度","最大指针偏移","文件保存位置","文件名","偏移量进制","写入完整模块路径","扫描完成后恢复搜索列表(不恢复勾选状态)","写入指针层数","显示调试信息"},
{BaseConfig.depth,BaseConfig.maxOffset,BaseConfig.outputPath,BaseConfig.outputName,BaseConfig.offsetFormat or 10,BaseConfig.fullModulePath,BaseConfig.restoreResults,BaseConfig.writeDepth~=false,BaseConfig.showTime},
{"","","path","text","","checkbox","checkbox","checkbox","checkbox"})
if not a then return end
local depth=tonumber(a[1])
if not depth or depth<1 or depth%1~=0 then gg.alert("扫描深度必须是大于0的整数")HS17()return end
local maxOffset=tonumber(a[2])
if not maxOffset or maxOffset<1 or maxOffset%1~=0 then gg.alert("最大指针偏移必须是大于0的整数")HS17()return end
if not a[3]or a[3]==""then gg.alert("基址文件保存位置不可为空")HS17()return end
if not a[4]or a[4]==""then gg.alert("基址文件名不可为空")HS17()return end
local radix=tonumber(a[5])
if radix~=10 and radix~=16 then gg.alert("偏移量进制只能是10或16")HS17()return end
if a[3]:sub(-1)~="/"then a[3]=a[3].."/"end
BaseConfig.depth=depth
BaseConfig.maxOffset=maxOffset
BaseConfig.outputPath=a[3]
BaseConfig.outputName=a[4]
BaseConfig.output=a[3]..a[4]
BaseConfig.offsetFormat=radix
BaseConfig.fullModulePath=a[6]==true
BaseConfig.restoreResults=a[7]==true
BaseConfig.writeDepth=a[8]==true
BaseConfig.showTime=a[9]==true end
    function HS9()
gg.alert(gg.makeRequest("https://raw.githubusercontent.com/Lua39683512/GG-Reverse-Toolkit/main/Changelog.md").content,"v1.3.4")end
--==============================================================
while true do--循环
if gg.isClickedUiButton()then Main0()end gg.sleep(100)end--检测res/drawable/ic_ui_button_24dp.png是否被点击,若被点击则打开Main0(),每次检测间隔100ms
