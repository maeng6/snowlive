import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:com.snowlive/core/api/api_ranking.dart';

/// [HL-4b] 판별 JS 코어(ride_core.js) 공급기.
///
/// 네이티브 기록기(iOS JSCore / AOS QuickJS)가 라이브 세션 판별에 쓰는 '단일 코어'를
/// 앱이 **네이티브가 읽는 캐시 파일**로 떨어뜨려 둔다. 네이티브는 이 경로만 읽으면 된다.
///
/// 해석 순서(라이브온 시 Dart가 호출):
///  1) check-wb 가 준 serverVersion 이 캐시 버전과 다르면 /ride-core/ 다운로드 → 캐시 교체
///  2) 다운로드 실패/동일 → 기존 캐시(last-good) 그대로  ← "갱신 실패=기존 저장본" 규칙
///  3) 캐시가 아예 없으면 → 앱 번들 fallback 을 캐시에 심어 네이티브가 항상 읽게
///
/// 캐시 경로 = <AppSupport>/ride_core/core.js  (네이티브도 동일 경로를 읽음:
///   iOS FileManager .applicationSupportDirectory, AOS context.filesDir 기반과 일치)
class RideCoreResolved {
  final String version;
  final String jsPath;   // 네이티브가 읽을 파일 경로
  final String source;   // 'server' | 'cache' | 'bundled'
  const RideCoreResolved(this.version, this.jsPath, this.source);
}

class RideCoreSource {
  static const _bundledAsset = 'assets/ride_core/ride_core.js';

  static Future<Directory> _dir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/ride_core');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// 네이티브가 읽을 코어 파일을 '최신(가능하면)'으로 보장하고 그 경로/버전을 돌려준다.
  /// 어떤 경우에도 예외를 던지지 않고(try/catch) 항상 읽을 수 있는 파일을 남긴다.
  static Future<RideCoreResolved> ensure({required int userId, String? serverVersion}) async {
    final dir = await _dir();
    final jsFile = File('${dir.path}/core.js');
    final verFile = File('${dir.path}/core.version');

    String cachedVer = '';
    try {
      if (await verFile.exists()) cachedVer = (await verFile.readAsString()).trim();
    } catch (_) {}

    // 1) 서버 버전이 있고 캐시와 다르면 다운로드 시도
    if (serverVersion != null && serverVersion.isNotEmpty && serverVersion != cachedVer) {
      try {
        final uri = Uri.parse('${RankingAPI.baseUrl}/ride-core/?user_id=$userId');
        final resp = await http.get(uri).timeout(const Duration(seconds: 8));
        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final js = (data['js'] ?? '') as String;
          final ver = (data['version'] ?? '') as String;
          if (js.isNotEmpty && ver.isNotEmpty) {
            await jsFile.writeAsString(js, flush: true);
            await verFile.writeAsString(ver, flush: true);
            return RideCoreResolved(ver, jsFile.path, 'server');
          }
        }
      } catch (_) {
        // 네트워크/파싱 실패 → last-good 로 폴백(세션 보류 금지)
      }
    }

    // 2) 기존 캐시(last-good) 사용
    try {
      if (await jsFile.exists() && cachedVer.isNotEmpty) {
        return RideCoreResolved(cachedVer, jsFile.path, 'cache');
      }
    } catch (_) {}

    // 3) 번들 fallback → 캐시에 심어 네이티브가 항상 읽게
    try {
      final bundled = await rootBundle.loadString(_bundledAsset);
      await jsFile.writeAsString(bundled, flush: true);
      final bver = _extractVersion(bundled);
      await verFile.writeAsString(bver, flush: true);
      return RideCoreResolved(bver, jsFile.path, 'bundled');
    } catch (_) {
      // 번들 로드까지 실패하면(이론상 없음) 빈 결과 — 네이티브는 기록 보류(크래시 금지)
      return RideCoreResolved('', jsFile.path, 'none');
    }
  }

  static String _extractVersion(String js) {
    final m = RegExp(r"VERSION\s*=\s*'([^']+)'").firstMatch(js);
    return m != null ? 'bundled:${m.group(1)}' : 'bundled';
  }
}
