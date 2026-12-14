import 'package:flutter/material.dart';

/// Modal dialog for configuring the Gemini API key in encrypted secure storage.
class ApiKeyDialog extends StatefulWidget {
  const ApiKeyDialog({
    super.key,
    required this.hasExistingKey,
    required this.onSave,
    required this.onClear,
  });

  final bool hasExistingKey;
  final Future<void> Function(String apiKey) onSave;
  final Future<void> Function() onClear;

  @override
  State<ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<ApiKeyDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();
  bool _obscure = true;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    await widget.onSave(_controller.text.trim());
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _handleClear() async {
    setState(() => _saving = true);
    await widget.onClear();
    if (!mounted) return;
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(Icons.vpn_key_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          const Expanded(child: Text('Konfigurasi API Key AI')),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kunci disimpan terenkripsi menggunakan flutter_secure_storage (Keystore/Keychain), tidak pernah di kode sumber atau log.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('api-key-input'),
              controller: _controller,
              obscureText: _obscure,
              enabled: !_saving,
              decoration: InputDecoration(
                labelText: 'Gemini API Key',
                hintText: widget.hasExistingKey
                    ? 'Tersimpan terenkripsi (isi untuk ganti)'
                    : 'Masukkan kunci Gemini API...',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Tampilkan kunci' : 'Sembunyikan kunci',
                  icon: Icon(
                    _obscure ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().length < 8) {
                  return 'API key minimal 8 karakter';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        if (widget.hasExistingKey)
          TextButton(
            key: const Key('clear-api-key-button'),
            onPressed: _saving ? null : _handleClear,
            child: Text(
              'Hapus Kunci',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('save-api-key-button'),
          onPressed: _saving ? null : _handleSave,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
