import 'dart:core' as $core;

import 'package:protobuf/protobuf.dart' as $pb;

import '../../playershared.pb.dart' as $0;

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

class PlayViewUniteReq extends $pb.GeneratedMessage {
  factory PlayViewUniteReq({
    $0.VideoVod? vod,
    $core.Iterable<$core.MapEntry<$core.String, $core.String>>? extraContent,
    $core.String? bvid,
  }) {
    final result = PlayViewUniteReq._();
    if (vod != null) result.vod = vod;
    if (extraContent != null) result.extraContent.addEntries(extraContent);
    if (bvid != null) result.bvid = bvid;
    return result;
  }

  PlayViewUniteReq._();

  factory PlayViewUniteReq.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PlayViewUniteReq()..mergeFromBuffer(data, registry);
  factory PlayViewUniteReq.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PlayViewUniteReq()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PlayViewUniteReq',
      package: const $pb.PackageName(
          _omitMessageNames ? '' : 'bilibili.app.playerunite.v1'),
      createEmptyInstance: PlayViewUniteReq.$_createMessage)
    ..aOM<$0.VideoVod>(1, _omitFieldNames ? '' : 'vod',
        subBuilder: $0.VideoVod.$_createMessage)
    ..m<$core.String, $core.String>(4, _omitFieldNames ? '' : 'extraContent',
        entryClassName: 'PlayViewUniteReq.ExtraContentEntry',
        keyFieldType: $pb.PbFieldType.OS,
        valueFieldType: $pb.PbFieldType.OS,
        packageName: const $pb.PackageName('bilibili.app.playerunite.v1'))
    ..aOS(5, _omitFieldNames ? '' : 'bvid')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlayViewUniteReq clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlayViewUniteReq copyWith(void Function(PlayViewUniteReq) updates) =>
      super.copyWith((message) => updates(message as PlayViewUniteReq))
          as PlayViewUniteReq;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PlayViewUniteReq() / PlayViewUniteReq.new instead')
  static PlayViewUniteReq create() => PlayViewUniteReq._();
  static $pb.GeneratedMessage $_createMessage() => PlayViewUniteReq._();
  @$core.override
  PlayViewUniteReq createEmptyInstance() => PlayViewUniteReq._();
  @$core.pragma('dart2js:noInline')
  static PlayViewUniteReq getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<PlayViewUniteReq>(
          PlayViewUniteReq.$_createMessage);
  static PlayViewUniteReq? _defaultInstance;

  @$pb.TagNumber(1)
  $0.VideoVod get vod => $_getN(0);
  @$pb.TagNumber(1)
  set vod($0.VideoVod value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasVod() => $_has(0);
  @$pb.TagNumber(1)
  void clearVod() => $_clearField(1);
  @$pb.TagNumber(1)
  $0.VideoVod ensureVod() => $_ensure(0);

  @$pb.TagNumber(4)
  $pb.PbMap<$core.String, $core.String> get extraContent => $_getMap(1);

  @$pb.TagNumber(5)
  $core.String get bvid => $_getSZ(2);
  @$pb.TagNumber(5)
  set bvid($core.String value) => $_setString(2, value);
  @$pb.TagNumber(5)
  $core.bool hasBvid() => $_has(2);
  @$pb.TagNumber(5)
  void clearBvid() => $_clearField(5);
}

class PlayViewUniteReply extends $pb.GeneratedMessage {
  factory PlayViewUniteReply({
    $0.VodInfo? vodInfo,
    $0.PlayArc? playArc,
    $0.QnTrialInfo? qnTrialInfo,
  }) {
    final result = PlayViewUniteReply._();
    if (vodInfo != null) result.vodInfo = vodInfo;
    if (playArc != null) result.playArc = playArc;
    if (qnTrialInfo != null) result.qnTrialInfo = qnTrialInfo;
    return result;
  }

  PlayViewUniteReply._();

  factory PlayViewUniteReply.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PlayViewUniteReply()..mergeFromBuffer(data, registry);
  factory PlayViewUniteReply.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PlayViewUniteReply()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PlayViewUniteReply',
      package: const $pb.PackageName(
          _omitMessageNames ? '' : 'bilibili.app.playerunite.v1'),
      createEmptyInstance: PlayViewUniteReply.$_createMessage)
    ..aOM<$0.VodInfo>(1, _omitFieldNames ? '' : 'vodInfo',
        subBuilder: $0.VodInfo.$_createMessage)
    ..aOM<$0.PlayArc>(6, _omitFieldNames ? '' : 'playArc',
        subBuilder: $0.PlayArc.$_createMessage)
    ..aOM<$0.QnTrialInfo>(7, _omitFieldNames ? '' : 'qnTrialInfo',
        subBuilder: $0.QnTrialInfo.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlayViewUniteReply clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PlayViewUniteReply copyWith(void Function(PlayViewUniteReply) updates) =>
      super.copyWith((message) => updates(message as PlayViewUniteReply))
          as PlayViewUniteReply;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PlayViewUniteReply() / PlayViewUniteReply.new instead')
  static PlayViewUniteReply create() => PlayViewUniteReply._();
  static $pb.GeneratedMessage $_createMessage() => PlayViewUniteReply._();
  @$core.override
  PlayViewUniteReply createEmptyInstance() => PlayViewUniteReply._();
  @$core.pragma('dart2js:noInline')
  static PlayViewUniteReply getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PlayViewUniteReply>(
          PlayViewUniteReply.$_createMessage);
  static PlayViewUniteReply? _defaultInstance;

  @$pb.TagNumber(1)
  $0.VodInfo get vodInfo => $_getN(0);
  @$pb.TagNumber(1)
  set vodInfo($0.VodInfo value) => $_setField(1, value);
  @$pb.TagNumber(1)
  $core.bool hasVodInfo() => $_has(0);
  @$pb.TagNumber(1)
  void clearVodInfo() => $_clearField(1);
  @$pb.TagNumber(1)
  $0.VodInfo ensureVodInfo() => $_ensure(0);

  @$pb.TagNumber(6)
  $0.PlayArc get playArc => $_getN(1);
  @$pb.TagNumber(6)
  set playArc($0.PlayArc value) => $_setField(6, value);
  @$pb.TagNumber(6)
  $core.bool hasPlayArc() => $_has(1);
  @$pb.TagNumber(6)
  void clearPlayArc() => $_clearField(6);
  @$pb.TagNumber(6)
  $0.PlayArc ensurePlayArc() => $_ensure(1);

  @$pb.TagNumber(7)
  $0.QnTrialInfo get qnTrialInfo => $_getN(2);
  @$pb.TagNumber(7)
  set qnTrialInfo($0.QnTrialInfo value) => $_setField(7, value);
  @$pb.TagNumber(7)
  $core.bool hasQnTrialInfo() => $_has(2);
  @$pb.TagNumber(7)
  void clearQnTrialInfo() => $_clearField(7);
  @$pb.TagNumber(7)
  $0.QnTrialInfo ensureQnTrialInfo() => $_ensure(2);
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
