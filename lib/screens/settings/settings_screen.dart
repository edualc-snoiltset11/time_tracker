// lib/screens/settings/settings_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:time_tracker/database/database.dart';
import 'package:time_tracker/screens/auth/setup_screen.dart';
import 'package:time_tracker/services/auth_service.dart';
import 'package:drift/drift.dart' as drift;

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  File? _logo;
  bool _showLetterhead = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final db = Provider.of<AppDatabase>(context, listen: false);
    final settings = await (db.select(db.companySettings)..where((s) => s.id.equals(1))).getSingleOrNull();
    if (settings != null) {
      _nameController.text = settings.companyName;
      _addressController.text = settings.companyAddress;
      // FIX: Corrected typo from logoPath to logoPath and handled null
      if (settings.logoPath != null) {
        _logo = File(settings.logoPath!);
      }
      _showLetterhead = settings.showLetterhead;
      setState(() {});
    }
  }

  Future<void> _pickLogo() async {
    final pickedFile = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _logo = File(pickedFile.path);
      });
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    final db = Provider.of<AppDatabase>(context, listen: false);
    final companion = CompanySettingsCompanion(
      id: const drift.Value(1),
      companyName: drift.Value(_nameController.text),
      companyAddress: drift.Value(_addressController.text),
      // FIX: Corrected typo from logoPath to logoPath
      logoPath: _logo != null ? drift.Value(_logo!.path) : const drift.Value.absent(),
      showLetterhead: drift.Value(_showLetterhead),
    );

    await db.into(db.companySettings).insertOnConflictUpdate(companion);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings saved successfully.')));
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _enableLock() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const SetupScreen(popOnComplete: true),
      ),
    );
  }

  Future<void> _disableLock() async {
    final pin = await _promptForText(
      title: 'Disable App Lock',
      label: 'Current PIN',
      obscure: true,
    );
    if (pin == null || !mounted) return;
    final ok = await context.read<AuthService>().disableLock(pin);
    _showSnack(ok ? 'App lock disabled.' : 'Incorrect PIN.');
  }

  Future<void> _changePin() async {
    final result = await _promptForPinChange();
    if (result == null || !mounted) return;
    final ok = await context
        .read<AuthService>()
        .changePin(currentPin: result.$1, newPin: result.$2);
    _showSnack(ok ? 'PIN updated.' : 'Incorrect current PIN.');
  }

  Future<void> _updateRecovery() async {
    final result = await _promptForRecovery();
    if (result == null || !mounted) return;
    await context
        .read<AuthService>()
        .updateRecovery(question: result.$1, answer: result.$2);
    _showSnack('Recovery question updated.');
  }

  Future<String?> _promptForText({
    required String title,
    required String label,
    bool obscure = false,
  }) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          obscureText: obscure,
          autofocus: true,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Confirm')),
        ],
      ),
    );
  }

  Future<(String, String)?> _promptForPinChange() {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    return showDialog<(String, String)>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current PIN'),
            ),
            TextField(
              controller: newController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New PIN'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(context, (currentController.text, newController.text)),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Future<(String, String)?> _promptForRecovery() {
    final questionController = TextEditingController();
    final answerController = TextEditingController();
    return showDialog<(String, String)>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update Recovery Question'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: questionController,
              decoration: const InputDecoration(labelText: 'Question'),
            ),
            TextField(
              controller: answerController,
              decoration: const InputDecoration(labelText: 'Answer'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (questionController.text.trim().isEmpty ||
                  answerController.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(
                  context, (questionController.text.trim(), answerController.text));
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    return Scaffold(
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Company Name'),
              validator: (value) => value!.isEmpty ? 'Please enter your company name' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _addressController,
              decoration: const InputDecoration(labelText: 'Company Address'),
              maxLines: 3,
              validator: (value) => value!.isEmpty ? 'Please enter your company address' : null,
            ),
            const SizedBox(height: 24),
            ListTile(
              title: const Text('Company Logo'),
              subtitle: _logo == null ? const Text('No logo selected') : Text(_logo!.path.split('/').last),
              trailing: const Icon(Icons.image),
              onTap: _pickLogo,
            ),
            if (_logo != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Image.file(_logo!, height: 100),
              ),
            SwitchListTile(
              title: const Text('Show Letterhead on Invoices'),
              subtitle: const Text('Includes your logo and company details at the top.'),
              value: _showLetterhead,
              onChanged: (bool value) {
                setState(() {
                  _showLetterhead = value;
                });
              },
            ),
            const Divider(height: 32),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Security',
                  style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            SwitchListTile(
              title: const Text('App Lock'),
              subtitle: const Text('Require a PIN each time the app starts.'),
              value: auth.isPinConfigured,
              onChanged: (value) =>
                  value ? _enableLock() : _disableLock(),
            ),
            if (auth.isPinConfigured) ...[
              ListTile(
                title: const Text('Change PIN'),
                trailing: const Icon(Icons.password),
                onTap: _changePin,
              ),
              ListTile(
                title: const Text('Update Recovery Question'),
                trailing: const Icon(Icons.help_outline),
                onTap: _updateRecovery,
              ),
            ],
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _saveSettings,
              child: const Text('Save Settings'),
            ),
          ],
        ),
      ),
    );
  }
}