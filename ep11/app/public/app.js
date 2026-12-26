let MENU = [];

const cart = new Map();
let filter = "all";

function rupees(n) {
  return "₹" + n.toLocaleString("en-IN");
}

function renderMenu() {
  const grid = document.getElementById("menu-grid");
  const items = MENU.filter((m) => filter === "all" || (filter === "veg" ? m.veg : !m.veg));
  grid.innerHTML = items.map((m) => `
    <article class="card${m.featured ? " featured" : ""}">
      <div class="card-img"><img src="img/${m.id}.jpg" alt="${m.name}" loading="lazy">
        ${m.tag ? `<span class="card-tag${m.tag === "New" ? " new" : ""}">${m.tag}</span>` : ""}
      </div>
      <div class="card-body">
        <div class="card-title">
          <span class="diet ${m.veg ? "veg" : "nonveg"}" title="${m.veg ? "Vegetarian" : "Non-vegetarian"}"></span>
          <h3>${m.name}</h3>
        </div>
        <p class="muted">${m.desc}</p>
        <div class="card-foot">
          <strong>${rupees(m.price)}</strong>
          <button class="btn btn-small" data-add="${m.id}">Add</button>
        </div>
      </div>
    </article>`).join("");
}

function renderCart() {
  let count = 0;
  let total = 0;
  const rows = [];
  for (const [id, qty] of cart) {
    const item = MENU.find((m) => m.id === id);
    count += qty;
    total += qty * item.price;
    rows.push(`<div class="cart-row"><img src="img/${id}.jpg" alt=""><div><div>${item.name}</div><div class="muted">${qty} × ${rupees(item.price)}</div></div><strong>${rupees(qty * item.price)}</strong></div>`);
  }
  document.getElementById("cart-count").textContent = count;
  document.getElementById("cart-total").textContent = rupees(total);
  document.getElementById("cart-items").innerHTML = rows.length ? rows.join("") : `<p class="muted empty">Your cart is empty. Pick a pizza from the menu.</p>`;
  document.getElementById("place-order").disabled = rows.length === 0;
}

function toast(text) {
  const el = document.getElementById("toast");
  el.textContent = text;
  el.classList.add("show");
  clearTimeout(toast.timer);
  toast.timer = setTimeout(() => el.classList.remove("show"), 2600);
}

function setDrawer(open) {
  document.getElementById("drawer").classList.toggle("open", open);
  document.getElementById("scrim").classList.toggle("open", open);
}

async function loadRuntime() {
  try {
    const res = await fetch("runtime.json", { cache: "no-store" });
    const rt = await res.json();
    document.getElementById("rt-version").textContent = "v" + rt.version;
    document.getElementById("rt-pod").textContent = rt.pod;
    document.getElementById("footer-runtime").textContent = `storefront-ui v${rt.version} · served by ${rt.pod}`;
    document.title = `TechTrapture Pizza Shop · v${rt.version}`;
  } catch (err) {
    document.getElementById("rt-pod").textContent = "unreachable";
  }
}

document.getElementById("menu-grid").addEventListener("click", (e) => {
  const id = e.target.dataset.add;
  if (!id) return;
  cart.set(id, (cart.get(id) || 0) + 1);
  renderCart();
  toast(`${MENU.find((m) => m.id === id).name} added to your order`);
});

document.getElementById("filters").addEventListener("click", (e) => {
  if (!e.target.dataset.filter) return;
  filter = e.target.dataset.filter;
  document.querySelectorAll("#filters .chip").forEach((c) => c.classList.toggle("active", c === e.target));
  renderMenu();
});

document.getElementById("cart-open").addEventListener("click", () => setDrawer(true));
document.getElementById("cart-close").addEventListener("click", () => setDrawer(false));
document.getElementById("scrim").addEventListener("click", () => setDrawer(false));
document.getElementById("place-order").addEventListener("click", () => {
  const orderNo = "TT-" + Math.floor(10000 + Math.random() * 90000);
  cart.clear();
  renderCart();
  setDrawer(false);
  toast(`Order ${orderNo} placed. Our oven is already warm.`);
});

async function loadMenu() {
  const res = await fetch("menu.json", { cache: "no-store" });
  MENU = await res.json();
  renderMenu();
}

loadMenu();
renderCart();
loadRuntime();
setInterval(loadRuntime, 3000);
