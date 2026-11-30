import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rumo_app/features/auth/privacy_policy_page.dart';
import 'package:rumo_app/features/auth/providers/auth_provider.dart';
import 'package:rumo_app/features/auth/providers/profile_provider.dart';
import 'package:rumo_app/features/groups/models/group_member_model.dart';
import 'package:rumo_app/features/groups/models/group_model.dart';
import 'package:rumo_app/features/groups/models/tracking_consent.dart';
import 'package:rumo_app/features/groups/presentation/group_management_view.dart';
import 'package:rumo_app/features/groups/presentation/tracking_consent_page.dart';
import 'package:rumo_app/features/groups/presentation/tracking_gate.dart';
import 'package:rumo_app/features/groups/providers/group_provider.dart';
import 'package:rumo_app/features/groups/services/group_service.dart';
import 'package:rumo_app/features/map/services/tracking_service.dart';

import '../../helpers/active_group.dart';

class MockGroupService extends Mock implements GroupService {}

class MockTrackingService extends Mock implements TrackingService {}

class FakeUserProfile extends Fake implements UserProfile {}

const _profile = UserProfile(
  id: 'u1',
  email: 'u@x.com',
  nome: 'Ana',
  departamento: 'Vendas',
  nivelAcesso: 'user',
);

MyGroup _group({bool tracking = true}) => MyGroup(
      group: Group(
        id: 'g1',
        name: 'Agro Sul',
        trackingEnabled: tracking,
        createdBy: 'u9',
        createdAt: DateTime(2026),
      ),
      role: 'member',
      joinedAt: DateTime(2026),
    );

TrackingConsent _consent(bool accepted) => TrackingConsent(
      groupId: 'g1',
      userId: 'u1',
      accepted: accepted,
      version: kTrackingTermsVersion,
      recordedAt: DateTime(2026, 11, 29),
    );

