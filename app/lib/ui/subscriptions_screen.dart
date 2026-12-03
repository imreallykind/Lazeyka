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

  Future<void> _add(BuildContext context) async {
    final added = await showSourceSheet(context, app.addSource);
    if (added && context.mounted) app.showNotice(context.t.subAdded);
  }

  Future<void> _refreshOne(BuildContext context, Subscription sub) async {
    final t = context.t;
    final err = await app.refreshOne(sub.id);
    if (!context.mounted) return;
    app.showNotice(err == null ? t.subUpdated : t.updateFailed(err));
  }

  Future<void> _rename(BuildContext context, Subscription sub) async {
    final controller = TextEditingController(
      text: sub.customTitle ?? sub.displayTitle,
    );
    final saved = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t.renameSubTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.t.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(context.t.save),
          ),
        ],
      ),
    );
    if (saved != null) await app.renameSubscription(sub.id, saved);
  }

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
    final t = context.t;
    String? code;
    try {
      code = (await Vpn.scanQr())?.trim();
    } catch (_) {
      return app.showNotice(t.scanQrFailed);
    }
    if (code == null || code.isEmpty) return;
    if (!isTvImportUrl(code)) return app.showNotice(t.notTvQr);
    String? error;
    try {
      error = await sendToTv(Uri.parse(code), sub.source);
    } catch (e) {
      error = describeError(e);
    }
    app.showNotice(error == null ? t.sentToTv : t.sendToTvFailed(error));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = context.t;
    return Scaffold(
      appBar: AppBar(title: Text(t.subscriptions)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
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
                            ?formatSubInfo(sub.info, t),
                            if (sub.updatedAt != null)
                              t.updatedAt(formatTime(sub.updatedAt!)),
                            if (!sub.isLink) t.everyHours(sub.intervalHours),
                          ].join(' · '),
                    style: sub.lastError != null || sub.info?.isDepleted == true
                        ? TextStyle(color: scheme.error)
                        : null,
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'refresh') _refreshOne(context, sub);
                      if (v == 'rename') _rename(context, sub);
                      if (v == 'delete') _confirmDelete(context, sub);
                      if (v == 'tv') _sendToTv(context, sub);
                    },
                    itemBuilder: (_) => [
                      if (!sub.isLink)
                        PopupMenuItem(value: 'refresh', child: Text(t.update)),
                      PopupMenuItem(value: 'rename', child: Text(t.rename)),
                      if (Vpn.isAndroid && !Vpn.isTv)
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
