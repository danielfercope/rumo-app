/// Versão do texto que o membro aceita. Mudou o que é coletado ou quem vê?
/// Suba o número: o app volta a pedir o aceite antes de coletar.
const kTrackingTermsVersion = 1;

enum TrackingConsentStatus { pending, accepted, declined }

/// Última decisão do usuário sobre o rastreamento numa organização
/// (`tracking_consentimentos`, 021).
class TrackingConsent {
  const TrackingConsent({
    required this.groupId,
    required this.userId,
    required this.accepted,
    required this.version,
    required this.recordedAt,
  });

  final String groupId;
  final String userId;
  final bool accepted;
  final int version;
  final DateTime recordedAt;

  factory TrackingConsent.fromJson(Map<String, dynamic> json) =>
      TrackingConsent(
        groupId: json['group_id'] as String,
        userId: json['user_id'] as String,
        accepted: json['aceito'] as bool,
        version: json['versao_termo'] as int,
        recordedAt: DateTime.parse(json['registrado_em'] as String).toLocal(),
      );

  /// Situação de [userId] a partir de [consent]. Sem registro, de outro usuário
  /// ou de um texto antigo, falta decidir.
  static TrackingConsentStatus statusFor(
      TrackingConsent? consent, String userId) {
    if (consent == null ||
        consent.userId != userId ||
        consent.version < kTrackingTermsVersion) {
      return TrackingConsentStatus.pending;
    }
    return consent.accepted
        ? TrackingConsentStatus.accepted
        : TrackingConsentStatus.declined;
  }
}
