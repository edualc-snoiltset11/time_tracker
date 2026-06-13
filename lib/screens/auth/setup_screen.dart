// lib/screens/auth/setup_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:time_tracker/services/auth_service.dart';

/// First-run flow: create a PIN and a recovery question/answer. On success a
/// one-time backup code is shown; dismissing it lets the [AuthGate] advance to
/// the main app (now unlocked).
class SetupScreen extends StatefulWidget {
  /// When true the screen pops on completion instead of relying on the gate
  /// (used when re-enabling the lock from Settings).
  final bool popOnComplete;

  const SetupScreen({super.key, this.popOnComplete = false});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();
  final _questionController = TextEditingController();
  final _answerController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    _questionController.dispose();
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final auth = context.read<AuthService>();
    final backupCode = await auth.setup(
      pin: _pinController.text,
      question: _questionController.text.trim(),
      answer: _answerController.text,
    );

    if (!mounted) return;
    setState(() => _saving = false);
    await _showBackupCode(backupCode);
    if (!mounted) return;
    if (widget.popOnComplete) Navigator.of(context).pop();
  }

  Future<void> _showBackupCode(String code) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Save your backup code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Use this code to regain access if you forget your PIN and '
              'recovery answer. It is shown only once.',
            ),
            const SizedBox(height: 16),
            SelectableText(
              code,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                color: Colors.tealAccent,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copy'),
                onPressed: () => Clipboard.setData(ClipboardData(text: code)),
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("I've saved this code"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set Up App Lock')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Protect your data with a PIN. You will be asked for it each time '
              'the app starts.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _pinController,
              decoration: const InputDecoration(labelText: 'PIN'),
              obscureText: true,
              keyboardType: TextInputType.number,
              validator: (v) =>
                  (v == null || v.length < 4) ? 'Use at least 4 digits' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirmController,
              decoration: const InputDecoration(labelText: 'Confirm PIN'),
              obscureText: true,
              keyboardType: TextInputType.number,
              validator: (v) =>
                  v != _pinController.text ? 'PINs do not match' : null,
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _questionController,
              decoration: const InputDecoration(
                labelText: 'Recovery question',
                hintText: 'e.g. Name of your first pet',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a question' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _answerController,
              decoration: const InputDecoration(labelText: 'Recovery answer'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter an answer' : null,
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Enable App Lock'),
            ),
          ],
        ),
      ),
    );
  }
}
