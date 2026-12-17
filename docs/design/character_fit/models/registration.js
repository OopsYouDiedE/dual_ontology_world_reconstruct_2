// Front landmark rows, then independent horizontal translations of each view.
const art=[
 {eye:91,chin:148,groin:514,finger:583,foot:993,axes:[341,776,1181]},
 {eye:171,chin:238,groin:673,finger:774,foot:1289,axes:[218,560,914]}]

// Map a native reference row into the 900 px Blender render. Use the
// same eye/sole calibration for the whole figure and all detail crops.
function registration(actor){
 const r=art[actor],m=projection[actor]
 const ratio=(m.eye-m.foot)/(r.foot-r.eye)*900/1910
 const offset=450+(890-m.foot)*900/1910-r.foot*ratio
 return {ratio,offset,axes:r.axes}
}
