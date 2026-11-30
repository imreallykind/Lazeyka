import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/models.dart';
import '../core/subscription.dart' show describeError;
import '../core/tv_import.dart';
import '../core/vpn.dart';
import '../l10n/l10n.dart';
import 'format.dart';
import 'source_sheet.dart';

class SubscriptionsScreen extends StatelessWidget {
  const SubscriptionsScreen({super.key, required this.app});

  final AppState app;

  Future<void> _confirmDelete(BuildContext context, Subscription sub) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t.deleteSubTitle),
        content: Text(context.t.deleteSubBody(sub.displayTitle)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.t.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t.delete),
          ),
        ],
      ),
    );
    if (ok == true) await app.removeSubscription(sub.id);
  }

  /// TV-TZ TV-4: scan the QR on the TV and send this subscription there.
  Future<void> _sendToTv(BuildContext context, Subscription sub) async {
    final messenger = ScaffoldMessenger.of(context);
    final t = context.t;
    void show(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));
    String? code;
    try {
      code = (await Vpn.scanQr())?.trim();
    } catch (_) {
      return show(t.scanQrFailed);
    }
    if (code == null || code.isEmpty) return;
    if (!isTvImportUrl(code)) return show(t.notTvQr);
    String? error;
    try {
      error = await sendToTv(Uri.parse(code), sub.source);
    } catch (e) {
      error = describeError(e);
    }
    show(error == null ? t.sentToTv : t.sendToTvFailed(error));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.subscriptions)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showSourceSheet(context, app.addSource),
        icon: const Icon(Icons.add),
        label: Text(t.add),
      ),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          if (app.subs.isEmpty) {
            return Center(child: Text(t.noSubs));
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              for (final sub in app.subs)
                ListTile(
                  title: Text(sub.displayTitle),
                  subtitle: Text(
                    sub.lastError != null
                        ? t.updateFailed(sub.lastError!)
                        : [
                            t.serversCount(
                              Server.group(sub, ru: app.ru).length,
                            ),
                            if (sub.updatedAt != null)
                              t.updatedAt(formatTime(sub.updatedAt!)),
                            if (!sub.isLink) t.everyHours(sub.intervalHours),
                          ].join(' · '),
                    style: sub.lastError != null
                        ? TextStyle(color: scheme.error)
                        : null,
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'refresh') app.refreshAll();
                      if (v == 'delete') _confirmDelete(context, sub);
                      if (v == 'tv') _sendToTv(context, sub);
                    },
                    itemBuilder: (_) => [
                      if (!sub.isLink)
                        PopupMenuItem(value: 'refresh', child: Text(t.update)),
                      if (Vpn.isAndroid)
                        PopupMenuItem(value: 'tv', child: Text(t.sendToTv)),
                      PopupMenuItem(value: 'delete', child: Text(t.delete)),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
