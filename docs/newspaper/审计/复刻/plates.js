// Geometry is specified in thousandths of the sheet width, measured from top left.
(async () => {
  "use strict";
  for(const record of Object.values(editions)) {
    if(record.art) record.art=record.art.map(file=>new URL(file.map(encodeURIComponent).join("/"),new URL(record.archive,location.href)).href);
  }
  const $ = id => document.getElementById(id);
  const keys = Object.keys(editions);
  const choice = new URLSearchParams(location.search).get("id");
  const id = keys.includes(choice) ? choice : "NP-21";
  const d = editions[id], n = id === "SP-01" ? 39 : Number(id.slice(-2));
  const page = document.querySelector(".sheet");
  const go = code => { location.search = "?id="+code; };
  for (const key of keys) $("press").add(new Option(key+"　"+editions[key].name,key,false,key===id));
  $("press").onchange = e => go(e.target.value);
  $("back").onclick = () => go(keys[(keys.indexOf(id)+keys.length-1)%keys.length]);
  $("next").onclick = () => go(keys[(keys.indexOf(id)+1)%keys.length]);
  $("wear").onchange = () => document.documentElement.toggleAttribute("data-clean-ink",!$("wear").checked);
  if (d.archive) $("archive").href=d.archive;
  else $("archive").hidden=true;
  document.title=d.name+" · "+d.issue+" · 复刻校样";
  $("press-fresh-paper").dataset.stock=d.stock;
  $("press-fresh-paper").dataset.issue=id;

  const title = ["","帝國官報","內務警保公報","帝國郵電航運監理錄","帝都時報","江海公論新報","北疆電報","嶺南衛報",
    "西京每日新聞","東洋經濟新報","帝國海事與檢疫錄","帝國理化學士院紀要","帝國工部建築雜誌","杏林柳葉醫報",
    "帝國心靈研究會彙報","大東畫報","新潮文藝評論","帝都讀賣晚報","京畿提塘秘鈔","鐵道與山水遊覽報","銀匯與公債周刊",
    "大東申報","東方畫報","南洋僑商早報","渤海航運與關東商報","塞北關東農礦日報","長江上游鹽冶周報","三晉票匯與煤鐵紀事",
    "西域絲棉與河西商訊","滬江紗布與市井晚報","珠江科技與船政月刊","歐亞陸橋與邊疆紀行","勞工之聲與廠礦互助報",
    "京津軍政與國防評論","南國女學與家庭畫報","北洋大公報","江漢實業新報","本草醫政與公衛旬刊","魯班經緯與堪輿秘錄","地學與水文專刊"][n];
  const reversed=new Map();
  const rev=s=>{
    const value=[...s].reverse().join("");
    reversed.set(value,s);
    return value;
  };
  const cn = s => s.replace(/\d/g,k=>"〇一二三四五六七八九"[k]);
  const num = k => {
    const value=Number(k);
    if(value<10 || value>=100) return cn(String(value));
    return (value>=20?cn(k[0]):"")+"十"+(value%10?cn(k[1]):"");
  };
  const [year,month,day]=d.date.split("-");
  const date=cn(year)+"年"+(month?num(month)+"月"+num(day)+"日":"");
  const issue=d.issue.replace("总","總").replace("号","號").replace(/\d+/g,num);

  const brush="font-family:var(--brush)", kai="font-family:var(--kai)", old="font-family:var(--roman)";
  const black="font-family:PressBlack", bold="font-weight:900";
  const fill = [];
  let height;
  function paper(h,ref,note,direct=true) {
    height=h;
    page.style.height=h+"px";
    const status=direct?"据原页试排":[3,7,9,10,13,17,37,38].includes(n)?"异年原型 · 待校同期版":"借版校样 · 待核本刊原页";
    $("state").textContent=status+"　｜　"+(ref?ref[0]:"依据设定制版")+"　｜　"+d.theme;
    $("notes").textContent="设定原型　"+d.references+"\n"+note+"\n"+
      (d.basis || "选用 "+d.date+" "+d.issue+" 的帝国存本，按版位节排。")+"　题字用本地字库近似，正文保留底稿用字。";
    if (ref) $("source").href=ref[1].startsWith("http")?ref[1]:"https://commons.wikimedia.org/wiki/File:"+ref[1];
    else $("source").hidden=true;
  }
  function box(x,y,w,h,s="",size=20,css="",cl="") {
    const b=document.createElement("div");
    b.className="box "+cl;
    b.style.cssText="left:"+x+"px;top:"+y+"px;width:"+w+"px;height:"+h+"px;font-size:"+size+"px;"+css;
    if(s) b.dataset.inkRole="display";
    b.textContent=s;
    page.append(b);
    return b;
  }
  const vert=(x,y,w,h,s,size,css="")=>box(x,y,w,h,s,size,css,"vert");
  function photo(x,y,w,h,path,alt,css="") {
    const img=document.createElement("img");
    img.alt=alt; img.src=path; img.className="photo";img.style.cssText=css;
    box(x,y,w,h).append(img);
  }
  function fit(b,s,vertical=true,leading=1.22) {
    const copy=document.createElement("div");
    copy.className="fit prose"+(vertical?" vert":"");
    copy.style.lineHeight=leading;
    if(vertical)copy.style.paddingRight="5px";
    copy.textContent=s;
    b.append(copy);
    fill.push(copy);
    return copy;
  }
  // Break at paragraph boundaries. Nothing is duplicated to pad a short column.
  function split(lines, count) {
    const parts=[];
    let left=lines.join("　").length, at=0;
    for(let j=0;j<count;j++){
      let s="";
      while(at<lines.length && (!s || j===count-1 || s.length+lines[at].length/2<left/(count-j))) {
        s+=(s?"　":"")+lines[at++];
      }
      left-=s.length;
      parts.push(s);
    }
    return parts;
  }
  const shen=["《申报》1922.05.01 第一页","Shenbao_1922-05-01.pdf"];
  const kan=["日本《官報》1922.07.25 第2994号 正文首页","NDL2955112_官報_1922年07月25日.pdf"];
  const police=["《内务公报》1922 第107期 封面","NLC404-01J000620-12428_內務公報_1922年107期.pdf"];
  const news=["《新闻报》第一号 第一版","上海新聞報第一號.jpg"];
  const lat=["《叻报》第一版","Lat_Pau_(Chinese_newspaper).jpg"];
  const temps=["Le Temps 1908.06.20 第一版","Le_Temps,_20_juin_1908.pdf"];
  const pict=["L’Illustration 1922.06.24 封面","L'ILLUSTRATION_24-6-1922_cover_-_S.M._KHAÏ_DINH,_EMPEREUR_D'ANNAM.jpg"];
  const sci=["《科学》1915 创刊号封面","ChineseScienceMagazine1915.JPG"];
  const bank=["《银行月刊》1922 第二卷第一期 封面","NLC404-01J000050-76020_銀行月刊_1922年2卷1期.pdf"];
  const young=["《新青年》第九卷第三号 封面","新青年_第9卷第3號.djvu"];
  const women=["《妇女杂志》1922 第八卷第一号 目录","NLC404-01J002598-49403_婦女雜誌_1922年8卷1期.pdf"];
  const geo=["National Geographic 1915.01 封面","1915NatGeog.jpg"];
  function shunPao() {
    paper(1236,shen,"右上保留两字主额，另加小字「大東」。上下各半，照原页排纯文字广告。告白选自原刊并按同号行情、船期与商情另拟。");
    box(21,8,958,27,"MARCH 28, 1922.　　　　　　 THE TA-TUNG SHUN PAO, CHINESE DAILY NEWS.　　　　　　 No. 10842",15,old+";letter-spacing:1px");
    box(20,36,960,1175,"",20,"","line");
    box(815,38,163,585,"",20,"border-left:2px solid");
    vert(831,38,151,277,"申報",101,brush+";line-height:1");
    vert(815,57,32,88,"大東",24,kai);
    ["第 一 萬 零 八 百 四 十 二 號","大東帝國承憲十一年","歲次壬戌三月初一","西曆三月廿八日禮拜二","申江每日清晨出版","每份官圓三分"].forEach((s,j)=>
      box(815,314+j*24,162,24,rev(s.replaceAll(" ","")),14,bold+";border-top:1px solid"));
    fit(box(819,462,156,155),d.text[1]);
    const ads=[
      ["申江本館增刊廣告條例",d.text[0],1.2,36],
      ["尋人啟事",d.text[3],.95,45],
      ["寶康里吉屋出賃","法租界霞飛路寶康里石庫門一幢兩樓兩底自來水電燈俱全向南臨街宜住家亦宜商號有意承租者請於每日上午赴該里門房取鑰看屋當面議定",1.1,44],
      ["滬寧杭甬特別快車",d.text[4],1.22,33],
      ["恒源錢莊鄭重聲明",d.text[2],1,50],
      ["天蟾舞臺今日戲目",d.text[8],1.14,46],
      ["蘇利文咖啡館開幕",d.text[11],1.12,37],
      ["江海鼎豐輪船局春汛告白","本局申江至夏口各輪照舊在十六鋪碼頭起卸川江枯水漸退宜渝聯運客票由本局代售凡搭客行李務請逐件標明到埠貨主姓名以免誤交詳章及開輪時刻請到局取閱",1.43,41],
      ["德安堂大藥房",d.text[12],1.14,50],
      ["大馬路百貨春市",d.text[25],1.02,39],
      ["遺失存摺作廢","陸景某於前日乘電車時遺失鼎豐銀行存摺一扣業經報明該行掛失止付嗣後如有拾得此摺者請即送往黃浦津十九號總行交收當面酬謝倘有冒領概不承認特此登報聲明",1.08,31],
      ["閘北紗廠招請技工",d.text[10],1.09,50],
      ["淞江口春汛引水章程",d.text[7],1.2,37],
      ["茶棧收購告白","明前新茶上市本棧派員駐拱宸橋驗看各山樣茶凡持有獅峰新焙上品者請將產地斤重開列清單連同樣茶逕交本棧議價銀貨兩訖概不拖欠外埠客商亦可由錢塘分棧轉寄",1.06,43],
      ["鼎豐通商銀行",d.text[9]+"　總行申江黃浦津十九號分行夏口金陵錢塘各埠均通電匯",1.5,55],
      ["本報訂閱簡章",d.text[24],1.02,39]
    ];
    function band(list,end,y){
      const unit=(end-22)/list.reduce((a,r)=>a+r[2],0);
      for(const [j,[head,body,width,size]] of list.entries()){
        const x=end-unit*width;
        const b=box(x,y,end-x,584,"",18,"border-right:1px solid","run");
        const t=document.createElement("b");t.dataset.inkRole="display";
        t.style.cssText=[bold,kai,brush,"font-family:PressSans;font-weight:800"][j%4]+";font-size:"+size*.74+"px;line-height:1.51;letter-spacing:"+Math.min(15,(558-size*.74*head.length)/head.length)+"px";
        t.textContent=head;
        b.append(t);fit(b,body,true,1.10);end=x;
      }
    }
    band(ads.slice(0,7),815,38);
    box(21,621,958,3,"",16,"border-bottom:2px solid");
    band(ads.slice(7),978,625);
  }
  function official() {
    paper(1410,kan,"按左叶印面三等分，右侧约七分之一为报额、期号、日期与印行机关。略去缩微片标尺和右侧隔页。",n===1);
    box(58,60,884,1280,"",18,"","line");
    box(813,61,128,1278,"",20,"border-left:3px solid");
    vert(814,70,126,260,"官報",86,brush);
    vert(814,330,126,243,issue,23,bold+";border-bottom:2px solid");
    vert(814,590,126,414,date,26);
    vert(814,1012,126,316,"印刷局",69,kai);
    const pieces=split(d.text,3);
    for(let i=0;i<3;i++){
      const y=62+425*i;
      const b=box(60,y,753,425,"",20,"padding:9px;gap:10px;"+(i?"border-top:1.5px solid":""),"run");
      if(i<2){
        const t=document.createElement("b");t.dataset.inkRole="display";t.style.cssText="font-size:30px;border-left:1px solid;padding:7px;letter-spacing:22px";
        t.textContent=["敕令","告示"][i];b.append(t);
      }
      fit(b,pieces[i]);
    }
  }
  function plainCover() {
    paper(1242,police,"以第107期目录缩图定比例。大字中轴、右上年款、左下小字号。延长刊名时收小字面。",n===2);
    vert(323,66,350,1100,title,Math.floor(1040/title.length),kai+";letter-spacing:6px");
    vert(778,72,90,884,date,44,bold+";letter-spacing:10px");
    vert(890,70,40,610,"聯邦虛都內務省警保局",23);
    vert(162,681,60,494,issue,Math.min(36,478/issue.length),bold);
    vert(124,752,30,330,"警保局編印",21);
  }
  function daily(singapore) {
    const ref=singapore?lat:news;
    paper(singapore?1145:1075,ref,singapore?"上方两侧小字夹报头，下有一线横排信息，主体通高竖栏。":"右侧独立日期条。报额左右放小字，下接横条与通高竖排。版外保留本报号数。",[5,23].includes(n));
    const w=singapore?955:883, end=singapore?1117:963, top=singapore?281:215;
    box(22,21,956,end-20,"",20,"","line");
    const offset=[6,7,8,25].includes(n)?1:0, a=d.text.slice(offset);
    fit(box(31,37,245,top-73),a[0]);
    fit(box(w-240,37,247,top-73),a[1]);
    box(277,28,w-521,40,rev(issue),27,bold);
    box(277,64,w-521,top-109,rev(title),Math.min(107,(w-525)/title.length),brush);
    box(23,top-33,w,32,date+"　　　　"+d.theme,18,"letter-spacing:2px;border-bottom:2px solid");
    if(!singapore) {
      vert(24+w,23,953-w,end-24,date+"　"+issue+"　第一張",27,bold+";border-left:2px solid;letter-spacing:5px");
      box(60,968,880,93,rev("本報"+issue),55,bold+";letter-spacing:10px");
    }
    const main=box(33,top+10,w-22,end-top-21,"",18,"gap:7px","run");
    const part=split(a.slice(2),3);
    for(let j=0;j<3;j++){
      const t=document.createElement("div");
      t.style.cssText="height:100%;flex:"+part[j].length+(j?";border-right:1px solid;padding-right:4px":"");
      main.append(t);fit(t,part[j],true,1.16);
    }
  }
  function paris() {
    paper(1329,temps,"中文报额，外文按刊物定名酌排。复现双耳、六个等宽栏及版心约七成处的副刊分线。以中文横排替代法文，按篇幅调字号。",[4,35].includes(n));
    box(38,13,924,32,issue+"　　　　"+date,19,bold,"rule");
    const sub=n===4||n===35;
    box(250,45,500,sub?73:105,rev(title),sub?51:69,brush+";letter-spacing:5px");
    if(sub)box(250,118,500,33,d.foreign[0],27,black);
    const a=d.text.slice([6,7].includes(n)?1:0);
    fit(box(40,54,204,93),a[0],false);
    fit(box(754,54,204,93),a[1],false);
    box(37,154,925,4,"",20,"border-bottom:2px solid");
    box(37,930,925,8,"",20,"border-bottom:6px double");
    const cut=2+Math.floor((a.length-2)*.71);
    const cols=split(a.slice(2,cut),6);
    for(let j=0;j<6;j++){
      const x=37+154.3*j;
      if(j) box(x,159,1,770,"",10,"border-left:1px solid");
      const head=j===0?d.theme:j%2?"":"本 報 專 電";
      if(head)box(x+4,168,146,63,head,18,bold,"rule");
      fit(box(x+5,head?241:167,144,head?683:755),cols[j],false,1.16);
    }
    const last=split(a.slice(cut),6);
    for(let j=0;j<6;j++){
      const x=37+154.3*j;
      if(j)box(x,940,1,334,"",10,"border-left:1px solid");
      if(!j)box(x+5,946,144,50,"本 報 附 刊",18,bold,"rule");
      fit(box(x+5,j?946:1001,144,j?330:275),last[j],false,1.16);
    }
  }
  function illustrated() {
    paper(1333,pict,"刊名下置三段刊期带，图版占宽约81%、高约76%，图下两行图说。改用存本图版，依竖框裁切。",[15,22].includes(n));
    const [name,subject,index]=n===22?[d.foreign[0].toUpperCase(),"會寧混同江鐵路大橋",0]:
      [d.foreign[1].toUpperCase(),"膠澳灣第一浴場",0];
    box(160,4,680,76,rev(title),51,brush+";letter-spacing:10px");
    box(80,77,840,45,name,28,old+";font-weight:700;letter-spacing:1px","rule2");
    box(82,121,836,53,title+"　　　　"+date+"　　　　"+issue,17,bold,"rule2");
    photo(104,202,810,1010,d.art[index],subject);
    box(109,1224,800,38,subject,22,bold+";letter-spacing:3px");
    box(109,1262,800,26,d.theme,16,"letter-spacing:2px");
  }
  function books() {
    if(n===18) {
      paper(2200,["早稻田大学藏《京报》第一册扫描封皮","WUL-bunko19_f0044_0019_京報.pdf"],"裁去摄影底板，保留窄长黄封皮，左上朱字、右侧墨书、下方竖印。左上题名扩为六字。");
      page.style.background="#d8b566";
      vert(58,172,217,852,title,133,kai+";color:#983e24");
      vert(187,1037,100,440,issue,58,kai);
      vert(699,95,176,1940,"承憲十一年七月十九日　提塘密件",103,kai);
      vert(517,169,150,1920,"又　抄錄官報刪餘對核十七秒落差",88,brush);
      vert(384,1280,110,692,"京畿秘房鈔印",66,"border:8px double;color:#9d341d");
      vert(89,1840,144,178,"密",81,"border:5px double;color:#394e3d");
      return;
    }
    paper(1235,young,"保留刊名、右肩日期与中央圆形图版。原握手地球图换为本号书街照片。");
    box(90,166,650,126,rev(title),Math.min(84,595/title.length),bold+";letter-spacing:5px");
    vert(727,97,42,440,date+"出版",21);
    photo(190,370,442,442,d.art[0],"書街","border-radius:50%");
    box(120,892,580,48,rev(issue),26,"letter-spacing:9px");
    box(105,982,610,55,rev(d.theme),25,bold+";letter-spacing:5px");
  }
  function womenIndex() {
    paper(1369,women,"按第一张目录的阶梯形竖列、点引线、下缘页次与右侧卷期排印。花枝位置改用馆藏花卉图局部，条目依本期主题重编。");
    photo(475,257,330,128,editions["NP-22"].art.at(-1),"花卉");
    vert(770,471,45,547,title+"　第九卷第十號",27,bold);
    const entries=["嶺南女工與新式家政","海關新稅則與居家應變","女子與商科","女工儲蓄合作社","六載之成績","打字實訓","複式簿記","金秋課子圖","自治與家政","秋燥食養","磚灶排煙之改良","女學通信","桂洲新廈","毛線折頁","編後記"];
    let x=750;
    entries.forEach((s,i)=>{
      const size=[32,21,36,33,21,22,23,33,31,24,20,20,22,20,20][i],y=i<7?417:648;
      x-=size+11;
      const h=s.length*size+20;
      vert(x-3,y,size+15,h,s,size,bold);
      box(x+size/2,y+h,2,1012-y-h,"",10,"border-left:3px dotted");
      vert(x,1020,size+6,147,["林婉貞","周慧芳","編輯部","女工社","本社","申江","女校","圖版","本社","本社","番禺","本社","圖版","附錄","本社"][i]+"（"+cn(String(i+1))+"）",18);
    });
  }
  function science() {
    paper(1409,sci,"上方英文、中央朱蓝两色题字、下方五行倒梯形提要。原件藏书章不复刻。",n===11);
    page.style.background="#eee3cf";page.style.color="#28394e";
    const [name,key,pub,...list]={
      11:["SCIENCE","理化","帝國理化學士院","金陵申江錢塘一等三角鎖測量","因瓦基線尺之改正實錄","恒溫烘箱之失重試驗","纖維回潮之計量","平爐冶金"],
    }[n];
    const red="color:#993639;";
    box(40,126,920,172,name,Math.min(157,1350/name.length),old);
    box(130,295,385,388,key[0],288,kai+";"+red).dataset.reading=key;
    box(510,260,360,455,key[1],302,brush).dataset.reading="";
    box(245,711,510,66,"本 期 要 目",45,red+bold);
    list.forEach((s,j)=>box(100,778+j*53,800,63,s,39,(j%2?red:"")+bold+";letter-spacing:6px"));
    box(60,1117,880,58,date,27,red);
    box(60,1170,880,67,pub+"發行",39,bold);
    box(60,1245,880,68,title+"　　　"+issue,27,red);
  }
  function national() {
    paper(1387,geo,"依一月号三层题名、上方卷期标与下方价签、六组目录和社名。橡叶和地球雕花用花饰铅字近似。");
    page.style.background="#eeba48";
    box(61,53,878,1290,"",20,"background:#f6e8c9");
    box(61,53,878,1290,"",20,"border:10px double");
    for(const x of [81,854])vert(x,145,62,1100,"※◆".repeat(9),42,old+";line-height:1");
    for(const y of [74,1256])box(98,y,800,65,"※ ◇ ◆ ◇ ◆ ◇ ※ ◇ ※ ◇ ◆",46,old);
    for(const [x,y,t] of [[133,78,"VOLUME VIII"],[623,78,"NUMBER XII"],[133,1266,"總第九十六期"],[623,1266,"每冊四角"]])
      box(x,y,243,48,t,24,bold+";background:#eeba48;border:2px solid;border-radius:48%");
    box(168,152,664,1094,"",16,"border:8px double");
    ["THE EURASIAN","OVERLAND","MAGAZINE"].forEach((s,i)=>box(182,187+102*i,636,105,s,i?99:73,old+";font-weight:700;letter-spacing:-2px"));
    box(183,510,632,49,title+"　　乙丑十二月",24,bold);
    box(184,578,630,50,"CONTENTS",31,old+";letter-spacing:4px");
    ["天山北麓準軌防雪工程實錄","封雪前蔥嶺達坂犛牛互市紀行","鄂爾渾河谷秋獵","烏爾嘎至會寧三角網測繪記","紅松斜撐防雪木柵","關東幹線旋翼除雪"].forEach((s,j)=>{
      box(199,635+j*78,606,42,s,28,bold+";justify-content:flex-start");
      box(217,678+j*78,564,26,["工程地理","邊疆紀行","漠北風物","測繪記","附圖","冬運記事"][j],17,"justify-content:flex-end;letter-spacing:5px");
    });
    box(185,1111,630,86,"PUBLISHED BY THE　\nEURASIAN GEOGRAPHICAL SOCIETY",26,old+";white-space:pre;font-weight:700");
  }
  function financial() {
    paper(1470,bank,"英文弧题、横排中文刊名、图片两侧分列卷期，下半版两组竖目夹专号。建筑照借用《帝都时报》议院图。",false);
    const letters="EXCHANGE & BOND WEEKLY";
    [...letters].forEach((c,i)=>{
      const a=(i/(letters.length-1)-.5)*.88;
      box(466+975*Math.sin(a),20+975*(1-Math.cos(a)),68,90,c,62,old+";transform:rotate("+a+"rad);font-weight:700").dataset.reading=i?"":letters;
    });
    box(263,115,474,54,"FEDERAL CAPITAL",30,bold+";letter-spacing:5px");
    box(44,168,912,200,rev(title),116,kai);
    box(88,354,824,72,rev(date+"發行"),31,bold+";letter-spacing:9px");
    photo(123,441,754,414,editions["NP-04"].art[0],"聯邦議院");
    vert(890,457,74,385,"周三刊",34,bold+";letter-spacing:26px");
    vert(35,457,74,395,"第六一六期",34,bold+";letter-spacing:18px");
    vert(408,886,179,462,"關稅債票專號",60,kai+";border-inline:0;border-block:6px double;letter-spacing:10px");
    for(const i of [0,1]){
      const x=i?103:604;
      box(x,887,286,67,i?"目　要":"期　本",36,bold,"rule2");
      const list=i?["外幣及匯兌口岸","即期電匯賣價","一月期遠期鎖匯","兩月期遠期鎖匯","本週匯價變動","英鎊與官圓"]:["搶關結匯潮與關稅債票","申江直沽三晉聯席","銀號票莊結匯通知","聯邦虛都電匯牌價","上海外匯市況","各埠匯兌商訊"];
      list.forEach((s,k)=>vert(x+235-46*k,974,44,371,s,28,"justify-content:flex-start"));
    }
    box(90,1367,820,74,rev("銀匯與公債周刊社發行"),27,bold+";letter-spacing:9px");
  }
  function economist() {
    paper(1580,["The Economist 创刊号 1843.09.02","The_Economist_First_Issue.png"],"以创刊号作早期版系试验。上方哥特刊名、日期线、左栏双列小目录、右栏中下部数字表。与设定年份相距较远，待校同期版。",false);
    box(30,16,940,140,rev(title),87,brush+";letter-spacing:12px");
    box(30,145,940,51,d.foreign[0],38,black);
    box(65,202,870,50,d.theme,22);
    box(33,264,934,55,issue+"　　　　　　"+date+"　　　　　　申江",24,"border-top:2px solid","rule2");
    box(498,321,2,1210,"",18,"border-right:1px solid");
    box(34,328,456,51,"本　期　要　目",23,bold);
    for(const [i,item] of d.heads.slice(0,4).entries())box(42+i%2*229,375+Math.floor(i/2)*47,219,47,item,16,"justify-content:flex-start","rule");
    box(40,487,442,82,"新稅則與公債實證專考",29,bold);
    const a=split(d.text,3);
    fit(box(40,580,442,951),a[0],false);
    fit(box(515,331,444,610),a[1],false);
    box(525,954,421,150,"冬季渤海冰險加費\n最低　　四成半\n最高　　八　成",22,"white-space:pre;border-block:2px solid");
    fit(box(515,1117,444,408),a[2],false);
  }
  function lancet() {
    paper(1481,["The Lancet 首期封面","The_Lancet_first_issue.jpg"],"依据早期题名页的两行疏排铅字、短双线期号、小字出版项。暂缺同年本。",false);
    box(70,163,860,100,"THE",71,old+";font-weight:bold;letter-spacing:24px");
    box(40,349,920,113,"LANCET.",74,old+";font-weight:bold;letter-spacing:14px");
    box(291,644,418,59,issue,23,bold+";border-top:4px double","rule2");
    box(110,897,780,55,title,34,bold);
    box(120,978,760,49,d.theme,25,bold);
    box(90,1045,820,55,"申江　番禺　夏口",25);
    box(152,1154,696,48,date,24);
  }
  function society() {
    paper(1271,["Proceedings of the Society for Psychical Research 第三卷索引首页","Proceedings_of_the_Society_for_Psychical_Research._Vol._3.pdf"],"依索引首页排两行西文题、双短线、字母分段、点线与页次。换入帝国会务条目，页码仅供试排。");
    box(190,193,605,57,"PROCEEDINGS　OF　THE",26,old+";font-weight:bold");
    box(140,251,700,57,"IMPERIAL SOCIETY FOR PSYCHICAL RESEARCH.",27,old+";font-weight:bold");
    box(382,337,213,74,"I N D E X",26,bold+";border-block:2px solid");
    const rows=["感應之記錄","各地通信","見者與記者之別","觀測時刻校勘","天候與地點","同座諸人之紀錄","封緘日期","異文校讎","測微記事","鐘表之校正","學會通信摘要","來稿簡則","附記","口述筆錄之歧異","原件查驗","記憶與聯想","書牘存目","觀測者須知"];
    for (const [i,s] of rows.entries()) {
      if (i===0||i===7)box(343,i?721:435,293,34,i?"B.":"A.",20,bold);
      const b=box(205,481+i*31+(i>=7?91:0),592,30,s,19,"","strip");
      b.append(document.createElement("i"),String(i*4+1));
    }
    box(171,1155,660,51,title+"　　"+d.issue,20);
  }
  function medical() {
    paper(1270,["《中医杂志》1926 第一期 封面","NLC404-01J000454-9788_中醫雜誌_1926年1期.pdf"],"据相邻年份实物的左期号、中书名、右机构落款三条轴线试排。省略后加的馆藏戳记。",false);
    vert(380,136,257,954,title,101,kai+";letter-spacing:8px");
    vert(672,212,120,815,"蘭台本草醫政編輯所",75,kai);
    vert(232,615,100,366,"第二百號",73,kai);
  }
  function morning() {
    paper(705,["《读卖新闻》1874.11.02 创刊号","Yomiuri_Shimbun_first_issue.jpg"],"早期版面横长两段，报头嵌于右上，短竖线隔开分类。保留中文原文，省略日文振假名，待校同期版。",false);
    box(15,17,970,671,"",20,"","line");
    box(16,347,968,4,"",14,"border-bottom:2px solid");
    box(906,18,76,330,"",18,"border-left:1.5px solid");
    vert(914,24,57,187,title,Math.min(29,178/title.length),bold);
    vert(917,219,50,120,issue,14);
    const a=split(d.text.slice(n===8?1:0,n===17?23:undefined),3);
    fit(box(387,27,469,312),a[0]);
    vert(862,20,43,328,"雜　報",23,"border-left:1px solid");
    vert(352,20,31,326,"說　論",19,"border-inline:1px solid");
    fit(box(24,27,320,312),a[1]);
    fit(box(23,358,953,319),a[2]);
  }
  function commerce() {
    paper(1545,["《叻报》1925.01.16 第一版","Lat_Pau,_16_January_1925.jpg"],"参照顶栏通广告、双耳中英报头、左图右文、末段居中大图的分区。糕饼、乳品位置改排帝国埠市商业告白，配图取自库内同类资料。",n===23);
    const ad=n===23;
    box(28,32,944,148,ad?"南洋僑批聯盟急賑免佣":"南市仙樂書場珍珠塔",75,brush,"rule");
    box(30,181,940,40,issue+"　　　　"+date+"　　　　星期"+(ad?"六":"五"),21,bold,"rule");
    box(24,221,952,1275,"",24,"","line");
    for (const j of [0,1]){
      box(j?781:24,222,j?193:211,392,"",14,j?"border-left:2px solid":"border-right:2px solid");
      fit(box(j?792:35,232,j?171:190,372),d.text[j]);
    }
    box(236,216,540,172,rev(ad?"僑商":"紗布"),108,brush);
    box(245,368,525,48,rev(title),33,bold+";letter-spacing:6px");
    box(246,418,525,61,d.foreign[0].toUpperCase(),ad?20:24,old+";font-weight:700");
    box(251,471,514,51,"Chinese Daily Newspaper.",36,old+";font-weight:700");
    box(246,524,525,70,ad?"CANTON,　AUG. 5, 1922":"HUJIANG,　MAY 12, 1922",28,old+";font-weight:bold");
    box(25,610,949,339,"",20,"border-block:3px solid");
    photo(47,634,420,230,ad?editions["NP-06"].art[2]:editions["NP-04"].art[2],ad?"港埠":"棉紡");
    box(39,874,438,67,ad?"番禺海運各埠代收賑款":"江海鼎豐紡織實業總行",25,bold);
    box(481,613,180,333,"",20,"border-inline:2px solid");
    fit(box(491,633,159,293),d.text[2]);
    fit(box(672,633,287,293),d.text[3]+d.text[4]);
    box(36,962,925,74,ad?"OVERSEAS REMITTANCE AGENCY":"KIANGHAI COTTON MILLS",44,bold);
    photo(373,1044,253,262,ad?editions["NP-19"].art[2]:editions["NP-34"].art[0],ad?"江運":"女學");
    fit(box(380,1320,240,155),d.text[5]);
    fit(box(42,1053,310,413),d.text[6]+d.text[7]);
    fit(box(643,1053,306,413),d.text[8]+d.text[9]);
  }
  function train() {
    paper(1398,["The Railway Magazine 1901.10 封面","The_Railway_Magazine_October_1901_cover_688.jpg"],"沿用原件车站黑版、墙面定价和下栏。中文刊头用重宋错行排印，右格列特大号。四版正文见旧样刊。");
    page.style.background="#fbf3dd";
    // Isolate the black key plate in CSS. Cyan/lighten fixes G and B at 255,
    // leaving only red-channel density. No knockout panels beneath the new ink.
    const plate=box(0,0,1000,1398);
    plate.style.cssText+=";background:cyan url(railway-1901.jpg) center/100% 100% no-repeat;background-blend-mode:lighten;filter:grayscale(1) brightness(.56) contrast(17);mix-blend-mode:multiply;clip-path:polygon(9.7% 7.6%,91.4% 8.1%,90.4% 94%,9.5% 93.6%)";
    const red="color:#bc4724;mix-blend-mode:multiply;";
    // Coordinates in the 688 x 962 facsimile. Keep the masthead fixed across issues.
    document.fonts.add(new FontFace("PressTitle",'url("type/PressTitle.woff")',{weight:"200 900"}));
    const k=1000/688;
    function imprint(x,y,w,h,text,face=kai,skew=0) {
      const el=box(x*k,y*k,200,130,text,90,red+face);
      el.style.transformOrigin="0 0";
      el.dataset.print=JSON.stringify([w*k,h*k,skew]);
      return el;
    }
    const heavy="font-family:PressTitle;font-weight:900;";
    const sumi=heavy+"color:#181513;";
    const edition={headline:"十圓可遊西湖否",price:"八分",label:"春季特大號"};
    const mast=[
      [104,111,208,141,0,2,sumi],
      [314,179,52,68,2,3,heavy],
      [365,139,219,110,3,5,sumi],
      [228,254,362,112,5,8,heavy]
    ];
    for(const [x,y,w,h,start,end,style] of mast){
      const el=imprint(x,y,w,h,title.slice(start,end),style);
      el.dataset.reading=start?"":title;
    }
    imprint(367,384,165,20,edition.headline,sumi);
    imprint(126,466,61,23,"定價",kai,17);
    imprint(113,495,88,28,edition.price,kai,12);
    imprint(97,828,97,20,d.issue,heavy);
    imprint(249,827,194,23,date,heavy);
    imprint(497,828,98,20,edition.label,heavy);
    imprint(87,879,515,14,"申江四馬路望平街　滬渝鐵道遊覽社發行",kai);
  }
  function geology() {
    paper(1443,["《地学杂志》1913 第三十八号 封面","CADAL03021450_地學雜誌.djvu"],"上方学会名右读，圆图与斜向题带叠排，下缘两行日期与卷次。地球网纹换用峡江实景。");
    box(55,54,890,184,rev("帝國地質調查所"),115,kai);
    photo(75,300,829,829,editions["NP-19"].art[1],"夔門","border-radius:50%");
    box(42,498,917,342,"",24,"transform:skewY(-34deg);background:#faf7ed");
    box(42,498,917,342,"",24,"transform:skewY(-34deg);border-block:3px solid");
    [...title].forEach((t,j)=>box(803-j*126,324+j*85,133,186,t,119,brush).dataset.reading=j?"":title);
    box(55,1190,890,80,rev(date),52,bold);
    box(55,1280,890,80,rev("本誌"+issue),52,bold);
  }
  function heritage() {
    paper(1596,["《国粹学报》学篇等 第四册汇编封面","SSID-12710350_國粹學報_4_學篇_文篇_叢談_撰錄.pdf"],"题名居中，右上分列部目与年份，左侧两印。所见为汇编封皮，不能推作初版。",false);
    page.style.background="#d1b698";
    vert(362,175,217,715,title,88,"font-family:PressFang;font-weight:700");
    vert(405,935,133,225,"營造學社主編",34);
    vert(432,1350,88,180,"經緯書局",34,kai);
    box(773,169,184,555,"",20,"border-right:2px solid;border-top:2px solid");
    vert(810,195,55,211,"木作　營造",32);
    vert(751,195,55,211,"圖說　撰錄",32);
    vert(783,426,68,178,cn(year),30);
    for(const y of [510,658])vert(293,y,54,108,y===510?"魯班":"尺法",27,"border:4px double;color:#974630");
  }
  function register() {
    paper(2240,["Lloyd’s List 第560号 1740.01.02 表页","Lloyd's_List,_N.°_560.jpg"],"极早期表页结构试验。眉题与告白下约四成宽为左栏，右栏三块，主表占中下段，尾注在下。表值直接抽自对应存本首表，尚待民初同类印本。",false);
    box(49,27,902,85,title+"　"+issue,44,bold,"rule2");
    box(49,114,902,60,date,34,bold,"rule");
    const a=d.text.slice(n===25?1:0);
    fit(box(52,192,896,152),a[0],false);
    box(48,367,904,684,"",12,"border-block:4px solid");
    box(401,369,2,682,"",18,"border-left:2px solid");
    fit(box(53,382,330,651),a[1]+a[2],false);
    for(let i=0;i<3;i++){
      fit(box(417,391+i*226,519,188),a[3+i],false);
      if(i)box(400,363+i*226,552,3,"",12,"border-top:2px solid");
    }
    box(49,1063,902,87,d.theme,34,bold,"rule2");
    const columns={10:[0,1,2,3],24:[0,1,2,4],25:[0,1,2,4],26:[0,1,2,3],27:[0,2,3,4],28:[0,1,2,3]}[n];
    const count=d.prices.length;
    const cellH=550/count;
    d.prices.forEach((r,i)=>columns.forEach((k,j)=>{
      box(49+225*j,1152+i*cellH,225,cellH,r[k],i?22:23,(j?"border-left:1px solid;":"")+(i?"":"font-weight:bold;border-bottom:2px solid"));
    }));
    box(49,1703,902,3,"",20,"border-bottom:3px solid");
    fit(box(52,1720,895,259),a[6]+a[7],false);
    box(49,2001,902,177,"",24,"border-top:3px solid;border-bottom:1px solid");
    fit(box(52,2016,895,140),a[8],false);
  }
  function engineering() {
    paper(1458,["《工程》1925 第一卷第二期 扫描第2页","https://commons.wikimedia.org/w/index.php?title=File:NLC404-00J002508-89162_工程_1925年年第一卷第二期.pdf&page=2"],"采用第二叶学会名、大字横题、两行英文、卷期行、矩形目录和下方出版项。原封底部馆印略去。",n===12);
    const marine=n===30;
    const pub=marine?"珠江船政工程學會":"申江工部建築學會";
    box(133,154,668,120,pub+"會刊",60,kai);
    box(124,205,674,419,marine?"船政":"建築",253,brush+";letter-spacing:26px");
    box(130,572,670,88,"THE JOURNAL OF\n"+(marine?"THE MARINE ENGINEERING SOCIETY.":"THE IMPERIAL ENGINEERING SOCIETY."),32,old+";font-weight:bold;white-space:pre");
    box(130,653,670,57,issue+"　　　"+date,25,bold);
    box(150,707,612,39,marine?"Vol. IX.　No. 11　　　　　　　　　 Nov. 1924":"Vol. XI.　No. 5　　　　　　　　　 May 1923",22,old);
    box(152,749,610,311,"",20,"","line");
    box(230,774,450,55,"本  號  要  目",34,bold+";letter-spacing:9px");
    const lines=marine?["杜拉鋁硬式飛艇錨塔","船政專論","西江淺吃水隧道式雙槳輪","羅星塔水槽阻力試驗","船政學會記事"]:
      ["江淮災後防洪閘之設計","壬戌大汛水文基準","巴蜀山城往復式索道","鋼絲繩安全係數之計算","附藍曬折頁三張"];
    lines.forEach((s,i)=>{
      box(173,842+i*40,411,39,s,25,bold+";justify-content:flex-start");
      box(579,842+i*40,157,39,["本會","調查組","工程組","試驗組","編輯處"][i],23,bold+";justify-content:flex-end");
    });
    box(125,1068,666,59,pub+"發行",32,bold+";letter-spacing:7px");
    box(130,1127,663,68,title,26,"letter-spacing:9px");
    box(144,1220,635,72,d.theme,24,"border-top:4px double");
  }
  function labour() {
    paper(1440,["《劳动界》1920.10.03 第八册 · 上海档案馆图5","https://www.shda.gov.cn/dawh/hsda/202607/t20260702_76599.html"],"据图五右侧报额、栏名、黑点起题与下方署名排印。三字大题改为「勞工報」，全称补在出版栏。");
    box(641,117,239,1262,"",22,"border-inline:3px solid");
    vert(652,125,218,735,"勞工報",145,bold+";letter-spacing:61px");
    box(643,853,234,165,rev(issue)+"\n"+rev("四月二十五日"),29,bold+";line-height:1.8;white-space:pre;border-block:2px solid");
    vert(670,1038,175,327,title+"　每星期日出版　夏口　申江　萍鄉　撫順　自貢",32,bold+";text-align:start");
    vert(515,341,100,336,"社　論",67,bold);
    vert(388,190,107,781,"● 算清八小時做工的賬",48,bold);
    vert(402,1079,76,206,"本報同人",34);
    fit(box(61,118,332,1257),d.text.slice(1,4).join("　"));
  }
  function guardian() {
    paper(1320,["Manchester Guardian 1821.05.05 创刊号 · 卫报档案馆","https://www.theguardian.com/gnm-archive/2005/aug/19/1"],"按早期创刊号的报额位置、哥特副题、日期双线、通高六栏和左二栏的装饰位置试排。原分类广告换入本号商情和公议，花饰代图。",false);
    box(66,74,790,84,rev(title),57,brush+";letter-spacing:9px");
    box(57,159,856,38,d.foreign[0],27,black+";border-top:1px solid","rule");
    box(57,197,856,32,issue+"　　　　　　　　　"+date+"　　　　　　　　　每份三分",19,bold,"rule2");
    const parts=split(d.text.slice(1),6);
    parts.forEach((s,j)=>{
      const x=57+143*j;
      if(j)box(x,231,1,988,"",18,"border-left:1px solid");
      const seg=s.split("　");
      let y=239;
      const end=1220, ornament=j===0?1:j===1?3:0;
      const unit=(end-y-ornament*45-seg.length*13)/s.length;
      seg.forEach((t,i)=>{
        const h=t.length*unit;
        if(i<ornament){
          box(x+7,y,129,45,i===1?"◆":"※　※",29,old);
          y+=45;
        }
        fit(box(x+5,y,133,h),t,false,1.1);
        box(x+14,y+h+4,115,1,"",16,"border-bottom:1px solid");
        y+=h+13;
      });
    });
  }
  function moniteur() {
    paper(1614,["Le Moniteur universel 合订索引 扫描第7页","https://commons.wikimedia.org/w/index.php?title=File%3ALe_Moniteur_universel_(IA_lemoniteuruniver18261831pari).pdf&page=7"],"合订本年表两组对称三栏，左记门类、中列摘要、右为索引序号。换入本号交通调度资料，序号仅作试排。",false);
    box(80,26,840,141,"TABLE CHRONOLOGIQUE\nET ANALYTIQUE",48,old+";font-weight:700;line-height:1.42;white-space:pre");
    box(55,166,890,86,title+"　"+issue,32,bold+";letter-spacing:5px");
    fit(box(64,248,870,90),d.text[0],false);
    box(70,345,860,61,date,21,old);
    const sections=split(d.text.slice(1),2);
    for(const [j,s] of sections.entries()) {
      const x=39+j*461;
      box(x,412,464,1150,"",24,"","line");
      for(const offset of [76,402])box(x+offset,414,1,1146,"",10,"border-left:1px solid");
      box(x,413,463,67,"門類　　　　冬 季 調 度 摘 要　　　　號",21,bold,"rule");
      let y=494;
      const entries=s.split("　");
      entries.forEach((t,i)=>{
        const h=1050*t.length/s.length;
        box(x+4,y,69,41,j?"乙":"甲",19,bold);
        fit(box(x+83,y,311,h-6),t,false,1.12);
        box(x+405,y,54,41,String(i+1),20,old);
        y+=h;
      });
    }
  }
  // Index by the canonical NP serial. SP-01 follows NP-38.
  const renderers=[
    null,official,plainCover,moniteur,paris,()=>daily(false),paris,guardian,morning,economist,
    register,science,engineering,lancet,society,illustrated,books,morning,books,train,
    financial,shunPao,illustrated,commerce,register,register,register,
    register,register,commerce,engineering,national,labour,()=>daily(true),womenIndex,
    paris,paris,medical,heritage,geology
  ];
  renderers[n]();
  // Choose one face per composed line before fitting. Never mix partial CJK faces.
  const used=new Set(["PressReader"]);
  for(const el of page.querySelectorAll("[data-ink-role]")){
    const style=getComputedStyle(el);
    let face=style.fontFamily.replace(/^Press/,"");
    if(face==="Roman" && Number(style.fontWeight)>=600)face="RomanBold";
    const candidates=face==="Brush"?["Brush","Kai"]:[face];
    const value=el.textContent.replace(/[\r\n\t]/g,"");
    if(face!=="Title")face=candidates.find(f=>pressCoverage[f] && [...value].every(c=>pressCoverage[f].includes(c)))||"Reader";
    el.style.fontFamily="Press"+face;
    if(face==="RomanBold")el.style.fontWeight="400";
    used.add("Press"+face);
  }
  await Promise.all([...used].map(async family=>{
    if(!(await document.fonts.load("20px "+family)).length)throw Error("Missing face "+family);
  }));
  // Only fit complete paragraphs. Measure unscaled type after local faces load.
  await document.fonts.ready;
  for(const el of page.querySelectorAll("[data-print]")){
    const [w,h,skew]=JSON.parse(el.dataset.print);
    const ctx=document.createElement("canvas").getContext("2d");
    ctx.font=getComputedStyle(el).fontWeight+" 90px "+el.style.fontFamily;
    const m=ctx.measureText(el.textContent);
    el.style.width=Math.ceil(m.width+4)+"px";
    el.style.transform="skewY("+skew+"deg) scale("+w/(m.width+4)+","+h/(m.actualBoundingBoxAscent+m.actualBoundingBoxDescent)+")";
    el.style.translate="0 "+(-65*h/(m.actualBoundingBoxAscent+m.actualBoundingBoxDescent)+h/2)+"px";
  }
  const limits=fill.map(el=>({el,lo:3,hi:55}));
  for(let i=0;i<10;i++) {
    for(const r of limits) {
      r.mid=(r.lo+r.hi)/2;
      r.el.style.fontSize=r.mid+"px";
    }
    for(const r of limits){
      const {el,mid}=r;
      if(el.scrollWidth>el.clientWidth || el.scrollHeight>el.clientHeight) r.hi=mid;
      else r.lo=mid;
    }
  }
  for(const {el,lo} of limits)el.style.fontSize=(lo-.08)+"px";
  const style=document.createElement("style");
  style.textContent="@page{size:1000px "+height+"px}";
  document.head.append(style);
  let original=false;
  function resize(){
    const scale=original?1:Math.min(1,(document.querySelector("main").clientWidth-16)/1000);
    $("holder").style.cssText="width:"+scale*1000+"px;height:"+height*scale+"px";
    page.style.transform="scale("+scale+")";
    $("zoom").textContent=original?"适宽":"原大";
  }
  resize();
  window.addEventListener("resize",resize);
  $("zoom").onclick=()=>{ original=!original;resize(); };
  // An accessible reading copy stays in logical order even for reversed mastheads.
  if(d.text) page.dataset.reading=[d.name+"　"+d.issue+"　"+d.date,d.theme,...(d.heads||[]),...(d.text||[]),
    ...(d.prices||[]).map(row=>row.join("　"))].join("\n\n");
  else page.dataset.reading=[d.name,d.issue,d.theme,...[...page.children].map(el=>{
    if("reading" in el.dataset)return el.dataset.reading;
    const value=el.innerText;
    if(/^[※◆◇\s]+$/.test(value))return "";
    return reversed.get(value)||value;
  }).filter(Boolean)].join("\n");
  const ink=document.createElement("script");
  ink.src="../../fonts/letterpress_ink.js";
  ink.onload=()=>{const button=document.querySelector(".press-read-toggle");if(button){button.textContent=d.text?"阅读底稿":"放大文字"; document.querySelector("nav").append(button)}};
  document.body.append(ink);
})();
