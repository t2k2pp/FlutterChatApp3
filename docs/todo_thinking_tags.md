# 思考プロセスタグの修正ToDo

- [x] 設計の見直し（コンテキスト上限指定を廃止し、`<thought>`, `<reasoning>`, `<step>` 等の類似タグ対応へ方針変更）
- [x] `lib/providers/chat_provider.dart` 更新完了
  - `think`, `thought`, `reasoning`, `step` のタグを抽出し、`thinkingContent`へ格納
- [x] （確認事項）リモートリポジトリへのコミットについて
  - ※実行環境の都合により、チャットAI側から `git` コマンドがエラー（Windows上のSandbox実行制限）で失敗してしまいます。お手数ですが、ユーザー様の環境から `git commit` および `push` をお願いいたします。
