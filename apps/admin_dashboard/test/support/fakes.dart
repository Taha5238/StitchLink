import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:admin_dashboard/domain/entities.dart';
import 'package:admin_dashboard/domain/repositories.dart';
import 'package:stitchlink_core/stitchlink_core.dart';

const superAdmin = SessionUser(
  id: 'a1',
  fullName: 'Test Admin',
  roles: ['Super Admin'],
  permissions: ['dashboard:read', 'orders:read', 'customers:read', 'settings:read', 'support:read'],
);

const viewer = SessionUser(id: 'a2', fullName: 'Order Viewer', permissions: ['orders:read']);

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.saved, this.twoFactor = false});

  SessionUser? saved;
  bool twoFactor;
  bool? loggedOutEverywhere;
  static const password = 'right-password';

  @override
  Future<LoginOutcome> login(String identifier, String password, {required bool remember}) async {
    if (password != FakeAuthRepository.password) {
      throw const ApiException('Incorrect email or password.', status: 401);
    }
    if (twoFactor) return const LoginOutcome.needsCode(challenge: 'c', method: 'totp');
    return const LoginOutcome.signedIn(superAdmin);
  }

  @override
  Future<SessionUser> completeTwoFactor(String challenge, String code, {required bool remember}) async {
    if (code != '123456') throw const ApiException('The code is incorrect.');
    return superAdmin;
  }

  @override
  Future<SessionUser> firebasePhoneLogin(
    String idToken, {
    String? adminEmail,
    String? adminPassword,
    bool remember = true,
  }) async => superAdmin;

  @override
  Future<void> verifyPhoneFirebase(String idToken) async {}

  @override
  Future<SessionUser?> restore() async => saved;

  @override
  Future<SessionUser> currentUser() async => saved ?? superAdmin;

  @override
  Future<void> logout({bool everywhere = false}) async => loggedOutEverywhere = everywhere;
}

class FakeAdminRepository implements AdminRepository {
  /// path -> rows for list endpoints.
  final pages = <String, List<Map<String, dynamic>>>{};

  /// path -> data for single reads.
  final reads = <String, Object?>{};
  final queries = <Query>[];
  final commands = <Command>[];
  ApiException? failure;

  @override
  Future<Object?> read(Query query) async {
    queries.add(query);
    if (failure case final error?) throw error;
    return reads[query.path] ?? pages[query.path] ?? <String, dynamic>{};
  }

  @override
  Future<PageResult> page(Query query) async {
    queries.add(query);
    if (failure case final error?) throw error;
    final rows = pages[query.path] ?? const [];
    return PageResult(items: rows, total: rows.length, pages: rows.isEmpty ? 0 : 1);
  }

  @override
  Future<Object?> execute(Command command) async {
    if (failure case final error?) throw error;
    commands.add(command);
    return null;
  }

  @override
  Future<Uint8List> download(Query query) async => Uint8List(0);

  @override
  Future<String> upload(String purpose, Uint8List bytes, String filename) async => 'file-1';
}

class FakeSocket implements RealtimeSocket {
  final server = StreamController<Object?>();
  final sent = <Map<String, dynamic>>[];
  bool closed = false;

  @override
  Stream<Object?> get messages => server.stream;

  @override
  void send(String data) => sent.add(jsonDecode(data) as Map<String, dynamic>);

  @override
  void close() => closed = true;

  void emit(String event) => server.add(jsonEncode({'event': event, 'data': null}));
}
