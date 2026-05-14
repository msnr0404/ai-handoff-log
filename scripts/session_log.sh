#!/bin/bash
# session_log.sh — Stop フック
# セッション終了時（AIの各レスポンス後）に実行される。
# ログにSHORTが記入されたらgit pushして完了とみなす。
#
# 環境変数:
#   HANDOFF_LOG_DIR      ログの保存先ディレクトリ（デフォルト: ~/ai-handoff-log-data）
#   HANDOFF_INSTANCE_NAME  このインスタンスの識別名（デフォルト: hostname）

LOG_DIR="${HANDOFF_LOG_DIR:-$HOME/ai-handoff-log-data}"
INSTANCE="${HANDOFF_INSTANCE_NAME:-$(hostname)}"
MARKER="/tmp/handoff_current_session"
SHARED_CONTEXT="$LOG_DIR/shared/context.md"

# ─── 完了済みセッションはスキップ ───
[ "$(cat "$MARKER" 2>/dev/null)" = "COMPLETED" ] && exit 0

# ─── マーカーがなければテンプレートを新規作成 ───
if [ ! -f "$MARKER" ]; then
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
EOF
fi

SESSION_FILE=$(cat "$MARKER")

# ─── SHORT記入済み判定 ───
UNFILLED=$(grep -c "（セッション終了時に記入）" "$SESSION_FILE" 2>/dev/null || echo 0)

# ─── 変更があればコミット ───
cd "$LOG_DIR"
CHANGED=$(git diff --name-only HEAD 2>/dev/null; git ls-files --others --exclude-standard 2>/dev/null)
if [ -n "$CHANGED" ]; then
  git add .
  git commit -m "update: $(date +'%Y-%m-%d %H:%M')" --quiet 2>/dev/null || true
fi

# ─── SHORT記入済みなら完了処理 ───
if [ "$UNFILLED" -lt 2 ]; then
  # context.md のインスタンス状態を更新
  if [ -f "$SHARED_CONTEXT" ]; then
    TIMESTAMP_DISPLAY=$(date +'%Y-%m-%d %H:%M')
    if grep -q "| $INSTANCE |" "$SHARED_CONTEXT" 2>/dev/null; then
      sed -i.bak "s/| $INSTANCE | .*/| $INSTANCE | $TIMESTAMP_DISPLAY | セッション完了 |/" "$SHARED_CONTEXT"
      rm -f "${SHARED_CONTEXT}.bak"
    fi
    git add shared/context.md 2>/dev/null
    git commit -m "session-end: $INSTANCE $(date +'%Y-%m-%d %H:%M')" --quiet 2>/dev/null || true
  fi

  echo "COMPLETED" > "$MARKER"
fi

# push（失敗時はサイレント）
nohup bash -c "cd '$LOG_DIR' && git push origin main --quiet 2>/dev/null" > /dev/null 2>&1 &
