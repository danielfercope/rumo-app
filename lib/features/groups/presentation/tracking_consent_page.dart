import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/privacy_policy_page.dart';
import '../../auth/providers/profile_provider.dart';
import '../models/group_model.dart';
import '../models/tracking_consent.dart';
import '../providers/group_provider.dart';

/// Explica o rastreamento de uma organização e registra a decisão do membro:
/// autorizar, não autorizar ou retirar uma autorização anterior.
class TrackingConsentPage extends ConsumerStatefulWidget {
  const TrackingConsentPage({super.key, required this.group});

  final Group group;

  @override
  ConsumerState<TrackingConsentPage> createState() =>
      _TrackingConsentPageState();
}

class _TrackingConsentPageState extends ConsumerState<TrackingConsentPage> {
  bool _saving = false;
  String? _error;

  Future<void> _decide(bool accepted) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(groupServiceProvider)
          .setTrackingConsent(widget.group.id, accepted);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Não foi possível registrar sua escolha. Tente de novo. ($e)';
      });
      return;
    }
    if (accepted) {
      // antes de recarregar o aceite, pra primeira posição já sair com permissão
      try {
        await ref.read(locationPermissionRequestProvider)();
      } catch (_) {}
    }
    if (!mounted) return;
    ref.invalidate(myTrackingConsentsProvider);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(profileProvider).valueOrNull?.id ?? '';
    final consent =
        ref.watch(myTrackingConsentsProvider).valueOrNull?[widget.group.id];
    final accepted = TrackingConsent.statusFor(consent, userId) ==
        TrackingConsentStatus.accepted;

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        automaticallyImplyLeading: false,
        middle: const Text('Rastreamento'),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(accepted ? 'Fechar' : 'Depois'),
        ),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(CupertinoIcons.location_circle_fill,
                size: 56, color: CupertinoColors.systemGreen),
            const SizedBox(height: 16),
            Text(
              accepted
                  ? 'Você autoriza o rastreamento em ${widget.group.name}'
                  : '${widget.group.name} ativou o rastreamento de localização',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            const _Point(
              CupertinoIcons.clock,
              'O app grava sua posição a cada 5 minutos, só enquanto está '
              'aberto. Nada é coletado em segundo plano.',
            ),
            const _Point(
              CupertinoIcons.person_2,
              'Os administradores desta organização veem sua posição atual, seu '
              'nome, e-mail, foto e o trajeto feito a partir da autorização.',
            ),
            const _Point(
              CupertinoIcons.hand_raised,
              'A escolha é sua. Sem autorizar, você usa o app normalmente e '
              'pode mudar de ideia quando quiser, na aba Organização.',
            ),
            CupertinoButton(
              onPressed: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                    builder: (_) => const PrivacyPolicyPage()),
              ),
              child: const Text('Ler a Política de Privacidade'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!,
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(color: CupertinoColors.destructiveRed)),
              ),
            if (_saving)
              const CupertinoActivityIndicator()
            else if (accepted)
              CupertinoButton(
                color: CupertinoColors.destructiveRed,
                onPressed: () => _decide(false),
                child: const Text('Retirar autorização'),
              )
            else ...[
              CupertinoButton.filled(
                onPressed: () => _decide(true),
                child: const Text('Autorizar rastreamento'),
              ),
              const SizedBox(height: 8),
              CupertinoButton(
                onPressed: () => _decide(false),
                child: const Text('Não autorizar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: CupertinoColors.systemGrey),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(height: 1.35))),
          ],
        ),
      );
}
