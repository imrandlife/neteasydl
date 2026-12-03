import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../providers/settings_provider.dart';
import '../../services/netease_service.dart';

class QrLoginDialog extends StatefulWidget {
  final NeteaseService neteaseService;

  const QrLoginDialog({super.key, required this.neteaseService});

  @override
  State<QrLoginDialog> createState() => _QrLoginDialogState();
}

class _QrLoginDialogState extends State<QrLoginDialog> {
  String? _qrUrl;
  String _statusMessage = 'Generating QR code...';
  bool _isLoading = true;
  bool _isExpired = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _startQrLogin();
  }

  Future<void> _startQrLogin() async {
    setState(() {
      _isLoading = true;
      _isExpired = false;
      _statusMessage = 'Requesting QR code...';
    });

    try {
      final unikey = await widget.neteaseService.getQrKey();
      final qrUrl = widget.neteaseService.getQrUrl(unikey);

      setState(() {
        _qrUrl = qrUrl;
        _isLoading = false;
        _statusMessage = 'Please scan with Netease Cloud Music app';
      });

      _startPolling(unikey);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _statusMessage = 'Failed to load QR code: $e';
      });
    }
  }

  void _startPolling(String unikey) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
      try {
        final result = await widget.neteaseService.checkQrStatus(unikey);
        final code = result['code'] as int;

        if (!mounted) return;

        if (code == 800) {
          // Expired
          timer.cancel();
          setState(() {
            _isExpired = true;
            _statusMessage = 'QR code expired. Click to refresh.';
          });
        } else if (code == 801) {
          // Waiting for scan
          setState(() {
            _statusMessage = 'Waiting for scan...';
          });
        } else if (code == 802) {
          // Scanned, waiting confirmation
          setState(() {
            _statusMessage = 'Scanned! Please confirm authorization on your phone.';
          });
        } else if (code == 803) {
          // Login successful
          timer.cancel();
          final cookie = result['cookie'] as String? ?? '';
          setState(() {
            _statusMessage = 'Login successful! Fetching user account...';
          });

          final profile = await widget.neteaseService.getUserProfile(cookie);
          if (mounted) {
            if (profile != null) {
              await context.read<SettingsProvider>().saveLoginSession(profile, cookie);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Logged in as ${profile.nickname}!')),
                );
                Navigator.of(context).pop(true);
              }
            } else {
              setState(() {
                _statusMessage = 'Failed to fetch user account details.';
              });
            }
          }
        }
      } catch (e) {
        debugPrint('Polling error: $e');
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.qr_code_scanner),
          SizedBox(width: 8),
          Text('Scan QR Code to Log In'),
        ],
      ),
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Log in with your Netease account to download VIP songs and unlock higher audio quality (Lossless/Hi-Res).',
              style: TextStyle(fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_qrUrl != null)
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: QrImageView(
                      data: _qrUrl!,
                      version: QrVersions.auto,
                      size: 200.0,
                    ),
                  ),
                  if (_isExpired)
                    Container(
                      width: 216,
                      height: 216,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.refresh, color: Colors.white, size: 40),
                          const SizedBox(height: 8),
                          ElevatedButton(
                            onPressed: _startQrLogin,
                            child: const Text('Refresh QR'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 16),
            Text(
              _statusMessage,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: _isExpired ? theme.colorScheme.error : theme.colorScheme.primary,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
