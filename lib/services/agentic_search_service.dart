import 'package:flutter/foundation.dart';
import '../models/message.dart';
import '../services/searxng_service.dart';
import 'llm_provider.dart';

/// Agentic検索設定
class AgenticSearchConfig {
  final bool enabled;                // 有効/無効
  final int maxAutoSearches;         // 自動検索の最大回数
  final int minQueryLength;          // 検索トリガーの最小クエリ長

  const AgenticSearchConfig({
    this.enabled = true,
    this.maxAutoSearches = 2,
    this.minQueryLength = 10,
  });

  AgenticSearchConfig copyWith({
    bool? enabled,
    int? maxAutoSearches,
    int? minQueryLength,
  }) {
    return AgenticSearchConfig(
      enabled: enabled ?? this.enabled,
      maxAutoSearches: maxAutoSearches ?? this.maxAutoSearches,
      minQueryLength: minQueryLength ?? this.minQueryLength,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'maxAutoSearches': maxAutoSearches,
    'minQueryLength': minQueryLength,
  };

  factory AgenticSearchConfig.fromJson(Map<String, dynamic> json) {
    return AgenticSearchConfig(
      enabled: json['enabled'] as bool? ?? true,
      maxAutoSearches: json['maxAutoSearches'] as int? ?? 2,
      minQueryLength: json['minQueryLength'] as int? ?? 10,
    );
  }
}

/// Agentic検索結果
class AgenticSearchResult {
  final bool searchPerformed;        // 検索を実行したか
  final String? searchReason;        // 検索理由
  final List<SearchResult> results;  // 検索結果
  final String? enhancedContext;     // 強化されたコンテキスト

  const AgenticSearchResult({
    required this.searchPerformed,
    this.searchReason,
    this.results = const [],
    this.enhancedContext,
  });
}

/// Agentic検索サービス - 通常会話時にルールベースで自動検索判断
class AgenticSearchService {
  final SearxngService _searxng;
  final AgenticSearchConfig config;

  AgenticSearchService({
    required SearxngService searxng,
    LlmProvider? llm, // 後方互換性のために残すが、ルールベース判断のため未使用
    this.config = const AgenticSearchConfig(),
  })  : _searxng = searxng;

  /// メッセージを分析し、必要であればWeb検索を実行
  Future<AgenticSearchResult> analyzeAndSearch(
    List<Message> conversationHistory,
    String userMessage,
  ) async {
    if (!config.enabled) {
      return const AgenticSearchResult(searchPerformed: false);
    }

    if (userMessage.length < config.minQueryLength) {
      return const AgenticSearchResult(searchPerformed: false);
    }

    // Step 1: 検索が必要かどうかを判断
    final needsSearch = await _analyzeNeedForSearch(
      conversationHistory,
      userMessage,
    );

    if (!needsSearch.needed) {
      return const AgenticSearchResult(searchPerformed: false);
    }

    // Step 2: 検索クエリを生成
    final searchQuery = needsSearch.suggestedQuery ?? userMessage;
    debugPrint('Agentic Search: Query = "$searchQuery"');

    // Step 3: 検索を実行
    try {
      final results = await _searxng.search(searchQuery, maxResults: 5);
      
      if (results.isEmpty) {
        return AgenticSearchResult(
          searchPerformed: true,
          searchReason: needsSearch.reason,
          results: [],
        );
      }

      // Step 4: 検索結果をコンテキストとして整形
      final context = SearxngService.formatForContext(results);

      return AgenticSearchResult(
        searchPerformed: true,
        searchReason: needsSearch.reason,
        results: results,
        enhancedContext: context,
      );
    } catch (e) {
      return AgenticSearchResult(
        searchPerformed: true,
        searchReason: needsSearch.reason,
        results: [],
      );
    }
  }

