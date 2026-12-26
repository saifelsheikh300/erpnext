frappe.pages["ai"].on_page_load = function (wrapper) {
  var page = frappe.ui.make_app_page({
    parent: wrapper,
    title: "AI Bridge",
    single_column: true,
  });
  wrapper.ai = new AIBridge(wrapper, page);
};

function AIBridge(wrapper, page) {
  var me = this;
  me.page = page;
  me.history = [];
  me.state = { provider: "", model: "", has_key: false, enabled: true };
  me.storage_key = "ai_bridge_chats";

  var $root = $(
    '<div class="aib">' +
      '<aside class="aib-side">' +
        '<div class="aib-side-head">' +
          '<span class="aib-logo">AI</span><span class="aib-side-title">AI Bridge</span>' +
          '<button class="aib-collapse" title="طي">&#9776;</button>' +
        "</div>" +
        '<button class="aib-new">+ محادثة جديدة</button>' +
        '<div class="aib-search"><input type="text" placeholder="بحث" /></div>' +
        '<div class="aib-chats-label">المحادثات</div>' +
        '<div class="aib-chats"></div>' +
      "</aside>" +
      '<section class="aib-main">' +
        '<header class="aib-top">' +
          '<div class="aib-crumb"><span class="aib-crumb-root">AI Bridge</span><span class="aib-sep">/</span><span class="aib-crumb-title">محادثة جديدة</span></div>' +
          '<div class="aib-model" title="المزوّد والموديل"></div>' +
        "</header>" +
        '<div class="aib-notice" style="display:none"></div>' +
        '<div class="aib-thread"></div>' +
        '<div class="aib-composer">' +
          '<textarea rows="1" placeholder="اسأل عن بياناتك…"></textarea>' +
          '<div class="aib-composer-foot"><span class="aib-hint">Enter للإرسال · Shift+Enter لسطر جديد</span>' +
          '<button class="aib-send" title="إرسال">&#8593;</button></div>' +
        "</div>" +
      "</section>" +
    "</div>"
  );
  $(wrapper).find(".page-content").addClass("aib-page-content").append($root);

  me.$root = $root;
  me.$thread = $root.find(".aib-thread");
  me.$composer = $root.find(".aib-composer textarea");
  me.$send = $root.find(".aib-send");
  me.$notice = $root.find(".aib-notice");

  me.$send.on("click", function () { me.send(); });
  me.$composer.on("keydown", function (e) {
    if (e.key === "Enter" && !e.shiftKey) { e.preventDefault(); me.send(); }
  });
  me.$composer.on("input", function () {
    this.style.height = "auto";
    this.style.height = Math.min(this.scrollHeight, 200) + "px";
  });
  $root.find(".aib-new").on("click", function () { me.reset(); });
  $root.find(".aib-collapse").on("click", function () { $root.toggleClass("aib-collapsed"); });

  frappe.call({ method: "plex_theme.ai_bridge.api.status" }).then(function (r) {
    var s = (r && r.message) || {};
    me.state = s;
    me.$root.find(".aib-model").text((s.provider || "") + (s.model ? " · " + s.model : ""));
    if (!s.enabled) {
      me.notice("AI Bridge مقفول. فعّله من إعدادات AI Bridge.");
    } else if (!s.has_key) {
      me.notice("مفتاح الـAPI مش متسجل. سجّله من <a href=\"/app/ai-bridge-settings\">إعدادات AI Bridge</a> قبل ما تبدأ.");
    }
    me.$composer.prop("disabled", !s.enabled || !s.has_key);
  });
  me.hello();
}

AIBridge.prototype.notice = function (html) {
  this.$notice.html(html).show();
};

AIBridge.prototype.hello = function () {
  this.$thread.append(
    '<div class="aib-empty">' +
      '<div class="aib-empty-title">إيه اللي تحب تعرفه؟</div>' +
      '<div class="aib-empty-sub">اسأل بالعربي عن أرقامك أو مستنداتك، والرد هيجيلك هنا.</div>' +
      '<div class="aib-chips">' +
        '<button class="aib-chip">كام فاتورة مش مدفوعة عندي؟</button>' +
        '<button class="aib-chip">إيه أكتر صنف بيتباع؟</button>' +
        '<button class="aib-chip">لخّص لي مشتريات الشهر</button>' +
      "</div>" +
    "</div>"
  );
  var me = this;
  this.$thread.find(".aib-chip").on("click", function () {
    me.$composer.val($(this).text()).trigger("input").focus();
  });
};

AIBridge.prototype.reset = function () {
  this.history = [];
  this.$thread.empty();
  this.hello();
  this.$root.find(".aib-crumb-title").text("محادثة جديدة");
};

AIBridge.prototype.add = function (role, text) {
  this.$thread.find(".aib-empty").remove();
  var cls = role === "user" ? "aib-msg aib-user" : "aib-msg aib-bot";
  var html = role === "user" ? escapeHtml(text) : renderAnswer(text);
  this.$thread.append('<div class="' + cls + '"><div class="aib-bubble">' + html + "</div></div>");
  this.scroll();
};

AIBridge.prototype.scroll = function () {
  var el = this.$thread.get(0);
  el.scrollTop = el.scrollHeight;
};

AIBridge.prototype.send = function () {
  var me = this;
  var text = (me.$composer.val() || "").trim();
  if (!text) return;
  if (!me.state.has_key) { me.notice("سجّل مفتاح الـAPI الأول من إعدادات AI Bridge."); return; }
  me.add("user", text);
  me.$composer.val("").css("height", "auto");
  if (me.history.length === 0) me.$root.find(".aib-crumb-title").text(text.slice(0, 60));
  var typing = $('<div class="aib-msg aib-bot"><div class="aib-bubble aib-typing"><span></span><span></span><span></span></div></div>');
  me.$thread.append(typing); me.scroll();

  frappe.call({
    method: "plex_theme.ai_bridge.api.chat",
    args: { message: text, history: JSON.stringify(me.history) },
    freeze: false,
  }).then(function (r) {
    typing.remove();
    var answer = (r && r.message && r.message.answer) || "";
    if (!answer) answer = "مفيش رد من المزوّد.";
    me.history.push({ role: "user", content: text });
    me.history.push({ role: "assistant", content: answer });
    me.add("bot", answer);
  }).catch(function (err) {
    typing.remove();
    var msg = (err && err.message) || "حصل خطأ في الاتصال.";
    me.add("bot", msg);
  });
};

function escapeHtml(s) {
  return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

function renderAnswer(text) {
  var out = escapeHtml(text || "");
  out = out.replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>");
  out = out.replace(/`([^`]+)`/g, "<code>$1</code>");
  out = out.replace(/\n{2,}/g, "</p><p>").replace(/\n/g, "<br>");
  return "<p>" + out + "</p>";
}
