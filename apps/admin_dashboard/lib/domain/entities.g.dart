// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'entities.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SessionUser _$SessionUserFromJson(Map<String, dynamic> json) => _SessionUser(
  id: json['id'] as String,
  fullName: json['full_name'] as String,
  email: json['email'] as String?,
  phone: json['phone'] as String?,
  roles: (json['roles'] as List<dynamic>?)?.map((e) => e as String).toList() ?? const <String>[],
  permissions: (json['permissions'] as List<dynamic>?)?.map((e) => e as String).toList() ?? const <String>[],
  twoFactorMethod: json['two_factor_method'] as String? ?? 'none',
  avatarFileId: json['avatar_file_id'] as String?,
  theme: json['theme'] as String? ?? 'light',
  language: json['language'] as String? ?? 'en',
  timezone: json['timezone'] as String? ?? 'Asia/Karachi',
  createdAt: json['created_at'] as String?,
);

Map<String, dynamic> _$SessionUserToJson(_SessionUser instance) => <String, dynamic>{
  'id': instance.id,
  'full_name': instance.fullName,
  'email': instance.email,
  'phone': instance.phone,
  'roles': instance.roles,
  'permissions': instance.permissions,
  'two_factor_method': instance.twoFactorMethod,
  'avatar_file_id': instance.avatarFileId,
  'theme': instance.theme,
  'language': instance.language,
  'timezone': instance.timezone,
  'created_at': instance.createdAt,
};
