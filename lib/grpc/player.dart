import 'package:PiliPlus/grpc/bilibili/app/playerunite/v1.pb.dart';
import 'package:PiliPlus/grpc/bilibili/playershared.pb.dart' as pb;
import 'package:PiliPlus/grpc/grpc_req.dart';
import 'package:PiliPlus/grpc/url.dart';
import 'package:PiliPlus/models/common/video/base_quality.dart';
import 'package:PiliPlus/models/video/play/url.dart';
import 'package:fixnum/fixnum.dart';

abstract final class PlayerGrpc {
  static Future<PlayViewUniteReply?> trialQuality({
    required int aid,
    required String bvid,
    required int cid,
    int? epId,
    int? seasonId,
  }) async {
    final request = PlayViewUniteReq(
      bvid: bvid,
      vod: pb.VideoVod(
        aid: Int64(aid),
        cid: Int64(cid),
        qn: Int64(VideoQuality.hdrVivid.code),
        fnval: 4048,
        fourk: true,
        forceHost: 2,
        isNeedTrial: true,
      ),
      extraContent: [
        if (epId != null) MapEntry('ep_id', '$epId'),
        if (seasonId != null) MapEntry('season_id', '$seasonId'),
      ],
    );
    try {
      final result = await GrpcReq.request(
        GrpcUrl.playViewUnite,
        request,
        PlayViewUniteReply.fromBuffer,
      ).timeout(const Duration(seconds: 3));
      final reply = result.dataOrNull;
      if (reply == null || !reply.hasVodInfo()) return null;
      final arc = reply.playArc;
      if (arc.isPreview ||
          arc.drmTechType != pb.DrmTechType.UNKNOWN_DRM ||
          (arc.hasCid() && arc.cid != request.vod.cid)) {
        return null;
      }
      return reply;
    } on Exception {
      return null;
    }
  }

  static bool _isMediaUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.host.isNotEmpty &&
        (uri.scheme == 'https' || uri.scheme == 'http');
  }

  static void mergeTrialQualities(PlayUrlModel data, PlayViewUniteReply reply) {
    final videos = data.dash?.video;
    final formats = data.supportFormats;
    if (videos == null ||
        videos.isEmpty ||
        formats == null ||
        data.acceptDesc?.contains('试看') == true) {
      return;
    }
    final appAudio = <AudioItem>[];
    for (final item in reply.vodInfo.dashAudio) {
      if (item.id <= 0 ||
          item.widevinePssh.isNotEmpty ||
          item.bilidrmUri.isNotEmpty) {
        continue;
      }
      final urls = [
        item.baseUrl,
        ...item.backupUrl,
      ].where(_isMediaUrl).toList();
      if (urls.isEmpty) continue;
      appAudio.add(
        AudioItem(
          id: item.id,
          baseUrl: urls.first,
          backupUrl: urls.skip(1).toList(),
        ),
      );
    }
    if (appAudio.isEmpty &&
        (data.dash!.audio?.isNotEmpty == true ||
            reply.vodInfo.dashAudio.isNotEmpty)) {
      return;
    }
    final trial = reply.qnTrialInfo;
    final canTrial =
        trial.trialAble &&
        (trial.trialQualityType == 2 || trial.remainingTimes > 0);
    final available = videos.availableVideoQualities;
    final extra = <VideoItem>[];
    final trialFormats = <int, FormatItem>{};
    for (final stream in reply.vodInfo.streamList) {
      final info = stream.streamInfo;
      final qn = info.quality;
      if (available.contains(qn) ||
          qn <= 0 ||
          info.errCode != pb.PlayErr.NoErr ||
          (!info.vipFree && !canTrial) ||
          (qn <= VideoQuality.high1080.code &&
              !info.needVip &&
              !info.vipFree)) {
        continue;
      }
      final variants = stream.hasDashVideo()
          ? [stream.dashVideo]
          : stream.multiDashVideo.dashVideos;
      for (final item in variants) {
        if (item.widevinePssh.isNotEmpty || item.bilidrmUri.isNotEmpty) {
          continue;
        }
        final codec = switch (item.codecid) {
          7 => 'avc1',
          12 => qn == VideoQuality.dolbyVision.code ? 'dvh1' : 'hev1',
          13 => 'av01',
          _ => null,
        };
        if (codec == null) continue;
        final urls = [
          item.baseUrl,
          ...item.backupUrl,
        ].where(_isMediaUrl).toList();
        if (urls.isEmpty) continue;
        final quality = VideoQuality.fromCode(qn);
        final format = trialFormats[qn] ??= FormatItem(
          quality: qn,
          newDesc: info.vipFree ? quality.desc : '${quality.desc}（试用）',
          displayDesc: quality.shortDesc,
          format: info.format,
          codecs: [],
        );
        if (format.codecs!.contains(codec)) continue;
        format.codecs!.add(codec);
        extra.add(
          VideoItem(
            id: qn,
            quality: quality,
            appAudio: appAudio,
            baseUrl: urls.first,
            backupUrl: urls.skip(1).toList(),
            codecid: item.codecid,
            codecs: codec,
            bandWidth: item.bandwidth,
            width: item.hasWidth() ? item.width : null,
            height: item.hasHeight() ? item.height : null,
            frameRate: item.frameRate,
          ),
        );
      }
    }
    if (extra.isEmpty) return;
    videos.merge(extra);
    data
      ..acceptQuality = videos.availableVideoQualities.toList()
      ..supportFormats = ([
        ...formats.where((item) => !trialFormats.containsKey(item.quality)),
        ...trialFormats.values,
      ]..sort(_byQuality));
  }

  static int _byQuality(FormatItem a, FormatItem b) =>
      (b.quality ?? 0).compareTo(a.quality ?? 0);
}
