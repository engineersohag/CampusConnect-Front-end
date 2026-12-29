import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/l10n.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';

/// Connect, Request sent, Accept or Message, depending on how I know this person.
class ConnectButton extends StatefulWidget {
  const ConnectButton(this.user, {super.key, this.big = false, this.short = false});
  final User user;
  final bool big, short;
  @override
  State<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends State<ConnectButton> {
  late String _state = widget.user.connection;
  bool _busy = false;

  @override
  void didUpdateWidget(ConnectButton old) {
    super.didUpdateWidget(old);
    if (old.user != widget.user) _state = widget.user.connection;
  }

  Future<void> _do(String action) async {
    if (_busy) return;
    final before = _state, bus = context.bus;
    setState(() { _busy = true; _state = switch (action) { 'request' => 'sent', 'accept' => 'connected', _ => 'none' }; });
    final ok = await context.attempt(() async {
      final s = await context.repos.people.connect(widget.user.id, action);
      if (mounted) setState(() => _state = s);
    });
    if (mounted) setState(() { _busy = false; if (!ok) _state = before; });
    if (ok && action != 'request' && action != 'cancel') bus.bump('network');
  }

  @override
  Widget build(BuildContext context) {
    final (label, kind, go) = switch (_state) {
      'sent' => (widget.short ? 'Sent' : 'Request sent', Btn.plain, () => _do('cancel')),
      'received' => ('Accept', Btn.primary, () => _do('accept')),
      'connected' => ('Connected', Btn.plain, () async {
          if (await confirm(context, title: 'Remove this connection?'.tr, body: 'You can connect with {0} again later.'.trf([widget.user.name]), yes: 'Remove connection'.tr)) await _do('remove');
        }),
      'self' => ('See your profile', Btn.outline, () => context.push('/me')),
      _ => ('Connect', widget.big ? Btn.primary : Btn.outline, () => _do('request')),
    };
    return widget.big ? SButton(label.tr, go, kind: kind, h: 46, wide: true) : SButton.small(label.tr, go, kind: kind);
  }
}

/// Opens the private chat with [user], making it the first time.
Future<void> openChatWith(BuildContext context, User user) async {
  final router = GoRouter.of(context);
  await context.attempt(() async {
    final c = await context.repos.chats.open([user.id]);
    router.push('/chat/${c.id}');
  });
}
