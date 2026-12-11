import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openrc/models/rc_transaction.dart';
import 'package:openrc/services/rc_api_service.dart';
import 'package:openrc/services/sandbox_data_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records the query of every request and answers with an empty page.
class _RecordingAdapter implements HttpClientAdapter {
  final queries = <Map<String, dynamic>>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    queries.add(Map.of(options.queryParameters));
    return ResponseBody.fromString(
      jsonEncode({'transactions': <dynamic>[]}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _RecordingAdapter adapter;
  late RcApiService api;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    adapter = _RecordingAdapter();
    api = RcApiService(
      dio: Dio()..httpClientAdapter = adapter,
      internalDio: Dio()..httpClientAdapter = adapter,
    );
  });

  test('asks for live sales unless sandbox data is switched on', () async {
    await api.transactions(const RcTransactionsRequest());
    expect(adapter.queries.single['sandbox_mode'], isFalse);

    api.showSandbox = true;
    await api.transactions(const RcTransactionsRequest());
    expect(adapter.queries.last['sandbox_mode'], isTrue);
  });

  test('keeps the page parameters when sandbox data is on', () async {
    api.showSandbox = true;
    await api.transactions(const RcTransactionsRequest(limit: 7, startFrom: 3));
    expect(adapter.queries.single['limit'], 7);
    expect(adapter.queries.single['start_from'], 3);
  });

  test('the switch is saved and applied to the service', () async {
    final notifier = SandboxDataNotifier(api);
    expect(notifier.state, isFalse);
    expect(api.showSandbox, isFalse);

    await notifier.set(true);
    expect(notifier.state, isTrue);
    expect(api.showSandbox, isTrue);
    expect(
      (await SharedPreferences.getInstance()).getBool('show_sandbox_data'),
      isTrue,
    );

    // A new launch picks the saved choice back up.
    final second = RcApiService(
      dio: Dio()..httpClientAdapter = adapter,
      internalDio: Dio()..httpClientAdapter = adapter,
    );
    final restored = SandboxDataNotifier(second);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(restored.state, isTrue);
    expect(second.showSandbox, isTrue);

    await restored.set(false);
    expect(second.showSandbox, isFalse);
  });
}
