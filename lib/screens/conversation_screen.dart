import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/ai_tutor_service.dart';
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
  late final AiTutorService _aiTutor;

  VoiceStatus _status = VoiceStatus.idle;
  String _recognized = '';
  String _message = 'Toque em Falar e diga algo.';
  String _avatarLanguage = 'en-US';
  double _speechRate = 0.5;
  String _voiceGender = 'female';

  AiMode _aiMode = AiMode.auto;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _aiTutor = context.read<AiTutorService>();
    _aiMode = _aiTutor.mode;

    _voice.onStatusChanged = (status) {
      if (mounted) setState(() => _status = status);
    };
    _voice.onTranscriptChanged = (text) {
      if (mounted) setState(() => _recognized = text);
    };
    _aiTutor.onProviderChanged.listen((provider) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _voice.dispose();
    _translator.dispose();
    _aiTutor.dispose();
    super.dispose();
  }

  Future<void> _onFalar() async {
    if (_status == VoiceStatus.listening) {
      await _voice.stopListening();
      await _processWithAi();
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

  Future<void> _processWithAi() async {
    final original = _recognized.trim();
    if (original.isEmpty) {
      setState(() => _message = 'Nenhum áudio captado. Tente novamente.');
      return;
    }

    setState(() => _message = 'Processando com IA...');

    // 1. Tradução para o idioma do avatar
    final translated = await _translator.translate(original, _avatarLanguage);

    // 2. Resposta da IA (tutor)
    final aiResponse = await _aiTutor.chat(
      'Usuário disse: "$original". Tradução: "$translated". '
      'Responda naturalmente em ${_avatarLanguage.split('-').first} '
      'como tutor, corriga se necessário e continue a conversa.',
    );

    setState(() => _message = 'Avatar falando...');
    await _voice.speak(aiResponse);
    setState(() => _message = 'Toque em Falar para responder.');
  }

  Future<void> _onOuvirAvatar() async {
    await _processWithAi();
  }

  Future<void> _showAiConfigDialog() async {
    final TextEditingController geminiKeyController = TextEditingController(
      text: await _aiTutor.getGeminiApiKey() ?? '',
    );
    final TextEditingController ollamaUrlController = TextEditingController(
      text: _aiTutor.ollamaBaseUrl,
    );
    final TextEditingController ollamaModelController = TextEditingController(
      text: _aiTutor.ollamaModel,
    );

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Configuração da IA'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // AI Mode
                const Text('Modo de IA', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                SegmentedButton<AiMode>(
                  segments: const [
                    ButtonSegment(value: AiMode.auto, label: Text('Auto'), icon: Icon(Icons.sync)),
                    ButtonSegment(value: AiMode.gemini, label: Text('Gemini'), icon: Icon(Icons.cloud)),
                    ButtonSegment(value: AiMode.ollama, label: Text('Ollama (Offline)'), icon: Icon(Icons.computer)),
                  ],
                  selected: {_aiMode},
                  onSelectionChanged: (sel) async {
                    await _aiTutor.setMode(sel.first);
                    setDialogState(() => _aiMode = sel.first);
                    setState(() {});
                  },
                ),
                const SizedBox(height: 16),

                // Gemini API Key
                const Text('Chave API Gemini (Google AI Studio)', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: geminiKeyController,
                  decoration: const InputDecoration(
                    hintText: 'Cole sua chave aqui',
                    border: OutlineInputBorder(),
                  ),
                  obscureText: true,
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () async {
                    await _aiTutor.setGeminiApiKey(geminiKeyController.text.trim());
                    setDialogState(() {});
                    setState(() {});
                  },
                  child: const Text('Salvar chave Gemini'),
                ),
                const SizedBox(height: 16),

                // Ollama Config
                const Text('Configuração Ollama (Local)', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: ollamaUrlController,
                  decoration: const InputDecoration(
                    labelText: 'URL Base',
                    hintText: 'http://localhost:11434',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: ollamaModelController,
                  decoration: const InputDecoration(
                    labelText: 'Modelo',
                    hintText: 'llama3.2:3b',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () async {
                    await _aiTutor.setOllamaConfig(
                      baseUrl: ollamaUrlController.text.trim(),
                      model: ollamaModelController.text.trim(),
                    );
                    setDialogState(() {});
                    setState(() {});
                  },
                  child: const Text('Salvar config Ollama'),
                ),
                const SizedBox(height: 16),

                // Status
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _aiTutor.isUsingOllama
                        ? Colors.orange.withValues(alpha: 0.1)
                        : Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _aiTutor.isUsingOllama ? Icons.computer : Icons.cloud,
                        color: _aiTutor.isUsingOllama ? Colors.orange : Colors.green,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _aiTutor.isUsingOllama
                              ? 'Usando Ollama (offline/local)'
                              : 'Usando Gemini (online)',
                          style: TextStyle(
                            color: _aiTutor.isUsingOllama ? Colors.orange[800] : Colors.green[800],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fechar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isListening = _status == VoiceStatus.listening;
    final isSpeaking = _status == VoiceStatus.speaking;
    final avatarSize = MediaQuery.sizeOf(context).width < 400 ? 140.0 : 180.0;
    final isUsingOllama = _aiTutor.isUsingOllama;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Conversa com IA'),
        actions: [
          IconButton(
            icon: Icon(isUsingOllama ? Icons.computer : Icons.cloud),
            tooltip: isUsingOllama ? 'Modo Offline (Ollama)' : 'Modo Online (Gemini)',
            onPressed: _showAiConfigDialog,
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Configurações de IA',
            onPressed: _showAiConfigDialog,
          ),
        ],
      ),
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
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          Icons.smart_toy,
                          size: avatarSize * 0.5,
                          color: isListening
                              ? AppTheme.secondary
                              : isSpeaking
                                  ? AppTheme.success
                                  : AppTheme.primary,
                        ),
                        if (isUsingOllama)
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.orange,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.wifi_off, size: 16, color: Colors.white),
                            ),
                          ),
                      ],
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
                          'Avatar falará em $name. Toque em Falar para responder.');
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