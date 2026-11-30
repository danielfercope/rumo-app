import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rumo_app/core/services/api_client.dart';
import 'package:rumo_app/features/auth/providers/profile_provider.dart';
import 'package:rumo_app/features/groups/models/group_member_model.dart';
import 'package:rumo_app/features/groups/models/tracking_consent.dart';
import 'package:rumo_app/features/groups/providers/group_provider.dart';
import 'package:rumo_app/features/groups/services/group_service.dart';

import '../../../helpers/active_group.dart';

class MockGroupService extends Mock implements GroupService {}

TrackingConsent _consent(
  String groupId, {
  bool accepted = true,
  int version = kTrackingTermsVersion,
  String userId = 'u1',
}) =>
    TrackingConsent(
      groupId: groupId,
      userId: userId,
      accepted: accepted,
      version: version,
      recordedAt: DateTime(2026, 11, 29),
    );

UserProfile _profile() => const UserProfile(
      id: 'u1',
      email: 'u1@x.com',
      nome: 'Ana',
      departamento: 'Gestão',
      nivelAcesso: 'user',
    );

Map<String, dynamic> _myGroupJson({
  required String id,
  required String role,
  bool trackingEnabled = false,
}) =>
    {
      'role': role,
      'joined_at': '2026-10-25T12:00:00Z',
      'groups': {
        'id': id,
        'name': 'Grupo $id',
        'tracking_enabled': trackingEnabled,
        'created_by': 'u1',
        'created_at': '2026-10-25T12:00:00Z',
      },
    };

void main() {
  late MockGroupService groupService;

  setUp(() {
    groupService = MockGroupService();
  });

  ProviderContainer buildContainer() {
    final container = ProviderContainer(overrides: [
      groupServiceProvider.overrideWithValue(groupService),
      profileProvider.overrideWith((ref) async => _profile()),
      apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://x')),
    ]);
    addTearDown(container.dispose);
    return container;
  }

  Future<void> loadTracking(ProviderContainer container) async {
    // mantém os providers vivos entre a carga e a leitura
    container.listen(shouldTrackProvider, (_, __) {});
    await container.read(myGroupsProvider.future);
    await container.read(myTrackingConsentsProvider.future);
  }

  test('shouldTrackProvider é false quando não há nenhum grupo', () async {
    when(() => groupService.listMyGroups(any())).thenAnswer((_) async => []);
    final container = buildContainer();

    await container.read(myGroupsProvider.future);

    expect(container.read(shouldTrackProvider), isFalse);
  });

  test('shouldTrackProvider é true quando há aceite num grupo que rastreia',
      () async {
    when(() => groupService.listMyTrackingConsents('u1'))
        .thenAnswer((_) async => {'g2': _consent('g2')});
    when(() => groupService.listMyGroups(any())).thenAnswer(
      (_) async => [
        MyGroup.fromJson(_myGroupJson(id: 'g1', role: 'member')),
        MyGroup.fromJson(
            _myGroupJson(id: 'g2', role: 'admin', trackingEnabled: true)),
      ],
    );
    final container = buildContainer();

    await loadTracking(container);

    expect(container.read(shouldTrackProvider), isTrue);
    expect(container.read(pendingTrackingConsentsProvider), isEmpty);
  });

  for (final (nome, consents, pendente) in [
    ('sem decisão', <String, TrackingConsent>{}, true),
    ('com recusa', {'g1': _consent('g1', accepted: false)}, false),
    ('com aceite de um texto antigo', {'g1': _consent('g1', version: 0)}, true),
    ('com aceite de outro usuário', {'g1': _consent('g1', userId: 'u9')}, true),
    ('com aceite só de outra organização', {'g9': _consent('g9')}, true),
  ]) {
    test('não rastreia $nome', () async {
      when(() => groupService.listMyTrackingConsents('u1'))
          .thenAnswer((_) async => consents);
      when(() => groupService.listMyGroups(any())).thenAnswer((_) async => [
            MyGroup.fromJson(
                _myGroupJson(id: 'g1', role: 'member', trackingEnabled: true)),
          ]);
      final container = buildContainer();

      await loadTracking(container);

      expect(container.read(shouldTrackProvider), isFalse);
      expect(container.read(pendingTrackingConsentsProvider),
          hasLength(pendente ? 1 : 0));
    });
  }

  test('sem conseguir ler o aceite, não rastreia nem pergunta', () async {
    when(() => groupService.listMyTrackingConsents('u1'))
        .thenAnswer((_) async => throw Exception('rede'));
    when(() => groupService.listMyGroups(any())).thenAnswer((_) async => [
          MyGroup.fromJson(
              _myGroupJson(id: 'g1', role: 'member', trackingEnabled: true)),
        ]);
    final container = buildContainer();
    container.listen(myTrackingConsentsProvider, (_, __) {});

    await container.read(myGroupsProvider.future);
    await expectLater(
        container.read(myTrackingConsentsProvider.future), throwsException);

    expect(container.read(shouldTrackProvider), isFalse);
    expect(container.read(pendingTrackingConsentsProvider), isEmpty);
  });

  test('isActiveGroupAdminProvider reflete o papel no grupo ativo', () async {
    when(() => groupService.listMyGroups(any())).thenAnswer(
      (_) async => [MyGroup.fromJson(_myGroupJson(id: 'g1', role: 'admin'))],
    );
    final container = buildContainer();

    await container.read(myGroupsProvider.future);

    expect(container.read(isActiveGroupAdminProvider), isTrue);
  });

  test('activeGroupProvider cai pro primeiro grupo quando nenhum foi escolhido',
      () async {
    when(() => groupService.listMyGroups(any())).thenAnswer(
      (_) async => [
        MyGroup.fromJson(_myGroupJson(id: 'g1', role: 'member')),
        MyGroup.fromJson(_myGroupJson(id: 'g2', role: 'admin')),
      ],
    );
    final container = buildContainer();

    await container.read(myGroupsProvider.future);

    expect(container.read(activeGroupProvider)?.group.id, 'g1');
  });

  test(
      'activeGroupProvider respeita activeGroupIdProvider quando ele existe na lista',
      () async {
    when(() => groupService.listMyGroups(any())).thenAnswer(
      (_) async => [
        MyGroup.fromJson(_myGroupJson(id: 'g1', role: 'member')),
        MyGroup.fromJson(_myGroupJson(id: 'g2', role: 'admin')),
      ],
    );
    final container = buildContainer();
    await container.read(myGroupsProvider.future);

    container.read(activeGroupIdProvider.notifier).state = 'g2';

    expect(container.read(activeGroupProvider)?.group.id, 'g2');
  });

  group('canRegisterCompanyProvider: sem CRM conectado ninguém cadastra', () {
    bool pode({required bool crm, String role = 'admin'}) {
      final c = ProviderContainer(overrides: [
        activeGroupOverride(fakeMyGroup(role: role)),
        crmConnectedOverride(crm),
      ]);
      addTearDown(c.dispose);
      return c.read(canRegisterCompanyProvider);
    }

    test('admin de organização com CRM cadastra', () {
      expect(pode(crm: true), isTrue);
    });

    test('admin de organização SEM CRM não cadastra', () {
      expect(pode(crm: false), isFalse);
    });
  });

  test('activeGroupHasCrmProvider: sem organização ativa é false', () {
    final c = ProviderContainer(overrides: [noActiveGroupOverride()]);
    addTearDown(c.dispose);
    expect(c.read(activeGroupHasCrmProvider).valueOrNull, isFalse);
  });
}
