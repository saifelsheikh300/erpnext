// Adds Flow's launcher button to the Desk navbar: Flow's own logo with a small "Flow" label under
// it, like the other labelled Desk controls. Flow's launcher (from frappe v16) opens the panel on
// a click on any [data-flow-toggle] element, so this only has to place the button.
(function () {
  var LOGO = "/assets/frappe/images/flow.png";

  function add() {
    var ul = document.querySelector("header.navbar ul.navbar-nav");
    if (!ul || ul.querySelector("[data-flow-toggle]")) return;
    var li = document.createElement("li");
    li.className = "nav-item";
    var btn = document.createElement("button");
    btn.className = "btn-reset nav-link";
    btn.setAttribute("data-flow-toggle", "");
    btn.setAttribute("title", "Flow (Ctrl+I)");
    btn.setAttribute("aria-label", "Flow");
    btn.style.cssText =
      "display:flex;flex-direction:column;align-items:center;justify-content:center;" +
      "gap:1px;padding:2px 6px;line-height:1";
    var img = document.createElement("img");
    img.src = LOGO;
    img.width = 16;
    img.height = 16;
    img.alt = "";
    img.style.cssText = "display:block;border-radius:4px";
    var label = document.createElement("span");
    label.textContent = "Flow";
    label.style.cssText = "font-size:9px;font-weight:500";
    btn.appendChild(img);
    btn.appendChild(label);
    li.appendChild(btn);
    ul.insertBefore(li, ul.firstChild);
  }

  var tries = 0;
  var timer = setInterval(function () {
    add();
    if (++tries > 120) clearInterval(timer);
  }, 500);
  document.addEventListener("DOMContentLoaded", add);
})();
