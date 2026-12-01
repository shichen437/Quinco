import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:quinco/src/services/app_logger.dart';

class UpdateService {
  UpdateService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _latestReleaseUrl =
      'https://api.github.com/repos/shichen437/Quinco/releases/latest';

  Future<String?> fetchLatestVersion() async {
    try {
      final response = await _client
          .get(
            Uri.parse(_latestReleaseUrl),
            headers: const {
              'User-Agent': 'Quinco-App',
              'Accept': 'application/vnd.github+json',
            },
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        log.warn('检查更新失败：HTTP ${response.statusCode}', tag: 'UpdateService');
        return null;
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) return null;
      final tag = body['tag_name'];
      if (tag is! String) return null;
      final version = normalizeVersion(tag);
      return version.isEmpty ? null : version;
    } catch (e) {
      log.warn('检查更新异常', tag: 'UpdateService', error: e);
      return null;
    }
  }

  static String normalizeVersion(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('v') || trimmed.startsWith('V')) {
      return trimmed.substring(1).trim();
    }
    return trimmed;
  }

  void close() => _client.close();
}
