import 'package:dio/dio.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openrc/features/ask/ask_notifier.dart';
import 'package:openrc/features/ask/ask_screen.dart';
import 'package:openrc/models/agent_block.dart';
import 'package:openrc/models/agent_preset.dart';
import 'package:openrc/services/agent/agent_conversation_runner.dart';
import 'package:openrc/services/agent/agent_settings_store.dart';
import 'package:openrc/services/agent/ai_consent.dart';
import 'package:openrc/services/onboarding_prefs_store.dart';
import 'package:openrc/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

AgentSettings _settings({
  AgentProviderId provider = AgentProviderId.openrouter,
  String customBaseUrl = '',
  bool hasKey = true,
}) => AgentSettings(
  providerId: provider,
  model: '',
  customBaseUrl: customBaseUrl,
  customStyle: AgentApiStyle.openAi,
  useFasterModel: false,
  hasKey: hasKey,
);

class _Settings extends AgentSettingsNotifier {
  _Settings(this.value);

  final AgentSettings value;

  @override
  Future<AgentSettings> build() async => value;

  @override
  Future<Set<AgentProviderId>> providersWithKeys() async => {};
}

class _Runner extends AgentConversationRunner {
  _Runner(super.ref);

  final prompts = <String>[];

  @override
  Future<List<AgentBlock>> runTurn({
    required String userPrompt,
    required void Function(String status) onStatus,
    required CancelToken cancelToken,
    List<AgentHistoryTurn> history = const [],
  }) async {
    prompts.add(userPrompt);
    return const [
      AgentBlock(
        type: AgentPresentationType.markdown,
        payload: {'markdown': 'ok'},
      ),
    ];
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('recipient', () {
    test('a known provider is named, a custom server by its host', () {
      expect(aiRecipientId(_settings()), 'openrouter');
      expect(aiRecipientLabel(_settings()), 'OpenRouter');
      final custom = _settings(
        provider: AgentProviderId.custom,
        customBaseUrl: 'https://llm.example.com/v1',
      );
      expect(aiRecipientId(custom), 'custom:llm.example.com');
      expect(aiRecipientLabel(custom), 'llm.example.com');
      expect(aiRecipientId(_settings(hasKey: false)), isNull);
    });
  });

  group('aiConsentCovers on Apple', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);

    test('needs consent at all', () {
      expect(aiConsentCovers(const OnboardingPrefs(), null), isFalse);
    });

    test('onboarding consent covers setting up, not a provider', () {
      const prefs = OnboardingPrefs(aiConsentGranted: true);
      expect(aiConsentCovers(prefs, _settings(hasKey: false)), isTrue);
      expect(aiConsentCovers(prefs, _settings()), isFalse);
    });

    test('consent covers only the provider it named', () {
      const prefs = OnboardingPrefs(
        aiConsentGranted: true,
        aiConsentRecipient: 'openrouter',
      );
      expect(aiConsentCovers(prefs, _settings()), isTrue);
      expect(
        aiConsentCovers(prefs, _settings(provider: AgentProviderId.openai)),
        isFalse,
      );
    });

    test('other platforms have no consent step', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(aiConsentCovers(const OnboardingPrefs(), _settings()), isTrue);
    });
  });

  test(
    'the recipient is saved with consent and forgotten without it',
    () async {
      final notifier = OnboardingPrefsNotifier();
      await notifier.setAiConsentGranted(true, recipient: 'anthropic');
      final reloaded = OnboardingPrefsNotifier();
      await reloaded.load();
      expect(reloaded.state.aiConsentGranted, isTrue);
      expect(reloaded.state.aiConsentRecipient, 'anthropic');

      await reloaded.setAiConsentGranted(false, recipient: 'anthropic');
      await notifier.load();
      expect(notifier.state.aiConsentGranted, isFalse);
      expect(notifier.state.aiConsentRecipient, isNull);
    },
  );

  testWidgets('Ask names the provider and sends nothing until allowed', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    _Runner? runner;
    final container = ProviderContainer(
      overrides: [
        onboardingPrefsProvider.overrideWith(
          (ref) => OnboardingPrefsNotifier.loaded(
            const OnboardingPrefs(aiConsentGranted: true),
          ),
        ),
        agentSettingsProvider.overrideWith(() => _Settings(_settings())),
        agentConversationRunnerProvider.overrideWith(
          (ref) => runner = _Runner(ref),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark(FlexScheme.indigoM3),
          home: const Scaffold(body: AskScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Share data with OpenRouter?'), findsOneWidget);
    expect(find.textContaining('names and emails are never sent'), findsOne);

    // Any other path into Ask is refused too.
    await container.read(askNotifierProvider.notifier).submit('MRR?');
    expect(runner?.prompts ?? const <String>[], isEmpty);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(
      container.read(onboardingPrefsProvider).aiConsentRecipient,
      'openrouter',
    );
    expect(find.text('Share data with OpenRouter?'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
}
