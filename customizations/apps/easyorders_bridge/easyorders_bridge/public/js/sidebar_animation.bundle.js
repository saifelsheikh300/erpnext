/* EasyOrders Bridge - smooth desk sidebar toggle.
   frappe/ui/page.js hides the sidebar with jQuery .toggle() (display:none), and a
   display:none -> block change cannot be transitioned. This takes the click before
   Frappe's own handler and swaps the display toggle for a class, which
   public/css/sidebar_animation.bundle.css animates. Core is left untouched. */

(function () {
	const COLLAPSED = "eo-sidebar-collapsed";
	const DESKTOP = 992; // bootstrap lg: below this frappe overlays the sidebar

	function find_sidebar(button) {
		const page = button.closest(".page-container");
		return (
			(page && page.querySelector(".layout-side-section")) ||
			document.querySelector(".layout-side-section")
		);
	}

	function set_icon(button, collapsed) {
		const icon = button.querySelector(".sidebar-toggle-icon");
		if (!icon || !window.frappe || !frappe.utils || !frappe.utils.icon) return;
		icon.innerHTML = frappe.utils.icon(
			collapsed ? "es-line-sidebar-expand" : "es-line-sidebar-collapse",
			"md"
		);
	}

	document.addEventListener(
		"click",
		function (event) {
			const button =
				event.target.closest && event.target.closest(".page-head .sidebar-toggle-btn");
			if (!button) return;
			if (window.innerWidth < DESKTOP) return;
			const sidebar = find_sidebar(button);
			if (!sidebar) return;
			// keep the click away from frappe's own .toggle() handler
			event.preventDefault();
			event.stopPropagation();
			const collapsed = sidebar.classList.toggle(COLLAPSED);
			set_icon(button, collapsed);
			$(document.body).trigger("toggleSidebar");
		},
		true
	);
})();
