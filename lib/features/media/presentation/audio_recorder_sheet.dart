import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

/// Result returned when an audio recording completes or is interrupted safely.
class RecordedAudioResult {
  const RecordedAudioResult({
    required this.filePath,
    required this.displayName,
  });

  final String filePath;
  final String displayName;
}

/// Bottom sheet voice note recorder with lifecycle interruption protection.
class AudioRecorderSheet extends StatefulWidget {
  const AudioRecorderSheet({super.key});

  @override
  State<AudioRecorderSheet> createState() => _AudioRecorderSheetState();
}

class _AudioRecorderSheetState extends State<AudioRecorderSheet>
    with WidgetsBindingObserver {
  final AudioRecorder _recorder = AudioRecorder();
  final TextEditingController _nameController = TextEditingController();
  static const Uuid _uuid = Uuid();

  bool _isRecording = false;
  bool _starting = true;
  String? _errorText;
  String? _tempPath;
  Duration _elapsed = Duration.zero;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startRecording();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _nameController.dispose();
    _recorder.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Stop and preserve partial recording if app goes to background or call interrupts.
    if (_isRecording &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.inactive)) {
      _stopAndPrompt(interrupted: true);
    }
  }

  Future<void> _startRecording() async {
    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) {
        if (mounted) {
          setState(() {
            _starting = false;
            _errorText =
                "L'accesso al microfono è stato negato. Consentilo nelle impostazioni di sistema per registrare l'audio.";
          });
        }
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final filePath = p.join(tempDir.path, 'voice_${_uuid.v4()}.m4a');
      await _recorder.start(const RecordConfig(), path: filePath);
      _tempPath = filePath;

      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _elapsed += const Duration(seconds: 1));
        if (_elapsed.inMinutes >= 15) {
          _stopAndPrompt();
        }
      });

      if (mounted) {
        setState(() {
          _starting = false;
          _isRecording = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _starting = false;
          _errorText = "Impossibile registrare l'audio. Riprova.";
        });
      }
    }
  }

  Future<void> _stopAndPrompt({bool interrupted = false}) async {
    if (!_isRecording) return;
    _timer?.cancel();
    String? outPath;
    try {
      outPath = await _recorder.stop();
    } catch (_) {
      outPath = _tempPath;
    }
    if (!mounted) return;
    setState(() => _isRecording = false);

    final finalPath = outPath ?? _tempPath;
    if (finalPath == null || !File(finalPath).existsSync()) {
      Navigator.pop(context);
      return;
    }

    final now = DateTime.now();
    final defaultName =
        'Nota vocale ${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}.m4a';
    _nameController.text = defaultName;

    if (interrupted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "La registrazione si è fermata quando l'app è uscita dallo schermo. Quanto registrato finora è stato conservato.",
          ),
        ),
      );
    }
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorText != null) ...[
              Text(
                _errorText!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Chiudi'),
                ),
              ),
            ] else if (_starting) ...[
              const Center(child: CircularProgressIndicator()),
            ] else if (_isRecording) ...[
              Row(
                children: [
                  const Icon(Icons.mic, color: Colors.red, size: 28),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Registrazione audio in corso',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                  ),
                  Text(
                    _formatDuration(_elapsed),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text('Massimo 15 minuti', style: TextStyle(fontSize: 12)),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _stopAndPrompt(),
                icon: const Icon(Icons.stop),
                label: const Text('Interrompi e allega'),
              ),
            ] else ...[
              const Text(
                'Dai un nome alla registrazione',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nome',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Annulla'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      if (_tempPath == null) {
                        Navigator.pop(context);
                        return;
                      }
                      Navigator.pop(
                        context,
                        RecordedAudioResult(
                          filePath: _tempPath!,
                          displayName: _nameController.text.trim().isEmpty
                              ? 'Nota vocale.m4a'
                              : _nameController.text.trim(),
                        ),
                      );
                    },
                    child: const Text('Salva'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
