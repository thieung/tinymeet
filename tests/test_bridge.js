// Test the WebKit message contract without launching the app or contacting any CLI.
const {readFileSync} = require("node:fs");
const assert = require("node:assert/strict");
const {runInNewContext} = require("node:vm");
const {execFileSync} = require("node:child_process");
const catalog = require("../assets/providers.json");
const nodes = {};
const messages = [];
function node(id) {
  return nodes[id] ??= {
    id, hidden:false, value: "", options: [], dataset: {}, parentElement: {},
    add(option) { this.options.push(option); },
    replaceChildren(...options) { this.options = options; },
    classList: {toggle() {}}
  };
}
const context = {
  Option: function(label, value) { this.value = value; this.label = label; },
  document: {getElementById: node, querySelectorAll: () => [node("retry"), node("choose")]},
  window: {webkit: {messageHandlers: {native: {postMessage: m => messages.push(m)}}}}
};
runInNewContext(readFileSync(require.resolve("../assets/bridge.js"), "utf8"), context);
function render(id, index=0, extra={}) {
  const {models} = catalog.find(p => p.id === id);
  const input={catalog, provider:id, model:models[index], phase:"idle", ready:true,
                reading:false, retry:false, terms:"", ...extra};
  context.show(JSON.parse(execFileSync(process.argv[2],["--presentation",JSON.stringify(input)])));
  assert.deepEqual(node("model").options.map(o=>o.value), models);
  assert.equal(node("provider").options.length, catalog.length);
}
render("qwen");
assert.equal(node("model").disabled, true);
assert.match(node("privacy").textContent, /trên máy/);
for (const p of catalog.slice(1)) {
  node("provider").value = p.id;
  node("provider").onchange();
  assert.equal(messages.at(-1).model, null);
  render(p.id);
  assert.equal(node("model").disabled, false);
  assert.ok(node("privacy").textContent.includes(p.name));
  node("model").value = p.models[1];
  node("model").onchange();
  assert.equal(messages.at(-1).model, p.models[1]);
  render(p.id, 1);
  assert.equal(node("retry").hidden, false);
  node("retry").onclick();
  assert.equal(messages.at(-1).action, "retry");
  assert.equal(messages.at(-1).provider, p.id);
  assert.equal(messages.at(-1).model, p.models[1]);
}
render("qwen", 0, {reading:true});
assert.equal(node("retry").hidden, true);
render("qwen", 0, {ready:false});
assert.equal(node("retry").hidden, true);
console.log("Provider selection, model switching and retry passed");
