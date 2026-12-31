const byId=id=>document.getElementById(id);
for(const b of document.querySelectorAll("button")) b.onclick=()=>send(b.id);
byId("codex").onchange=()=>send("settings");
function send(action){
 window.webkit.messageHandlers.native.postMessage({action,terms:byId("terms").value,codex:byId("codex").checked});
}
function show(s){
 byId("setup").hidden=s.phase!=="idle";
 byId("live").classList.toggle("hide",s.phase!=="recording");
 byId("status").textContent=s.message;
 byId("project").textContent=s.project||"Chọn thư mục";
 byId("clear").hidden=!s.project;
 byId("codex").checked=s.codex;
 byId("terms").value=s.terms;
 byId("speak").hidden=!s.canSpeak||s.reading;
 byId("silence").hidden=!s.reading;
 byId("speak").parentElement.hidden=!s.canSpeak&&!s.reading;
 byId("retry").textContent=s.codex?"Phân tích bằng Codex":"Tổng hợp trên máy";
 byId("review").hidden=!s.ready;
 byId("retry").hidden=!s.retry;
 byId("history").hidden=s.phase!=="idle";
 byId("folder").hidden=s.phase!=="idle";
}
function meter(m,s,clock){
 byId("mic").value=m;byId("system").value=s;byId("timer").textContent=clock;
}
