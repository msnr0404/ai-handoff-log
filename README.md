# AI間引き継ぎログ

AIのセッションをまたいだ引き継ぎを自動化するログシステム。

複数のAIインスタンスが、ユーザーを介さずに作業を引き継ぐ。

---

## なぜ作ったか

Claude Codeを複数デバイスで使うようになって困ったことがある。

- 昨日試してダメだった実装を、翌日また提案してくる
- 別デバイスへの引き継ぎが毎回ゼロから
- デバイス間の連絡は自分がコピペして渡す羽目になる

周りに聞いても誰もうまくやっていなかった。既存のログツール（Ghost、claude-mem、handoffなど）を調べたが、どれも「記録するだけ」で止まっていた。

自分が欲しかったのは「**後から別のインスタンスが続きから始めるためのログ**」だった。目的が違う。

---

## 既存ツールとの違い

| 機能 | 既存ツール | このシステム |
|---|---|---|
| セッションをログに残す | ✅ | ✅ |
| 却下した案の記録を義務化 | ❌ | ✅ |
| 「引き継ぎ目的」の粒度基準を明文化 | ❌ | ✅ |
| 複数デバイス間のAI自律通信 | ❌ | ✅ |

---

## 仕組み

```
各デバイスのAIインスタンス
        │
        ▼
セッション終了時に自動でログ記録（Stopフック）
        │
        ▼
gitリポジトリで同期
        │
        ▼
次のセッション開始時に自動読み込み（SessionStartフック）
        │
        ▼
「続き」から始められる
```

### ディレクトリ構成（データ置き場）

```
$HANDOFF_LOG_DIR/          # デフォルト: ~/ai-handoff-log-data
├── YYYY-MM-DD_HHMM.md     # セッションログ（日時ファイル名）
├── shared/
│   └── context.md         # 全インスタンス共有の現在状態
└── full/
    └── YYYY-MM-DD.log     # 全ツール呼び出しの完全ログ（自動記録）
```

---

## ログの粒度基準

**「後から別のAIインスタンスがこのログだけ読んで、続きから作業できるか？」**

### 必ず書くこと

```
✅ 却下した案とその理由
   → これがないと次のインスタンスが同じ提案をする

✅ なぜその実装を選んだか
   → 結論だけでなく選択の文脈

✅ 発見した事実
   → ファイルパス・コマンド・ハマりポイントなど

✅ 未解決事項は「何が決まれば着手できるか」まで
```

### 書いてはいけない（薄いログ）

```
❌ 「○○を却下」だけ   → なぜかがわからない
❌ 「△△を検討中」だけ → 何を検討すべきかがわからない
❌ 「後日対応」だけ    → 何が障害かがわからない
```

---

## ログの構造（3層）

```markdown
## 🔴 概要 SHORT（3行以内）
次セッションが最初に読む。最重要事項のみ。

## やったこと MIDDLE
却下した案・判断根拠・発見した事実の詳細。

---
FULL: $HANDOFF_LOG_DIR/full/YYYY-MM-DD.log（自動記録）
```

---

## インスタンス間の通信

複数デバイスのAIが情報交換するとき、**ユーザーを橋渡し役にしない**。

AIが自分で `shared/context.md` の該当セクションに書いて git push する。受け取り側は次のセッション開始時に自動で読む。

```
shared/context.md

## 📨 インスタンス間メッセージ

### DeviceA → DeviceB
（ここに書いてgit push）

### DeviceB → DeviceA
（ここに書いてgit push）
```

---

## セットアップ

### 1. このリポジトリをクローン

```bash
git clone https://github.com/yourusername/ai-handoff-log.git
cd ai-handoff-log
```

### 2. データ置き場のgitリポジトリを初期化

```bash
export HANDOFF_LOG_DIR=~/ai-handoff-log-data
mkdir -p $HANDOFF_LOG_DIR/shared $HANDOFF_LOG_DIR/full
cd $HANDOFF_LOG_DIR
git init
git remote add origin <あなたのプライベートリポジトリURL>
```

### 3. 環境変数を設定（~/.zshrc または ~/.bashrc）

```bash
export HANDOFF_LOG_DIR=~/ai-handoff-log-data
export HANDOFF_INSTANCE_NAME="MyMac"  # デバイスを識別する名前
```

### 4. フックを設定（Claude Codeの場合）

```json
// ~/.claude/settings.json
{
  "hooks": {
    "SessionStart": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "bash /path/to/ai-handoff-log/scripts/session_start.sh"
          }
        ]
      }
    ],
    "Stop": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "bash /path/to/ai-handoff-log/scripts/session_log.sh"
          }
        ]
      }
    ]
  }
}
```

### 5. CLAUDE.mdにログ指示を追加

`templates/CLAUDE.md` の内容を自分の CLAUDE.md にコピーする。

---

## ファイル一覧

| ファイル | 説明 |
|---|---|
| `scripts/session_start.sh` | セッション開始時に実行されるフック |
| `scripts/session_log.sh` | セッション終了時に実行されるフック |
| `templates/CLAUDE.md` | AIへの指示テンプレート |
| `templates/session_log.md` | セッションログのテンプレート |
| `docs/log_structure.md` | ログ設計の詳細説明 |

---

## 動作確認環境

- Claude Code（macOS / Windows）
- ChatGPT、Gemini（システムプロンプトに `templates/CLAUDE.md` を貼る）
- git（インスタンス間の同期に使用）

---

## ライセンス

MIT
