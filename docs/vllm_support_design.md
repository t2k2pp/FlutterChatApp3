# vLLM サポート設計書

## 概要
当アプリケーションでローカルまたはリモートの「vLLM」サーバーに接続し、LLM推論を利用できるようにするためのプロバイダー追加対応の設計書。

## vLLM の仕様と前提
- **API互換性**: vLLMはOpenAI API完全互換のエンドポイントを提供する。
- **ベースURL**: デフォルトとして `http://localhost:8000/v1` を想定。
- **APIキー**: 主にローカル環境で利用されるため、APIキーは必須とせず、設定されていない場合でもBearerトークンのエラーを引き起こさない実装とする。
- **モデル名**: OpenAI互換の `/v1/chat/completions` では `model` パラメータが必要なため、任意または `default` を設定できるようにする。

## 実装方針

### 1. プロバイダーコア拡張
- **`LlmProviderType`** (in `llm_provider.dart`)
  - `vllm` 列挙子を追加。
- **`LlmProviderConfig`** (in `llm_provider.dart`)
  - `defaultVllm` を定義。
  - URLやモデルの初期値を提供。

### 2. VllmProviderクラスの実装
- `OpenAIProvider` とほぼ同じ動きをするが、APIキーが空の場合に例外をスローせず、リクエストヘッダに `Authorization` を含めない、もしくは空のままリクエストを通すように制御する。
- **テスト接続 (`testConnection`)**: OpenAI API互換である `/models` を叩いて HTTP 200 が返るかを確認する。

### 3. マネージャー・UIへの組み込み
- **`LlmProviderManager`**
  - プロバイダーインスタンス生成時に `VllmProvider` を返す。
  - デフォルト追加処理で `vllm` を許容。
- **`LlmProviderScreen`**
  - プロバイダー一覧・追加メニューに表示。
  - アイコンは `Icons.memory` または `Icons.storage` 、カラーはパープル/ティール系を採用。
  - 編集ダイアログで「APIキー」は入力可能だが、空でも許容するUI表示とする。
