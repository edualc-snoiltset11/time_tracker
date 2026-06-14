// lib/screens/settings/settings_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:time_tracker/database/database.dart';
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

  Future<void> _changePassword() async {
    final oldController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    final dialogFormKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Change Password'),
        content: Form(
          key: dialogFormKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: oldController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Current Password'),
                validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
              ),
              TextFormField(
                controller: newController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New Password'),
                validator: (v) =>
                    (v == null || v.length < 4) ? 'At least 4 characters' : null,
              ),
              TextFormField(
                controller: confirmController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirm New Password'),
                validator: (v) =>
                    v != newController.text ? 'Passwords do not match' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (dialogFormKey.currentState!.validate()) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Change'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final auth = context.read<AuthService>();
    final success = await auth.changePassword(
      oldController.text,
      newController.text,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success
              ? 'Password changed successfully.'
              : 'Current password is incorrect.'),
        ),
      );
    }
  }

  Future<void> _removeLock() async {
    final passwordController = TextEditingController();
    final dialogFormKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove App Lock'),
        content: Form(
          key: dialogFormKey,
          child: TextFormField(
            controller: passwordController,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Current Password'),
            validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (dialogFormKey.currentState!.validate()) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final auth = context.read<AuthService>();
    final success = await auth.removePassword(passwordController.text);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success
              ? 'App lock removed. You will set a new password on next launch.'
              : 'Current password is incorrect.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
            const SizedBox(height: 24),
            const Divider(),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Security', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            ListTile(
              title: const Text('Change App Lock Password'),
              leading: const Icon(Icons.password),
              onTap: _changePassword,
            ),
            ListTile(
              title: const Text('Remove App Lock'),
              leading: const Icon(Icons.lock_open),
              onTap: _removeLock,
            ),
            ListTile(
              title: const Text('Lock Now'),
              leading: const Icon(Icons.lock_outline),
              onTap: () => context.read<AuthService>().lock(),
            ),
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