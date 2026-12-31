const tracks=[...document.querySelectorAll("audio")],info=document.getElementById("notice");
const nativePlayer=window.webkit?.messageHandlers?.seek;
if(nativePlayer) document.querySelectorAll(".players label").forEach(el=>el.hidden=true);
const picks=document.querySelectorAll(".pick");
tracks.forEach((audio,i)=>{
 const pick=picks[i]; if(!pick||nativePlayer)return;
 const update=()=>pick.hidden=!audio.error;
 audio.onerror=update; audio.onloadedmetadata=update; update();
 pick.querySelector("input").onchange=e=>{
  const file=e.target.files[0]; if(!file)return;
  if(audio.src.startsWith("blob:"))URL.revokeObjectURL(audio.src);
  audio.src=URL.createObjectURL(file);
 };
});
function playbackStatus(text){info.textContent=text}
for(const b of document.querySelectorAll(".cue")) b.onclick=async()=>{
  const index=Number(b.dataset.track),ms=Number(b.dataset.ms);
  document.querySelector(".cue.active")?.classList.remove("active");
  b.classList.add("active");
  if(nativePlayer){nativePlayer.postMessage({index,ms});return}
  tracks.forEach(t=>t.pause());
  const player=tracks[index];
  try{
    player.currentTime=ms/1000;
    await player.play();
    playbackStatus(b.textContent);
  }catch(e){playbackStatus("Không phát được. Kiểm tra file gốc hoặc mở biên bản trong TinyMeet.")}
};
if(nativePlayer){
 const toggle=document.createElement("button");
 toggle.type="button";
 toggle.textContent="Phát / Tạm dừng";
 toggle.onclick=()=>nativePlayer.postMessage({action:"pause"});
 info.before(toggle);
}
