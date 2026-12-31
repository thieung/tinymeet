const byId=id=>document.getElementById(id);
for(const b of document.querySelectorAll("button")) b.onclick=()=>send(b.id);
const provider=byId("provider"), model=byId("model");
function modelName(id){
 const names={"Qwen3-4B":"Qwen3 4B","opus":"Claude Opus","sonnet":"Claude Sonnet","haiku":"Claude Haiku"};
 if(names[id])return names[id];
 if(id.startsWith("gpt-"))return id.replace("gpt-","GPT-").replace(/-(astra|sol)$/,(_,n)=>" "+n[0].toUpperCase()+n.slice(1));
 return id.replace(/^gemini-(4-)?/,"").split("-").map(x=>x[0].toUpperCase()+x.slice(1)).join(" · ");
}
provider.onchange=()=>send("provider");
model.onchange=()=>send("settings");
function send(action){
 if(!provider.value)return;
 window.webkit.messageHandlers.native.postMessage({
  action,terms:byId("terms").value,provider:provider.value,model:action==="provider"?null:model.value
 });
}
function showModels(s){
 if(!provider.options.length)for(const p of s.catalog)provider.add(new Option(p.name,p.id));
 provider.value=s.provider;
 const active=s.catalog.find(p=>p.id===s.provider);
 if(model.dataset.provider!==s.provider){
  model.replaceChildren(...active.models.map(id=>new Option(modelName(id),id)));
  model.dataset.provider=s.provider;
 }
 model.value=s.model;
 model.disabled=active.models.length===1;
 const local=s.provider==="qwen";
 byId("privacy").textContent=local?"Chép lời, tổng hợp và đọc biên bản trên máy.":`Gửi lời thoại cho ${active.name} qua CLI đăng nhập bằng tài khoản. Audio ở lại trên máy.`;
 byId("privacy").classList.toggle("remote",!local);
 byId("retry").textContent=(s.retry?"Tổng hợp với ":"Tổng hợp lại với ")+modelName(s.model);
}
function show(s){
 byId("setup").hidden=s.phase!=="idle";
 byId("live").classList.toggle("hide",s.phase!=="recording");
 byId("status").textContent=s.message;
 byId("project").textContent=s.project||"Chọn thư mục";
 byId("clear").hidden=!s.project;
 showModels(s);
 byId("terms").value=s.terms;
 byId("speak").hidden=!s.canSpeak||s.reading;
 byId("silence").hidden=!s.reading;
 byId("speak").parentElement.hidden=!s.canSpeak&&!s.reading;
 byId("review").hidden=!s.ready;
 byId("retry").hidden=!s.ready||s.reading;
 byId("history").hidden=s.phase!=="idle";
 byId("folder").hidden=s.phase!=="idle";
}
function meter(m,s,clock){
 byId("mic").value=m;byId("system").value=s;byId("timer").textContent=clock;
}
