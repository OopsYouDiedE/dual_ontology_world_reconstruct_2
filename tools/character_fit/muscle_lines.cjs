// Sculpt sheet coordinates, 1 unit per mm. Paths on the right half are reflected.
// Closed cubic strokes taper at both ends. No fills for lighting or skin tone.
const fs=require('node:fs'),path=require('node:path')
const out=path.resolve(__dirname,'../../docs/design/character_fit/models')
for(const female of [false,true]){
 const name=female?'quer':'detective'
 const paths=[]
 function stroke(x,y,u,v,a,b,w=2){
   const l=Math.hypot(a-x,b-y),dx=(b-y)*w/l,dy=(x-a)*w/l
   paths.push('M'+x+' '+y+'Q'+(u+dx).toFixed(2)+' '+(v+dy).toFixed(2)+' '+a+' '+b+'Q'+(u-dx).toFixed(2)+' '+(v-dy).toFixed(2)+' '+x+' '+y)
 }
 function group(center,mirror,opacity){
   const d=paths.splice(0).join('')
   return (mirror?[1,-1]:[1]).map(s=>'<path transform="translate('+center+' 0) scale('+s+' 1)" opacity="'+opacity+'" d="'+d+'"/>').join('\n')
 }
 let svg='<svg xmlns="http://www.w3.org/2000/svg" width="2520" height="1910" viewBox="0 0 2520 1910"><g fill="#743826">\n'
 // Sternocleidomastoid, clavicle, deltoid and anterior axillary fold.
 if(female){
   stroke(34,406,31,445,12,469)
   stroke(6,482,17,472,43,473,2.5)
   stroke(42,473,60,473,72,467)
   stroke(116,490,143,496,157,526)
   stroke(151,555,133,565,128,596,2.5)
   stroke(162,565,177,615,163,646)
   stroke(83,707,80,722,81,740)
   stroke(69,793,55,847,33,869)
   stroke(27,753,33,782,29,803,1.5)
 }else{
   stroke(36,330,34,367,12,401,2.5)
   stroke(6,411,20,399,48,403,3)
   stroke(44,403,86,404,120,390,2.6)
   stroke(150,410,190,414,207,452,2.4)
   stroke(124,443,143,487,159,508)
   stroke(159,526,148,561,117,578,3)
   stroke(116,578,66,608,12,581,3.2)
   stroke(7,578,4,569,6,552)
   stroke(129,593,108,601,95,620)
   stroke(116,617,104,618,88,636)
   stroke(111,649,99,676,93,694)
   stroke(67,614,78,657,60,702)
   stroke(8,652,27,642,56,648,1.5)
   stroke(12,708,27,701,50,707,1.3)
   stroke(96,790,68,841,32,852,2.4)
   stroke(185,499,210,544,194,573,2.5)
   stroke(213,586,221,645,213,676)
 }
 // Elbow, forearm, knee planes and tibial crest.
 const ex=female?206:248,ey=female?726:700
 stroke(ex-19,ey-38,ex-7,ey-7,ex+10,ey-3,2.4)
 stroke(ex+15,ey-24,ex+11,ey+5,ex+25,ey+42)
 stroke(ex-6,ey+20,ex+39,ey+76,ex+57,ey+155,2.2)
 stroke(ex+76,875,ex+81,899,ex+78,921,1.5)
 const k=female?1273:1237
 stroke(119,1073,150,k-112,118,k-53,2.1)
 stroke(53,1096,90,k-95,75,k-43)
 stroke(74,k-32,66,k-5,85,k+9,2.2)
 stroke(129,k-29,132,k-2,118,k+12)
 stroke(86,k+17,99,k+27,111,k+17)
 stroke(103,k+37,112,k+102,female?142:123,1620,1.8)
 stroke(female?139:123,1708,female?141:119,1746,female?148:122,1767)
 svg+=group(420,true,female ? .43 : .48)
 const n=female?799:755
 stroke(-5,n,0,n+10,4,n,3)
 stroke(0,n+2,1,n+9,0,n+13,1.8)
 stroke(0,female?720:426,2,female?739:479,0,female?772:535,1.8)
 svg+=group(420,false,.52)
 // Scapulae, posterior deltoid, latissimus, lumbar dimples and calf heads.
 const t=female?68:0
 if(!female)stroke(20,396,66,425,119,425,2.3)
 if(female)stroke(103,498,126,494,152,526)
 else stroke(135,427,178,432,197,473)
 stroke(42,454+t,56,493+t,46,(female?600:550),2.3)
 if(!female)stroke(50,553,83,538,103,504)
 if(!female)stroke(147,531,111,578,85,626,2.4)
 stroke(28,647+t,18,727,40,802+t/2)
 stroke(44,826+t/2,57,816+t/2,63,826+t/2,2.3)
 stroke(ex-12,ey-30,ex-15,ey-1,ex+6,ey+12)
 stroke(ex+5,ey+14,ex+12,ey-2,ex+15,ey-22)
 stroke(ex+20,ey+35,ex+56,ey+79,ex+72,ey+156)
 stroke(126,1090,130,k-82,132,k-24)
 stroke(65,k-73,72,k-29,88,k-6)
 stroke(86,k,101,k-13,120,k-8,1.8)
 stroke(107,k+34,111,k+107,91,k+165,2.2)
 stroke(94,k+166,115,k+182,126,k+217)
 stroke(female?153:121,1623,female?166:136,1694,female?157:128,1764)
 svg+=group(2100,true,.42)
 if(female)stroke(0,542,-2,583,0,621,1.9)
 else stroke(0,414,-4,519,0,652,2.3)
 stroke(0,705+t,4,782+t/2,0,822+t/2)
 svg+=group(2100,false,.49)
 // Profile, keeping the arm occlusion clear.
 stroke(28,331+t,13,382+t,-30,416+t)
 stroke(-31,479+t,-5,451+t,31,467+t)
 stroke(-26,501+t,-19,546+t,13,562+t,2.3)
 stroke(14,566+t,40,551+t,48,516+t)
 if(!female){
   stroke(-104,587,-81,595,-48,566,2.8)
   stroke(-88,610,-70,596,-52,598)
   stroke(-89,643,-65,623,-49,626)
 }
 stroke(-20,ey-34,-12,ey-6,6,ey)
 stroke(26,ey-13,34,ey+3,20,ey+41)
 stroke(-6,ey+25,-18,ey+77,-29,ey+144)
 stroke(-44,k-102,-26,k-36,-48,k-10)
 stroke(-49,k+12,-30,k+17,-19,k+41)
 stroke(21,k+15,54,k+107,25,k+175,2.4)
 svg+=group(1260,false,.43)
 fs.writeFileSync(path.join(out,name+'_muscle.svg'),svg+'</g></svg>\n')
}
