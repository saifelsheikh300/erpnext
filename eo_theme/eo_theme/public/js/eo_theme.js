(function () {
	var VARIANTS = {
		"دارك فاتح": "eo-dark-soft",
		"دارك تباين": "eo-dark-contrast"
	};
	var ALL = ["eo-dark-soft", "eo-dark-contrast"];

	function apply() {
		if (!document.body || !window.frappe || !frappe.boot) return false;
		var variant = frappe.boot.eo_theme_variant || "";
		var cls = VARIANTS[variant] || "";
		for (var i = 0; i < ALL.length; i++) {
			document.body.classList.remove(ALL[i]);
		}
		if (cls) document.body.classList.add(cls);
		return true;
	}

	function start() {
		if (apply()) return;
		var tries = 0;
		var timer = setInterval(function () {
			tries += 1;
			if (apply() || tries > 100) clearInterval(timer);
		}, 100);
	}

	if (document.readyState === "loading") {
		document.addEventListener("DOMContentLoaded", start);
	} else {
		start();
	}
})();
