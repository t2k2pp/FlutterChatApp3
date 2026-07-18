# ローカルLLMモデル名選択機能 設計書

## 概要
ユーザーからの指示「ローカルLLM系（vLLMやLlama.cppなど）において、モデル名を手打ちするのではなく、API経由で取得した候補から選ぶ形に修正する」要件の設計と実装方針。

## 対象
- `LlmProviderType.llamaCpp`
- `LlmProviderType.vllm`

## 実装方針

### 1. `LlmProvider` インターフェースの拡張
- **追加メソッド**: `Future<List<String>> getModels();`
- プロバイダーが利用可能なモデル名の一覧をリストとして非同期で返却するメソッドを全プロバイダークラスに実装（インターフェースへの追加）。

### 2. プロバイダーごとの `getModels` 実装
- **Llama.cpp (`LlamaCppProvider`)**
  - エンドポイント: `GET {baseUrl}/models`
  - JSON構造: `{"data": [{"id": "model_name"}, ...]}` やこれに準ずるOpenAI互換レスポンスから `id` のリストを抽出する。
- **vLLM (`VllmProvider`)**
  - エンドポイント: `GET {baseUrl}/models`
  - JSON構造: Llama.cpp同様のOpenAI互換。
- **その他 (Claude, OpenAI, Gemini, Azure等)**
  - 現在はローカルLLM系のみに焦点を当てるという方針のため、空リスト `[]` を返す簡易実装とする。

### 3. マネージャーの拡張
- **追加する機能**: `Future<List<String>> fetchModelsForConfig(LlmProviderConfig config)`
- 設定（設定途中・未保存のものを含む）を受け取り、一時的に `LlmProvider` を生成して `getModels()` を呼び出した結果を返す。

### 4. UI（`LlmProviderScreen`）の変更
- **状態管理の追加**
  - ダイアログ内部（`StatefulBuilder` 内）に `List<String>? availableModels` および `bool isFetchingModels` を保持。
- **API取得トリガー**
  - ダイアログを開いた際、対象がローカルLLMであれば自動取得、または「モデル取得↻」ボタンを設置して取得を開始。
- **モデル入力欄の切り替え**
  - 取得結果（`availableModels` が non-null で空でない場合）: `DropdownButtonFormField` を表示してリストから選択。
  - 取得結果が空・エラーの場合: 既存の `TextField` (手打ち用) を表示するフォールバック設計。
