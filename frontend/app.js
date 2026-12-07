// Fetches /api/items (Nginx proxies it to Flask GET /items) and renders the list.
const list = document.getElementById("items");
const statusEl = document.getElementById("status");
const servedBy = document.getElementById("served-by");

async function loadItems() {
  statusEl.textContent = "Loading…";
  list.replaceChildren();
  try {
    const resp = await fetch("/api/items", { cache: "no-store" });
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    const items = await resp.json();
    for (const name of items) {
      const li = document.createElement("li");
      li.textContent = name;
      list.appendChild(li);
    }
    statusEl.textContent = `${items.length} item(s) from the database`;
    servedBy.textContent = resp.headers.get("X-Served-By") || "unknown";
  } catch (err) {
    statusEl.textContent = `Could not load items: ${err.message}`;
  }
}

document.getElementById("reload").addEventListener("click", loadItems);
loadItems();
