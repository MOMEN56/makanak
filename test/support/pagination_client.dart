import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'fake_auth_repo.dart';

class TestAuth extends Fake implements GoTrueClient {
  final events = StreamController<AuthState>.broadcast(sync: true);
  @override
  Session? currentSession = session();
  @override
  Stream<AuthState> get onAuthStateChange => events.stream;
  void switchTo(String? user) {
    currentSession = user == null ? null : session(user);
    events.add(
      AuthState(
        user == null ? AuthChangeEvent.signedOut : AuthChangeEvent.signedIn,
        currentSession,
      ),
    );
  }
}

// Exercise the installed PostgREST builder against an isolated local endpoint.
class PaginationClient extends Fake implements SupabaseClient {
  late final HttpServer _server;
  late final SupabaseClient _client;
  @override
  final TestAuth auth = TestAuth();
  final requests = <Uri>[];
  FutureOr<List<Map<String, dynamic>>> Function(Uri) respond = (_) => [];

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _client = SupabaseClient('http://127.0.0.1:${_server.port}', 'test');
    _server.listen((request) async {
      requests.add(request.uri);
      await request.drain<void>();
      final rows = await respond(request.uri);
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(rows));
      await request.response.close();
    });
  }

  @override
  SupabaseQueryBuilder from(String table) => _client.from(table);
  @override
  Future<void> dispose() async {
    await auth.events.close();
    await _client.dispose();
    await _server.close(force: true);
  }
}
