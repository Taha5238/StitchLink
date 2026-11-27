import 'package:freezed_annotation/freezed_annotation.dart';

part 'entities.freezed.dart';
part 'entities.g.dart';

@freezed
abstract class SessionUser with _$SessionUser {
  const SessionUser._();

  const factory SessionUser({
    required String id,
    @JsonKey(name: 'full_name') required String fullName,
    String? email,
    String? phone,
    @Default(<String>[]) List<String> roles,
    @Default(<String>[]) List<String> permissions,
    @JsonKey(name: 'two_factor_method') @Default('none') String twoFactorMethod,
    @JsonKey(name: 'avatar_file_id') String? avatarFileId,
    @Default('light') String theme,
    @Default('en') String language,
    @Default('Asia/Karachi') String timezone,
    @JsonKey(name: 'created_at') String? createdAt,
  }) = _SessionUser;

  factory SessionUser.fromJson(Map<String, dynamic> json) => _$SessionUserFromJson(json);

  bool can(String permission) => permissions.contains(permission);

  String get roleName => roles.isEmpty ? 'Admin' : roles.first;
}

/// One page of any admin list. Rows are the API's read-only JSON objects.
@freezed
abstract class PageResult with _$PageResult {
  const factory PageResult({
    required List<Map<String, dynamic>> items,
    @Default(1) int page,
    @Default(20) int pageSize,
    @Default(0) int total,
    @Default(0) int pages,
  }) = _PageResult;
}

/// Identity of a read request, used to cache and refresh it.
@freezed
abstract class Query with _$Query {
  const factory Query(String path, [@Default(<String, dynamic>{}) Map<String, dynamic> params]) = _Query;
}

/// A state changing request, built only in the domain layer.
@freezed
abstract class Command with _$Command {
  const factory Command(String method, String path, {Object? body, Map<String, dynamic>? query}) = _Command;
}

@freezed
sealed class LoginOutcome with _$LoginOutcome {
  const factory LoginOutcome.signedIn(SessionUser user) = SignedInOutcome;
  const factory LoginOutcome.needsCode({required String challenge, required String method}) = NeedsCodeOutcome;
}
