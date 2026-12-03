import 'song.dart';

class UserProfile {
  final int userId;
  final String nickname;
  final String avatarUrl;
  final int vipType; // 0: normal, 11: VIP, etc.
  final bool isVip;
  final String? cookies;

  UserProfile({
    required this.userId,
    required this.nickname,
    required this.avatarUrl,
    required this.vipType,
    required this.isVip,
    this.cookies,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final account = json['account'] as Map<String, dynamic>? ?? {};
    final profile = json['profile'] as Map<String, dynamic>? ?? {};
    final rawVipType = (account['vipType'] as int?) ?? (profile['vipType'] as int?) ?? 0;

    // Check vipRights and nested associators
    final vipRights = profile['vipRights'] as Map<String, dynamic>? ??
        account['vipRights'] as Map<String, dynamic>? ??
        {};
    final associator = vipRights['associator'] as Map<String, dynamic>?;
    final musicPackage = vipRights['musicPackage'] as Map<String, dynamic>?;
    final redplus = vipRights['redplus'] as Map<String, dynamic>?;

    final isAssociatorVip = associator != null &&
        (associator['rights'] == true || (associator['vipCode'] as int? ?? 0) > 0);
    final isMusicPackageVip = musicPackage != null &&
        (musicPackage['rights'] == true || (musicPackage['vipCode'] as int? ?? 0) > 0);
    final isRedplusVip = redplus != null &&
        (redplus['rights'] == true || (redplus['vipCode'] as int? ?? 0) > 0);
    final redVipAnnual = vipRights['redVipAnnualCount'] as int? ?? 0;
    final redVipLevel = vipRights['redVipLevel'] as int? ?? 0;

    final userPoint = profile['userPoint'] as Map<String, dynamic>? ?? {};
    final userVipState = userPoint['userVipState'] as int? ?? 0;

    final explicitVip = json['isVip'] == true;

    final bool isVip = explicitVip ||
        rawVipType > 0 ||
        isAssociatorVip ||
        isMusicPackageVip ||
        isRedplusVip ||
        redVipAnnual > 0 ||
        redVipLevel > 0 ||
        userVipState > 0;

    final effectiveVipType = isVip ? (rawVipType > 0 ? rawVipType : 11) : 0;
    final rawAvatar = profile['avatarUrl']?.toString() ?? json['avatarUrl']?.toString() ?? '';

    return UserProfile(
      userId: account['id'] as int? ?? profile['userId'] as int? ?? json['userId'] as int? ?? 0,
      nickname: profile['nickname']?.toString() ?? json['nickname']?.toString() ?? 'Netease User',
      avatarUrl: Song.ensureHttps(rawAvatar),
      vipType: effectiveVipType,
      isVip: isVip,
      cookies: json['cookies']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'nickname': nickname,
        'avatarUrl': avatarUrl,
        'vipType': vipType,
        'isVip': isVip,
        'cookies': cookies,
      };

  UserProfile copyWith({
    int? userId,
    String? nickname,
    String? avatarUrl,
    int? vipType,
    bool? isVip,
    String? cookies,
  }) {
    return UserProfile(
      userId: userId ?? this.userId,
      nickname: nickname ?? this.nickname,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      vipType: vipType ?? this.vipType,
      isVip: isVip ?? this.isVip,
      cookies: cookies ?? this.cookies,
    );
  }
}
