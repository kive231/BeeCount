import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../system/logger_service.dart';

/// 更新缓存管理类
class UpdateCache {
  UpdateCache._();

  // APK缓存相关常量
  static const String _cachedApkPathKey = 'cached_apk_path';
  static const String _cachedApkVersionKey = 'cached_apk_version';

  static Future<File> apkFileForUrl(String downloadUrl, String fileName) async {
    final externalDirectory =
        Platform.isAndroid ? await getExternalStorageDirectory() : null;
    final directory =
        externalDirectory ?? await getApplicationDocumentsDirectory();
    // 同版本的不同仓库或不同架构产物各有独立的缓存文件。
    final source = sha256.convert(utf8.encode(downloadUrl));
    return File('${directory.path}/BeeCount_${fileName}_$source.apk');
  }

  /// 检查是否有缓存的APK文件对应给定的下载URL
  static Future<String?> checkCachedApkForUrl(
    String downloadUrl,
    String fileName,
  ) async {
    try {
      final file = await apkFileForUrl(downloadUrl, fileName);
      return await file.exists() ? file.path : null;
    } catch (e) {
      logger.error('UpdateCache', '检查缓存APK失败', e);
      return null;
    }
  }

  /// 保存APK路径到缓存
  static Future<void> saveApkPath(String filePath) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cachedApkPathKey, filePath);

      // 同时保存当前时间戳，用于判断APK是否过期
      await prefs.setInt(
          'cached_apk_timestamp', DateTime.now().millisecondsSinceEpoch);

      logger.info('UpdateCache', '已保存APK路径到缓存: $filePath');
    } catch (e) {
      logger.error('UpdateCache', '保存APK路径失败', e);
    }
  }

  /// 获取缓存的APK路径
  static Future<String?> getCachedApkPath() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedPath = prefs.getString(_cachedApkPathKey);

      if (cachedPath != null) {
        // 检查文件是否还存在
        final file = File(cachedPath);
        if (await file.exists()) {
          // 检查是否在7天内下载的（避免过期的APK）
          final timestamp = prefs.getInt('cached_apk_timestamp') ?? 0;
          final cachedTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
          final daysSinceDownload =
              DateTime.now().difference(cachedTime).inDays;

          if (daysSinceDownload <= 7) {
            logger.info('UpdateCache', '找到有效的缓存APK: $cachedPath');
            return cachedPath;
          } else {
            logger.info('UpdateCache', '缓存APK已过期（$daysSinceDownload天），清理缓存');
            await clearCachedApk();
          }
        } else {
          logger.info('UpdateCache', '缓存APK文件不存在，清理缓存');
          await clearCachedApk();
        }
      }

      return null;
    } catch (e) {
      logger.error('UpdateCache', '获取缓存APK路径失败', e);
      return null;
    }
  }

  /// 验证APK文件完整性
  /// 返回true表示文件可能完整，false表示明显损坏
  static Future<bool> validateApkFile(String filePath) async {
    try {
      final file = File(filePath);

      // 1. 检查文件是否存在
      if (!await file.exists()) {
        logger.warning('UpdateCache', 'APK文件不存在: $filePath');
        return false;
      }

      // 2. 检查文件大小是否合理（APK通常至少几MB）
      final fileSize = await file.length();
      const minValidSize = 5 * 1024 * 1024; // 5MB
      const maxValidSize = 200 * 1024 * 1024; // 200MB

      if (fileSize < minValidSize) {
        logger.warning('UpdateCache', 'APK文件太小，可能不完整: $fileSize字节 (最小$minValidSize字节)');
        return false;
      }

      if (fileSize > maxValidSize) {
        logger.warning('UpdateCache', 'APK文件太大，可能异常: $fileSize字节 (最大$maxValidSize字节)');
        return false;
      }

      // 3. 检查文件是否可读
      try {
        await file.open();
      } catch (e) {
        logger.warning('UpdateCache', 'APK文件无法打开: $e');
        return false;
      }

      // 4. 检查ZIP魔数（APK本质是ZIP文件）
      final bytes = await file.openRead(0, 4).first;
      // ZIP文件魔数: PK (0x50 0x4B)
      if (bytes.length < 2 || bytes[0] != 0x50 || bytes[1] != 0x4B) {
        logger.warning('UpdateCache', 'APK文件格式错误，不是有效的ZIP/APK文件');
        return false;
      }

      logger.info('UpdateCache', 'APK文件验证通过: $filePath ($fileSize字节)');
      return true;
    } catch (e) {
      logger.error('UpdateCache', '验证APK文件失败', e);
      return false;
    }
  }

  /// 清理缓存的APK
  static Future<void> clearCachedApk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedPath = prefs.getString(_cachedApkPathKey);

      if (cachedPath != null) {
        final file = File(cachedPath);
        if (await file.exists()) {
          await file.delete();
          logger.info('UpdateCache', '已删除缓存APK文件: $cachedPath');
        }
      }

      await prefs.remove(_cachedApkPathKey);
      await prefs.remove(_cachedApkVersionKey);
      await prefs.remove('cached_apk_timestamp');

      logger.info('UpdateCache', '已清理APK缓存');
    } catch (e) {
      logger.error('UpdateCache', '清理APK缓存失败', e);
    }
  }

  /// 删除指定的APK文件
  static Future<void> deleteApkFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
        logger.info('UpdateCache', '已删除APK文件: $filePath');
      }
    } catch (e) {
      logger.error('UpdateCache', '删除APK文件失败', e);
    }
  }
}
