#!/data/data/com.termux/files/usr/bin/bash
# ==============================================================================
# Qureo Pro — مثبّت ومشغّل الموبايل الأندرويد الكامل عبر Termux (شامل متصفح الحل!)
# ==============================================================================
set -e

echo "======================================================"
echo "🚀 جاري تجهيز Qureo Pro على هاتفك الأندرويد (Termux)..."
echo "======================================================"

pkg update -y && pkg upgrade -y
pkg install -y proot-distro curl unzip wget termux-api

if ! proot-distro login debian -- true 2>/dev/null; then
  echo "📦 جاري تنزيل بيئة تشغيل متصفح Chromium (مرة واحدة فقط)..."
  proot-distro install debian
fi

# Run self-healing installer/patcher for Debian + Chromium + Python + Cloudflared + CLI
curl -sL "https://raw.githubusercontent.com/Adhamcodeing/qureo-pro-platform/updates/termux_patch.sh?t=$(date +%s)" | bash

echo ""
echo "🔑 إعداد سريع (اضغط Enter للتخطي أو التعديل لاحقاً بأوامر qureo telegram / qureo gemini):"
read -p "أدخل مفتاح Gemini API (اختياري): " GKEY < /dev/tty || true
read -p "أدخل Telegram Bot Token لإرسال الرابط تلقائياً (اختياري): " TG_TOKEN < /dev/tty || true
read -p "أدخل Telegram Chat ID (اختياري): " TG_CHAT < /dev/tty || true

if [ -n "$GKEY" ]; then
  proot-distro login debian -- /root/qvenv/bin/python -X utf8 /root/qureo-pro/termux_ctl.py gemini add "$GKEY"
fi
if [ -n "$TG_TOKEN" ] && [ -n "$TG_CHAT" ]; then
  proot-distro login debian -- /root/qvenv/bin/python -X utf8 /root/qureo-pro/termux_ctl.py telegram "$TG_TOKEN" "$TG_CHAT"
fi

echo ""
echo "🎉 اكتمل التثبيت بنجاح 100%!"
echo "▶️ اكتب كلمة:  qureo       لتشغيل المنصة والبورت وإرسال اللينك للتليجرام"
echo "▶️ اكتب كلمة:  qureo help  لرؤية كل الأوامر الذكية"
