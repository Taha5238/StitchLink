// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'entities.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CustomerUser _$CustomerUserFromJson(Map<String, dynamic> json) => _CustomerUser(
  id: json['id'] as String,
  fullName: json['full_name'] as String,
  email: json['email'] as String?,
  phone: json['phone'] as String?,
  avatarFileId: json['avatar_file_id'] as String?,
);

Map<String, dynamic> _$CustomerUserToJson(_CustomerUser instance) => <String, dynamic>{
  'id': instance.id,
  'full_name': instance.fullName,
  'email': instance.email,
  'phone': instance.phone,
  'avatar_file_id': instance.avatarFileId,
};

_ContentPage _$ContentPageFromJson(Map<String, dynamic> json) =>
    _ContentPage(title: json['title'] as String, body: json['body'] as String);

Map<String, dynamic> _$ContentPageToJson(_ContentPage instance) => <String, dynamic>{
  'title': instance.title,
  'body': instance.body,
};
