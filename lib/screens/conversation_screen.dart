import 'package:flutter/material.dart';

import '../services/translation_service.dart';
import '../services/voice_service.dart';
import '../utils/app_theme.dart';

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({super.key});

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final VoiceService _voice = VoiceService();
  final TranslationService _translator = TranslationService();

  VoiceStatus _status = VoiceStatus.idle;
  String _recognized = '';
  String _message = 'Toque em Falar e diga algo em inglês.';
  String _avatarLanguage = 'en-US';
  double _speechRate = 0.5;
  String _voiceGender = 'female';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _voice.onStatusChanged = (status) {
      if (mounted) setState(() => _status = status);
    };
    _voice.onTranscriptChanged = (text) {
      if (mounted) setState(() => _recognized = text);
    };
  }

  @override
  void dispose() {
    _controller.dispose();
    _voice.dispose();
    _translator.dispose();
    super.dispose();
  }

  Future<void> _onFalar() async {
    if (_status == VoiceStatus.listening) {
      await _voice.stopListening();
      await _falarAvatar();
      return;
    }

    setState(() => _message = 'Preparando microfone...');
    final ok = await _voice.initialize();
    if (!ok) {
      setState(() => _message = _voice.lastError);
      return;
    }

    await _voice.startListening();
    if (_status == VoiceStatus.listening) {
      _controller.repeat();
      setState(() => _message = 'Ouvindo... fale agora.');
    }
  }

  Future<void> _falarAvatar() async {
    final original = _recognized.trim();
    if (original.isEmpty) {
      setState(() => _message = 'Nenhum áudio captado. Tente novamente.');
      return;
    }

    setState(() => _message = 'Traduzindo...');
    final translated = await _translator.translate(original, _avatarLanguage);

    setState(() => _message = 'Avatar falando...');
    await _voice.speak(translated);
    setState(() => _message = 'Toque em Falar para responder.');
  }

  Future<void> _onOuvirAvatar() async {
    await _falarAvatar();
  }

  @override
  Widget build(BuildContext context) {
    final isListening = _status == VoiceStatus.listening;
    final isSpeaking = _status == VoiceStatus.speaking;
    final avatarSize = MediaQuery.sizeOf(context).width < 400 ? 140.0 : 180.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Conversa')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: avatarSize,
                  height: avatarSize,
                  decoration: const BoxDecoration(
                    color: AppTheme.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      Icons.smart_toy,
                      size: avatarSize * 0.5,
                      color: isListening
                          ? AppTheme.secondary
                          : isSpeaking
                              ? AppTheme.success
                              : AppTheme.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isListening
                    ? 'Ouvindo...'
                    : isSpeaking
                        ? 'Falando...'
                        : 'Toque para falar',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                _message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              if (_recognized.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Você: $_recognized',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Idioma do Avatar',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _avatarLanguage,
                    isExpanded: true,
                    items: kAvatarLanguages
                        .map((lang) => DropdownMenuItem(
                              value: lang.code,
                              child: Text(lang.label),
                            ))
                        .toList(),
                    onChanged: (value) async {
                      if (value == null) return;
                      setState(() => _avatarLanguage = value);
                      await _voice.setAvatarLanguage(value);
                      final name = kAvatarLanguages
                          .firstWhere((l) => l.code == value)
                          .label;
                      setState(() => _message =
                          'Avatar falará em $name. Toque em Ouvir Avatar.');
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Velocidade da Voz',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Row(
                children: [
                  const Text('0.1x'),
                  Expanded(
                    child: Slider(
                      value: _speechRate,
                      min: 0.1,
                      max: 1.0,
                      divisions: 18,
                      label: '${_speechRate.toStringAsFixed(2)}x',
                      onChanged: (value) {
                        setState(() => _speechRate = value);
                      },
                      onChangeEnd: (value) async {
                        await _voice.setSpeechRate(value);
                      },
                    ),
                  ),
                  Text('${_speechRate.toStringAsFixed(2)}x'),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Modelo de Voz',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'female',
                    label: Text('Feminino'),
                    icon: Icon(Icons.face_3),
                  ),
                  ButtonSegment(
                    value: 'male',
                    label: Text('Masculino'),
                    icon: Icon(Icons.face),
                  ),
                ],
                selected: {_voiceGender},
                onSelectionChanged: (selection) async {
                  setState(() => _voiceGender = selection.first);
                  await _voice.setVoiceGender(selection.first);
                },
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _onFalar,
                  icon: Icon(isListening ? Icons.stop : Icons.mic),
                  label: Text(isListening ? 'Parar' : 'Falar'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _onOuvirAvatar,
                  icon: const Icon(Icons.volume_up),
                  label: const Text('Ouvir Avatar'),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}