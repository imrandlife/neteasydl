import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';
import '../services/netease_service.dart';

class SettingsProvider extends ChangeNotifier {
  static const String _keyTargetFormat = 'target_format';
  static const String _keyDownloadCover = 'download_cover';
  static const String _keyDownloadInfoTxt = 'download_info_txt';
  static const String _keyPreferredQuality = 'preferred_quality';
  static const String _keyUserProfile = 'user_profile';
  static const String _keyCookies = 'cookies';
  static const String _keyThemeMode = 'theme_mode';
  static const String _keyThemeColor = 'theme_color';

  String _targetFormat = 'mp3';
  bool _downloadCover = true;
  bool _downloadInfoTxt = true;
  String _preferredQuality = 'lossless';
  UserProfile? _userProfile;
  String? _cookies;

  ThemeMode _themeMode = ThemeMode.system;
  Color _themeColor = const Color(0xFFD32F2F); // Default Netease Red

  String get targetFormat => _targetFormat;
  bool get downloadCover => _downloadCover;
  bool get downloadInfoTxt => _downloadInfoTxt;
  String get preferredQuality => _preferredQuality;
  UserProfile? get userProfile => _userProfile;
  String? get cookies => _cookies;
  bool get isLoggedIn => _userProfile != null && _cookies != null && _cookies!.isNotEmpty;

  ThemeMode get themeMode => _themeMode;
  Color get themeColor => _themeColor;

  SettingsProvider() {
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    _targetFormat = prefs.getString(_keyTargetFormat) ?? 'mp3';
    _downloadCover = prefs.getBool(_keyDownloadCover) ?? true;
    _downloadInfoTxt = prefs.getBool(_keyDownloadInfoTxt) ?? true;
    _preferredQuality = prefs.getString(_keyPreferredQuality) ?? 'lossless';
    _cookies = prefs.getString(_keyCookies);
    if (_cookies != null && _cookies!.isNotEmpty) {
      _cookies = NeteaseService.cleanCookies(_cookies!);
    }

    final profileStr = prefs.getString(_keyUserProfile);
    if (profileStr != null && profileStr.isNotEmpty) {
      try {
        _userProfile = UserProfile.fromJson(jsonDecode(profileStr) as Map<String, dynamic>);
      } catch (_) {}
    }

    // Refresh profile in background if logged in to ensure latest VIP status
    if (_cookies != null && _cookies!.isNotEmpty) {
      NeteaseService().getUserProfile(_cookies!).then((refreshedProfile) {
        if (refreshedProfile != null) {
          saveLoginSession(refreshedProfile, _cookies!);
        }
      }).catchError((_) {});
    }

    final modeStr = prefs.getString(_keyThemeMode);
    if (modeStr == 'light') {
      _themeMode = ThemeMode.light;
    } else if (modeStr == 'dark') {
      _themeMode = ThemeMode.dark;
    } else {
      _themeMode = ThemeMode.system;
    }

    final colorVal = prefs.getInt(_keyThemeColor);
    if (colorVal != null) {
      _themeColor = Color(colorVal);
    }

    notifyListeners();
  }

  Future<void> setTargetFormat(String format) async {
    _targetFormat = format.toLowerCase();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyTargetFormat, _targetFormat);
  }

  Future<void> setDownloadCover(bool value) async {
    _downloadCover = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDownloadCover, _downloadCover);
  }

  Future<void> setDownloadInfoTxt(bool value) async {
    _downloadInfoTxt = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDownloadInfoTxt, _downloadInfoTxt);
  }

  Future<void> setPreferredQuality(String quality) async {
    _preferredQuality = quality;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPreferredQuality, _preferredQuality);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final modeStr = mode == ThemeMode.light
        ? 'light'
        : mode == ThemeMode.dark
            ? 'dark'
            : 'system';
    await prefs.setString(_keyThemeMode, modeStr);
  }

  Future<void> setThemeColor(Color color) async {
    _themeColor = color;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyThemeColor, color.toARGB32());
  }

  Future<void> saveLoginSession(UserProfile profile, String cookies) async {
    _userProfile = profile;
    _cookies = cookies;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCookies, cookies);
    await prefs.setString(_keyUserProfile, jsonEncode(profile.toJson()));
  }

  Future<void> logout() async {
    _userProfile = null;
    _cookies = null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyCookies);
    await prefs.remove(_keyUserProfile);
  }
}
