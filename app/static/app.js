"use strict";
const id = name => document.getElementById(name);
async function api(path, options = {}) {
  const response = await fetch(path, options);
  if (!response.ok) throw new Error("Request failed: " + response.status);
  return response.status === 204 ? null : response.json();
}
function report(error) { id("status").textContent = error.message; }
async function refresh() {
  const tasks = await api("/api/tasks");
  id("tasks").replaceChildren();
  id("total").textContent = tasks.length;
  id("completed").textContent = tasks.filter(t => t.done).length;
  id("pending").textContent = tasks.filter(t => !t.done).length;
  for (const task of tasks) {
    const li = document.createElement("li");
    if (task.done) li.classList.add("done");
    const check = document.createElement("input");
    check.type = "checkbox"; check.checked = task.done;
    check.setAttribute("aria-label", "Complete task: " + task.title);
    check.addEventListener("change", async () => {
      try {
        await api("/api/tasks/" + encodeURIComponent(task.id), {
          method: "PATCH", headers: {"Content-Type":"application/json"},
          body: JSON.stringify({done: check.checked})
        }); await refresh();
      } catch (e) { check.checked = task.done; report(e); }
    });
    const label = document.createElement("span"); label.textContent = task.title;
    const remove = document.createElement("button"); remove.textContent = "Delete";
    remove.addEventListener("click", async () => {
      try { await api("/api/tasks/" + encodeURIComponent(task.id), {method:"DELETE"}); await refresh(); }
      catch (e) { report(e); }
    });
    li.append(check,label,remove); id("tasks").append(li);
  }
}
id("task-form").addEventListener("submit", async e => {
  e.preventDefault();
  try {
    await api("/api/tasks", {method:"POST", headers:{"Content-Type":"application/json"},
      body:JSON.stringify({title:id("title").value})});
    id("title").value = ""; id("status").textContent = ""; await refresh();
  } catch (error) { report(error); }
});
Promise.all([refresh(),api("/environment").then(x=>id("environment").textContent=x.environment),
  api("/version").then(x=>id("version").textContent=x.version)]).catch(report);