  /// 検索が必要かどうかを分析（ルールベース - LLM呼び出しなし）
  /// ローカルLLMでは応答が遅いため、LLMで判断すると2回呼び出しになり
  /// 応答がさらに遅くなる。キーワードベースで高速に判断する。
  Future<_SearchNeedAnalysis> _analyzeNeedForSearch(
    List<Message> history,
    String userMessage,
  ) async {
    // 明らかに検索が不要なケース
    if (_isSimpleGreeting(userMessage)) {
      return _SearchNeedAnalysis(needed: false);
    }

    // 検索不要パターン
    if (_isNoSearchNeeded(userMessage)) {
      return _SearchNeedAnalysis(needed: false);
    }

    // 時事的・検索向きキーワードを含む場合
    if (_containsTimelyKeywords(userMessage)) {
      // キーワードからクエリを生成
      final query = _generateSearchQuery(userMessage);
      return _SearchNeedAnalysis(
        needed: true,
        reason: '時事的なキーワードを検出',
        suggestedQuery: query,
      );
    }

    // 明示的な検索・調査依頼
    if (_containsSearchRequest(userMessage)) {
      final query = _generateSearchQuery(userMessage);
      return _SearchNeedAnalysis(
        needed: true,
        reason: 'ユーザーからの検索・調査依頼を検出',
        suggestedQuery: query,
      );
    }

    // デフォルトは検索しない
    return _SearchNeedAnalysis(needed: false);
  }

  /// 検索不要パターン
  bool _isNoSearchNeeded(String message) {
    final lower = message.toLowerCase();
    final noSearchPatterns = [
      '検索せずに', '検索しないで', '検索なしで',
      '修正して', '直して', '書き換えて', '変換して',
      'リファクタ', '整形して', 'フォーマットして',
      '要約して', 'まとめて', '翻訳して',
    ];
    return noSearchPatterns.any((p) => lower.contains(p));
  }

  /// 検索・調査を明示的に依頼しているか
  bool _containsSearchRequest(String message) {
    final lower = message.toLowerCase();
    final searchPatterns = [
      '調べて', '検索して', '探して', '教えて',
      'について調査', '情報を集めて', '最新情報',
      'どうなって', 'どうなった', '現状は',
    ];
    return searchPatterns.any((p) => lower.contains(p));
  }

  /// ユーザーメッセージから検索クエリを生成（ルールベース）
  String _generateSearchQuery(String userMessage) {
    // 不要な語尾・助詞を除去して検索キーワードを生成
    String query = userMessage
        .replaceAll(RegExp(r'(を|が|は|の|に|で|と|から|まで|について|って)?(教えて|調べて|検索して|探して|知りたい|見せて)[ください。？?]*$'), '')
        .replaceAll(RegExp(r'[？?。！!、,]'), ' ')
        .trim();
    
    // 長すぎる場合は短縮
    if (query.length > 100) {
      query = query.substring(0, 100);
    }
    
    return query.isEmpty ? userMessage : query;
  }

  /// 簡単な挨拶かどうか
  bool _isSimpleGreeting(String message) {
    final greetings = ['こんにちは', 'おはよう', 'こんばんは', 'ありがとう', 'よろしく', 'はい', 'いいえ', 'ok', 'thanks'];
    final lower = message.toLowerCase().trim();
    return greetings.any((g) => lower == g || lower.startsWith('$g '));
  }

  /// 時事的なキーワードを含むか
  bool _containsTimelyKeywords(String message) {
    final keywords = ['最新', '今日', '昨日', '今週', '今月', '2024', '2025', '2026', 'ニュース', '速報', '現在の', '最近の'];
    return keywords.any((k) => message.contains(k));
  }


}

/// 内部用: 検索必要性分析結果
class _SearchNeedAnalysis {
  final bool needed;
  final String? reason;
  final String? suggestedQuery;

  _SearchNeedAnalysis({
    required this.needed,
    this.reason,
    this.suggestedQuery,
  });
}
