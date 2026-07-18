# <think>ブロックのUI対応および出力トークン制限緩和の設計

## 1. 背景と課題

現在開発中のチャットアプリにおいて、以下の2つの問題が発生しています。
1. **思考プロセスの非表示・タグの残存**: DeepSeek等のモデルが `<think>...</think>` を出力した場合、UI（`flutter_markdown`）上で `<think>` が未知のHTMLタグとして無視され非表示になる一方で、終了タグ `</think>` が文字としてそのまま表示されてしまう。
2. **長文出力の途切れ（トークン制限）**: コンテキストサイズが大きいモデルを利用していても、回答が4096トークン近辺で強制終了あるいは途切れてしまう。

## 2. 解決案・設計方針

### 2.1 思考プロセス（`<think>` タグ）のUI対応
すでに本アプリの `MessageBubble` には、`Message.thinkingContent` が存在する場合に「思考過程」として折りたためるUIアコーディオンが実装されています。
これを利用し、LLMからのストリーミング応答を受信する段階（`ChatProvider`）で、`<think>...</think>` のタグを動的に抽出し、`thinkingContent` プロパティへ分離する設計とします。

**対応箇所とフロー:**
- `lib/providers/chat_provider.dart` のストリーミング更新ループ内で文字列 `fullResponse` に `<think>` が含まれるかチェック。
- 含まれていれば `<think>` の直後から `</think>`（未到達なら末尾）までの中身を切り出して整理し、`thinkingContent` に格納。
- 画面に表示する本文（`content`）からは、`<think>` ブロック部分の文字列を削除する。

### 2.2 出力トークン制限（長文途切れ）の対応
現在、`LlmProviderConfig` で `maxTokens` などがユーザーUIで設定できるようになっていますが、各リモートAPIや互換APIプロバイダー（`vllm_provider.dart` や `openai_provider.dart` 等）のリクエストボディに `max_tokens` の値が付与されていません。このため、バックエンドのLLMエンジンがデフォルトの最大トークン長で生成を強制ストップしていると思われます。

**対応箇所とフロー:**
- 各ソースコード (`vllm_provider.dart`, `openai_provider.dart`, `azure_openai_provider.dart`, `llamacpp_provider.dart`) の `getChatCompletion` および `streamChatCompletion` におけるリクエストペイロードに `max_tokens` の値を付与する処理を追加します。
  ```dart
  if (config.effectiveMaxTokens != null) {
      body['max_tokens'] = config.effectiveMaxTokens;
  }
  ```
- これにより、アプリ内のプロバイダ設定で指定した最大トークン（デフォルト8192等）まで上限が延長されます。

## 3. 実装のToDo（todo.md 記載内容）
- [ ] docsフォルダに本設計・ToDoを保存する
- [ ] `lib/providers/chat_provider.dart` の修正： `<think>` の抽出ロジック追加
- [ ] `lib/services/providers/vllm_provider.dart` の修正： max_tokens の付与
- [ ] `lib/services/providers/openai_provider.dart` の修正： max_tokens の付与
- [ ] `lib/services/providers/azure_openai_provider.dart` の修正： max_tokens の付与
- [ ] `lib/services/providers/llamacpp_provider.dart` の確認と修正： max_tokens の付与
- [ ] ローカルテスト・動作確認、リモートリポジトリへコミット
