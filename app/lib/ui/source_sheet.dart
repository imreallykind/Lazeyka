import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_log.dart';
import '../core/subscription.dart';
import '../core/vpn.dart';
import '../l10n/l10n.dart';

/// Opens the "add subscription" sheet; [onSubmit] throws to keep the sheet open with an error.
Future<void> showSourceSheet(
  BuildContext context,
  Future<void> Function(String source) onSubmit,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _SourceSheet(onSubmit: onSubmit),
);

class _SourceSheet extends StatefulWidget {
  const _SourceSheet({required this.onSubmit});

  final Future<void> Function(String source) onSubmit;

  @override
  State<_SourceSheet> createState() => _SourceSheetState();
}

class _SourceSheetState extends State<_SourceSheet> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty) _controller.text = text;
  }

  Future<void> _scan() async {
    String? text;
    try {
      text = (await Vpn.scanQr())?.trim();
    } catch (e) {
      AppLog.add('qr scan failed: $e');
      if (mounted) setState(() => _error = context.t.scanQrFailed);
      return;
    }
    if (text == null || text.isEmpty) return;
    _controller.text = text;
    await _submit();
  }

  Future<void> _submit() async {
    final source = _controller.text.trim();
    if (source.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(source);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _error = context.t.addFailed(describeError(e)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t.addSubscription,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            decoration: InputDecoration(
              hintText: context.t.sourceHint,
              border: const OutlineInputBorder(),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (Vpn.isAndroid && !Vpn.isTv)
                    IconButton(
                      tooltip: context.t.scanQr,
                      onPressed: _busy ? null : _scan,
                      icon: const Icon(Icons.qr_code_scanner),
                    ),
                  IconButton(
                    tooltip: context.t.paste,
                    onPressed: _paste,
                    icon: const Icon(Icons.content_paste),
                  ),
                ],
              ),
            ),
            minLines: 1,
            maxLines: 3,
            autofocus: true,
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: TextStyle(color: scheme.error)),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? context.t.loading : context.t.add),
          ),
        ],
      ),
    );
  }
}
