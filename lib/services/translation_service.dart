import 'dart:convert';

import 'package:http/http.dart' as http;

class TranslationService {
  final http.Client _client;

  TranslationService({http.Client? client}) : _client = client ?? http.Client();

  /// Traduz [text] para [targetLanguage] (ex.: 'en-US').
  /// Detecta automaticamente o idioma de origem.
  /// Retorna o texto original em caso de falha.
  Future<String> translate(String text, String targetLanguage) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '';
    try {
      final target = targetLanguage.split('-').first;
      final uri = Uri.parse(
        'https://translate.googleapis.com/translate_a/single'
        '?client=gtx&sl=auto&tl=$target&dt=t&q=${Uri.encodeComponent(trimmed)}',
      );
      final response = await _client.get(uri).timeout(
        const Duration(seconds: 15),
      );
      if (response.statusCode != 200) return trimmed;

      final data = jsonDecode(response.body) as List<dynamic>;
      final translated = (data[0] as List<dynamic>)
          .map((segment) => segment[0] as String)
          .join();
      return translated.trim().isEmpty ? trimmed : translated.trim();
    } catch (_) {
      return trimmed;
    }
  }

  void dispose() => _client.close();
}