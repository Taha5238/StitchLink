import 'package:freezed_annotation/freezed_annotation.dart';

part 'entities.freezed.dart';
part 'entities.g.dart';

@freezed
abstract class CustomerUser with _$CustomerUser {
  const factory CustomerUser({
    required String id,
    @JsonKey(name: 'full_name') required String fullName,
    String? email,
    String? phone,
    @JsonKey(name: 'avatar_file_id') String? avatarFileId,
  }) = _CustomerUser;

  factory CustomerUser.fromJson(Map<String, dynamic> json) => _$CustomerUserFromJson(json);
}

/// A published legal or help page.
@freezed
abstract class ContentPage with _$ContentPage {
  const factory ContentPage({required String title, required String body}) = _ContentPage;

  factory ContentPage.fromJson(Map<String, dynamic> json) => _$ContentPageFromJson(json);
}
