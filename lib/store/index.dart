library store;

import 'package:oktoast/oktoast.dart';
import 'package:transientmobile/constants/comReq.dart';
import 'package:transientmobile/models/req/user_favorite_ids_entity.dart';

import '../models/req/user_entity.dart';
import '../service/playback_sources_controller.dart';
import '../service/music_playback_repository.dart';

import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:transientmobile/api/index.dart';
import 'package:transientmobile/models/comModels.dart';
import 'package:transientmobile/models/store/music_state.dart';
import 'package:transientmobile/models/store/setting_state.dart';
import 'package:transientmobile/utils/app_log.dart';
import '../utils/playback_storage.dart';
import '../utils/HiveUtil.dart';
import '../constants/index.dart';
import '../utils/settings_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// 实体类导入
import 'package:transientmobile/models/store/count_state.dart';
import 'package:transientmobile/models/store/num_state.dart';
import 'package:transientmobile/models/store/mus_play_state.dart';
import '../../models/req/sys_config_entity.dart';

import '../service/audioHandlerService.dart';
import '../utils/AudioHandler.dart';
import '../utils/musFun.dart';

// reducers
part 'reducers/old/countSlice.dart';

part 'reducers/old/numSlice.dart';

part 'reducers/settingSlice.dart';

part 'reducers/musSlice.dart';

part 'reducers/musPlaySlice.dart';

part 'reducers/sysConfigSlice.dart';

part 'reducers/userSlice.dart';

final playbackSourcesProvider =
    StateNotifierProvider<PlaybackSourcesController, PlaybackSourcesState>(
        (ref) => PlaybackSourcesController(
              loadSources: MusicPlaybackRepository().load,
              staticDomain: () => ref.read(sysConfigProvider).staticUrl,
              readQuality: () => HiveUtil.isBoxOpen(HiveKeys.settings)
                  ? SettingsStorage.get<String>('playbackQuality')
                  : null,
              saveQuality: (quality) =>
                  SettingsStorage.set('playbackQuality', quality),
            ));

// 基数据类型
final userProvider =
    StateNotifierProvider<UserSlice, UserStore>((ref) => UserSlice());
final sysConfigProvider =
    StateNotifierProvider<SysConfigSlice, SysConfigEntity>(
  (ref) => SysConfigSlice(),
);
final counterProvider =
    StateNotifierProvider<CounterSlice, CountState>((ref) => CounterSlice());
final numProvider =
    StateNotifierProvider<NumSlice, NumState>((ref) => NumSlice());
final settingProvider =
    StateNotifierProvider<SettingSlice, SettingState>((ref) => SettingSlice());
final musProvider =
    StateNotifierProvider<MusSlice, MusicState>((ref) => MusSlice());
final musPlayProvider =
    StateNotifierProvider<MusPlaySlice, MusPlayState>((ref) {
  final player = MusPlaySlice(AudioHandlerService.instance.handler,
      onFavorite: (song) async {
    final user = ref.read(userProvider.notifier);
    return await user.toggleFavorite(FavoriteKind.song, song.id) ??
        ref.read(userProvider).containsFavorite(FavoriteKind.song, song.id);
  });
  ref.listen(userProvider.select((s) => s.likeRecords.musicIds), (_, ids) {
    player.setFavoriteIds((ids ?? const <int>[]).map((id) => id.toString()));
  }, fireImmediately: true);
  return player;
});
/*final localeProvider = StateProvider<Locale>((ref) {
  // 默认用英文，可以从本地存储恢复
  return const Locale('en');
});*/
