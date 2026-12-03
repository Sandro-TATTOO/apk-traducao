import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

enum AiMode { auto, gemini, ollama }
enum AiProvider { gemini, ollama }

class AiTutorService {
  static const String _prefsGeminiKey = 'gemini_api_key';
  static const String _prefsModeKey = 'ai_mode';
  static const String _prefsOllamaUrlKey = 'ollama_base_url';
  static const String _prefsOllamaModelKey = 'ollama_model';

  final Connectivity _connectivity = Connectivity();
  final SharedPreferences _prefs;
  final String _adminGeminiKey;

  GenerativeModel? _geminiModel;
  String _ollamaBaseUrl = 'http://localhost:11434';
  String get ollamaBaseUrl => _ollamaBaseUrl;
  String _ollamaModel = 'llama3.2:3b';
  String get ollamaModel => _ollamaModel;

  AiMode _mode = AiMode.auto;
  AiProvider _activeProvider = AiProvider.gemini;
  bool _isOnline = true;
  bool _initialized = false;

  String? _lastError;
  String? get lastError => _lastError;

  AiMode get mode => _mode;
  AiProvider get activeProvider => _activeProvider;
  bool get isOnline => _isOnline;
  bool get isUsingOllama => _activeProvider == AiProvider.ollama;

  StreamController<AiProvider>? _providerController;
  Stream<AiProvider> get onProviderChanged =>
      _providerController?.stream ?? const Stream.empty();

  AiTutorService(this._prefs, {String? adminGeminiKey})
      : _adminGeminiKey = adminGeminiKey ?? '';

  Future<void> initialize({String? geminiApiKey}) async {
    if (_initialized) return;

    _mode = AiMode.values.byName(
      _prefs.getString(_prefsModeKey) ?? AiMode.auto.name,
    );
    _ollamaBaseUrl = _prefs.getString(_prefsOllamaUrlKey) ?? _ollamaBaseUrl;
    _ollamaModel = _prefs.getString(_prefsOllamaModelKey) ?? _ollamaModel;

    // Prioridade: parâmetro explícito > chave de admin (--dart-define) > chave salva pelo usuário
    final key = geminiApiKey ?? (_adminGeminiKey.isNotEmpty ? _adminGeminiKey : _prefs.getString(_prefsGeminiKey));
    if (key != null && key.isNotEmpty) {
      _geminiModel = GenerativeModel(model: 'gemini-1.5-flash', apiKey: key);
    }

    _checkConnectivity();
    _connectivity.onConnectivityChanged.listen((results) {
      _checkConnectivityFromResults(results);
    });

    _updateActiveProvider();
    _initialized = true;
  }

  Future<void> _checkConnectivity() async {
    final results = await _connectivity.checkConnectivity();
    _checkConnectivityFromResults(results);
  }

  void _checkConnectivityFromResults(List<ConnectivityResult> results) {
    final wasOnline = _isOnline;
    _isOnline = results.any((r) => r != ConnectivityResult.none);
    if (_isOnline != wasOnline) {
      _updateActiveProvider();
    }
  }

  void _updateActiveProvider() {
    final previous = _activeProvider;
    if (_mode == AiMode.gemini) {
      _activeProvider = AiProvider.gemini;
    } else if (_mode == AiMode.ollama) {
      _activeProvider = AiProvider.ollama;
    } else {
      _activeProvider = _isOnline ? AiProvider.gemini : AiProvider.ollama;
    }
    if (_activeProvider != previous && _providerController != null) {
      _providerController?.add(_activeProvider);
    }
  }

  Future<void> setMode(AiMode mode) async {
    _mode = mode;
    await _prefs.setString(_prefsModeKey, mode.name);
    _updateActiveProvider();
  }

  Future<void> setGeminiApiKey(String key) async {
    await _prefs.setString(_prefsGeminiKey, key);
    if (key.isNotEmpty) {
      _geminiModel = GenerativeModel(model: 'gemini-1.5-flash', apiKey: key);
    } else {
      _geminiModel = null;
    }
    _updateActiveProvider();
  }

  Future<void> setOllamaConfig({String? baseUrl, String? model}) async {
    if (baseUrl != null) {
      _ollamaBaseUrl = baseUrl;
      await _prefs.setString(_prefsOllamaUrlKey, baseUrl);
    }
    if (model != null) {
      _ollamaModel = model;
      await _prefs.setString(_prefsOllamaModelKey, model);
    }
    _updateActiveProvider();
  }

  Future<String?> getGeminiApiKey() async {
    return _prefs.getString(_prefsGeminiKey);
  }

  String _buildSystemPrompt() {
    return '''Você é um tutor de idiomas amigável e paciente.
Seu papel:
- Converse naturalmente com o usuário no idioma alvo (inglês por padrão).
- Corrija erros gentilmente e explique a forma correta.
- Traduza palavras/frases quando solicitado.
- Forneça dicas de pronúncia (fonética simples, sílabas tônicas).
- Adapte o vocabulário ao nível do usuário.
- Seja encorajador e didático.

Formato de resposta:
- Resposta curta e direta (máx. 2-3 frases).
- Se corrigir: "Correção: [frase correta] — [explicação breve]".
- Se traduzir: "Tradução: [texto traduzido]".
- Se pronunciar: "Pronúncia: [guia fonético simples]".
''';
  }

  Future<String> chat(String userMessage) async {
    _lastError = null;

    if (_activeProvider == AiProvider.gemini) {
      final result = await _chatGemini(userMessage);
      if (result != null) return result;
      // Fallback para Ollama se Gemini falhar
      _lastError = 'Gemini indisponível, tentando Ollama local...';
    }

    return _chatOllama(userMessage);
  }

  Future<String?> _chatGemini(String message) async {
    if (_geminiModel == null) return null;
    try {
      final chat = _geminiModel!.startChat(history: [
        Content.model([TextPart(_buildSystemPrompt())]),
      ]);
      final response = await chat.sendMessage(Content.text(message));
      return response.text?.trim();
    } catch (e) {
      return null;
    }
  }

  Future<String> _chatOllama(String message) async {
    try {
      final uri = Uri.parse('$_ollamaBaseUrl/api/chat');
      final body = jsonEncode({
        'model': _ollamaModel,
        'messages': [
          {'role': 'system', 'content': _buildSystemPrompt()},
          {'role': 'user', 'content': message},
        ],
        'stream': false,
        'options': {'temperature': 0.7, 'num_predict': 200},
      });
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: body,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception('Ollama erro: ${response.statusCode}');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return (data['message']?['content'] as String?)?.trim() ??
          'Erro: resposta vazia do Ollama.';
    } catch (e) {
      return 'Erro ao conectar com Ollama local: $e';
    }
  }

  Future<void> dispose() async {
    await _providerController?.close();
    _providerController = null;
  }
}