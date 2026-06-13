// lib/screens/auth/recovery_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:time_tracker/services/auth_service.dart';

enum _RecoveryMode { question, backupCode }

/// Lets the user regain access by answering their security question OR entering
/// their backup code, then setting a new PIN. App data is never wiped.
class RecoveryScreen extends StatefulWidget {
  const RecoveryScreen({super.key});

  @override
  State<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends State<RecoveryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _answerController = TextEditingController();
  final _codeController = TextEditingController();
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();

  _RecoveryMode _mode = _RecoveryMode.question;
  String _question = '';
  bool _checking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadQuestion();
  }

  Future<void> _loadQuestion() async {
    final q = await context.read<AuthService>().getRecoveryQuestion();
    if (mounted) setState(() => _question = q ?? '');
  }

  @override
  void dispose() {
    _answerController.dispose();
    _codeController.dispose();
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _checking = true;
      _error = null;
    });

    final auth = context.read<AuthService>();
    final ok = await auth.verifyRecoveryAndReset(
      answer: _mode == _RecoveryMode.question ? _answerController.text : null,
      backupCode:
          _mode == _RecoveryMode.backupCode ? _codeController.text : null,
      newPin: _pinController.text,
    );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(); // AuthGate now shows the unlocked app.
    } else {
      setState(() {
        _checking = false;
        _error = _mode == _RecoveryMode.question
            ? 'Incorrect answer.'
            : 'Invalid backup code.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset PIN')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<_RecoveryMode>(
              segments: const [
                ButtonSegment(
                    value: _RecoveryMode.question,
                    label: Text('Question'),
                    icon: Icon(Icons.help_outline)),
                ButtonSegment(
                    value: _RecoveryMode.backupCode,
                    label: Text('Backup code'),
                    icon: Icon(Icons.vpn_key)),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() {
                _mode = s.first;
                _error = null;
              }),
            ),
            const SizedBox(height: 24),
            if (_mode == _RecoveryMode.question) ...[
              Text(
                _question.isEmpty ? 'Security question' : _question,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _answerController,
                decoration: const InputDecoration(labelText: 'Your answer'),
                validator: (v) => (_mode == _RecoveryMode.question &&
                        (v == null || v.trim().isEmpty))
                    ? 'Enter your answer'
                    : null,
              ),
            ] else
              TextFormField(
                controller: _codeController,
                decoration: const InputDecoration(
                  labelText: 'Backup code',
                  hintText: 'XXXX-XXXX-XXXX',
                ),
                validator: (v) => (_mode == _RecoveryMode.backupCode &&
                        (v == null || v.trim().isEmpty))
                    ? 'Enter your backup code'
                    : null,
              ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _pinController,
              decoration: const InputDecoration(labelText: 'New PIN'),
              obscureText: true,
              keyboardType: TextInputType.number,
              validator: (v) =>
                  (v == null || v.length < 4) ? 'Use at least 4 digits' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirmController,
              decoration: const InputDecoration(labelText: 'Confirm new PIN'),
              obscureText: true,
              keyboardType: TextInputType.number,
              validator: (v) =>
                  v != _pinController.text ? 'PINs do not match' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _checking ? null : _submit,
              child: _checking
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Reset PIN & Unlock'),
            ),
          ],
        ),
      ),
    );
  }
}
