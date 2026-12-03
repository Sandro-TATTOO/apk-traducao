import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

enum VoiceStatus { idle, listening, processing, speaking, error, unavailable }

class AvatarLanguage {
  final String code;
  final String label;
  const AvatarLanguage(this.code, this.label);
}

const List<AvatarLanguage> kAvatarLanguages = [
  AvatarLanguage('en-US', 'Inglês (EUA)'),
  AvatarLanguage('en-GB', 'Inglês (Reino Unido)'),
  AvatarLanguage('pt-BR', 'Português (Brasil)'),
  AvatarLanguage('es-ES', 'Espanhol'),
  AvatarLanguage('fr-FR', 'Francês'),
  AvatarLanguage('de-DE', 'Alemão'),
  AvatarLanguage('it-IT', 'Italiano'),
  AvatarLanguage('ja-JP', 'Japonês'),
];

class VoiceService {
  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _initialized = false;
  bool _isListening = false;
  bool _voicesLoaded = false;

  String _avatarLanguage = 'en-US';
  String get avatarLanguage => _avatarLanguage;

  double _speechRate = 0.5;
  double get speechRate => _speechRate;

  String _voiceGender = 'female';
  String get voiceGender => _voiceGender;

  List<dynamic> _availableVoices = [];
  List<dynamic> get availableVoices => List.unmodifiable(_availableVoices);

  VoiceStatus _status = VoiceStatus.idle;
  VoiceStatus get status => _status;

  String _lastError = '';
  String get lastError => _lastError;

  String _recognizedText = '';
  String get recognizedText => _recognizedText;

  final List<String> _transcript = [];
  List<String> get transcript => List.unmodifiable(_transcript);

  ValueChanged<VoiceStatus>? onStatusChanged;
  ValueChanged<String>? onTranscriptChanged;

  bool get isListening => _isListening;

  Future<bool> initialize() async {
    if (_initialized) return true;
    try {
      _initialized = await _speech.initialize(
        onError: (e) {
          _lastError = 'Erro de reconhecimento: ${e.errorMsg}';
          _setStatus(VoiceStatus.error);
        },
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _isListening = false;
            if (_status == VoiceStatus.listening) {
              _setStatus(VoiceStatus.idle);
            }
          }
        },
      );

      // Configuração de TTS é rápida e não deve bloquear a captura de áudio.
      await _tts.setLanguage(_avatarLanguage);
      await _tts.setSpeechRate(_speechRate);
      await _tts.setVolume(1.0);
      // Carrega vozes em segundo plano (não bloqueia o microfone).
      unawaited(_setupVoice());

      if (!_initialized) {
        _lastError = _speech.isAvailable
            ? 'Reconhecimento de voz indisponível neste dispositivo.'
            : 'Permissão do microfone não concedida.';
        _setStatus(VoiceStatus.unavailable);
      } else {
        _setStatus(VoiceStatus.idle);
      }
      return _initialized;
    } catch (e) {
      _lastError = 'Falha ao iniciar o serviço de voz: $e';
      _setStatus(VoiceStatus.error);
      return false;
    }
  }

  Future<void> startListening() async {
    if (!_initialized) {
      final ok = await initialize();
      if (!ok) return;
    }
    if (_isListening) return;

    _recognizedText = '';
    _isListening = true;
    _setStatus(VoiceStatus.listening);

    await _speech.listen(
      onResult: (result) {
        _recognizedText = result.recognizedWords;
        onTranscriptChanged?.call(_recognizedText);
      },
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
      ),
    );
  }

  Future<void> stopListening() async {
    if (!_isListening) return;
    await _speech.stop();
    _isListening = false;
    if (_recognizedText.trim().isNotEmpty) {
      _transcript.add(_recognizedText.trim());
      onTranscriptChanged?.call(_recognizedText);
    }
    _setStatus(VoiceStatus.idle);
  }

  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    _setStatus(VoiceStatus.speaking);
    await _tts.speak(text);
    _setStatus(VoiceStatus.idle);
  }

  Future<void> setAvatarLanguage(String languageCode) async {
    _avatarLanguage = languageCode;
    try {
      await _tts.setLanguage(languageCode);
      unawaited(_setupVoice());
    } catch (e) {
      _lastError = 'Não foi possível definir o idioma do avatar: $e';
    }
  }

  Future<void> setSpeechRate(double rate) async {
    _speechRate = rate.clamp(0.1, 1.0);
    try {
      await _tts.setSpeechRate(_speechRate);
    } catch (e) {
      _lastError = 'Não foi possível ajustar a velocidade: $e';
    }
  }

  Future<void> setVoiceGender(String gender) async {
    _voiceGender = gender;
    await _applyGenderVoice();
  }

  Future<void> _loadVoices() async {
    if (_voicesLoaded) return;
    _voicesLoaded = true;
    try {
      final voices = await _tts.getVoices.catchError((_) => null);
      _availableVoices = voices ?? [];
    } catch (_) {
      _availableVoices = [];
    }
  }

  Future<void> _setupVoice() async {
    await _loadVoices();
    await _applyGenderVoice();
  }

  Future<void> _applyGenderVoice() async {
    if (_availableVoices.isEmpty) return;
    final lang = _avatarLanguage.toLowerCase();
    final candidates = _availableVoices.where((v) {
      final locale = (v['locale'] ?? '').toString().toLowerCase();
      return locale.startsWith(lang.split('-').first);
    }).toList();

    if (candidates.isEmpty) return;

    final isFemale = _voiceGender == 'female';
    final match = candidates.firstWhere((v) {
      final name = (v['name'] ?? '').toString().toLowerCase();
      final femaleHints = ['female', 'woman', 'f', 'zira', 'samantha', 'victoria', 'maria', 'luciana', 'francisca'];
      final maleHints = ['male', 'man', 'm', 'david', 'daniel', 'alex', 'fred', 'joaquim'];
      if (isFemale && femaleHints.any((h) => name.contains(h))) return true;
      if (!isFemale && maleHints.any((h) => name.contains(h))) return true;
      return false;
    }, orElse: () => candidates.first);

    try {
      await _tts.setVoice(match['name'] ?? match['short_name'] ?? '');
    } catch (_) {}
  }

  Future<void> cancel() async {
    await _speech.cancel();
    _isListening = false;
    _setStatus(VoiceStatus.idle);
  }

  void _setStatus(VoiceStatus status) {
    _status = status;
    onStatusChanged?.call(status);
  }

  Future<void> dispose() async {
    await _speech.cancel();
    await _tts.stop();
  }
}