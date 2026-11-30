import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../../auth/providers/profile_provider.dart';
import '../../map/services/tracking_service.dart';
import '../models/group_member_model.dart';
import '../providers/group_provider.dart';
import 'tracking_consent_page.dart';

/// Envolve o app logado e cuida do rastreamento de localização:
/// - pede a decisão do membro quando uma organização liga o rastreamento;
/// - coleta só enquanto há ao menos um aceite, e para ao sair da conta.
///
/// Usa `listenManual` com `fireImmediately`: quando este widget nasce a lista
/// de organizações já está carregada, e um `listen` comum nunca dispararia.
class TrackingGate extends ConsumerStatefulWidget {
  const TrackingGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<TrackingGate> createState() => _TrackingGateState();
}

class _TrackingGateState extends ConsumerState<TrackingGate> {
  // guardado aqui porque `ref` não pode ser usado no dispose
  late final TrackingService _tracking;

  /// Organizações já perguntadas nesta sessão: quem deixa pra depois não é
  /// interrompido de novo (decide pela aba Organização).
  final Set<String> _asked = {};
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    _tracking = ref.read(trackingServiceProvider);
    ref.listenManual(shouldTrackProvider, (_, __) => _sync(),
        fireImmediately: true);
    ref.listenManual(profileProvider, (_, __) => _sync());
    ref.listenManual(pendingTrackingConsentsProvider, (_, __) => _scheduleAsk(),
        fireImmediately: true);
  }

  void _sync() {
    final profile = ref.read(profileProvider).valueOrNull;
    if (profile != null && ref.read(shouldTrackProvider)) {
      _tracking.startForUser(profile, photoUrl: ref.read(userPhotoUrlProvider));
    } else {
      _tracking.stop();
    }
  }

  void _scheduleAsk() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _askNext());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _askNext() async {
    if (!mounted || _asking) return;
    MyGroup? next;
    for (final g in ref.read(pendingTrackingConsentsProvider)) {
      if (!_asked.contains(g.group.id)) {
        next = g;
        break;
      }
    }
    if (next == null) return;
    _asked.add(next.group.id);
    _asking = true;
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => TrackingConsentPage(group: next!.group),
      ),
    );
    _asking = false;
    if (mounted) _scheduleAsk();
  }

  @override
  void dispose() {
    _tracking.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
