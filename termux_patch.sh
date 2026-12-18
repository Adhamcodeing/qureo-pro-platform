#!/data/data/com.termux/files/usr/bin/bash
# ==============================================================================
# Qureo Pro Termux Smart Self-Healing Updater & Patcher
# - If Debian + Chromium are already installed -> skips them and updates in ~5s!
# - Never fails on host $PREFIX path differences; checks directly inside proot-distro.
# - Preserves ext_config.json, telegram_notify.json, users_db.json, licenses & research archive.
# ==============================================================================
set -e

echo "======================================================"
echo "⚡ جاري فحص وتحديث أداة Qureo Pro على هاتفك..."
echo "======================================================"

if ! command -v proot-distro >/dev/null 2>&1 || ! command -v curl >/dev/null 2>&1; then
  echo "📦 تثبيت أدوات Termux الأساسية..."
  pkg update -y && pkg install -y proot-distro curl unzip termux-api
fi

# Check if Debian exists using proot-distro directly (not fragile host paths!)
if ! proot-distro login debian -- true 2>/dev/null; then
  echo "📦 بيئة Debian غير مثبتة حالياً — جاري تثبيتها (مرة واحدة فقط)..."
  proot-distro install debian
fi

echo "🔍 فحص البرامج داخل Debian وتحديث ملفات المنصة فقط..."
proot-distro login debian -- bash -c '
  set -e
  mkdir -p /root/qureo-pro
  cd /root/qureo-pro

  # Install Chromium + Python ONLY if missing (instant skip if already installed!)
  NEED_PKGS=""
  command -v python3 >/dev/null 2>&1 || NEED_PKGS="$NEED_PKGS python3 python3-pip python3-venv"
  command -v curl >/dev/null 2>&1 || NEED_PKGS="$NEED_PKGS curl unzip ca-certificates"
  (command -v chromium >/dev/null 2>&1 || command -v chromium-browser >/dev/null 2>&1) || NEED_PKGS="$NEED_PKGS chromium fonts-noto-core"
  command -v fuser >/dev/null 2>&1 || NEED_PKGS="$NEED_PKGS psmisc"

  if [ -n "$NEED_PKGS" ]; then
    echo "📦 تثبيت الحزم الناقصة فقط:$NEED_PKGS"
    apt-get update -y
    apt-get install -y $NEED_PKGS
  else
    echo "✅ Python و Chromium مثبتين بالفعل — تخطي التحميل!"
  fi

  if [ ! -d "/root/qvenv" ] || [ ! -x "/root/qvenv/bin/python" ]; then
    echo "🐍 تجهيز البيئة الافتراضية Python..."
    python3 -m venv /root/qvenv
    /root/qvenv/bin/pip install --upgrade pip
  fi

  if ! /root/qvenv/bin/python -c "import flask, requests, playwright" 2>/dev/null; then
    echo "📦 تثبيت مكتبات بايثون..."
    /root/qvenv/bin/pip install flask requests urllib3 playwright
  fi

  if [ ! -x "/usr/local/bin/cloudflared" ]; then
    echo "🌐 تنزيل أداة Cloudflare..."
    ARCH=$(uname -m)
    if [[ "$ARCH" == "aarch64" || "$ARCH" == "arm64" ]]; then
      CF_ARCH="arm64"
    else
      CF_ARCH="arm"
    fi
    curl -fsSL -o /usr/local/bin/cloudflared "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${CF_ARCH}"
    chmod +x /usr/local/bin/cloudflared
  fi

  echo "⬇️ تنزيل أحدث نسخة من ملفات المنصة وأوامر التحكم الذكية..."
  curl -fsSL "https://raw.githubusercontent.com/Adhamcodeing/qureo-pro-platform/updates/qureo-pro-update-patch.zip?t=$(date +%s)" -o patch.zip

  /root/qvenv/bin/python -X utf8 - <<PYEOF
import zipfile, os
PROTECTED = {
    "users_db.json", "licenses_db.json", "ext_licenses_db.json",
    "ext_config.json", "research_licenses_db.json", "research_projects_db.json",
    "telegram_notify.json", ".session_secret", "setup.bat",
    "server.log", "tunnel.log", ".dev_no_autoupdate"
}
cnt = 0
with zipfile.ZipFile("patch.zip", "r") as zf:
    for info in zf.infolist():
        if info.is_dir():
            continue
        rel = info.filename.replace("\\\\", "/").lstrip("/")
        fname = rel.split("/")[-1]
        if fname in PROTECTED or rel in PROTECTED or fname.endswith((".pyc", ".log")):
            continue
        dest = os.path.abspath(os.path.join("/root/qureo-pro", rel))
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        with open(dest, "wb") as out_f:
            out_f.write(zf.read(info.filename))
        cnt += 1
os.remove("patch.zip")
print(f"✅ تم تحديث {cnt} ملف بنجاح مع الحفاظ على كل بياناتك ومفاتيحك!")
PYEOF
'

# Install/Update global `qureo` smart command in Termux
cat > "$PREFIX/bin/qureo" <<'QBIN_EOF'
#!/data/data/com.termux/files/usr/bin/bash
CMD="${1:-start}"

if [ "$CMD" = "update" ] || [ "$CMD" = "upgrade" ]; then
  curl -sL "https://raw.githubusercontent.com/Adhamcodeing/qureo-pro-platform/updates/termux_patch.sh?t=$(date +%s)" | bash
  exit $?
fi

if [ "$CMD" = "start" ] || [ "$CMD" = "run" ] || [ "$CMD" = "restart" ] || [ "$CMD" = "renew" ]; then
  termux-wake-lock 2>/dev/null || true
fi

if [ "$CMD" = "stop" ]; then
  termux-wake-unlock 2>/dev/null || true
fi

proot-distro login debian -- /root/qvenv/bin/python -X utf8 /root/qureo-pro/termux_ctl.py "$@"
QBIN_EOF

chmod +x "$PREFIX/bin/qureo"
mkdir -p "$HOME/.shortcuts"
cat > "$HOME/.shortcuts/تشغيل_Qureo_Pro.sh" <<'SC1'
#!/data/data/com.termux/files/usr/bin/bash
qureo start
SC1
cat > "$HOME/.shortcuts/إيقاف_Qureo_Pro.sh" <<'SC2'
#!/data/data/com.termux/files/usr/bin/bash
qureo stop
read -p "اضغط Enter للإغلاق..." < /dev/tty
SC2
cat > "$HOME/.shortcuts/تجديد_اللينك.sh" <<'SC3'
#!/data/data/com.termux/files/usr/bin/bash
qureo renew
read -p "اضغط Enter للإغلاق..." < /dev/tty
SC3
chmod +x "$HOME/.shortcuts/"*.sh

echo ""
echo "🎉 تم التحديث والإصلاح بنجاح!"
echo "👉 شغّل البورت والتليجرام الآن بكتابة:   qureo"
echo "👉 لعرض كل الأوامر الذكية اكتب:         qureo help"
