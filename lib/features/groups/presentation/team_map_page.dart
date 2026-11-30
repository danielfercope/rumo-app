import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:latlong2/latlong.dart' as ll;

import '../../../core/format/br_format.dart';
import '../../map/providers/map_backend_provider.dart';
import '../../map/widgets/osm_map.dart';
import '../../map/widgets/user_avatar.dart';
import '../models/group_member_model.dart';
import '../providers/group_provider.dart';
import 'tracking_history_page.dart';

/// Mapa com a posição atual dos membros do grupo que estão compartilhando
/// localização, cada um com a foto da conta (ou as iniciais). Tocar num
/// membro abre o histórico de deslocamento dele. Só é navegável por um admin
/// de um grupo com `tracking_enabled = true` (ver group_management_view.dart).
class TeamMapPage extends ConsumerStatefulWidget {
  const TeamMapPage({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<TeamMapPage> createState() => _TeamMapPageState();
}

class _TeamMapPageState extends ConsumerState<TeamMapPage> {
  static const _defaultCenter = LatLng(-26.4843, -49.0717);
  static const _avatarSize = 44.0;

  // Ícones do Google Maps (que só aceita bitmap), por usuário. Enquanto o
  // avatar não fica pronto, o marcador usa o pino padrão.
  final Map<String, BitmapDescriptor> _icons = {};
  final Map<String, String> _iconKeys = {};

  void _openHistory(TrackingPoint p) {
    Navigator.of(context).push(CupertinoPageRoute<void>(
      builder: (_) => TrackingHistoryPage(
          groupId: widget.groupId, userId: p.userId, nome: p.nome),
    ));
  }

  String _lastSeen(TrackingPoint p) => p.ultimoVisto != null
      ? 'Visto ${formatSinceBr(p.ultimoVisto!)}'
      : 'Ver histórico';

  /// Gera (uma vez por foto/nome) o ícone do Google Maps de cada membro.
  Future<void> _prepareIcons(List<TrackingPoint> points) async {
    for (final p in points) {
      final url = p.fotoUrl ?? '';
      final key = '$url|${p.nome}';
      if (_iconKeys[p.userId] == key) continue;
      _iconKeys[p.userId] = key;
      Uint8List? photo;
      if (url.isNotEmpty) {
        photo = await ref.read(memberPhotoProvider(url).future);
      }
      try {
        final png = await renderUserAvatarPng(
            initials: userInitials(p.nome), photo: photo);
        if (!mounted) return;
        setState(() => _icons[p.userId] = BitmapDescriptor.bytes(png,
            width: _avatarSize, height: _avatarSize));
      } catch (_) {
        // fica com o pino padrão
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final trackingAsync = ref.watch(groupTrackingProvider(widget.groupId));
    final useGoogle = ref.watch(useGoogleMapsProvider);

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Mapa da Equipe'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () =>
              ref.invalidate(groupTrackingProvider(widget.groupId)),
          child: const Icon(CupertinoIcons.refresh),
        ),
      ),
      child: trackingAsync.when(
        data: (points) {
          final initialTarget = points.isNotEmpty
              ? LatLng(points.first.latitude, points.first.longitude)
              : _defaultCenter;
          return Column(
            children: [
              Expanded(child: _buildMap(points, initialTarget, useGoogle)),
              if (points.isNotEmpty)
                _MemberStrip(
                  points: points,
                  subtitle: _lastSeen,
                  onTap: _openHistory,
                )
              else
                const _NobodySharing(),
            ],
          );
        },
        loading: () => const Center(child: CupertinoActivityIndicator()),
        error: (e, _) => Center(child: Text('Erro ao carregar a equipe: $e')),
      ),
    );
  }

  // Tocar no marcador abre o histórico direto. Antes, no Google Maps, o toque
  // só abria o balão (InfoWindow) e era preciso tocar de novo dentro dele —
  // e o balão fechava sozinho quando o avatar terminava de carregar e o
  // marcador era recriado, então na prática "não acontecia nada".
  Widget _buildMap(
      List<TrackingPoint> points, LatLng initialTarget, bool useGoogle) {
    if (!useGoogle) {
      return OsmMap(
        center: ll.LatLng(initialTarget.latitude, initialTarget.longitude),
        zoom: 12.0,
        markers: [
          for (final p in points)
            OsmMarkerData(
              id: p.userId,
              position: ll.LatLng(p.latitude, p.longitude),
              title: p.nome,
              onTap: () => _openHistory(p),
              alignment: Alignment.center,
              size: _avatarSize,
              child: _MemberAvatar(point: p, size: _avatarSize),
            ),
        ],
      );
    }
    _prepareIcons(points);
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: initialTarget, zoom: 12.0),
      markers: points
          .map(
            (p) => Marker(
              markerId: MarkerId(p.userId),
              position: LatLng(p.latitude, p.longitude),
              icon: _icons[p.userId] ?? BitmapDescriptor.defaultMarker,
              anchor: _icons.containsKey(p.userId)
                  ? const Offset(0.5, 0.5)
                  : const Offset(0.5, 1.0),
              consumeTapEvents: true,
              onTap: () => _openHistory(p),
            ),
          )
          .toSet(),
    );
  }
}

/// Mapa vazio: explica que só aparece quem autorizou (021).
class _NobodySharing extends StatelessWidget {
  const _NobodySharing();

  @override
  Widget build(BuildContext context) => const SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Ninguém compartilhando a localização ainda. Só aparece quem '
            'autorizou o rastreamento e abriu o app.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: CupertinoColors.systemGrey),
          ),
        ),
      );
}

/// Faixa com os membros embaixo do mapa: tocar num deles abre o histórico.
/// Funciona mesmo quando dois avatares estão no mesmo ponto do mapa.
class _MemberStrip extends StatelessWidget {
  const _MemberStrip({
    required this.points,
    required this.subtitle,
    required this.onTap,
  });

  final List<TrackingPoint> points;
  final String Function(TrackingPoint) subtitle;
  final void Function(TrackingPoint) onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: CupertinoColors.systemBackground.resolveFrom(context),
        border: Border(
          top: BorderSide(
              color: CupertinoColors.separator.resolveFrom(context),
              width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 76,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: points.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final p = points[i];
              return GestureDetector(
                key: ValueKey('membro-${p.userId}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(p),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                  decoration: BoxDecoration(
                    color: CupertinoColors.secondarySystemBackground
                        .resolveFrom(context),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MemberAvatar(point: p, size: 40),
                      const SizedBox(width: 8),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.nome.isEmpty ? p.email : p.nome,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w600)),
                          Text(subtitle(p),
                              style: TextStyle(
                                  fontSize: 12,
                                  color: CupertinoColors.secondaryLabel
                                      .resolveFrom(context))),
                        ],
                      ),
                      const SizedBox(width: 4),
                      Icon(CupertinoIcons.chevron_right,
                          size: 14,
                          color: CupertinoColors.tertiaryLabel
                              .resolveFrom(context)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Avatar de um membro: a foto da conta, ou as iniciais enquanto carrega/sem foto.
class _MemberAvatar extends ConsumerWidget {
  const _MemberAvatar({required this.point, required this.size});

  final TrackingPoint point;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = point.fotoUrl ?? '';
    final photo =
        url.isEmpty ? null : ref.watch(memberPhotoProvider(url)).valueOrNull;
    return UserAvatar(
      initials: userInitials(point.nome),
      photo: photo,
      size: size,
      borderWidth: 3,
    );
  }
}
