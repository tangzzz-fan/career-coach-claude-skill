#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
VERSION="${1:-2.0.0}"
DIST_DIR="$REPO_ROOT/dist"
TMP_DIR="$(mktemp -d)"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

mkdir -p "$DIST_DIR"

echo "📦 开始打包 Career Coach v${VERSION}..."

zip_utf8() {
  local base_dir="$1"
  local target_dir="$2"
  local out_zip="$3"
  python3 - "$base_dir" "$target_dir" "$out_zip" <<'PY'
import os, stat, sys, zipfile

base_dir, target_dir, out_zip = sys.argv[1], sys.argv[2], sys.argv[3]
root = os.path.join(base_dir, target_dir)

with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED) as zf:
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames.sort()
        filenames.sort()
        for fname in filenames:
            if fname == ".DS_Store":
                continue
            full_path = os.path.join(dirpath, fname)
            arcname = os.path.relpath(full_path, base_dir)
            st = os.stat(full_path)
            zi = zipfile.ZipInfo(arcname)
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.flag_bits |= 0x800  # UTF-8 filename flag for Windows/macOS/Linux compatibility
            zi.external_attr = (stat.S_IFREG | (st.st_mode & 0o777)) << 16
            with open(full_path, "rb") as f:
                zf.writestr(zi, f.read())
PY
}

# 1. Pure self-contained Skill ZIP (WorkBuddy GUI upload / Gemini / Antigravity / Codex)
SKILL_STAGE="$TMP_DIR/skill-stage"
mkdir -p "$SKILL_STAGE/career-coach"
cp -R "$REPO_ROOT/skills/career-coach/"* "$SKILL_STAGE/career-coach/"

SKILL_ZIP="$DIST_DIR/career-coach-skill-v${VERSION}.zip"
rm -f "$SKILL_ZIP"
zip_utf8 "$SKILL_STAGE" "career-coach" "$SKILL_ZIP"
echo "  ✅ 通用纯 Skill 包（适合 WorkBuddy 界面直接上传 / 各平台导入）:"
echo "     $SKILL_ZIP"

# 2. Full Multi-Platform CLI Bundle ZIP (Claude Code + Gemini CLI + WorkBuddy + Antigravity + Codex)
BUNDLE_NAME="career-coach-v${VERSION}"
BUNDLE_STAGE="$TMP_DIR/bundle-stage/$BUNDLE_NAME"
mkdir -p "$BUNDLE_STAGE/.claude-plugin" "$BUNDLE_STAGE/skills/career-coach" "$BUNDLE_STAGE/commands" "$BUNDLE_STAGE/adapters/gemini/commands" "$BUNDLE_STAGE/docs"

cp "$REPO_ROOT/install.sh" "$BUNDLE_STAGE/"
cp "$REPO_ROOT/uninstall.sh" "$BUNDLE_STAGE/"
chmod +x "$BUNDLE_STAGE/install.sh" "$BUNDLE_STAGE/uninstall.sh"
cp "$REPO_ROOT/README.md" "$BUNDLE_STAGE/"
cp "$REPO_ROOT/LICENSE" "$BUNDLE_STAGE/"
cp "$REPO_ROOT/settings.example.json" "$BUNDLE_STAGE/"
cp "$REPO_ROOT/.claude-plugin/plugin.json" "$BUNDLE_STAGE/.claude-plugin/"
cp "$REPO_ROOT/docs/working-mechanism.md" "$BUNDLE_STAGE/docs/"
cp -R "$REPO_ROOT/skills/career-coach/"* "$BUNDLE_STAGE/skills/career-coach/"
cp "$REPO_ROOT/commands"/career-*.md "$BUNDLE_STAGE/commands/"

# Pre-build Gemini CLI .toml commands so recipients don't even need python3
python3 "$REPO_ROOT/scripts/build-gemini-commands.py" "$BUNDLE_STAGE/adapters/gemini/commands" >/dev/null

BUNDLE_ZIP="$DIST_DIR/career-coach-cli-bundle-v${VERSION}.zip"
rm -f "$BUNDLE_ZIP"
zip_utf8 "$TMP_DIR/bundle-stage" "$BUNDLE_NAME" "$BUNDLE_ZIP"
echo "  ✅ 多平台全功能安装包的 ZIP（含一键 install.sh + Claude/Gemini 斜杠命令）:"
echo "     $BUNDLE_ZIP"

echo ""
echo "🎉 打包完成！"
ls -lh "$SKILL_ZIP" "$BUNDLE_ZIP"