void main() {
  late MockGroupService service;
  late MockTrackingService tracking;
  late Map<String, TrackingConsent> stored;
  late List<String> events;

  setUpAll(() => registerFallbackValue(FakeUserProfile()));

  setUp(() {
    service = MockGroupService();
    tracking = MockTrackingService();
    stored = {};
    events = [];
    when(() => tracking.startForUser(any(), photoUrl: any(named: 'photoUrl')))
        .thenAnswer((_) => events.add('start'));
    when(() => tracking.stop()).thenAnswer((_) => events.add('stop'));
    when(() => service.listMyTrackingConsents('u1'))
        .thenAnswer((_) async => Map.of(stored));
    when(() => service.setTrackingConsent(any(), any())).thenAnswer((i) async {
      final accepted = i.positionalArguments[1] as bool;
      events.add('save $accepted');
      stored['g1'] = _consent(accepted);
    });
  });

  /// Como no app: a lista de organizações já está carregada quando as telas
  /// de dentro nascem (o `OrganizationGate` espera por ela).
  Future<void> pump(
    WidgetTester tester, {
    bool trackingEnabled = true,
    Widget child = const CupertinoPageScaffold(child: Text('app')),
  }) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [
      profileProvider.overrideWith((ref) async => _profile),
      myGroupsProvider
          .overrideWith((ref) async => [_group(tracking: trackingEnabled)]),
      groupMembersProvider('g1').overrideWith((ref) async => <GroupMember>[]),
      crmConnectedOverride(),
      groupServiceProvider.overrideWithValue(service),
      trackingServiceProvider.overrideWithValue(tracking),
      userPhotoUrlProvider.overrideWithValue(null),
      locationPermissionRequestProvider
          .overrideWithValue(() async => events.add('permission')),
    ]);
    addTearDown(container.dispose);
    container.listen(myGroupsProvider, (_, __) {});
    await container.read(myGroupsProvider.future);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: CupertinoApp(home: TrackingGate(child: child)),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('com aceite já registrado, começa a rastrear ao abrir o app',
      (tester) async {
    stored['g1'] = _consent(true);

    await pump(tester);

    expect(events, contains('start'));
    expect(find.byType(TrackingConsentPage), findsNothing);
  });

  testWidgets('sem decisão, pergunta antes e não coleta nada', (tester) async {
    await pump(tester);

    expect(find.byType(TrackingConsentPage), findsOneWidget);
    expect(find.text('Agro Sul ativou o rastreamento de localização'),
        findsOneWidget);
    expect(events, isNot(contains('start')));
  });

  testWidgets('autorizar registra, pede a permissão e começa a rastrear',
      (tester) async {
    await pump(tester);
    events.clear();

    await tester.tap(find.text('Autorizar rastreamento'));
    await tester.pumpAndSettle();

    expect(events, ['save true', 'permission', 'start']);
    expect(find.byType(TrackingConsentPage), findsNothing);
  });

  testWidgets('recusar registra e nunca inicia o rastreamento', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Não autorizar'));
    await tester.pumpAndSettle();

    expect(events, contains('save false'));
    expect(events, isNot(contains('start')));
    expect(events, isNot(contains('permission')));
    expect(find.byType(TrackingConsentPage), findsNothing);
  });

  testWidgets('deixar pra depois não coleta nem pergunta de novo',
      (tester) async {
    await pump(tester);

    await tester.tap(find.text('Depois'));
    await tester.pumpAndSettle();

    expect(find.byType(TrackingConsentPage), findsNothing);
    expect(events, isNot(contains('start')));
    verifyNever(() => service.setTrackingConsent(any(), any()));
  });

  testWidgets('falha ao registrar mantém a tela e não rastreia',
      (tester) async {
    when(() => service.setTrackingConsent(any(), any()))
        .thenAnswer((_) async => throw Exception('rede'));
    await pump(tester);

    await tester.tap(find.text('Autorizar rastreamento'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Não foi possível registrar'), findsOneWidget);
    expect(events, isNot(contains('start')));
  });

  testWidgets('a tela leva à Política de Privacidade', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Ler a Política de Privacidade'));
    await tester.pumpAndSettle();

    expect(find.byType(PrivacyPolicyPage), findsOneWidget);
  });

  testWidgets('organização sem rastreamento não pergunta nem coleta',
      (tester) async {
    await pump(tester, trackingEnabled: false);

    expect(find.byType(TrackingConsentPage), findsNothing);
    expect(events, isNot(contains('start')));
  });

  testWidgets('sair do app logado para o rastreamento', (tester) async {
    stored['g1'] = _consent(true);
    await pump(tester);
    events.clear();

    await tester.pumpWidget(const SizedBox());

    expect(events, ['stop']);
  });

  testWidgets('na aba Organização o membro vê e retira a autorização',
      (tester) async {
    stored['g1'] = _consent(true);
    await pump(tester,
        child: const CupertinoPageScaffold(child: GroupManagementView()));
    events.clear();

    await tester.tap(find.text('Rastreamento autorizado'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retirar autorização'));
    await tester.pumpAndSettle();

    expect(events, containsAllInOrder(['save false', 'stop']));
    expect(find.text('Não autorizado'), findsOneWidget);
  });

  testWidgets('quem deixou pra depois decide pela aba Organização',
      (tester) async {
    await pump(tester,
        child: const CupertinoPageScaffold(child: GroupManagementView()));
    await tester.tap(find.text('Depois'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Aguardando sua autorização'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Autorizar rastreamento'));
    await tester.pumpAndSettle();

    expect(find.text('Rastreamento autorizado'), findsOneWidget);
    expect(events, contains('start'));
  });

  testWidgets('sem rastreamento, o membro vê que não é rastreado',
      (tester) async {
    await pump(tester,
        trackingEnabled: false,
        child: const CupertinoPageScaffold(child: GroupManagementView()));

    expect(find.text('Não rastreada'), findsOneWidget);
  });

  testWidgets('falha ao ler a autorização oferece tentar de novo',
      (tester) async {
    var fail = true;
    when(() => service.listMyTrackingConsents('u1')).thenAnswer((_) async {
      if (fail) throw Exception('rede');
      return {'g1': _consent(false)};
    });
    await pump(tester,
        child: const CupertinoPageScaffold(child: GroupManagementView()));
    expect(events, isNot(contains('start')));

    fail = false;
    await tester.tap(find.text('Autorização não carregada'));
    await tester.pumpAndSettle();

    expect(find.text('Não autorizado'), findsOneWidget);
  });
}
