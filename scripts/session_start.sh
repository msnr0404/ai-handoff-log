#!/bin/bash
# session_start.sh — SessionStart フック
# セッション開始時に実行される。ログテンプレートを作成し、引き継ぎ情報を表示する。
#
# 環境変数:
#   HANDOFF_LOG_DIR      ログの保存先ディレクトリ（デフォルト: ~/ai-handoff-log-data）
#   HANDOFF_INSTANCE_NAME  このインスタンスの識別名（デフォルト: hostname）

set -euo pipefail

LOG_DIR="${HANDOFF_LOG_DIR:-$HOME/ai-handoff-log-data}"
INSTANCE="${HANDOFF_INSTANCE_NAME:-$(hostname)}"
SHARED_CONTEXT="$LOG_DIR/shared/context.md"
MARKER="/tmp/handoff_current_session"

# バッチ呼び出しはスキップ
[ "${AI_BATCH:-}" = "1" ] && exit 0

mkdir -p "$LOG_DIR/shared" "$LOG_DIR/full"

# 最新情報を取得
cd "$LOG_DIR"
git pull origin main --quiet 2>/dev/null || true

# ─── 自分宛てメッセージを表示 ───
if [ -f "$SHARED_CONTEXT" ]; then
  MSG=$(awk "/^### [^>]*→ ${INSTANCE}/{flag=1; next} /^###/{flag=0} flag" "$SHARED_CONTEXT" \
        | sed '/^$/d' | grep -v "^（メッセージなし）" || true)
  if [ -n "$MSG" ]; then
    echo "📨 【$INSTANCE 宛てメッセージあり】"
    echo ""
    echo "$MSG"
    echo ""
    echo "👉 対応後、shared/context.md の該当ブロックを「（メッセージなし）」に書き戻すこと"
    echo "---"
    echo ""
  fi
fi

# ─── 直近3セッションのSHORTを表示 ───
echo "# 直近セッション SHORT"
echo ""
for f in $(ls -t "$LOG_DIR"/????-??-??_????.md 2>/dev/null | head -3); do
  SHORT=$(sed -n '/## 🔴 概要 SHORT/,/^## /p' "$f" 2>/dev/null \
          | grep -v "^##\|^$\|セッション終了時に記入" | head -3)
  if [ -n "$SHORT" ]; then
    echo "### $(basename "$f" .md)"
    echo "$SHORT"
    echo ""
  fi
done

# ─── セッションログのテンプレートを作成 ───
TIMESTAMP=$(date +"%Y-%m-%d_%H%M")
SESSION_FILE="$LOG_DIR/${TIMESTAMP}.md"
echo "$SESSION_FILE" > "$MARKER"

cat > "$SESSION_FILE" <<EOF
# セッションログ $(date +'%Y-%m-%d %H:%M')

**インスタンス**: $INSTANCE

## 🔴 概要 SHORT（3行以内・次セッションが最初に読む）
（セッション終了時に記入）

## やったこと MIDDLE
（判断の根拠・却下した案・発見した事実を含む）

## なぜ
（このセッションの背景・目的）

## 次のアクション
（次セッションへの申し送り）

## 所感
（セッション終了時に記入）

---
_FULL: $LOG_DIR/full/$(date +'%Y-%m-%d').log_
EOF

# context.md のインスタンス状態を更新
if [ -f "$SHARED_CONTEXT" ]; then
  TIMESTAMP_DISPLAY=$(date +'%Y-%m-%d %H:%M')
  # インスタンス行を更新（なければ末尾に追加）
  if grep -q "| $INSTANCE |" "$SHARED_CONTEXT" 2>/dev/null; then
    sed -i.bak "s/| $INSTANCE | .*/| $INSTANCE | $TIMESTAMP_DISPLAY | 新セッション開始 |/" "$SHARED_CONTEXT"
    rm -f "${SHARED_CONTEXT}.bak"
  fi
fi

git add . 2>/dev/null && git commit -m "session-start: $INSTANCE $(date +'%Y-%m-%d %H:%M')" --quiet 2>/dev/null || true
nohup git push origin main --quiet > /dev/null 2>&1 &
