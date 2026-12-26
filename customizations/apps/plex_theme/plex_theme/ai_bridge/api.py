# -*- coding: utf-8 -*-
"""AI Bridge: طبقة بسيطة بين الواجهة ومزوّدي الموديلات (Gemini / Claude / OpenAI)."""
import json

import frappe
import requests

SETTINGS = "AI Bridge Settings"
DEFAULT_MODELS = {"Gemini": "gemini-2.5-flash", "Claude": "claude-sonnet-4-5", "OpenAI": "gpt-4.1-mini"}
TIMEOUT = 60


def _settings():
    doc = frappe.get_single(SETTINGS)
    provider = (doc.provider or "Gemini").strip()
    model = (doc.model or DEFAULT_MODELS.get(provider, "")).strip()
    key = doc.get_password("api_key", raise_exception=False) if doc.api_key else None
    if not key:
        key = frappe.conf.get("ai_bridge_api_key")
    return doc, provider, model, key


@frappe.whitelist()
def status():
    """الواجهة بتسأل: مفعّل؟ مفتاح موجود؟ أنهي مزوّد وموديل؟"""
    doc, provider, model, key = _settings()
    return {
        "enabled": bool(doc.enabled),
        "provider": provider,
        "model": model,
        "has_key": bool(key),
        "user": frappe.session.user,
    }


def _call_gemini(key, model, system, messages):
    url = "https://generativelanguage.googleapis.com/v1beta/models/%s:generateContent" % model
    contents = []
    for m in messages:
        role = "user" if m.get("role") == "user" else "model"
        contents.append({"role": role, "parts": [{"text": m.get("content") or ""}]})
    body = {"contents": contents}
    if system:
        body["systemInstruction"] = {"parts": [{"text": system}]}
    r = requests.post(url, params={"key": key}, json=body, timeout=TIMEOUT)
    r.raise_for_status()
    data = r.json()
    parts = (((data.get("candidates") or [{}])[0].get("content") or {}).get("parts") or [])
    return "".join(p.get("text", "") for p in parts).strip()


def _call_claude(key, model, system, messages):
    r = requests.post(
        "https://api.anthropic.com/v1/messages",
        headers={"x-api-key": key, "anthropic-version": "2023-06-01", "content-type": "application/json"},
        json={"model": model, "max_tokens": 1024, "system": system,
              "messages": [{"role": m.get("role"), "content": m.get("content") or ""} for m in messages]},
        timeout=TIMEOUT,
    )
    r.raise_for_status()
    data = r.json()
    return "".join(b.get("text", "") for b in data.get("content", [])).strip()


def _call_openai(key, model, system, messages):
    msgs = ([{"role": "system", "content": system}] if system else []) + [
        {"role": m.get("role"), "content": m.get("content") or ""} for m in messages
    ]
    r = requests.post(
        "https://api.openai.com/v1/chat/completions",
        headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"},
        json={"model": model, "messages": msgs},
        timeout=TIMEOUT,
    )
    r.raise_for_status()
    data = r.json()
    return ((data.get("choices") or [{}])[0].get("message") or {}).get("content", "").strip()


@frappe.whitelist()
def chat(message=None, history=None):
    """يرسل رسالة للمزوّد المختار ويرجّع الرد. مفيش كتابة في الداتا هنا."""
    if not message:
        frappe.throw("الرسالة فاضية")
    doc, provider, model, key = _settings()
    if not doc.enabled:
        frappe.throw("AI Bridge مقفول من الإعدادات")
    if not key:
        frappe.throw("مفيش مفتاح API محفوظ في إعدادات AI Bridge")

    if isinstance(history, str):
        try:
            history = json.loads(history)
        except Exception:
            history = []
    messages = []
    for m in (history or [])[-20:]:
        if isinstance(m, dict) and m.get("content"):
            messages.append({"role": "user" if m.get("role") == "user" else "assistant",
                             "content": m.get("content")})
    messages.append({"role": "user", "content": message})

    system = doc.system_prompt or ""
    try:
        if provider == "Gemini":
            answer = _call_gemini(key, model, system, messages)
        elif provider == "Claude":
            answer = _call_claude(key, model, system, messages)
        else:
            answer = _call_openai(key, model, system, messages)
    except Exception as e:
        frappe.log_error(frappe.get_traceback(), "AI Bridge call failed")
        frappe.throw("فشل الاتصال بالمزوّد: %s" % str(e)[:200])
    return {"provider": provider, "model": model, "answer": answer}
