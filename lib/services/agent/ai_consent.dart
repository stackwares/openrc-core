import 'package:easy_localization/easy_localization.dart';
import 'package:openrc/features/onboarding/onboarding_steps.dart';
import 'package:openrc/models/agent_preset.dart';
import 'package:openrc/services/agent/agent_settings_store.dart';
import 'package:openrc/services/onboarding_prefs_store.dart';

/// Who receives Ask and AI product-naming data with these settings: a known
/// provider's id (`openrouter`), or `custom:<host>` for a server the user
/// entered. Null when no provider is connected, so nothing can be sent.
String? aiRecipientId(AgentSettings? settings) {
  if (settings == null || !settings.hasKey) return null;
  final url = settings.effectiveBaseUrl;
  final preset = presetMatchingBaseUrl(url);
  if (preset != null) return preset.id.name;
  final host = Uri.tryParse(url)?.host ?? '';
  return host.isEmpty ? 'custom' : 'custom:$host';
}

/// The recipient as people read it: "OpenRouter", or the custom host.
String? aiRecipientLabel(AgentSettings? settings) {
  if (settings == null || !settings.hasKey) return null;
  final url = settings.effectiveBaseUrl;
  final preset = presetMatchingBaseUrl(url);
  if (preset != null) return preset.nameKey.tr();
  final host = Uri.tryParse(url)?.host ?? '';
  return host.isEmpty ? 'settings.agent.providers.custom'.tr() : host;
}

/// Whether the person's AI consent covers sending data with [settings].
///
/// Apple only (App Review guideline 5.1.2(i)): consent names the provider
/// that receives the data, so it is given again whenever the connected
/// provider or server changes. With no provider connected nothing can be
/// sent, and consent given in onboarding is enough to set one up. Other
/// platforms have no consent step.
bool aiConsentCovers(OnboardingPrefs prefs, AgentSettings? settings) {
  if (!isAppleAiConsentPlatform) return true;
  if (!prefs.aiConsentGranted) return false;
  final recipient = aiRecipientId(settings);
  return recipient == null || prefs.aiConsentRecipient == recipient;
}
